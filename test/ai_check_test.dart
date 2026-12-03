import 'package:asah/features/ai_check/ai_check_repository.dart';
import 'package:asah/features/checklists/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Parsing of the AI photo check rows and the photo areas on checklist items.
void main() {
  const areas = [
    {'key': 'outside', 'label': 'Area luar', 'reference_media_ids': ['m-ref']},
    {'key': 'inside', 'label': 'Bilik toilet'},
  ];

  Map<String, dynamic> itemJson({bool ai = true, Object? views = areas}) => {
        'id': 'i1',
        'sort': 1,
        'label': 'Toilets clean and stocked',
        'answer_type': 'yes_no',
        'photo_rule': 'required',
        'fail_on_no': true,
        'ai_check_enabled': ai,
        'ai_views': views,
      };

  test('checklist items carry their photo areas and survive the offline cache', () {
    final item = ChecklistItem.fromJson(itemJson());
    expect(item.hasPhotoAreas, isTrue);
    expect(item.photoAreas.map((a) => a.key), ['outside', 'inside']);
    expect(item.photoAreas.first.referenceMediaIds, ['m-ref']);
    final again = ChecklistItem.fromJson(item.toJson());
    expect(again.photoAreas.map((a) => a.label), ['Area luar', 'Bilik toilet']);
    expect(again.aiCheck, isTrue);
  });

  test('no area hint without AI, without areas, or from an old cached item', () {
    expect(ChecklistItem.fromJson(itemJson(ai: false)).hasPhotoAreas, isFalse);
    expect(ChecklistItem.fromJson(itemJson(views: [])).hasPhotoAreas, isFalse);
    expect(ChecklistItem.fromJson(itemJson(views: null)).hasPhotoAreas, isFalse);
    expect(ChecklistItem.fromJson(itemJson()..remove('ai_check_enabled')..remove('ai_views')).hasPhotoAreas, isFalse);
    expect(ChecklistItem.fromJson(itemJson(views: [{'key': 'x'}, 'junk'])).photoAreas, isEmpty);
  });

  Map<String, dynamic> checkJson([Map<String, dynamic> over = const {}]) => {
        'id': 'c1',
        'run_id': 'r1',
        'outlet_id': 'o1',
        'status': 'done',
        'mode': 'flag',
        'verdict': 'not_clean',
        'confidence': '0.86',
        'photo_usable': true,
        'reasons': ['Floor has stains'],
        'findings': [
          {'criterion': 'Lantai kering', 'status': 'ok', 'note': ''},
          {'criterion': 'Kloset bersih', 'status': 'problem', 'note': 'Noda di dudukan'},
          {'criterion': 'Cermin', 'status': 'not_visible'},
        ],
        'views_missing': ['inside'],
        'views_snapshot': areas,
        'supplies_missing': ['Sabun di wastafel'],
        'media_file_id': null,
        'media_file_ids': ['m1', 'm2'],
        'issue_id': 'iss1',
        'restock_issue_id': null,
        'review_verdict': null,
        'created_at': '2026-12-03T01:00:00Z',
        'checklist_items': {'label': 'Toilets clean and stocked'},
        'checklist_runs': {
          'submitted_by': 'u-staff',
          'checklist_template_versions': {
            'checklist_templates': {'name': 'Opening checklist'},
          },
        },
        ...over,
      };

  test('an AI check row parses findings, missing areas by label, and the run', () {
    final c = AiCheck.fromJson(checkJson());
    expect(c.confidence, closeTo(0.86, 1e-9));
    expect(c.findings.where((f) => f.isProblem).single.note, 'Noda di dudukan');
    expect(c.findings.last.status, 'not_visible');
    expect(c.areasMissing, ['Bilik toilet']);
    expect(c.suppliesMissing, ['Sabun di wastafel']);
    expect(c.mediaIds, ['m1', 'm2']);
    expect(c.templateName, 'Opening checklist');
    expect(c.submittedBy, 'u-staff');
    expect(c.needsReview, isTrue);
    expect(c.hasAiIssue, isTrue);
  });

  test('v1 rows with a single photo still show it', () {
    final c = AiCheck.fromJson(checkJson({'media_file_ids': null, 'media_file_id': 'm-old', 'views_snapshot': null}));
    expect(c.mediaIds, ['m-old']);
    expect(c.areasMissing, ['inside']);
  });

  test('reviewed, clean, or unfinished checks do not need review', () {
    expect(AiCheck.fromJson(checkJson({'review_verdict': 'clean'})).needsReview, isFalse);
    expect(AiCheck.fromJson(checkJson({'verdict': 'clean'})).needsReview, isFalse);
    expect(AiCheck.fromJson(checkJson({'status': 'failed', 'verdict': null})).needsReview, isFalse);
    expect(AiCheck.fromJson(checkJson({'verdict': 'unsure'})).needsReview, isTrue);
  });
}
