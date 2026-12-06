import 'package:asah/features/learning/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('guide: steps without a key or title are dropped', () {
    final g = PracticalGuide.fromJson({
      'setup': 'Phone on a stand',
      'steps': [
        {'key': 'cutlery', 'title': 'Set the cutlery', 'hint': 'One cover'},
        {'key': 'x'},
        'junk',
      ],
      'min_seconds': 20,
    })!;
    expect(g.steps.map((s) => s.key), ['cutlery']);
    expect(g.steps.single.hint, 'One cover');
    expect(g.minSeconds, 20);
    expect(g.maxSeconds, isNull);
    expect(g.isEmpty, isFalse);
  });

  test('guide: none, or not an object', () {
    expect(PracticalGuide.fromJson(null), isNull);
    expect(PracticalGuide.fromJson([]), isNull);
    expect(const PracticalGuide().isEmpty, isTrue);
  });

  test('step marks are sent rounded to a tenth of a second', () {
    expect(const StepMark('glass', 31.26).toJson(), {'key': 'glass', 'at': 31.3});
  });

  test('submission reads its step marks', () {
    final s = PracticalSubmission.fromJson({
      'id': 's', 'assignment_id': 'a', 'user_id': 'u', 'media_file_id': 'm',
      'submitted_at': '2026-12-06T10:00:00Z', 'status': 'pending',
      'step_marks': [{'key': 'cutlery', 'at': 0}, {'key': 'glass', 'at': 31.3}],
    });
    expect(s.stepMarks.map((m) => m.at), [0, 31.3]);
  });

  test('AI check: lines by rubric line, empty notes dropped', () {
    final c = AiPracticalCheck.fromJson({
      'status': 'done',
      'video_usable': true,
      'results': [
        {'criterion_id': 'c1', 'verdict': 'pass', 'at_seconds': 4.5, 'note': ''},
        {'criterion_id': 'c2', 'verdict': 'redo', 'at_seconds': null, 'note': 'Gelas di kiri'},
      ],
    });
    expect(c.pending, isFalse);
    expect(c.lines['c1']!.atSeconds, 4.5);
    expect(c.lines['c1']!.note, isNull);
    expect(c.lines['c2']!.verdict, 'redo');
    expect(c.lines['c2']!.note, 'Gelas di kiri');
    expect(AiPracticalCheck.fromJson({'status': 'queued'}).pending, isTrue);
  });
}
