import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:provider/provider.dart';

import '../models/task_model.dart';
import '../provider/auth_provider_signin.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/tosty.dart';
import 'my_tasks_screen.dart';

/// Full-screen dedicated page for viewing and completing Today's Daily Challenge
/// (or celebrating when today's challenge is already completed).
class DailyTaskScreen extends StatefulWidget {
  const DailyTaskScreen({
    super.key,
    this.task,
    required this.token,
    this.alreadyCompletedToday = false,
  });

  final TaskModel? task;
  final String token;
  final bool alreadyCompletedToday;

  @override
  State<DailyTaskScreen> createState() => _DailyTaskScreenState();
}

class _DailyTaskScreenState extends State<DailyTaskScreen>
    with SingleTickerProviderStateMixin {
  final _noteCtrl = TextEditingController();
  File? _photo;
  Uint8List? _photoBytes;
  String? _photoName;
  bool _submitting = false;
  late bool _completed;
  bool _justSubmittedNow = false;

  late final AnimationController _entranceCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  Timer? _countdownTimer;
  Duration _untilMidnight = Duration.zero;

  bool get _hasSelectedPhoto =>
      _photo != null || (_photoBytes != null && _photoBytes!.isNotEmpty);

  @override
  void initState() {
    super.initState();
    _completed = widget.alreadyCompletedToday || widget.task == null;
    _updateTimeUntilLocalMidnight();
    _countdownTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _updateTimeUntilLocalMidnight();
    });

    _entranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();
    _fadeAnim = CurvedAnimation(
      parent: _entranceCtrl,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _entranceCtrl, curve: Curves.easeOutCubic),
    );
  }

  void _updateTimeUntilLocalMidnight() {
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final diff = nextMidnight.difference(now);
    setState(() {
      _untilMidnight = diff.isNegative ? Duration.zero : diff;
    });
  }

  String get _formattedCountdown {
    final hours = _untilMidnight.inHours;
    final mins = _untilMidnight.inMinutes.remainder(60);
    if (hours <= 0) return '${mins}m';
    return '${hours}h ${mins}m';
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _entranceCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  /// Splits "Challenge Title: Detailed description..." into (headline, body)
  /// so all 34 built-in tasks render with studio typography.
  (String?, String) _parseTaskCopy(String raw) {
    final trimmed = raw.trim();
    final colonIdx = trimmed.indexOf(':');
    if (colonIdx > 2 && colonIdx <= 56 && colonIdx < trimmed.length - 4) {
      final title = trimmed.substring(0, colonIdx).trim();
      final body = trimmed.substring(colonIdx + 1).trim();
      return (title, body);
    }
    return (null, trimmed);
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    try {
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
      if (picked == null) return;

      if (!kIsWeb && picked.path.isNotEmpty) {
        final file = File(picked.path);
        if (await file.exists()) {
          if (!mounted) return;
          setState(() {
            _photo = file;
            _photoBytes = null;
            _photoName = null;
          });
          return;
        }
      }

      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photo = null;
        _photoBytes = bytes;
        _photoName = picked.name;
      });
    } catch (e) {
      if (mounted) {
        showTosty(context, 'Could not pick image: $e', type: TostyType.error);
      }
    }
  }

  void _clearPhoto() {
    setState(() {
      _photo = null;
      _photoBytes = null;
      _photoName = null;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    HapticFeedback.mediumImpact();
    setState(() => _submitting = true);

    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    final activeToken = await auth.getFreshIdToken() ?? widget.token;

    try {
      final note = _noteCtrl.text.trim();
      Map<String, dynamic> response;

      if (_photo != null) {
        response = await ApiService.submitTask(
          idToken: activeToken,
          msg: note,
          imageFile: _photo,
        );
      } else if (_photoBytes != null && _photoBytes!.isNotEmpty) {
        response = await ApiService.submitTask(
          idToken: activeToken,
          msg: note,
          imageBytes: _photoBytes,
          filename: _photoName,
        );
      } else {
        response = await ApiService.submitTask(
          idToken: activeToken,
          msg: note,
        );
      }

      auth.applyTaskSubmissionResult(response);
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      _updateTimeUntilLocalMidnight();
      setState(() {
        _submitting = false;
        _completed = true;
        _justSubmittedNow = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      final message = e is ApiException ? e.userMessage : e.toString();
      showTosty(context, 'Submission failed: $message', type: TostyType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProviderSignIn>(context);
    final taskNumber = (widget.task?.taskId ?? auth.curTaskId) + 1;

    return Scaffold(
      backgroundColor: const Color(0xFF072C3F),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF08354B),
              AppTheme.oceanDeep,
              Color(0xFF062839),
            ],
          ),
        ),
        child: Stack(
          children: [
            // Ambient ocean light halos in background
            Positioned(
              top: -90,
              right: -70,
              child: IgnorePointer(
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.whaleCrimson.withValues(alpha: 0.12),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -110,
              left: -80,
              child: IgnorePointer(
                child: Container(
                  width: 290,
                  height: 290,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.oceanMid.withValues(alpha: 0.28),
                  ),
                ),
              ),
            ),

            SafeArea(
              child: Column(
                children: [
                  _TopNavigationBar(
                    taskNumber: taskNumber,
                    coins: auth.credits,
                    streak: auth.streak,
                    completed: _completed,
                    onBack: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: FadeTransition(
                      opacity: _fadeAnim,
                      child: SlideTransition(
                        position: _slideAnim,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 380),
                          switchInCurve: Curves.easeOutCubic,
                          child: _completed
                              ? _CompletedFullPageBody(
                                  key: const ValueKey('completed_view'),
                                  justSubmittedNow: _justSubmittedNow,
                                  coins: auth.credits,
                                  streak: auth.streak,
                                  countdownText: _formattedCountdown,
                                  onViewHistory: () {
                                    Navigator.of(context).pushReplacement(
                                      MaterialPageRoute(
                                        builder: (_) => const MyTasksScreen(),
                                      ),
                                    );
                                  },
                                  onDone: () => Navigator.of(context).pop(),
                                )
                              : _ActiveChallengeFullPageBody(
                                  key: const ValueKey('active_challenge_view'),
                                  taskNumber: taskNumber,
                                  parsedCopy: _parseTaskCopy(
                                    widget.task?.task ?? '',
                                  ),
                                  photo: _photo,
                                  photoBytes: _photoBytes,
                                  hasPhoto: _hasSelectedPhoto,
                                  noteCtrl: _noteCtrl,
                                  submitting: _submitting,
                                  onPickCamera: kIsWeb
                                      ? null
                                      : () => _pickImage(ImageSource.camera),
                                  onPickGallery: () =>
                                      _pickImage(ImageSource.gallery),
                                  onClearPhoto: _clearPhoto,
                                  onSubmit: _submit,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopNavigationBar extends StatelessWidget {
  const _TopNavigationBar({
    required this.taskNumber,
    required this.coins,
    required this.streak,
    required this.completed,
    required this.onBack,
  });

  final int taskNumber;
  final int coins;
  final int streak;
  final bool completed;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Material(
            color: Colors.white.withValues(alpha: 0.10),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onBack,
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: completed
                  ? const Color(0xFF27AE60).withValues(alpha: 0.22)
                  : AppTheme.whaleCrimson.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: completed
                    ? const Color(0xFF2ECC71).withValues(alpha: 0.45)
                    : AppTheme.whaleLight.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              completed ? 'ALL SET TODAY' : 'CHALLENGE #$taskNumber',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
              ),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(MdiIcons.fish, color: Colors.amber, size: 17),
                const SizedBox(width: 4),
                Text(
                  '$coins',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(width: 10),
                const Icon(MdiIcons.fire, color: Colors.redAccent, size: 17),
                const SizedBox(width: 4),
                Text(
                  '$streak',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveChallengeFullPageBody extends StatelessWidget {
  const _ActiveChallengeFullPageBody({
    super.key,
    required this.taskNumber,
    required this.parsedCopy,
    required this.photo,
    required this.photoBytes,
    required this.hasPhoto,
    required this.noteCtrl,
    required this.submitting,
    required this.onPickCamera,
    required this.onPickGallery,
    required this.onClearPhoto,
    required this.onSubmit,
  });

  final int taskNumber;
  final (String?, String) parsedCopy;
  final File? photo;
  final Uint8List? photoBytes;
  final bool hasPhoto;
  final TextEditingController noteCtrl;
  final bool submitting;
  final VoidCallback? onPickCamera;
  final VoidCallback onPickGallery;
  final VoidCallback onClearPhoto;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final (headline, bodyText) = parsedCopy;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Whale crest header
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 86,
                      height: 86,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.10),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.whaleCrimson.withValues(alpha: 0.25),
                            blurRadius: 28,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'assets/logo.png',
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.phishing_rounded,
                          size: 44,
                          color: AppTheme.whaleCrimson,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      "Today's Task",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Take a mindful step outside your routine today',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // Main Challenge Prompt Card
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppTheme.cardWhite,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.24),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFDECEE),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.auto_awesome_rounded,
                                size: 14,
                                color: AppTheme.whaleCrimson,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'DAILY QUEST #$taskNumber',
                                style: const TextStyle(
                                  color: AppTheme.whaleCrimson,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              MdiIcons.fish,
                              size: 15,
                              color: Color(0xFFE67E22),
                            ),
                            SizedBox(width: 4),
                            Text(
                              '+1 Coin',
                              style: TextStyle(
                                color: Color(0xFFE67E22),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (headline != null) ...[
                      Text(
                        headline,
                        style: const TextStyle(
                          color: AppTheme.oceanDeep,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Text(
                      bodyText,
                      style: TextStyle(
                        color: const Color(0xFF1A3A4A),
                        fontSize: headline != null ? 15.5 : 16.5,
                        fontWeight: headline != null
                            ? FontWeight.w500
                            : FontWeight.w600,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Photo Capture & Reflection Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.drawerCard.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CAPTURE YOUR MOMENT (OPTIONAL)',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (hasPhoto)
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(
                              width: double.infinity,
                              height: 210,
                              child: photo != null
                                  ? Image.file(photo!, fit: BoxFit.cover)
                                  : Image.memory(
                                      photoBytes!,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Material(
                              color: Colors.black.withValues(alpha: 0.62),
                              borderRadius: BorderRadius.circular(20),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: submitting ? null : onClearPhoto,
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.close_rounded,
                                        color: Colors.white,
                                        size: 15,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Remove',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        children: [
                          if (onPickCamera != null) ...[
                            Expanded(
                              child: _PhotoActionTile(
                                icon: Icons.photo_camera_outlined,
                                label: 'Take Photo',
                                onTap: submitting ? null : onPickCamera,
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            child: _PhotoActionTile(
                              icon: Icons.photo_library_outlined,
                              label: 'Tap to add a photo (optional)',
                              shortLabel: onPickCamera != null
                                  ? 'From Gallery'
                                  : 'Tap to add a photo (optional)',
                              onTap: submitting ? null : onPickGallery,
                            ),
                          ),
                        ],
                      ),

                    const SizedBox(height: 18),
                    const Text(
                      'YOUR REFLECTION (OPTIONAL)',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      maxLines: 3,
                      enabled: !submitting,
                      style: const TextStyle(
                        fontSize: 14.5,
                        color: Colors.white,
                      ),
                      decoration: InputDecoration(
                        hintText:
                            'How did it go? Jot down a quick thought or memory…',
                        hintStyle: TextStyle(
                          color: AppTheme.textMuted.withValues(alpha: 0.75),
                          fontSize: 13.5,
                        ),
                        filled: true,
                        fillColor: Colors.black.withValues(alpha: 0.18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: AppTheme.whaleLight,
                            width: 1.5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.all(14),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // Primary Submit CTA
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.whaleCrimson,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.white24,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    elevation: 6,
                    shadowColor: AppTheme.whaleCrimson.withValues(alpha: 0.45),
                  ),
                  onPressed: submitting ? null : onSubmit,
                  child: submitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.3,
                            color: Colors.white,
                          ),
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check_circle_outline_rounded, size: 20),
                            SizedBox(width: 10),
                            Text(
                              'Submit Task',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoActionTile extends StatelessWidget {
  const _PhotoActionTile({
    required this.icon,
    required this.label,
    this.shortLabel,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String? shortLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      child: Material(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white, size: 26),
                const SizedBox(height: 8),
                Text(
                  shortLabel ?? label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompletedFullPageBody extends StatelessWidget {
  const _CompletedFullPageBody({
    super.key,
    required this.justSubmittedNow,
    required this.coins,
    required this.streak,
    required this.countdownText,
    required this.onViewHistory,
    required this.onDone,
  });

  final bool justSubmittedNow;
  final int coins;
  final int streak;
  final String countdownText;
  final VoidCallback onViewHistory;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
            padding: const EdgeInsets.fromLTRB(26, 34, 26, 28),
            decoration: BoxDecoration(
              color: AppTheme.cardWhite,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFFDECEE),
                      ),
                      child: Center(
                        child: Image.asset(
                          'assets/logo.png',
                          width: 62,
                          height: 62,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.phishing_rounded,
                            size: 46,
                            color: AppTheme.whaleCrimson,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF27AE60),
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  justSubmittedNow
                      ? 'Challenge Completed!'
                      : "You're all set today!",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.oceanDeep,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  justSubmittedNow
                      ? 'Awesome work! You earned +1 Fish Coin and kept your daily streak glowing.'
                      : "You've already completed today's challenge. Rest up for tomorrow's wave!",
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 14.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),

                // Stats row
                Row(
                  children: [
                    Expanded(
                      child: _RewardStatCard(
                        icon: MdiIcons.fish,
                        iconColor: const Color(0xFFE67E22),
                        value: '$coins',
                        label: 'Fish Coins',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _RewardStatCard(
                        icon: MdiIcons.fire,
                        iconColor: AppTheme.whaleCrimson,
                        value: '$streak',
                        label: 'Day Streak',
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F6FA),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 17,
                        color: AppTheme.oceanMid,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Next task unlocks in $countdownText (midnight local)',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.oceanDeep,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.oceanDeep,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    onPressed: onDone,
                    child: const Text(
                      'Back to Ocean',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: onViewHistory,
                  icon: const Icon(
                    Icons.history_rounded,
                    size: 18,
                    color: AppTheme.oceanMid,
                  ),
                  label: const Text(
                    'View My Tasks History',
                    style: TextStyle(
                      color: AppTheme.oceanMid,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RewardStatCard extends StatelessWidget {
  const _RewardStatCard({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE1EDF4)),
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.oceanDeep,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Backward-compatible wrapper alias used by tests.
class TaskSheet extends StatelessWidget {
  const TaskSheet({super.key, required this.task, required this.token});

  final TaskModel task;
  final String token;

  @override
  Widget build(BuildContext context) {
    return DailyTaskScreen(task: task, token: token);
  }
}

/// Backward-compatible wrapper alias for completed state.
class AllSetSheet extends StatelessWidget {
  const AllSetSheet({super.key, this.token = ''});

  final String token;

  @override
  Widget build(BuildContext context) {
    return DailyTaskScreen(token: token, alreadyCompletedToday: true);
  }
}
