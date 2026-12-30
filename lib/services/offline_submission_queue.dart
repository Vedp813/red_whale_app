import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PendingWaveSubmission {
  final String idempotencyKey;
  final String questDate;
  final int taskId;
  final String taskText;
  final String completedAtUtc;
  final String ianaTimezone;
  final int tzOffsetMinutes;
  final String reflectionNote;
  final bool usedGentleSwap;
  final String? gentleReason;
  final bool shareAnonymously;
  final String? localMediaPath;
  final String? mimeType;

  const PendingWaveSubmission({
    required this.idempotencyKey,
    required this.questDate,
    required this.taskId,
    required this.taskText,
    required this.completedAtUtc,
    required this.ianaTimezone,
    required this.tzOffsetMinutes,
    required this.reflectionNote,
    this.usedGentleSwap = false,
    this.gentleReason,
    this.shareAnonymously = true,
    this.localMediaPath,
    this.mimeType,
  });

  factory PendingWaveSubmission.fromJson(Map<String, dynamic> json) {
    return PendingWaveSubmission(
      idempotencyKey: (json['idempotency_key'] ?? '').toString(),
      questDate: (json['quest_date'] ?? '').toString(),
      taskId: (json['task_id'] is num) ? (json['task_id'] as num).toInt() : 0,
      taskText: (json['task_text'] ?? '').toString(),
      completedAtUtc: (json['completed_at_utc'] ?? '').toString(),
      ianaTimezone: (json['iana_timezone'] ?? 'UTC').toString(),
      tzOffsetMinutes: (json['tz_offset_minutes'] is num)
          ? (json['tz_offset_minutes'] as num).toInt()
          : 0,
      reflectionNote: (json['reflection_note'] ?? '').toString(),
      usedGentleSwap: json['used_gentle_swap'] == true,
      gentleReason: json['gentle_reason']?.toString(),
      shareAnonymously: json['share_anonymously'] != false,
      localMediaPath: json['local_media_path']?.toString(),
      mimeType: json['mime_type']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'idempotency_key': idempotencyKey,
    'quest_date': questDate,
    'task_id': taskId,
    'task_text': taskText,
    'completed_at_utc': completedAtUtc,
    'iana_timezone': ianaTimezone,
    'tz_offset_minutes': tzOffsetMinutes,
    'reflection_note': reflectionNote,
    'used_gentle_swap': usedGentleSwap,
    'gentle_reason': gentleReason,
    'share_anonymously': shareAnonymously,
    'local_media_path': localMediaPath,
    'mime_type': mimeType,
  };
}

/// Persists outdoor quest completions locally when signal drops, awarding optimistic
/// streaks & Fish Coins immediately and syncing idempotently once back online.
class OfflineSubmissionQueue {
  static const String _prefsKey = 'redwhale_pending_wave_queue_v2';

  static String generateIdempotencyUuid() {
    final rng = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).toList();
    return '${h.sublist(0, 4).join()}-${h.sublist(4, 6).join()}-'
        '${h.sublist(6, 8).join()}-${h.sublist(8, 10).join()}-${h.sublist(10, 16).join()}';
  }

  static Future<String?> persistSanitizedPhotoForQueue(
    Uint8List sanitizedBytes,
    String idempotencyKey,
    String mimeType,
  ) async {
    if (kIsWeb || sanitizedBytes.isEmpty) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final queueDir = Directory('${dir.path}/pending_waves');
      if (!await queueDir.exists()) {
        await queueDir.create(recursive: true);
      }
      final ext = mimeType == 'image/webp'
          ? 'webp'
          : (mimeType == 'image/png' ? 'png' : 'jpg');
      final file = File('${queueDir.path}/$idempotencyKey.$ext');
      await file.writeAsBytes(sanitizedBytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  static Future<List<PendingWaveSubmission>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return list
          .whereType<Map>()
          .map(
            (e) => PendingWaveSubmission.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> enqueue(PendingWaveSubmission item) async {
    final all = await loadAll();
    for (final existing in all) {
      final isEvicted =
          existing.idempotencyKey == item.idempotencyKey ||
          existing.questDate == item.questDate;
      if (isEvicted &&
          !kIsWeb &&
          existing.localMediaPath != null &&
          existing.localMediaPath != item.localMediaPath) {
        try {
          final f = File(existing.localMediaPath!);
          if (await f.exists()) {
            await f.delete();
          }
        } catch (_) {}
      }
    }
    all.removeWhere(
      (e) =>
          e.idempotencyKey == item.idempotencyKey ||
          e.questDate == item.questDate,
    );
    all.add(item);
    await _saveAll(all);
  }

  static Future<void> removeByIdempotencyKey(String idempotencyKey) async {
    final all = await loadAll();
    PendingWaveSubmission? removed;
    for (final e in all) {
      if (e.idempotencyKey == idempotencyKey) {
        removed = e;
        break;
      }
    }
    all.removeWhere((e) => e.idempotencyKey == idempotencyKey);
    await _saveAll(all);

    if (!kIsWeb && removed?.localMediaPath != null) {
      try {
        final f = File(removed!.localMediaPath!);
        if (await f.exists()) {
          await f.delete();
        }
      } catch (_) {}
    }
  }

  static Future<void> clearAll() async {
    final all = await loadAll();
    for (final item in all) {
      if (!kIsWeb && item.localMediaPath != null) {
        try {
          final f = File(item.localMediaPath!);
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
  }

  static Future<void> _saveAll(List<PendingWaveSubmission> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }
}
