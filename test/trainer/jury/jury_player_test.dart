import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/exam/jury/jury_lines.dart';
import 'package:resonia/trainer/exam/jury/jury_player.dart';
import 'package:resonia/trainer/exam/jury/jury_room.dart';

/// A film that runs on the test's clock and keeps its own diary.
class _Clip implements FilmClip {
  _Clip(this.tester, this.name, this.length, this.log, {this.broken = false});
  final WidgetTester tester;
  final String name;
  final Duration length;
  final List<String> log;
  final bool broken;
  bool playing = false, gone = false;
  Duration _at = Duration.zero;
  DateTime? _since;
  var _ended = Completer<void>();
  Timer? _timer;

  DateTime get _now => tester.binding.clock.now();
  Duration get at => playing ? _at + _now.difference(_since!) : _at;

  @override
  Future<void> load() async {
    log.add('load $name');
    if (broken) throw StateError(name);
  }

  @override
  Future<void> play() async {
    if (gone) throw StateError('$name was let go');
    if (playing) return;
    log.add('play $name');
    playing = true;
    _since = _now;
    if (!name.endsWith('-dinliyor')) {
      _timer = Timer(length - _at, () {
        pause();
        if (!_ended.isCompleted) _ended.complete();
      });
    }
  }

  @override
  Future<void> pause() async {
    if (!playing) return;
    _at = at;
    playing = false;
    _timer?.cancel();
    log.add('pause $name ${_at.inMilliseconds ~/ 100 / 10}');
  }

  @override
  Future<void> rewind() async {
    _at = Duration.zero;
    _since = _now;
    if (_ended.isCompleted) _ended = Completer<void>();
  }

  @override
  Future<Duration> position() async => at;
  @override
  Future<void> get ended => _ended.future;
  @override
  Widget view() => Text(name, textDirection: TextDirection.ltr);
  @override
  Future<void> dispose() async {
    _timer?.cancel();
    playing = false;
    gone = true;
    log.add('gone $name');
  }
}

void main() {
  final log = <String>[];
  final clips = <_Clip>[];
  late JuryPlayer player;

  JuryPlayer make(
    WidgetTester tester, {
    bool Function(String)? broken,
    bool still = false,
    bool muted = false,
    Map<String, bool>? silence,
  }) {
    log.clear();
    clips.clear();
    return player = JuryPlayer(
      still: still,
      muted: muted,
      open: (name, {required loops, required silent}) {
        silence?[name] = silent;
        final clip = _Clip(
          tester,
          name,
          Duration(
            milliseconds: name == 'P-caliyor-orta'
                ? 5400
                : name.startsWith('P-caliyor') || name == 'kapi'
                ? 4040
                : 3000,
          ),
          log,
          broken: broken?.call(name) ?? false,
        );
        clips.add(clip);
        return clip;
      },
    );
  }

  Future<void> show(WidgetTester tester, {bool door = false}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Stack(
            fit: StackFit.expand,
            children: [
              JuryRoom(player: player),
              if (door) JuryDoor(player: player),
            ],
          ),
        ),
      );

  /// Lets [ms] go by in small frames.
  Future<void> pass(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
      expect(tester.takeException(), isNull);
    }
  }

  /// Films that hold a decoder.
  int held() => clips.where((c) => !c.gone).length;
  List<String> playing() => [
    for (final c in clips)
      if (c.playing) c.name,
  ];
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    player.dispose();
    await tester.pump(const Duration(milliseconds: 100));
    expect(held(), 0);
  }

  testWidgets('the door ends in a room where both already listen', (
    tester,
  ) async {
    make(tester);
    await show(tester, door: true);
    var inside = false;
    player.openDoor()!.then((_) => inside = true);
    await pass(tester, 1000);
    expect(player.door, JuryDoorStage.opening);
    expect(playing(), containsAll(['kapi', 'A-dinliyor', 'P-dinliyor']));
    await pass(tester, 1500);
    expect(player.door, JuryDoorStage.near);
    await pass(tester, 1100);
    expect(player.door, JuryDoorStage.open);
    expect(inside, isFalse);
    await pass(tester, 900);
    expect(inside, isTrue);
    expect(player.doorFilm, isNull);
    expect(log, contains('gone kapi'));
    await close(tester);
  });

  testWidgets('a door that cannot be played lets the learner in', (
    tester,
  ) async {
    make(tester, broken: (_) => true);
    await show(tester, door: true);
    var inside = false;
    player.openDoor()!.then((_) => inside = true);
    await pass(tester, 1000);
    expect(inside, isTrue);
    expect(find.byType(Image), findsNWidgets(3));
    await close(tester);
    make(tester, still: true);
    expect(player.openDoor(), isNull);
    expect(player.door, JuryDoorStage.open);
    player.dispose();
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('a line is said once, and falls silent when tapped away', (
    tester,
  ) async {
    make(tester);
    await show(tester);
    player.listen();
    player.prepare(lines: [JuryLine.a01, JuryLine.a02]);
    await pass(tester, 400);
    expect(playing(), unorderedEquals(['A-dinliyor', 'P-dinliyor']));
    bool? said;
    player.say(JuryLine.a01)!.then((v) => said = v);
    await pass(tester, 1000);
    expect(playing(), unorderedEquals([JuryLine.a01.clip, 'P-dinliyor']));
    expect(said, isNull);
    // Tapped away in the middle: the next one starts, this one is quiet.
    bool? next;
    player.say(JuryLine.a02)!.then((v) => next = v);
    await tester.pump();
    expect(playing(), isNot(contains(JuryLine.a01.clip)));
    await pass(tester, 3300);
    expect(next, isTrue);
    expect(log, contains('gone ${JuryLine.a01.clip}'));
    // Back to listening; what was said is let go.
    player.listen();
    await pass(tester, 400);
    expect(playing(), unorderedEquals(['A-dinliyor', 'P-dinliyor']));
    await close(tester);
  });

  testWidgets('between two lines the speaker waits in the last picture', (
    tester,
  ) async {
    make(tester);
    await show(tester);
    player.listen();
    player.prepare(lines: [JuryLine.a01, JuryLine.a02]);
    await pass(tester, 400);
    var said = false;
    player.say(JuryLine.a01)!.then((v) => said = v);
    await pass(tester, 3400);
    expect(said, isTrue);
    player.hold();
    for (var t = 0; t < 300; t += 20) {
      await pass(tester, 20);
      expect(player.seat(Juror.greeter).name, JuryLine.a01.clip);
    }
    player.say(JuryLine.a02)!.ignore();
    final seen = <String>{};
    for (var t = 0; t < 600; t += 20) {
      await pass(tester, 20);
      seen.add(player.seat(Juror.greeter).name);
    }
    expect(seen, {JuryLine.a01.clip, JuryLine.a02.clip});
    // Cut short: silent at once, and words not shown yet never start.
    player.hold();
    await tester.pump();
    expect(playing(), ['P-dinliyor']);
    player.say(JuryLine.a03)!.ignore();
    player.hold();
    await pass(tester, 600);
    expect(playing(), ['P-dinliyor']);
    expect(player.seat(Juror.greeter).name, JuryLine.a02.clip);
    await close(tester);
  });

  testWidgets('without the film of a line the speaker goes on listening', (
    tester,
  ) async {
    make(tester, broken: (n) => n == JuryLine.a02.clip);
    await show(tester);
    player.say(JuryLine.a01)!.ignore();
    await pass(tester, 3400);
    player.hold();
    player.say(JuryLine.a02)!.ignore();
    await pass(tester, 400);
    expect(player.seat(Juror.greeter).name, 'A-dinliyor');
    expect(playing(), unorderedEquals(['A-dinliyor', 'P-dinliyor']));
    await close(tester);
  });

  testWidgets('a line without a film says so at once', (tester) async {
    make(tester, broken: (n) => n == JuryLine.a01.clip);
    await show(tester);
    bool? said;
    player.say(JuryLine.a01)!.then((v) => said = v);
    await pass(tester, 100);
    expect(said, isFalse);
    await close(tester);
  });

  for (final (seconds, film, rest, up) in [
    (1.8, 'P-caliyor-kisa', 1.6, 2.9),
    (7.0, 'P-caliyor-orta', 3.6, 5.1),
  ]) {
    testWidgets('the pianist rests over the keys while $seconds s sound', (
      tester,
    ) async {
      make(tester);
      await show(tester);
      final sound = Duration(milliseconds: (seconds * 1000).round());
      player.prepare(piano: sound);
      await pass(tester, 100);
      var down = false, back = false;
      player.toTheKeys(sound)!.then((_) => down = true);
      await pass(tester, 560);
      expect(down, isFalse);
      await pass(tester, 140);
      expect(down, isTrue);
      player.sounding();
      final keys = clips.singleWhere((c) => c.name == film);
      await pass(tester, sound.inMilliseconds - 500);
      if (seconds > 3) {
        // He waits in the calm place: the film is held, never slowed.
        expect(keys.playing, isFalse);
        expect(keys.at.inMilliseconds / 1000, closeTo(rest, .1));
      }
      await pass(tester, 500);
      expect(keys.playing, isTrue);
      player.fromTheKeys()!.then((_) => back = true);
      final left = up - keys.at.inMilliseconds / 1000;
      await pass(tester, (left * 1000).round() - 100);
      expect(back, isFalse);
      await pass(tester, 200);
      expect(back, isTrue);
      await close(tester);
    });
  }

  testWidgets('a piano that never sounded does not keep him at the keys', (
    tester,
  ) async {
    make(tester);
    await show(tester);
    player.toTheKeys(const Duration(seconds: 7))!.ignore();
    await pass(tester, 4500);
    var back = false;
    player.fromTheKeys()!.then((_) => back = true);
    await pass(tester, 1800);
    expect(back, isTrue);
    await close(tester);
  });

  testWidgets('both nod, not as one, and then listen again', (tester) async {
    make(tester);
    await show(tester);
    player.listen();
    await pass(tester, 300);
    var calm = false;
    player.nod()!.then((_) => calm = true);
    await pass(tester, 300);
    expect(playing(), unorderedEquals(['A-onay', 'P-dinliyor']));
    await pass(tester, 500);
    expect(playing(), unorderedEquals(['A-onay', 'P-onay']));
    await pass(tester, 2700);
    expect(calm, isTrue);
    // The same again: the film was let go and starts from its beginning.
    player.listen();
    await pass(tester, 400);
    player.nod()!.ignore();
    await pass(tester, 700);
    expect(playing(), unorderedEquals(['A-onay', 'P-onay']));
    await close(tester);
  });

  testWidgets('never holds more films than a phone can play', (tester) async {
    make(tester, still: true);
    await show(tester);
    player.openDoor();
    var most = 0;
    Future<void> watch(int ms) async {
      for (var t = 0; t < ms; t += 100) {
        await pass(tester, 100);
        if (held() > most) most = held();
      }
    }

    player.listen();
    const lines = JuryLine.values;
    for (var i = 0; i + 1 < lines.length; i++) {
      player.prepare(lines: [lines[i + 1]]);
      player.say(lines[i])!.ignore();
      await watch(700);
      if (i.isEven) {
        player.toTheKeys(const Duration(seconds: 2))!.ignore();
        await watch(400);
        player.listen();
        await watch(300);
      }
    }
    expect(most, lessThanOrEqualTo(6));
    player.listen();
    await watch(600);
    // Both loops and the one that comes next.
    expect([
      for (final c in clips)
        if (!c.gone) c.name,
    ], unorderedEquals(['A-dinliyor', 'P-dinliyor', lines.last.clip]));
    await close(tester);
  });

  testWidgets('hush stops everything, the next line starts again', (
    tester,
  ) async {
    make(tester);
    await show(tester);
    player.listen();
    player.say(JuryLine.a01)!.ignore();
    await pass(tester, 800);
    player.hush();
    await tester.pump();
    expect(playing(), isEmpty);
    player.say(JuryLine.a01)!.ignore();
    await pass(tester, 300);
    final line = clips.lastWhere((c) => c.name == JuryLine.a01.clip);
    expect(line.playing, isTrue);
    expect(line.at.inMilliseconds, lessThan(400));
    await close(tester);
  });

  testWidgets('only the lines have a sound, and none when read out', (
    tester,
  ) async {
    for (final muted in [false, true]) {
      final silent = <String, bool>{};
      make(tester, silence: silent, muted: muted);
      await show(tester);
      player
        ..listen()
        ..prepare(lines: [JuryLine.p04], piano: const Duration(seconds: 1));
      await pass(tester, 100);
      expect(silent.remove(JuryLine.p04.clip), muted);
      expect(silent.values, everyElement(isTrue));
      await close(tester);
    }
  });

  test('every film the player asks for is in the app', () {
    for (final name in [
      for (final l in JuryLine.values) '${l.clip}.mp4',
      for (final j in Juror.values) ...[
        '${j.code}.jpg',
        '${j.code}-dinliyor.mp4',
        '${j.code}-onay.mp4',
      ],
      'P-caliyor-kisa.mp4',
      'P-caliyor-orta.mp4',
      'kapi.mp4',
      'kapi.jpg',
    ]) {
      expect(File('assets/jury/$name').existsSync(), isTrue, reason: name);
    }
  });
}
