import 'dart:io';

import 'package:flutter/foundation.dart';

/// Fast, non-blocking reachability probe used before invoking Google Play Services sign-in
/// or syncing outdoor offline quest queues. Prevents GMS's stark white ErrorActivity when offline.
class ConnectivityHelper {
  /// Optional deterministic reachability override for offline/online E2E testing.
  static bool? debugConnectivityOverride;

  static Future<bool> hasInternetConnection({
    Duration timeout = const Duration(milliseconds: 1800),
  }) async {
    if (debugConnectivityOverride != null) {
      return debugConnectivityOverride!;
    }
    if (kIsWeb) return true;
    try {
      final result = await InternetAddress.lookup(
        'google.com',
      ).timeout(timeout);
      if (result.isNotEmpty && result.first.rawAddress.isNotEmpty) {
        return true;
      }
    } catch (_) {}

    try {
      final fallback = await InternetAddress.lookup(
        'cloudflare.com',
      ).timeout(timeout);
      return fallback.isNotEmpty && fallback.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
