import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';
import 'package:resonia/trainer/exam/exam_pool.dart';
import 'package:resonia/trainer/exam/jury/jury_marks.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';
import 'package:resonia/trainer/koro/range_ladder.dart';

/// Drawn sound: it checks the arithmetic, not real voices or rooms.
const _rate = 48000;

/// (MIDI number or null for silence, seconds).
Int16List _sing(List<(double?, double)> parts, {double vibratoCents = 0}) {
  final random = math.Random(1);
  final out = <int>[];
  for (final (key, seconds) in parts) {
    final n = (seconds * _rate).round();
    var phase = 0.0;
    for (var i = 0; i < n; i++) {
      var x = (random.nextDouble() - 0.5) * 0.001;
      if (key != null) {
        final t = i / _rate;
        final cents = vibratoCents * math.sin(2 * math.pi * 5.5 * t);
        final hz = 440 * math.pow(2, (key + cents / 100 - 69) / 12);
        phase += 2 * math.pi * hz / _rate;
        final edge = math.min(1.0, math.min(i, n - i) / (0.02 * _rate));
        x +=
            0.25 *
            edge *
            (math.sin(phase) +
                0.5 * math.sin(2 * phase) +
                0.25 * math.sin(3 * phase));
      }
      out.add((x * 32767).round());
    }
  }
  return Int16List.fromList(out);
}

Int16List _clap(List<int> atMs, int totalMs) {
  final random = math.Random(2);
  final x = Float64List(totalMs * _rate ~/ 1000);
  for (var i = 0; i < x.length; i++) {
    x[i] = (random.nextDouble() - 0.5) * 0.001;
  }
  for (final ms in atMs) {
    final from = ms * _rate ~/ 1000;
    for (var i = 0; i < _rate * 0.03; i++) {
      x[from + i] +=
          (random.nextDouble() - 0.5) * math.exp(-i / (_rate * 0.006));
    }
  }
  return Int16List.fromList([for (final v in x) (v * 32767).round()]);
}

void main() {
  final steps = buildJurySteps((53, 69), math.Random(2));
  JuryTask taskOf(JuryTurn turn) =>
      JuryTask.of(steps.firstWhere((s) => s.turn == turn))!;
  Future<JuryReading> read(
    JuryTurn turn,
    Int16List samples, {
    MeasurementSource source = MeasurementSource.microphone,
  }) => readJuryAnswer(taskOf(turn), JuryHeard(samples, _rate, source));
  Future<JuryMark> mark(JuryTurn turn, Int16List samples) async =>
      await read(turn, samples) as JuryMark;

  List<(double?, double)> song(
    List<int> notes, {
    double each = 0.6,
    double off = 0,
  }) => [
    (null, 1.0),
    for (final n in notes) ...[(n + off, each), (null, 0.05)],
    (null, 2.0),
  ];

  test('what is asked and what is not', () {
    expect(JuryTask.of(steps.first), isNull);
    expect(taskOf(JuryTurn.singNote).notes, hasLength(1));
    expect(taskOf(JuryTurn.singMelody).notes, hasLength(4));
    expect(taskOf(JuryTurn.singRange).notes, hasLength(1));
    expect(taskOf(JuryTurn.clap).onsetsMs.first, 0);
    expect(taskOf(JuryTurn.singPiece).notes, isEmpty);
    // Heard, to tell how much lower it was; its notes are unknown as well.
    expect(taskOf(JuryTurn.singLower).notes, isEmpty);
    for (final turn in [JuryTurn.sayName, JuryTurn.sayPiece]) {
      expect(JuryTask.of(steps.firstWhere((s) => s.turn == turn)), isNull);
    }
  });

  test('one note: right, off, another octave', () async {
    final note = taskOf(JuryTurn.singNote).notes;
    for (final (off, right, wrong, octave) in [
      (0.0, 1, 0, 0),
      (0.4, 1, 0, 0),
      (-0.4, 1, 0, 0),
      (0.65, 0, 1, 0),
      (2.0, 0, 1, 0),
      (12.0, 0, 0, 1),
      (-12.0, 0, 0, 1),
    ]) {
      final m = await mark(
        JuryTurn.singNote,
        _sing(song(note, each: 1.5, off: off)),
      );
      expect(m.status, JuryMarkStatus.measured, reason: '$off');
      expect((m.right, m.wrong, m.octave), (right, wrong, octave));
      expect(m.expected, 1);
    }
  });

  test('a vibrato is still one note', () async {
    final note = taskOf(JuryTurn.singNote).notes;
    final m = await mark(
      JuryTurn.singNote,
      _sing(song(note, each: 2), vibratoCents: 45),
    );
    expect((m.right, m.extra), (1, 0));
  });

  test('a melody: every slip is named', () async {
    final notes = taskOf(JuryTurn.singMelody).notes;
    var m = await mark(JuryTurn.singMelody, _sing(song(notes)));
    expect((m.right, m.expected, m.extra), (4, 4, 0));

    m = await mark(JuryTurn.singMelody, _sing(song(notes, off: 12)));
    expect((m.right, m.octave), (0, 4));

    m = await mark(JuryTurn.singMelody, _sing(song(notes.sublist(0, 3))));
    expect((m.right, m.missed), (3, 1));

    m = await mark(
      JuryTurn.singMelody,
      _sing(song([...notes.sublist(0, 3), notes.last + 1])),
    );
    expect((m.right, m.wrong), (3, 1));
  });

  test('every note of the ladder can be told', () async {
    for (final n in juryRangeNotes) {
      final m = await readJuryAnswer(
        JuryTask.of(
          const JuryStep(JurySection.range, turn: JuryTurn.singRange).asking(n),
        )!,
        JuryHeard(
          _sing(song([n], each: 0.7)),
          _rate,
          MeasurementSource.microphone,
        ),
      );
      expect(
        judgeRangeTake(juryHz(m as JuryMark), n).match,
        RangeMatch.matched,
        reason: '$n',
      );
    }
  });

  test('the vocal range keeps the bounds of the range test', () async {
    final note = taskOf(JuryTurn.singRange).notes;
    expect(rangeLadderNotes, contains(note.single));
    for (final (off, match) in [
      (0.0, RangeMatch.matched),
      (0.35, RangeMatch.matched),
      (-0.35, RangeMatch.matched),
      // Right in the other parts of the exam, not here.
      (0.46, RangeMatch.missed),
      (3.0, RangeMatch.missed),
      (12.0, RangeMatch.octaveOff),
      (-12.0, RangeMatch.octaveOff),
    ]) {
      final m = await mark(
        JuryTurn.singRange,
        _sing(song(note, each: 0.6, off: off)),
      );
      expect(
        judgeRangeTake(juryHz(m), note.single).match,
        match,
        reason: '$off',
      );
    }
    expect(juryHz(null), isNull);
    expect(
      juryHz(await mark(JuryTurn.singRange, Int16List(_rate * 3))),
      isNull,
    );
  });

  test('claps: as heard, one missing, one too many', () async {
    final beats = taskOf(JuryTurn.clap).onsetsMs;
    List<int> at(Iterable<int> ms) => [for (final b in ms) b + 900];
    final total = beats.last + 3500;
    var m = await mark(JuryTurn.clap, _clap(at(beats), total));
    expect((m.right, m.missed, m.extra), (beats.length, 0, 0));
    m = await mark(JuryTurn.clap, _clap(at([...beats]..removeAt(2)), total));
    expect((m.right, m.missed, m.extra), (beats.length - 1, 1, 0));
    m = await mark(
      JuryTurn.clap,
      _clap(at([...beats, beats.last + 400]), total),
    );
    expect((m.right, m.extra), (beats.length, 1));
  });

  test('one clap too many or too few does not cost the right ones', () async {
    for (final step in steps.where((s) => s.turn == JuryTurn.clap)) {
      final task = JuryTask.of(step)!, beats = task.onsetsMs;
      Future<JuryMark> clapped(List<int> ms, double slower) async =>
          await readJuryAnswer(
                task,
                JuryHeard(
                  _clap([
                    for (final b in ms) (b * slower).round() + 1700,
                  ], (beats.last * slower).round() + 5300),
                  _rate,
                  MeasurementSource.microphone,
                ),
              )
              as JuryMark;
      for (final slower in [0.85, 1.0, 1.2]) {
        // A finger on the table before it all began.
        final spare = await clapped([-650, ...beats], slower);
        expect(
          (spare.right, spare.extra),
          (beats.length, 1),
          reason: '${step.questionId} $slower×',
        );
        expect(spare.tempo, closeTo(slower, 0.02));
        expect(spare.full, isFalse, reason: 'it still is a slip');
        final short = await clapped([...beats]..removeAt(3), slower);
        expect((short.right, short.missed), (beats.length - 1, 1));
      }
    }
  });

  test('every rhythm of the pool can be clapped right', () async {
    for (var level = 1; level <= examLevels; level++) {
      for (final r in examRhythms(level)) {
        final task = JuryTask(JuryTurn.clap, onsetsMs: r.onsetsMs);
        for (final slower in [0.8, 1.0, 1.25]) {
          final m =
              await readJuryAnswer(
                    task,
                    JuryHeard(
                      _clap([
                        for (final b in r.onsetsMs) (b * slower).round() + 700,
                      ], (r.onsetsMs.last * slower).round() + 1500),
                      _rate,
                      MeasurementSource.microphone,
                    ),
                  )
                  as JuryMark;
          expect(m.full, isTrue, reason: '${r.id} $slower×');
          expect(m.unrelated, isFalse, reason: r.id);
          expect(m.tempo, closeTo(slower, 0.02), reason: r.id);
        }
      }
    }
  });

  test('claps of another rhythm gain nothing from it', () async {
    final beats = taskOf(JuryTurn.clap).onsetsMs;
    final m = await mark(
      JuryTurn.clap,
      _clap([
        for (final t in [0, 140, 280, 420, 2100, 2240, 2380])
          if (t < 140 * beats.length + 1700) 900 + t,
      ], 6000),
    );
    expect(m.unrelated, isTrue);
  });

  test('what the learner listens to: their answer, louder, not faster', () {
    const loud = 2000;
    final samples = _sing([(null, 1), (57, 1.5), (null, 3)]);
    final quiet = Int16List.fromList([for (final s in samples) s ~/ 8]);
    final wav = juryPlayback(
      JuryHeard(quiet, _rate, MeasurementSource.microphone),
      from: 1,
    );
    expect(wav.sampleRateHz, _rate);
    // 0.3 s before, the note, 0.5 s after.
    expect(wav.durationSeconds, closeTo(2.3, 0.1));
    final peak = wav.samples.map((v) => v.abs()).reduce(math.max);
    expect(peak * 32768, greaterThan(loud));
    expect(peak, lessThanOrEqualTo(0.86));
    // Nothing was heard: nothing breaks.
    for (final empty in [Int16List(0), Int16List(100)]) {
      juryPlayback(
        JuryHeard(empty, _rate, MeasurementSource.microphone),
        from: 9,
      );
    }
  });

  test('silence, noise and a knock are no marks', () async {
    final quiet = _sing([(null, 3)]);
    for (final turn in [
      JuryTurn.singNote,
      JuryTurn.singMelody,
      JuryTurn.clap,
      JuryTurn.singPiece,
    ]) {
      expect((await mark(turn, quiet)).status, JuryMarkStatus.unheard);
      expect((await mark(turn, Int16List(0))).status, JuryMarkStatus.unheard);
    }
    final random = math.Random(3);
    final noise = Int16List.fromList([
      for (var i = 0; i < _rate * 3; i++) random.nextInt(8000) - 4000,
    ]);
    expect((await mark(JuryTurn.singNote, noise)).status, JuryMarkStatus.noisy);
    expect(
      (await mark(JuryTurn.clap, _clap([1500], 4000))).status,
      JuryMarkStatus.unheard,
    );
  });

  test('a piece: phrases, pauses, held notes and range', () async {
    final piece = await read(
      JuryTurn.singPiece,
      _sing([
        (null, 1),
        (60, 1), (62, 1), (64, 2), // 4 s
        (null, 0.6),
        (67, 1.5), (55, 1.5), // 3 s
        (null, 0.1), // a consonant, no pause
        (60, 1),
        (null, 1.5),
      ]),
    );
    piece as PieceReading;
    expect(piece.pauses, [closeTo(.6, .06)]);
    expect(piece.longestPhrase, closeTo(4.1, 0.25));
    expect(piece.heldNotes, 6);
    expect(piece.wobbleCents, lessThan(8));
    expect((piece.low, piece.high), (55, 67));

    final wide = await read(
      JuryTurn.singPiece,
      _sing([(null, 1), (60, 6), (null, 1)], vibratoCents: 40),
    );
    // The swing is told apart from what else moves.
    expect((wide as PieceReading).wobbleCents, lessThan(12));
    // Too little of it to say anything.
    expect(
      (await mark(
        JuryTurn.singPiece,
        _sing([(null, 1), (60, 3), (null, 1)]),
      )).status,
      JuryMarkStatus.tooShort,
    );
  });

  test('whoever starts over is judged by the last whole go', () async {
    final notes = taskOf(JuryTurn.singMelody).notes;
    List<(double?, double)> go(Iterable<int> keys) => [
      for (final n in keys) ...[(n + 0.0, 0.6), (null, 0.05)],
      (null, 1.2),
    ];
    for (final (first, last, right) in [
      // Lost after two notes, then all of it.
      (notes.take(2), notes, 4),
      // Twice; the better one does not win because it is better.
      (notes, [notes[0], notes[1], notes[2] + 3, notes[3]], 3),
      ([notes[0], notes[1], notes[2] + 3, notes[3]], notes, 4),
    ]) {
      final m = await mark(
        JuryTurn.singMelody,
        _sing([(null, 1), ...go(first), ...go(last), (null, 1)]),
      );
      expect((m.right, m.extra), (right, 0));
      expect(m.goes, 2);
      expect(m.answeredAt, greaterThan(m.startedAt!));
    }
  });

  test('a rhythm clapped twice is no rhythm with too many claps', () async {
    final beats = taskOf(JuryTurn.clap).onsetsMs;
    final again = 900 + beats.last + 1800;
    final m = await mark(
      JuryTurn.clap,
      _clap([
        for (final b in beats) b + 900,
        for (final b in beats) b + again,
      ], again + beats.last + 2600),
    );
    expect((m.right, m.extra), (beats.length, 0));
  });

  test('a question to the jury is no answer', () async {
    // The pitch of speech never rests.
    final words = _sing([(null, 4.0)]);
    var phase = 0.0;
    for (var i = 0; i < 1.5 * _rate; i++) {
      final key = 55 + 5 * math.sin(2 * math.pi * 2 * i / _rate);
      phase += 2 * math.pi * 440 * math.pow(2, (key - 69) / 12) / _rate;
      words[_rate + i] += (8000 * (math.sin(phase) + 0.5 * math.sin(2 * phase)))
          .round();
    }
    for (final turn in [JuryTurn.singNote, JuryTurn.singMelody]) {
      final m = await mark(turn, words);
      expect(m.status, JuryMarkStatus.spoken, reason: '$turn');
      expect((m.right, m.expected), (0, 0));
    }
  });

  test('the finger on the button is no clap', () async {
    final beats = taskOf(JuryTurn.clap).onsetsMs;
    final samples = _clap([
      for (final b in beats) b + 900,
      beats.last + 1400,
    ], beats.last + 1500);
    final heard = JuryHeard(samples, _rate, MeasurementSource.microphone);
    final all = await readJuryAnswer(taskOf(JuryTurn.clap), heard) as JuryMark;
    expect(all.extra, 1);
    final cut =
        await readJuryAnswer(
              taskOf(JuryTurn.clap),
              heard.without(const Duration(milliseconds: 150)),
            )
            as JuryMark;
    expect((cut.right, cut.extra), (beats.length, 0));
    expect(heard.without(const Duration(hours: 1)).samples, isEmpty);
  });

  group('all together', () {
    const mic = MeasurementSource.microphone;
    JuryMark got(int right, int expected, {int extra = 0}) =>
        JuryMark(source: mic, right: right, expected: expected, extra: extra);
    final at = [
      for (final (i, s) in steps.indexed)
        if (JuryResult.measuredSections.contains(s.section)) i,
    ];
    // Three each: notes, melodies, rhythms.
    final full = {
      at[0]: got(1, 1),
      at[1]: got(0, 1),
      at[2]: got(0, 1),
      at[3]: got(4, 4),
      at[4]: got(2, 6, extra: 2),
      at[5]: got(4, 8),
      for (final i in at.skip(6)) i: got(6, 6),
    };

    test('each part weighs the same', () {
      final r = JuryResult(steps, full);
      expect(at, hasLength(9));
      expect(r.asked, 9);
      expect(r.measured, 9);
      expect(r.sections[JurySection.singleTone]!.ratio, closeTo(1 / 3, 1e-9));
      expect(r.sections[JurySection.melody]!.ratio, 0.5);
      expect(r.overall, closeTo((1 / 3 + 0.5 + 1) / 3, 1e-9));
    });

    test('too little measured gives no percentage, never a zero', () {
      const none = JuryMark.none(JuryMarkStatus.unclear, mic);
      expect(JuryResult(steps, const {}).overall, isNull);
      // A few may be missing, unless they are a whole part.
      expect(JuryResult(steps, {...full, at[0]: none}).overall, isNotNull);
      expect(
        JuryResult(steps, {
          ...full,
          for (final i in [0, 1, 3, 6]) at[i]: none,
        }).overall,
        isNull,
      );
      final noMelody = JuryResult(steps, {
        ...full,
        for (final i in [3, 4, 5]) at[i]: none,
      });
      expect(noMelody.overall, isNull);
      expect(noMelody.sections[JurySection.melody]!.ratio, isNull);
      expect(noMelody.sections[JurySection.rhythm]!.ratio, 1);
    });

    test('the lower start is not taken for the piece', () {
      PieceReading sung(double seconds) => PieceReading(
        source: mic,
        seconds: seconds,
        longestPhrase: 4,
        pauses: const [],
        heldNotes: 0,
        low: 60,
        high: 67,
      );
      int stepOf(JuryTurn turn) => steps.indexWhere((s) => s.turn == turn);
      final r = JuryResult(steps, {
        // Whatever was read first.
        stepOf(JuryTurn.singLower): sung(6),
        stepOf(JuryTurn.singPiece): sung(40),
      });
      expect((r.piece!.seconds, r.lower!.seconds), (40, 6));
      final silent = JuryResult(steps, {
        stepOf(JuryTurn.singPiece): const JuryMark.none(
          JuryMarkStatus.unheard,
          mic,
        ),
      });
      expect(silent.piece, isNull);
      expect(silent.pieceProblem, JuryMarkStatus.unheard);
    });

    test('only the microphone counts', () {
      final drawn = {
        for (final i in at)
          i: const JuryMark(
            source: MeasurementSource.synthetic,
            right: 1,
            expected: 1,
          ),
      };
      expect(JuryResult(steps, drawn).measured, 0);
      expect(JuryResult(steps, drawn).overall, isNull);
    });
  });
}
