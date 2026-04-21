class TaskModel {
  final int taskId;
  final String task;

  TaskModel({required this.taskId, required this.task});

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    return TaskModel(
      taskId: json['task_id'] ?? json['task_id'.toString()] ?? 0,
      task: json['task'] ?? '',
    );
  }
}
