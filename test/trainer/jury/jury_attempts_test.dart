import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/exam/jury/jury_attempts.dart';
import 'package:resonia/trainer/exam/jury/jury_measure.dart';

/// One reading of the pitch every 10 ms.
List<PitchPoint> _track(double Function(double time) key, double seconds) => [
  for (var t = 0.0; t < seconds; t += .01) PitchPoint(t, -20, key(t)),
];

void main() {
  group('which part is the answer', () {
    test('all of it, when nothing parts it', () {
      expect(answerWithin([.1, .1, .1], 4), (0, 4));
      // One too many without a pause is one too many.
      expect(answerWithin([.1, .1, .1, .1], 4), (0, 5));
      // A pause in the middle of one answer is part of it.
      expect(answerWithin([.1, 1.5, .1], 4), (0, 4));
    });

    test('twice: the last one', () {
      expect(answerWithin([.1, .1, .1, 1, .1, .1, .1], 4), (4, 8));
    });

    test('a start that was given up is left out', () {
      expect(answerWithin([.1, 1, .1, .1, .1], 4), (2, 6));
    });

    test('a start after the whole one does not take its place', () {
      expect(answerWithin([.1, .1, .1, 1, .1], 4), (0, 4));
    });

    test('with a breath in the middle of each go', () {
      expect(answerWithin([.1, .8, .1, .85, .1, .8, .1], 4), (4, 8));
      // Five notes were sung, and the longest pause is inside of four.
      expect(answerWithin([.5, .1, .9, .1], 4), (0, 5));
    });
  });

  test('singing rests on its notes, talking does not', () {
    // Four notes, each half a second long.
    final sung = _track((t) => 60 + (t ~/ .5) * 2, 2);
    expect(spoken(sung), isFalse);
    // Up and down half an octave twice a second.
    final talked = _track((t) {
      final u = (t * 2) % 1;
      return 55 + 6 * (u < .5 ? 2 * u : 2 - 2 * u);
    }, 2);
    expect(spoken(talked), isTrue);
  });
}
