import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_providers.dart';
import '../features/ai_check/ai_check_repository.dart';
import '../features/area/dashboard_repository.dart';
import '../features/checklists/checklist_repository.dart';
import '../features/issues/issue_repository.dart';
import '../features/mentorship/practical_score_screen.dart';
import '../features/notifications/notifications_repository.dart';
import '../features/sync/sync_service.dart';

/// Tables whose changes refresh screens. Realtime applies RLS, so each person
/// only hears about rows they can read; the event is only a "reload" signal.
const liveTables = [
  'checklist_runs',
  'issues',
  'issue_events',
  'ai_photo_checks',
  'ai_practical_checks',
  'notifications',
];

/// The data each table feeds. Invalidating a family reloads every open copy;
/// screens keep showing the old data until the new data arrives (no spinner).
void refreshFor(Ref ref, String table) {
  switch (table) {
    case 'checklist_runs':
      ref.invalidate(myRunsTodayProvider);
      ref.invalidate(myAuditsProvider);
      ref.invalidate(templateStatsProvider);
      ref.invalidate(outletRunsTodayProvider);
      ref.invalidate(runProvider);
      ref.invalidate(runResponsesProvider);
      ref.invalidate(dashboardProvider);
    case 'issues':
    case 'issue_events':
      ref.invalidate(issuesProvider);
      ref.invalidate(issueProvider);
      ref.invalidate(issueEventsProvider);
      ref.invalidate(outletIssuesProvider);
      ref.invalidate(dashboardProvider);
    case 'ai_photo_checks':
      ref.invalidate(aiChecksProvider);
      ref.invalidate(aiCheckProvider);
    case 'ai_practical_checks':
      ref.invalidate(practicalScoreProvider);
    case 'notifications':
      ref.invalidate(notificationsProvider);
      ref.invalidate(unreadCountProvider);
  }
}

/// Keeps the signed-in person's screens current without pulling to refresh:
/// listens to Supabase Realtime, and reloads everything (and sends waiting
/// work) when the app comes back to the foreground. Watched by HomeShell;
/// rebuilt, with a new subscription, when someone else signs in.
final liveUpdatesProvider = Provider<void>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return;
  final db = ref.watch(supabaseProvider);

  // A submit touches several rows at once; reload once per burst.
  final changed = <String>{};
  Timer? debounce;
  void schedule(String table) {
    changed.add(table);
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 400), () {
      final tables = Set.of(changed);
      changed.clear();
      for (final t in tables) {
        refreshFor(ref, t);
      }
    });
  }

  var channel = db.channel('live:$uid');
  for (final t in liveTables) {
    channel = channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: t,
      filter: t == 'notifications'
          ? PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: uid)
          : null,
      callback: (_) => schedule(t),
    );
  }
  channel.subscribe();

  final lifecycle = AppLifecycleListener(onResume: () {
    liveTables.forEach(schedule);
    unawaited(ref.read(syncProvider.notifier).processAll());
  });

  ref.onDispose(() {
    debounce?.cancel();
    lifecycle.dispose();
    unawaited(db.removeChannel(channel));
  });
});
