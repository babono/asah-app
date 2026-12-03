import 'dart:convert';

import 'package:cross_file/cross_file.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';
import '../../core/utils/format.dart';
import '../checklists/models.dart';

/// One point of the cleanliness standard as the AI judged it.
class AiFinding {
  const AiFinding({required this.criterion, required this.status, this.note = ''});
  final String criterion;
  final String status; // ok | problem | not_visible
  final String note;

  bool get isProblem => status == 'problem';
  bool get isOk => status == 'ok';

  static List<AiFinding> listFromJson(Object? j) => [
    for (final f in (j as List?) ?? const [])
      if (f is Map && f['criterion'] is String)
        AiFinding(
          criterion: f['criterion'] as String,
          status: (f['status'] as String?) ?? 'not_visible',
          note: (f['note'] as String?) ?? '',
        ),
  ];
}

/// A row of ai_photo_checks: the AI's result for one checklist answer's photos.
/// Readable by people with ai_check.review or checklist.view at the outlet (RLS).
class AiCheck {
  const AiCheck({
    required this.id,
    required this.runId,
    required this.outletId,
    required this.status,
    required this.mode,
    this.verdict,
    this.confidence,
    this.photoUsable,
    this.reasons = const [],
    this.findings = const [],
    this.areasMissing = const [],
    this.suppliesMissing = const [],
    this.mediaIds = const [],
    this.issueId,
    this.restockIssueId,
    this.reviewVerdict,
    this.reviewNote,
    this.reviewedBy,
    this.reviewedAt,
    required this.createdAt,
    this.itemLabel,
    this.templateName,
    this.submittedBy,
  });

  final String id;
  final String runId;
  final String outletId;
  final String status; // queued | running | done | failed | skipped
  final String mode; // shadow | flag
  final String? verdict; // clean | not_clean | unsure
  final double? confidence;
  final bool? photoUsable;
  final List<String> reasons;
  final List<AiFinding> findings;

  /// Labels of the photo areas no photo showed.
  final List<String> areasMissing;
  final List<String> suppliesMissing;
  final List<String> mediaIds;
  final String? issueId;
  final String? restockIssueId;
  final String? reviewVerdict; // clean | not_clean
  final String? reviewNote;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final DateTime createdAt;
  final String? itemLabel;
  final String? templateName;
  final String? submittedBy;

  static const select =
      'id, run_id, outlet_id, status, mode, verdict, confidence, photo_usable, reasons, findings, '
      'views_missing, views_snapshot, supplies_missing, media_file_id, media_file_ids, issue_id, restock_issue_id, '
      'review_verdict, review_note, reviewed_by, reviewed_at, created_at, checklist_items(label), '
      'checklist_runs(submitted_by, checklist_template_versions(checklist_templates(name)))';

  factory AiCheck.fromJson(Map<String, dynamic> j) {
    final run = j['checklist_runs'] as Map<String, dynamic>?;
    final areas = PhotoArea.listFromJson(j['views_snapshot']);
    final missingKeys = [for (final k in (j['views_missing'] as List?) ?? const []) '$k'];
    final ids = [for (final id in (j['media_file_ids'] as List?) ?? const []) '$id'];
    return AiCheck(
      id: j['id'] as String,
      runId: j['run_id'] as String,
      outletId: j['outlet_id'] as String,
      status: j['status'] as String,
      mode: j['mode'] as String,
      verdict: j['verdict'] as String?,
      confidence: asNum(j['confidence'])?.toDouble(),
      photoUsable: j['photo_usable'] as bool?,
      reasons: [for (final r in (j['reasons'] as List?) ?? const []) '$r'],
      findings: AiFinding.listFromJson(j['findings']),
      areasMissing: [for (final k in missingKeys) areas.where((a) => a.key == k).firstOrNull?.label ?? k],
      suppliesMissing: [for (final s in (j['supplies_missing'] as List?) ?? const []) '$s'],
      mediaIds: ids.isNotEmpty ? ids : [if (j['media_file_id'] case final String id) id],
      issueId: j['issue_id'] as String?,
      restockIssueId: j['restock_issue_id'] as String?,
      reviewVerdict: j['review_verdict'] as String?,
      reviewNote: j['review_note'] as String?,
      reviewedBy: j['reviewed_by'] as String?,
      reviewedAt: parseTs(j['reviewed_at']),
      createdAt: DateTime.parse(j['created_at'] as String),
      itemLabel: (j['checklist_items'] as Map?)?['label'] as String?,
      templateName: ((run?['checklist_template_versions'] as Map?)?['checklist_templates'] as Map?)?['name'] as String?,
      submittedBy: run?['submitted_by'] as String?,
    );
  }

  bool get isDone => status == 'done';
  bool get isReviewed => reviewVerdict != null;

  /// What a manager should look at: the AI was unsure, or saw a problem nobody confirmed yet.
  bool get needsReview => isDone && !isReviewed && (verdict == 'unsure' || verdict == 'not_clean');

  /// Reviewing "clean" closes the open AI issue as a false alarm.
  bool get hasAiIssue => issueId != null;
}

/// The pre-submit coverage hint: which photo areas the photos do not show yet.
class PhotoCoverage {
  const PhotoCoverage({this.missing = const [], this.photoUsable = true});
  final List<PhotoArea> missing;
  final bool photoUsable;

  bool get complete => missing.isEmpty && photoUsable;
}

enum AiReviewFilter { toReview, all }

class AiCheckRepository {
  AiCheckRepository(this._db);
  final SupabaseClient _db;

  Future<List<AiCheck>> list(List<String> outletIds, {AiReviewFilter filter = AiReviewFilter.toReview}) async {
    if (outletIds.isEmpty) return [];
    var q = _db.from('ai_photo_checks').select(AiCheck.select).eq('status', 'done').inFilter('outlet_id', outletIds);
    if (filter == AiReviewFilter.toReview) {
      q = q.isFilter('review_verdict', null).inFilter('verdict', ['not_clean', 'unsure']);
    }
    final rows = await q.order('created_at', ascending: false).limit(filter == AiReviewFilter.toReview ? 100 : 50);
    return (rows as List).map((r) => AiCheck.fromJson(r as Map<String, dynamic>)).toList();
  }

  Future<AiCheck> get(String id) async =>
      AiCheck.fromJson(await _db.from('ai_photo_checks').select(AiCheck.select).eq('id', id).single());

  /// Manager confirms or overrules the AI. The server refuses a run the caller submitted.
  Future<void> review(String id, {required bool clean, String? note}) => _db.rpc(
    'review_ai_photo_check',
    params: {
      'p_check': id,
      'p_label': clean ? 'clean' : 'not_clean',
      'p_note': (note == null || note.trim().isEmpty) ? null : note.trim(),
    },
  );

  /// Asks which photo areas are missing. Returns null when there is nothing to
  /// say (AI off, no areas, not configured); throws on network errors, which the
  /// caller ignores: the hint never blocks submitting.
  Future<PhotoCoverage?> precheck(ChecklistItem item, List<String> photoPaths) async {
    final images = [for (final p in photoPaths.take(6)) base64Encode(await XFile(p).readAsBytes())];
    final res = await _db.functions.invoke('ai-photo-precheck', body: {'item_id': item.id, 'images': images});
    final data = res.data as Map<String, dynamic>;
    if (data['checked'] != true) return null;
    final missingKeys = {for (final v in (data['views_missing'] as List?) ?? const []) (v as Map)['key']};
    return PhotoCoverage(
      missing: item.photoAreas.where((a) => missingKeys.contains(a.key)).toList(),
      photoUsable: (data['photo_usable'] as bool?) ?? true,
    );
  }
}

final aiCheckRepositoryProvider = Provider<AiCheckRepository>((ref) => AiCheckRepository(userDb(ref)));

typedef AiReviewKey = ({String outletIds, AiReviewFilter filter});

final aiChecksProvider = FutureProvider.family<List<AiCheck>, AiReviewKey>((ref, key) {
  final ids = key.outletIds.isEmpty ? <String>[] : key.outletIds.split(',');
  return ref.watch(aiCheckRepositoryProvider).list(ids, filter: key.filter);
});

final aiCheckProvider = FutureProvider.family<AiCheck, String>(
  (ref, id) => ref.watch(aiCheckRepositoryProvider).get(id),
);
