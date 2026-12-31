import 'dart:math' as math;

import '../../../domain/lang.dart';
import '../../domain/trainers.dart';
import '../../koro/clap_ladder.dart' show ClapRhythm;
import '../../koro/melody_echo_levels.dart';
import '../../koro/range_ladder.dart' show rangeLadderNotes;
import '../exam_pool.dart';
import 'jury_lines.dart';

/// The parts of the sitting, in order.
enum JurySection {
  greeting,
  singleTone,

  /// Two, three and four notes together. Waits for the user's own piano
  /// recordings: never asked, named at the door and in the summary.
  chords,
  range,
  melody,
  rhythm,
  piece,
  closing;

  String get title => switch (this) {
    greeting => tr('Karşılama', 'Welcome'),
    singleTone => tr('Tek ses', 'Single note'),
    chords => tr('İki, üç ve dört ses', 'Two, three and four notes'),
    melody => tr('Ezgi', 'Melody'),
    rhythm => tr('Ritim', 'Rhythm'),
    range => tr('Ses genişliği', 'Vocal range'),
    piece => tr('Eser', 'Piece'),
    closing => tr('Kapanış', 'Closing'),
  };

  /// The parts the summary lists.
  static const asked = [singleTone, chords, range, melody, rhythm, piece];
}

/// What the learner does when it is their turn.
enum JuryTurn {
  sayName,
  getReady,
  singNote,
  singMelody,
  clap,
  sayPiece,
  singPiece,
  singRange,
  singLower;

  bool get claps => this == clap;

  /// The learner's own piece: its notes are unknown and a pause in it is not
  /// its end.
  bool get ownPiece => this == singPiece || this == singLower;

  /// What the microphone hears of it is kept until it has been measured.
  bool get measured => switch (this) {
    singNote || singMelody || clap || singRange => true,
    _ => ownPiece,
  };

  /// A name is said. The microphone only follows how loud it is, to notice
  /// that it was said; the words are not measured and go when it closes.
  bool get spoken => this == sayName || this == sayPiece;

  /// The microphone is on whenever the learner has something to say or sing.
  bool get opensMic => measured || spoken;

  /// With an open microphone and no sound at all for this long, the jury
  /// asks again instead of waiting on. A piece takes longer to begin. At the
  /// end of a voice silence is an answer too.
  Duration get silence => ownPiece
      ? const Duration(seconds: 20)
      : this == singRange
      ? const Duration(seconds: 5)
      : const Duration(seconds: 12);

  /// The exam goes on by itself after this long. A name is not worth waiting
  /// for, and the jury may stop a long piece; everything else waits for a tap.
  Duration? get limit => switch (this) {
    sayName => const Duration(seconds: 8),
    sayPiece => const Duration(seconds: 12),
    singPiece => const Duration(seconds: 90),
    _ => null,
  };

  /// Questions from the piano can be asked for once more.
  bool get repeatable => switch (this) {
    singNote || singMelody || clap => true,
    _ => false,
  };
}

/// One step: the jury speaks, the piano may play, the learner may answer.
class JuryStep {
  const JuryStep(
    this.section, {
    this.lines = const [],
    this.linesIfCut,
    this.sound,
    this.turn,
    this.count,
    this.level,
    this.questionId,
    this.afterPiece = false,
  });
  final JurySection section;
  final List<JuryLine> lines;

  /// Said instead of [lines] when the turn before ran out of time.
  final List<JuryLine>? linesIfCut;
  final SoundSpec? sound;
  final JuryTurn? turn;

  /// Which one of how many in its section.
  final (int, int)? count;

  /// How hard it is, from 1 to [levels]; null where the step says its [count]
  /// or nothing gets harder.
  final int? level;
  static const levels = examLevels;

  /// Which question of the pool is asked here, so that later sittings ask
  /// other ones. It stays the same in another octave.
  final String? questionId;

  /// Left out when the piece just asked for was not heard: there is nothing
  /// to thank for, and no start to sing again.
  final bool afterPiece;

  /// The next note of the vocal range. The words were said before the first.
  JuryStep asking(int midi, {List<JuryLine> lines = const []}) =>
      JuryStep(section, lines: lines, sound: juryRangeSpec(midi), turn: turn);

  /// The same question [semitones] higher. Claps have no place of their own.
  JuryStep moved(int semitones) {
    final sound = this.sound;
    if (sound == null || turn == null || turn!.claps) return this;
    return JuryStep(
      section,
      lines: lines,
      linesIfCut: linesIfCut,
      sound: SoundSpec([
        for (final e in sound.events)
          ToneEvent(e.startSeconds, e.durationSeconds, [
            for (final n in e.midiNotes) n + semitones,
          ]),
      ]),
      turn: turn,
      count: count,
      level: level,
      questionId: questionId,
      afterPiece: afterPiece,
    );
  }
}

/// Seconds a sung note takes in the melody, and one of the vocal range.
const _melodyNote = 0.7, _rangeNote = 1.2;

/// Joined notes: each sounds almost up to the next.
SoundSpec _legato(List<int> notes, double stride, {double last = 1.2}) =>
    SoundSpec([
      for (final (i, n) in notes.indexed)
        ToneEvent(i * stride, i == notes.length - 1 ? last : stride * 0.96, [
          n,
        ]),
    ]);

/// [rhythm] on one piano key, at its own tempo.
SoundSpec juryRhythmSpec(ClapRhythm rhythm, int midi) {
  final beat = 60 / rhythm.bpm;
  final onsets = [for (final b in rhythm.beats) b * beat];
  return SoundSpec([
    for (final (i, at) in onsets.indexed)
      ToneEvent(
        at,
        i + 1 < onsets.length ? math.min(0.4, (onsets[i + 1] - at) * 0.9) : 0.6,
        [midi],
      ),
  ]);
}

/// The lowest and highest key a question may move to.
const juryLowestKey = examLowestKey, juryHighestKey = examHighestKey;

/// The white keys the vocal range is measured on. The ladder itself goes on.
final juryRangeNotes = [
  for (final n in rangeLadderNotes)
    if (n >= juryLowestKey && n <= juryHighestKey) n,
];

/// Where the ladder of the vocal range begins: the white key at or under
/// [midi].
int juryRangeStart(int midi) => juryRangeNotes.lastWhere(
  (n) => n <= midi,
  orElse: () => juryRangeNotes.first,
);

/// One note of the vocal range.
SoundSpec juryRangeSpec(int midi) => _legato([midi], 0, last: _rangeNote);

/// The whole sitting for a voice between [range]'s two notes. The questions
/// are drawn from the pool anew each time, one from each degree of
/// difficulty; what kind is asked stays the same. The ones in [asked], from
/// the oldest to the newest, wait until the others were asked. All of it is a
/// developer draft waiting for an educator.
List<JuryStep> buildJurySteps(
  (int, int) range,
  math.Random random, {
  List<String> asked = const [],
}) {
  final (low, high) = range;
  List<int> place(List<int> steps) => placeMelody(
    EchoMelody('jury', steps, '', ''),
    low,
    high,
    shift: random.nextInt(5) - 2,
  );
  final levels = [for (var i = 1; i <= examLevels; i++) i];
  final singles = [
    for (final level in levels) drawExamNote(level, range, asked, random),
  ];
  final melodies = [
    for (final level in levels) drawExamMelody(level, asked, random),
  ];
  final rhythms = [
    for (final level in levels) drawExamRhythm(level, asked, random),
  ];
  final first = juryRangeStart(place([0]).single);
  final tap = place([0]).single;
  return [
    const JuryStep(
      JurySection.greeting,
      lines: [JuryLine.a01, JuryLine.a01b],
      turn: JuryTurn.sayName,
    ),
    const JuryStep(
      JurySection.greeting,
      lines: [JuryLine.a02, JuryLine.a03, JuryLine.a04],
      turn: JuryTurn.getReady,
    ),
    for (final (i, note) in singles.indexed)
      JuryStep(
        JurySection.singleTone,
        lines: [
          const [JuryLine.p01, JuryLine.p02, JuryLine.p03][i],
        ],
        sound: _legato([note], 0, last: 1.9),
        turn: JuryTurn.singNote,
        count: (i + 1, singles.length),
        questionId: examNoteId(note),
      ),
    // Straight after the single notes (user decision, 2026-12-31): the jury
    // announces notes from the piano, then melody and rhythm, then the piece,
    // and these are notes from the piano too.
    // Note by note as in the range test, first up, then down. Which note
    // comes next depends on the answers: the controller asks them.
    JuryStep(
      JurySection.range,
      lines: const [JuryLine.p08, JuryLine.p14, JuryLine.p15, JuryLine.p16],
      sound: juryRangeSpec(first),
      turn: JuryTurn.singRange,
    ),
    for (final (i, melody) in melodies.indexed)
      JuryStep(
        JurySection.melody,
        lines: switch (i) {
          0 => const [JuryLine.a05, JuryLine.p05],
          1 => const [JuryLine.s08],
          _ => const [JuryLine.s09],
        },
        sound: _legato(place(melody.steps), _melodyNote),
        turn: JuryTurn.singMelody,
        level: i + 1,
        questionId: melody.id,
      ),
    for (final (i, rhythm) in rhythms.indexed)
      JuryStep(
        JurySection.rhythm,
        lines: switch (i) {
          0 => const [JuryLine.p06],
          1 => const [JuryLine.s08],
          _ => const [JuryLine.p07],
        },
        sound: juryRhythmSpec(rhythm, tap),
        turn: JuryTurn.clap,
        level: i + 1,
        questionId: rhythm.id,
      ),
    // The song comes last (user decision, 2026-12-29): the first words of the
    // jury promise it so, and nothing is asked of the voice after it.
    const JuryStep(
      JurySection.piece,
      lines: [JuryLine.a06],
      turn: JuryTurn.sayPiece,
    ),
    const JuryStep(
      JurySection.piece,
      lines: [JuryLine.a07],
      turn: JuryTurn.singPiece,
    ),
    // Its own step: coming back from a call here must not ask for the piece
    // a second time.
    const JuryStep(
      JurySection.piece,
      lines: [JuryLine.a09],
      linesIfCut: [JuryLine.a08],
      afterPiece: true,
    ),
    // Right after the piece it belongs to (user decision, 2026-12-29).
    const JuryStep(
      JurySection.piece,
      lines: [JuryLine.p10],
      turn: JuryTurn.singLower,
      afterPiece: true,
    ),
    // Nobody who has sung for the jury goes on without a word of thanks.
    const JuryStep(JurySection.piece, lines: [JuryLine.s07], afterPiece: true),
    const JuryStep(JurySection.closing, lines: [JuryLine.a10]),
  ];
}
