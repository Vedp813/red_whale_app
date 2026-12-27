import 'package:flutter/material.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:provider/provider.dart';

import '../models/task_model.dart';
import '../provider/auth_provider_signin.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class MyTasksScreen extends StatefulWidget {
  const MyTasksScreen({super.key});

  @override
  State<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends State<MyTasksScreen> {
  bool _loading = true;
  String? _error;
  TaskHistoryResponse? _history;
  final List<TaskModel> _fallbackTasks = [];

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    setState(() {
      _loading = true;
      _error = null;
      _history = null;
      _fallbackTasks.clear();
    });

    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    final token = await auth.getFreshIdToken() ?? auth.idToken;
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      setState(() {
        _error = 'Not signed in';
        _loading = false;
      });
      return;
    }

    try {
      final history = await ApiService.fetchTaskHistory(token);
      if (!mounted) return;
      setState(() {
        _history = history;
        _loading = false;
      });
      return;
    } catch (_) {
      // Fallback for older backend deployments without /submit/history
    }

    try {
      final user = await ApiService.fetchLoginInfo(token);
      final futures = <Future<TaskModel?>>[];
      for (int id = user.curTaskId; id >= 0; id--) {
        futures.add(
          ApiService.fetchTask(id, idToken: token)
              .then<TaskModel?>((t) => t)
              .catchError((_) => null),
        );
      }
      final results = await Future.wait(futures);
      for (final item in results) {
        if (item != null) _fallbackTasks.add(item);
      }
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load tasks: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProviderSignIn>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF072C3F),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'My Tasks',
          style: TextStyle(
            color: AppTheme.cardWhite,
            fontWeight: FontWeight.w800,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppTheme.cardWhite),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0F577A),
              AppTheme.oceanDeep,
              Color(0xFF062637),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  )
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: _loadTasks,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : _history != null
                        ? _buildHistoryBody(_history!, auth)
                        : _buildFallbackList(),
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryBody(
    TaskHistoryResponse history,
    AuthProviderSignIn auth,
  ) {
    final isDoneToday = history.curTaskStatus.toUpperCase() == 'DONE';

    return RefreshIndicator(
      onRefresh: _loadTasks,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        children: [
          // Top Summary Banner
          Row(
            children: [
              Expanded(
                child: _HistoryStatTile(
                  icon: Icons.check_circle_outline_rounded,
                  color: const Color(0xFF2ECC71),
                  value: '${history.submissions.length}',
                  label: 'Completed',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HistoryStatTile(
                  icon: MdiIcons.fire,
                  color: AppTheme.whaleLight,
                  value: '${auth.streak}',
                  label: 'Day Streak',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HistoryStatTile(
                  icon: MdiIcons.fish,
                  color: Colors.amber,
                  value: '${auth.credits}',
                  label: 'Fish Coins',
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          if (history.curTask.isNotEmpty) ...[
            const Text(
              "TODAY'S CHALLENGE",
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              color: AppTheme.drawerCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: isDoneToday
                      ? const Color(0xFF27AE60)
                      : AppTheme.whaleCrimson.withValues(alpha: 0.7),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isDoneToday
                              ? Icons.check_circle_rounded
                              : Icons.pending_actions_rounded,
                          color: isDoneToday
                              ? const Color(0xFF2ECC71)
                              : Colors.amber,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isDoneToday
                              ? 'Completed Today'
                              : 'Active Today (Challenge #${history.curTaskId + 1})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      history.curTask,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
          ],
          const Text(
            'COMPLETED HISTORY',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          if (history.submissions.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                children: [
                  Image.asset(
                    'assets/logo.png',
                    height: 56,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.phishing_rounded,
                      size: 40,
                      color: AppTheme.whaleLight,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Your quest log is waiting',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Hold the Red Whale on Home to complete your first daily challenge!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            )
          else
            ...history.submissions.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  color: AppTheme.drawerCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(15.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: AppTheme.oceanMid,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.task_alt_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Challenge #${item.taskId + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (item.hasImage)
                              const Padding(
                                padding: EdgeInsets.only(right: 8),
                                child: Icon(
                                  Icons.photo_outlined,
                                  size: 16,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            if (item.localDate != null &&
                                item.localDate!.isNotEmpty)
                              Text(
                                item.localDate!,
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.task,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14.5,
                            height: 1.4,
                          ),
                        ),
                        if (item.details.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '“${item.details}”',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildFallbackList() {
    if (_fallbackTasks.isEmpty) {
      return const Center(
        child: Text(
          'No previous tasks found',
          style: TextStyle(color: AppTheme.textMuted),
        ),
      );
    }
    return ListView.separated(
      itemCount: _fallbackTasks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (ctx, i) {
        final t = _fallbackTasks[i];
        return Card(
          color: AppTheme.drawerCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: AppTheme.oceanMid,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.task_alt_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Challenge #${t.taskId + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  t.task,
                  style: const TextStyle(color: Colors.white70, fontSize: 15),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HistoryStatTile extends StatelessWidget {
  const _HistoryStatTile({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 10),
      decoration: BoxDecoration(
        color: AppTheme.drawerCard.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
