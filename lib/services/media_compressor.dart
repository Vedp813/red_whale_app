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
/// Validates image magic bytes & container structure, enforces `<= 5 MB` upload cap, and losslessly strips
/// ALL EXIF GPS coordinates (`APP1 Exif`), XMP, IPTC, camera serial numbers, and comments
/// across JPEG, PNG, and both simple (`VP8 `/`VP8L`) & extended (`VP8X`) WebP streams.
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
      final result = _stripJpegMetadata(data);
      return SanitizedMediaPayload(
        bytes: result.$1,
        mimeType: 'image/jpeg',
        strippedMetadata: result.$2,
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
      final result = _stripPngMetadata(data);
      return SanitizedMediaPayload(
        bytes: result.$1,
        mimeType: 'image/png',
        strippedMetadata: result.$2,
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
      final result = _stripWebpMetadata(data);
      return SanitizedMediaPayload(
        bytes: result.$1,
        mimeType: 'image/webp',
        strippedMetadata: result.$2,
      );
    }

    throw const MediaCompressionException(
      'Unsupported image format. Please choose a JPEG, PNG, or WebP photo.',
    );
  }

  static (Uint8List, bool) _stripJpegMetadata(Uint8List data) {
    final out = BytesBuilder(copy: false);
    out.addByte(0xFF);
    out.addByte(0xD8);

    int pos = 2;
    final int n = data.length;
    bool sawPayloadSegment = false;
    bool stripped = false;

    while (pos < n) {
      if (data[pos] != 0xFF) {
        throw const MediaCompressionException(
          'Malformed JPEG stream before SOS marker.',
        );
      }

      while (pos < n && data[pos] == 0xFF) {
        pos++;
      }
      if (pos >= n) {
        throw const MediaCompressionException(
          'Truncated JPEG marker at end of file.',
        );
      }

      final int marker = data[pos];
      pos++;

      if (marker == 0x00) {
        throw const MediaCompressionException(
          'Malformed JPEG byte-stuffing outside entropy scan.',
        );
      }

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

      if (marker == 0xDA) {
        sawPayloadSegment = true;
        out.addByte(0xFF);
        out.addByte(0xDA);
        out.add(segmentSlice);
        if (pos < n) {
          out.add(Uint8List.sublistView(data, pos));
        }
        break;
      }

      if (marker == 0xE1 ||
          marker == 0xEC ||
          marker == 0xED ||
          marker == 0xEE ||
          marker == 0xFE) {
        stripped = true;
        continue;
      }

      sawPayloadSegment = true;
      out.addByte(0xFF);
      out.addByte(marker);
      out.add(segmentSlice);
    }

    final cleanBytes = out.takeBytes();
    if (!sawPayloadSegment || cleanBytes.lengthInBytes < 12) {
      throw const MediaCompressionException(
        'Truncated or empty JPEG image payload.',
      );
    }
    return (
      cleanBytes,
      stripped || cleanBytes.lengthInBytes != data.lengthInBytes,
    );
  }

  static (Uint8List, bool) _stripPngMetadata(Uint8List data) {
    final out = BytesBuilder(copy: false);
    out.add(Uint8List.sublistView(data, 0, 8));

    int pos = 8;
    final int n = data.length;
    final bd = ByteData.sublistView(data);
    bool sawIhdr = false;
    bool sawIend = false;
    bool stripped = false;

    while (pos + 12 <= n) {
      final int length = bd.getUint32(pos, Endian.big);
      final String type = String.fromCharCodes(
        Uint8List.sublistView(data, pos + 4, pos + 8),
      );
      final int chunkEnd = pos + 12 + length;
      if (chunkEnd > n) {
        throw const MediaCompressionException('Malformed PNG chunk.');
      }

      if (!sawIhdr) {
        if (type != 'IHDR' || length != 13) {
          throw const MediaCompressionException(
            'Malformed PNG: missing leading IHDR chunk.',
          );
        }
        sawIhdr = true;
      }

      const strippedChunks = {'eXIf', 'tEXt', 'zTXt', 'iTXt', 'tIME'};
      if (strippedChunks.contains(type)) {
        stripped = true;
      } else {
        out.add(Uint8List.sublistView(data, pos, chunkEnd));
      }

      pos = chunkEnd;
      if (type == 'IEND') {
        sawIend = true;
        break;
      }
    }

    final cleanBytes = out.takeBytes();
    if (!sawIhdr || !sawIend || cleanBytes.lengthInBytes < 20) {
      throw const MediaCompressionException('Truncated or malformed PNG file.');
    }
    return (cleanBytes, stripped);
  }

  static (Uint8List, bool) _stripWebpMetadata(Uint8List data) {
    if (data.length < 20) {
      throw const MediaCompressionException('Truncated WebP container.');
    }

    final chunks = BytesBuilder(copy: false);
    final bd = ByteData.sublistView(data);
    int pos = 12;
    final int n = data.length;
    bool sawImageBitstream = false;
    bool stripped = false;

    while (pos < n) {
      if (pos + 8 > n) {
        throw const MediaCompressionException(
          'Truncated WebP RIFF chunk header.',
        );
      }
      final fourcc = String.fromCharCodes(
        Uint8List.sublistView(data, pos, pos + 4),
      );
      final int size = bd.getUint32(pos + 4, Endian.little);
      final int padded = size + (size & 1);
      final int dataEnd = pos + 8 + size;
      final int endPos = pos + 8 + padded;

      if (dataEnd > n) {
        throw const MediaCompressionException(
          'Malformed WebP chunk length exceeds file bounds.',
        );
      }
      final int actualEnd = endPos <= n ? endPos : dataEnd;

      if (fourcc == 'EXIF' || fourcc == 'XMP ') {
        stripped = true;
        pos = actualEnd;
        continue;
      }

      if (fourcc == 'VP8X') {
        if (size != 10) {
          throw const MediaCompressionException(
            'Malformed WebP VP8X header chunk length.',
          );
        }
        final vp8xCopy = Uint8List.fromList(
          Uint8List.sublistView(data, pos, pos + 18),
        );
        if ((vp8xCopy[8] & (0x08 | 0x04)) != 0) {
          stripped = true;
        }
        // Clear EXIF (0x08) and XMP (0x04) flags in VP8X feature byte
        vp8xCopy[8] = vp8xCopy[8] & ~(0x08 | 0x04);
        chunks.add(vp8xCopy);
      } else {
        if (fourcc == 'VP8 ' || fourcc == 'VP8L') {
          if (size == 0) {
            throw const MediaCompressionException('Empty WebP image frame.');
          }
          sawImageBitstream = true;
        }
        chunks.add(Uint8List.sublistView(data, pos, pos + 8 + size));
        if (size & 1 == 1) {
          chunks.addByte(0);
        }
      }
      pos = actualEnd;
    }

    if (!sawImageBitstream) {
      throw const MediaCompressionException(
        'Malformed WebP: missing VP8/VP8L image bitstream.',
      );
    }

    final chunkBytes = chunks.takeBytes();
    final header = ByteData(12);
    header.setUint8(0, 0x52); // R
    header.setUint8(1, 0x49); // I
    header.setUint8(2, 0x46); // F
    header.setUint8(3, 0x46); // F
    header.setUint32(4, 4 + chunkBytes.length, Endian.little);
    header.setUint8(8, 0x57); // W
    header.setUint8(9, 0x45); // E
    header.setUint8(10, 0x42); // B
    header.setUint8(11, 0x50); // P

    final out = BytesBuilder(copy: false);
    out.add(header.buffer.asUint8List());
    out.add(chunkBytes);
    final finalBytes = out.takeBytes();
    return (
      finalBytes,
      stripped || finalBytes.lengthInBytes != data.lengthInBytes,
    );
  }
}
