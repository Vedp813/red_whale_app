import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';
import 'dart:typed_data';
import '../services/api_service.dart';
import '../widgets/tosty.dart';
import '../models/task_model.dart';
import '../theme/app_theme.dart';

class TaskSheet extends StatefulWidget {
  const TaskSheet({super.key, required this.task, required this.token});
  final TaskModel task;
  final String token;

  @override
  State<TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<TaskSheet> {
  final _noteCtrl = TextEditingController();
  File? _photo;
  List<int>? _photoBytes;
  String? _photoName;
  bool _submitting = false;
  bool _submitted = false;

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    try {
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;

      // Try to use a File path first (fast), else fallback to bytes.
      if (picked.path.isNotEmpty) {
        final file = File(picked.path);
        if (await file.exists()) {
          setState(() { _photo = file; _photoBytes = null; _photoName = null; });
          return;
        }
      }

      // Fallback: read bytes (works for iCloud/PHAssets where path isn't available)
      final bytes = await picked.readAsBytes();
      setState(() { _photo = null; _photoBytes = bytes; _photoName = picked.name; });
    } catch (e) {
      if (mounted) showTosty(context, 'Image pick failed: $e', type: TostyType.error);
    }
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final note = _noteCtrl.text.trim();

      // Prefer File when available, otherwise send bytes
      if (_photo != null) {
        await ApiService.submitTask(idToken: widget.token, msg: note.isEmpty ? ' ' : note, imageFile: _photo);
      } else if (_photoBytes != null && _photoBytes!.isNotEmpty) {
        await ApiService.submitTask(idToken: widget.token, msg: note.isEmpty ? ' ' : note, imageBytes: _photoBytes, filename: _photoName);
      } else {
        await ApiService.submitTask(idToken: widget.token, msg: note.isEmpty ? ' ' : note);
      }

      setState(() { _submitted = true; _submitting = false; });
    } catch (e) {
      setState(() => _submitting = false);
      if (!mounted) return;
      if (e is ApiException) {
        // Show clear message depending on status
        final code = e.statusCode;
        final body = e.body.isNotEmpty ? e.body : 'Server returned $code';
        showTosty(context, 'Submission failed: $body', type: TostyType.error);
      } else {
        showTosty(context, 'Submission failed: $e', type: TostyType.error);
      }
    }
  }

  @override
  void dispose() { _noteCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: EdgeInsets.fromLTRB(24, 28, 24, 24 + bottom),
      decoration: BoxDecoration(color: AppTheme.cardWhite, borderRadius: BorderRadius.circular(28)),
      child: _submitted ? const _SuccessBody() : _FormBody(task: widget.task, photo: _photo, photoBytes: _photoBytes, photoName: _photoName, noteCtrl: _noteCtrl, submitting: _submitting, onPickImage: _pickImage, onSubmit: _submit),
    );
  }
}

class _SuccessBody extends StatelessWidget {
  const _SuccessBody();
  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 72, height: 72, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE8F9F0)), child: const Icon(Icons.check_rounded, color: Color(0xFF27AE60), size: 40)),
      const SizedBox(height: 16),
      const Text('Task submitted!', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppTheme.oceanDeep)),
      const SizedBox(height: 8),
      const Text('Great work today.\nCome back tomorrow for your next challenge.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54, fontSize: 14, height: 1.6)),
      const SizedBox(height: 28),
      SizedBox(width: double.infinity, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppTheme.oceanDeep, foregroundColor: AppTheme.cardWhite, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0), onPressed: () => Navigator.pop(context), child: const Text('Done'))),
    ]);
  }
}

class _FormBody extends StatelessWidget {
  const _FormBody({required this.task, required this.photo, required this.photoBytes, required this.photoName, required this.noteCtrl, required this.submitting, required this.onPickImage, required this.onSubmit});
  final TaskModel task;
  final File? photo;
  final List<int>? photoBytes;
  final String? photoName;
  final TextEditingController noteCtrl;
  final bool submitting;
  final VoidCallback onPickImage;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Container(width: 4, height: 26, decoration: BoxDecoration(color: AppTheme.whaleCrimson, borderRadius: BorderRadius.circular(2))), const SizedBox(width: 10), const Text("Today's Task", style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppTheme.oceanDeep))]),
      const SizedBox(height: 16),
      Container(width: double.infinity, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFFF0F6FA), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFD4E8F2))), child: Text(task.task, style: const TextStyle(fontSize: 15, height: 1.6, color: Color(0xFF1A3A4A)))),
      const SizedBox(height: 20),
      GestureDetector(onTap: onPickImage, child: AnimatedContainer(duration: const Duration(milliseconds: 250), width: double.infinity, height: (photo != null || photoBytes != null) ? 190 : 90, decoration: BoxDecoration(color: const Color(0xFFF5F8FA), borderRadius: BorderRadius.circular(14), border: Border.all(color: (photo != null || photoBytes != null) ? AppTheme.oceanMid.withOpacity(0.5) : const Color(0xFFCCDDE6), width: 1.5)), child: (photo != null)
          ? ClipRRect(borderRadius: BorderRadius.circular(13), child: Image.file(photo!, fit: BoxFit.cover))
          : (photoBytes != null)
        ? ClipRRect(borderRadius: BorderRadius.circular(13), child: Image.memory(Uint8List.fromList(photoBytes!), fit: BoxFit.cover))
        : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_a_photo_outlined, size: 28, color: AppTheme.textMuted), SizedBox(height: 6), Text('Tap to upload a photo', style: TextStyle(color: AppTheme.textMuted, fontSize: 13))])),
      ),
      const SizedBox(height: 14),
      TextField(controller: noteCtrl, maxLines: 3, style: const TextStyle(fontSize: 14, color: Color(0xFF1A3A4A)), decoration: InputDecoration(hintText: 'Add a note (optional)…', hintStyle: const TextStyle(color: AppTheme.textMuted), filled: true, fillColor: const Color(0xFFF5F8FA), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFCCDDE6), width: 1.5)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFCCDDE6), width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppTheme.oceanMid, width: 1.5)), contentPadding: const EdgeInsets.all(14))),
      const SizedBox(height: 20),
      SizedBox(width: double.infinity, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppTheme.whaleCrimson, foregroundColor: AppTheme.cardWhite, disabledBackgroundColor: Colors.black12, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0), onPressed: submitting ? null : onSubmit, child: submitting ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Submit Task', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))))
    ]);
  }
}

class AllSetSheet extends StatelessWidget {
  const AllSetSheet({super.key});
  @override
  Widget build(BuildContext context) {
    return Container(margin: const EdgeInsets.fromLTRB(12, 0, 12, 12), padding: const EdgeInsets.fromLTRB(24, 32, 24, 32), decoration: BoxDecoration(color: AppTheme.cardWhite, borderRadius: BorderRadius.circular(28)), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 80, height: 80, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFDECEE)), child: Center(child: Image.asset('assets/logo.png', width: 50, height: 50, errorBuilder: (_, __, ___) => const Icon(Icons.phishing_rounded, size: 40, color: AppTheme.whaleCrimson)))),
      const SizedBox(height: 20),
      const Text("You're all set today! 🎉", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppTheme.oceanDeep)),
      const SizedBox(height: 8),
      const Text("You've already completed your task.\nCome back tomorrow for a new one.", textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: Colors.black54, height: 1.6)),
      const SizedBox(height: 28),
      SizedBox(width: double.infinity, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppTheme.oceanDeep, foregroundColor: AppTheme.cardWhite, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0), onPressed: () => Navigator.pop(context), child: const Text('Got it', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)))),
    ]));
  }
}
