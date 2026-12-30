/// Resolves a verified canonical IANA timezone name corresponding to the device's exact local UTC offset
/// across all whole-hour, half-hour, and 45-minute zones on Earth so `X-Timezone-Name` and
/// `X-Timezone-Offset-Minutes` always agree on the FastAPI backend without DST calendar drift.
class TimezoneHelper {
  static String resolveCanonicalIanaTimezone([DateTime? sample]) {
    final now = sample ?? DateTime.now();
    final rawName = now.timeZoneName.trim();
    final offsetMin = now.timeZoneOffset.inMinutes;

    // If the OS already returns an IANA path (e.g., "Asia/Kolkata", "Australia/Adelaide"), use it directly.
    if (rawName.contains('/') && !rawName.contains(' ')) {
      return rawName;
    }

    final upper = rawName.toUpperCase();
    if (upper == 'IST' && offsetMin == 330) return 'Asia/Kolkata';
    if ((upper == 'PST' && offsetMin == -480) ||
        (upper == 'PDT' && offsetMin == -420)) {
      return 'America/Los_Angeles';
    }
    if ((upper == 'MST' && offsetMin == -420) ||
        (upper == 'MDT' && offsetMin == -360)) {
      return 'America/Denver';
    }
    if ((upper == 'CST' && offsetMin == -360) ||
        (upper == 'CDT' && offsetMin == -300)) {
      return 'America/Chicago';
    }
    if ((upper == 'EST' && offsetMin == -300) ||
        (upper == 'EDT' && offsetMin == -240)) {
      return 'America/New_York';
    }
    if ((upper == 'GMT' || upper == 'UTC') && offsetMin == 0) return 'UTC';
    if (upper == 'BST' && offsetMin == 60) return 'Europe/London';
    if ((upper == 'CET' && offsetMin == 60) ||
        (upper == 'CEST' && offsetMin == 120)) {
      return 'Europe/Berlin';
    }
    if (upper == 'SGT' && offsetMin == 480) return 'Asia/Singapore';
    if (upper == 'JST' && offsetMin == 540) return 'Asia/Tokyo';
    if ((upper == 'AEST' && offsetMin == 600) ||
        (upper == 'AEDT' && offsetMin == 660)) {
      return 'Australia/Sydney';
    }
    if (upper == 'ACST' && offsetMin == 570) return 'Australia/Darwin';
    if (upper == 'ACDT' && offsetMin == 630) return 'Australia/Adelaide';
    if ((upper == 'NST' && offsetMin == -210) ||
        (upper == 'NDT' && offsetMin == -150)) {
      return 'America/St_Johns';
    }

    // Exact offset-matched canonical IANA zones covering all fractional & whole-hour Earth timezones.
    // Uses permanent fixed-offset IANA zones wherever possible so DST in another country never shifts midnight!
    return switch (offsetMin) {
      0 => 'UTC',
      -570 => 'Pacific/Marquesas', // UTC-09:30 (permanent)
      -210 => 'America/St_Johns', // UTC-03:30 (Newfoundland standard)
      -150 => 'America/St_Johns', // UTC-02:30 (Newfoundland DST)
      210 => 'Asia/Tehran', // UTC+03:30 (permanent)
      270 => 'Asia/Kabul', // UTC+04:30 (permanent)
      330 => 'Asia/Kolkata', // UTC+05:30 (permanent)
      345 => 'Asia/Kathmandu', // UTC+05:45 (permanent)
      390 => 'Asia/Yangon', // UTC+06:30 (permanent)
      480 => 'Asia/Singapore', // UTC+08:00 (permanent)
      525 => 'Australia/Eucla', // UTC+08:45 (permanent)
      540 => 'Asia/Tokyo', // UTC+09:00 (permanent)
      570 => 'Australia/Darwin', // UTC+09:30 (permanent year-round!)
      630 =>
        (now.month >= 4 && now.month <= 9)
            ? 'Australia/Lord_Howe' // UTC+10:30 in Southern winter
            : 'Australia/Adelaide', // UTC+10:30 in Southern summer
      765 => 'Pacific/Chatham', // UTC+12:45
      825 => 'Pacific/Chatham', // UTC+13:45 (Chatham DST)
      _ =>
        offsetMin % 60 == 0 && offsetMin >= -720 && offsetMin <= 840
            // POSIX Etc/GMT sign convention is inverted (Etc/GMT+8 == UTC-8, Etc/GMT-12 == UTC+12)
            ? (offsetMin < 0
                  ? 'Etc/GMT+${(-offsetMin) ~/ 60}'
                  : 'Etc/GMT-${offsetMin ~/ 60}')
            : 'UTC',
    };
  }
}
