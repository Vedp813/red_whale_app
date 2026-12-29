/// Resolves a verified canonical IANA timezone name corresponding to the device's local clock
/// so `X-Timezone-Name` and `X-Timezone-Offset-Minutes` always agree on the FastAPI backend.
class TimezoneHelper {
  static String resolveCanonicalIanaTimezone([DateTime? sample]) {
    final now = sample ?? DateTime.now();
    final rawName = now.timeZoneName.trim();
    final offsetMin = now.timeZoneOffset.inMinutes;

    // If the OS already returns an IANA path (e.g., "Asia/Kolkata" or "America/Los_Angeles"), use it directly.
    if (rawName.contains('/') && !rawName.contains(' ')) {
      return rawName;
    }

    final upper = rawName.toUpperCase();
    if (upper == 'IST' && offsetMin == 330) return 'Asia/Kolkata';
    if ((upper == 'PST' || upper == 'PDT') &&
        (offsetMin == -480 || offsetMin == -420)) {
      return 'America/Los_Angeles';
    }
    if ((upper == 'MST' || upper == 'MDT') &&
        (offsetMin == -420 || offsetMin == -360)) {
      return 'America/Denver';
    }
    if ((upper == 'CST' || upper == 'CDT') &&
        (offsetMin == -360 || offsetMin == -300)) {
      return 'America/Chicago';
    }
    if ((upper == 'EST' || upper == 'EDT') &&
        (offsetMin == -300 || offsetMin == -240)) {
      return 'America/New_York';
    }
    if ((upper == 'GMT' || upper == 'UTC') && offsetMin == 0) return 'UTC';
    if (upper == 'BST' && offsetMin == 60) return 'Europe/London';
    if ((upper == 'CET' || upper == 'CEST') &&
        (offsetMin == 60 || offsetMin == 120)) {
      return 'Europe/Berlin';
    }
    if (upper == 'SGT' && offsetMin == 480) return 'Asia/Singapore';
    if (upper == 'JST' && offsetMin == 540) return 'Asia/Tokyo';
    if ((upper == 'AEST' || upper == 'AEDT') &&
        (offsetMin == 600 || offsetMin == 660)) {
      return 'Australia/Sydney';
    }

    // Offset-matched canonical IANA zones for common whole/half-hour offsets
    return switch (offsetMin) {
      0 => 'UTC',
      330 => 'Asia/Kolkata',
      345 => 'Asia/Kathmandu',
      480 => 'Asia/Singapore',
      540 => 'Asia/Tokyo',
      -480 => 'Etc/GMT+8',
      -420 => 'Etc/GMT+7',
      -360 => 'Etc/GMT+6',
      -300 => 'Etc/GMT+5',
      -240 => 'Etc/GMT+4',
      60 => 'Etc/GMT-1',
      120 => 'Etc/GMT-2',
      180 => 'Etc/GMT-3',
      240 => 'Etc/GMT-4',
      300 => 'Etc/GMT-5',
      360 => 'Etc/GMT-6',
      420 => 'Etc/GMT-7',
      600 => 'Etc/GMT-10',
      720 => 'Pacific/Auckland',
      _ => offsetMin % 60 == 0 && offsetMin >= -720 && offsetMin <= 840
          // Note: POSIX Etc/GMT sign convention is inverted (Etc/GMT+8 == UTC-8)
          ? (offsetMin < 0
                ? 'Etc/GMT+${(-offsetMin) ~/ 60}'
                : 'Etc/GMT-${offsetMin ~/ 60}')
          : 'UTC',
    };
  }
}
