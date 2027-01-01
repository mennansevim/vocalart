import 'choir.dart';
import 'choir_json.dart';

/// Whether the server has the exam list
/// (supabase/migrations/20270101120000_exam_results.sql). Off until that
/// migration is applied to the remote project: with it off no build asks for
/// the list or offers to publish to a choir. Sharing the picture needs no
/// server and works either way.
const examBoardServerEnabled = bool.fromEnvironment('EXAM_BOARD_SERVER');

/// A member's mock exam result, published to one choir (SINAV-YAYIN-01). It
/// is the member's choice: nothing is sent until they publish it, a later
/// exam changes nothing by itself, and withdrawing removes it.
///
/// Only the overall percentage and the day. An automatic trial measurement
/// on the phone, never a jury's or a school's mark.
class SharedExam {
  SharedExam({
    required this.choirId,
    required this.memberId,
    required this.overall,
    required this.modelVersion,
    required this.takenAt,
  }) {
    if (choirId.trim().isEmpty || memberId.trim().isEmpty) {
      throw ArgumentError('Shared exam needs ids');
    }
    if (overall < 0 || overall > 100) {
      throw ArgumentError('Overall is 0–100');
    }
    if (modelVersion.trim().isEmpty || modelVersion.length > 20) {
      throw ArgumentError('Model version is required');
    }
  }

  final String choirId;
  final String memberId;
  final int overall;

  /// How the percentage was worked out (`examScoreModelVersion`); other
  /// versions are not compared.
  final String modelVersion;

  /// UTC.
  final DateTime takenAt;

  Map<String, Object?> toJson() => {
    'choirId': choirId,
    'memberId': memberId,
    'overall': overall,
    'modelVersion': modelVersion,
    'takenAt': writeTime(takenAt),
  };

  factory SharedExam.fromJson(Map<String, Object?> json) => SharedExam(
    choirId: reqId(json, 'choirId'),
    memberId: reqId(json, 'memberId'),
    overall: switch (json['overall']) {
      final int v => v,
      _ => throw const FormatException('overall'),
    },
    modelVersion: switch (json['modelVersion']) {
      final String v => v,
      _ => throw const FormatException('modelVersion'),
    },
    takenAt: reqTime(json, 'takenAt'),
  );
}

/// One row of the list.
class ExamStanding {
  const ExamStanding(this.member, this.result, this.rank);
  final ChoirMember member;
  final SharedExam result;

  /// 1-based; equal percentages share the better place (1, 1, 3).
  final int rank;
}

/// Current members' results of [modelVersion], the highest percentage first;
/// equal ones by name.
List<ExamStanding> examBoard({
  required Iterable<SharedExam> results,
  required Iterable<ChoirMember> members,
  required String modelVersion,
}) {
  final rows = [
    for (final r in results)
      if (r.modelVersion == modelVersion)
        for (final m in members)
          if (m.choirId == r.choirId && m.userId == r.memberId) (m, r),
  ];
  rows.sort((a, b) {
    final by = b.$2.overall.compareTo(a.$2.overall);
    return by != 0 ? by : a.$1.displayName.compareTo(b.$1.displayName);
  });
  final out = <ExamStanding>[];
  for (final (i, (member, result)) in rows.indexed) {
    final tied = i > 0 && out.last.result.overall == result.overall;
    out.add(ExamStanding(member, result, tied ? out.last.rank : i + 1));
  }
  return out;
}
