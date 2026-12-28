import '../../domain/audio/capture_quality.dart';
import 'choir.dart';
import 'choir_json.dart';
import 'part_score.dart';

/// One part's recording in a [QuartetSession].
class QuartetTake {
  const QuartetTake({
    required this.file,
    required this.leadSeconds,
    required this.route,
    required this.recordedAt,
    this.score,
    this.shiftMs = 0,
  });

  /// The dry voice, by name inside the session's folder.
  final String file;

  /// Where in [file] the section starts.
  final double leadSeconds;
  final AudioRouteKind route;
  final DateTime recordedAt;

  /// Null for a guided take: the singer heard their own part.
  final PartScore? score;

  /// Set by ear in the four-voice player; never changes [score].
  final int shiftMs;

  static const shiftRangeMs = 400;

  QuartetTake shifted(int ms) => QuartetTake(
    file: file,
    leadSeconds: leadSeconds,
    route: route,
    recordedAt: recordedAt,
    score: score,
    shiftMs: ms.clamp(-shiftRangeMs, shiftRangeMs),
  );

  Map<String, Object?> toJson() => {
    'file': file,
    'leadSeconds': leadSeconds,
    'route': route.name,
    'recordedAt': writeTime(recordedAt),
    'score': score?.toJson(),
    'shiftMs': shiftMs,
  };

  factory QuartetTake.fromJson(Map<String, Object?> json) {
    final file = req<String>(json, 'file');
    if (!RegExp(r'^[a-z]+-[a-f0-9]+\.wav$').hasMatch(file)) {
      throw const FormatException('choir: bad take file');
    }
    return QuartetTake(
      file: file,
      leadSeconds: req<num>(json, 'leadSeconds').toDouble(),
      route: reqEnum(json, 'route', AudioRouteKind.values),
      recordedAt: reqTime(json, 'recordedAt'),
      score: json['score'] == null
          ? null
          : PartScore.fromJson(req<Map<String, Object?>>(json, 'score')),
      shiftMs: req<int>(json, 'shiftMs'),
    );
  }
}

/// Four people singing one passage into this phone, one after the other
/// (KORO-DORTSES-01 slice 1). Kept apart from assignments: it never leaves
/// the device. The MIDI, its part map and the passage are copied in, so all
/// takes of a session always belong to the same music.
class QuartetSession {
  QuartetSession({
    required this.id,
    required this.choirId,
    required this.workId,
    required this.title,
    required this.fromMeasure,
    required this.toMeasure,
    required this.tempo,
    required this.createdAt,
    required Map<int, ChoirPart> trackParts,
    Set<ChoirPart> octaveDown = const {},
    Map<ChoirPart, QuartetTake> takes = const {},
  }) : trackParts = Map.unmodifiable(trackParts),
       octaveDown = Set.unmodifiable(octaveDown),
       takes = Map.unmodifiable(takes);

  final String id;
  final String choirId;
  final String workId;
  final String title;
  final int fromMeasure;
  final int toMeasure;

  /// Per cent of the file's own tempo.
  final int tempo;
  final DateTime createdAt;
  final Map<int, ChoirPart> trackParts;
  final Set<ChoirPart> octaveDown;
  final Map<ChoirPart, QuartetTake> takes;

  QuartetSession withTake(ChoirPart part, QuartetTake? take) => QuartetSession(
    id: id,
    choirId: choirId,
    workId: workId,
    title: title,
    fromMeasure: fromMeasure,
    toMeasure: toMeasure,
    tempo: tempo,
    createdAt: createdAt,
    trackParts: trackParts,
    octaveDown: octaveDown,
    takes: {
      for (final e in takes.entries)
        if (e.key != part) e.key: e.value,
      part: ?take,
    },
  );

  static const schema = 1;

  Map<String, Object?> toJson() => {
    'schema': schema,
    'id': id,
    'choirId': choirId,
    'workId': workId,
    'title': title,
    'fromMeasure': fromMeasure,
    'toMeasure': toMeasure,
    'tempo': tempo,
    'createdAt': writeTime(createdAt),
    'trackParts': {
      for (final e in trackParts.entries) '${e.key}': e.value.name,
    },
    'octaveDown': [for (final p in octaveDown) p.name],
    'takes': {for (final e in takes.entries) e.key.name: e.value.toJson()},
  };

  factory QuartetSession.fromJson(Map<String, Object?> json) {
    if (json['schema'] != schema) {
      throw const FormatException('Unknown quartet schema');
    }
    ChoirPart part(Object? name) =>
        reqEnum({'part': name}, 'part', ChoirPart.values);
    return QuartetSession(
      id: reqId(json, 'id'),
      choirId: reqId(json, 'choirId'),
      workId: reqId(json, 'workId'),
      title: req<String>(json, 'title'),
      fromMeasure: req<int>(json, 'fromMeasure'),
      toMeasure: req<int>(json, 'toMeasure'),
      tempo: req<int>(json, 'tempo'),
      createdAt: reqTime(json, 'createdAt'),
      trackParts: {
        for (final e in req<Map<String, Object?>>(json, 'trackParts').entries)
          int.parse(e.key): part(e.value),
      },
      octaveDown: enumList(json, 'octaveDown', ChoirPart.values).toSet(),
      takes: {
        for (final e in req<Map<String, Object?>>(json, 'takes').entries)
          part(e.key): QuartetTake.fromJson(
            req<Map<String, Object?>>({'take': e.value}, 'take'),
          ),
      },
    );
  }
}
