import 'package:asah/core/theme/app_theme.dart';
import 'package:asah/features/learning/models.dart';
import 'package:asah/features/learning/practical_guide_sheet.dart';
import 'package:asah/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('step cue: falls back to the full hint when empty', () {
    final g = PracticalGuide.fromJson({
      'steps': [
        {'key': 'a', 'title': 'A', 'hint': 'Long hint A', 'cue': 'Short A'},
        {'key': 'b', 'title': 'B', 'hint': 'Long hint B', 'cue': ' '},
      ],
    })!;
    expect(g.steps.map((s) => s.short), ['Short A', 'Long hint B']);
  });

  test('rubric line keeps its step through the cache', () {
    final r = RubricCriterion.fromJson({'id': 'r', 'title': 'Grip', 'sort': 0, 'ai_step': 'a'});
    expect(RubricCriterion.fromJson(r.toJson()).step, 'a');
  });

  testWidgets('cards: setup, one per step with its checks, then start recording', (tester) async {
    tester.view
      ..physicalSize = const Size(402, 874) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    const guide = PracticalGuide(setup: 'Phone on a stand, 2 m away', steps: [
      GuideStep('grip', 'Hold the glass', 'Hold it by the stem, never the rim.', cue: 'Stem only'),
      GuideStep('plate', 'Carry the plate', 'Fingers on the rim.'),
    ]);
    const rubric = [
      RubricCriterion(id: '1', title: 'Glass grip', sort: 0, step: 'grip'),
      RubricCriterion(id: '2', title: 'Whole video line', sort: 1),
    ];
    bool? started;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => started = await showPracticalGuide(context, guide: guide, rubric: rubric),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Set up the camera'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Hold the glass'), findsOneWidget);
    expect(find.text('Stem only'), findsOneWidget);
    expect(find.text('Glass grip'), findsOneWidget);
    expect(find.text('Whole video line'), findsNothing);

    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('Carry the plate'), findsOneWidget);
    expect(find.text('What your mentor checks here'), findsNothing);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Ready to record'), findsOneWidget);
    await tester.tap(find.text('Start recording'));
    await tester.pumpAndSettle();
    expect(started, isTrue);
  });
}
