import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task_model.dart';
import '../provider/auth_provider_signin.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/ocean_themes.dart';
import '../widgets/vector_whale_art.dart';

class MyTasksScreen extends StatefulWidget {
  const MyTasksScreen({super.key});

  @override
  State<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends State<MyTasksScreen> {
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _loadGen = 0;
  TaskHistoryResponse? _historyHeader;
  final List<TaskSubmissionItem> _submissions = [];
  String? _nextCursor;
  bool _hasMore = false;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  int _resolveCompletedStatCount(AuthProviderSignIn auth) {
    final explicit = _historyHeader?.explicitTotalCompleted;
    if (explicit != null) {
      return math.max(explicit, _submissions.length);
    }
    if (_hasMore) {
      return math.max(_submissions.length, auth.streak);
    }
    return _submissions.length;
  }

  Future<void> _loadInitial() async {
    final int gen = ++_loadGen;
    final bool showFullSpinner =
        _historyHeader == null && _submissions.isEmpty;
    setState(() {
      if (showFullSpinner) {
        _loading = true;
      }
      _loadingMore = false;
      _error = null;
    });

    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    await auth.flushOfflineQueue();

    if (auth.isGuest || !auth.isAuthenticated) {
      final q = auth.todayQuest;
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _historyHeader = TaskHistoryResponse(
          curTaskId: q.taskId,
          curTask: q.task,
          curGentleTask: q.gentleTask,
          curTaskStatus: auth.curTaskStatus,
          curTaskLocalDate: q.questDate,
          explicitTotalCompleted: auth.guestHistory.length,
          submissions: auth.guestHistory,
        );
        _submissions
          ..clear()
          ..addAll(auth.guestHistory);
        _nextCursor = null;
        _hasMore = false;
        _loading = false;
      });
      return;
    }

    final token = await auth.getFreshIdToken() ?? auth.idToken;
    if (token == null || token.isEmpty) {
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _error = 'Not signed in';
        _loading = false;
      });
      return;
    }

    try {
      final page = await ApiService.fetchTaskHistory(token, limit: 20);
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _historyHeader = page;
        _submissions
          ..clear()
          ..addAll(page.submissions);
        _nextCursor = page.nextCursor;
        _hasMore = page.hasMore;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || gen != _loadGen) return;
      if (auth.guestHistory.isNotEmpty) {
        final q = auth.todayQuest;
        setState(() {
          _historyHeader = TaskHistoryResponse(
            curTaskId: q.taskId,
            curTask: q.task,
            curGentleTask: q.gentleTask,
            curTaskStatus: auth.curTaskStatus,
            curTaskLocalDate: q.questDate,
            explicitTotalCompleted: auth.guestHistory.length,
            submissions: auth.guestHistory,
          );
          _submissions
            ..clear()
            ..addAll(auth.guestHistory);
          _nextCursor = null;
          _hasMore = false;
          _loading = false;
        });
      } else {
        setState(() {
          _error = e.userMessage;
          _loading = false;
        });
      }
    } catch (_) {
      // Offline fallback to local cached quest + local pending history
      final q = auth.todayQuest;
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _historyHeader = TaskHistoryResponse(
          curTaskId: q.taskId,
          curTask: q.task,
          curGentleTask: q.gentleTask,
          curTaskStatus: auth.curTaskStatus,
          curTaskLocalDate: q.questDate,
          explicitTotalCompleted: auth.guestHistory.length,
          submissions: auth.guestHistory,
        );
        _submissions
          ..clear()
          ..addAll(auth.guestHistory);
        _nextCursor = null;
        _hasMore = false;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _nextCursor == null) return;
    final int gen = _loadGen;
    setState(() => _loadingMore = true);
    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    final token = await auth.getFreshIdToken() ?? auth.idToken;
    if (token == null || token.isEmpty) {
      if (mounted && gen == _loadGen) {
        setState(() => _loadingMore = false);
      }
      return;
    }
    try {
      final page = await ApiService.fetchTaskHistory(
        token,
        cursor: _nextCursor,
        limit: 20,
      );
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _submissions.addAll(page.submissions);
        _nextCursor = page.nextCursor;
        _hasMore = page.hasMore;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted && gen == _loadGen) {
        setState(() => _loadingMore = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProviderSignIn>(context);
    final palette = OceanThemes.byId(auth.activeTheme);

    return Scaffold(
      backgroundColor: palette.bottomColor,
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
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.backgroundGradient()),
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
                          onPressed: _loadInitial,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : _buildHistoryBody(auth, palette),
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryBody(
    AuthProviderSignIn auth,
    OceanThemePalette palette,
  ) {
    final header = _historyHeader;
    final isDoneToday =
        (header?.curTaskStatus ?? auth.curTaskStatus).toUpperCase() == 'DONE';

    return RefreshIndicator(
      onRefresh: _loadInitial,
      child: Scrollbar(
        thumbVisibility: true,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: _HistoryStatTile(
                    iconWidget: const Icon(
                      Icons.check_circle_outline_rounded,
                      color: Color(0xFF2ECC71),
                      size: 20,
                    ),
                    value: '${_resolveCompletedStatCount(auth)}',
                    label: 'Completed',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _HistoryStatTile(
                    iconWidget: const Icon(
                      Icons.local_fire_department_rounded,
                      color: AppTheme.whaleLight,
                      size: 20,
                    ),
                    value: '${auth.streak}',
                    label: 'Day Streak',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _HistoryStatTile(
                    iconWidget: const FishCoinIcon(
                      size: 19,
                      color: Colors.amber,
                    ),
                    value: '${auth.credits}',
                    label: 'Fish Coins',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            if (header != null && header.curTask.isNotEmpty) ...[
              const Text(
                "TODAY'S WAVE",
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                color: palette.cardSurface,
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
                          Expanded(
                            child: Text(
                              isDoneToday
                                  ? 'Completed Today'
                                  : 'Active Today (Wave #${header.curTaskId + 1})',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        header.curTask,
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
              'COMPLETED WAVES',
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            if (_submissions.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 32,
                  horizontal: 20,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white12),
                ),
                child: const Column(
                  children: [
                    RedWhaleVectorIllustration(size: 64),
                    SizedBox(height: 12),
                    Text(
                      'Your wave log is waiting',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Hold the Red Whale on Home to complete your first mindful daily quest!',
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
              ..._submissions.map((item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    color: palette.cardSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(15.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: const BoxDecoration(
                                  color: AppTheme.oceanMid,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.task_alt_rounded,
                                  color: Colors.white,
                                  size: 17,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.usedGentleSwap
                                          ? 'Wave #${item.taskId + 1} · 🌧️ Gentle Wave'
                                          : 'Wave #${item.taskId + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (item.localDate != null &&
                                        item.localDate!.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          item.localDate!,
                                          style: const TextStyle(
                                            color: AppTheme.textMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (item.pendingOfflineSync)
                                const Padding(
                                  padding: EdgeInsets.only(left: 6),
                                  child: Icon(
                                    Icons.cloud_upload_outlined,
                                    size: 16,
                                    color: Colors.amber,
                                  ),
                                ),
                              if (item.hasImage)
                                const Padding(
                                  padding: EdgeInsets.only(left: 6),
                                  child: Icon(
                                    Icons.photo_outlined,
                                    size: 16,
                                    color: AppTheme.textMuted,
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

            if (_hasMore) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _loadingMore ? null : _loadMore,
                  child: _loadingMore
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Load Older Waves'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HistoryStatTile extends StatelessWidget {
  const _HistoryStatTile({
    required this.iconWidget,
    required this.value,
    required this.label,
  });

  final Widget iconWidget;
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
          iconWidget,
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
            textAlign: TextAlign.center,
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
