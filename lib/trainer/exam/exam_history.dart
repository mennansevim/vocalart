/// How an exam's percentages are worked out. Raise it whenever the measuring
/// or the counting changes: results of another way of counting are not
/// comparable, and are dropped rather than drawn beside each other.
const examScoreModelVersion = 'jury-1';

/// The percentages of one mock exam in front of the jury (SINAV-GECMIS-01).
/// No sound, no answers. Whole numbers, just as they were shown.
class ExamRecord {
  const ExamRecord({
    required this.at,
    required this.overall,
    required this.singleTone,
    required this.melody,
    required this.rhythm,
  });

  /// Local time.
  final DateTime at;
  final int overall, singleTone, melody, rhythm;

  Map<String, Object?> toJson() => {
    'at': at.toIso8601String(),
    'overall': overall,
    'singleTone': singleTone,
    'melody': melody,
    'rhythm': rhythm,
  };

  /// Null for anything malformed: a bad row is dropped, never guessed.
  static ExamRecord? tryParse(Object? json) {
    if (json is! Map) return null;
    final at = json['at'] is String ? DateTime.tryParse(json['at']) : null;
    int? percent(String key) => switch (json[key]) {
      final int p when p >= 0 && p <= 100 => p,
      _ => null,
    };
    final overall = percent('overall'), singleTone = percent('singleTone');
    final melody = percent('melody'), rhythm = percent('rhythm');
    if (at == null ||
        overall == null ||
        singleTone == null ||
        melody == null ||
        rhythm == null) {
      return null;
    }
    return ExamRecord(
      at: at,
      overall: overall,
      singleTone: singleTone,
      melody: melody,
      rhythm: rhythm,
    );
  }
}
