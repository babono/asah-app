import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/media/media_widgets.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/widgets.dart';
import '../learning/models.dart';
import '../session/people.dart';
import 'mentor_screen.dart';
import 'mentorship_repository.dart';

typedef _Data = ({PracticalSubmission sub, List<RubricCriterion> rubric, AiPracticalCheck? ai, PracticalGuide? guide});

/// Reloaded by live updates when the AI check finishes (app/live_updates.dart).
final practicalScoreProvider = FutureProvider.family<_Data, String>((ref, id) async {
  final repo = ref.watch(mentorshipRepositoryProvider);
  final s = await repo.submission(id);
  final v = s.moduleVersionId;
  final (rubric, ai, guide) = await (
    v == null ? Future.value(<RubricCriterion>[]) : repo.rubric(v),
    // The AI suggestion is a bonus: never let it block scoring.
    repo.aiCheck(id).catchError((_) => null),
    v == null ? Future<PracticalGuide?>.value() : repo.guide(v).catchError((_) => null),
  ).wait;
  return (sub: s, rubric: rubric, ai: ai, guide: guide);
});

/// Mentor watches the recording and scores every rubric line (T3; design screen 5).
class PracticalScoreScreen extends ConsumerStatefulWidget {
  const PracticalScoreScreen({super.key, required this.submissionId});
  final String submissionId;

  @override
  ConsumerState<PracticalScoreScreen> createState() => _PracticalScoreScreenState();
}

class _PracticalScoreScreenState extends ConsumerState<PracticalScoreScreen> {
  final _results = <String, String>{};
  final _feedback = TextEditingController();
  final _video = GlobalKey<StreamVideoState>();

  void _jump(double seconds) => _video.currentState?.seekTo(Duration(milliseconds: (seconds * 1000).round()));
  bool _saving = false;

  @override
  void dispose() {
    _feedback.dispose();
    super.dispose();
  }

  Future<void> _save(List<RubricCriterion> rubric) async {
    final l10n = context.l10n;
    if (_results.length < rubric.length) {
      showSnack(context, l10n.scoreEveryLine, error: true);
      return;
    }
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      final outcome = await ref.read(mentorshipRepositoryProvider).scorePractical(
            widget.submissionId,
            _results,
            feedback: _feedback.text.trim().isEmpty ? null : _feedback.text.trim(),
          );
      ref.invalidate(mentorDashboardProvider);
      if (mounted) showSnack(context, outcome == 'passed' ? l10n.practicalMarkedPassed : l10n.practicalAskedRedo);
    });
    if (mounted) setState(() => _saving = false);
    if (ok && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final data = ref.watch(practicalScoreProvider(widget.submissionId));
    final trainee = data.value == null ? null : ref.watch(peopleProvider(data.value!.sub.userId)).value?[data.value!.sub.userId];

    return Scaffold(
      appBar: AppBar(title: TwoLineTitle(l10n.practicalTest, [trainee?.name, data.value?.sub.moduleTitle].whereType<String>().join(' · '))),
      body: AsyncBody(
        value: data,
        onRetry: () => ref.invalidate(practicalScoreProvider(widget.submissionId)),
        builder: (d) {
          final (:sub, :rubric, :ai, :guide) = d;
          final scored = sub.status != 'pending';
          final steps = guide?.steps ?? const <GuideStep>[];
          final passCount = _results.values.where((v) => v == 'pass').length;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              StreamVideo(
                  key: _video,
                  mediaId: sub.mediaFileId,
                  caption: l10n.recordedInApp(Fmt.dayTime(sub.submittedAt)),
                  height: 200),
              if (sub.stepMarks.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in sub.stepMarks)
                      ActionChip(
                        avatar: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: Text('${_clock(m.at)} · ${steps.where((x) => x.key == m.key).firstOrNull?.title ?? m.key}'),
                        onPressed: () => _jump(m.at),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              if (ai != null && !scored && ai.status != 'failed' && ai.status != 'skipped')
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InfoBanner(
                    icon: Icons.auto_awesome_outlined,
                    text: ai.pending
                        ? l10n.aiChecking
                        : ai.videoUsable == false
                            ? l10n.aiVideoUnclear
                            : l10n.aiYouDecide,
                  ),
                ),
              if (scored)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InfoBanner(icon: Icons.info_outline, text: l10n.alreadyScored),
                ),
              AppCard(
                radius: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(l10n.rubric, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                        Text(l10n.passedOf(passCount, rubric.length),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final c in rubric) ...[
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                  if (c.description != null)
                                    Text(c.description!, style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                                  if (ai?.lines[c.id] case final line? when ai!.status == 'done')
                                    _AiHint(line: line, onJump: line.atSeconds == null ? null : () => _jump(line.atSeconds!)),
                                ],
                              ),
                            ),
                            ChoiceButton(
                              label: l10n.pass,
                              compact: true,
                              selected: _results[c.id] == 'pass',
                              onTap: scored ? null : () => setState(() => _results[c.id] = 'pass'),
                            ),
                            const SizedBox(width: 6),
                            ChoiceButton(
                              label: l10n.redo,
                              compact: true,
                              negative: true,
                              selected: _results[c.id] == 'redo',
                              onTap: scored ? null : () => setState(() => _results[c.id] = 'redo'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _feedback,
                enabled: !scored,
                maxLines: 4,
                minLines: 3,
                decoration: InputDecoration(
                  labelText: l10n.feedbackFor(trainee?.name ?? ''),
                  alignLabelWithHint: true,
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: data.maybeWhen(
        data: (d) {
          if (d.sub.status != 'pending') return null;
          final allPass = _results.length == d.rubric.length && _results.values.every((v) => v == 'pass');
          return BottomBar(
            child: FilledButton(
              onPressed: _saving ? null : () => _save(d.rubric),
              child: Text(allPass ? l10n.pass : l10n.askToRedo),
            ),
          );
        },
        orElse: () => null,
      ),
    );
  }
}

String _clock(double seconds) {
  final s = seconds.floor();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// The AI's suggestion for one rubric line, with a jump to the moment it saw.
class _AiHint extends StatelessWidget {
  const _AiHint({required this.line, this.onJump});
  final AiLine line;
  final VoidCallback? onJump;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (label, color) = switch (line.verdict) {
      'pass' => (l10n.aiPass, AppColors.primary),
      'redo' => (l10n.aiRedo, AppColors.danger),
      _ => (l10n.aiUnsure, AppColors.textMuted),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 4,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.auto_awesome_outlined, size: 14, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
          ]),
          if (onJump != null)
            InkWell(
              onTap: onJump,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.play_arrow_rounded, size: 16, color: AppColors.primary),
                  Text(_clock(line.atSeconds!),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)),
                ]),
              ),
            ),
          if (line.note != null)
            Text(line.note!, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}
