import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart' show VoidCallback;
import 'package:resonia/domain/audio/audio_capture.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';
import 'package:resonia/trainer/domain/trainers.dart';
import 'package:resonia/trainer/exam/jury/jury_controller.dart';
import 'package:resonia/trainer/exam/jury/jury_ear.dart';
import 'package:resonia/trainer/exam/jury/jury_lines.dart';
import 'package:resonia/trainer/exam/jury/jury_marks.dart';
import 'package:resonia/trainer/exam/jury/jury_measure.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';
import 'package:resonia/trainer/ui/round_streak.dart' show roundRatio;

import 'jury_fakes.dart';
import 'jury_voice.dart';

/// Drawn people in front of the jury (SINAV-KALABALIK-01).
///
/// The exam is the real one: controller, end detector and reader are the
/// app's own. Only the people, their sound and the room are made up. Each
/// person lives on the world's clock and does not know when the microphone
/// opens: whoever begins too early loses that sound, and whoever goes on after
/// it has closed is not heard. The levels come from the same samples.
///
/// Every number about people in [crowd] is an ASSUMPTION of the developer,
/// not a measurement of real singers of that age. This finds faults in the
/// flow; it proves nothing about real voices, phones or rooms.

const crowdRate = 16000;

/// What somebody does with one question.
enum Habit {
  /// Answers once, after their usual moment.
  steady,

  /// Needs far longer to begin.
  late,

  /// Begins, breaks off after a note or two, and starts again.
  falseStart,

  /// Gives the whole answer, waits a moment and gives it again.
  twice,

  /// The same, and only the second one is as good as they can.
  corrects,

  /// "Sorry? What shall I do?" and then waits.
  asksBack,

  /// Says a few words to themselves, then answers.
  talksFirst,

  /// Stops in the middle to remember how it went on.
  thinks,

  /// Joins in before the piano has ended.
  early,

  /// Answers with very short sounds.
  short,

  /// Claps where they should sing, hums where they should clap.
  mixesUp,

  /// Did not understand and says nothing.
  silent,
}

/// One kind of person. [low] and [high]: their voice. [speaks]: the pitch
/// they talk at. [begins]: seconds until they usually begin. [cents]: how far
/// off a right note lies, and [slip]: how often a note or clap is wrong.
/// [pace]: their time over the piano's. [clapMs]: how uneven their claps are.
/// [swing]: vibrato in semitones. [habits]: how often what happens; the rest
/// is [Habit.steady].
class Candidate {
  const Candidate(
    this.name, {
    required this.low,
    required this.high,
    required this.speaks,
    required this.begins,
    required this.cents,
    required this.slip,
    required this.clapMs,
    this.pace = 1.05,
    this.swing = 0,
    this.loud = .12,
    this.habits = const {},
  });
  final String name;
  final int low, high;
  final double speaks, begins, cents, slip, pace, clapMs, swing, loud;
  final Map<Habit, double> habits;
}

/// Six ages. Assumptions, see above.
const crowd = [
  Candidate(
    '7–9 yaş, çocuk',
    low: 57,
    high: 74,
    speaks: 62,
    begins: 1.3,
    cents: 18,
    slip: .16,
    clapMs: 42,
    pace: .95,
    loud: .07,
    habits: {
      Habit.late: .08,
      Habit.falseStart: .1,
      Habit.twice: .08,
      Habit.corrects: .05,
      Habit.asksBack: .12,
      Habit.talksFirst: .06,
      Habit.thinks: .08,
      Habit.early: .1,
      Habit.short: .08,
      Habit.mixesUp: .04,
      Habit.silent: .07,
    },
  ),
  Candidate(
    '12–15 yaş, genç',
    low: 52,
    high: 70,
    speaks: 55,
    begins: 1.4,
    cents: 15,
    slip: .1,
    clapMs: 32,
    loud: .06,
    habits: {
      Habit.late: .12,
      Habit.falseStart: .1,
      Habit.twice: .05,
      Habit.corrects: .06,
      Habit.asksBack: .06,
      Habit.talksFirst: .08,
      Habit.thinks: .06,
      Habit.early: .04,
      Habit.short: .08,
      Habit.silent: .04,
    },
  ),
  Candidate(
    '18–22 yaş, adaylığa hazırlanan',
    low: 55,
    high: 76,
    speaks: 57,
    begins: .8,
    cents: 9,
    slip: .03,
    clapMs: 18,
    swing: .25,
    loud: .16,
    habits: {
      Habit.falseStart: .04,
      Habit.corrects: .06,
      Habit.early: .04,
      Habit.thinks: .03,
    },
  ),
  Candidate(
    '30–45 yaş, yeni başlayan erkek',
    low: 43,
    high: 60,
    speaks: 46,
    begins: 1.8,
    cents: 18,
    slip: .16,
    clapMs: 34,
    pace: 1.12,
    loud: .1,
    habits: {
      Habit.late: .12,
      Habit.falseStart: .09,
      Habit.twice: .06,
      Habit.corrects: .08,
      Habit.asksBack: .06,
      Habit.talksFirst: .1,
      Habit.thinks: .09,
      Habit.short: .06,
      Habit.silent: .03,
    },
  ),
  Candidate(
    '35–50 yaş, koroda söyleyen kadın',
    low: 53,
    high: 72,
    speaks: 56,
    begins: 1.2,
    cents: 13,
    slip: .07,
    clapMs: 26,
    swing: .3,
    habits: {
      Habit.late: .06,
      Habit.falseStart: .06,
      Habit.twice: .06,
      Habit.corrects: .07,
      Habit.talksFirst: .06,
      Habit.thinks: .06,
      Habit.early: .05,
    },
  ),
  Candidate(
    '65–78 yaş, emekli',
    low: 48,
    high: 65,
    speaks: 50,
    begins: 2.6,
    cents: 20,
    slip: .14,
    clapMs: 45,
    pace: 1.25,
    swing: .45,
    loud: .08,
    habits: {
      Habit.late: .2,
      Habit.falseStart: .08,
      Habit.twice: .08,
      Habit.corrects: .07,
      Habit.asksBack: .12,
      Habit.talksFirst: .08,
      Habit.thinks: .1,
      Habit.short: .02,
      Habit.mixesUp: .03,
      Habit.silent: .06,
    },
  ),
];

/// One go at an answer, or something that is none.
class Effort {
  Effort(
    this.from,
    this.sound, {
    this.truth,
    this.whole = false,
    this.broken = false,
    this.octave = 0,
  });

  /// Seconds on the world's clock.
  final double from;
  final Int16List sound;
  double get to => from + sound.length / crowdRate;

  /// How right it is, 0–1, as given and heard from its first to its last
  /// moment; null when it is no answer to this question.
  final double? truth;

  /// Meant as the whole answer, not a start that was given up.
  final bool whole;

  /// A rhythm with a hole in it: hearing it once more is only fair.
  final bool broken;

  /// How many octaves from the question they chose to sing.
  final int octave;
}

/// What became of one time the word was theirs.
class Asking {
  Asking(this.index, this.step, this.habit, this.efforts);
  final int index;
  final JuryStep step;
  final Habit habit;
  final List<Effort> efforts;

  /// When the turn began and ended, and when the microphone did.
  double? opened, closed, ended;

  /// They were interrupted, or had to end the turn themselves because
  /// nothing happened any more.
  bool cut = false, stuck = false;

  /// They were about to begin (again) when the jury went on.
  bool beaten = false;

  /// What they really gave: begun before the jury went on.
  Iterable<Effort> get given =>
      efforts.where((e) => ended == null || e.from < ended!);
  double get lastSound => efforts.isEmpty ? 0 : efforts.last.to;

  /// Seconds from their last sound until the turn was over.
  double? get idle => ended == null || efforts.isEmpty || cut
      ? null
      : math.max(0, ended! - lastSound);
}

/// What became of one question.
class Verdict {
  Verdict(this.who, this.asked, this.mark, {required this.praised});
  final Candidate who;
  final List<Asking> asked;
  final JuryMark? mark;
  final bool praised;

  JuryStep get step => asked.last.step;
  Habit get habit => asked.first.habit;

  /// What a patient juror would take for the answer: the first one that was
  /// right throughout, for nothing more is needed then; else the last whole
  /// one, because whoever starts over takes back what came before.
  double? get truth {
    double? last;
    for (final a in asked) {
      for (final e in a.given) {
        if (!e.whole || e.truth == null) continue;
        last = e.truth;
        if (last == 1) return 1;
      }
    }
    return last;
  }

  double? get given => mark == null || mark!.status != JuryMarkStatus.measured
      ? null
      : roundRatio(
          right: mark!.right,
          expected: mark!.expected,
          extra: mark!.extra,
        );

  static const _fair = .15;
  bool get tooLow => truth != null && given != null && given! < truth! - _fair;
  bool get tooHigh => truth != null && given != null && given! > truth! + _fair;

  /// Answered, and no mark came of it.
  bool get lost => truth != null && given == null;

  /// No answer, and still a mark.
  bool get invented => truth == null && given != null;
  bool get falsePraise => praised && truth != 1;
  bool get cut => asked.any((a) => a.cut);
  bool get beaten => asked.any((a) => a.beaten);
  bool get stuck => asked.any((a) => a.stuck);

  static int? _first(JuryStep s) =>
      s.turn!.claps ? null : s.sound!.events.first.midiNotes.single;

  /// Asked once more in the same place, though a whole answer had been given.
  bool get needless => [
    for (var i = 1; i < asked.length; i++)
      if (_first(asked[i].step) == _first(asked[i - 1].step))
        // Begun before the microphone could hear it: the exam's own loss.
        ...asked[i - 1].given.where(
          (e) => e.from > (asked[i - 1].opened ?? 0) + .15,
        ),
  ].any((e) => e.whole && !e.broken && e.truth != null);

  /// The piano went to another octave, and not to where they had sung.
  bool get lostOctave => [
    for (var i = 1; i < asked.length; i++)
      if ((_first(asked[i].step), _first(asked[i - 1].step)) case (
        final now?,
        final before?,
      ) when now != before)
        !asked[i - 1].efforts.any((e) => 12 * e.octave == now - before),
  ].contains(true);

  double? get idle => asked.last.idle;

  @override
  String toString() =>
      '${who.name} · ${step.section.name} ${step.level ?? step.count?.$1 ?? ''}'
      ' · ${[for (final a in asked) a.habit.name].join('>')}'
      ' · doğrusu ${truth?.toStringAsFixed(2)}'
      ' · verilen ${given?.toStringAsFixed(2) ?? mark?.status.name}'
      ' · ${mark == null || mark!.given.length > 40 ? '' : [for (final g in mark!.given) step.turn!.claps ? g.round() : g.toStringAsFixed(1)]}'
      ' ${step.turn!.claps ? mark?.asked.map((a) => a.round()).toList() : ''}'
      '${cut ? ' · kesildi' : ''}${stuck ? ' · takıldı' : ''}'
      '${needless ? ' · boşuna yeniden soruldu' : ''}'
      '${lostOctave ? ' · yanlış oktava geçildi' : ''}';
}

/// One whole sitting.
class Sitting {
  Sitting(this.who, this.questions, this.others, this.range, this.seconds);
  final Candidate who;
  final List<Verdict> questions;

  /// The turns that are not marked against the piano: names, the vocal range
  /// and the piece.
  final List<Asking> others;
  final RangeBoundsSeen range;
  final double seconds;
}

/// What the ladder found, and what the voice could do on it.
class RangeBoundsSeen {
  const RangeBoundsSeen(this.low, this.high, this.canLow, this.canHigh);
  final int? low, high;
  final int canLow, canHigh;
  int? get missing =>
      low == null || high == null ? null : (canHigh - high!) + (low! - canLow);
}

double _gauss(math.Random r) =>
    math.sqrt(-2 * math.log(1 - r.nextDouble())) *
    math.cos(2 * math.pi * r.nextDouble());

Int16List _voice(List<Sung> notes, Candidate who, math.Random r) => drawVoice(
  notes,
  rate: crowdRate,
  seed: r.nextInt(1 << 30),
  before: 0,
  after: .05,
  loud: who.loud,
  vibrato: who.swing,
  roomDb: -200,
);

/// Talking: syllables that glide, with gaps between the words.
Int16List _talk(double seconds, Candidate who, math.Random r) {
  final notes = <Sung>[];
  for (var t = 0.0; t < seconds;) {
    final long = .09 + .12 * r.nextDouble();
    final gap = r.nextDouble() < .25 ? .12 + .1 * r.nextDouble() : .02;
    notes.add(
      Sung(
        who.speaks + 2.2 * _gauss(r).clamp(-2, 2),
        long,
        rest: gap,
        slide: 2 * _gauss(r).clamp(-2, 2),
        loud: .6 + .5 * r.nextDouble(),
      ),
    );
    t += long + gap;
  }
  return _voice(notes, who, r);
}

/// The room and everything that sounds in it.
class World {
  World(this._r, this.roomDb) {
    // A chair, a cup, a door: about three a minute, as loud as a voice.
    for (var t = 0.0; t < 1500; t += -20 * math.log(1 - _r.nextDouble())) {
      if (t == 0) continue;
      sounds.add((t, _knock()));
    }
  }

  Int16List _knock() {
    final long = .04 + .18 * _r.nextDouble();
    final loud = 32768 * .015 * math.pow(10, _r.nextDouble());
    final out = Int16List((long * 3 * crowdRate).round());
    var b = 0.0;
    for (var i = 0; i < out.length; i++) {
      b = .8 * b + .2 * (_r.nextDouble() * 2 - 1);
      final u = i / crowdRate;
      out[i] =
          (loud * 3 * b * math.min(1, u / .004) * math.exp(-u / (long / 2)))
              .round()
              .clamp(-32768, 32767);
    }
    return out;
  }

  final math.Random _r;
  final double roomDb;
  final sounds = <(double, Int16List)>[];
  double _a = 0;

  /// What a microphone hears from sample [from] to [to].
  Int16List hear(int from, int to) {
    final x = Float64List(to - from);
    // A room is never still: it breathes by a few decibels.
    final gain =
        32768 * math.pow(10, (roomDb + 1.5 * _gauss(_r).clamp(-2, 2)) / 20);
    for (var i = 0; i < x.length; i++) {
      _a = .9 * _a + .1 * (_r.nextDouble() * 2 - 1);
      x[i] = gain * (_a * 6 + .4 * (_r.nextDouble() * 2 - 1));
    }
    for (final (at, pcm) in sounds) {
      final start = (at * crowdRate).round();
      final a = math.max(from, start), b = math.min(to, start + pcm.length);
      for (var i = a; i < b; i++) {
        x[i - from] += pcm[i - start];
      }
      // The first reflections and a short tail.
      for (final (late, share) in const [(.031, .2), (.083, .1), (.17, .05)]) {
        final echo = start + (late * crowdRate).round();
        final c = math.max(from, echo), d = math.min(to, echo + pcm.length);
        for (var i = c; i < d; i++) {
          x[i - from] += share * pcm[i - echo];
        }
      }
    }
    return Int16List.fromList([
      for (final v in x) v.round().clamp(-32768, 32767),
    ]);
  }
}

/// A microphone in that room: a tenth of a second at a time.
class WorldEar implements JuryEar {
  WorldEar(this.world, this.now);
  final World world;
  final double Function() now;
  static const _tick = Duration(milliseconds: 100);
  static const _opens = Duration(milliseconds: 90);
  final _levels = StreamController<double>.broadcast(sync: true);
  final _chunks = <Int16List>[];
  Timer? _timer;
  int _at = 0;
  bool _keep = true;

  @override
  Stream<double> get levelDb => _levels.stream;
  @override
  Stream<AudioLabInterruption> get interruptions => const Stream.empty();
  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> open({bool keep = true}) async {
    await Future<void>.delayed(_opens);
    _keep = keep;
    _chunks.clear();
    _at = (now() * crowdRate).round();
    _timer = Timer.periodic(_tick, (_) => _hear());
  }

  void _hear() {
    final to = (now() * crowdRate).round();
    final chunk = world.hear(_at, to);
    _at = to;
    if (_keep) _chunks.add(chunk);
    var sum = 0.0;
    for (final s in chunk) {
      sum += s * s;
    }
    _levels.add(
      10 * math.log(sum / chunk.length / (32768.0 * 32768) + 1e-12) / math.ln10,
    );
  }

  @override
  JuryHeard? heard() {
    if (!_keep || _chunks.isEmpty) return null;
    final all = Int16List(_chunks.fold(0, (n, c) => n + c.length));
    var at = 0;
    for (final c in _chunks) {
      all.setAll(at, c);
      at += c.length;
    }
    return JuryHeard(all, crowdRate, MeasurementSource.microphone);
  }

  @override
  Future<void> shut() async {
    _timer?.cancel();
    _timer = null;
    _chunks.clear();
  }

  @override
  Future<void> dispose() => shut();
}

/// Someone in front of the jury.
class _Person {
  _Person(this.who, this.r, this.world, this.now, {this.always});
  final Candidate who;
  final math.Random r;
  final World world;
  final double Function() now;

  /// This and nothing else, wherever it makes sense.
  final Habit? always;
  final askings = <Asking>[];
  Asking? current;
  double _tapsAt = double.infinity;
  bool _quick = false;

  /// They wait this long after their last sound before they look for the
  /// button.
  static const patience = 9.0;

  Habit _habit(JuryTurn turn, {required bool again}) {
    final habit = _drawn(turn, again: again);
    final many = turn == JuryTurn.singMelody || turn == JuryTurn.clap;
    // One note has no middle, and claps have no length.
    if (!many && (habit == Habit.thinks || habit == Habit.falseStart)) {
      return Habit.steady;
    }
    if (turn == JuryTurn.clap && habit == Habit.short) return Habit.steady;
    return habit;
  }

  Habit _drawn(JuryTurn turn, {required bool again}) {
    // Asked again, most people have understood.
    if (again && r.nextDouble() < .7) return Habit.steady;
    if (always case final habit?) return habit;
    // Among the many notes of the range the first few say how it goes.
    final share =
        turn == JuryTurn.singRange &&
            askings.where((a) => a.step.turn == turn).length > 2
        ? .25
        : 1.0;
    var x = r.nextDouble();
    for (final MapEntry(:key, :value) in who.habits.entries) {
      x -= value * share;
      if (x < 0) return key;
    }
    return Habit.steady;
  }

  double get _wait =>
      (who.begins * math.exp(.35 * _gauss(r))).clamp(.35, 8).toDouble();

  /// The word is theirs: the piano has ended, or the jury has.
  void answer(int index, JuryStep step) {
    final turn = step.turn!;
    final again = askings.any((a) => a.index == index && a.step.turn == turn);
    final habit = _habit(turn, again: again && turn != JuryTurn.singRange);
    final efforts = switch (turn) {
      JuryTurn.getReady => <Effort>[],
      JuryTurn.sayName => [
        Effort(
          // Shy, or still looking around.
          now() + _wait + (r.nextDouble() < .15 ? 3 + 3 * r.nextDouble() : 0),
          _talk(.5 + 1.4 * r.nextDouble(), who, r),
        ),
      ],
      JuryTurn.sayPiece => [
        Effort(now() + _wait, _talk(1 + 2 * r.nextDouble(), who, r)),
      ],
      JuryTurn.singPiece => [_piece(14 + 10 * r.nextDouble())],
      JuryTurn.singLower => [_piece(7 + 4 * r.nextDouble())],
      _ => _efforts(step, habit),
    };
    current = Asking(index, step, habit, efforts);
    askings.add(current!);
    for (final e in efforts) {
      world.sounds.add((e.from, e.sound));
    }
    // One in five has found the button and taps it right after the answer.
    // In the vocal range it says "this is my limit" instead.
    _quick =
        !turn.ownPiece &&
        turn != JuryTurn.singRange &&
        efforts.isNotEmpty &&
        r.nextDouble() < .2;
    _tapsAt = turn == JuryTurn.getReady
        ? now() + _wait + 1
        : _quick
        ? efforts.last.to + .2 + .8 * r.nextDouble()
        // Whoever did not understand waits for help, not for a button.
        : habit == Habit.silent
        ? now() + 60
        : turn.ownPiece
        // Some know the button; the others wait for a word.
        ? efforts.last.to + (r.nextDouble() < .4 ? 1.5 : 25)
        : efforts.last.to + patience;
  }

  Effort _piece(double seconds) {
    final notes = <Sung>[];
    var key = (who.low + who.high) / 2;
    final base = key;
    for (var t = 0.0; t < seconds;) {
      final long = .35 + .5 * r.nextDouble();
      // A breath after each phrase, and now and then a long one: the words
      // are gone, or an interlude is hummed in the head.
      final rest = notes.length % 7 != 6
          ? 0.0
          : r.nextDouble() < .12
          ? 2.5 + 3 * r.nextDouble()
          : .5 + r.nextDouble();
      notes.add(Sung(key, long, rest: rest));
      key = (key + const [-2, -1, 1, 2][r.nextInt(4)])
          .clamp(base - 5, base + 5)
          .toDouble();
      t += long + rest;
    }
    return Effort(now() + _wait + .5, _voice(notes, who, r), whole: true);
  }

  List<Effort> _efforts(JuryStep step, Habit habit) {
    var at = now() + _wait;
    final out = <Effort>[];
    void add(Effort e) {
      out.add(e);
      at = e.to;
    }

    switch (habit) {
      case Habit.steady || Habit.short:
        add(_go(step, at, short: habit == Habit.short));
      case Habit.late:
        add(_go(step, now() + 5 + 8 * r.nextDouble()));
      case Habit.falseStart:
        add(_go(step, at, only: 1 + r.nextInt(2)));
        add(_go(step, at + .6 + 1.6 * r.nextDouble()));
      case Habit.twice:
        add(_go(step, at));
        add(_go(step, at + .6 + 1.8 * r.nextDouble()));
      case Habit.corrects:
        add(_go(step, at, clumsy: true));
        add(_go(step, at + .6 + 1.4 * r.nextDouble(), careful: true));
      case Habit.asksBack:
        add(Effort(at, _talk(.9 + 1.3 * r.nextDouble(), who, r)));
      case Habit.talksFirst:
        add(Effort(at, _talk(.4 + .8 * r.nextDouble(), who, r)));
        add(_go(step, at + .5 + 1.1 * r.nextDouble()));
      case Habit.thinks:
        add(_go(step, at, pause: 1.2 + 2.2 * r.nextDouble()));
      case Habit.early:
        add(_go(step, now() - .1 + .3 * r.nextDouble()));
      case Habit.mixesUp:
        add(_mixed(step, at));
      case Habit.silent:
    }
    return out;
  }

  /// Something other than what was asked: no answer.
  Effort _mixed(JuryStep step, double at) {
    if (!step.turn!.claps) {
      final n = math.max(3, step.sound!.events.length);
      return Effort(at, _claps([for (var i = 0; i < n; i++) i * .55]));
    }
    return Effort(
      at,
      _voice(
        [
          for (final _ in step.sound!.events)
            Sung(who.speaks + 4 + 3 * r.nextDouble(), .3, rest: .08),
        ],
        who,
        r,
      ),
    );
  }

  Int16List _claps(List<double> at) => drawClaps(
    at,
    rate: crowdRate,
    seed: r.nextInt(1 << 30),
    before: .02,
    after: .2,
    loud: .2 + 1.5 * who.loud,
    roomDb: -200,
  );

  /// One go at [step]. [only] so many notes, then it breaks off; [pause]
  /// somewhere in the middle.
  Effort _go(
    JuryStep step,
    double from, {
    int? only,
    double pause = 0,
    bool clumsy = false,
    bool careful = false,
    bool short = false,
  }) {
    final events = step.sound!.events;
    final slip = clumsy
        ? .45
        : careful
        ? who.slip / 3
        : who.slip;
    final n = only ?? events.length;
    final middle = events.length ~/ 2;
    if (step.turn!.claps) return _clapped(step, from, n, slip, pause, middle);
    final asked = [for (final e in events) e.midiNotes.single];
    final ladder = step.turn == JuryTurn.singRange;
    // In their own octave when the question lies outside of the voice.
    var octave = 0;
    if (!ladder) {
      int outside(int o) => asked
          .where((k) => k + 12 * o < who.low || k + 12 * o > who.high)
          .length;
      for (final o in const [-1, 1, -2, 2]) {
        if (outside(o) < outside(octave)) octave = o;
      }
    }
    final keys = <double>[], sung = <Sung>[];
    for (var i = 0; i < n; i++) {
      var key = asked[i] + 12.0 * octave;
      // At the end of the voice only the last note comes.
      if (ladder) key = key.clamp(who.low, who.high).toDouble();
      if (!ladder && r.nextDouble() < slip) {
        key += (1 + r.nextInt(2)) * (r.nextBool() ? 1 : -1);
      }
      // Never on the edge of right and wrong: that is the reader's matter.
      key += (who.cents * _gauss(r)).clamp(-32.0, 32.0) / 100;
      keys.add(key);
      final whole = i + 1 < events.length
          ? events[i + 1].startSeconds - events[i].startSeconds
          : events[i].durationSeconds;
      final long = short ? .24 + .1 * r.nextDouble() : whole * who.pace;
      sung.add(
        Sung(
          key,
          long,
          rest: i == middle && pause > 0
              ? pause
              : short && i > 0
              ? .18
              : 0,
          scoop: r.nextDouble() < .2 ? .8 : 0,
        ),
      );
    }
    final tallies = alignNotes([for (final k in asked) k.toDouble()], keys);
    int count(JuryHit hit) => tallies.where((t) => t.hit == hit).length;
    return Effort(
      from,
      _voice(sung, who, r),
      whole: only == null,
      octave: octave,
      truth: roundRatio(
        right: count(JuryHit.right),
        expected: asked.length,
        extra: count(JuryHit.extra),
      ),
    );
  }

  Effort _clapped(
    JuryStep step,
    double from,
    int n,
    double slip,
    double pause,
    int middle,
  ) {
    final events = step.sound!.events;
    final at = <double>[];
    var right = 0, extra = 0;
    for (var i = 0; i < n; i++) {
      final beat =
          events[i].startSeconds * who.pace +
          (i >= middle ? pause : 0) +
          (who.clapMs * _gauss(r)).clamp(-60.0, 60.0) / 1000;
      // Left out, or one too many; the first and the last always come.
      if (i > 0 && i < events.length - 1 && r.nextDouble() < slip / 2) continue;
      if (at.isNotEmpty && beat - at.last < .12) continue;
      at.add(beat);
      right++;
      if (i + 1 < n &&
          events[i + 1].startSeconds - events[i].startSeconds > .6 &&
          r.nextDouble() < slip / 3) {
        at.add(beat + .3 * who.pace);
        extra++;
      }
    }
    final start = at.first;
    if (pause > 0) right = middle;
    // Whoever stops to think has clapped the rhythm as far as that.
    return Effort(
      from,
      _claps([for (final t in at) t - start]),
      whole: n == events.length,
      broken: pause > 0,
      truth: roundRatio(right: right, expected: events.length, extra: extra),
    );
  }

  /// Looks at the room fifty times a second.
  void look(JuryController jury) {
    final a = current;
    if (a == null) return;
    final t = now();
    final mine = jury.phase == JuryPhase.turn;
    if (mine) a.opened ??= t;
    if (a.opened != null && a.closed == null && !jury.micOpen) a.closed = t;
    if (mine) {
      if (t < _tapsAt) return;
      a.stuck =
          a.step.turn != JuryTurn.getReady &&
          !_quick &&
          !(a.step.turn!.ownPiece && t < a.lastSound + 2);
      a.ended ??= t;
      jury.touch();
      jury.next();
      _tapsAt = double.infinity;
      return;
    }
    if (a.opened == null) return;
    // The word was taken from them: they stop, a moment later.
    a.ended ??= t;
    // What they still wanted to say was the answer, or a better one. Right
    // already, nobody minds: the jury has just said so.
    final done = a.efforts.any((e) => e.to <= a.ended! + .15 && e.truth == 1);
    for (final e in a.efforts) {
      if (done || e.to <= a.ended! + .15) continue;
      if (e.from < a.ended! + .3) {
        a.cut = true;
      } else if (e.from < a.ended! + 2) {
        a.beaten = true;
      }
    }
    world.sounds.removeWhere((s) => s.$1 > t + .25);
    current = null;
  }
}

class _WorldPiano implements JuryPiano {
  _WorldPiano(this.onEnd);
  final void Function() onEnd;
  bool _on = false;

  @override
  Future<bool> play(SoundSpec spec, {VoidCallback? onStarted}) async {
    _on = true;
    onStarted?.call();
    final all = (spec.durationSeconds * 1000).round();
    // They hear it end when the last note does, the player a little later.
    await Future<void>.delayed(Duration(milliseconds: all));
    if (_on) onEnd();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return true;
  }

  @override
  Future<void> stop() async => _on = false;
}

/// [who] goes through a whole exam. [reads]: how long the phone takes to
/// read an answer.
Sitting sit(
  Candidate who,
  int seed, {
  Habit? always,
  Duration reads = const Duration(milliseconds: 150),
  JuryReader reader = readJuryAnswer,
}) => fakeAsync((time) {
  final r = math.Random(seed);
  double now() => time.elapsed.inMicroseconds / 1e6;
  final world = World(math.Random(seed + 1), -62 + 14 * r.nextDouble());
  final person = _Person(who, r, world, now, always: always);
  late final JuryController jury;
  final said = <(double, JuryLine)>[];
  JuryLine? last;
  jury =
      JuryController(
        steps: buildJurySteps((53, 69), math.Random(seed + 2)),
        piano: _WorldPiano(
          () => person.answer(jury.steps.indexOf(jury.step), jury.step),
        ),
        ear: WorldEar(world, now),
        film: FakeFilm([])
          ..door = const Duration(seconds: 1)
          ..line = const Duration(milliseconds: 1800),
        clock: () => time.elapsed,
        measure: (task, heard) async {
          final reading = await reader(task, heard);
          await Future<void>.delayed(reads);
          return reading;
        },
      )..addListener(() {
        if (jury.line != null && jury.line != last) {
          said.add((now(), jury.line!));
        }
        last = jury.line;
        // Words end and nothing plays: the turn is theirs.
        if (jury.phase == JuryPhase.turn &&
            jury.step.sound == null &&
            person.current == null) {
          person.answer(jury.steps.indexOf(jury.step), jury.step);
        }
      });
  unawaited(jury.enter());
  for (var i = 0; i < 50 * 60 * 25 && jury.phase != JuryPhase.summary; i++) {
    time.elapse(const Duration(milliseconds: 20));
    person.look(jury);
  }
  if (jury.phase != JuryPhase.summary) {
    throw StateError('never over: ${who.name}, seed $seed, ${jury.phase}');
  }
  time.elapse(const Duration(seconds: 5));
  final seconds = now();
  final questions = <Verdict>[], others = <Asking>[];
  for (final (i, step) in jury.steps.indexed) {
    final asked = [
      for (final a in person.askings)
        if (a.index == i) a,
    ];
    if (asked.isEmpty) continue;
    if (!(step.turn?.repeatable ?? false)) {
      others.addAll(asked);
      continue;
    }
    final next = [
      for (final a in person.askings)
        if (a.index > i) a,
    ].firstOrNull;
    questions.add(
      Verdict(
        who,
        asked,
        switch (jury.readings[i]) {
          final JuryMark m => m,
          _ => null,
        },
        praised: said.any(
          (s) =>
              JuryLine.praises.contains(s.$2) &&
              s.$1 >= (asked.last.ended ?? double.infinity) - .05 &&
              s.$1 < (next?.opened ?? double.infinity),
        ),
      ),
    );
  }
  final ladder = jury.ladder;
  final can = juryRangeNotes.where((n) => n >= who.low && n <= who.high);
  final reached = (ladder?.reached.toList() ?? [])..sort();
  jury.dispose();
  time.flushTimers();
  return Sitting(
    who,
    questions,
    others,
    RangeBoundsSeen(
      reached.firstOrNull,
      reached.lastOrNull,
      can.first,
      can.last,
    ),
    seconds,
  );
});

/// The numbers the exam is judged by.
class CrowdReport {
  CrowdReport(this.sittings);
  final List<Sitting> sittings;
  late final List<Verdict> all = [for (final s in sittings) ...s.questions];

  int count(bool Function(Verdict) of, [List<Verdict>? among]) =>
      (among ?? all).where(of).length;

  static double at(List<double> v, double share) {
    if (v.isEmpty) return 0;
    final s = [...v]..sort();
    return s[((s.length - 1) * share).round()];
  }

  String _row(String name, List<Verdict> v) {
    String share(bool Function(Verdict) of) => v.isEmpty
        ? '–'
        : '${(100 * count(of, v) / v.length).toStringAsFixed(0)}%';
    final idle = [for (final q in v) ?q.idle];
    return '${name.padRight(34)} ${'${v.length}'.padLeft(5)}'
        ' ${share((q) => q.tooLow).padLeft(6)}'
        ' ${share((q) => q.tooHigh).padLeft(6)}'
        ' ${share((q) => q.lost).padLeft(6)}'
        ' ${share((q) => q.invented).padLeft(6)}'
        ' ${share((q) => q.cut).padLeft(6)}'
        ' ${share((q) => q.beaten).padLeft(6)}'
        ' ${share((q) => q.stuck).padLeft(6)}'
        ' ${share((q) => q.needless).padLeft(6)}'
        ' ${share((q) => q.falsePraise).padLeft(6)}'
        ' ${share((q) => q.lostOctave).padLeft(6)}'
        ' ${at(idle, .5).toStringAsFixed(1).padLeft(6)}'
        ' ${at(idle, .95).toStringAsFixed(1).padLeft(6)}';
  }

  @override
  String toString() {
    final out = StringBuffer()
      ..writeln(
        '${''.padRight(34)}  soru  düşük yüksek  kayıp  uydur  kesik  geçti  takıl  '
        'boşuna y.övgü y.oktv  bek50  bek95',
      )
      ..writeln(_row('hepsi', all));
    for (final h in Habit.values) {
      final v = [
        for (final q in all)
          if (q.habit == h) q,
      ];
      if (v.isNotEmpty) out.writeln(_row(h.name, v));
    }
    for (final s in JuryResult.measuredSections) {
      out.writeln(
        _row('· ${s.name}', [
          for (final q in all)
            if (q.step.section == s) q,
        ]),
      );
    }
    for (final name in {for (final s in sittings) s.who.name}) {
      out.writeln(
        _row(name, [
          for (final q in all)
            if (q.who.name == name) q,
        ]),
      );
    }
    final missing = [
      for (final s in sittings) (s.range.missing ?? 99).toDouble(),
    ];
    final names = [
      for (final s in sittings)
        for (final a in s.others)
          if (a.step.turn!.spoken) a,
    ];
    final pieces = [
      for (final s in sittings)
        for (final a in s.others)
          if (a.step.turn!.ownPiece) a,
    ];
    final after = [for (final a in pieces) ?a.idle];
    out
      ..writeln(
        'eser: ${pieces.length} kez, kesilen ${pieces.where((a) => a.cut).length}, '
        'bitince bekleme ortanca ${at(after, .5).toStringAsFixed(1)} sn, '
        'onda bir ${at(after, .9).toStringAsFixed(1)} sn',
      )
      ..writeln(
        'ses genişliğinde eksik yarım ses: ortanca ${at(missing, .5)}, '
        'en kötü yirmide bir ${at(missing, .95)}, birden çok eksik: '
        '${missing.where((m) => m > 1).length}/${missing.length} kişi '
        '(99: hiç bulunamadı)',
      )
      ..writeln(
        'ad söylerken kesilen: ${names.where((a) => a.cut).length}/${names.length}',
      )
      ..writeln(
        'sınav süresi: ortanca ${at([for (final s in sittings) s.seconds / 60], .5).toStringAsFixed(1)} dk',
      );
    return '$out';
  }
}
