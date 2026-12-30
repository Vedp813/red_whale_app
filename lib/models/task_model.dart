class TaskModel {
  final int taskId;
  final String questDate;
  final String task;
  final String gentleTask;
  final int globalWaveCount;
  final List<String> seedReflections;

  const TaskModel({
    required this.taskId,
    this.questDate = '',
    required this.task,
    this.gentleTask = '',
    this.globalWaveCount = 0,
    this.seedReflections = const [],
  });

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['task_id'];
    final parsedId = rawId is int
        ? rawId
        : (rawId is num ? rawId.toInt() : int.tryParse('$rawId') ?? 0);
    final rawCount = json['global_wave_count'];
    final parsedCount = rawCount is int
        ? rawCount
        : (rawCount is num ? rawCount.toInt() : int.tryParse('$rawCount') ?? 0);

    final seeds = <String>[];
    final rawSeeds = json['seed_reflections'];
    if (rawSeeds is List) {
      for (final s in rawSeeds) {
        final txt = s?.toString().trim() ?? '';
        if (txt.isNotEmpty) seeds.add(txt);
      }
    }

    return TaskModel(
      taskId: parsedId,
      questDate: (json['quest_date'] ?? '').toString(),
      task: (json['task'] ?? '').toString(),
      gentleTask: (json['gentle_task'] ?? '').toString(),
      globalWaveCount: parsedCount,
      seedReflections: seeds,
    );
  }

  Map<String, dynamic> toJson() => {
    'task_id': taskId,
    'quest_date': questDate,
    'task': task,
    'gentle_task': gentleTask,
    'global_wave_count': globalWaveCount,
    'seed_reflections': seedReflections,
  };
}

class WaveReflectionItem {
  final String reflectionId;
  final String text;
  final int ripplesCount;

  const WaveReflectionItem({
    required this.reflectionId,
    required this.text,
    required this.ripplesCount,
  });

  WaveReflectionItem copyWith({int? ripplesCount}) {
    return WaveReflectionItem(
      reflectionId: reflectionId,
      text: text,
      ripplesCount: ripplesCount ?? this.ripplesCount,
    );
  }

  factory WaveReflectionItem.fromJson(Map<String, dynamic> json) {
    final rawRipples = json['ripples_count'];
    final parsedRipples = rawRipples is int
        ? rawRipples
        : (rawRipples is num
              ? rawRipples.toInt()
              : int.tryParse('$rawRipples') ?? 0);
    return WaveReflectionItem(
      reflectionId: (json['reflection_id'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
      ripplesCount: parsedRipples,
    );
  }
}

class GlobalWavePulseModel {
  final String questDate;
  final int completedCount;
  final List<WaveReflectionItem> reflections;

  const GlobalWavePulseModel({
    required this.questDate,
    required this.completedCount,
    required this.reflections,
  });

  factory GlobalWavePulseModel.fromJson(Map<String, dynamic> json) {
    final rawCount = json['completed_count'];
    final parsedCount = rawCount is int
        ? rawCount
        : (rawCount is num ? rawCount.toInt() : int.tryParse('$rawCount') ?? 1);
    final items = <WaveReflectionItem>[];
    final rawList = json['reflections'];
    if (rawList is List) {
      for (final e in rawList) {
        if (e is Map) {
          items.add(WaveReflectionItem.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    return GlobalWavePulseModel(
      questDate: (json['quest_date'] ?? '').toString(),
      completedCount: parsedCount,
      reflections: items,
    );
  }
}

class TaskSubmissionItem {
  final int taskId;
  final String task;
  final String details;
  final bool usedGentleSwap;
  final bool hasImage;
  final String? imageUrl;
  final String? localDate;
  final bool pendingOfflineSync;

  const TaskSubmissionItem({
    required this.taskId,
    required this.task,
    required this.details,
    this.usedGentleSwap = false,
    this.hasImage = false,
    this.imageUrl,
    this.localDate,
    this.pendingOfflineSync = false,
  });

  TaskSubmissionItem copyWith({bool? pendingOfflineSync}) {
    return TaskSubmissionItem(
      taskId: taskId,
      task: task,
      details: details,
      usedGentleSwap: usedGentleSwap,
      hasImage: hasImage,
      imageUrl: imageUrl,
      localDate: localDate,
      pendingOfflineSync: pendingOfflineSync ?? this.pendingOfflineSync,
    );
  }

  factory TaskSubmissionItem.fromJson(Map<String, dynamic> json) {
    final rawId = json['task_id'];
    final parsedId = rawId is int
        ? rawId
        : (rawId is num ? rawId.toInt() : int.tryParse('$rawId') ?? 0);
    return TaskSubmissionItem(
      taskId: parsedId,
      task: (json['task'] ?? '').toString(),
      details: (json['details'] ?? '').toString(),
      usedGentleSwap: json['used_gentle_swap'] == true,
      hasImage: json['has_image'] == true,
      imageUrl: json['image_url']?.toString(),
      localDate: json['local_date']?.toString(),
      pendingOfflineSync: json['pending_offline_sync'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'task_id': taskId,
    'task': task,
    'details': details,
    'used_gentle_swap': usedGentleSwap,
    'has_image': hasImage,
    'image_url': imageUrl,
    'local_date': localDate,
    'pending_offline_sync': pendingOfflineSync,
  };
}

class TaskHistoryResponse {
  final int curTaskId;
  final String curTask;
  final String curGentleTask;
  final String curTaskStatus;
  final String? curTaskLocalDate;
  final int totalCompleted;
  final int? explicitTotalCompleted;
  final List<TaskSubmissionItem> submissions;
  final String? nextCursor;
  final bool hasMore;

  const TaskHistoryResponse({
    required this.curTaskId,
    required this.curTask,
    this.curGentleTask = '',
    required this.curTaskStatus,
    this.curTaskLocalDate,
    int? totalCompleted,
    this.explicitTotalCompleted,
    required this.submissions,
    this.nextCursor,
    this.hasMore = false,
  }) : totalCompleted =
           explicitTotalCompleted ?? totalCompleted ?? submissions.length;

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
          items.add(
            TaskSubmissionItem.fromJson(Map<String, dynamic>.from(entry)),
          );
        }
      }
    }
    final rawTotal = json['total_completed'];
    final int? explicitTotal = rawTotal is int
        ? rawTotal
        : (rawTotal is num
              ? rawTotal.toInt()
              : (rawTotal != null ? int.tryParse('$rawTotal') : null));
    final resolvedTotal = explicitTotal != null
        ? (explicitTotal < items.length ? items.length : explicitTotal)
        : items.length;

    return TaskHistoryResponse(
      curTaskId: parsedId,
      curTask: (json['cur_task'] ?? '').toString(),
      curGentleTask: (json['cur_gentle_task'] ?? '').toString(),
      curTaskStatus: (json['cur_task_status'] ?? 'NOT_DONE').toString(),
      curTaskLocalDate: json['cur_task_local_date']?.toString(),
      totalCompleted: resolvedTotal,
      explicitTotalCompleted: explicitTotal,
      submissions: items,
      nextCursor: json['next_cursor']?.toString(),
      hasMore: json['has_more'] == true,
    );
  }
}
