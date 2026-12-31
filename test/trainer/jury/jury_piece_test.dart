// What the jury says of a voice must be true (asked for on 2026-12-31).
// Drawn voices only: they show that the rules hold, not how real voices or
// phones behave.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';
import 'package:resonia/trainer/domain/music.dart';
import 'package:resonia/trainer/exam/jury/jury_marks.dart';
import 'package:resonia/trainer/exam/jury/jury_measure.dart';
import 'package:resonia/trainer/exam/jury/jury_notes.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';

import 'jury_voice.dart';

const _mic = MeasurementSource.microphone;
const _rate = 16000;

/// Everyday singing: no note is quite in its place.
const _song = [0, 2, 4, 5, 7, 5, 4, 2, 0, 4, 7, 9, 7, 5, 4, 2, 0, 2, 4, 0, 2];

void main() {
  const steps = [JuryStep(JurySection.piece, turn: JuryTurn.singPiece)];

  Future<(PieceReading, String)> sing(
    int seed, {
    double drift = 0,
    double sink = 0,
    double vibrato = 0,
    double vibratoHz = 5.5,
    double unsteady = .06,
    List<Sung> after = const [],
  }) async {
    final r = Random(seed);
    final notes = [
      for (final (i, k) in _song.indexed)
        Sung(
          55 +
              k +
              (r.nextDouble() - .5) * .16 +
              drift / 100 * i / (_song.length - 1),
          i % 5 == 4 ? 1.5 : .5,
          rest: i > 0 && i % 5 == 0 ? .5 : 0,
          slide: i % 5 == 4 ? sink / 100 : 0,
        ),
      ...after,
    ];
    final got = await readJuryAnswer(
      JuryTask.of(steps.single)!,
      JuryHeard(
        drawVoice(
          notes,
          rate: _rate,
          seed: seed,
          vibrato: vibrato,
          vibratoHz: vibratoHz,
          unsteady: unsteady,
        ),
        _rate,
        _mic,
      ),
    );
    final note = juryNotes(
      JuryResult(steps, {0: got}),
      notation: NoteNotation.solfege,
    ).cards[JurySection.piece]!;
    return (got as PieceReading, note.remarks.join(' '));
  }

  const claims = {
    'tuning moved': 'son üçte birinde',
    'tuning kept': 'akordunu korudun',
    'long notes slide': 'Uzun seslerin sonu',
    'wavers': 'dalgalanıyor',
    'vibrato': 'vibraton',
    'even': 'düzgün tutuyorsun',
    'scoops': 'alttan girip',
    'silence': 'hiç ses gelmedi',
  };
  void never(String said, List<String> what, Object why) {
    for (final w in what) {
      expect(said, isNot(contains(claims[w]!)), reason: '$w, $why');
    }
  }

  test('a steady voice is told so, and nothing it did not do', () async {
    for (var seed = 1; seed <= 4; seed++) {
      final (p, said) = await sing(seed);
      // The highest note came once and was short: "at least" stays true.
      expect((p.low, p.high), (55, 62), reason: '$seed');
      expect(said, contains('en az Sol3–Re4 arasını'));
      expect(said, contains(claims['even']!));
      never(said, [
        'tuning moved',
        'long notes slide',
        'wavers',
        'vibrato',
        'scoops',
        'silence',
      ], seed);
      // A phone cannot know how loud a voice is.
      expect(said, isNot(contains('dB')));
      expect(said.toLowerCase(), isNot(contains('gürlü')));
    }
  });

  test('a tuning that slid is never called kept', () async {
    var told = 0;
    for (final drift in [-60.0, 60.0]) {
      for (var seed = 1; seed <= 3; seed++) {
        final (p, said) = await sing(seed, drift: drift);
        never(said, ['tuning kept'], '$drift $seed');
        if (p.tuning case (:final cents, moved: true)) {
          told++;
          expect(cents.sign, drift.sign);
          expect(cents.abs(), inInclusiveRange(25, 60));
        }
      }
    }
    expect(told, greaterThan(0));
  });

  test('sinking long notes are never called even', () async {
    var told = 0;
    for (var seed = 1; seed <= 4; seed++) {
      final (_, said) = await sing(seed, sink: -40);
      never(said, ['even', 'vibrato', 'wavers'], seed);
      if (said.contains('pesleşiyor')) told++;
      expect(said, isNot(contains('tizleşiyor')));
    }
    expect(told, greaterThan(0));
  });

  test(
    'a vibrato, slow or wide, is never taken for an unsteady voice',
    () async {
      var told = 0;
      for (final (wide, hz) in [(.5, 5.5), (.8, 4.6), (1.0, 6.5)]) {
        for (var seed = 1; seed <= 2; seed++) {
          final (p, said) = await sing(seed, vibrato: wide, vibratoHz: hz);
          never(said, ['wavers', 'long notes slide'], '$wide $hz $seed');
          if (HeldHabit.of(p.held, least: 3).vibrato case final v?) {
            told++;
            expect(v.hz, closeTo(hz, .3));
          } else {
            never(said, ['even'], '$wide $hz $seed');
          }
        }
      }
      expect(told, greaterThan(2));
    },
  );

  test('one short sound is no proof of how far the voice reaches', () async {
    final (once, _) = await sing(1, after: const [Sung(76, .3)]);
    expect(once.high, 62);
    final (held, _) = await sing(1, after: const [Sung(76, 1.2)]);
    expect(held.high, 76);
  });

  test('silence is a silent room, not a voice without a pitch', () async {
    final (p, said) = await sing(1, after: const [Sung(60, 1, rest: 4)]);
    expect(p.longestSilence, closeTo(4, .2));
    expect(said, contains('4,0 saniye hiç ses gelmedi'));
  });

  test('too few long notes make no habit', () {
    const long = HeldNote(
      seconds: 1.5,
      entryCents: 0,
      entrySeconds: 0,
      driftCents: -40,
      wanderCents: 30,
      unrestCents: 30,
    );
    expect(HeldHabit.of(const [long, long], least: 3).driftCents, isNull);
    final three = HeldHabit.of(const [long, long, long], least: 3);
    expect((three.driftCents, three.wanderCents), (-40, 30));
    // Half of them is no habit either.
    const still = HeldNote(
      seconds: 1.5,
      entryCents: 0,
      entrySeconds: 0,
      driftCents: 0,
      wanderCents: 2,
      unrestCents: 3,
    );
    final mixed = HeldHabit.of(const [long, long, still, still], least: 3);
    expect(
      (mixed.driftCents, mixed.wanderCents, mixed.even),
      (null, null, false),
    );
  });

  group('a melody sung right is counted right', () {
    const goal = [60, 64, 62, 65, 67];
    Future<JuryMark> echo(
      List<Sung> notes, {
      double glide = .07,
      double vibrato = 0,
    }) async =>
        await readJuryAnswer(
              const JuryTask(JuryTurn.singMelody, notes: goal),
              JuryHeard(
                drawVoice(
                  notes,
                  rate: _rate,
                  glide: glide,
                  vibrato: vibrato,
                  vibratoHz: 4.5,
                ),
                _rate,
                _mic,
              ),
            )
            as JuryMark;
    List<Sung> sung(List<num> keys, {double scoop = 0, double rest = 0}) => [
      for (final (i, k) in keys.indexed)
        Sung(k.toDouble(), .6, scoop: scoop, rest: i == 0 ? 0 : rest),
    ];

    test(
      'slides up into a note and between notes are no extra notes',
      () async {
        for (final (name, m) in [
          ('plain', await echo(sung(goal))),
          ('slides in', await echo(sung(goal, scoop: 1, rest: .08))),
          ('slides in far', await echo(sung(goal, scoop: 2))),
          ('slow slides', await echo(sung(goal), glide: .2)),
          ('slow vibrato', await echo(sung(goal), vibrato: .6)),
        ]) {
          expect((m.right, m.extra), (5, 0), reason: name);
        }
      },
    );

    test('and a mistake is still one', () async {
      final wrong = await echo(sung(const [60, 64, 62, 63, 67]));
      expect((wrong.right, wrong.wrong), (4, 1));
      final skipped = await echo(sung(const [60, 64, 65, 67]));
      expect((skipped.right, skipped.missed), (4, 1));
      final extra = await echo([
        for (final k in const [60, 64]) Sung(k.toDouble(), .6),
        const Sung(69, .35),
        for (final k in const [62, 65, 67]) Sung(k.toDouble(), .6),
      ]);
      expect((extra.right, extra.extra), (5, 1));
    });
  });
}
