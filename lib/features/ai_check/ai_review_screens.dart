import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/media/media_widgets.dart';
import '../../core/supabase/supabase_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/widgets.dart';
import '../session/session_provider.dart';
import 'ai_check_repository.dart';

/// Outlets where the signed-in user may review AI photo checks.
String aiReviewOutletKey(WidgetRef ref) =>
    (ref.watch(requireSessionProvider).outletsWith('ai_check.review').map((o) => o.id).toList()..sort()).join(',');

String aiVerdictLabel(BuildContext context, AiCheck c) {
  final l10n = context.l10n;
  if (c.reviewVerdict != null) return c.reviewVerdict == 'clean' ? l10n.aiReviewedClean : l10n.aiReviewedNotClean;
  return switch (c.verdict) {
    'clean' => l10n.aiVerdictClean,
    'not_clean' => l10n.aiVerdictNotClean,
    'unsure' => l10n.aiVerdictUnsure,
    _ => l10n.aiVerdictFailed,
  };
}

Tone aiVerdictTone(AiCheck c) {
  final v = c.reviewVerdict ?? c.verdict;
  return switch (v) {
    'clean' => Tone.primary,
    'not_clean' => Tone.danger,
    'unsure' => Tone.warning,
    _ => Tone.neutral,
  };
}

/// Card on the manager's Today and Area screens. Hidden when nothing waits.
class AiReviewEntry extends ConsumerWidget {
  const AiReviewEntry({super.key, this.outletId});

  /// Limit to one outlet (manager Today); null means every outlet the user reviews.
  final String? outletId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = aiReviewOutletKey(ref);
    if (all.isEmpty) return const SizedBox.shrink();
    final ids = outletId == null ? all : (all.split(',').contains(outletId) ? outletId! : '');
    if (ids.isEmpty) return const SizedBox.shrink();
    final count = ref.watch(aiChecksProvider((outletIds: ids, filter: AiReviewFilter.toReview))).value?.length ?? 0;
    if (count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: AppCard(
        radius: AppColors.palette.ornate ? AppColors.palette.cardRadius : 16,
        // Ornate brands use their feature card instead of an amber icon.
        color: AppColors.palette.featureCard,
        borderColor: AppColors.palette.featureBorder,
        onTap: () => context.push(outletId == null ? '/ai-review' : '/ai-review?outlet=$outletId'),
        child: Row(
          children: [
            if (AppColors.palette.solidAccents)
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(10)),
                child: Icon(Icons.auto_awesome_outlined, size: 22, color: AppColors.onPrimary),
              )
            else
              IconTile(Icons.auto_awesome_outlined, tone: AppColors.palette.ornate ? Tone.primary : Tone.warning),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.aiToReviewN(count),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.palette.titleColor),
                  ),
                  Text(
                    context.l10n.aiReviewEntrySubtitle,
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: AppColors.palette.ornate ? AppColors.primary : AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class AiReviewScreen extends ConsumerWidget {
  const AiReviewScreen({super.key, this.outletId});
  final String? outletId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final all = aiReviewOutletKey(ref);
    final ids = outletId != null && all.split(',').contains(outletId) ? outletId! : all;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: TwoLineTitle(
            l10n.aiReviewTitle,
            outletId == null ? null : ref.watch(requireSessionProvider).outlets[outletId]?.name,
          ),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.aiNeedsReview),
              Tab(text: l10n.aiAllChecks),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _CheckList(outletIds: ids, filter: AiReviewFilter.toReview),
            _CheckList(outletIds: ids, filter: AiReviewFilter.all),
          ],
        ),
      ),
    );
  }
}

class _CheckList extends ConsumerWidget {
  const _CheckList({required this.outletIds, required this.filter});
  final String outletIds;
  final AiReviewFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final key = (outletIds: outletIds, filter: filter);
    final checks = ref.watch(aiChecksProvider(key));
    final outlets = ref.watch(requireSessionProvider).outlets;
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(aiChecksProvider(key)),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          AsyncBody(
            value: checks,
            onRetry: () => ref.invalidate(aiChecksProvider(key)),
            builder: (list) => list.isEmpty
                ? EmptyState(
                    icon: Icons.auto_awesome_outlined,
                    message: filter == AiReviewFilter.toReview ? l10n.aiNothingToReview : l10n.aiNoChecksYet,
                  )
                : Column(
                    children: [
                      for (final c in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AiCheckCard(check: c, outletName: outlets[c.outletId]?.name),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class AiCheckCard extends StatelessWidget {
  const AiCheckCard({super.key, required this.check, this.outletName});
  final AiCheck check;
  final String? outletName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = check;
    final firstProblem = c.findings.where((f) => f.isProblem).firstOrNull;
    final summary = firstProblem != null
        ? '${firstProblem.criterion}${firstProblem.note.isEmpty ? '' : ': ${firstProblem.note}'}'
        : c.reasons.firstOrNull;
    return AppCard(
      radius: 16,
      padding: const EdgeInsets.all(12),
      onTap: () => context.push('/ai-review/${c.id}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (c.mediaIds.isNotEmpty)
            SizedBox(width: 72, child: MediaImage(c.mediaIds.first, height: 72))
          else
            const IconTile(Icons.photo_outlined, tone: Tone.neutral, size: 72),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.itemLabel ?? '', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text(
                  [outletName, c.templateName, Fmt.dayTime(c.createdAt)].whereType<String>().join(' · '),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Pill(aiVerdictLabel(context, c), tone: aiVerdictTone(c), small: true),
                    if (c.confidence != null && !c.isReviewed)
                      Pill(l10n.aiConfidence(Fmt.pct(c.confidence! * 100)), tone: Tone.neutral, small: true),
                    if (c.suppliesMissing.isNotEmpty) Pill(l10n.aiRestock, tone: Tone.info, small: true),
                  ],
                ),
                if (summary != null && summary.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: AppColors.textStrong),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AiCheckDetailScreen extends ConsumerStatefulWidget {
  const AiCheckDetailScreen({super.key, required this.checkId});
  final String checkId;

  @override
  ConsumerState<AiCheckDetailScreen> createState() => _AiCheckDetailScreenState();
}

class _AiCheckDetailScreenState extends ConsumerState<AiCheckDetailScreen> {
  bool _busy = false;

  Future<void> _review(AiCheck c, {required bool clean}) async {
    final l10n = context.l10n;
    final note = await promptText(
      context,
      title: clean ? l10n.aiMarkClean : l10n.aiMarkNotClean,
      hint: l10n.aiReviewNoteHint,
      required: false,
    );
    if (note == null || !mounted) return;
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => ref.read(aiCheckRepositoryProvider).review(c.id, clean: clean, note: note),
      success: l10n.aiReviewSaved,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      ref.invalidate(aiCheckProvider(c.id));
      ref.invalidate(aiChecksProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final check = ref.watch(aiCheckProvider(widget.checkId));
    final me = ref.watch(currentUserIdProvider);
    return Scaffold(
      appBar: AppBar(title: TwoLineTitle(l10n.aiReviewTitle, check.value?.itemLabel)),
      body: AsyncBody(
        value: check,
        onRetry: () => ref.invalidate(aiCheckProvider(widget.checkId)),
        builder: (c) {
          final outlet = ref.watch(requireSessionProvider).outlets[c.outletId]?.name;
          final problems = c.findings.where((f) => f.isProblem).toList();
          final ok = c.findings.where((f) => f.isOk).toList();
          final unseen = c.findings.where((f) => !f.isProblem && !f.isOk).toList();
          final ownRun = c.submittedBy != null && c.submittedBy == me;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Text(
                [outlet, c.templateName, Fmt.dayTime(c.createdAt)].whereType<String>().join(' · '),
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  Pill(aiVerdictLabel(context, c), tone: aiVerdictTone(c)),
                  if (c.confidence != null) Pill(l10n.aiConfidence(Fmt.pct(c.confidence! * 100)), tone: Tone.neutral),
                ],
              ),
              if (c.mode == 'shadow') ...[
                const SizedBox(height: 12),
                InfoBanner(icon: Icons.science_outlined, text: l10n.aiShadowNote),
              ],
              const SizedBox(height: 16),
              for (final id in c.mediaIds)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: MediaImage(id, height: 240)),
              if (c.photoUsable == false) ...[
                InfoBanner(icon: Icons.blur_on, text: l10n.aiPhotosUnclear, danger: true),
                const SizedBox(height: 10),
              ],
              if (c.areasMissing.isNotEmpty) ...[
                InfoBanner(
                  icon: Icons.photo_camera_outlined,
                  text: l10n.aiAreasMissing(c.areasMissing.join(', ')),
                  danger: true,
                ),
                const SizedBox(height: 10),
              ],
              if (c.suppliesMissing.isNotEmpty) ...[
                InfoBanner(icon: Icons.inventory_2_outlined, text: l10n.aiRestockItems(c.suppliesMissing.join(', '))),
                const SizedBox(height: 10),
              ],
              if (problems.isNotEmpty) _Findings(title: l10n.aiProblems, list: problems, tone: Tone.danger),
              if (ok.isNotEmpty) _Findings(title: l10n.aiLooksOk, list: ok, tone: Tone.primary),
              if (unseen.isNotEmpty) _Findings(title: l10n.aiNotVisible, list: unseen, tone: Tone.neutral),
              if (c.findings.isEmpty && c.reasons.isNotEmpty) ...[
                for (final r in c.reasons) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $r')),
                const SizedBox(height: 12),
              ],
              if (c.issueId != null || c.restockIssueId != null)
                Wrap(
                  spacing: 8,
                  children: [
                    if (c.issueId != null)
                      OutlinedButton.icon(
                        onPressed: () => context.push('/issues/${c.issueId}'),
                        icon: const Icon(Icons.report_outlined, size: 18),
                        label: Text(l10n.aiOpenIssue),
                      ),
                    if (c.restockIssueId != null)
                      OutlinedButton.icon(
                        onPressed: () => context.push('/issues/${c.restockIssueId}'),
                        icon: const Icon(Icons.inventory_2_outlined, size: 18),
                        label: Text(l10n.aiOpenRestockIssue),
                      ),
                  ],
                ),
              const SizedBox(height: 20),
              if (c.isReviewed)
                AppCard(
                  radius: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        aiVerdictLabel(context, c),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      if (c.reviewedAt != null)
                        Text(
                          l10n.aiReviewedAt(Fmt.dayTime(c.reviewedAt!)),
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                      if (c.reviewNote != null && c.reviewNote!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('"${c.reviewNote}"'),
                      ],
                    ],
                  ),
                )
              else if (c.isDone && ownRun)
                InfoBanner(icon: Icons.person_outline, text: l10n.aiOwnChecklist)
              else if (c.isDone) ...[
                SectionTitle(l10n.aiIsItClean),
                if (c.hasAiIssue) ...[
                  Text(l10n.aiCleanClosesIssue, style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: ChoiceButton(
                        label: l10n.aiMarkClean,
                        selected: false,
                        onTap: _busy ? null : () => _review(c, clean: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceButton(
                        label: l10n.aiMarkNotClean,
                        negative: true,
                        selected: false,
                        onTap: _busy ? null : () => _review(c, clean: false),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Findings extends StatelessWidget {
  const _Findings({required this.title, required this.list, required this.tone});
  final String title;
  final List<AiFinding> list;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: tone.fg),
          ),
          const SizedBox(height: 6),
          GroupedCard(
            children: [
              for (final f in list)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.criterion, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      if (f.note.isNotEmpty)
                        Text(f.note, style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
