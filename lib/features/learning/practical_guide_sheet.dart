import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/media/media_widgets.dart';
import '../../core/theme/app_colors.dart';
import 'models.dart';

/// Swipeable cards that walk the trainee through the practical test before
/// recording: the camera setup, one card per step (with the rubric lines the
/// mentor checks on that step) and a last card to start recording.
///
/// Resolves to true when the trainee taps "Start recording".
Future<bool> showPracticalGuide(
  BuildContext context, {
  required PracticalGuide guide,
  required List<RubricCriterion> rubric,
}) async {
  final start = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.92,
      child: _GuideSheet(guide: guide, rubric: rubric),
    ),
  );
  return start ?? false;
}

class _GuideSheet extends StatefulWidget {
  const _GuideSheet({required this.guide, required this.rubric});
  final PracticalGuide guide;
  final List<RubricCriterion> rubric;

  @override
  State<_GuideSheet> createState() => _GuideSheetState();
}

class _GuideSheetState extends State<_GuideSheet> {
  final _pages = PageController();
  int _page = 0;

  PracticalGuide get _g => widget.guide;
  bool get _hasSetup => (_g.setup?.trim().isNotEmpty ?? false) || _g.exampleMediaId != null;
  int get _count => (_hasSetup ? 1 : 0) + _g.steps.length + 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) =>
      _pages.animateToPage(page, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);

  Widget _pageAt(int i) {
    if (_hasSetup && i == 0) return _SetupCard(guide: _g);
    final s = i - (_hasSetup ? 1 : 0);
    if (s < _g.steps.length) {
      final step = _g.steps[s];
      return _StepCard(
        step: step,
        n: s + 1,
        total: _g.steps.length,
        checks: widget.rubric.where((r) => r.step == step.key).toList(),
      );
    }
    return _ReadyCard(steps: _g.steps.length);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final last = _page == _count - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(l10n.howToRecord, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pages,
            itemCount: _count,
            onPageChanged: (p) => setState(() => _page = p),
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _pageAt(i),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Dots(count: _count, current: _page),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                if (_page > 0) ...[
                  Expanded(
                    child: OutlinedButton(onPressed: () => _go(_page - 1), child: Text(l10n.previous)),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: last
                      ? FilledButton.icon(
                          onPressed: () => Navigator.of(context).pop(true),
                          icon: const Icon(Icons.fiber_manual_record, color: Colors.redAccent),
                          label: Text(l10n.startRecording),
                        )
                      : FilledButton(onPressed: () => _go(_page + 1), child: Text(l10n.guideNext)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The rounded, scrollable body every card shares.
class _CardFrame extends StatelessWidget {
  const _CardFrame({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      );
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 12, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: AppColors.primary),
      );
}

class _SetupCard extends StatelessWidget {
  const _SetupCard({required this.guide});
  final PracticalGuide guide;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _CardFrame(
      children: [
        _Eyebrow(l10n.guideBeforeYouStart),
        const SizedBox(height: 6),
        Text(l10n.guideSetupTitle, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.2)),
        if (guide.exampleMediaId != null) ...[
          const SizedBox(height: 16),
          MediaImage(guide.exampleMediaId!, height: 200, caption: l10n.exampleFraming),
        ],
        if (guide.setup?.trim().isNotEmpty ?? false) ...[
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.videocam_outlined, size: 20, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(child: Text(guide.setup!, style: const TextStyle(fontSize: 15, height: 1.45))),
            ],
          ),
        ],
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.step, required this.n, required this.total, required this.checks});
  final GuideStep step;
  final int n;
  final int total;
  final List<RubricCriterion> checks;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cue = step.cue?.trim() ?? '';
    final hint = step.hint?.trim() ?? '';
    return _CardFrame(
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primarySoft,
              child: Text('$n', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
            ),
            const SizedBox(width: 12),
            _Eyebrow(l10n.stepOf(n, total)),
          ],
        ),
        const SizedBox(height: 14),
        Text(step.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.2)),
        if (cue.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(cue, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.35)),
        ],
        if (hint.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            hint,
            style: cue.isNotEmpty
                ? TextStyle(fontSize: 14, height: 1.45, color: AppColors.textSecondary)
                : const TextStyle(fontSize: 16, height: 1.45),
          ),
        ],
        if (checks.isNotEmpty) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.mentorChecksHere, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                for (final c in checks)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle_outline, size: 18, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              if (c.description != null)
                                Text(c.description!, style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ReadyCard extends StatelessWidget {
  const _ReadyCard({required this.steps});
  final int steps;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _CardFrame(
      children: [
        const SizedBox(height: 24),
        Icon(Icons.videocam_rounded, size: 56, color: AppColors.primary),
        const SizedBox(height: 16),
        Text(l10n.guideReadyTitle,
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Text(
          steps > 0 ? l10n.guideReadyBody : l10n.guideReadyBodyNoSteps,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, height: 1.45, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.current});
  final int count;
  final int current;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == current ? 18 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: i == current ? AppColors.primary : AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      );
}
