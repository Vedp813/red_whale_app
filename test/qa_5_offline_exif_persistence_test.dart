import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:red_whale/data/local_quest_catalog.dart';
import 'package:red_whale/models/task_model.dart';
import 'package:red_whale/models/user_model.dart';
import 'package:red_whale/provider/auth_provider_signin.dart';
import 'package:red_whale/services/api_service.dart';
import 'package:red_whale/services/media_compressor.dart';
import 'package:red_whale/services/notification_service.dart';
import 'package:red_whale/services/offline_submission_queue.dart';
import 'package:red_whale/services/timezone_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Fake [DateTime] simulating real OS device clocks (iOS/Android/macOS/Windows)
/// where `DateTime.now().timeZoneName` emits short abbreviations (`ACST`, `NST`,
/// `IRST`, `IST`, `CHAST`, `MART`, etc.) rather than IANA `/` paths.
class _FakeDeviceDateTime implements DateTime {
  final DateTime _utc;
  @override
  final String timeZoneName;
  @override
  final Duration timeZoneOffset;

  _FakeDeviceDateTime({
    required DateTime utc,
    required this.timeZoneName,
    required int offsetMinutes,
  }) : _utc = utc.toUtc(),
       timeZoneOffset = Duration(minutes: offsetMinutes);

  DateTime get _shifted => _utc.add(timeZoneOffset);

  @override
  bool get isUtc => false;
  @override
  int get year => _shifted.year;
  @override
  int get month => _shifted.month;
  @override
  int get day => _shifted.day;
  @override
  int get hour => _shifted.hour;
  @override
  int get minute => _shifted.minute;
  @override
  int get second => _shifted.second;
  @override
  int get millisecond => _shifted.millisecond;
  @override
  int get microsecond => _shifted.microsecond;
  @override
  int get weekday => _shifted.weekday;
  @override
  int get millisecondsSinceEpoch => _utc.millisecondsSinceEpoch;
  @override
  int get microsecondsSinceEpoch => _utc.microsecondsSinceEpoch;

  @override
  DateTime add(Duration duration) => _FakeDeviceDateTime(
    utc: _utc.add(duration),
    timeZoneName: timeZoneName,
    offsetMinutes: timeZoneOffset.inMinutes,
  );

  @override
  DateTime subtract(Duration duration) => _FakeDeviceDateTime(
    utc: _utc.subtract(duration),
    timeZoneName: timeZoneName,
    offsetMinutes: timeZoneOffset.inMinutes,
  );

  @override
  Duration difference(DateTime other) => _utc.difference(other.toUtc());

  @override
  bool isAfter(DateTime other) => _utc.isAfter(other.toUtc());

  @override
  bool isBefore(DateTime other) => _utc.isBefore(other.toUtc());

  @override
  bool isAtSameMomentAs(DateTime other) =>
      _utc.isAtSameMomentAs(other.toUtc());

  @override
  int compareTo(DateTime other) => _utc.compareTo(other.toUtc());

  @override
  DateTime toLocal() => this;

  @override
  DateTime toUtc() => _utc;

  @override
  String toIso8601String() => _shifted.toIso8601String();
}

Uint8List _u32be(int v) {
  final bd = ByteData(4)..setUint32(0, v, Endian.big);
  return bd.buffer.asUint8List();
}

Uint8List _u32le(int v) {
  final bd = ByteData(4)..setUint32(0, v, Endian.little);
  return bd.buffer.asUint8List();
}

Uint8List _pngChunk(String type, List<int> payload) {
  final b = BytesBuilder();
  b.add(_u32be(payload.length));
  b.add(ascii.encode(type));
  b.add(payload);
  // 4-byte CRC placeholder
  b.add([0xDE, 0xAD, 0xBE, 0xEF]);
  return b.takeBytes();
}

Uint8List _buildRichJpeg({int extraApp0Pad = 0}) {
  final b = BytesBuilder();
  b.add([0xFF, 0xD8]); // SOI

  // APP0 JFIF (must be preserved)
  final jfif = <int>[
    ...ascii.encode('JFIF\x00'),
    0x01,
    0x01,
    0x00,
    0x00,
    0x01,
    0x00,
    0x01,
    0x00,
    0x00,
    ...List<int>.filled(extraApp0Pad, 0x42),
  ];
  final app0Len = jfif.length + 2;
  b.add([0xFF, 0xE0, (app0Len >> 8) & 0xFF, app0Len & 0xFF, ...jfif]);

  // Multiple 0xFF fill padding bytes before APP1 Exif GPS (must strip cleanly)
  final exif = ascii.encode('Exif\x00\x00GPS:37.7749N,122.4194W;Serial:SN9988');
  b.add([0xFF, 0xFF, 0xFF, 0xE1, 0x00, exif.length + 2, ...exif]);

  // APP12 Ducky (0xEC)
  final app12 = ascii.encode('Ducky_Secret_Tag');
  b.add([0xFF, 0xEC, 0x00, app12.length + 2, ...app12]);

  // APP13 Photoshop IPTC (0xED)
  final app13 = ascii.encode('Photoshop 3.0\x00IPTC_Author_Ved');
  b.add([0xFF, 0xED, 0x00, app13.length + 2, ...app13]);

  // APP14 Adobe (0xEE)
  final app14 = ascii.encode('Adobe_Meta_14');
  b.add([0xFF, 0xEE, 0x00, app14.length + 2, ...app14]);

  // COM Comment (0xFE)
  final com = ascii.encode('Private_Home_Address_42_Ocean_Blvd');
  b.add([0xFF, 0xFE, 0x00, com.length + 2, ...com]);

  // Standalone TEM (0x01) and RST0 (0xD0) markers without length fields
  b.add([0xFF, 0x01, 0xFF, 0xD0]);

  // SOS (0xDA) + entropy scan data containing fake 0xFF 0xE1 sequence that must NOT be stripped!
  final sosHeader = [0x00, 0x08, 0x01, 0x01, 0x00, 0x00, 0x3F, 0x00];
  final entropyBytes = [
    0x11,
    0x22,
    0xFF,
    0x00,
    0xFF,
    0xE1, // inside scan data after SOS — must remain untouched!
    0x33,
    0x44,
  ];
  b.add([0xFF, 0xDA, ...sosHeader, ...entropyBytes]);
  b.add([0xFF, 0xD9]); // EOI
  return b.takeBytes();
}

Uint8List _buildRichPng() {
  final b = BytesBuilder();
  b.add([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]); // PNG signature
  b.add(_pngChunk('IHDR', List<int>.filled(13, 0x01)));
  b.add(_pngChunk('eXIf', ascii.encode('MM\x00*GPS_PNG_37.7749_-122.4194')));
  b.add(_pngChunk('tEXt', ascii.encode('Author\x00Secret Photographer')));
  b.add(_pngChunk('zTXt', ascii.encode('Comment\x00\x00CompressedLocation')));
  b.add(_pngChunk('iTXt', ascii.encode('XML:com.adobe.xmp\x00GPSLatitude')));
  b.add(_pngChunk('tIME', [0x07, 0xEA, 12, 30, 10, 20, 30]));
  b.add(_pngChunk('IDAT', [0x78, 0x9C, 0x63, 0x60, 0x00, 0x00, 0x00, 0x02]));
  b.add(_pngChunk('IEND', const []));
  return b.takeBytes();
}

Uint8List _riffChunk(String fourcc, List<int> payload, {bool addOddPad = true}) {
  final b = BytesBuilder();
  b.add(ascii.encode(fourcc));
  b.add(_u32le(payload.length));
  b.add(payload);
  if (addOddPad && payload.length.isOdd) {
    b.addByte(0x00); // RIFF 1-byte even alignment pad
  }
  return b.takeBytes();
}

Uint8List _buildRichVp8xWebp() {
  final chunks = BytesBuilder();
  // VP8X payload is 10 bytes: byte 0 has flags Alpha(0x10) | EXIF(0x08) | XMP(0x04) = 0x1C
  chunks.add(
    _riffChunk('VP8X', [0x1C, 0, 0, 0, 0x1F, 0, 0, 0x1F, 0, 0]),
  );
  // EXIF chunk with ODD byte length (25 bytes + 1 RIFF pad byte)
  chunks.add(
    _riffChunk('EXIF', ascii.encode('Exif\x00\x00WEBP_GPS_37.7749N!1')),
  );
  // VP8 bitstream chunk with ODD byte length (7 bytes + 1 RIFF pad byte)
  chunks.add(_riffChunk('VP8 ', [0x9D, 0x01, 0x2A, 0x01, 0x00, 0x01, 0x77]));
  // XMP chunk with ODD byte length (21 bytes + 1 RIFF pad byte)
  chunks.add(_riffChunk('XMP ', ascii.encode('<xmp>GPS_HOME_ADDR</x')));

  final body = chunks.takeBytes();
  final out = BytesBuilder();
  out.add(ascii.encode('RIFF'));
  out.add(_u32le(4 + body.length));
  out.add(ascii.encode('WEBP'));
  out.add(body);
  return out.takeBytes();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  tz_data.initializeTimeZones();

  late Directory tempDocsDir;
  final List<MethodCall> notificationCalls = [];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    notificationCalls.clear();
    tempDocsDir = await Directory.systemTemp.createTemp('redwhale_qa5_test_');

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    // Mock path_provider across legacy MethodChannel + macOS/iOS Pigeon channel
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => tempDocsDir.path,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider_macos'),
      (MethodCall call) async => tempDocsDir.path,
    );
    messenger.setMockDecodedMessageHandler<Object?>(
      const BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.path_provider_foundation.PathProviderApi.getDirectoryPath',
        StandardMessageCodec(),
      ),
      (Object? message) async => <Object?>[tempDocsDir.path],
    );

    // Mock flutter_local_notifications MethodChannel
    messenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (MethodCall call) async {
        notificationCalls.add(call);
        if (call.method == 'initialize') return true;
        if (call.method == 'requestNotificationsPermission') return true;
        if (call.method == 'requestPermissions') return true;
        return null;
      },
    );
  });

  tearDown(() async {
    if (await tempDocsDir.exists()) {
      await tempDocsDir.delete(recursive: true);
    }
  });

  group('1. Binary EXIF Stripper Fuzzing (MediaCompressor Sync & Isolate)', () {
    test('Rejects 0 bytes, 11 bytes, unsupported 12-byte magic, and 5 MB + 1 bytes cleanly', () async {
      // 0 bytes
      expect(
        () => MediaCompressor.stripExifAndValidateSync(Uint8List(0)),
        throwsA(isA<MediaCompressionException>()),
      );
      await expectLater(
        MediaCompressor.compressAndStripExifBytes(Uint8List(0)),
        throwsA(isA<MediaCompressionException>()),
      );

      // 11 bytes (even starting with JPEG SOI)
      final elevenBytes = Uint8List.fromList([
        0xFF, 0xD8, 0xFF, 0xE0, 0, 2, 1, 2, 3, 4, 5,
      ]);
      expect(
        () => MediaCompressor.stripExifAndValidateSync(elevenBytes),
        throwsA(isA<MediaCompressionException>()),
      );
      await expectLater(
        MediaCompressor.compressAndStripExifBytes(elevenBytes),
        throwsA(isA<MediaCompressionException>()),
      );

      // 12 bytes invalid magic (GIF89a...)
      final gifBytes = Uint8List.fromList(ascii.encode('GIF89a123456'));
      expect(
        () => MediaCompressor.stripExifAndValidateSync(gifBytes),
        throwsA(isA<MediaCompressionException>()),
      );

      // Exact 5 MB boundary valid JPEG succeeds
      final baseJpeg = _buildRichJpeg();
      final app1AndMetaStripped =
          MediaCompressor.stripExifAndValidateSync(baseJpeg);
      expect(app1AndMetaStripped.mimeType, 'image/jpeg');

      // 5 MB + 1 bytes rejected cleanly in both sync & background Isolate
      final overLimit = Uint8List(MediaCompressor.maxUploadBytes + 1);
      overLimit[0] = 0xFF;
      overLimit[1] = 0xD8;
      overLimit[2] = 0xFF;
      expect(
        () => MediaCompressor.stripExifAndValidateSync(overLimit),
        throwsA(isA<MediaCompressionException>()),
      );
      await expectLater(
        MediaCompressor.compressAndStripExifBytes(overLimit),
        throwsA(isA<MediaCompressionException>()),
      );
    });

    test('Valid JPEG with fill 0xFFs, APP1 GPS, APP12, APP13 IPTC, APP14, COM, RST0 & SOS entropy scan strips metadata losslessly in Isolate & file API', () async {
      final raw = _buildRichJpeg();
      final rawStr = latin1.decode(raw);
      expect(rawStr, contains('GPS:37.7749N,122.4194W'));
      expect(rawStr, contains('Ducky_Secret_Tag'));
      expect(rawStr, contains('IPTC_Author_Ved'));
      expect(rawStr, contains('Adobe_Meta_14'));
      expect(rawStr, contains('Private_Home_Address_42_Ocean_Blvd'));

      // Run via background Isolate + file reader
      final file = File('${tempDocsDir.path}/sample_gps.jpg');
      await file.writeAsBytes(raw, flush: true);
      final sanitized = await MediaCompressor.compressAndStripExifFromFile(
        file.path,
      );

      expect(sanitized.mimeType, 'image/jpeg');
      expect(sanitized.strippedMetadata, isTrue);

      final cleanStr = latin1.decode(sanitized.bytes);
      expect(cleanStr, isNot(contains('GPS:37.7749N')));
      expect(cleanStr, isNot(contains('SN9988')));
      expect(cleanStr, isNot(contains('Ducky_Secret_Tag')));
      expect(cleanStr, isNot(contains('IPTC_Author_Ved')));
      expect(cleanStr, isNot(contains('Adobe_Meta_14')));
      expect(cleanStr, isNot(contains('Private_Home_Address_42_Ocean_Blvd')));

      // Verify JFIF APP0 and SOS entropy bytes (including 0xFF 0xE1 inside scan!) & EOI survived intact
      expect(cleanStr, contains('JFIF'));
      final cleanBytes = sanitized.bytes;
      expect(cleanBytes[0], 0xFF);
      expect(cleanBytes[1], 0xD8);
      expect(cleanBytes[cleanBytes.length - 2], 0xFF);
      expect(cleanBytes[cleanBytes.length - 1], 0xD9);
      // Entropy tail right before FF D9: [0x11, 0x22, 0xFF, 0x00, 0xFF, 0xE1, 0x33, 0x44]
      final tail = cleanBytes.sublist(
        cleanBytes.length - 10,
        cleanBytes.length - 2,
      );
      expect(tail, equals([0x11, 0x22, 0xFF, 0x00, 0xFF, 0xE1, 0x33, 0x44]));
    });

    test('Malformed JPEGs: truncated [FF D8 FF], truncated header at EOF, segLen=0, segLen=1, segLen=9999 never throw RangeError', () async {
      final malformedPayloads = <String, Uint8List>{
        '3-byte [FF D8 FF]': Uint8List.fromList([0xFF, 0xD8, 0xFF]),
        'truncated marker length at 12-byte EOF': Uint8List.fromList([
          0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x05, 1, 2, 3, 0xFF, 0xE1, 0x00,
        ]),
        'segLen = 0': Uint8List.fromList([
          0xFF, 0xD8, 0xFF, 0xE1, 0x00, 0x00, 1, 2, 3, 4, 5, 6,
        ]),
        'segLen = 1': Uint8List.fromList([
          0xFF, 0xD8, 0xFF, 0xE1, 0x00, 0x01, 1, 2, 3, 4, 5, 6,
        ]),
        'segLen = 9999 past EOF': Uint8List.fromList([
          0xFF, 0xD8, 0xFF, 0xE1, 0x27, 0x0F, 1, 2, 3, 4, 5, 6,
        ]),
      };

      for (final entry in malformedPayloads.entries) {
        expect(
          () => MediaCompressor.stripExifAndValidateSync(entry.value),
          throwsA(isA<MediaCompressionException>()),
          reason: 'Case "${entry.key}" must throw MediaCompressionException',
        );
        await expectLater(
          MediaCompressor.compressAndStripExifBytes(entry.value),
          throwsA(isA<MediaCompressionException>()),
          reason: 'Isolate case "${entry.key}" must throw MediaCompressionException',
        );
      }
    });

    test('Adversarial JPEG: 12-byte fill-only [FF D8 FF FF...] must not silently emit a 2-byte corrupt stub rejected by backend', () {
      final fillOnlyJpeg = Uint8List.fromList(List<int>.filled(14, 0xFF))
        ..[1] = 0xD8;

      // Either throw MediaCompressionException OR emit a non-truncated >=12 byte image.
      // Emitting a 2-byte [0xFF, 0xD8] payload causes backend detect_magic_mime (<12 bytes) to reject with 400!
      try {
        final res = MediaCompressor.stripExifAndValidateSync(fillOnlyJpeg);
        expect(
          res.bytes.lengthInBytes,
          greaterThanOrEqualTo(12),
          reason:
              'DEFECT: MediaCompressor._stripJpegMetadata silently stripped 14-byte fill-only JPEG down to ${res.bytes.lengthInBytes} bytes ([FF D8]) without SOS/EOI!',
        );
      } on MediaCompressionException {
        // Expected clean validation failure
      }
    });

    test('Valid PNG strips eXIf, tEXt, zTXt, iTXt, tIME and preserves IHDR, IDAT, IEND; overflowing uint32 chunk lengths throw MediaCompressionException', () async {
      final rawPng = _buildRichPng();
      final rawStr = latin1.decode(rawPng);
      expect(rawStr, contains('GPS_PNG_37.7749'));
      expect(rawStr, contains('Secret Photographer'));
      expect(rawStr, contains('CompressedLocation'));
      expect(rawStr, contains('GPSLatitude'));
      expect(rawStr, contains('tIME'));

      final clean = await MediaCompressor.compressAndStripExifBytes(rawPng);
      expect(clean.mimeType, 'image/png');
      expect(clean.strippedMetadata, isTrue);

      final cleanStr = latin1.decode(clean.bytes);
      expect(cleanStr, isNot(contains('eXIf')));
      expect(cleanStr, isNot(contains('GPS_PNG_37.7749')));
      expect(cleanStr, isNot(contains('tEXt')));
      expect(cleanStr, isNot(contains('zTXt')));
      expect(cleanStr, isNot(contains('iTXt')));
      expect(cleanStr, isNot(contains('tIME')));
      expect(cleanStr, contains('IHDR'));
      expect(cleanStr, contains('IDAT'));
      expect(cleanStr, contains('IEND'));

      // Malformed PNG with chunk length = 0x7FFFFFFF
      final overflow7f = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x7F, 0xFF, 0xFF, 0xFF,
        ...ascii.encode('eXIf'),
        1, 2, 3, 4,
      ]);
      expect(
        () => MediaCompressor.stripExifAndValidateSync(overflow7f),
        throwsA(isA<MediaCompressionException>()),
      );

      // Malformed PNG with chunk length = 0xFFFFFFFF (uint32 max)
      final overflowFf = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0xFF, 0xFF, 0xFF, 0xFF,
        ...ascii.encode('IHDR'),
        1, 2, 3, 4,
      ]);
      expect(
        () => MediaCompressor.stripExifAndValidateSync(overflowFf),
        throwsA(isA<MediaCompressionException>()),
      );
    });

    test('Adversarial PNG: 12-byte truncated PNG (8-byte sig + 4 trailing truncated chunk bytes) must throw MediaCompressionException instead of returning 8-byte stub', () {
      final truncated12BytePng = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D, // truncated chunk header (< 8 bytes remaining)
      ]);

      expect(
        () => MediaCompressor.stripExifAndValidateSync(truncated12BytePng),
        throwsA(isA<MediaCompressionException>()),
        reason:
            'DEFECT: _stripPngMetadata exits `while (pos + 8 <= n)` silently and returns an 8-byte header-only PNG without IHDR/IEND (<12 bytes, rejected by backend)!',
      );
    });

    test('Valid VP8X WebP strips odd-length EXIF & XMP chunks with RIFF 1-byte pad alignment, clears VP8X 0x08|0x04 flags, and updates RIFF container length', () async {
      final rawWebp = _buildRichVp8xWebp();
      final rawStr = latin1.decode(rawWebp);
      expect(rawStr, contains('WEBP_GPS_37.7749N!1'));
      expect(rawStr, contains('<xmp>GPS_HOME_ADDR</x'));
      // Byte 20 (offset 12 + 8) has initial VP8X flags 0x1C (Alpha 0x10 | EXIF 0x08 | XMP 0x04)
      expect(rawWebp[20], 0x1C);

      final clean = await MediaCompressor.compressAndStripExifBytes(rawWebp);
      expect(clean.mimeType, 'image/webp');
      expect(clean.strippedMetadata, isTrue);

      final cleanStr = latin1.decode(clean.bytes);
      expect(cleanStr, isNot(contains('WEBP_GPS_37.7749N!1')));
      expect(cleanStr, isNot(contains('EXIF')));
      expect(cleanStr, isNot(contains('<xmp>GPS_HOME_ADDR</x')));
      expect(cleanStr, isNot(contains('XMP ')));
      expect(cleanStr, contains('VP8X'));
      expect(cleanStr, contains('VP8 '));

      // Verify VP8X feature flags cleared EXIF (0x08) & XMP (0x04) but kept Alpha (0x10)
      expect(clean.bytes[20], 0x10);

      // Verify RIFF container header size field matches actual buffer size - 8
      final bd = ByteData.sublistView(clean.bytes);
      final riffSize = bd.getUint32(4, Endian.little);
      expect(riffSize, clean.bytes.lengthInBytes - 8);
    });

    test('Malformed WebP fuzzing: corrupt VP8X size=0xFFFFFFFF, truncated VP8X <10 bytes, and non-VP8X WebP carrying appended EXIF GPS', () {
      // 1. Corrupt VP8X size = 0xFFFFFFFF -> verify no RangeError, AND verify it throws MediaCompressionException
      // rather than silently deleting all chunks and returning a 12-byte chunkless "RIFF\x04\x00\x00\x00WEBP" stub!
      final corruptSizeWebp = Uint8List.fromList([
        ...ascii.encode('RIFF'),
        0x20, 0x00, 0x00, 0x00,
        ...ascii.encode('WEBP'),
        ...ascii.encode('VP8X'),
        0xFF, 0xFF, 0xFF, 0xFF,
        0x0C, 0, 0, 0, 1, 2, 3, 4,
      ]);

      // First verify NO RangeError occurs:
      SanitizedMediaPayload? corruptResult;
      Object? caughtError;
      try {
        corruptResult = MediaCompressor.stripExifAndValidateSync(corruptSizeWebp);
      } catch (e) {
        caughtError = e;
      }
      expect(caughtError, isNot(isA<RangeError>()));

      // 2. Truncated VP8X chunk (< 10 bytes, size = 4) with EXIF|XMP flags (0x0C) set at byte 20:
      final shortVp8x = BytesBuilder()
        ..add(ascii.encode('RIFF'))
        ..add(_u32le(16))
        ..add(ascii.encode('WEBP'))
        ..add(ascii.encode('VP8X'))
        ..add(_u32le(4))
        ..add([0x0C, 0x00, 0x00, 0x00]); // EXIF 0x08 | XMP 0x04 set!

      SanitizedMediaPayload? shortResult;
      Object? shortErr;
      try {
        shortResult = MediaCompressor.stripExifAndValidateSync(
          shortVp8x.takeBytes(),
        );
      } catch (e) {
        shortErr = e;
      }
      expect(shortErr, isNot(isA<RangeError>()));

      // 3. Simple VP8 WebP (non-VP8X first chunk) with appended EXIF GPS chunk:
      final vp8WithExifChunks = BytesBuilder()
        ..add(_riffChunk('VP8 ', [0x9D, 0x01, 0x2A, 0x01, 0x00, 0x01]))
        ..add(_riffChunk('EXIF', ascii.encode('Exif\x00\x00NON_VP8X_GPS_LEAK!')));
      final vp8Body = vp8WithExifChunks.takeBytes();
      final nonVp8xWithExif = BytesBuilder()
        ..add(ascii.encode('RIFF'))
        ..add(_u32le(4 + vp8Body.length))
        ..add(ascii.encode('WEBP'))
        ..add(vp8Body);
      final nonVp8xRes = MediaCompressor.stripExifAndValidateSync(
        nonVp8xWithExif.takeBytes(),
      );

      final webpDefects = <String>[];
      if (corruptResult != null && corruptResult.bytes.lengthInBytes <= 12) {
        webpDefects.add(
          'Corrupt VP8X size=0xFFFFFFFF broke out of loop without throwing MediaCompressionException and returned a chunkless ${corruptResult.bytes.lengthInBytes}-byte RIFF WEBP stub!',
        );
      }
      if (shortResult != null &&
          shortResult.bytes.length > 20 &&
          (shortResult.bytes[20] & 0x0C) != 0) {
        webpDefects.add(
          'Truncated VP8X chunk (<10 bytes, size=4) bypassed `size >= 10` check without throwing MediaCompressionException and left EXIF/XMP flags (0x${shortResult.bytes[20].toRadixString(16)}) intact!',
        );
      }
      if (latin1.decode(nonVp8xRes.bytes).contains('NON_VP8X_GPS_LEAK!')) {
        webpDefects.add(
          '_stripWebpMetadata returns raw bytes untouched when firstFourcc != "VP8X", leaking EXIF GPS chunk appended to a VP8/VP8L WebP!',
        );
      }

      expect(
        webpDefects,
        isEmpty,
        reason:
            'WebP sanitizer defects found (${webpDefects.length}):\n${webpDefects.join('\n')}',
      );
    });
  });

  group('2. Timezone Cross-Compatibility Audit (TimezoneHelper vs FastAPI resolve_verified_local_date)', () {
    test('Audits ALL 19 real-world UTC offsets on Earth against FastAPI backend resolve_verified_local_date', () async {
      // Every real-world UTC offset on Earth (standard + half-hour + 45-minute + DST extremes)
      final worldOffsets = <({int offsetMin, String osAbbrev, String region})>[
        (offsetMin: -720, osAbbrev: 'AoE', region: 'Baker Island (-12:00)'),
        (offsetMin: -600, osAbbrev: 'HST', region: 'Honolulu (-10:00)'),
        (offsetMin: -570, osAbbrev: 'MART', region: 'Marquesas Islands (-09:30)'),
        (offsetMin: -480, osAbbrev: 'PST', region: 'Los Angeles (-08:00)'),
        (offsetMin: -210, osAbbrev: 'NST', region: 'Newfoundland (-03:30)'),
        (offsetMin: 0, osAbbrev: 'UTC', region: 'London/UTC (+00:00)'),
        (offsetMin: 60, osAbbrev: 'CET', region: 'Berlin (+01:00)'),
        (offsetMin: 210, osAbbrev: 'IRST', region: 'Iran (+03:30)'),
        (offsetMin: 270, osAbbrev: 'AFT', region: 'Afghanistan (+04:30)'),
        (offsetMin: 330, osAbbrev: 'IST', region: 'India (+05:30)'),
        (offsetMin: 345, osAbbrev: '+0545', region: 'Nepal (+05:45)'),
        (offsetMin: 390, osAbbrev: 'MMT', region: 'Myanmar (+06:30)'),
        (offsetMin: 525, osAbbrev: 'ACWST', region: 'Eucla Australia (+08:45)'),
        (offsetMin: 570, osAbbrev: 'ACST', region: 'Adelaide/Darwin (+09:30)'),
        (offsetMin: 630, osAbbrev: 'ACDT', region: 'Adelaide DST (+10:30)'),
        (offsetMin: 720, osAbbrev: 'FJT', region: 'Fiji/Kamchatka (+12:00)'),
        (offsetMin: 765, osAbbrev: 'CHAST', region: 'Chatham Islands (+12:45)'),
        (offsetMin: 780, osAbbrev: 'TOT', region: 'Tonga/Samoa (+13:00)'),
        (offsetMin: 840, osAbbrev: 'LINT', region: 'Kiritimati (+14:00)'),
      ];

      // Sample timestamp: 2026-12-30T11:30:00Z
      // Note: At 11:30 UTC in December, real UTC+12:00 (Fiji/Kamchatka) is 2026-12-30 23:30,
      // whereas Pacific/Auckland (NZDT = UTC+13:00) is already 2026-12-31 00:30!
      final sampleUtc = DateTime.utc(2026, 12, 30, 11, 30);

      final pythonBin =
          '/Users/vedpatel/Documents/Startup/Flutter_Apps/Multiple_App/ToDo/ToDo-Backend/.venv/bin/python';
      final hasPython = await File(pythonBin).exists();

      final failures = <String>[];

      for (final item in worldOffsets) {
        final fakeClock = _FakeDeviceDateTime(
          utc: sampleUtc,
          timeZoneName: item.osAbbrev,
          offsetMinutes: item.offsetMin,
        );
        final resolvedIana = TimezoneHelper.resolveCanonicalIanaTimezone(
          fakeClock,
        );
        final expectedLocalDate = LocalQuestCatalog.formatIsoLocalDate(
          fakeClock,
        );

        if (hasPython) {
          final pyCode = '''
import json, sys
from datetime import datetime, UTC
sys.path.insert(0, '/Users/vedpatel/Documents/Startup/Flutter_Apps/Multiple_App/RedWhale/red_whale_backend')
from service.auth.timezone_utils import resolve_verified_local_date
from fastapi import HTTPException
try:
    d, label = resolve_verified_local_date(
        tz_name=${jsonEncode(resolvedIana)},
        tz_offset_minutes=${item.offsetMin},
        now_utc=datetime(2026, 12, 30, 11, 30, tzinfo=UTC),
    )
    print(json.dumps({"ok": True, "date": d.isoformat(), "label": label}))
except HTTPException as e:
    print(json.dumps({"ok": False, "status": e.status_code, "detail": e.detail}))
''';
          final proc = await Process.run(pythonBin, ['-c', pyCode]);
          final decoded =
              jsonDecode((proc.stdout as String).trim()) as Map<String, dynamic>;
          if (decoded['ok'] != true) {
            failures.add(
              '${item.region} [offset=${item.offsetMin}, abbrev=${item.osAbbrev}] -> TimezoneHelper returned "$resolvedIana" -> Backend REJECTED with HTTP ${decoded['status']}: ${decoded['detail']}',
            );
          } else if (decoded['date'] != expectedLocalDate) {
            failures.add(
              '${item.region} [offset=${item.offsetMin}, abbrev=${item.osAbbrev}] -> TimezoneHelper returned "$resolvedIana" -> Backend resolved wrong local date ${decoded['date']} instead of real local date $expectedLocalDate!',
            );
          }
        } else {
          // Pure-Dart mirror of backend resolve_verified_local_date
          final loc = tz.getLocation(resolvedIana);
          final localNow = tz.TZDateTime.from(sampleUtc, loc);
          final expectedMin = localNow.timeZoneOffset.inMinutes;
          if ((expectedMin - item.offsetMin).abs() > 60) {
            failures.add(
              '${item.region} [offset=${item.offsetMin}] -> TimezoneHelper returned "$resolvedIana" (expectedMin=$expectedMin) -> 400 Timezone header mismatch!',
            );
          } else if (LocalQuestCatalog.formatIsoLocalDate(localNow) !=
              expectedLocalDate) {
            failures.add(
              '${item.region} [offset=${item.offsetMin}] -> TimezoneHelper returned "$resolvedIana" -> Wrong local date!',
            );
          }
        }
      }

      expect(
        failures,
        isEmpty,
        reason:
            'TimezoneHelper vs FastAPI Backend incompatibilities found (${failures.length}/${worldOffsets.length} zones broken):\n${failures.join('\n')}',
      );
    });

    test('Verifies real package:timezone TZDateTime locations (Australia/Adelaide, America/St_Johns, Asia/Tehran, Pacific/Chatham) emit short abbreviations that TimezoneHelper mismaps to UTC', () {
      final realLocations = <String>[
        'Australia/Adelaide', // ACST (+570) / ACDT (+630)
        'Australia/Darwin', // ACST (+570)
        'America/St_Johns', // NST (-210) / NDT (-150)
        'Asia/Tehran', // +0330 (+210)
        'Asia/Kabul', // +0430 (+270)
        'Asia/Yangon', // +0630 (+390)
        'Australia/Eucla', // +0845 (+525)
        'Pacific/Chatham', // +1245 (+765) / +1345 (+825)
        'Pacific/Marquesas', // -0930 (-570)
      ];

      final brokenZones = <String>[];
      for (final locName in realLocations) {
        final loc = tz.getLocation(locName);
        final sample = tz.TZDateTime(loc, 2026, 6, 15, 12, 0);
        final resolved = TimezoneHelper.resolveCanonicalIanaTimezone(sample);
        final resolvedLoc = tz.getLocation(resolved);
        final resolvedOffset = tz.TZDateTime.from(
          sample.toUtc(),
          resolvedLoc,
        ).timeZoneOffset.inMinutes;
        final actualOffset = sample.timeZoneOffset.inMinutes;

        if ((resolvedOffset - actualOffset).abs() > 60) {
          brokenZones.add(
            '$locName (OS abbrev="${sample.timeZoneName}", offset=$actualOffset) -> TimezoneHelper returned "$resolved" (offset=$resolvedOffset)',
          );
        }
      }

      expect(
        brokenZones,
        isEmpty,
        reason:
            'Real half-hour & 45-min IANA locations broken in TimezoneHelper + NotificationService:\n${brokenZones.join('\n')}',
      );
    });
  });

  group('3. LocalQuestCatalog Parity, Pre-Epoch Negative Diffs, Leap Years & TaskModel Cache Round-Trip', () {
    test('All 34 LocalQuestCatalog entries have non-empty task & gentleTask with ":" separator, 3 distinct seedReflections, and match FastAPI task_list.py 100%', () async {
      final seenIds = <int>{};
      final epoch = DateTime.utc(2026, 1, 1);

      for (int day = 0; day < 34; day++) {
        final dt = epoch.add(Duration(days: day));
        final q = LocalQuestCatalog.questForLocalDate(dt);
        seenIds.add(q.taskId);
        expect(q.taskId, equals(day));
        expect(q.questDate, LocalQuestCatalog.formatIsoLocalDate(dt));

        // Primary task validation
        expect(q.task.trim(), isNotEmpty);
        expect(q.task, contains(':'));
        final taskParts = q.task.split(':');
        expect(taskParts.first.trim(), isNotEmpty);
        expect(taskParts.sublist(1).join(':').trim(), isNotEmpty);

        // Gentle task validation
        expect(q.gentleTask.trim(), isNotEmpty);
        expect(q.gentleTask, contains(':'));
        final gentleParts = q.gentleTask.split(':');
        expect(gentleParts.first.trim(), isNotEmpty);
        expect(gentleParts.sublist(1).join(':').trim(), isNotEmpty);

        // 3 seed reflections validation
        expect(q.seedReflections.length, 3);
        expect(q.seedReflections.toSet().length, 3);
        for (final r in q.seedReflections) {
          expect(r.trim(), isNotEmpty);
        }

        // Fallback wave pulse validation
        final pulse = LocalQuestCatalog.fallbackWavePulse(dt);
        expect(pulse.questDate, q.questDate);
        expect(pulse.completedCount, 4);
        expect(pulse.reflections.length, 3);
      }
      expect(seenIds.length, 34);

      // Test negative pre-epoch dates, leap days (2024-02-29 & 2028-02-29), and far-future (2035-12-31)
      final testDates = <DateTime>[
        DateTime(1970, 1, 1),
        DateTime(2024, 2, 29), // Pre-epoch leap day
        DateTime(2025, 11, 28), // -34 days before epoch -> taskId 0
        DateTime(2025, 12, 31), // -1 day before epoch -> taskId 33
        DateTime(2026, 1, 1), // Epoch -> taskId 0
        DateTime(2028, 2, 28),
        DateTime(2028, 2, 29), // Post-epoch leap day
        DateTime(2028, 3, 1),
        DateTime(2035, 12, 31), // Far future
      ];

      expect(
        LocalQuestCatalog.questForLocalDate(DateTime(2025, 12, 31)).taskId,
        33,
      );
      expect(
        LocalQuestCatalog.questForLocalDate(DateTime(2025, 11, 28)).taskId,
        0,
      );

      // Cross-verify every date directly against Python backend `quest_for_local_date`
      final pythonBin =
          '/Users/vedpatel/Documents/Startup/Flutter_Apps/Multiple_App/ToDo/ToDo-Backend/.venv/bin/python';
      if (await File(pythonBin).exists()) {
        final isoDates = testDates
            .map(LocalQuestCatalog.formatIsoLocalDate)
            .toList();
        final pyCode = '''
import json, sys
from datetime import date
sys.path.insert(0, '/Users/vedpatel/Documents/Startup/Flutter_Apps/Multiple_App/RedWhale/red_whale_backend')
from common.task_list import quest_for_local_date
out = {d: quest_for_local_date(date.fromisoformat(d)) for d in ${jsonEncode(isoDates)}}
print(json.dumps(out))
''';
        final proc = await Process.run(pythonBin, ['-c', pyCode]);
        final backendMap =
            jsonDecode((proc.stdout as String).trim()) as Map<String, dynamic>;

        for (final dt in testDates) {
          final iso = LocalQuestCatalog.formatIsoLocalDate(dt);
          final dartQuest = LocalQuestCatalog.questForLocalDate(dt);
          final pyQuest = backendMap[iso] as Map<String, dynamic>;
          expect(dartQuest.taskId, pyQuest['task_id'], reason: 'Date $iso');
          expect(dartQuest.task, pyQuest['task'], reason: 'Date $iso');
          expect(
            dartQuest.gentleTask,
            pyQuest['gentle_task'],
            reason: 'Date $iso',
          );
          expect(
            dartQuest.seedReflections,
            equals(List<String>.from(pyQuest['seed_reflections'] as List)),
            reason: 'Date $iso',
          );
        }
      }
    });

    test('TaskModel JSON cache round-trip preserves seedReflections for cached offline quests', () {
      final original = LocalQuestCatalog.questForLocalDate(
        DateTime(2026, 12, 30),
      );
      expect(original.seedReflections.length, 3);

      final roundTripped = TaskModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(jsonEncode(original.toJson()))),
      );
      expect(
        roundTripped.seedReflections,
        equals(original.seedReflections),
        reason:
            'DEFECT: TaskModel.toJson() & TaskModel.fromJson() drop `seedReflections`, wiping all 3 seed reflections to [] whenever _restoreCachedQuest loads a cached quest!',
      );
    });
  });

  group('4. OfflineSubmissionQueue, NotificationService & AuthProviderSignIn Cold-Restart Persistence', () {
    test('NotificationService persists morning/evening preferences and cancels/reschedules Evening Streak Rescue on daily quest completion', () async {
      final initial = await NotificationService.loadPreferences();
      expect(initial, equals((false, false)));

      await NotificationService.setMorningWaveEnabled(true);
      await NotificationService.setEveningStreakRescueEnabled(
        true,
        completedToday: false,
      );
      expect(
        await NotificationService.loadPreferences(),
        equals((true, true)),
      );
      expect(
        notificationCalls.where((c) => c.method == 'zonedSchedule').length,
        greaterThanOrEqualTo(2),
      );

      notificationCalls.clear();
      await NotificationService.onDailyQuestCompletedToday();
      // Must cancel ID 1002 and reschedule with skipToday: true (tomorrow)
      expect(
        notificationCalls.any(
          (c) =>
              c.method == 'cancel' &&
              (c.arguments == 1002 ||
                  (c.arguments is Map && (c.arguments as Map)['id'] == 1002)),
        ),
        isTrue,
      );
      expect(
        notificationCalls.any((c) => c.method == 'zonedSchedule'),
        isTrue,
      );
    });

    test('OfflineSubmissionQueue generates RFC-4122 UUID v4 keys, persists sanitized photos, deduplicates, and cleans up disk files', () async {
      final uuidRegex = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      final generated = <String>{};
      for (int i = 0; i < 500; i++) {
        final id = OfflineSubmissionQueue.generateIdempotencyUuid();
        expect(uuidRegex.hasMatch(id), isTrue, reason: 'Invalid UUID v4: $id');
        generated.add(id);
      }
      expect(generated.length, 500);

      final sanitized = MediaCompressor.stripExifAndValidateSync(
        _buildRichJpeg(),
      );
      final idem1 = OfflineSubmissionQueue.generateIdempotencyUuid();
      final savedPath1 = await OfflineSubmissionQueue.persistSanitizedPhotoForQueue(
        sanitized.bytes,
        idem1,
        sanitized.mimeType,
      );
      expect(savedPath1, isNotNull);
      expect(await File(savedPath1!).exists(), isTrue);

      await OfflineSubmissionQueue.enqueue(
        PendingWaveSubmission(
          idempotencyKey: idem1,
          questDate: '2026-12-29',
          taskId: 4,
          taskText: 'Analog puzzle break: Solve a crossword.',
          completedAtUtc: '2026-12-29T18:00:00Z',
          ianaTimezone: 'UTC',
          tzOffsetMinutes: 0,
          reflectionNote: 'Solved a Sudoku offline in the park.',
          usedGentleSwap: false,
          localMediaPath: savedPath1,
          mimeType: 'image/jpeg',
        ),
      );

      final loaded = await OfflineSubmissionQueue.loadAll();
      expect(loaded.length, 1);
      expect(loaded.first.idempotencyKey, idem1);
      expect(loaded.first.localMediaPath, savedPath1);

      await OfflineSubmissionQueue.removeByIdempotencyKey(idem1);
      expect(await OfflineSubmissionQueue.loadAll(), isEmpty);
      expect(await File(savedPath1).exists(), isFalse);
    });

    test('OfflineSubmissionQueue.enqueue replacing same questDate must delete superseded photo file on disk instead of leaking orphan files', () async {
      final sanitized = MediaCompressor.stripExifAndValidateSync(
        _buildRichJpeg(),
      );
      final idemOld = OfflineSubmissionQueue.generateIdempotencyUuid();
      final pathOld = await OfflineSubmissionQueue.persistSanitizedPhotoForQueue(
        sanitized.bytes,
        idemOld,
        'image/jpeg',
      );
      expect(pathOld, isNotNull);
      expect(await File(pathOld!).exists(), isTrue);

      await OfflineSubmissionQueue.enqueue(
        PendingWaveSubmission(
          idempotencyKey: idemOld,
          questDate: '2026-12-30',
          taskId: 1,
          taskText: 'First offline attempt',
          completedAtUtc: '2026-12-30T10:00:00Z',
          ianaTimezone: 'UTC',
          tzOffsetMinutes: 0,
          reflectionNote: 'First photo',
          localMediaPath: pathOld,
          mimeType: 'image/jpeg',
        ),
      );

      final idemNew = OfflineSubmissionQueue.generateIdempotencyUuid();
      final pathNew = await OfflineSubmissionQueue.persistSanitizedPhotoForQueue(
        sanitized.bytes,
        idemNew,
        'image/jpeg',
      );
      await OfflineSubmissionQueue.enqueue(
        PendingWaveSubmission(
          idempotencyKey: idemNew,
          questDate: '2026-12-30', // Same questDate replaces idemOld
          taskId: 1,
          taskText: 'Updated offline attempt',
          completedAtUtc: '2026-12-30T10:05:00Z',
          ianaTimezone: 'UTC',
          tzOffsetMinutes: 0,
          reflectionNote: 'Second photo',
          localMediaPath: pathNew,
          mimeType: 'image/jpeg',
        ),
      );

      final all = await OfflineSubmissionQueue.loadAll();
      expect(all.length, 1);
      expect(all.first.idempotencyKey, idemNew);
      expect(
        await File(pathOld).exists(),
        isFalse,
        reason:
            'DEFECT: OfflineSubmissionQueue.enqueue removes superseded entries for the same questDate without deleting their `localMediaPath` photo file on disk!',
      );
    });

    test('Guest Mode Cold-Restart Persistence: Gentle Swap completion, Sanctuary unlocks, History, and null activeCompanion unequip round-trip', () async {
      final now = DateTime.now();
      final yesterdayIso = LocalQuestCatalog.formatIsoLocalDate(
        now.subtract(const Duration(days: 1)),
      );

      // Seed Guest with 29 prior Fish Coins & 29-day streak through yesterday
      SharedPreferences.setMockInitialValues({
        'redwhale_is_guest_v2': true,
        'redwhale_guest_state_v2': jsonEncode({
          'credits': 29,
          'streak': 29,
          'max_streak': 29,
          'buoy_shields': 0,
          'unlocked_themes': ['classic_deep'],
          'active_theme': 'classic_deep',
          'unlocked_companions': <String>[],
          'active_companion': null,
          'last_completed_local_date': yesterdayIso,
          'guest_history': <Map<String, dynamic>>[],
        }),
      });

      final auth1 = AuthProviderSignIn();
      await auth1.bootstrap();
      expect(auth1.isGuest, isTrue);
      expect(auth1.authProviderKind, 'guest');
      expect(auth1.curTaskStatus, 'NOT_DONE');
      expect(auth1.credits, 29);
      expect(auth1.streak, 29);

      // Complete TODAY'S wave using Gentle Swap + reflection -> 30 Fish Coins & 30-day streak!
      final todayQuest = LocalQuestCatalog.questForLocalDate(now);
      await auth1.recordLocalOrOfflineCompletion(
        idempotencyKey: 'guest-today-wave',
        quest: todayQuest,
        reflectionNote: 'Watched rain from my window with hot ginger tea.',
        usedGentleSwap: true,
        gentleReason: 'Rainy or extreme weather',
        enqueueForServerSync: false,
      );

      expect(auth1.credits, 30);
      expect(auth1.streak, 30);
      expect(auth1.maxStreak, 30);
      expect(auth1.curTaskStatus, 'DONE');
      expect(auth1.guestHistory.first.usedGentleSwap, isTrue);
      expect(auth1.guestHistory.first.task, todayQuest.gentleTask);
      expect(
        auth1.guestHistory.first.details,
        'Watched rain from my window with hot ginger tea.',
      );

      // Unlock Sanctuary Theme (10), Companion (15), and Buoy Shield (5) = 30 coins spent -> 0 remaining
      await auth1.unlockSanctuaryItem(
        itemType: 'theme',
        itemId: 'sunlight_coral',
        cost: 10,
      );
      await auth1.unlockSanctuaryItem(
        itemType: 'companion',
        itemId: 'sea_turtle',
        cost: 15,
      );
      await auth1.unlockSanctuaryItem(
        itemType: 'buoy_shield',
        itemId: 'buoy_shield',
        cost: 5,
      );

      expect(auth1.credits, 0);
      expect(auth1.buoyShields, 1);
      expect(auth1.activeTheme, 'sunlight_coral');
      expect(auth1.unlockedThemes, contains('sunlight_coral'));
      expect(auth1.activeCompanion, 'sea_turtle');
      expect(auth1.unlockedCompanions, contains('sea_turtle'));

      // COLD RESTART #1: Brand-new AuthProviderSignIn() + bootstrap()
      final authCold1 = AuthProviderSignIn();
      await authCold1.bootstrap();

      expect(authCold1.isGuest, isTrue);
      expect(authCold1.authProviderKind, 'guest');
      expect(authCold1.credits, 0);
      expect(authCold1.streak, 30);
      expect(authCold1.maxStreak, 30);
      expect(authCold1.buoyShields, 1);
      expect(authCold1.curTaskStatus, 'DONE');
      expect(authCold1.activeTheme, 'sunlight_coral');
      expect(
        authCold1.unlockedThemes,
        containsAll(['classic_deep', 'sunlight_coral']),
      );
      expect(authCold1.activeCompanion, 'sea_turtle');
      expect(authCold1.unlockedCompanions, contains('sea_turtle'));
      expect(authCold1.guestHistory.length, 1);
      expect(authCold1.guestHistory.first.usedGentleSwap, isTrue);
      expect(
        authCold1.guestHistory.first.details,
        'Watched rain from my window with hot ginger tea.',
      );

      final mergePayload = authCold1.buildPendingGuestMergePayload();
      expect(mergePayload, isNotNull);
      expect(mergePayload!['used_gentle_swap'], isTrue);
      expect(mergePayload['gentle_reason'], 'Rainy or extreme weather');
      expect(
        mergePayload['reflection_note'],
        'Watched rain from my window with hot ginger tea.',
      );

      // UNEQUIP activeCompanion (both `null` and `'none'`) -> COLD RESTART #2:
      // Verify `_restoreLocalProfileSnapshot` restores actual Dart `null`, NOT literal string `"null"`!
      await authCold1.equipSanctuaryItem(itemType: 'companion', itemId: null);
      expect(authCold1.activeCompanion, isNull);

      final prefsAfterUnequip = await SharedPreferences.getInstance();
      expect(
        prefsAfterUnequip.getString('redwhale_guest_state_v2'),
        contains('"active_companion":null'),
      );

      final authCold2 = AuthProviderSignIn();
      await authCold2.bootstrap();
      expect(authCold2.activeCompanion, isNull);
      expect(authCold2.activeCompanion, isNot(equals('null')));
      expect(authCold2.activeCompanion, isNot(equals('none')));

      // Re-equip 'sea_turtle' then unequip using `'none'` sentinel
      await authCold2.equipSanctuaryItem(
        itemType: 'companion',
        itemId: 'sea_turtle',
      );
      expect(authCold2.activeCompanion, 'sea_turtle');
      await authCold2.equipSanctuaryItem(itemType: 'companion', itemId: 'none');
      final authCold3 = AuthProviderSignIn();
      await authCold3.bootstrap();
      expect(authCold3.activeCompanion, isNull);
    });

    test('Midnight-crossing quest completion: recordLocalOrOfflineCompletion must compute streak delta from quest.questDate, not DateTime.now()', () async {
      final now = DateTime.now();
      final twoDaysAgoIso = LocalQuestCatalog.formatIsoLocalDate(
        now.subtract(const Duration(days: 2)),
      );
      final yesterdayQuest = LocalQuestCatalog.questForLocalDate(
        now.subtract(const Duration(days: 1)),
      );

      // User opened app at 11:58 PM yesterday with streak=5 (last completed 2 days ago) and taps submit at 12:01 AM
      SharedPreferences.setMockInitialValues({
        'redwhale_email_jwt_v2': 'offline-jwt',
        'redwhale_guest_state_v2': jsonEncode({
          'credits': 5,
          'streak': 5,
          'max_streak': 5,
          'buoy_shields': 0,
          'last_completed_local_date': twoDaysAgoIso,
        }),
      });

      final session = AuthProviderSignIn();
      await session.bootstrap();
      expect(session.streak, equals(5));

      await session.recordLocalOrOfflineCompletion(
        idempotencyKey: OfflineSubmissionQueue.generateIdempotencyUuid(),
        quest: yesterdayQuest,
        reflectionNote: 'Finished wave just after midnight!',
        usedGentleSwap: false,
        enqueueForServerSync: false,
      );

      expect(
        session.streak,
        equals(6),
        reason:
            'DEFECT in AuthProviderSignIn.recordLocalOrOfflineCompletion (lines 436-440): '
            'Computes day delta against DateTime.now() instead of quest.questDate, falsely resetting streak=5 back to 1!',
      );
    });

    test('Adversarial Sanctuary Audit: Guest cannot equip locked companion for free and negative cost cannot mint coins', () async {
      final defects = <String>[];
      final guest = AuthProviderSignIn();
      await guest.enterGuestMode();
      expect(guest.credits, 0);
      expect(guest.unlockedCompanions, isEmpty);

      // 1. Attempt to equip a LOCKED companion ('manta_ray') with 0 coins & unlockedCompanions == []
      try {
        await guest.equipSanctuaryItem(
          itemType: 'companion',
          itemId: 'manta_ray',
        );
      } on ApiException {
        // Expected rejection
      }
      if (guest.activeCompanion != null) {
        defects.add(
          'AuthProviderSignIn.equipSanctuaryItem allowed Guest with 0 coins to equip locked Reef Companion "${guest.activeCompanion}" without checking `_unlockedCompanions.contains(itemId)`!',
        );
      }

      // 2. Attempt negative cost exploit
      try {
        await guest.unlockSanctuaryItem(
          itemType: 'theme',
          itemId: 'exploit_theme',
          cost: -999,
        );
      } on ApiException {
        // Expected rejection
      }
      if (guest.credits > 0) {
        defects.add(
          'AuthProviderSignIn.unlockSanctuaryItem accepted negative `cost` (-999) and minted ${guest.credits} free Fish Coins!',
        );
      }

      expect(
        defects,
        isEmpty,
        reason:
            'Guest Sanctuary defects found (${defects.length}):\n${defects.join('\n')}',
      );
    });

    test('Adversarial Sanctuary Audit: Re-selecting an already-unlocked theme via unlockSanctuaryItem when credits == 0 must succeed (parity with backend sanctuary_service.py)', () async {
      final guest = AuthProviderSignIn();
      await guest.enterGuestMode();
      final now = DateTime.now();
      for (int i = 10; i >= 1; i--) {
        final d = now.subtract(Duration(days: i));
        await guest.recordLocalOrOfflineCompletion(
          idempotencyKey: 'seed-$i',
          quest: LocalQuestCatalog.questForLocalDate(d),
          reflectionNote: 'Note $i',
          usedGentleSwap: false,
          enqueueForServerSync: false,
        );
      }
      expect(guest.credits, 10);

      // Spend all 10 coins unlocking 'sunlight_coral'
      await guest.unlockSanctuaryItem(
        itemType: 'theme',
        itemId: 'sunlight_coral',
        cost: 10,
      );
      expect(guest.credits, 0);

      // Switch back to 'classic_deep'
      await guest.equipSanctuaryItem(itemType: 'theme', itemId: 'classic_deep');
      expect(guest.activeTheme, 'classic_deep');

      // Calling unlockSanctuaryItem on ALREADY-unlocked 'sunlight_coral' at 0 coins
      // Backend checks `if item_id in unlocked:` BEFORE `if coins < cost:`!
      await guest.unlockSanctuaryItem(
        itemType: 'theme',
        itemId: 'sunlight_coral',
        cost: 10,
      );
      expect(guest.activeTheme, 'sunlight_coral');
    });

    test('Adversarial Guest-Merge Audit: buildPendingGuestMergePayload idempotency_key must not collide across distinct Guest users converting on the same calendar day', () async {
      // Simulate Guest User A on Device 1
      final guestA = AuthProviderSignIn();
      await guestA.enterGuestMode();
      await guestA.recordLocalOrOfflineCompletion(
        idempotencyKey: OfflineSubmissionQueue.generateIdempotencyUuid(),
        quest: LocalQuestCatalog.questForLocalDate(),
        reflectionNote: 'Guest A first wave',
        usedGentleSwap: false,
        enqueueForServerSync: false,
      );
      final payloadA = guestA.buildPendingGuestMergePayload()!;

      // Simulate Guest User B on Device 2 on the same calendar day
      SharedPreferences.setMockInitialValues({});
      final guestB = AuthProviderSignIn();
      await guestB.enterGuestMode();
      await guestB.recordLocalOrOfflineCompletion(
        idempotencyKey: OfflineSubmissionQueue.generateIdempotencyUuid(),
        quest: LocalQuestCatalog.questForLocalDate(),
        reflectionNote: 'Guest B first wave',
        usedGentleSwap: false,
        enqueueForServerSync: false,
      );
      final payloadB = guestB.buildPendingGuestMergePayload()!;

      expect(
        payloadA['idempotency_key'],
        isNot(equals(payloadB['idempotency_key'])),
        reason:
            'CRITICAL DEFECT: buildPendingGuestMergePayload() hardcodes `"guest-merge-\$todayIso"` with zero UUID/user entropy! Because `task_submission_collection` enforces a global `unique=True` index on `idempotency_key` (mongo_db.py:236), EVERY 2nd+ Guest user on Earth converting to an account on the same day hits DuplicateKeyError and loses their streak & Fish Coin!',
      );
    });

    test('Adversarial Sign-Out Privacy Audit: signOut() must purge OfflineSubmissionQueue so User A offline wave/photo never leaks into User B account', () async {
      final auth = AuthProviderSignIn();
      await auth.applyAuthenticatedUser(
        idToken: 'fake.jwt.userA',
        providerKind: 'email',
        userInfo: const UserModel(
          uid: 'email_user_a',
          email: 'usera@example.com',
          displayName: 'User A',
          fishCoins: 5,
          streak: 3,
          maxStreak: 3,
          curTaskId: 1,
          curTaskStatus: 'NOT_DONE',
        ),
      );

      // User A completes today's quest offline with photo + private reflection note
      final cleanJpeg = MediaCompressor.stripExifAndValidateSync(
        _buildRichJpeg(),
      );
      await auth.recordLocalOrOfflineCompletion(
        idempotencyKey: OfflineSubmissionQueue.generateIdempotencyUuid(),
        quest: LocalQuestCatalog.questForLocalDate(),
        reflectionNote: 'User A confidential journal entry',
        usedGentleSwap: false,
        sanitizedPhotoBytes: cleanJpeg.bytes,
        photoMimeType: cleanJpeg.mimeType,
        enqueueForServerSync: true,
      );
      expect((await OfflineSubmissionQueue.loadAll()).length, 1);

      // User A signs out of the shared device
      await auth.signOut();

      final leftoverQueue = await OfflineSubmissionQueue.loadAll();
      expect(
        leftoverQueue,
        isEmpty,
        reason:
            'CRITICAL PRIVACY DEFECT: AuthProviderSignIn.signOut() does NOT clear OfflineSubmissionQueue (or `_kGuestStateKey`)! When User B signs in on the same device, `applyAuthenticatedUser -> flushOfflineQueue()` uploads User A\'s private photo & reflection note into User B\'s account!',
      );
    });
  });
}
