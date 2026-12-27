class TaskModel {
  final int taskId;
  final String task;

  const TaskModel({required this.taskId, required this.task});

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['task_id'];
    final parsedId = rawId is int
        ? rawId
        : (rawId is num ? rawId.toInt() : int.tryParse('$rawId') ?? 0);
    return TaskModel(
      taskId: parsedId,
      task: (json['task'] ?? '').toString(),
    );
  }
}

class TaskSubmissionItem {
  final int taskId;
  final String task;
  final String details;
  final bool hasImage;
  final String? localDate;

  const TaskSubmissionItem({
    required this.taskId,
    required this.task,
    required this.details,
    this.hasImage = false,
    this.localDate,
  });

  factory TaskSubmissionItem.fromJson(Map<String, dynamic> json) {
    final rawId = json['task_id'];
    final parsedId = rawId is int
        ? rawId
        : (rawId is num ? rawId.toInt() : int.tryParse('$rawId') ?? 0);
    return TaskSubmissionItem(
      taskId: parsedId,
      task: (json['task'] ?? '').toString(),
      details: (json['details'] ?? '').toString(),
      hasImage: json['has_image'] == true,
      localDate: json['local_date']?.toString(),
    );
  }
}

class TaskHistoryResponse {
  final int curTaskId;
  final String curTask;
  final String curTaskStatus;
  final String? curTaskLocalDate;
  final List<TaskSubmissionItem> submissions;

  const TaskHistoryResponse({
    required this.curTaskId,
    required this.curTask,
    required this.curTaskStatus,
    this.curTaskLocalDate,
    required this.submissions,
  });

  factory TaskHistoryResponse.fromJson(Map<String, dynamic> json) {
    final rawId = json['cur_task_id'];
    final parsedId = rawId is int
        ? rawId
        : (rawId is num ? rawId.toInt() : int.tryParse('$rawId') ?? 0);
    final rawList = json['submissions'];
    final items = <TaskSubmissionItem>[];
    if (rawList is List) {
      for (final entry in rawList) {
        if (entry is Map) {
          items.add(TaskSubmissionItem.fromJson(Map<String, dynamic>.from(entry)));
        }
      }
    }
    return TaskHistoryResponse(
      curTaskId: parsedId,
      curTask: (json['cur_task'] ?? '').toString(),
      curTaskStatus: (json['cur_task_status'] ?? 'NOT_DONE').toString(),
      curTaskLocalDate: json['cur_task_local_date']?.toString(),
      submissions: items,
    );
  }
}
