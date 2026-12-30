// The question pool of the conservatory mock exam: what every question must
// keep, and how one is drawn.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/exam/exam_pool.dart';
import 'package:resonia/trainer/koro/clap_ladder.dart';
import 'package:resonia/trainer/koro/melody_echo_levels.dart';

void main() {
  /// Drawn as a learner would meet them, one after the other.
  List<String> sittings<T>(
    List<T> pool,
    String Function(T) idOf,
    int count,
    Random random,
  ) {
    final asked = <String>[], out = <String>[];
    for (var i = 0; i < count; i++) {
      final id = idOf(drawExamQuestion(pool, idOf, asked, random));
      out.add(id);
      asked
        ..remove(id)
        ..add(id);
    }
    return out;
  }

  group('drawing', () {
    test('nothing comes twice before the whole level was asked', () {
      for (var level = 1; level <= examLevels; level++) {
        for (var seed = 0; seed < 20; seed++) {
          final melodies = examMelodies(level);
          final m = sittings(
            melodies,
            (m) => m.id,
            melodies.length,
            Random(seed),
          );
          expect(m.toSet(), hasLength(melodies.length));
          final rhythms = examRhythms(level);
          final r = sittings(
            rhythms,
            (r) => r.id,
            rhythms.length,
            Random(seed),
          );
          expect(r.toSet(), hasLength(rhythms.length));
        }
      }
    });

    test('after that a question rests for more than half of its level', () {
      final pool = examRhythms(1);
      final ids = sittings(pool, (r) => r.id, 600, Random(5));
      for (var i = pool.length; i < ids.length; i++) {
        final since = i - ids.lastIndexOf(ids[i], i - 1);
        expect(since, greaterThan(pool.length ~/ 2), reason: '$i');
      }
      expect(ids.sublist(pool.length).toSet(), hasLength(pool.length));
    });

    test('chance decides, not the order of the list', () {
      final first = {
        for (var seed = 0; seed < 400; seed++)
          drawExamMelody(1, const [], Random(seed)).id,
      };
      expect(first.length, greaterThan(30));
    });

    test('ids of other questions do not matter', () {
      final all = [for (final r in examRhythms(2)) r.id];
      final drawn = drawExamRhythm(2, [
        'exam-gone',
        ...all.skip(1),
        'exam-note-60',
      ], Random(1));
      expect(drawn.id, all.first);
    });
  });

  group('melodies', () {
    List<int> leaps(EchoMelody m) => [
      for (var i = 1; i < m.steps.length; i++)
        (m.steps[i] - m.steps[i - 1]).abs(),
    ];

    test('get longer and leap wider from level to level', () {
      for (final (level, notes, least, most) in [
        (1, 4, 1, 4),
        (2, 6, 3, 7),
        (3, 8, 5, 12),
      ]) {
        final pool = examMelodies(level);
        expect(pool.length, greaterThanOrEqualTo(30), reason: 'level $level');
        for (final m in pool) {
          expect(m.steps, hasLength(notes), reason: m.id);
          expect(
            leaps(m).reduce(max),
            inInclusiveRange(least, most),
            reason: m.id,
          );
        }
      }
    });

    test('fit any voice, end at rest and can be told apart when sung', () {
      final shapes = <String>{};
      for (var level = 1; level <= examLevels; level++) {
        for (final m in examMelodies(level)) {
          expect(m.highest - m.lowest, lessThanOrEqualTo(12), reason: m.id);
          expect([0, 3, 4, 7, 12], contains(m.steps.last), reason: m.id);
          expect(leaps(m), everyElement(greaterThan(0)), reason: m.id);
          // The key changes from sitting to sitting: only the steps from
          // note to note make a melody another one.
          expect(
            shapes.add([for (final s in m.steps) s - m.steps.first].join(' ')),
            isTrue,
            reason: '${m.id} sounds like another one',
          );
          expect(examMelodyById(m.id), same(m));
          expect(echoMelodyById(m.id), isNull);
        }
      }
      expect(examMelodyById('l1-up'), isNull);
    });
  });

  group('rhythms', () {
    test('get longer, then uneven', () {
      double seconds(ClapRhythm r) => r.onsetsMs.last / 1000;
      final [short, long, uneven] = [
        for (var level = 1; level <= examLevels; level++) examRhythms(level),
      ];
      expect(short.length, greaterThanOrEqualTo(12));
      expect(long.length, greaterThanOrEqualTo(20));
      expect(uneven.length, greaterThanOrEqualTo(12));
      for (final r in short) {
        expect(r.beats.length, inInclusiveRange(5, 7), reason: r.id);
        expect([3, 4], contains(r.beats.last), reason: r.id);
        expect(r.family, RhythmFamily.western);
      }
      for (final r in long) {
        expect(r.beats.length, inInclusiveRange(8, 10), reason: r.id);
        expect([6, 8], contains(r.beats.last), reason: r.id);
        expect(r.family, RhythmFamily.western);
      }
      expect(
        short.map(seconds).reduce(max),
        lessThan(long.map(seconds).reduce(min)),
        reason: 'the jury says that a longer one is coming',
      );
    });

    test('every uneven rhythm is two bars of five-eight, as the jury says', () {
      for (final r in examRhythms(3)) {
        expect(r.beats, containsAll(<double>[0, 5, 10]), reason: r.id);
        expect(r.beats.last, 10, reason: r.id);
        bool on(double at) => r.beats.contains(at);
        expect(
          (on(2) && on(7)) || (on(3) && on(8)),
          isTrue,
          reason: '${r.id}: both bars divided at the same place',
        );
        expect(r.family, RhythmFamily.turkish);
        expect(r.closing, isTrue);
      }
    });

    test('can be clapped, heard and told apart', () {
      final ids = <String>{}, sounds = <String>{};
      for (var level = 1; level <= examLevels; level++) {
        for (final r in examRhythms(level)) {
          final ms = r.onsetsMs;
          final gaps = [for (var i = 1; i < ms.length; i++) ms[i] - ms[i - 1]];
          // An eighth of the uneven ones, as in the clap exercise; the
          // longest is far from the silence that ends an answer.
          expect(gaps.reduce(min), greaterThanOrEqualTo(272), reason: r.id);
          expect(gaps.reduce(max), lessThanOrEqualTo(1125), reason: r.id);
          // One pulse from start to end is no rhythm to remember.
          expect(
            gaps.reduce(max) - gaps.reduce(min),
            greaterThan(100),
            reason: r.id,
          );
          for (var i = 2; i < gaps.length && level == 3; i++) {
            expect(
              gaps[i - 2] + gaps[i - 1] + gaps[i],
              greaterThan(3 * 280),
              reason: '${r.id}: three quick ones in a row',
            );
          }
          expect(ids.add(r.id), isTrue, reason: r.id);
          expect(sounds.add(ms.join(' ')), isTrue, reason: r.id);
        }
      }
    });
  });

  group('single notes', () {
    test('go from the middle of the voice outwards', () {
      for (final range in [
        (53, 69),
        (40, 53),
        (45, 64),
        (48, 79),
        (60, 84),
        (36, 84),
      ]) {
        final [near, wider, far] = [
          for (var level = 1; level <= examLevels; level++)
            examNotes(level, range),
        ];
        final all = [...near, ...wider, ...far];
        expect(all.toSet(), hasLength(all.length), reason: 'no key twice');
        expect(near.length, greaterThanOrEqualTo(3), reason: '$range');
        final middle = (max(40, range.$1 + 2) + min(84, range.$2 - 2)) / 2;
        double off(int n) => (n - middle).abs();
        expect(
          near.map(off).reduce(max),
          lessThanOrEqualTo(wider.map(off).reduce(min)),
        );
        expect(
          wider.map(off).reduce(max),
          lessThanOrEqualTo(far.map(off).reduce(min)),
        );
        for (final n in all) {
          expect(n, inInclusiveRange(range.$1, range.$2), reason: '$range');
          expect(off(n), lessThanOrEqualTo(8));
        }
      }
    });

    test('stay on the recorded piano for any measured range', () {
      for (var low = 20; low <= 100; low++) {
        for (final width in [0, 2, 9, 24]) {
          for (var level = 1; level <= examLevels; level++) {
            final notes = examNotes(level, (low, low + width));
            expect(notes, isNotEmpty, reason: '$low +$width');
            for (final n in notes) {
              expect(n, inInclusiveRange(examLowestKey, examHighestKey));
            }
          }
        }
      }
    });
  });
}
