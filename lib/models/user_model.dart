class UserModel {
  final String uid;
  final String? email;
  final int fishCoins;
  final int streak;
  final int maxStreak;
  final int curTaskId;
  final String curTaskStatus;
  final String? curTaskLocalDate;
  final DateTime? lastUnlockDate;

  const UserModel({
    required this.uid,
    this.email,
    required this.fishCoins,
    required this.streak,
    required this.maxStreak,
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

  factory UserModel.fromJson(Map<String, dynamic> json) {
    DateTime? parsedUnlock;
    final rawUnlock = json['task_unlock_date'];
    if (rawUnlock is String && rawUnlock.isNotEmpty) {
      parsedUnlock = DateTime.tryParse(rawUnlock);
    }

    return UserModel(
      uid: (json['uid'] ?? '').toString(),
      email: json['email']?.toString(),
      fishCoins: _asInt(json['fish_coins']),
      streak: _asInt(json['cur_streak'] ?? json['streak']),
      maxStreak: _asInt(json['max_streak']),
      curTaskId: _asInt(json['cur_task_id']),
      curTaskStatus: (json['cur_task_status'] ?? 'NOT_DONE').toString(),
      curTaskLocalDate: json['cur_task_local_date']?.toString(),
      lastUnlockDate: parsedUnlock,
    );
  }
}
