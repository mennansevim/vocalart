import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/content/rhythm_patterns.dart';
import 'package:resonia/trainer/audio/piano_notes.dart';
import 'package:resonia/trainer/audio/piano_sampler.dart';
import 'package:resonia/trainer/domain/music.dart';
import 'package:resonia/trainer/exam/jury/jury_lines.dart';
import 'package:resonia/trainer/exam/jury/jury_marks.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';
import 'package:resonia/trainer/koro/aksak_patterns.dart';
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
        r"^  '([APY]\d\d\w?-[\w-]+)': '(.*)',$",
        multiLine: true,
      ).allMatches(source))
        m[1]!: m[2]!,
    };
    expect(approved, hasLength(42));
    // "hadi" was cut out of this one film.
    expect(
      approved['P09-yarim-ses'],
      '${JuryLine.p09.wordsTr.replaceAll('.', '')}, hadi!',
    );
    approved['P09-yarim-ses'] = JuryLine.p09.wordsTr;
    for (final line in JuryLine.values) {
      expect(line.wordsTr, approved[line.clip], reason: line.clip);
    }
    expect(
      approved.keys.where((k) => !k.startsWith('Y')).toSet().difference({
        for (final l in JuryLine.values) l.clip,
      }),
      {'P11-iki-ses', 'P12-uc-ses', 'P13-dort-ses'},
    );
  });

  test('every line has its film, and no film is left over', () {
    final films = {
      for (final f in Directory('assets/jury').listSync())
        f.uri.pathSegments.last,
    };
    expect(films, {
      for (final l in JuryLine.values) '${l.clip}.mp4',
      for (final k in ['A', 'P']) ...[
        '$k.jpg',
        '$k-dinliyor.mp4',
        '$k-onay.mp4',
      ],
      'P-caliyor-kisa.mp4',
      'P-caliyor-orta.mp4',
      'kapi.mp4',
      'kapi.jpg',
    });
    expect(JuryLine.y07.speaker, Juror.pianist);
    expect(JuryLine.a01b.speaker, Juror.greeter);
  });

  test('the order, and where the microphone may open', () {
    final steps = buildJurySteps((53, 69), Random(1));
    expect(
      {for (final s in steps) s.section}.toList(),
      [
        JurySection.greeting,
        JurySection.singleTone,
        JurySection.melody,
        JurySection.rhythm,
        JurySection.piece,
        JurySection.range,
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
      JuryLine.p04,
      JuryLine.y07,
      JuryLine.y14,
      JuryLine.y15,
    };
    expect(said, JuryLine.values.toSet(), reason: 'every line has its place');
  });

  test('the lower start comes right after the piece, never without it', () {
    final steps = buildJurySteps((53, 69), Random(1));
    final piece = steps.indexWhere((s) => s.turn == JuryTurn.singPiece);
    final after = steps.sublist(piece + 1, piece + 3);
    expect(after.first.lines, [JuryLine.a09]);
    expect(after.first.linesIfCut, [JuryLine.a08]);
    expect(after.last.lines, [JuryLine.p10]);
    expect(after.last.turn, JuryTurn.singLower);
    for (final (i, s) in steps.indexed) {
      expect(s.afterPiece, i == piece + 1 || i == piece + 2, reason: '$i');
    }
    expect(steps[piece + 3].section, JurySection.range);
  });

  List<JuryStep> clapsOf(int seed, {Set<String> before = const {}}) => [
    for (final s in buildJurySteps((53, 69), Random(seed), askedBefore: before))
      if (s.turn == JuryTurn.clap) s,
  ];

  test('the rhythms change and keep their own time', () {
    final pools = [juryStraightRhythms, draftFiveEightPatterns];
    final asked = [<String>{}, <String>{}];
    for (var seed = 0; seed < 60; seed++) {
      for (final (i, step) in clapsOf(seed).indexed) {
        asked[i].add(step.rhythmId!);
        final p = pools[i]
            .singleWhere((p) => p.exercise.exercise.id == step.rhythmId)
            .exercise
            .protocol;
        expect(
          [for (final e in step.sound!.events) e.startSeconds],
          [
            for (final b in p.rhythmOnsetsBeats)
              closeTo(b * 60 / p.tempoBpm, 1e-9),
          ],
        );
      }
    }
    for (final (i, pool) in pools.indexed) {
      expect(pool.length, greaterThan(3));
      expect(asked[i], {for (final p in pool) p.exercise.exercise.id});
    }
  });

  test('the next sitting asks other rhythms', () {
    for (var seed = 0; seed < 60; seed++) {
      final before = {for (final s in clapsOf(seed)) s.rhythmId!};
      for (final s in clapsOf(seed + 1, before: before)) {
        expect(before, isNot(contains(s.rhythmId)));
      }
    }
  });

  test('every uneven rhythm is two bars of five-eight, as the jury says', () {
    for (final p in draftFiveEightPatterns) {
      final eighths = p.exercise.protocol.rhythmOnsetsBeats;
      expect(eighths, containsAll(<double>[0, 5, 10]), reason: p.title);
      expect(eighths.last, 10);
      final first = [
        for (final e in eighths)
          if (e < 5) e,
      ];
      expect([
        for (final e in eighths)
          if (e >= 5 && e < 10) e - 5,
      ], first);
      expect(p.review, ContentReviewStatus.draftAwaitingEducator);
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
}
