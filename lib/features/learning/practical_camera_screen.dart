import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../core/widgets/widgets.dart';
import 'models.dart';

/// What the guided recorder returns: the video and when each step started.
class GuidedRecording {
  const GuidedRecording(this.video, this.marks);
  final XFile video;
  final List<StepMark> marks;
}

/// The camera could not start here (no camera, e.g. the simulator, or no
/// permission): the caller falls back to the phone's own camera app.
class UseSystemCamera {
  const UseSystemCamera();
}

/// Full-screen, landscape recorder for a practical test. Before recording it
/// shows the setup and a frame to keep everything inside; while recording, the
/// current step of the guide with a Next button, so the video can be judged
/// step by step (the AI looks at each step's part of the video; the mentor
/// can jump to it). Between steps the recording pauses so the trainee can get
/// ready; the pause is not in the video and the step times stay in video time.
///
/// Pops with a [GuidedRecording], a [UseSystemCamera], or null (closed).
class PracticalCameraScreen extends StatefulWidget {
  const PracticalCameraScreen({super.key, required this.guide});
  final PracticalGuide guide;

  @override
  State<PracticalCameraScreen> createState() => _PracticalCameraScreenState();
}

enum _Phase { starting, ready, countdown, recording, between, stopping }

class _PracticalCameraScreenState extends State<PracticalCameraScreen> {
  CameraController? _camera;
  String? _error;
  _Phase _phase = _Phase.starting;
  int _countdown = 3;
  final _clock = Stopwatch();
  Timer? _ticker;
  int _step = 0;
  final _marks = <StepMark>[];

  /// Whether the camera really paused between steps. If pausing failed the
  /// video (and the clock) kept running, so the step still starts at the
  /// clock's time.
  bool _paused = false;

  List<GuideStep> get _steps => widget.guide.steps;
  int get _minSeconds => widget.guide.minSeconds ?? 0;
  int get _maxSeconds => widget.guide.maxSeconds ?? 300;
  int get _elapsed => _clock.elapsed.inSeconds;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    _start();
  }

  Future<void> _start() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('none', 'No camera');
      final back = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cameras.first);
      // 720p is plenty for the mentor and the AI, and keeps uploads small.
      final c = CameraController(back, ResolutionPreset.high, enableAudio: true);
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _camera = c;
        _phase = _Phase.ready;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// 3-2-1, then starts the recording, or resumes it after a pause between
  /// steps.
  Future<void> _countIn() async {
    final resume = _phase == _Phase.between;
    setState(() {
      _phase = _Phase.countdown;
      _countdown = 3;
    });
    for (var i = 3; i > 0; i--) {
      if (!mounted || _phase != _Phase.countdown) return;
      setState(() => _countdown = i);
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    if (!mounted || _phase != _Phase.countdown) return;
    if (resume) {
      await _resumeStep();
      return;
    }
    try {
      await _camera!.startVideoRecording();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
      return;
    }
    _clock
      ..reset()
      ..start();
    _marks
      ..clear()
      ..addAll([if (_steps.isNotEmpty) StepMark(_steps.first.key, 0)]);
    _step = 0;
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      if (_elapsed >= _maxSeconds) {
        _finish(force: true);
      } else {
        setState(() {});
      }
    });
    if (mounted) setState(() => _phase = _Phase.recording);
  }

  /// Ends the current step: pauses the recording and shows the next step so
  /// the trainee can get ready; [_countIn] resumes it.
  Future<void> _next() async {
    if (_step + 1 >= _steps.length) {
      await _finish();
      return;
    }
    if (_phase != _Phase.recording) return;
    HapticFeedback.selectionClick();
    // Show the pause straight away; the camera catches up.
    setState(() => _phase = _Phase.between);
    try {
      await _camera!.pauseVideoRecording();
      _clock.stop();
      _paused = true;
    } catch (_) {
      _paused = false; // Keeps recording; the step starts when they resume.
    }
    if (mounted) setState(() => _step++);
  }

  Future<void> _resumeStep() async {
    if (_paused) {
      try {
        await _camera!.resumeVideoRecording();
      } catch (e) {
        if (mounted) setState(() => _error = '$e');
        return;
      }
      _clock.start();
      _paused = false;
    }
    if (!mounted) return;
    setState(() {
      _marks.add(StepMark(_steps[_step].key, _clock.elapsedMilliseconds / 1000));
      _phase = _Phase.recording;
    });
  }

  Future<void> _finish({bool force = false}) async {
    // Forced (time is up) can also happen while paused if pausing failed.
    if (_phase != _Phase.recording && !(force && _phase == _Phase.between)) return;
    if (!force && _elapsed < _minSeconds) {
      showSnack(context, context.l10n.recordAtLeast(_minSeconds), error: true);
      return;
    }
    setState(() => _phase = _Phase.stopping);
    _ticker?.cancel();
    _clock.stop();
    try {
      final file = await _camera!.stopVideoRecording();
      if (mounted) Navigator.of(context).pop(GuidedRecording(file, List.of(_marks)));
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _close() async {
    if (_phase == _Phase.recording || _phase == _Phase.countdown || _phase == _Phase.between) {
      final l10n = context.l10n;
      final discard = await confirmDialog(context, title: l10n.discardRecording, confirm: l10n.discard);
      if (!discard || !mounted) return;
      _ticker?.cancel();
      if (_camera?.value.isRecordingVideo ?? false) {
        try {
          await _camera!.stopVideoRecording();
        } catch (_) {}
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _camera?.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.dispose();
  }

  String _time(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = _camera;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: _error != null
            ? _Unavailable(onFallback: () => Navigator.of(context).pop(const UseSystemCamera()), onClose: _close)
            : c == null
                ? const Center(child: CircularProgressIndicator(color: Colors.white))
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(child: CameraPreview(c)),
                      // Framing guide: everything the mentor needs to see stays inside.
                      IgnorePointer(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 64, vertical: 28),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.5),
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Stack(
                            children: [
                              Align(
                                alignment: Alignment.topLeft,
                                child: _RoundIcon(icon: Icons.close, label: l10n.cancel, onTap: _close),
                              ),
                              if (_phase == _Phase.recording || _phase == _Phase.stopping || _step > 0)
                                Align(
                                  alignment: Alignment.topCenter,
                                  child: _RecBadge(_time(_elapsed), paused: _phase == _Phase.between || _phase == _Phase.countdown ? l10n.recordingPausedBadge : null),
                                ),
                              Align(alignment: Alignment.bottomCenter, child: _controls(l10n)),
                            ],
                          ),
                        ),
                      ),
                      if (_phase == _Phase.countdown)
                        Center(
                          child: Text('$_countdown',
                              style: const TextStyle(fontSize: 96, fontWeight: FontWeight.w700, color: Colors.white)),
                        ),
                    ],
                  ),
      ),
    );
  }

  Widget _controls(AppLocalizations l10n) {
    switch (_phase) {
      case _Phase.starting:
      case _Phase.countdown:
      case _Phase.stopping:
        return const SizedBox.shrink();
      case _Phase.ready:
        return _Panel(
          title: l10n.keepInFrame,
          body: widget.guide.setup,
          action: FilledButton.icon(
            onPressed: _countIn,
            icon: const Icon(Icons.fiber_manual_record, color: Colors.redAccent),
            label: Text(l10n.startRecording),
          ),
        );
      case _Phase.recording:
        if (_steps.isEmpty) {
          return _Panel(
            title: null,
            body: null,
            action: FilledButton(onPressed: _finish, child: Text(l10n.stopRecording)),
          );
        }
        final step = _steps[_step];
        final last = _step + 1 >= _steps.length;
        return _Panel(
          eyebrow: l10n.stepOf(_step + 1, _steps.length),
          title: step.title,
          body: step.hint,
          action: FilledButton(onPressed: _next, child: Text(last ? l10n.finishRecording : l10n.nextStep)),
        );
      case _Phase.between:
        final step = _steps[_step];
        return _Panel(
          eyebrow: '${l10n.pausedGetReady} · ${l10n.stepOf(_step + 1, _steps.length)}',
          title: step.title,
          body: step.hint,
          action: FilledButton.icon(
            onPressed: _countIn,
            icon: const Icon(Icons.fiber_manual_record, color: Colors.redAccent),
            label: Text(l10n.startStep(_step + 1)),
          ),
        );
    }
  }
}

class _Panel extends StatelessWidget {
  const _Panel({this.eyebrow, required this.title, required this.body, required this.action});
  final String? eyebrow;
  final String? title;
  final String? body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final hasText = title != null || (body != null && body!.trim().isNotEmpty);
    return Container(
      constraints: const BoxConstraints(maxWidth: 640),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          if (hasText)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (eyebrow != null)
                    Text(eyebrow!, style: const TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.w600)),
                  if (title != null)
                    Text(title!, style: const TextStyle(fontSize: 17, color: Colors.white, fontWeight: FontWeight.w700)),
                  if (body != null && body!.trim().isNotEmpty)
                    Text(body!, maxLines: 3, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: Colors.white70)),
                ],
              ),
            )
          else
            const Spacer(),
          const SizedBox(width: 12),
          // The app theme makes buttons full width; in a row they need a width.
          SizedBox(width: 200, child: action),
        ],
      ),
    );
  }
}

class _RecBadge extends StatelessWidget {
  const _RecBadge(this.time, {this.paused});
  final String time;

  /// Label shown instead of the red dot while the recording is paused.
  final String? paused;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (paused == null)
            const Icon(Icons.circle, size: 10, color: Colors.redAccent)
          else ...[
            const Icon(Icons.pause, size: 14, color: Colors.white),
            const SizedBox(width: 4),
            Text(paused!, style: const TextStyle(color: Colors.white)),
          ],
          const SizedBox(width: 6),
          Text(time, style: const TextStyle(color: Colors.white, fontFeatures: [FontFeature.tabularFigures()])),
        ]),
      );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.black54,
        shape: const CircleBorder(),
        child: IconButton(icon: Icon(icon, color: Colors.white), tooltip: label, onPressed: onTap),
      );
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.onFallback, required this.onClose});
  final VoidCallback onFallback;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.videocam_off_outlined, color: Colors.white70, size: 40),
        const SizedBox(height: 8),
        Text(l10n.cameraUnavailable, style: const TextStyle(color: Colors.white)),
        const SizedBox(height: 16),
        Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 160, child: OutlinedButton(onPressed: onClose, child: Text(l10n.cancel))),
          const SizedBox(width: 12),
          SizedBox(width: 260, child: FilledButton(onPressed: onFallback, child: Text(l10n.useSystemCamera))),
        ]),
      ]),
    );
  }
}
