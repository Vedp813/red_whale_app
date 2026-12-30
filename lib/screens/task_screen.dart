import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../data/local_quest_catalog.dart';
import '../models/task_model.dart';
import '../provider/auth_provider_signin.dart';
import '../services/api_service.dart';
import '../services/connectivity_helper.dart';
import '../services/google_auth_service.dart';
import '../services/media_compressor.dart';
import '../services/offline_submission_queue.dart';
import '../theme/app_theme.dart';
import '../theme/ocean_themes.dart';
import '../widgets/app_toast.dart';
import '../widgets/email_auth_sheet.dart';
import '../widgets/google_button.dart';
import '../widgets/polaroid_postcard_sheet.dart';
import '../widgets/vector_whale_art.dart';
import 'my_tasks_screen.dart';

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

class _DailyTaskScreenState extends State<DailyTaskScreen> {
  final _noteCtrl = TextEditingController();

  Uint8List? _sanitizedPhotoBytes;
  String? _photoMimeType;
  bool _compressingPhoto = false;

  bool _usedGentleSwap = false;
  String? _gentleReason;
  bool _shareAnonymously = true;
  bool _submitting = false;
  late bool _completed;
  bool _hydratedFromAuth = false;
  bool _justSubmittedNow = false;
  bool _queuedOffline = false;

  GlobalWavePulseModel? _wavePulse;
  final Set<String> _rippledIds = {};
  final Set<String> _reportedIds = {};

  Timer? _countdownTimer;
  Duration _untilMidnight = Duration.zero;

  @override
  void initState() {
    super.initState();
    _completed = widget.alreadyCompletedToday || widget.task == null;
    _updateTimeUntilLocalMidnight();
    _countdownTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted) {
        setState(_updateTimeUntilLocalMidnight);
      }
    });

    if (_completed) {
      unawaited(_loadWavePulse());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hydratedFromAuth) {
      _hydratedFromAuth = true;
      final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
      _rippledIds.addAll(auth.rippledReflectionIds);
      _reportedIds.addAll(auth.reportedReflectionIds);
      if (_completed) {
        _usedGentleSwap = auth.todayUsedGentleSwap;
        _gentleReason = auth.todayGentleReason;
        final savedNote = auth.todayCompletedNote;
        if (savedNote != null && savedNote.isNotEmpty) {
          _noteCtrl.text = savedNote;
        }
        _sanitizedPhotoBytes = auth.todayCompletedPhotoBytes;
      }
    }
  }

  void _updateTimeUntilLocalMidnight() {
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final diff = nextMidnight.difference(now);
    _untilMidnight = diff.isNegative ? Duration.zero : diff;
  }

  String get _formattedCountdown {
    final hours = _untilMidnight.inHours;
    final mins = _untilMidnight.inMinutes.remainder(60);
    if (hours <= 0) return '${mins}m';
    return '${hours}h ${mins}m';
  }

  Future<void> _loadWavePulse() async {
    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    _wavePulse = auth.lastWavePulse;
    try {
      final live = await ApiService.fetchWavePulse(idToken: auth.idToken);
      if (!mounted) return;
      setState(() => _wavePulse = live);
    } catch (_) {
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _noteCtrl.dispose();
    super.dispose();
  }

  TaskModel _effectiveQuest(AuthProviderSignIn auth) {
    return widget.task ?? auth.todayQuest;
  }

  String _activeQuestText(TaskModel quest) {
    if (_usedGentleSwap && quest.gentleTask.isNotEmpty) {
      return quest.gentleTask;
    }
    return quest.task;
  }

  (String, String) _parseTaskCopy(String raw) {
    final trimmed = raw.trim();
    final colonIdx = trimmed.indexOf(':');
    if (colonIdx > 2 && colonIdx <= 60 && colonIdx < trimmed.length - 4) {
      final title = trimmed.substring(0, colonIdx).trim();
      final body = trimmed.substring(colonIdx + 1).trim();
      return (title, body);
    }
    return ("Today's Mindful Wave", trimmed);
  }

  void _openGentleWaveSwapSheet(TaskModel quest) {
    if (quest.gentleTask.isEmpty) return;
    if (_usedGentleSwap) {
      HapticFeedback.selectionClick();
      setState(() {
        _usedGentleSwap = false;
        _gentleReason = null;
      });
      AppToast.show(
        context,
        'Switched back to today\'s primary quest.',
        type: AppToastType.info,
      );
      return;
    }

    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final (gentleTitle, gentleBody) = _parseTaskCopy(quest.gentleTask);
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
          decoration: BoxDecoration(
            color: AppTheme.drawerBg,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '🌧️ Gentle Wave Swap (1 Free / Day)',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Mindfulness should never punish you for thunderstorms, illness, night shifts, or mobility. Choose what fits today:',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFF4FC3F7).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        gentleTitle,
                        style: const TextStyle(
                          color: Color(0xFF81D4FA),
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        gentleBody,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _SwapReasonTile(
                  emoji: '🌧️',
                  label: 'Rainy or extreme weather',
                  onTap: () => _applyGentleSwap(ctx, 'rainy_weather'),
                ),
                const SizedBox(height: 8),
                _SwapReasonTile(
                  emoji: '🍵',
                  label: 'Indoors, resting, or feeling unwell',
                  onTap: () => _applyGentleSwap(ctx, 'indoors_unwell'),
                ),
                const SizedBox(height: 8),
                _SwapReasonTile(
                  emoji: '🕊️',
                  label: 'Low mobility or quiet indoor space',
                  onTap: () => _applyGentleSwap(ctx, 'low_mobility_quiet'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _applyGentleSwap(BuildContext sheetCtx, String reason) {
    Navigator.pop(sheetCtx);
    HapticFeedback.mediumImpact();
    setState(() {
      _usedGentleSwap = true;
      _gentleReason = reason;
    });
    AppToast.show(
      context,
      'Gentle Wave active — your streak & Fish Coin count 100% the same!',
      type: AppToastType.success,
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    try {
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1440,
        maxHeight: 1440,
        imageQuality: 80,
      );
      if (picked == null) return;

      setState(() => _compressingPhoto = true);
      final rawBytes = await picked.readAsBytes();
      final sanitized = await MediaCompressor.compressAndStripExifBytes(
        rawBytes,
      );

      if (!mounted) return;
      setState(() {
        _sanitizedPhotoBytes = sanitized.bytes;
        _photoMimeType = sanitized.mimeType;
        _compressingPhoto = false;
      });
    } on MediaCompressionException catch (e) {
      if (!mounted) return;
      setState(() => _compressingPhoto = false);
      AppToast.show(context, e.message, type: AppToastType.error);
    } catch (e) {
      if (!mounted) return;
      setState(() => _compressingPhoto = false);
      AppToast.show(
        context,
        'Could not process photo: $e',
        type: AppToastType.error,
      );
    }
  }

  void _clearPhoto() {
    setState(() {
      _sanitizedPhotoBytes = null;
      _photoMimeType = null;
    });
  }

  Future<void> _submit() async {
    if (_submitting || _compressingPhoto) return;
    HapticFeedback.mediumImpact();
    setState(() => _submitting = true);

    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    final quest = _effectiveQuest(auth);
    final note = _noteCtrl.text.trim();
    final idemKey = OfflineSubmissionQueue.generateIdempotencyUuid();

    // 1. Guest Mode -> instant local completion + prompt to save streak forever!
    if (auth.isGuest || !auth.isAuthenticated) {
      await auth.recordLocalOrOfflineCompletion(
        idempotencyKey: idemKey,
        quest: quest,
        reflectionNote: note,
        usedGentleSwap: _usedGentleSwap,
        gentleReason: _gentleReason,
        shareAnonymously: _shareAnonymously,
        sanitizedPhotoBytes: _sanitizedPhotoBytes,
        photoMimeType: _photoMimeType,
        enqueueForServerSync: false,
      );
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      _updateTimeUntilLocalMidnight();
      setState(() {
        _submitting = false;
        _completed = true;
        _justSubmittedNow = true;
        _queuedOffline = false;
        _wavePulse = auth.lastWavePulse;
      });
      unawaited(_loadWavePulse());
      return;
    }

    // 2. Authenticated user: check online reachability; queue safely outdoors if offline!
    final online = await ConnectivityHelper.hasInternetConnection();
    final activeToken = await auth.getFreshIdToken() ?? widget.token;

    if (!online || activeToken.isEmpty) {
      await auth.recordLocalOrOfflineCompletion(
        idempotencyKey: idemKey,
        quest: quest,
        reflectionNote: note,
        usedGentleSwap: _usedGentleSwap,
        gentleReason: _gentleReason,
        shareAnonymously: _shareAnonymously,
        sanitizedPhotoBytes: _sanitizedPhotoBytes,
        photoMimeType: _photoMimeType,
        enqueueForServerSync: true,
      );
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _completed = true;
        _justSubmittedNow = true;
        _queuedOffline = true;
        _wavePulse = auth.lastWavePulse;
      });
      AppToast.show(
        context,
        'Saved offline! Your streak & Fish Coin will sync automatically when back online.',
        type: AppToastType.success,
      );
      return;
    }

    try {
      String? uploadedMediaKey;
      if (_sanitizedPhotoBytes != null &&
          _sanitizedPhotoBytes!.isNotEmpty &&
          _photoMimeType != null) {
        uploadedMediaKey = await ApiService.uploadSanitizedMedia(
          idToken: activeToken,
          sanitizedBytes: _sanitizedPhotoBytes!,
          mimeType: _photoMimeType!,
        );
      }

      final submittedIsoDate = quest.questDate.isNotEmpty
          ? quest.questDate
          : LocalQuestCatalog.formatIsoLocalDate(DateTime.now());
      final response = await ApiService.submitTaskV2(
        idToken: activeToken,
        idempotencyKey: idemKey,
        questDate: submittedIsoDate,
        reflectionNote: note,
        usedGentleSwap: _usedGentleSwap,
        gentleReason: _gentleReason,
        mediaKey: uploadedMediaKey,
        shareAnonymously: _shareAnonymously,
      );

      auth.saveTodayCompletedMeta(
        questDate: submittedIsoDate,
        note: note,
        usedGentleSwap: _usedGentleSwap,
        gentleReason: _gentleReason,
        shareAnonymously: _shareAnonymously,
        photoBytes: _sanitizedPhotoBytes,
      );
      auth.applyTaskSubmissionResult(response);
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      _updateTimeUntilLocalMidnight();
      setState(() {
        _submitting = false;
        _completed = true;
        _justSubmittedNow = true;
        _queuedOffline = false;
        _wavePulse = auth.lastWavePulse;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      AppToast.show(context, e.userMessage, type: AppToastType.error);
    } catch (_) {
      // Network dropped outdoors mid-request -> queue offline seamlessly instead of losing photo!
      await auth.recordLocalOrOfflineCompletion(
        idempotencyKey: idemKey,
        quest: quest,
        reflectionNote: note,
        usedGentleSwap: _usedGentleSwap,
        gentleReason: _gentleReason,
        shareAnonymously: _shareAnonymously,
        sanitizedPhotoBytes: _sanitizedPhotoBytes,
        photoMimeType: _photoMimeType,
        enqueueForServerSync: true,
      );
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _completed = true;
        _justSubmittedNow = true;
        _queuedOffline = true;
        _wavePulse = auth.lastWavePulse;
      });
      AppToast.show(
        context,
        'Signal dropped — queued safely offline! Your streak is protected.',
        type: AppToastType.info,
      );
    }
  }

  Future<void> _handleSendRipple(WaveReflectionItem item) async {
    if (_rippledIds.contains(item.reflectionId)) return;
    HapticFeedback.selectionClick();
    setState(() {
      _rippledIds.add(item.reflectionId);
      if (_wavePulse != null) {
        _wavePulse = GlobalWavePulseModel(
          questDate: _wavePulse!.questDate,
          completedCount: _wavePulse!.completedCount,
          reflections: _wavePulse!.reflections
              .map(
                (r) => r.reflectionId == item.reflectionId
                    ? r.copyWith(ripplesCount: r.ripplesCount + 1)
                    : r,
              )
              .toList(),
        );
      }
    });

    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    auth.markReflectionRippled(item.reflectionId);
    try {
      await ApiService.sendSilentRipple(
        item.reflectionId,
        idToken: auth.idToken,
      );
    } catch (_) {}
  }

  Future<void> _handleReportReflection(WaveReflectionItem item) async {
    HapticFeedback.lightImpact();
    setState(() {
      _reportedIds.add(item.reflectionId);
    });
    AppToast.show(
      context,
      'Reflection hidden & reported for safety review.',
      type: AppToastType.info,
    );
    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    auth.markReflectionReported(item.reflectionId);
    try {
      await ApiService.reportReflection(
        item.reflectionId,
        idToken: auth.idToken,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProviderSignIn>(context);
    final quest = _effectiveQuest(auth);
    final taskNumber = quest.taskId + 1;
    final palette = OceanThemes.byId(auth.activeTheme);
    final activeCopy = _parseTaskCopy(_activeQuestText(quest));

    return Scaffold(
      backgroundColor: palette.bottomColor,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: palette.backgroundGradient(isNightCompleted: _completed),
        ),
        child: SafeArea(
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
                child: _completed
                    ? _buildCompletedCelebration(
                        auth: auth,
                        quest: quest,
                        headline: activeCopy.$1,
                      )
                    : _buildActiveChallengeResponsive(
                        quest: quest,
                        taskNumber: taskNumber,
                        headline: activeCopy.$1,
                        bodyText: activeCopy.$2,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveChallengeResponsive({
    required TaskModel quest,
    required int taskNumber,
    required String headline,
    required String bodyText,
  }) {
    final questPromptCard = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.cardWhite,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.24),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _usedGentleSwap
                          ? const Color(0xFFE1F5FE)
                          : const Color(0xFFFDECEE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _usedGentleSwap
                          ? '🌧️ GENTLE WAVE #$taskNumber'
                          : '✨ DAILY QUEST #$taskNumber',
                      style: TextStyle(
                        color: _usedGentleSwap
                            ? const Color(0xFF0277BD)
                            : AppTheme.whaleCrimson,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FishCoinIcon(size: 15, color: Color(0xFFE67E22)),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '+1 Fish Coin',
                          style: TextStyle(
                            color: Color(0xFFE67E22),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                headline,
                style: const TextStyle(
                  color: AppTheme.oceanDeep,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                bodyText,
                style: const TextStyle(
                  color: Color(0xFF1A3A4A),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  height: 1.55,
                ),
              ),
              if (quest.gentleTask.isNotEmpty) ...[
                const SizedBox(height: 14),
                Semantics(
                  button: true,
                  label: _usedGentleSwap
                      ? 'Switch back to outdoor quest'
                      : 'Need a Gentle Wave? 1 free swap per day',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _submitting
                        ? null
                        : () => _openGentleWaveSwapSheet(quest),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F7FA),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFB3E5FC)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.swap_horiz_rounded,
                            size: 18,
                            color: Color(0xFF0277BD),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _usedGentleSwap
                                  ? 'Gentle Wave active · Tap to switch back'
                                  : '🌧️ Need a Gentle Wave? (1 free swap/day)',
                              style: const TextStyle(
                                color: Color(0xFF0277BD),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    final captureAndSubmitColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.drawerCard.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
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
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 10),
              if (_compressingPhoto)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                )
              else if (_sanitizedPhotoBytes != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: SizedBox(
                            width: double.infinity,
                            height: 185,
                            child: Image.memory(
                              _sanitizedPhotoBytes!,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Material(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(20),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: _submitting ? null : _clearPhoto,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 6,
                                ),
                                child: Text(
                                  '✕ Remove',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      '🔒 Location EXIF metadata stripped on-device',
                      style: TextStyle(
                        color: Color(0xFF81C784),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    if (!kIsWeb) ...[
                      Expanded(
                        child: _PhotoActionTile(
                          icon: Icons.photo_camera_outlined,
                          label: 'Camera',
                          onTap: _submitting
                              ? null
                              : () => _pickImage(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: _PhotoActionTile(
                        icon: Icons.photo_library_outlined,
                        label: 'Gallery',
                        onTap: _submitting
                            ? null
                            : () => _pickImage(ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              const Text(
                'ONE-SENTENCE REFLECTION (OPTIONAL)',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _noteCtrl,
                maxLines: 2,
                maxLength: 180,
                enabled: !_submitting,
                style: const TextStyle(fontSize: 14.5, color: Colors.white),
                decoration: InputDecoration(
                  counterStyle: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                  ),
                  hintText: 'How did today\'s wave feel?',
                  hintStyle: TextStyle(
                    color: AppTheme.textMuted.withValues(alpha: 0.75),
                    fontSize: 13.5,
                  ),
                  filled: true,
                  fillColor: Colors.black.withValues(alpha: 0.18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: AppTheme.whaleLight,
                      width: 1.5,
                    ),
                  ),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                activeColor: AppTheme.whaleLight,
                value: _shareAnonymously,
                onChanged: _submitting
                    ? null
                    : (v) => setState(() => _shareAnonymously = v ?? true),
                title: const Text(
                  'Share reflection anonymously to Global Wave Pulse',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: 54,
            minWidth: double.infinity,
          ),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.whaleCrimson,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_circle_outline_rounded, size: 21),
            label: Text(
              _submitting
                  ? 'Completing Today\'s Wave…'
                  : 'Complete Wave & Claim +1 Fish Coin',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenSize = MediaQuery.sizeOf(context);
        final bool twoCol =
            constraints.maxWidth >= 640 &&
            (screenSize.width > screenSize.height ||
                constraints.maxWidth >= 720);

        if (twoCol) {
          return Scrollbar(
            thumbVisibility: true,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: questPromptCard),
                      const SizedBox(width: 18),
                      Expanded(child: captureAndSubmitColumn),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        return Scrollbar(
          thumbVisibility: true,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    questPromptCard,
                    const SizedBox(height: 16),
                    captureAndSubmitColumn,
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompletedCelebration({
    required AuthProviderSignIn auth,
    required TaskModel quest,
    required String headline,
  }) {
    final pulse = _wavePulse ?? auth.lastWavePulse;
    final visibleReflections = pulse.reflections
        .where((r) => !_reportedIds.contains(r.reflectionId))
        .toList();
    final isoDate = quest.questDate.isNotEmpty
        ? quest.questDate
        : LocalQuestCatalog.formatIsoLocalDate(DateTime.now());

    return Scrollbar(
      thumbVisibility: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Celebration Banner
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFF2ECC71).withValues(alpha: 0.42),
                    ),
                  ),
                  child: Column(
                    children: [
                      const RedWhaleVectorIllustration(
                        size: 84,
                        isSleeping: true,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _justSubmittedNow
                            ? 'Wave Complete! +1 Fish Coin'
                            : "Today's Mindful Wave Complete",
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _queuedOffline
                            ? 'Saved offline · Will sync automatically · Next wave in $_formattedCountdown'
                            : '🔥 Day ${auth.streak < 1 ? 1 : auth.streak} Streak · Next wave unlocks at 12:00 AM ($_formattedCountdown)',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: 52,
                          minWidth: double.infinity,
                        ),
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.whaleCrimson,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 13,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () => showPolaroidPostcardSheet(
                            context,
                            questHeadline: headline,
                            questDate: isoDate,
                            streakDays: auth.streak < 1 ? 1 : auth.streak,
                            activeThemeId: auth.activeTheme,
                            photoBytes: _sanitizedPhotoBytes,
                            reflectionNote: _noteCtrl.text.trim(),
                            usedGentleSwap: _usedGentleSwap,
                          ),
                          icon: const Icon(Icons.photo_camera_back_rounded),
                          label: const Text(
                            'Share Polaroid Wave Postcard (1:1 & Story)',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Joyful Guest-to-Account Conversion Prompt (only AFTER tasting first magic!)
                if (auth.isGuest) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppTheme.cardWhite,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Save Your Streak & Fish Coin Forever',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.oceanDeep,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Back up your ${auth.streak}-day streak & ${auth.credits} Fish Coin in 1 tap so you never lose them.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                        GoogleButton(
                          onPressed: () async {
                            await GoogleAuthService.signInWithGoogle(context);
                          },
                        ),
                        const SizedBox(height: 8),
                        AccessibleAuthButton(
                          label: 'Save with Email',
                          leadingIcon: const Icon(
                            Icons.mail_outline_rounded,
                            color: AppTheme.oceanDeep,
                            size: 20,
                          ),
                          borderColor: Colors.black26,
                          onPressed: () => showEmailAuthSheet(
                            context,
                            initialRegisterMode: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Global Wave Pulse (Anonymous Collective Human Warmth)
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.drawerCard.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '🌊 You and ${pulse.completedCount} mindful explorers rode today\'s wave',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Anonymous 1-sentence reflections from around the world — zero usernames, zero clout.',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...visibleReflections.map((item) {
                        final rippled = _rippledIds.contains(item.reflectionId);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.20),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '“${item.text}”',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    height: 1.4,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () => _handleSendRipple(item),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: rippled
                                                ? AppTheme.whaleCrimson
                                                      .withValues(alpha: 0.35)
                                                : Colors.white.withValues(
                                                    alpha: 0.08,
                                                  ),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            '👋 Silent Ripple · ${item.ripplesCount}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Semantics(
                                        button: true,
                                        label: 'Report reflection',
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          onTap: () =>
                                              _handleReportReflection(item),
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 4,
                                            ),
                                            child: Text(
                                              'Report',
                                              style: TextStyle(
                                                color: AppTheme.textMuted,
                                                fontSize: 11.5,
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
                      }),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white24),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => const MyTasksScreen(),
                              ),
                            );
                          },
                          child: const Text(
                            'Quest History',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.14,
                            ),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text(
                            'Back to Ocean',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SwapReasonTile extends StatelessWidget {
  final String emoji;
  final String label;
  final VoidCallback onTap;

  const _SwapReasonTile({
    required this.emoji,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _PhotoActionTile({
    required this.icon,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          Material(
            color: Colors.white.withValues(alpha: 0.10),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onBack,
              child: const SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Container(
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
                completed ? 'ALL SET TODAY' : 'WAVE #$taskNumber',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FishCoinIcon(size: 16, color: Colors.amber),
                const SizedBox(width: 5),
                Text(
                  '$coins',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.local_fire_department_rounded,
                  color: AppTheme.whaleLight,
                  size: 17,
                ),
                const SizedBox(width: 3),
                Text(
                  '$streak',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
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
