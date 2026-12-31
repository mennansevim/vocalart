import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/audio/piano_notes.dart';
import 'package:resonia/trainer/audio/piano_sampler.dart';
import 'package:resonia/trainer/domain/music.dart';
import 'package:resonia/trainer/exam/exam_pool.dart';
import 'package:resonia/trainer/exam/jury/jury_lines.dart';
import 'package:resonia/trainer/exam/jury/jury_marks.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';
import 'package:resonia/trainer/koro/melody_echo_levels.dart';

/// The app's own recordings, read off the disk.
class _Files extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(await File(key).readAsBytes());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the jury writes exactly what its films speak', () {
    final source = File(
      'design-exports/juri-sinavi-2026-12-25/metin2.js',
    ).readAsStringSync();
    final approved = {
      for (final m in RegExp(
        r"^  '([APSY]\d\d\w?-[\w-]+)': '(.*)',$",
        multiLine: true,
      ).allMatches(source))
        m[1]!: m[2]!,
    };
    expect(approved, hasLength(54));
    // Only the first sentence of this film is left: the rest and P09 were
    // about the five-note exercise.
    expect(
      approved['P08-ses-alistirmasi'],
      '${JuryLine.p08.wordsTr} Beş ses çıkıp ineceğiz, benden sonra tekrarla.',
    );
    approved['P08-ses-alistirmasi'] = JuryLine.p08.wordsTr;
    for (final line in JuryLine.values) {
      expect(line.wordsTr, approved[line.clip], reason: line.clip);
    }
    expect(
      approved.keys.where((k) => !k.startsWith('Y')).toSet().difference({
        for (final l in JuryLine.values) l.clip,
      }),
      {'P09-yarim-ses', 'P11-iki-ses', 'P12-uc-ses', 'P13-dort-ses'},
    );
  });

  test('every line has its film, and no film is left over', () {
    final films = {
      for (final f in Directory('assets/jury').listSync())
        f.uri.pathSegments.last,
    };
    expect(films, {
      for (final l in JuryLine.values) '${l.clip}.mp4',
      for (final k in ['A', 'P']) ...['$k.jpg', '$k-dinliyor.mp4'],
      'P-caliyor-kisa.mp4',
      'P-caliyor-orta.mp4',
      'kapi.mp4',
      'kapi.jpg',
    });
    expect(JuryLine.y07.speaker, Juror.pianist);
    expect(JuryLine.a01b.speaker, Juror.greeter);
    // Her voice, while he nods: only then the two are not the same.
    for (final l in JuryLine.values) {
      final beside = l.clip.startsWith('S');
      expect(l.seen, beside ? Juror.pianist : l.speaker, reason: l.clip);
      if (beside) expect(l.speaker, Juror.greeter);
    }
  });

  test('the order, and where the microphone may open', () {
    final steps = buildJurySteps((53, 69), Random(1));
    expect(
      {for (final s in steps) s.section}.toList(),
      [
        JurySection.greeting,
        JurySection.singleTone,
        JurySection.range,
        JurySection.melody,
        JurySection.rhythm,
        JurySection.piece,
        JurySection.closing,
      ],
      reason: 'two, three and four notes wait for recordings',
    );
    for (final s in steps) {
      final turn = s.turn;
      expect(
        turn?.measured ?? false,
        s.sound != null || (turn?.ownPiece ?? false),
        reason: '${s.section}: only answers to the piano and the piece',
      );
      expect(
        turn?.opensMic ?? false,
        turn != null && turn != JuryTurn.getReady,
        reason: '$turn: on whenever something is said or sung',
      );
      if (turn?.spoken ?? false) expect(JuryTask.of(s), isNull);
    }
    final said = {
      for (final s in steps) ...[...s.lines, ...?s.linesIfCut],
      // Said in between, when the answer calls for it.
      ...JuryLine.praises,
      JuryLine.p04,
      JuryLine.y07,
      JuryLine.y14,
      JuryLine.y15,
    };
    expect(said, JuryLine.values.toSet(), reason: 'every line has its place');
  });

  test('what is announced is what comes', () {
    // The first film promises notes from the piano, a melody and rhythms, and
    // the piece at the end. The vocal range is notes from the piano as well,
    // so it may only stand between the single notes and the melody.
    expect(
      JuryLine.a02.wordsTr,
      contains('Önce piyanodan sesler duyacaksın, ardından bir ezgi ve ritim'),
    );
    expect(JuryLine.a03.wordsTr, startsWith('Son olarak'));
    final steps = buildJurySteps((53, 69), Random(1));
    final range = steps.indexWhere((s) => s.section == JurySection.range);
    expect(steps[range - 1].turn, JuryTurn.singNote);
    expect(steps[range + 1].turn, JuryTurn.singMelody);
    // How it is measured is told in full before its first note.
    expect(steps[range].lines, [
      JuryLine.p08,
      JuryLine.p14,
      JuryLine.p15,
      JuryLine.p16,
    ]);
    // "The listening part is over" is said when it is.
    final piece = steps.indexWhere((s) => s.lines.contains(JuryLine.a06));
    expect(steps[piece - 1].turn, JuryTurn.clap);
  });

  test('the lower start and the thanks follow the piece, never without it', () {
    final steps = buildJurySteps((53, 69), Random(1));
    final piece = steps.indexWhere((s) => s.turn == JuryTurn.singPiece);
    final after = steps.sublist(piece + 1, piece + 4);
    expect(after.first.lines, [JuryLine.a09]);
    expect(after.first.linesIfCut, [JuryLine.a08]);
    expect(after[1].lines, [JuryLine.p10]);
    expect(after[1].turn, JuryTurn.singLower);
    expect(after.last.lines, [JuryLine.s07]);
    expect(after.last.turn, isNull);
    for (final (i, s) in steps.indexed) {
      expect(s.afterPiece, i > piece && i <= piece + 3, reason: '$i');
    }
    expect(
      steps.sublist(piece + 4).single.section,
      JurySection.closing,
      reason: 'the song comes last',
    );
    // As the summary lists them.
    expect(
      [
        for (final s in JurySection.asked)
          if (s != JurySection.chords) s,
      ],
      {
        for (final s in steps)
          if (JurySection.asked.contains(s.section)) s.section,
      }.toList(),
    );
  });

  test('melody and rhythm come in three levels, each longer', () {
    for (var seed = 0; seed < 60; seed++) {
      final steps = buildJurySteps((53, 69), Random(seed));
      for (final section in [JurySection.melody, JurySection.rhythm]) {
        final asked = [
          for (final s in steps)
            if (s.section == section) s,
        ];
        expect([for (final s in asked) s.level], [1, 2, 3]);
        final sizes = [for (final s in asked) s.sound!.events.length];
        if (section == JurySection.melody) {
          expect(sizes, [4, 6, 8]);
        } else {
          expect(sizes[0], inInclusiveRange(5, 7));
          expect(sizes[1], inInclusiveRange(8, 10));
        }
      }
      for (final s in steps) {
        if (s.level == null) continue;
        expect(s.count, isNull, reason: 'one number at a time');
      }
    }
    final [first, second, third] = [
      for (final s in buildJurySteps((53, 69), Random(1)))
        if (s.section == JurySection.melody) s.lines,
    ];
    expect(first, [JuryLine.a05, JuryLine.p05]);
    expect(second, [JuryLine.s08]);
    expect(third, [JuryLine.s09]);
  });

  List<JuryStep> questionsOf(int seed, {List<String> asked = const []}) => [
    for (final s in buildJurySteps((53, 69), Random(seed), asked: asked))
      if (s.questionId != null) s,
  ];

  test('every question comes from the pool of its own difficulty', () {
    for (var seed = 0; seed < 60; seed++) {
      final questions = questionsOf(seed);
      expect(
        [for (final s in questions) s.section],
        [
          for (final section in [
            JurySection.singleTone,
            JurySection.melody,
            JurySection.rhythm,
          ])
            for (var i = 0; i < examLevels; i++) section,
        ],
      );
      for (final (i, s) in questions.indexed) {
        final level = i % examLevels + 1, events = s.sound!.events;
        final notes = [for (final e in events) e.midiNotes.single];
        switch (s.section) {
          case JurySection.singleTone:
            expect(examNotes(level, (53, 69)), contains(notes.single));
            expect(s.questionId, examNoteId(notes.single));
          case JurySection.melody:
            final m = examMelodies(
              level,
            ).singleWhere((m) => m.id == s.questionId);
            expect(
              [for (final n in notes) n - notes.first],
              [for (final n in m.steps) n - m.steps.first],
            );
          default:
            final r = examRhythms(
              level,
            ).singleWhere((r) => r.id == s.questionId);
            expect(
              [for (final e in events) e.startSeconds],
              [for (final b in r.beats) closeTo(b * 60 / r.bpm, 1e-9)],
            );
        }
      }
    }
  });

  test('sitting after sitting asks other questions', () {
    final asked = <String>[];
    // As many as the smallest pool of a melody or rhythm has questions.
    final sittings = [
      for (var i = 1; i <= examLevels; i++) ...[
        examMelodies(i).length,
        examRhythms(i).length,
      ],
    ].reduce(min);
    expect(sittings, greaterThan(10));
    var before = <String>{};
    for (var seed = 0; seed < sittings; seed++) {
      final now = questionsOf(seed, asked: asked);
      for (final s in now) {
        final id = s.questionId!;
        // A voice has only so many notes.
        expect(
          s.section == JurySection.singleTone ? before : asked,
          isNot(contains(id)),
          reason: 'sitting $seed',
        );
      }
      before = {for (final s in now) s.questionId!};
      expect(before, hasLength(now.length));
      asked
        ..removeWhere(before.contains)
        ..addAll(before);
    }
  });

  test('a question keeps its name in another octave', () {
    for (final s in questionsOf(3)) {
      expect(s.moved(-12).questionId, s.questionId);
      expect(s.moved(-12).level, s.level);
    }
  });

  test('every question sits in the voice and sounds from recordings', () async {
    final sampler = PianoSampler(PianoNoteBank(bundle: _Files()));
    final ranges = [
      echoRange(null, null),
      for (final p in VoicePart.values) (p.low, p.high),
      // The narrowest a range test keeps, from a very low to a very high one.
      for (var low = 33; low <= 79; low += 2) (low, low + 9),
      (36, 84),
    ];
    final asked = <int>{};
    for (final (low, high) in ranges) {
      for (var seed = 0; seed < 12; seed++) {
        for (final s in buildJurySteps((low, high), Random(seed))) {
          for (final e in s.sound?.events ?? const []) {
            final note = e.midiNotes.single as int;
            asked.add(note);
            if (high - low >= 13 && low >= 40 && high <= 84) {
              expect(
                note,
                inInclusiveRange(low, high),
                reason: '$low–$high ${s.section}',
              );
            }
          }
          expect(s.sound?.durationSeconds ?? 0, lessThan(10));
        }
      }
    }
    for (final note in asked) {
      expect(await sampler.sourceFor(note), isNotNull, reason: '$note');
    }
    for (final s in buildJurySteps((53, 69), Random(3))) {
      if (s.sound case final sound?) {
        expect(await sampler.render(sound, evenLevels: true), isNotNull);
      }
    }
  });

  test('a range below the piano still gets an exam', () {
    for (final range in [(28, 30), (28, 96), (93, 96)]) {
      final asked = buildJurySteps(range, Random(1))
          .firstWhere((s) => s.turn == JuryTurn.singRange)
          .sound!
          .events
          .single
          .midiNotes
          .single;
      expect(juryRangeNotes, contains(asked), reason: '$range');
    }
  });
}
