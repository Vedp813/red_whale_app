import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

class MediaCompressionException implements Exception {
  final String message;
  const MediaCompressionException(this.message);

  @override
  String toString() => message;
}

class SanitizedMediaPayload {
  final Uint8List bytes;
  final String mimeType;
  final bool strippedMetadata;

  const SanitizedMediaPayload({
    required this.bytes,
    required this.mimeType,
    required this.strippedMetadata,
  });
}

/// Runs inside a background `Isolate` so UI frames stay rock-solid at 60/120fps!
/// Validates image magic bytes, enforces `<= 5 MB` upload cap, and losslessly strips
/// ALL EXIF GPS coordinates (`APP1 Exif`), XMP, IPTC, camera serial numbers, and comments
/// on-device before a single byte is queued or uploaded to Cloudflare R2 / backend.
class MediaCompressor {
  static const int maxUploadBytes = 5 * 1024 * 1024; // 5 MB

  static Future<SanitizedMediaPayload> compressAndStripExifFromFile(
    String sourcePath,
  ) async {
    final raw = await File(sourcePath).readAsBytes();
    return compressAndStripExifBytes(raw);
  }

  static Future<SanitizedMediaPayload> compressAndStripExifBytes(
    Uint8List rawBytes,
  ) {
    return Isolate.run(() => stripExifAndValidateSync(rawBytes));
  }

  /// Synchronous worker executed inside `Isolate.run` (and directly callable in unit tests).
  static SanitizedMediaPayload stripExifAndValidateSync(Uint8List data) {
    if (data.lengthInBytes < 12) {
      throw const MediaCompressionException(
        'Selected photo is empty or unreadable.',
      );
    }
    if (data.lengthInBytes > maxUploadBytes) {
      throw const MediaCompressionException(
        'Compressed photo exceeds the 5 MB upload limit.',
      );
    }

    // JPEG magic bytes: FF D8 FF
    if (data[0] == 0xFF && data[1] == 0xD8 && data[2] == 0xFF) {
      final clean = _stripJpegMetadata(data);
      return SanitizedMediaPayload(
        bytes: clean,
        mimeType: 'image/jpeg',
        strippedMetadata: clean.lengthInBytes != data.lengthInBytes,
      );
    }

    // PNG magic bytes: 89 50 4E 47 0D 0A 1A 0A
    if (data[0] == 0x89 &&
        data[1] == 0x50 &&
        data[2] == 0x4E &&
        data[3] == 0x47 &&
        data[4] == 0x0D &&
        data[5] == 0x0A &&
        data[6] == 0x1A &&
        data[7] == 0x0A) {
      final clean = _stripPngMetadata(data);
      return SanitizedMediaPayload(
        bytes: clean,
        mimeType: 'image/png',
        strippedMetadata: clean.lengthInBytes != data.lengthInBytes,
      );
    }

    // WebP magic bytes: "RIFF" .... "WEBP"
    if (data[0] == 0x52 &&
        data[1] == 0x49 &&
        data[2] == 0x46 &&
        data[3] == 0x46 &&
        data[8] == 0x57 &&
        data[9] == 0x45 &&
        data[10] == 0x42 &&
        data[11] == 0x50) {
      final clean = _stripWebpMetadata(data);
      return SanitizedMediaPayload(
        bytes: clean,
        mimeType: 'image/webp',
        strippedMetadata: clean.lengthInBytes != data.lengthInBytes,
      );
    }

    throw const MediaCompressionException(
      'Unsupported image format. Please choose a JPEG, PNG, or WebP photo.',
    );
  }

  static Uint8List _stripJpegMetadata(Uint8List data) {
    final out = BytesBuilder(copy: false);
    out.addByte(0xFF);
    out.addByte(0xD8);

    int pos = 2;
    final int n = data.length;

    while (pos < n) {
      if (data[pos] != 0xFF) {
        out.add(Uint8List.sublistView(data, pos));
        break;
      }

      while (pos < n && data[pos] == 0xFF) {
        pos++;
      }
      if (pos >= n) break;

      final int marker = data[pos];
      pos++;

      if (marker == 0xD9) {
        out.addByte(0xFF);
        out.addByte(0xD9);
        break;
      }
      if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD8)) {
        out.addByte(0xFF);
        out.addByte(marker);
        continue;
      }

      if (pos + 2 > n) {
        throw const MediaCompressionException('Malformed JPEG segment header.');
      }
      final int segLen = (data[pos] << 8) | data[pos + 1];
      if (segLen < 2 || pos + segLen > n) {
        throw const MediaCompressionException('Malformed JPEG segment length.');
      }

      final segmentSlice = Uint8List.sublistView(data, pos, pos + segLen);
      pos += segLen;

      // Start of Scan (0xDA): entropy-coded image pixels until EOI — zero EXIF headers follow
      if (marker == 0xDA) {
        out.addByte(0xFF);
        out.addByte(0xDA);
        out.add(segmentSlice);
        if (pos < n) {
          out.add(Uint8List.sublistView(data, pos));
        }
        break;
      }

      // Strip APP1 (Exif GPS / XMP), APP12, APP13 (IPTC), APP14, and COM (comments)
      if (marker == 0xE1 ||
          marker == 0xEC ||
          marker == 0xED ||
          marker == 0xEE ||
          marker == 0xFE) {
        continue;
      }

      out.addByte(0xFF);
      out.addByte(marker);
      out.add(segmentSlice);
    }

    return out.takeBytes();
  }

  static Uint8List _stripPngMetadata(Uint8List data) {
    final out = BytesBuilder(copy: false);
    out.add(Uint8List.sublistView(data, 0, 8));

    int pos = 8;
    final int n = data.length;
    final bd = ByteData.sublistView(data);

    while (pos + 8 <= n) {
      final int length = bd.getUint32(pos, Endian.big);
      final String type = String.fromCharCodes(
        Uint8List.sublistView(data, pos + 4, pos + 8),
      );
      final int chunkEnd = pos + 12 + length;
      if (chunkEnd > n) {
        throw const MediaCompressionException('Malformed PNG chunk.');
      }

      const strippedChunks = {'eXIf', 'tEXt', 'zTXt', 'iTXt', 'tIME'};
      if (!strippedChunks.contains(type)) {
        out.add(Uint8List.sublistView(data, pos, chunkEnd));
      }

      pos = chunkEnd;
      if (type == 'IEND') break;
    }

    return out.takeBytes();
  }

  static Uint8List _stripWebpMetadata(Uint8List data) {
    if (data.length < 16) return data;
    final firstFourcc = String.fromCharCodes(
      Uint8List.sublistView(data, 12, 16),
    );
    if (firstFourcc != 'VP8X') return data;

    final chunks = BytesBuilder(copy: false);
    final bd = ByteData.sublistView(data);
    int pos = 12;
    final int n = data.length;

    while (pos + 8 <= n) {
      final fourcc = String.fromCharCodes(
        Uint8List.sublistView(data, pos, pos + 4),
      );
      final int size = bd.getUint32(pos + 4, Endian.little);
      final int padded = size + (size & 1);
      final int endPos = pos + 8 + padded;
      if (endPos > n) break;

      if (fourcc == 'EXIF' || fourcc == 'XMP ') {
        pos = endPos;
        continue;
      }

      if (fourcc == 'VP8X' && size >= 10) {
        final vp8xCopy = Uint8List.fromList(
          Uint8List.sublistView(data, pos, endPos),
        );
        // Clear EXIF (0x08) and XMP (0x04) flags in VP8X feature byte
        vp8xCopy[8] = vp8xCopy[8] & ~(0x08 | 0x04);
        chunks.add(vp8xCopy);
      } else {
        chunks.add(Uint8List.sublistView(data, pos, endPos));
      }
      pos = endPos;
    }

    final chunkBytes = chunks.takeBytes();
    final header = ByteData(12);
    // "RIFF"
    header.setUint8(0, 0x52);
    header.setUint8(1, 0x49);
    header.setUint8(2, 0x46);
    header.setUint8(3, 0x46);
    header.setUint32(4, 4 + chunkBytes.length, Endian.little);
    // "WEBP"
    header.setUint8(8, 0x57);
    header.setUint8(9, 0x45);
    header.setUint8(10, 0x42);
    header.setUint8(11, 0x50);

    final out = BytesBuilder(copy: false);
    out.add(header.buffer.asUint8List());
    out.add(chunkBytes);
    return out.takeBytes();
  }
}
