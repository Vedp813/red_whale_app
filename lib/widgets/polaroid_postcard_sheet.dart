import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../theme/app_theme.dart';
import '../theme/ocean_themes.dart';
import 'app_toast.dart';
import 'vector_whale_art.dart';

Future<void> showPolaroidPostcardSheet(
  BuildContext context, {
  required String questHeadline,
  required String questDate,
  required int streakDays,
  required String activeThemeId,
  Uint8List? photoBytes,
  String? reflectionNote,
  bool usedGentleSwap = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _PolaroidPostcardModal(
      questHeadline: questHeadline,
      questDate: questDate,
      streakDays: streakDays,
      activeThemeId: activeThemeId,
      photoBytes: photoBytes,
      reflectionNote: reflectionNote,
      usedGentleSwap: usedGentleSwap,
    ),
  );
}

class _PolaroidPostcardModal extends StatefulWidget {
  final String questHeadline;
  final String questDate;
  final int streakDays;
  final String activeThemeId;
  final Uint8List? photoBytes;
  final String? reflectionNote;
  final bool usedGentleSwap;

  const _PolaroidPostcardModal({
    required this.questHeadline,
    required this.questDate,
    required this.streakDays,
    required this.activeThemeId,
    this.photoBytes,
    this.reflectionNote,
    this.usedGentleSwap = false,
  });

  @override
  State<_PolaroidPostcardModal> createState() => _PolaroidPostcardModalState();
}

class _PolaroidPostcardModalState extends State<_PolaroidPostcardModal> {
  final GlobalKey _boundaryKey = GlobalKey();
  bool _isStoryFormat = false; // false = 1:1 Square, true = 9:16 Story
  bool _sharing = false;

  Future<void> _exportAndShare() async {
    if (_sharing) return;
    setState(() => _sharing = true);

    try {
      final boundary =
          _boundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        setState(() => _sharing = false);
        return;
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        setState(() => _sharing = false);
        return;
      }
      final pngBytes = byteData.buffer.asUint8List();
      final shareText =
          '🌊 Rode today\'s mindful wave on Red Whale (Day ${widget.streakDays}): "${widget.questHeadline}"';

      if (kIsWeb) {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                pngBytes,
                mimeType: 'image/png',
                name: 'redwhale_wave.png',
              ),
            ],
            text: shareText,
          ),
        );
      } else {
        final tempDir = await getTemporaryDirectory();
        final fmtTag = _isStoryFormat ? 'story_9x16' : 'square_1x1';
        final file = File(
          '${tempDir.path}/redwhale_${widget.questDate}_$fmtTag.png',
        );
        await file.writeAsBytes(pngBytes, flush: true);
        await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], text: shareText),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          'Could not export Polaroid postcard: $e',
          type: AppToastType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _sharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = OceanThemes.byId(widget.activeThemeId);

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 24, 10, 14),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
      decoration: BoxDecoration(
        color: AppTheme.drawerBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Polaroid Wave Postcard',
              style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Zero follower counts — just your mindful moment.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textMuted, fontSize: 12.5),
            ),
            const SizedBox(height: 14),

            // 1:1 Square vs 9:16 Story Segmented Toggle
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  _FormatChip(
                    label: '1:1 Postcard',
                    selected: !_isStoryFormat,
                    onTap: () => setState(() => _isStoryFormat = false),
                  ),
                  _FormatChip(
                    label: '9:16 Story',
                    selected: _isStoryFormat,
                    onTap: () => setState(() => _isStoryFormat = true),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Renderable Polaroid Canvas (isolated at 1.0x print scale & exact aspect ratio)
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: RepaintBoundary(
                  key: _boundaryKey,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.noScaling,
                    ),
                    child: _PolaroidCanvasCard(
                      isStoryFormat: _isStoryFormat,
                      palette: palette,
                      questHeadline: widget.questHeadline,
                      questDate: widget.questDate,
                      streakDays: widget.streakDays,
                      photoBytes: widget.photoBytes,
                      reflectionNote: widget.reflectionNote,
                      usedGentleSwap: widget.usedGentleSwap,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 18),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: 54,
                minWidth: double.infinity,
              ),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.whaleCrimson,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _sharing ? null : _exportAndShare,
                icon: _sharing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.ios_share_rounded, size: 20),
                label: Text(
                  _sharing
                      ? 'Rendering Postcard…'
                      : 'Share Polaroid Wave Postcard',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormatChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FormatChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.whaleCrimson : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppTheme.textMuted,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _PolaroidCanvasCard extends StatelessWidget {
  final bool isStoryFormat;
  final OceanThemePalette palette;
  final String questHeadline;
  final String questDate;
  final int streakDays;
  final Uint8List? photoBytes;
  final String? reflectionNote;
  final bool usedGentleSwap;

  const _PolaroidCanvasCard({
    required this.isStoryFormat,
    required this.palette,
    required this.questHeadline,
    required this.questDate,
    required this.streakDays,
    this.photoBytes,
    this.reflectionNote,
    required this.usedGentleSwap,
  });

  @override
  Widget build(BuildContext context) {
    final double cardWidth = isStoryFormat ? 248 : 292;
    final double cardHeight = isStoryFormat ? 440 : 292;
    final trimmedNote = reflectionNote?.trim();

    return Container(
      width: cardWidth,
      height: cardHeight,
      padding: EdgeInsets.all(isStoryFormat ? 18 : 14),
      decoration: BoxDecoration(
        gradient: palette.backgroundGradient(),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Center(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
          decoration: BoxDecoration(
            color: const Color(0xFFFCFBF7),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.32),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (photoBytes != null && photoBytes!.isNotEmpty)
                        Image.memory(photoBytes!, fit: BoxFit.cover)
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                palette.topColor,
                                palette.midColor,
                                palette.bottomColor,
                              ],
                            ),
                          ),
                          child: const Center(
                            child: RedWhaleVectorIllustration(
                              size: 96,
                              showWaterSpout: true,
                            ),
                          ),
                        ),
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.62),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '🔥 Day ${streakDays < 1 ? 1 : streakDays}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      if (usedGentleSwap)
                        Positioned(
                          bottom: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFF0C4A6E,
                              ).withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              '🌧️ Gentle Wave',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                questHeadline,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF0C354A),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              if (isStoryFormat &&
                  trimmedNote != null &&
                  trimmedNote.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '“$trimmedNote”',
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF3E5C6D),
                    fontSize: 11.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      questDate,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF6B8290),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppTheme.whaleCrimson,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'RED WHALE',
                        style: TextStyle(
                          color: AppTheme.whaleCrimson,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
