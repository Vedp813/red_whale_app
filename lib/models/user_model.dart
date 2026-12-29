class UserModel {
  final String uid;
  final String? email;
  final String? displayName;
  final int fishCoins;
  final int streak;
  final int maxStreak;
  final int buoyShields;
  final List<String> unlockedThemes;
  final String activeTheme;
  final List<String> unlockedCompanions;
  final String? activeCompanion;
  final int curTaskId;
  final String curTaskStatus;
  final String? curTaskLocalDate;
  final DateTime? lastUnlockDate;

  const UserModel({
    required this.uid,
    this.email,
    this.displayName,
    required this.fishCoins,
    required this.streak,
    required this.maxStreak,
    this.buoyShields = 0,
    this.unlockedThemes = const ['classic_deep'],
    this.activeTheme = 'classic_deep',
    this.unlockedCompanions = const [],
    this.activeCompanion,
    required this.curTaskId,
    required this.curTaskStatus,
    this.curTaskLocalDate,
    this.lastUnlockDate,
  });

  static int _asInt(dynamic value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static List<String> _asStringList(dynamic raw, List<String> fallback) {
    if (raw is List) {
      final out = raw
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
      return out.isEmpty ? fallback : out;
    }
    return fallback;
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    DateTime? parsedUnlock;
    final rawUnlock = json['task_unlock_date'];
    if (rawUnlock is String && rawUnlock.isNotEmpty) {
      parsedUnlock = DateTime.tryParse(rawUnlock);
    }

    final rawComp = json['active_companion']?.toString().trim();

    return UserModel(
      uid: (json['uid'] ?? '').toString(),
      email: json['email']?.toString(),
      displayName: json['display_name']?.toString(),
      fishCoins: _asInt(json['fish_coins']),
      streak: _asInt(json['cur_streak'] ?? json['streak']),
      maxStreak: _asInt(json['max_streak']),
      buoyShields: _asInt(json['buoy_shields']),
      unlockedThemes: _asStringList(
        json['unlocked_themes'],
        const ['classic_deep'],
      ),
      activeTheme: (json['active_theme'] ?? 'classic_deep').toString(),
      unlockedCompanions: _asStringList(json['unlocked_companions'], const []),
      activeCompanion: (rawComp == null || rawComp.isEmpty) ? null : rawComp,
      curTaskId: _asInt(json['cur_task_id']),
      curTaskStatus: (json['cur_task_status'] ?? 'NOT_DONE').toString(),
      curTaskLocalDate: json['cur_task_local_date']?.toString(),
      lastUnlockDate: parsedUnlock,
    );
  }
}
