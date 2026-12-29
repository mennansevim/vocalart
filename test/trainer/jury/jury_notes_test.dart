import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/lang.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';
import 'package:resonia/trainer/domain/music.dart';
import 'package:resonia/trainer/domain/trainers.dart';
import 'package:resonia/trainer/exam/jury/jury_marks.dart';
import 'package:resonia/trainer/exam/jury/jury_notes.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';
import 'package:resonia/trainer/koro/range_ladder.dart';

import 'jury_voice.dart';

const _mic = MeasurementSource.microphone;
const _sections = {
  'Tek ses': JurySection.singleTone,
  'Ezgi': JurySection.melody,
  'Ritim': JurySection.rhythm,
  'Eser': JurySection.piece,
  'Ses genişliği': JurySection.range,
};

/// Said differently on purpose: the app has its own names for the black keys
/// and no "place of the piano" setting, and "none" needs its own verb.
String _reworded(String words) => words
    .replaceAll(
      'Provada “Piyanonun yeri” ayarını da sesine göre seç.',
      'Sorular ses aralığına göre seçilir; uymuyorsa ses aralığını yeniden ölç.',
    )
    .replaceAll('Piyano bölümlerini', 'Piyano sorularını')
    .replaceAll(
      '“Piyanonun yeri” ayarını sesine göre değiştirip yeniden gir.',
      'Ses aralığını yeniden ölçüp bir daha gir.',
    )
    .replaceAll('Re♯', 'Mi♭')
    .replaceAll('Sol♯', 'La♭')
    .replaceAll('La♯', 'Si♭')
    .replaceAll('hiçbiri yerinde', 'hiçbiri yerinde değil');

SoundSpec _notes(List<num> keys, double stride) => SoundSpec([
  for (final (i, k) in keys.indexed) ToneEvent(i * stride, stride, [k.round()]),
]);
SoundSpec _beats(List<num> ms) => SoundSpec([
  for (final t in ms) ToneEvent(t / 1000, .1, const [60]),
]);

List<String> _all(JuryNotes n) => [
  ...n.opening,
  ...n.conduct,
  for (final c in n.cards.values) ...[
    c.summary,
    ...c.remarks,
    ...c.titles,
    ?c.practice,
    ?c.caution,
  ],
];

void _sound(JuryNotes notes) {
  for (final words in _all(notes)) {
    expect(
      words,
      isNot(matches(RegExp(r'null|NaN|Infinity|Instance of|undefined|\$|  '))),
    );
  }
}

void main() {
  tearDown(() => Lang.en = false);

  final cases =
      (jsonDecode(
                File(
                  'test/trainer/jury/yorum_beklenen.json',
                ).readAsStringSync(),
              )
              as List)
          .cast<Map<String, dynamic>>();

  for (final c in cases) {
    test('the notes say what the prototype says: ${c['ad']}', () async {
      final steps = <JuryStep>[];
      final readings = <int, JuryReading>{};
      final questions = (c['sorular'] as List).cast<Map<String, dynamic>>();
      final counts = <JurySection>[
        for (var i = 0; i < 3; i++) JurySection.singleTone,
        JurySection.melody,
        JurySection.rhythm,
        JurySection.rhythm,
        JurySection.piece,
        JurySection.piece,
      ];
      expect(questions, hasLength(counts.length));
      for (final (i, q) in questions.indexed) {
        final g = q['g'] as Map<String, dynamic>;
        final goal = (g['hedef'] as List? ?? []).cast<num>();
        final last = i == questions.length - 1;
        steps.add(switch (counts[i]) {
          _ when last => const JuryStep(
            JurySection.piece,
            turn: JuryTurn.singLower,
          ),
          JurySection.singleTone => JuryStep(
            JurySection.singleTone,
            sound: _notes(goal, 1.8),
            turn: JuryTurn.singNote,
          ),
          JurySection.melody => JuryStep(
            JurySection.melody,
            sound: _notes(goal, .7),
            turn: JuryTurn.singMelody,
          ),
          JurySection.rhythm => JuryStep(
            JurySection.rhythm,
            sound: _beats(goal),
            turn: JuryTurn.clap,
          ),
          _ => const JuryStep(JurySection.piece, turn: JuryTurn.singPiece),
        });
        final sound = q['ses'] as Map<String, dynamic>;
        readings[i] = await readJuryAnswer(
          JuryTask.of(steps[i])!,
          JuryHeard(drawSound(sound), sound['s']['hz'] as int, _mic),
        );
      }
      JuryNotes write() => juryNotes(
        JuryResult(steps, readings),
        notation: NoteNotation.solfege,
        repeats: c['tekrar'] as int,
        pieceCut: false,
      );
      final got = write();
      final want = c['y'] as Map<String, dynamic>;
      List<String> texts(Object? v) => [
        for (final s in v as List? ?? []) _reworded(s as String),
      ];
      expect(got.opening, texts(want['gorus']));
      expect(got.conduct, texts(want['tavir']));
      if (want['genel'] == null) {
        expect(got.overall, isNull);
      } else {
        expect(got.overall, closeTo(want['genel'] as num, 1e-6));
      }
      for (final card in (want['kartlar'] as List).cast<Map>()) {
        final note = got.cards[_sections[card['ad']]]!;
        expect(note.summary, card['ozet'], reason: '${card['ad']}');
        expect(note.remarks, texts(card['soz']), reason: '${card['ad']}');
        expect(note.practice, _reworded(card['calis'] as String));
        final percent = card['yuzde'] as num?;
        expect(
          note.percent,
          percent == null ? isNull : closeTo(percent, 1e-6),
          reason: '${card['ad']}',
        );
      }
      _sound(got);
      Lang.en = true;
      final english = write();
      _sound(english);
      for (final words in _all(english)) {
        expect(words, isNot(matches(RegExp('[ığşçöüİ]'))), reason: words);
      }
    });
  }

  final steps = [
    for (var i = 0; i < 3; i++)
      JuryStep(
        JurySection.singleTone,
        sound: _notes(const [60], 1),
        turn: JuryTurn.singNote,
      ),
    JuryStep(
      JurySection.melody,
      sound: _notes(const [60, 62, 64, 65, 67], .7),
      turn: JuryTurn.singMelody,
    ),
    for (var i = 0; i < 2; i++)
      JuryStep(
        JurySection.rhythm,
        sound: _beats(const [0, 500, 1000]),
        turn: JuryTurn.clap,
      ),
    const JuryStep(JurySection.piece, turn: JuryTurn.singPiece),
    const JuryStep(JurySection.piece, turn: JuryTurn.singLower),
    JuryStep(
      JurySection.range,
      sound: _notes(const [60], 1),
      turn: JuryTurn.singRange,
    ),
  ];
  double hz(num key) => 440 * pow(2, (key - 69) / 12).toDouble();

  /// Climbs with a voice from [low] to [high].
  RangeReading range(
    int low,
    int high, {
    double off = 0,
    MeasurementSource source = _mic,
  }) {
    var ladder = RangeLadder.start(60);
    while (!ladder.done) {
      final n = ladder.currentMidi;
      ladder = ladder.record(
        hz(n < low || n > high ? n + 3 : n + off),
        source: source,
      );
    }
    return RangeReading(ladder, source);
  }

  JuryNotes notes(
    Map<int, JuryReading> readings, {
    int unheard = 0,
    int repeats = 0,
    Map<int, int> replays = const {},
  }) => juryNotes(
    JuryResult(steps, readings),
    notation: NoteNotation.solfege,
    unheard: unheard,
    repeats: repeats,
    replays: replays,
  );

  JuryNote width(Map<int, JuryReading> readings) =>
      notes(readings).cards[JurySection.range]!;

  test('the vocal range is told, and never counted', () async {
    final before = notes({}), n = notes({8: range(48, 67)});
    final card = n.cards[JurySection.range]!;
    expect(card.measured, isTrue);
    expect(card.percent, isNull);
    expect(card.summary, 'Do3 – Sol4, 19 yarım ses');
    expect(card.remarks.first, contains('en kalın Do3, en ince Sol4'));
    expect(card.remarks.join(), isNot(contains('oktavdan')));
    expect(card.caution, contains('genel yüzdeye katılmaz'));
    expect(n.overall, before.overall);
    expect(JuryResult(steps, {8: range(48, 67)}).asked, 6);
    _sound(n);
    Lang.en = true;
    for (final words in _all(notes({8: range(48, 67)}))) {
      expect(words, isNot(matches(RegExp('[ığşçöüİ]'))), reason: words);
    }
  });

  test('a width needs two notes in their own octave, from a microphone', () {
    for (final reading in [range(60, 60), range(48, 72, off: -12)]) {
      final card = width({8: reading});
      expect(card.measured, isFalse);
      expect(card.remarks.single, contains('en az iki ses'));
    }
    final drawn = range(48, 67, source: MeasurementSource.synthetic);
    expect(width({8: drawn}).measured, isFalse);
  });
  for (final en in [false, true]) {
    test('nothing measured gives no percentage and no praise, en=$en', () {
      Lang.en = en;
      for (final n in [
        notes({}),
        notes({
          for (final (i, s) in steps.indexed)
            if (JuryTask.of(s) != null)
              i: const JuryMark.none(JuryMarkStatus.unheard, _mic),
        }, unheard: 6),
        notes({
          0: const JuryMark.none(JuryMarkStatus.unheard, _mic),
          4: const JuryMark.none(JuryMarkStatus.noisy, _mic),
          6: const JuryMark.none(JuryMarkStatus.tooShort, _mic),
        }),
      ]) {
        _sound(n);
        expect(n.overall, isNull);
        for (final card in n.cards.values) {
          expect(card.measured, isFalse);
          expect(card.percent, isNull);
          expect(card.practice, isNull);
          expect(card.remarks, hasLength(1));
        }
      }
    });
  }

  test('what did not come from the microphone is never assessed', () async {
    final n = notes({
      for (final (i, s) in steps.indexed)
        if (s.sound != null)
          i: const JuryMark(
            source: MeasurementSource.synthetic,
            right: 5,
            expected: 5,
          ),
    });
    expect(n.overall, isNull);
    expect(n.cards.values.where((c) => c.measured), isEmpty);
  });

  test('asked again is told, and changes no number', () async {
    final claps = await readJuryAnswer(
      JuryTask.of(steps[4])!,
      JuryHeard(Int16List.fromList(drawClaps(const [0, .5, 1])), 48000, _mic),
    );
    final once = notes({4: claps}), again = notes({4: claps}, replays: {4: 2});
    JuryNote rhythm(JuryNotes n) => n.cards[JurySection.rhythm]!;
    expect(rhythm(again).percent, rhythm(once).percent);
    expect(rhythm(again).remarks.join(), contains('2 kez yeniden çaldı'));
    expect(rhythm(once).remarks.join(), isNot(contains('yeniden çaldı')));
    expect(
      notes({4: claps}, unheard: 2).conduct.join(' '),
      contains('2 kez sesin duyulmadı'),
    );
    expect(
      notes({4: claps}, repeats: 1).conduct.join(' '),
      contains('1 kez tekrar istedin'),
    );
  });
}
