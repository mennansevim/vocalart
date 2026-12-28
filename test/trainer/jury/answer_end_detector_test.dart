import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/exam/jury/jury_ear.dart';

/// Feeds [parts] (milliseconds at a level) every 20 ms; returns when the
/// answer ended, in milliseconds, or null.
int? _run(bool claps, List<(int, double)> parts) {
  final detector = AnswerEndDetector(claps: claps);
  var at = 0;
  for (final (ms, db) in parts) {
    for (final end = at + ms; at < end; at += 20) {
      if (detector.add(Duration(milliseconds: at), db)) return at;
    }
  }
  return null;
}

/// Whether an answer was heard by the time the learner ends the turn.
bool _heard(bool claps, List<(int, double)> parts) {
  final detector = AnswerEndDetector(claps: claps);
  var at = 0;
  for (final (ms, db) in parts) {
    for (final end = at + ms; at < end; at += 20) {
      detector.add(Duration(milliseconds: at), db);
    }
  }
  return detector.heardAnswer;
}

void main() {
  test('a missing level interval is not quiet and resets answer evidence', () {
    final detector = AnswerEndDetector(claps: false);
    for (var ms = 300; ms <= 2100; ms += 100) {
      expect(
        detector.add(Duration(milliseconds: ms), ms < 900 ? -60 : -30),
        isFalse,
      );
    }
    expect(detector.heardAnswer, isTrue);
    expect(detector.add(const Duration(milliseconds: 2200), -60), isFalse);
    expect(detector.add(const Duration(milliseconds: 4200), -60), isFalse);
    expect(detector.heardAnswer, isFalse);
  });

  test('clap candidates do not carry across separate level segments', () {
    final detector = AnswerEndDetector(claps: true);
    for (final base in [300, 1100, 1900]) {
      detector.add(Duration(milliseconds: base), -60);
      detector.add(Duration(milliseconds: base + 100), -25);
      detector.add(Duration(milliseconds: base + 200), -60);
    }
    for (var ms = 2200; ms <= 5000; ms += 100) {
      expect(detector.add(Duration(milliseconds: ms), -60), isFalse);
    }
    expect(detector.heardAnswer, isFalse);
  });

  test('stale level timestamps do not erase existing contiguous evidence', () {
    final detector = AnswerEndDetector(claps: false);
    for (var ms = 300; ms <= 2100; ms += 100) {
      detector.add(Duration(milliseconds: ms), ms < 900 ? -60 : -30);
    }
    expect(detector.heardAnswer, isTrue);
    expect(detector.add(const Duration(milliseconds: 300), -90), isFalse);
    expect(detector.heardAnswer, isTrue);
  });

  test('an answer counts though the learner ends the turn themselves', () {
    expect(_heard(false, [(800, -60), (1500, -30)]), isTrue);
    expect(
      _heard(true, [
        (800, -60),
        for (var i = 0; i < 4; i++) ...[(60, -20), (400, -60)],
      ]),
      isTrue,
    );
  });

  test('nothing, a knock or a real empty room is no answer', () {
    for (final claps in [false, true]) {
      expect(_heard(claps, const []), isFalse);
      expect(_heard(claps, [(100, -20)]), isFalse);
      expect(_heard(claps, [(5000, -60)]), isFalse);
      expect(_heard(claps, [(800, -60), (100, -20), (2000, -60)]), isFalse);
      for (final room in _emptyRoom) {
        expect(_heard(claps, room), isFalse);
      }
    }
  });

  test('silence alone never ends a turn', () {
    expect(_run(false, [(40000, -60)]), isNull);
    expect(_run(true, [(40000, -60)]), isNull);
  });

  test('singing, then quiet, ends it: on a loud phone and on a soft one', () {
    for (final shift in [0.0, -25.0, 20.0]) {
      final end = _run(false, [
        (800, -60 + shift),
        (1500, -30 + shift),
        (5000, -59 + shift),
      ]);
      expect(end, closeTo(2300 + 1800, 60), reason: '$shift');
    }
  });

  test('a breath between two notes does not end it', () {
    expect(
      _run(false, [
        (500, -60),
        (1000, -28),
        (900, -58),
        (1000, -28),
        (600, -60),
      ]),
      isNull,
    );
  });

  test('someone who sings from the first moment is still heard', () {
    expect(_run(false, [(2000, -28), (4000, -60)]), isNotNull);
  });

  test('a cough or a bump does not end a clapped answer', () {
    expect(_run(true, [(600, -60), (100, -20), (8000, -60)]), isNull);
  });

  test('claps with long gaps end only after a longer quiet', () {
    final claps = [
      (500, -60.0),
      for (var i = 0; i < 5; i++) ...[(60, -20.0), (900, -60.0)],
    ];
    expect(_run(true, claps), isNull);
    expect(_run(true, [...claps, (4000, -60)]), isNotNull);
  });

  test('a noisy room keeps the turn open', () {
    expect(
      _run(false, [for (var i = 0; i < 200; i++) (100, i.isEven ? -40 : -34)]),
      isNull,
    );
  });

  test('a dead start does not pass for the room', () {
    expect(
      _run(false, [(1000, -160), (500, -55), (1200, -25), (3000, -54)]),
      isNotNull,
    );
  });

  test('the noises of a real room are not an answer', () {
    // Nobody sang or clapped: levels every 100 ms from the simulator through
    // the Mac's microphone, 2026-12-25. Not a phone.
    for (final turn in _emptyRoom) {
      for (final claps in [false, true]) {
        expect(
          _run(claps, [...turn, (6000, -44)]),
          isNull,
          reason: 'claps: $claps',
        );
      }
    }
  });

  test('singing over those noises still ends the turn', () {
    final room = _emptyRoom.first;
    expect(
      _run(false, [...room.take(40), (1500, -22), ...room.skip(40)]),
      inInclusiveRange(40 * 103 + 1500 + 1780, 40 * 103 + 1500 + 3500),
    );
  });

  test('a note in that room ends the turn', () {
    final end = _run(false, [..._oneNote, (6000, -44)]);
    expect(end, isNotNull);
    expect(end, greaterThan(6400));
  });

  test('single claps far apart are not a clapped answer', () {
    expect(
      _run(true, [
        for (var i = 0; i < 6; i++) ...[(3000, -60), (60, -20)],
        (4000, -60),
      ]),
      isNull,
    );
  });
}

/// Levels as they were measured, without their minus signs.
List<(int, double)> _measured(String levels) => [
  for (final db in levels.trim().split(' ')) (103, -double.parse(db)),
];

final _emptyRoom = [
  _measured(
    '48 42 45 45 44 45 46 46 46 46 45 46 46 45 45 45 47 48 46 16 30 34 '
    '42 42 42 48 47 45 46 43 38 42 45 44 43 44 43 45 45 46 42 44 43 44 '
    '45 43 47 44 46 46 43 46 45 44 45 45 45 44 44 42 43 45 46 44 42 46 '
    '45 44 45 44 46 43 44 45 48 46 46 46 44 43 47 45 43 44 44 46 45 46 '
    '46 46 46 45 46 46 46 44 43 45 47 45 46 44 45 42 40 43 42 44 45 44 '
    '42 42 40 39 42 41 41 42 40 40 40 40 41 41 42 43 42 42 40 39 41 46 '
    '42 43 44 42 41 42 40 40 39 41 41 39 40 40 43 40 44 43 43 42 43 41 '
    '42 43 40 42 42 41 42 43 41 41 41 40 42 40 40 40 41 44 44 43 40 41 '
    '41 45 43 43 41 41 41 43 46 44 45 41 40 43 41 42 43 43 45 42 44 46 '
    '45 47 44 42 44 42 42 43 38 38 36 35 36 35 40 40 36 37 42 43 42 42 '
    '43 43 45 44 45 43 44 45 46 42 44 43 44 46 44 46 45 43 42 44 44 44 '
    '45 45 43 43 44 45 44 46 44 45 46 40 43 43 42 42 41 44 43 44 44 45 '
    '42 43 41 41 43 44 44 46 47 45 48 47 44 42 42 45 48 ',
  ),
  _measured(
    '46 29 27 35 39 44 45 48 48 48 47 51 48 46 46 49 47 45 47 46 50 46 '
    '48 46 48 45 46 45 45 47 46 44 47 47 46 47 40 35 41 43 44 32 32 36 '
    '41 43 43 44 43 42 42 42 43 43 43 44 44 43 44 43 44 45 44 43 44 44 '
    '43 43 43 44 44 ',
  ),
  _measured(
    '48 42 43 43 43 43 42 42 41 42 40 41 43 45 43 43 42 42 43 44 40 42 '
    '44 43 44 44 42 44 43 41 44 45 44 45 45 41 40 43 38 42 40 40 41 43 '
    '44 41 42 42 45 44 42 44 44 44 45 43 43 46 42 41 44 42 43 44 44 44 '
    '43 41 44 43 43 45 44 44 43 43 43 45 46 46 45 44 42 43 42 41 41 41 '
    '41 41 38 38 39 39 43 43 40 40 40 40 38 38 40 40 41 44 42 42 40 44 '
    '42 40 42 43 44 42 44 41 45 43 42 41 42 42 43 42 41 42 41 42 44 45 '
    '44 45 46 46 48 46 47 45 45 44 44 43 42 40 42 40 42 43 42 44 43 42 '
    '42 41 42 44 42 43 43 44 46 44 42 44 45 43 43 43 46 45 43 43 46 45 '
    '45 48 46 43 45 45 44 44 42 39 42 43 44 42 45 43 42 41 42 44 44 43 '
    '42 42 42 42 42 42 43 42 42 42 42 42 42 43 41 43 42 42 40 40 41 41 '
    '43 42 43 43 44 43 42 42 41 42 40 42 43 43 43 44 43 43 42 43 41 40 '
    '40 41 43 41 44 41 44 43 43 42 42 41 43 42 44 42 42 41 40 44 43 42 '
    '44 47 45 45 48 44 48 46 45 47 48 47 47 48 49 49 47 46 47 46 45 43 '
    '43 45 46 44 43 46 44 46 46 45 47 46 47 42 43 42 42 45 43 42 42 43 '
    '43 42 40 43 40 38 39 40 40 40 44 42 41 43 40 43 46 44 46 44 46 48 '
    '43 45 42 42 43 45 44 45 47 43 44 40 41 41 41 40 40 42 42 40 41 42 '
    '44 45 46 46 46 47 44 45 ',
  ),
  // The room around the note below, without the note.
  _measured(
    '49 43 43 43 41 41 42 42 43 45 42 41 43 42 47 44 47 47 46 46 45 46 '
    '42 42 44 46 46 44 42 42 44 37 41 43 43 42 39 39 41 39 39 38 39 41 '
    '37 38 40 39 36 40 39 38 41 45 46 48 45 44 43 39 38 38 37 36 35 32 '
    '31 30 35 33 37 38 42 40 39 39 39 38 40 37 38 37 37 38 42 41 36 40 '
    '42 41 43 42 41 41 41 44 44 43 42 42 43 44 44 43 39 41 34 25 29 33 '
    '39 41 44 47 44 42 45 45 45 46 46 44 44 42 41 39 39 39 39 40 39 41 '
    '42 42 40 39 42 45 45 39 39 43 43 42 41 39 40 40 40 40 ',
  ),
  _measured(
    '50 46 45 43 45 44 44 46 44 43 44 42 43 45 44 43 43 43 44 44 44 43 '
    '44 41 41 38 39 41 43 43 42 43 43 43 47 45 45 47 43 43 46 44 40 41 '
    '42 45 46 45 44 44 45 43 44 45 43 44 46 44 44 44 46 46 44 46 43 46 '
    '43 40 44 45 45 41 44 45 42 42 41 43 40 40 41 40 38 34 38 38 42 42 '
    '37 40 41 43 46 44 42 44 45 41 40 45 43 42 44 43 44 46 45 43 43 45 '
    '44 40 42 44 42 42 41 42 42 41 39 40 38 38 40 39 37 40 39 40 40 40 '
    '40 43 43 44 42 43 43 40 41 41 44 46 45 44 43 36 41 42 44 43 44 41 '
    '39 41 44 46 46 42 39 42 39 39 40 43 42 44 41 40 38 38 40 42 43 44 '
    '47 46 45 43 45 42 41 44 45 43 43 42 45 45 42 43 44 44 45 42 43 44 '
    '43 46 46 45 44 40 37 31 38 39 42 43 44 44 44 43 43 41 44 44 41 41 '
    '46 41 43 45 43 42 ',
  ),
];

/// The same microphone while one piano note of two seconds came from the
/// Mac's loudspeaker, 4.4 s into the turn.
final _oneNote = _measured(
  '49 43 43 43 41 41 42 42 43 45 42 41 43 42 47 44 47 47 46 46 45 46 '
  '42 42 44 46 46 44 42 42 44 37 41 43 43 42 39 39 41 39 39 38 39 40 '
  '33 30 30 30 30 29 29 30 29 32 33 34 34 34 34 34 33 33 35 35 34 34 '
  '35 36 36 37 34 35 36 38 38 38 40 40 42 43 38 38 36 42 42 43 41 37 '
  '38 40 39 36 40 39 38 41 45 46 48 45 44 43 39 38 38 37 36 35 32 31 '
  '30 35 33 37 38 42 40 39 39 39 38 40 37 38 37 37 38 42 41 36 40 42 '
  '41 43 42 41 41 41 44 44 43 42 42 43 44 44 43 39 41 34 25 29 33 39 '
  '41 44 47 44 42 45 45 45 46 46 44 44 42 41 39 39 39 39 40 39 41 42 '
  '42 40 39 42 45 45 39 39 43 43 42 41 39 40 40 40 40 ',
);
