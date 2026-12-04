import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/l10n/l10n.dart';
import '../../core/supabase/supabase_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/widgets.dart';
import '../ai_check/ai_review_screens.dart';
import '../ai_check/ai_check_repository.dart';
import '../checklists/checklist_repository.dart';
import '../checklists/models.dart';
import '../issues/issue_repository.dart';
import '../issues/issue_widgets.dart';
import '../mentorship/formal_training_repository.dart';
import '../mentorship/formal_training_screens.dart';
import '../mentorship/mentorship_repository.dart';
import '../notifications/notifications_screen.dart';
import '../session/people.dart';
import '../session/session_provider.dart';
import '../../app/home_shell.dart';
import 'today_widgets.dart';

/// People at an outlet with overdue modules (v_training_progress).
final behindAtOutletProvider = FutureProvider.family<List<({String userId, int overdue})>, String>((ref, outletId) async {
  final rows = await ref
      .watch(supabaseProvider)
      .from('v_training_progress')
      .select('user_id, overdue')
      .eq('outlet_id', outletId)
      .gt('overdue', 0);
  return (rows as List).map((r) => (userId: r['user_id'] as String, overdue: (r['overdue'] as num).toInt())).toList();
});

final outletMentorshipsProvider = FutureProvider.family<List<Mentorship>, String>(
  (ref, outletId) => ref.watch(mentorshipRepositoryProvider).atOutlet(outletId),
);

/// Outlet manager Today: checklist status, open issues and training
/// escalations on one page (A7, S1, M4; design screen 6). Area managers open
/// it for any outlet in their area.
class ManagerTodayScreen extends ConsumerWidget {
  const ManagerTodayScreen({super.key, this.outletId});
  final String? outletId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final session = ref.watch(requireSessionProvider);
    final outlet = outletId == null ? session.managedOutlet : session.outlets[outletId];
    if (outlet == null) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.noOutletAssigned)));
    }
    final runs = ref.watch(outletRunsTodayProvider(outlet.id));
    final issues = ref.watch(outletIssuesProvider(outlet.id));
    final standalone = outletId != null;

    Future<void> refresh() async {
      ref.invalidate(outletRunsTodayProvider(outlet.id));
      ref.invalidate(outletIssuesProvider(outlet.id));
      ref.invalidate(behindAtOutletProvider(outlet.id));
      ref.invalidate(outletMentorshipsProvider(outlet.id));
      ref.invalidate(outletFormalTrainingsProvider(outlet.id));
      ref.invalidate(myRunsTodayProvider);
      ref.invalidate(aiChecksProvider);
    }

    final overline =
        '${l10n.outletManager} · ${DateFormat.EEEE(Localizations.localeOf(context).toString()).format(DateTime.now())}';
    // Bandar Nelayan: header and stat tiles sit on a full-width navy band
    // that runs up under the status bar.
    final band = !standalone && AppColors.palette.band;
    final head = <Widget>[
      if (band)
        BrandBand(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _BrandHeader(overline: overline, outletName: outlet.name, onBand: true),
                _Stats(runs: runs.value, issues: issues.value),
              ],
            ),
          ),
        )
      else ...[
        if (!standalone && AppColors.palette.ornate)
          _BrandHeader(overline: overline, outletName: outlet.name)
        else if (!standalone)
          TabHeader(
            padding: const EdgeInsets.fromLTRB(0, 24, 0, 16),
            overline: overline,
            title: l10n.outletToday(outlet.name),
            trailing: const NotificationBell(),
          )
        else
          const SizedBox(height: 16),
        if (!standalone) const SyncBanner(),
        _Stats(runs: runs.value, issues: issues.value),
      ],
    ];
    final rest = <Widget>[
      if (band) ...[const SizedBox(height: 10), const SyncBanner()],
      AiReviewEntry(outletId: outlet.id),
      const SizedBox(height: 24),
      SectionTitle(l10n.checklistsByShift, ornament: 'checklists'),
      AsyncBody(
        value: runs,
        onRetry: () => ref.invalidate(outletRunsTodayProvider(outlet.id)),
        builder: (list) => list.isEmpty
            ? EmptyState(icon: Icons.fact_check_outlined, message: l10n.noChecklistsScheduledToday)
            : _ShiftList(runs: list),
      ),
      const SizedBox(height: 24),
      SectionTitle(
        l10n.openIssues,
        ornament: 'issues',
        trailing: standalone
            ? null
            : AppColors.palette.ornate
                ? _RoundLink(
                    label: l10n.allIssues,
                    onTap: () => ref.read(homeTabProvider.notifier).select(HomeTab.issues),
                  )
                : TextButton(
                    onPressed: () => ref.read(homeTabProvider.notifier).select(HomeTab.issues),
                    child: Text(l10n.allIssues),
                  ),
      ),
      AsyncBody(
        value: issues,
        onRetry: () => ref.invalidate(outletIssuesProvider(outlet.id)),
        builder: (list) {
          if (list.isEmpty) return EmptyState(icon: Icons.check_circle_outline, message: l10n.noOpenIssues);
          final names = ref.watch(peopleProvider(peopleKey(list.map((i) => i.assignedTo)))).value ?? {};
          return Column(
            children: [
              for (final i in list.take(6))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: IssueCard(issue: i, ownerName: names[i.assignedTo]?.name),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 14),
      _TrainingSection(outletId: outlet.id),
      _FormalTrainingsSection(outletId: outlet.id),
      if (!standalone && session.canFill) ...[
        const SizedBox(height: 24),
        const _MyTasks(),
      ],
    ];

    final content = RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: EdgeInsets.fromLTRB(band ? 0 : 20, 0, band ? 0 : 20, 24),
        children: [
          ...head,
          for (final w in rest) band ? Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: w) : w,
        ],
      ),
    );

    if (band) {
      // Content scrolls up under the status bar; keep a band-colored strip
      // there so the clock stays readable.
      return Stack(
        children: [
          content,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.paddingOf(context).top,
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
              child: ColoredBox(color: AppColors.primary),
            ),
          ),
        ],
      );
    }
    if (!standalone) return SafeArea(bottom: false, child: content);
    return Scaffold(appBar: AppBar(title: TwoLineTitle(outlet.name, l10n.today)), body: content);
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.runs, required this.issues});
  final List<ChecklistRun>? runs;
  final List<Issue>? issues;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = runs ?? [];
    final done = r.where((x) => x.isSubmitted).length;
    final late = r.where((x) => x.isMissed || (x.isOpen && x.isLate)).length;
    final open = (issues ?? []).length;
    // Same height for all three, whatever wraps.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: StatTile(
              icon: Icons.fact_check_outlined,
              value: runs == null ? '–' : '$done/${r.length}',
              label: l10n.checklistsDone,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: StatTile(
              icon: Icons.warning_amber_rounded,
              value: issues == null ? '–' : '$open',
              label: l10n.openIssues,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: StatTile(
              icon: Icons.timer_outlined,
              value: runs == null ? '–' : '$late',
              label: l10n.lateChecklists,
              alert: late > 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShiftList extends StatelessWidget {
  const _ShiftList({required this.runs});
  final List<ChecklistRun> runs;

  @override
  Widget build(BuildContext context) {
    return GroupedCard(children: [
      for (final r in runs)
        InkWell(
          onTap: () => context.push('/run/${r.id}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: r.isSubmitted && !r.isLate
                        ? AppColors.primary
                        : (r.isMissed || r.isLate ? AppColors.danger : AppColors.dashed),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(shiftLabel(context, r.shift), style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      const SizedBox(height: 2),
                      Text(r.templateName,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: AppColors.palette.ornate ? FontWeight.w400 : FontWeight.w600)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _RunStatus(run: r),
              ],
            ),
          ),
        ),
    ]);
  }
}

/// Missed / late runs get an outlined red chip, done ones a brand label and
/// open ones the due time ("Tenggat 22.00", time in the brand color).
class _RunStatus extends StatelessWidget {
  const _RunStatus({required this.run});
  final ChecklistRun run;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = run;
    final failed = (r.failedCount ?? 0) > 0;
    if (r.isMissed || (r.isOpen && r.isLate) || (r.isSubmitted && failed)) {
      final label = r.isMissed
          ? l10n.missed
          : r.isSubmitted
              ? l10n.doneFailedItems(r.failedCount!)
              : l10n.lateDue(Fmt.time(r.dueAt));
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.palette.filledChips ? AppColors.dangerSoft : null,
          border: Border.all(color: AppColors.dangerBorder),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.danger)),
      );
    }
    if (r.isSubmitted) {
      return Text(r.isLate ? l10n.doneLate : l10n.done,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: r.isLate ? AppColors.warning : AppColors.primary));
    }
    final time = Fmt.time(r.dueAt);
    final text = l10n.dueAt(time);
    final at = text.indexOf(time);
    final base = TextStyle(fontSize: 12, color: AppColors.textSecondary);
    final strong = TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary);
    return Text.rich(at < 0
        ? TextSpan(text: text, style: base)
        : TextSpan(style: base, children: [
            TextSpan(text: text.substring(0, at)),
            TextSpan(text: time, style: strong),
            TextSpan(text: text.substring(at + time.length)),
          ]));
  }
}

/// Ornate Today header: seal, outlet name in the display face, "Today · 今日".
/// [onBand]: light text on the brand band (Bandar Nelayan).
class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.overline, required this.outletName, this.onBand = false});
  final String overline;
  final String outletName;
  final bool onBand;

  @override
  Widget build(BuildContext context) {
    final p = AppColors.palette;
    final strong = onBand ? AppColors.onPrimary : p.titleColor;
    final muted = onBand ? AppColors.onPrimaryMuted : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 28, 0, 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrandSeal(),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(overline, style: TextStyle(fontSize: 13, color: muted)),
                const SizedBox(height: 4),
                Text(outletName, style: AppTheme.display(fontSize: onBand ? 26 : 28, color: strong, height: 1.15)),
                const SizedBox(height: 4),
                Text.rich(TextSpan(children: [
                  TextSpan(
                      text: context.l10n.today,
                      style: TextStyle(fontSize: 14, color: onBand ? AppColors.onPrimary : AppColors.primary)),
                  if (p.ornaments['today'] case final mark?)
                    TextSpan(text: ' · $mark', style: AppTheme.display(fontSize: 14, color: muted)),
                ])),
              ],
            ),
          ),
          const SizedBox(width: 12),
          NotificationBell(onBand: onBand),
        ],
      ),
    );
  }
}

/// Round chevron button for "see all" links on ornate brands.
class _RoundLink extends StatelessWidget {
  const _RoundLink({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: AppColors.surface,
        shape: CircleBorder(side: BorderSide(color: AppColors.palette.featureBorder ?? AppColors.inputBorder)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.primary),
          ),
        ),
      ),
    );
  }
}

class _TrainingSection extends ConsumerWidget {
  const _TrainingSection({required this.outletId});
  final String outletId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final behind = ref.watch(behindAtOutletProvider(outletId));
    final mentorships = ref.watch(outletMentorshipsProvider(outletId)).value ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(l10n.training, ornament: 'training'),
        AsyncBody(
          value: behind,
          builder: (list) {
            if (list.isEmpty) return EmptyState(icon: Icons.school_outlined, message: l10n.everyoneOnSchedule);
            final names = ref.watch(peopleProvider(peopleKey(list.map((b) => b.userId)))).value ?? {};
            return Column(
              children: [
                for (final b in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      radius: 16,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(
                        children: [
                          Avatar(names[b.userId]?.name ?? '?', tone: Tone.danger, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.personBehind(names[b.userId]?.name ?? ''),
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                                Text(
                                  [
                                    l10n.modulesOverdue(b.overdue),
                                    if (mentorships.where((m) => m.traineeId == b.userId).firstOrNull?.mentorName
                                        case final mentor?)
                                      l10n.mentorName(mentor),
                                  ].join(' · '),
                                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              foregroundColor: AppColors.primary,
                              side: BorderSide(color: AppColors.primary, width: 1.5),
                              shape: AppColors.palette.pillButtons
                                  ? const StadiumBorder()
                                  : RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                            onPressed: () => context.push('/team/${b.userId}'),
                            child: Text(l10n.review),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Approved formal trainings at the outlet, so managers can drop in.
class _FormalTrainingsSection extends ConsumerWidget {
  const _FormalTrainingsSection({required this.outletId});
  final String outletId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(outletFormalTrainingsProvider(outletId)).value ?? [];
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        SectionTitle(context.l10n.formalTrainingsScheduled),
        for (final t in list.take(6)) FormalTrainingTile(training: t, showPeople: true),
      ],
    );
  }
}

class _MyTasks extends ConsumerWidget {
  const _MyTasks();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final runs = ref.watch(myRunsTodayProvider).value ?? [];
    final stats = ref.watch(templateStatsProvider).value ?? {};
    if (runs.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(l10n.myTasks),
        for (final r in runs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TaskCard(run: r, stats: stats[r.templateVersionId]),
          ),
      ],
    );
  }
}
