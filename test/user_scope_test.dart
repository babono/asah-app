import 'package:asah/core/offline/local_store.dart';
import 'package:asah/core/supabase/supabase_providers.dart';
import 'package:asah/features/issues/issue_repository.dart';
import 'package:asah/core/offline/connectivity.dart';
import 'package:asah/features/learning/learning_repository.dart';
import 'package:asah/features/sync/sync_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _User extends Notifier<String?> {
  @override
  String? build() => 'putu';
  void set(String? id) => state = id;
}

final _user = NotifierProvider<_User, String?>(_User.new);

/// On a shared outlet phone, nothing loaded for one person may be shown to the
/// next: every repository (and the queries built on it) is rebuilt when the
/// signed-in user changes.
void main() {
  test('repositories are rebuilt when someone else signs in', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await LocalStore.open();
    final container = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      supabaseProvider.overrideWithValue(SupabaseClient('http://localhost', 'test-key')),
      currentUserIdProvider.overrideWith((ref) => ref.watch(_user)),
    ]);
    addTearDown(container.dispose);
    final issues = <IssueRepository>[];
    container.listen(issueRepositoryProvider, (_, next) => issues.add(next), fireImmediately: true);
    final learning = <LearningRepository>[];
    container.listen(learningRepositoryProvider, (_, next) => learning.add(next), fireImmediately: true);

    container.read(_user.notifier).set(null); // Putu signs out
    container.read(_user.notifier).set('komang'); // Komang signs in
    container.read(issueRepositoryProvider);
    container.read(learningRepositoryProvider);

    expect(issues.length, greaterThan(1));
    expect(identical(issues.first, issues.last), isFalse);
    expect(identical(learning.first, learning.last), isFalse);
  });

  test("the outbox only holds the signed-in person's work", () async {
    SharedPreferences.setMockInitialValues({});
    final store = await LocalStore.open();
    final container = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      supabaseProvider.overrideWithValue(SupabaseClient('http://localhost', 'test-key')),
      currentUserIdProvider.overrideWith((ref) => ref.watch(_user)),
      isOnlineProvider.overrideWith((ref) => Stream.value(false)),
    ]);
    addTearDown(container.dispose);
    container.listen(syncProvider, (_, _) {});

    await container.read(syncProvider.notifier).enqueue('checklist_submit', {'run_id': 'r1'});
    expect(container.read(syncProvider).pending, 1);

    // Putu hands the phone to the manager without sending it.
    container.read(_user.notifier).set('made');
    expect(container.read(syncProvider).jobs, isEmpty);
    await container.read(syncProvider.notifier).enqueue('complete_block', {'block_id': 'b1'});

    // Putu signs in again: their checklist is still waiting, the manager's job is not shown.
    container.read(_user.notifier).set('putu');
    final jobs = container.read(syncProvider).jobs;
    expect(jobs.map((j) => j.payload['run_id']), ['r1']);
    expect(jobs.single.userId, 'putu');
  });

  test('signing out keeps unsent work, wipes everything else', () async {
    SharedPreferences.setMockInitialValues({
      'outbox:jobs': '[]',
      'draft:r1': '{}',
      'cache:runs': '[]',
      'pref:locale': 'id',
    });
    final store = await LocalStore.open();
    await store.clearUserData();
    expect(store.getString('outbox:jobs'), '[]');
    expect(store.getString('pref:locale'), 'id');
    expect(store.getString('draft:r1'), isNull);
    expect(store.getString('cache:runs'), isNull);
  });
}
