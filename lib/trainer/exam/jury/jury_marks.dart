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
import 'jury_attempts.dart';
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

  /// They talked: a question to the jury is no answer.
  spoken,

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
    this.answeredAt,
    this.goes = 1,
    this.lostStart = false,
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
      answeredAt = null,
      goes = 1,
      lostStart = false,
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

  /// Where the answer that counts begins, in seconds from the open
  /// microphone; later than [startedAt] when they started over.
  final double? answeredAt;

  /// 2 when they started over and only the last whole go was read.
  final int goes;

  /// They had begun before the microphone was open: what is missing at the
  /// start was lost by the exam, not by them.
  final bool lostStart;

  /// Notes or claps that were given, right or not.
  int get heard => right + octave + wrong + extra;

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
    this.longestSilence = 0,
    this.low,
    this.high,
    this.core,
    this.longestNote,
    this.held = const [],
    this.tuning,
    super.roomDb,
    super.startedAt,
  }) : super(source);

  /// From the first sung moment to the last.
  final double seconds;

  /// Seconds sung without a pause.
  final double longestPhrase;

  /// The length of every pause: nothing with a pitch was heard.
  final List<double> pauses;
  double get longestPause => pauses.fold(0, math.max);

  /// The longest pause in which nothing at all was heard.
  final double longestSilence;

  /// How the long notes were held.
  final List<HeldNote> held;

  /// Whether the tuning slid through the piece; null when that is not sure.
  final TuningDrift? tuning;

  /// MIDI numbers of the lowest and highest note that is certain: sung twice,
  /// or for long. One short sound may be a slip of the measurement.
  final int? low, high;

  /// Between these two lay four fifths of the time that was sung.
  final (int, int)? core;

  /// Where the voice stayed longest on one pitch, and for how long.
  final ({int midi, double seconds})? longestNote;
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

/// A sound this soon after the microphone opened had begun before it.
const _opening = .15;

/// Fewer clear looks at the pitch than this are no note.
const _leastPoints = 15;

/// More notes than any answer has: that was something else.
const _mostNotes = 64;

double _middle(Iterable<double> v) {
  final s = v.toList()..sort();
  return s[(s.length - 1) >> 1];
}

SungNote? _longest(List<SungNote> notes) => notes.isEmpty
    ? null
    : notes.reduce((a, b) => b.seconds > a.seconds ? b : a);

/// Whether another note was held before [last], a pause away from it.
bool _triedBefore(List<SungNote> notes, SungNote last) {
  final before = heldLast([
    for (final n in notes)
      if (n.to < last.from) n,
  ]);
  return before != null && last.from - before.to >= 0.45;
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
    // vibrato is not several notes. Of two tries the last one counts, and
    // words around it do not. Without any held note, the middle of all.
    final notes = sungNotes(track, narrow: false);
    final last = heldLast([
      for (final n in notes)
        // A drawn-out word is long too, but does not stay on its pitch.
        if (steadyShare([
              for (final p in track)
                if (p.time >= n.from && p.time <= n.to) p,
            ]) >=
            .5)
          n,
    ]);
    if ((last == null || last.seconds < .6) && spoken(track)) {
      return none(JuryMarkStatus.spoken);
    }
    final longest = last ?? _longest(notes);
    final clear =
        last != null ||
        (longest != null && longest.seconds >= 0.6 * voiced.length * 0.01);
    final key = clear
        ? longest!.key
        : _middle([for (final p in voiced) p.key!]);
    final cents = 100 * (key - asked.single);
    final hit = hitOf(cents);
    return JuryMark(
      source: heard.source,
      roomDb: span.roomDb,
      startedAt: voiced.first.time,
      answeredAt: clear ? longest!.from : null,
      goes: last != null && _triedBefore(notes, last) ? 2 : 1,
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

  final all = sungNotes(track);
  if (all.isEmpty) return none(JuryMarkStatus.unclear);
  if (all.length > _mostNotes) return none(JuryMarkStatus.tooLong);
  final (from, to) = answerWithin([
    for (var i = 1; i < all.length; i++) all[i].from - all[i - 1].to,
  ], asked.length);
  final notes = all.sublist(from, to);
  final given = [for (final n in notes) n.key];
  final tallies = alignNotes(asked, given);
  int count(JuryHit hit) => tallies.where((t) => t.hit == hit).length;
  final right = count(JuryHit.right);
  // Never when most of it was right: that was sung, however unsteadily.
  if (3 * right < 2 * asked.length && spoken(track)) {
    return none(JuryMarkStatus.spoken);
  }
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
    answeredAt: notes.first.from,
    goes: notes.length < all.length ? 2 : 1,
    lostStart:
        from == 0 &&
        voiced.first.time < _opening &&
        tallies.first.hit == JuryHit.missed,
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
  final all = <int>[];
  ClapOnsetDetector(onClap: all.add).add(x, heard.sampleRateHz);
  final beats = task.onsetsMs;
  var longest = 0;
  for (var i = 1; i < beats.length; i++) {
    longest = math.max(longest, beats[i] - beats[i - 1]);
  }
  final (from, to) = all.isEmpty
      ? (0, 0)
      : answerWithin(
          [for (var i = 1; i < all.length; i++) (all[i] - all[i - 1]) / 1000],
          beats.length,
          // A long note of the rhythm is no pause.
          part: math.max(.6, 1.1 * longest / 1000),
        );
  var claps = all.sublist(from, to);
  // Syllables can pass for claps, and some hum the rhythm instead.
  final voice = span.level == AnswerLevel.heard
      ? pitchTrack(x, heard.sampleRateHz, span.gateDb)
      : const <PitchPoint>[];
  final few = claps.length < 2;
  if (few
      ? voice.where((p) => p.key != null).length >= _leastPoints
      : syllables(claps, x, heard.sampleRateHz, voice)) {
    return JuryMark.none(
      JuryMarkStatus.spoken,
      heard.source,
      roomDb: span.roomDb,
    );
  }
  // A single knock is no rhythm.
  if (few) {
    return JuryMark.none(
      span.level == AnswerLevel.noisy
          ? JuryMarkStatus.noisy
          : JuryMarkStatus.unheard,
      heard.source,
      roomDb: span.roomDb,
    );
  }
  claps = _lastGo(beats, claps.take(256).toList());
  final (:given, :tempo, :opened) = _onTheClock(beats, claps);
  final unrelated = unrelatedClaps(beats, [
    for (final g in given) g.toDouble(),
  ]);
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
    startedAt: all.first / 1000,
    answeredAt: claps.first / 1000,
    lostStart:
        claps.length < beats.length &&
        claps.first == all.first &&
        opened != null &&
        opened > beats.first &&
        !result.alignment.any((e) => e.referenceIndex == 0 && e.isMatched),
    goes: claps.length < all.length ? 2 : 1,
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
    unrelated: unrelated,
  );
}

/// The part of [claps] that is the last go when the pause before it was no
/// longer than a long note of the rhythm, so that only the claps themselves
/// tell. Two whole goes in a row have nothing to do with the rhythm until
/// they are parted; a start that was given up lies before the first beat, a
/// pause away from it.
List<int> _lastGo(List<int> beats, List<int> claps) {
  const pause = 600;
  List<double> raw(List<int> v) => [for (final c in v) c.toDouble()];
  final n = beats.length, m = claps.length;
  if (m <= n) return claps;
  if (unrelatedClaps(beats, raw(claps))) {
    int? at;
    for (var i = m - n - 1; i <= m - n + 1; i++) {
      if (i < 1 || claps[i] - claps[i - 1] < pause) continue;
      if (at == null || claps[i] - claps[i - 1] > claps[at] - claps[at - 1]) {
        at = i;
      }
    }
    if (at == null) return claps;
    final last = claps.sublist(at);
    return unrelatedClaps(beats, raw(last)) ? claps : last;
  }
  final fit = fitClaps(beats, raw(claps));
  if (fit == null) return claps;
  final first = claps.indexWhere(
    (c) => fit.speed * c + fit.start > beats.first - 90,
  );
  // One clap before it all began is a slip, more are a start.
  return first > 1 && claps[first] - claps[first - 1] >= pause
      ? claps.sublist(first)
      : claps;
}

/// The claps on the rhythm's own clock, and how much slower they were.
///
/// As many claps as beats: first and last one give the speed, as in the clap
/// exercise. Otherwise that exercise compares them as they came, because it
/// only asks whether all of it was right. Here every beat counts, and one
/// clap too many must not cost the right ones: speed and start are those at
/// which most claps lie on a beat. The window stays, and what was missed or
/// too much still counts against the answer. Claps that have nothing to do
/// with the rhythm are not helped. The same when there are as many claps as
/// beats by chance, a given-up start for a beat left out: then first and last
/// clap are not first and last beat, and clearly fewer claps would fit.
/// `opened`: when the microphone could hear the first clap, on that clock.
({List<int> given, double? tempo, double? opened}) _onTheClock(
  List<int> beats,
  List<int> claps,
) {
  final raw = [for (final c in claps) c.toDouble()];
  final plain = normalizeClapTempo(beats, claps);
  final same = claps.length == beats.length;
  if (!unrelatedClaps(beats, raw)) {
    final fit = fitClaps(beats, raw);
    int near() => [
      for (var i = 0; i < beats.length; i++)
        if ((plain[i] - beats[i]).abs() <= 90) i,
    ].length;
    if (fit != null && (!same || fit.fits >= near() + 2)) {
      return (
        given: [for (final c in raw) (fit.speed * c + fit.start).round()],
        tempo: 1 / fit.speed,
        opened: fit.speed * _opening * 1000 + fit.start,
      );
    }
  }
  return (given: plain, tempo: clapSpanRatio(beats, claps), opened: null);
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
const _noteSeconds = 0.2, _heldSeconds = 0.8, _sureSeconds = 0.8;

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
  var longestSilence = 0.0;
  var from = voiced.first.time;
  for (var i = 1; i <= voiced.length; i++) {
    final last = voiced[i - 1].time;
    if (i < voiced.length && voiced[i].time - last < _pauseSeconds) continue;
    phrases.add(last - from + 0.01);
    if (i == voiced.length) break;
    from = voiced[i].time;
    pauses.add(from - last - 0.01);
    final between = [
      for (final p in track)
        if (p.time > last && p.time < from) p,
    ];
    if (between.where((p) => p.db < span.gateDb).length >=
        .8 * between.length) {
      longestSilence = math.max(longestSilence, pauses.last);
    }
  }
  if (phrases.fold(0.0, (a, b) => a + b) < _leastSung) {
    return none(JuryMarkStatus.tooShort);
  }
  final notes = sungNotes(track);
  final lasting = [
    for (final n in notes)
      if (n.seconds >= _noteSeconds) n,
  ];
  final sure = [
    for (final n in lasting)
      if (n.seconds >= _sureSeconds ||
          lasting.any((o) => o != n && (o.key - n.key).abs() <= .5))
        n.key,
  ];
  final longest = _longest(lasting);
  return PieceReading(
    source: heard.source,
    roomDb: span.roomDb,
    startedAt: voiced.first.time,
    seconds: voiced.last.time - voiced.first.time,
    longestPhrase: phrases.reduce(math.max),
    pauses: pauses,
    longestSilence: longestSilence,
    low: sure.isEmpty ? null : sure.reduce(math.min).round(),
    high: sure.isEmpty ? null : sure.reduce(math.max).round(),
    core: _core(lasting),
    longestNote: longest == null
        ? null
        : (midi: longest.key.round(), seconds: longest.seconds),
    held: [
      for (final n in notes)
        if (n.seconds >= _heldSeconds) heldNote(n, track),
    ],
    tuning: tuningDrift(lasting),
  );
}

/// The middle four fifths of the time spent on [notes].
(int, int)? _core(List<SungNote> notes) {
  if (notes.isEmpty) return null;
  final all = [...notes]..sort((a, b) => a.key.compareTo(b.key));
  final total = all.fold(0.0, (s, n) => s + n.seconds);
  int at(double share) {
    var sum = 0.0;
    for (final n in all) {
      sum += n.seconds;
      if (sum >= share * total) return n.key.round();
    }
    return all.last.key.round();
  }

  return (at(.1), at(.9));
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
