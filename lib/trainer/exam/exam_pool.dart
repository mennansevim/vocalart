import 'dart:math' as math;

import '../../domain/lang.dart';
import '../koro/clap_ladder.dart';
import '../koro/melody_echo_levels.dart';

/// The questions of the conservatory mock exam, by difficulty: the jury and
/// the stations both draw from here. Written for this app, no song and no
/// question of a real exam. Developer drafts waiting for an educator.
///
/// Kept apart from the practice ladders ([echoLevels], [clapLadder]): saved
/// levels count into those, so a new exam question must not move them.

/// How many degrees of difficulty every kind of question has: 1 is easy.
const examLevels = 3;

/// The lowest and highest key a question may use: what the recorded piano
/// has and a voice can sing.
const examLowestKey = 36, examHighestKey = 84;

/// [pool] question at random, one that was never asked while there is any.
/// After that one of the third that was asked longest ago. [asked] holds the
/// ids from the oldest to the newest.
T drawExamQuestion<T>(
  List<T> pool,
  String Function(T) idOf,
  List<String> asked,
  math.Random random,
) {
  final when = {for (final (i, id) in asked.indexed) id: i};
  final fresh = [
    for (final q in pool)
      if (!when.containsKey(idOf(q))) q,
  ];
  if (fresh.isNotEmpty) return fresh[random.nextInt(fresh.length)];
  final oldest = [...pool]
    ..sort((a, b) => when[idOf(a)]!.compareTo(when[idOf(b)]!));
  return oldest[random.nextInt((pool.length / 3).ceil())];
}

// ---- Single notes ----

String examNoteId(int midi) => 'exam-note-$midi';

/// The keys asked in [level] for a voice between [range]'s two notes: the
/// middle of the voice first, then further out. Never beyond an octave and a
/// third around the middle: a question is no test of how far a voice goes.
List<int> examNotes(int level, (int, int) range) {
  final (low, high) = range;
  final lo = math.max(40, low + 2), hi = math.min(examHighestKey, high - 2);
  final middle = (lo + hi) / 2;
  final reach = ((hi - lo) / 2).clamp(3.0, 8.0);
  double off(int n) => (n - middle).abs();
  final keys = [for (var n = examLowestKey; n <= examHighestKey; n++) n]
    ..sort((a, b) {
      final c = off(a).compareTo(off(b));
      return c != 0 ? c : a.compareTo(b);
    });
  final near = keys
      .take(math.max(2 * examLevels, keys.where((n) => off(n) <= reach).length))
      .toList();
  int at(int level) => near.length * level ~/ examLevels;
  return near.sublist(at(level - 1), at(level));
}

int drawExamNote(
  int level,
  (int, int) range,
  List<String> asked,
  math.Random random,
) => drawExamQuestion(examNotes(level, range), examNoteId, asked, random);

// ---- Melodies ----

/// Scale degrees, one digit a note: 1 is the tonic, 8 its octave, 0 the
/// leading note under it. In minor 6 and 7 are the natural ones.
///
/// Every melody ends at rest on 1, 3, 5 or 8, and no note comes twice in a
/// row: sung on, two equal notes are one. Levels grow in length, because the
/// jury says "a slightly longer one" and "the longest one", and in leaps:
/// 1. four notes, steps and thirds;
/// 2. six notes, leaps up to a fifth;
/// 3. eight notes, at least one leap of a fourth, at most an octave.
const _major = [
  '1231 1321 3213 3123 3121 1213 1013 3453 5431 5321 5435 1345 1235 1343 '
      '3431 5421 1243 3243 5653 3565 1323 2101 3201 5343 5313 1353 4321',
  '135431 135421 123543 154321 543231 534231 132435 354231 101321 123451 '
      '512345 512321 143231 143543 314321 565321 135653 123565 345121 '
      '156543 531201 564531 321543 351321 523431 876531 856531 587653 '
      '145321',
  '13585321 15432431 12351201 51234231 14325421 35124321 15654321 15342301 '
      '13514321 53143201 18756531 85645321 16543521 58756431 31546531 '
      '12345851 13254301 56512321 15132431 34586543 14253421 15876531 '
      '54316543 32145321 12365421 51324321',
];
const _minor = [
  '1231 1321 3213 1235 5431 5321 1345 1013 4321 1353 1243',
  '135431 154321 543231 123543 101321 512321 143231 565321 354231 135653 '
      '123451 321543 876531 531201',
  '13585321 15654321 51234231 15432431 85654321 14325431 35124321 15342301 '
      '53143201 13514321 15876531 51324321 32156543 16543201 12351321',
];
const _majorSteps = [-1, 0, 2, 4, 5, 7, 9, 11, 12];
const _minorSteps = [-1, 0, 2, 3, 5, 7, 8, 10, 12];

final List<List<EchoMelody>> _melodies = [
  for (var i = 0; i < examLevels; i++)
    List.unmodifiable([
      for (final (letter, table, steps) in [
        ('M', _major, _majorSteps),
        ('m', _minor, _minorSteps),
      ])
        for (final digits in table[i].split(' '))
          EchoMelody(
            'exam-$letter$digits',
            [for (final d in digits.split('')) steps[int.parse(d)]],
            'Sınav ezgisi',
            'Exam melody',
          ),
    ]),
];

/// The melodies of [level], 1 to [examLevels].
List<EchoMelody> examMelodies(int level) => _melodies[level - 1];

EchoMelody drawExamMelody(int level, List<String> asked, math.Random random) =>
    drawExamQuestion(examMelodies(level), (m) => m.id, asked, random);

/// A melody of the pool by its id; null when it is none of these.
EchoMelody? examMelodyById(String id) => [
  for (final level in _melodies)
    for (final m in level)
      if (m.id == id) m,
].firstOrNull;

// ---- Rhythms ----

/// Note values in even metre: q a quarter, e an eighth, d a dotted quarter.
/// Every rhythm ends with one more clap on the next bar's "one". Bars of
/// three and of four quarters.
/// 1. one bar of quarters and pairs of eighths, five to seven claps;
/// 2. two bars, eight to ten claps, also with dotted notes and offbeats.
const _even = [
  // Three quarters, then four.
  'eeqq qeeq qqee eeeeq qeeee eeqee '
      'eeqqq qeeqq qqeeq qqqee '
      'eeeeqq eeqeeq qeeeeq qeeqee eeqqee qqeeee',
  // Three quarters, then four.
  'eeqqeeqq qeeqeeqq eeqqqeeq qeeqqqee qqeeeeqq eeeeqqqee qeeeeeeqq '
      'qeeeeqqee qqeeqeeee deqeeeeq eeeeqdeq deeeqeeq qeeqdeq deqqeeq '
      'eqeqqeeq '
      'qeeqqdeqq deqqeeqqq eeqqqqqde qqdeqeeqq deqqdeqq dedeqeeqq '
      'qqqeedeqq qqeeqqdeq eqeqqdeqq deqqeqeqq',
];

/// Five-eight, the one uneven metre the jury's words name: the groups of two
/// bars in eighths, then the closing clap. Both bars are divided at the same
/// place (2+3 or 3+2), and never more than two eighths follow each other.
const _fiveEight = [
  '23 23', '221 221', '212 212', '113 113', '23 221', '221 23', '23 113', //
  '32 32', '311 311', '122 122', '32 311', '311 32', '32 122', '122 32',
];

const _quarterBpm = 80.0, _eighthBpm = 220.0;

/// Where the claps of notes as long as [values] fall, the closing one last.
List<double> _onsets(Iterable<double> values) {
  final out = [0.0];
  for (final v in values) {
    out.add(out.last + v);
  }
  return List.unmodifiable(out);
}

/// The rhythms of [level], 1 to [examLevels]; the last one is uneven.
List<ClapRhythm> examRhythms(int level) => level < examLevels
    ? [
        for (final notes in _even[level - 1].split(' '))
          ClapRhythm(
            'exam-$notes',
            tr('Düz ritim', 'Even rhythm'),
            RhythmFamily.western,
            _onsets([
              for (final n in notes.split(''))
                switch (n) {
                  'e' => .5,
                  'd' => 1.5,
                  _ => 1.0,
                },
            ]),
            _quarterBpm,
          ),
      ]
    : [
        for (final bars in _fiveEight)
          ClapRhythm(
            'exam-5-8-${bars.replaceAll(' ', '-')}',
            tr('Aksak ritim, 5/8', 'Uneven rhythm, 5/8'),
            RhythmFamily.turkish,
            _onsets([
              for (final n in bars.replaceAll(' ', '').split(''))
                double.parse(n),
            ]),
            _eighthBpm,
            barBeats: 5,
            closing: true,
          ),
      ];

ClapRhythm drawExamRhythm(int level, List<String> asked, math.Random random) =>
    drawExamQuestion(examRhythms(level), (r) => r.id, asked, random);
