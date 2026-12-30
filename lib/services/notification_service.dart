import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'timezone_helper.dart';

/// Manages opt-in Morning Wave (9:00 AM) & Evening Streak Rescue (8:30 PM) reminders
/// using the monochrome `@drawable/ic_stat_whale` vector icon.
/// Automatically cancels tonight's 8:30 PM Evening Streak Rescue alert when today's quest is completed!
class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int _morningWaveId = 1001;
  static const int _eveningRescueId = 1002;

  static const String _prefMorningKey = 'redwhale_notify_morning_v2';
  static const String _prefEveningKey = 'redwhale_notify_evening_v2';

  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized || kIsWeb) return;
    try {
      tz_data.initializeTimeZones();
      final iana = TimezoneHelper.resolveCanonicalIanaTimezone();
      try {
        tz.setLocalLocation(tz.getLocation(iana));
      } catch (_) {
        tz.setLocalLocation(tz.UTC);
      }

      const androidInit = AndroidInitializationSettings('ic_stat_whale');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      await _plugin.initialize(
        const InitializationSettings(
          android: androidInit,
          iOS: darwinInit,
          macOS: darwinInit,
        ),
      );
      _initialized = true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('NotificationService init skipped: $e');
      }
    }
  }

  static Future<(bool morning, bool evening)> loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      prefs.getBool(_prefMorningKey) ?? false,
      prefs.getBool(_prefEveningKey) ?? false,
    );
  }

  static Future<bool> requestPermissionsIfNeeded() async {
    if (kIsWeb) return false;
    await init();
    try {
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidImpl != null) {
        final granted = await androidImpl.requestNotificationsPermission();
        return granted ?? true;
      }
      final iosImpl = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (iosImpl != null) {
        final granted = await iosImpl.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      final macImpl = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      if (macImpl != null) {
        final granted = await macImpl.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setMorningWaveEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefMorningKey, enabled);
    await init();
    if (!_initialized) return;

    if (!enabled) {
      await _plugin.cancel(_morningWaveId);
      return;
    }

    await requestPermissionsIfNeeded();
    await _scheduleDailyAt(
      id: _morningWaveId,
      hour: 9,
      minute: 0,
      title: "Today's Red Whale Wave Is Ready",
      body: 'Press & hold the Red Whale for your mindful real-world quest.',
      skipToday: false,
    );
  }

  static Future<void> setEveningStreakRescueEnabled(
    bool enabled, {
    bool completedToday = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefEveningKey, enabled);
    await init();
    if (!_initialized) return;

    if (!enabled) {
      await _plugin.cancel(_eveningRescueId);
      return;
    }

    await requestPermissionsIfNeeded();
    await _scheduleDailyAt(
      id: _eveningRescueId,
      hour: 20,
      minute: 30,
      title: 'Evening Streak Rescue',
      body:
          '3.5 hours left until local midnight! Need a Gentle Wave swap tonight?',
      skipToday: completedToday,
    );
  }

  /// Called immediately upon completing today's quest so the user is NEVER nagged at 8:30 PM tonight!
  static Future<void> onDailyQuestCompletedToday() async {
    final (_, eveningEnabled) = await loadPreferences();
    if (!eveningEnabled) return;
    await init();
    if (!_initialized) return;

    await _plugin.cancel(_eveningRescueId);
    await _scheduleDailyAt(
      id: _eveningRescueId,
      hour: 20,
      minute: 30,
      title: 'Evening Streak Rescue',
      body:
          '3.5 hours left until local midnight! Need a Gentle Wave swap tonight?',
      skipToday: true,
    );
  }

  static Future<void> _scheduleDailyAt({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required bool skipToday,
  }) async {
    try {
      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );
      if (skipToday || !scheduled.isAfter(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'redwhale_daily_ritual',
          'Daily Wave & Streak Rescue',
          channelDescription:
              'Gentle morning unlock and evening streak-rescue reminders.',
          icon: 'ic_stat_whale',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      );

      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Notification schedule skipped: $e');
      }
    }
  }
}
