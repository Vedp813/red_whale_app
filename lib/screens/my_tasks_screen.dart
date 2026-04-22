import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../models/task_model.dart';
import '../models/user_model.dart';
import '../provider/auth_provider_signin.dart';
import '../theme/app_theme.dart';

class MyTasksScreen extends StatefulWidget {
  const MyTasksScreen({super.key});

  @override
  State<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends State<MyTasksScreen> {
  bool _loading = true;
  String? _error;
  final List<TaskModel> _tasks = [];
  int? _currentTaskId;
  String? _currentTaskStatus;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    setState(() {
      _loading = true;
      _error = null;
      _tasks.clear();
    });

    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    final token = auth.idToken;
    if (token == null) {
      setState(() {
        _error = 'Not signed in';
        _loading = false;
      });
      return;
    }

    try {
      // fetch current user info to obtain curTaskId and status
      final UserModel user = await ApiService.fetchLoginInfo(token);
      final int curId = user.curTaskId;
      final String status = (user.curTaskStatus ?? '').toUpperCase();
      _currentTaskId = curId;
      _currentTaskStatus = status;

      // Fetch all tasks from current task id down to 0 (inclusive).
      // This may be many requests; we fetch sequentially and skip missing IDs.
      for (int id = curId; id >= 0; id--) {
        try {
          final TaskModel t = await ApiService.fetchTask(id, idToken: token);
          _tasks.add(t);
        } catch (_) {
          // ignore missing tasks and continue
        }
      }

      setState(() {
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to load tasks: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.oceanDeep,
      appBar: AppBar(
        title: const Text('My Tasks', style: TextStyle(color: AppTheme.cardWhite)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppTheme.cardWhite),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.white)))
                  : _tasks.isEmpty
                      ? const Center(child: Text('No previous tasks found', style: TextStyle(color: AppTheme.textMuted)))
                      : ListView.separated(
                          itemCount: _tasks.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (ctx, i) {
                            final t = _tasks[i];
                            return Card(
                              color: AppTheme.drawerCard,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              child: Padding(
                                padding: const EdgeInsets.all(14.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(color: AppTheme.oceanMid, shape: BoxShape.circle),
                                        child: const Icon(Icons.task_alt_rounded, color: Colors.white, size: 18),
                                      ),
                                      const SizedBox(width: 12),
                                      Text('Task #${t.taskId}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                                    ]),
                                    const SizedBox(height: 8),
                                    Text(t.task, style: const TextStyle(color: Colors.white70, fontSize: 15)),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
        ),
      ),
    );
  }
}
