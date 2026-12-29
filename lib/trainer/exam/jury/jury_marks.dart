import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;

import '../../../domain/audio/clap_onset_detector.dart';
import '../../../domain/audio/event_rhythm_analyzer.dart';
import '../../../domain/audio/rhythm_analyzer.dart';
import '../../../domain/models/measurement_provenance.dart';
import '../../../infrastructure/audio/pcm16_wav.dart';
import '../../koro/clap_ladder.dart';
import '../../koro/range_ladder.dart';
import '../../ui/round_streak.dart' show roundRatio;
import 'jury_measure.dart';
import 'jury_steps.dart';

/// What the microphone heard in one turn. In memory only, for as long as the
/// sitting lasts, and never sent anywhere. Listening to it writes one file
/// for the phone's player, removed with the summary.
class JuryHeard {
  const JuryHeard(this.samples, this.sampleRateHz, this.source, {this.roomDb});
  final Int16List samples;
  final int sampleRateHz;
  final MeasurementSource source;

  /// How quiet the room was in the answers before; null for the first.
  final double? roomDb;

  /// The same, measured against a room that is already known.
  JuryHeard inRoom(double? roomDb) =>
      JuryHeard(samples, sampleRateHz, source, roomDb: roomDb);

  /// Without its last [tail]: the finger on "I am done" is no clap.
  JuryHeard without(Duration tail) {
    final cut = sampleRateHz * tail.inMilliseconds ~/ 1000;
    if (cut <= 0) return this;
    return JuryHeard(
      Int16List.sublistView(samples, 0, math.max(0, samples.length - cut)),
      sampleRateHz,
      source,
      roomDb: roomDb,
    );
  }
}

/// What the learner hears of their own answer in the summary: without the
/// silence around it, and loud enough next to the piano. The pitch and the
/// time stay as they were. [from]: where the answer began, in seconds.
Pcm16Wav juryPlayback(JuryHeard heard, {double? from}) {
  const before = 0.3, after = 0.5, quiet = 0.04, loudest = 0.85, most = 8.0;
  final all = heard.samples, rate = heard.sampleRateHz;
  final start = math.max(0, (((from ?? 0) - before) * rate).round());
  var peak = 1, end = all.length;
  for (var i = math.min(start, end); i < all.length; i++) {
    peak = math.max(peak, all[i].abs());
  }
  while (end > start && all[end - 1].abs() < peak * quiet) {
    end--;
  }
  end = math.min(all.length, end + (after * rate).round());
  final gain = math.min(most, loudest * 32768 / peak) / 32768;
  return Pcm16Wav(
    sampleRateHz: rate,
    samples: [for (var i = math.min(start, end); i < end; i++) all[i] * gain],
  );
}

/// What an answer is compared with.
class JuryTask {
  const JuryTask(this.turn, {this.notes = const [], this.onsetsMs = const []});
  final JuryTurn turn;

  /// MIDI numbers in the order they were played; empty for a rhythm and for
  /// the piece, whose notes the app does not know.
  final List<int> notes;
  final List<int> onsetsMs;

  /// Null when nothing of [step] is measured.
  static JuryTask? of(JuryStep step) {
    final turn = step.turn;
    if (turn == null || !turn.measured) return null;
    final events = step.sound?.events ?? const [];
    return JuryTask(
      turn,
      notes: [
        if (!turn.claps)
          for (final e in events) e.midiNotes.single,
      ],
      onsetsMs: [
        if (turn.claps)
          for (final e in events) (e.startSeconds * 1000).round(),
      ],
    );
  }
}

sealed class JuryReading {
  const JuryReading(this.source, {this.roomDb, this.startedAt});
  final MeasurementSource source;

  /// The quietest the turn got, in dBFS.
  final double? roomDb;

  /// Seconds from the open microphone to the first sound of the answer.
  final double? startedAt;
}

enum JuryMarkStatus {
  measured,

  /// Nothing that could be an answer.
  unheard,

  /// The room was too loud, or the sound broke up in the microphone.
  noisy,
  distorted,

  /// Something was there, but without a clear pitch.
  unclear,

  /// A piece of less than five seconds, or more notes than any answer has.
  tooShort,
  tooLong,

  /// The measurement itself went wrong.
  failed,
}

/// One answer to the piano. Anything but [JuryMarkStatus.measured] is no
/// mark at all, never a zero.
class JuryMark extends JuryReading {
  const JuryMark({
    required MeasurementSource source,
    required this.right,
    required this.expected,
    this.wrong = 0,
    this.octave = 0,
    this.missed = 0,
    this.extra = 0,
    this.tallies = const [],
    this.asked = const [],
    this.given = const [],
    this.held,
    this.shift,
    this.turns = 0,
    this.turnsRight = 0,
    this.stride,
    this.tempo,
    this.lengths,
    this.unrelated = false,
    super.roomDb,
    super.startedAt,
  }) : status = JuryMarkStatus.measured,
       super(source);
  const JuryMark.none(this.status, MeasurementSource source, {super.roomDb})
    : right = 0,
      expected = 0,
      wrong = 0,
      octave = 0,
      missed = 0,
      extra = 0,
      tallies = const [],
      asked = const [],
      given = const [],
      held = null,
      shift = null,
      turns = 0,
      turnsRight = 0,
      stride = null,
      tempo = null,
      lengths = null,
      unrelated = false,
      super(source);

  final JuryMarkStatus status;
  final int right, expected, wrong, missed, extra;

  /// The right note name in another octave. Counted against the answer.
  final int octave;

  /// What became of every note or beat, in order. The rest of what is below
  /// only picks the jury's words; none of it changes the count above.
  final List<JuryTally> tallies;

  /// MIDI numbers as asked and as sung, or milliseconds of the beats and of
  /// the claps brought to the piano's tempo.
  final List<double> asked, given;

  /// The one note of a single-note answer, or the last one of a melody.
  final HeldNote? held;

  /// Semitones the whole answer lies off when its shape was right.
  final double? shift;

  /// How many steps from note to note could be compared, and how many went
  /// the right way.
  final int turns, turnsRight;

  /// Seconds from one sung note to the next.
  final double? stride;

  /// The learner's time over the piano's: 2 is half as fast.
  final double? tempo;

  /// Long beats over short ones: as asked, and as clapped.
  final ({double asked, double given})? lengths;

  /// Claps that have next to nothing to do with the rhythm. The jury asks
  /// again; the mark does not change.
  final bool unrelated;

  /// Everything asked is there and nothing else.
  bool get full =>
      status == JuryMarkStatus.measured &&
      expected > 0 &&
      right == expected &&
      extra == 0;
}

/// What can be said about a piece whose notes are unknown. No percentage and
/// no "wrong note": there is nothing to compare with. A pause may be a
/// breath; how the learner breathes is not measured.
class PieceReading extends JuryReading {
  const PieceReading({
    required MeasurementSource source,
    required this.seconds,
    required this.longestPhrase,
    required this.pauses,
    required this.heldNotes,
    required this.low,
    required this.high,
    this.opening = const [],
    this.wobbleCents,
    this.driftCents,
    this.vibrato,
    this.dynamicsDb = 0,
    this.tuningCents,
    super.roomDb,
    super.startedAt,
  }) : super(source);

  /// From the first sung moment to the last.
  final double seconds;

  /// Seconds sung without a pause.
  final double longestPhrase;

  /// The length of every pause.
  final List<double> pauses;
  double get longestPause => pauses.fold(0, math.max);

  /// The first notes, to tell where a second start of the same piece lies.
  final List<double> opening;

  /// Notes long enough to say how they were held, and what their middle one
  /// did: moved besides vibrato, and slid from start to end. Null without
  /// one.
  final int heldNotes;
  final double? wobbleCents;
  final int? driftCents;
  final ({double hz, double cents})? vibrato;

  /// Between the soft and the loud moments.
  final double dynamicsDb;

  /// How far the tuning slid through the piece; null when that is unknown.
  final int? tuningCents;

  /// MIDI numbers of the lowest and highest note that lasted.
  final int? low, high;
}

/// How far the voice reached, note by note. Its bounds are those of the range
/// test: the white keys, two tries each, ±40 cents and the exact octave. The
/// width is told and never part of the percentage: a wide voice is not a
/// better one.
class RangeReading extends JuryReading {
  const RangeReading(this.ladder, super.source);
  final RangeLadder ladder;

  /// Null under two notes.
  RangeBounds? get bounds => ladder.bounds;
}

/// The one note of a [JuryTurn.singRange] answer in Hz; null without a pitch.
double? juryHz(JuryMark? mark) =>
    mark == null ||
        mark.status != JuryMarkStatus.measured ||
        mark.given.length != 1
    ? null
    : 440 * math.pow(2, (mark.given.single - 69) / 12).toDouble();

typedef JuryReader = Future<JuryReading> Function(JuryTask task, JuryHeard h);

/// [readJuryAnswer] away from the screen's own thread.
Future<JuryReading> readJuryAnswerApart(JuryTask task, JuryHeard heard) =>
    compute(_readPair, (task, heard));

Future<JuryReading> _readPair((JuryTask, JuryHeard) r) =>
    readJuryAnswer(r.$1, r.$2);

/// Deterministic: the same samples always give the same reading. Every
/// question keeps the bounds of its own exercise: ±50 cents and the exact
/// order for notes, the clap exercise's window for claps.
Future<JuryReading> readJuryAnswer(JuryTask task, JuryHeard heard) async {
  final x = Float64List(heard.samples.length);
  for (var i = 0; i < x.length; i++) {
    x[i] = heard.samples[i] / 32768;
  }
  if (task.turn.ownPiece) return _piece(x, heard);
  if (task.turn.claps) return _claps(task, x, heard);
  return _notes(task, x, heard);
}

JuryMarkStatus _why(AnswerLevel level) => switch (level) {
  AnswerLevel.heard => JuryMarkStatus.measured,
  AnswerLevel.unheard => JuryMarkStatus.unheard,
  AnswerLevel.noisy => JuryMarkStatus.noisy,
  AnswerLevel.distorted => JuryMarkStatus.distorted,
};

/// The pitch track of an answer, or why there is none.
(List<PitchPoint>, JuryMark?, AnswerSpan) _track(
  Float64List x,
  JuryHeard heard,
) {
  final span = answerLevel(x, heard.sampleRateHz, knownRoomDb: heard.roomDb);
  if (span.level != AnswerLevel.heard) {
    return (
      const [],
      JuryMark.none(_why(span.level), heard.source, roomDb: span.roomDb),
      span,
    );
  }
  return (pitchTrack(x, heard.sampleRateHz, span.gateDb), null, span);
}

// ---- Notes ----

/// Fewer clear looks at the pitch than this are no note.
const _leastPoints = 15;

/// More notes than any answer has: that was something else.
const _mostNotes = 64;

double _middle(Iterable<double> v) {
  final s = v.toList()..sort();
  return s[(s.length - 1) >> 1];
}

JuryMark _notes(JuryTask task, Float64List x, JuryHeard heard) {
  final (track, problem, span) = _track(x, heard);
  if (problem != null) return problem;
  JuryMark none(JuryMarkStatus why) =>
      JuryMark.none(why, heard.source, roomDb: span.roomDb);
  final voiced = [
    for (final p in track)
      if (p.key != null) p,
  ];
  final asked = [for (final n in task.notes) n.toDouble()];
  if (asked.length == 1) {
    if (voiced.length < _leastPoints) return none(JuryMarkStatus.unclear);
    // One held note is its middle pitch, as in the single-note exercise: a
    // vibrato is not several notes. Without a clear longest note, the middle
    // of all that was sung.
    final notes = sungNotes(track, narrow: false);
    final longest = notes.isEmpty
        ? null
        : notes.reduce((a, b) => b.seconds > a.seconds ? b : a);
    final clear =
        longest != null && longest.seconds >= 0.6 * voiced.length * 0.01;
    final key = clear ? longest.key : _middle([for (final p in voiced) p.key!]);
    final cents = 100 * (key - asked.single);
    final hit = hitOf(cents);
    return JuryMark(
      source: heard.source,
      roomDb: span.roomDb,
      startedAt: voiced.first.time,
      right: hit == JuryHit.right ? 1 : 0,
      expected: 1,
      octave: hit == JuryHit.octave ? 1 : 0,
      wrong: hit == JuryHit.wrong ? 1 : 0,
      tallies: [JuryTally(hit, asked: 0, given: 0, off: cents)],
      asked: asked,
      given: [key],
      held: longest != null && (longest.key - key).abs() < 0.5
          ? heldNote(longest, track)
          : null,
    );
  }

  final notes = sungNotes(track);
  if (notes.isEmpty) return none(JuryMarkStatus.unclear);
  if (notes.length > _mostNotes) return none(JuryMarkStatus.tooLong);
  final given = [for (final n in notes) n.key];
  final tallies = alignNotes(asked, given);
  int count(JuryHit hit) => tallies.where((t) => t.hit == hit).length;
  final right = count(JuryHit.right);
  var turns = 0, turnsRight = 0;
  for (var i = 1; i < tallies.length; i++) {
    final a = tallies[i - 1], b = tallies[i];
    if ([a.asked, a.given, b.asked, b.given].contains(null)) continue;
    turns++;
    if ((asked[b.asked!] - asked[a.asked!]).sign ==
        (given[b.given!] - given[a.given!]).sign) {
      turnsRight++;
    }
  }
  return JuryMark(
    source: heard.source,
    roomDb: span.roomDb,
    startedAt: voiced.first.time,
    right: right,
    expected: asked.length,
    wrong: count(JuryHit.wrong),
    octave: count(JuryHit.octave),
    missed: count(JuryHit.missed),
    extra: count(JuryHit.extra),
    tallies: tallies,
    asked: asked,
    given: given,
    shift: right == asked.length ? null : shiftOf(asked, given),
    turns: turns,
    turnsRight: turnsRight,
    stride: notes.length < 2
        ? null
        : _middle([
            for (var i = 1; i < notes.length; i++)
              notes[i].from - notes[i - 1].from,
          ]),
    held: heldNote(notes.last, track),
  );
}

// ---- Claps ----

Future<JuryMark> _claps(JuryTask task, Float64List x, JuryHeard heard) async {
  final span = answerLevel(x, heard.sampleRateHz, knownRoomDb: heard.roomDb);
  final claps = <int>[];
  ClapOnsetDetector(onClap: claps.add).add(x, heard.sampleRateHz);
  // A single knock is no rhythm.
  if (claps.length < 2) {
    return JuryMark.none(
      span.level == AnswerLevel.noisy
          ? JuryMarkStatus.noisy
          : JuryMarkStatus.unheard,
      heard.source,
      roomDb: span.roomDb,
    );
  }
  final beats = task.onsetsMs;
  final (:given, :tempo) = _onTheClock(beats, claps.take(256).toList());
  // A clap before the rhythm began lies left of its start; the analyzer
  // counts from zero.
  final early = math.max(0, -given.first);
  final result = await EventRhythmAnalyzer().analyze(
    RhythmAnalysisRequest(
      expectedOnsetsMs: [for (final b in beats) b + early],
      userOnsetsMs: [for (final g in given) g + early],
    ),
  );
  return JuryMark(
    source: heard.source,
    roomDb: span.roomDb,
    startedAt: claps.first / 1000,
    right: result.matchedCount,
    expected: beats.length,
    missed: result.missedCount,
    extra: result.extraCount,
    tallies: [
      for (final e in result.alignment)
        JuryTally(
          e.isMatched
              ? JuryHit.right
              : e.isMissed
              ? JuryHit.missed
              : JuryHit.extra,
          asked: e.referenceIndex,
          given: e.userIndex,
          off: (e.offsetMs ?? 0).toDouble(),
        ),
    ],
    asked: [for (final b in beats) b.toDouble()],
    given: [for (final g in given) g.toDouble()],
    tempo: tempo,
    lengths: _longToShort(beats, claps),
    unrelated: unrelatedClaps(beats, [for (final g in given) g.toDouble()]),
  );
}

/// The claps on the rhythm's own clock, and how much slower they were.
///
/// As many claps as beats: first and last one give the speed, as in the clap
/// exercise. Otherwise that exercise compares them as they came, because it
/// only asks whether all of it was right. Here every beat counts, and one
/// clap too many must not cost the right ones: speed and start are those at
/// which most claps lie on a beat. The window stays, and what was missed or
/// too much still counts against the answer. Claps that have nothing to do
/// with the rhythm are not helped.
({List<int> given, double? tempo}) _onTheClock(
  List<int> beats,
  List<int> claps,
) {
  final raw = [for (final c in claps) c.toDouble()];
  if (claps.length != beats.length && !unrelatedClaps(beats, raw)) {
    if (fitClaps(beats, raw) case final fit?) {
      return (
        given: [for (final c in raw) (fit.speed * c + fit.start).round()],
        tempo: 1 / fit.speed,
      );
    }
  }
  return (
    given: normalizeClapTempo(beats, claps),
    tempo: clapSpanRatio(beats, claps),
  );
}

/// The long beats over the short ones: what makes an uneven rhythm itself.
/// Speed does not touch it.
({double asked, double given})? _longToShort(List<int> beats, List<int> claps) {
  if (claps.length != beats.length) return null;
  List<int> gaps(List<int> v) => [
    for (var i = 1; i < v.length; i++) v[i] - v[i - 1],
  ];
  final asked = gaps(beats), given = gaps(claps);
  final short = asked.reduce(math.min), long = asked.reduce(math.max);
  // Beats rounded to milliseconds still count as equal.
  bool near(int a, int b) => (a - b).abs() <= 2;
  if (near(short, long)) return null;
  double mean(int of) {
    final own = [
      for (final (i, g) in asked.indexed)
        if (near(g, of)) given[i],
    ];
    return own.reduce((a, b) => a + b) / own.length;
  }

  return (asked: long / short, given: mean(long) / mean(short));
}

// ---- The piece ----

/// Starting values, not yet checked on real voices. A consonant is shorter
/// than a pause.
const _pauseSeconds = 0.25, _leastSung = 5.0;
const _noteSeconds = 0.2, _heldSeconds = 0.6;

JuryReading _piece(Float64List x, JuryHeard heard) {
  final (track, problem, span) = _track(x, heard);
  if (problem != null) return problem;
  JuryMark none(JuryMarkStatus why) =>
      JuryMark.none(why, heard.source, roomDb: span.roomDb);
  final voiced = [
    for (final p in track)
      if (p.key != null) p,
  ];
  if (voiced.isEmpty) return none(JuryMarkStatus.unclear);
  final phrases = <double>[], pauses = <double>[];
  var from = voiced.first.time;
  for (var i = 1; i <= voiced.length; i++) {
    final last = voiced[i - 1].time;
    if (i < voiced.length && voiced[i].time - last < _pauseSeconds) continue;
    phrases.add(last - from + 0.01);
    if (i == voiced.length) break;
    from = voiced[i].time;
    pauses.add(from - last - 0.01);
  }
  if (phrases.fold(0.0, (a, b) => a + b) < _leastSung) {
    return none(JuryMarkStatus.tooShort);
  }
  final notes = sungNotes(track);
  final lasting = [
    for (final n in notes)
      if (n.seconds >= _noteSeconds) n,
  ];
  final held = [
    for (final n in notes)
      if (n.seconds >= _heldSeconds)
        if (heldNote(n, track) case final h when h.wobbleCents != null) h,
  ];
  final swinging = [for (final h in held) ?h.vibrato];
  final levels = [for (final p in voiced) p.db]..sort();
  final keys = [for (final n in lasting) n.key];
  return PieceReading(
    source: heard.source,
    roomDb: span.roomDb,
    startedAt: voiced.first.time,
    seconds: voiced.last.time - voiced.first.time,
    longestPhrase: phrases.reduce(math.max),
    pauses: pauses,
    opening: keys.take(10).toList(),
    low: keys.isEmpty ? null : keys.reduce(math.min).round(),
    high: keys.isEmpty ? null : keys.reduce(math.max).round(),
    heldNotes: held.length,
    wobbleCents: held.isEmpty
        ? null
        : _middle([for (final h in held) h.wobbleCents!]),
    driftCents: held.isEmpty
        ? null
        : _middle([for (final h in held) h.driftCents!.toDouble()]).round(),
    // Two swinging notes, and half of the long ones: less is chance.
    vibrato: swinging.length >= 2 && swinging.length * 2 >= held.length
        ? (
            hz: _middle([for (final v in swinging) v.hz]),
            cents: _middle([for (final v in swinging) v.cents]),
          )
        : null,
    dynamicsDb:
        levels[(levels.length * 0.95).floor()] -
        levels[(levels.length * 0.1).floor()],
    tuningCents: tuningDrift(lasting),
  );
}

// ---- All together ----

/// One part of the exam: its measured questions added up.
class JurySectionMark {
  JurySectionMark(this.marks, this.asked);

  /// Every reading of the part, measured or not.
  final List<JuryMark> marks;

  /// How many questions the part has, answered or not.
  final int asked;

  late final List<JuryMark> _counted = [
    for (final m in marks)
      if (m.status == JuryMarkStatus.measured &&
          m.source == MeasurementSource.microphone)
        m,
  ];
  int get measured => _counted.length;
  int _sum(int Function(JuryMark) of) => _counted.fold(0, (s, m) => s + of(m));
  late final int right = _sum((m) => m.right);
  late final int expected = _sum((m) => m.expected);
  late final int wrong = _sum((m) => m.wrong);
  late final int octave = _sum((m) => m.octave);
  late final int missed = _sum((m) => m.missed);
  late final int extra = _sum((m) => m.extra);

  /// Right answers over what was asked plus what was too much, as in the
  /// exercises. Null when nothing was measured.
  double? get ratio =>
      roundRatio(right: right, expected: expected, extra: extra);
}

/// The whole sitting. The piece and the vocal range are not in the
/// percentage.
class JuryResult {
  JuryResult(this.steps, this.readings)
    : piece = _pieceOf(steps, readings, JuryTurn.singPiece),
      lower = _pieceOf(steps, readings, JuryTurn.singLower),
      range = [
        for (final r in readings.values)
          if (r is RangeReading && r.source == MeasurementSource.microphone) r,
      ].firstOrNull,
      sections = {
        for (final s in measuredSections)
          s: JurySectionMark(
            [
              for (final e in readings.entries)
                if (steps[e.key].section == s)
                  if (e.value case final JuryMark m) m,
            ],
            steps.where((t) => t.section == s && JuryTask.of(t) != null).length,
          ),
      },
      pieceProblem = [
        for (final e in readings.entries)
          if (steps[e.key].turn == JuryTurn.singPiece)
            if (e.value case final JuryMark m) m.status,
      ].firstOrNull;

  static PieceReading? _pieceOf(
    List<JuryStep> steps,
    Map<int, JuryReading> readings,
    JuryTurn turn,
  ) => [
    for (final e in readings.entries)
      if (steps[e.key].turn == turn)
        if (e.value case final PieceReading r
            when r.source == MeasurementSource.microphone)
          r,
  ].firstOrNull;

  /// The parts the percentage is the mean of, each weighing the same.
  static const measuredSections = [
    JurySection.singleTone,
    JurySection.melody,
    JurySection.rhythm,
  ];

  /// Under this share of measured questions there is no overall percentage,
  /// the same bound as in the choir's note match.
  static const leastMeasured = 0.8;

  final List<JuryStep> steps;

  /// By the step's place in [steps].
  final Map<int, JuryReading> readings;
  final Map<JurySection, JurySectionMark> sections;
  final PieceReading? piece;
  final JuryMarkStatus? pieceProblem;

  /// The start of the piece, sung once more and lower.
  final PieceReading? lower;
  final RangeReading? range;

  int get asked => sections.values.fold(0, (s, m) => s + m.asked);
  int get measured => sections.values.fold(0, (s, m) => s + m.measured);

  /// 0–1, or null: one part without any measured answer, or too few of them.
  double? get overall {
    final ratios = [for (final m in sections.values) m.ratio];
    if (ratios.contains(null) || measured < asked * leastMeasured) return null;
    return ratios.fold(0.0, (s, r) => s + r!) / ratios.length;
  }
}
