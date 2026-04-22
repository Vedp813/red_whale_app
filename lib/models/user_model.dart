class UserModel {
  final String uid;
  final String? email;
  final int fishCoins;
  final int streak;
  final int maxStreak;
  final int curTaskId;
  final String curTaskStatus;

  UserModel({required this.uid, this.email, required this.fishCoins, required this.streak, required this.maxStreak, required this.curTaskId, required this.curTaskStatus});

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      uid: json['uid'] ?? json['uid'.toString()] ?? '',
      email: json['email'],
      fishCoins: json['fish_coins'] ?? 0,
      // API may return either 'streak' or 'cur_streak'
      streak: json['streak'] ?? json['cur_streak'] ?? 0,
      maxStreak: json['max_streak'] ?? 0, 
      curTaskId: json['cur_task_id'] ?? 0,
      curTaskStatus: json['cur_task_status'] ?? 'NOT_DONE',
    );
  }
}
