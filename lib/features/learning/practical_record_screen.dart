import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../core/l10n/l10n.dart';
import '../../core/media/camera.dart';
import '../../core/media/media_repository.dart';
import '../../core/offline/connectivity.dart';
import '../../core/offline/local_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/errors.dart';
import '../../core/widgets/widgets.dart';
import 'learning_repository.dart';
import 'models.dart';
import 'practical_camera_screen.dart';
import 'practical_guide_sheet.dart';

/// Trainee records the practical test in the app; the mentor scores it (T3).
class PracticalRecordScreen extends ConsumerStatefulWidget {
  const PracticalRecordScreen({super.key, required this.assignmentId});
  final String assignmentId;

  @override
  ConsumerState<PracticalRecordScreen> createState() => _PracticalRecordScreenState();
}

class _PracticalRecordScreenState extends ConsumerState<PracticalRecordScreen> {
  XFile? _video;
  List<StepMark> _marks = const [];
  VideoPlayerController? _preview;
  bool _uploading = false;
  double _progress = 0;
  bool _guideChecked = false;

  @override
  void dispose() {
    _preview?.dispose();
    super.dispose();
  }

  /// Opens the swipeable guide; recording starts if the trainee taps
  /// "Start recording" on its last card.
  Future<void> _openGuide() async {
    final d = ref.read(moduleDetailProvider(widget.assignmentId)).value;
    final guide = d?.guide;
    if (guide == null || guide.isEmpty) return;
    final start = await showPracticalGuide(context, guide: guide, rubric: d?.rubric ?? const []);
    if (start && mounted && !_uploading) await _record();
  }

  /// The guide opens by itself the first time a trainee opens this test.
  void _maybeAutoOpenGuide(PracticalGuide? guide) {
    if (_guideChecked || guide == null || guide.isEmpty) return;
    _guideChecked = true;
    final store = ref.read(localStoreProvider);
    final key = 'guide_seen:${widget.assignmentId}';
    if (store.getString(key) != null) return;
    store.setString(key, '1');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openGuide();
    });
  }

  /// Guided in-app recorder (setup, frame, steps with Next); the phone's own
  /// camera app when this device has no usable camera (e.g. the simulator).
  Future<void> _record() async {
    final guide = ref.read(moduleDetailProvider(widget.assignmentId)).value?.guide ?? const PracticalGuide();
    XFile? v;
    var marks = const <StepMark>[];
    if (usingTestCamera) {
      v = await recordVideo();
    } else {
      final result = await Navigator.of(context, rootNavigator: true).push<Object?>(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => PracticalCameraScreen(guide: guide)),
      );
      if (result is GuidedRecording) {
        v = result.video;
        marks = result.marks;
      } else if (result is UseSystemCamera) {
        v = await recordVideo(maxDuration: Duration(seconds: guide.maxSeconds ?? 300));
      }
    }
    if (v == null) return;
    await _preview?.dispose();
    final c = VideoPlayerController.file(File(v.path));
    await c.initialize();
    if (!mounted) return c.dispose();
    setState(() {
      _video = v;
      _marks = marks;
      _preview = c;
    });
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    setState(() {
      _uploading = true;
      _progress = 0;
    });
    try {
      final mediaId = await ref.read(mediaRepositoryProvider).uploadVideo(_video!,
          kind: 'practical_video', onProgress: (p) => mounted ? setState(() => _progress = p) : null);
      await ref.read(learningRepositoryProvider).submitPractical(widget.assignmentId, mediaId, steps: _marks);
      ref.invalidate(moduleDetailProvider(widget.assignmentId));
      if (!mounted) return;
      showSnack(context, l10n.practicalSent);
      context.pop();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detail = ref.watch(moduleDetailProvider(widget.assignmentId));
    final online = ref.watch(isOnlineProvider).value ?? true;
    final c = _preview;
    if (detail.hasValue) _maybeAutoOpenGuide(detail.value?.guide);

    return Scaffold(
      appBar: AppBar(title: TwoLineTitle(l10n.practicalTest, detail.value?.assignment.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              height: 220,
              color: AppColors.videoBackground,
              alignment: Alignment.center,
              child: c == null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.videocam_outlined, size: 40, color: Colors.white70),
                        const SizedBox(height: 8),
                        Text(l10n.recordInApp, style: const TextStyle(color: Colors.white70)),
                      ],
                    )
                  : GestureDetector(
                      onTap: () => setState(() => c.value.isPlaying ? c.pause() : c.play()),
                      child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          if (detail.value?.guide case final guide? when !guide.isEmpty) ...[
            _GuideEntry(steps: guide.steps.length, onTap: _openGuide),
            const SizedBox(height: 16),
          ],
          AppCard(
            radius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.whatMentorChecks, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                for (final r in detail.value?.rubric ?? const [])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle_outline, size: 18, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              if (r.description != null)
                                Text(r.description!,
                                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (!online) ...[
            const SizedBox(height: 12),
            InfoBanner(icon: Icons.wifi_off_rounded, text: l10n.needConnectionToSend),
          ],
        ],
      ),
      bottomNavigationBar: BottomBar(
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _uploading ? null : _record,
                child: Text(_video == null ? l10n.record : l10n.recordAgain),
              ),
            ),
            if (_video != null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _uploading || !online ? null : _submit,
                  child: _uploading
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5, value: _progress > 0 ? _progress : null, color: AppColors.primary)),
                          const SizedBox(width: 10),
                          Text(l10n.uploadingPercent((_progress * 100).round())),
                        ])
                      : Text(l10n.sendToMentor),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Reopens the swipeable "How to record" cards.
class _GuideEntry extends StatelessWidget {
  const _GuideEntry({required this.steps, required this.onTap});
  final int steps;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppCard(
      radius: 16,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.style_outlined, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.howToRecord, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text(
                  steps > 0 ? l10n.guideEntrySubtitle(steps) : l10n.guideEntrySubtitleNoSteps,
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}
