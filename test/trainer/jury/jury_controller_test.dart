import 'dart:async';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/audio/audio_capture.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/audio/trainer_audio.dart';
import 'package:resonia/trainer/exam/jury/jury_controller.dart';
import 'package:resonia/trainer/exam/jury/jury_lines.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';

import '../../support/fake_clip_player.dart';
import 'jury_fakes.dart';

class _Room {
  _Room(this.time) {
    jury = JuryController(
      steps: buildJurySteps((53, 69), Random(2)),
      piano: piano,
      ear: ear,
      clock: () => time.elapsed,
    )..addListener(_watch);
  }
  final FakeAsync time;
  final log = <String>[];
  late final piano = FakePiano(log);
  late final ear = FakeEar(log);
  late final JuryController jury;
  final said = <JuryLine>[];
  JuryLine? _last;

  /// Looked at on every change: the rule the whole exam rests on. Collected,
  /// because a notifier swallows what its listeners throw.
  final broken = <String>[];
  void _watch() {
    if (jury.micOpen && !ear.isOpen) broken.add('says open, is not');
    if (ear.isOpen &&
        (piano.sounding ||
            jury.phase == JuryPhase.speaking ||
            jury.phase == JuryPhase.playing)) {
      broken.add('open during ${jury.phase}');
    }
    if (jury.line != null && jury.line != _last) said.add(jury.line!);
    _last = jury.line;
  }

  void pass(int ms) => time.elapse(Duration(milliseconds: ms));

  /// Runs on until [found], at most two minutes.
  void until(bool Function() found) {
    for (var i = 0; i < 1200 && !found(); i++) {
      pass(100);
    }
    expect(found(), isTrue, reason: 'stuck in ${jury.phase}');
  }

  void untilTurn(JuryTurn turn) =>
      until(() => jury.phase == JuryPhase.turn && jury.step.turn == turn);

  /// Goes to [turn], answering everything before it.
  void go(JuryTurn turn) {
    if (jury.phase == JuryPhase.door) unawaited(jury.enter());
    for (var i = 0; i < 40; i++) {
      until(() => jury.phase == JuryPhase.turn);
      if (jury.step.turn == turn) return;
      jury.next();
      pass(400);
    }
    fail('never reached $turn');
  }

  void end() {
    jury.dispose();
    time.flushTimers();
    expect(broken, isEmpty);
    expect(ear.isOpen, isFalse);
  }
}

void _inRoom(void Function(_Room room) body) => fakeAsync((time) {
  final room = _Room(time);
  body(room);
  room.end();
});

void main() {
  test('from the door to the summary', () {
    _inRoom((r) {
      unawaited(r.jury.enter());
      for (var i = 0; i < 40 && r.jury.phase != JuryPhase.summary; i++) {
        r.until(
          () =>
              r.jury.phase == JuryPhase.turn ||
              r.jury.phase == JuryPhase.summary,
        );
        r.jury.next();
        r.pass(400);
      }
      expect(r.jury.phase, JuryPhase.summary);
      expect(r.jury.progress, 1);
      expect(r.jury.repeats, 0);
      expect(
        r.jury.gone,
        containsAll([
          for (final s in JurySection.asked)
            if (s != JurySection.chords) s,
        ]),
      );
      expect(r.jury.gone, isNot(contains(JurySection.chords)));
      expect(r.said, isNot(contains(JuryLine.a08)));
      expect(r.said.last, JuryLine.a10);
      expect(r.piano.plays, 9);
      expect(r.log.where((e) => e == 'open'), hasLength(9));
      expect(r.log.where((e) => e == 'shut'), hasLength(9));
      expect(r.log.where((e) => e == 'permission'), hasLength(1));
    });
  });

  void levels(_Room r, List<(int, double)> parts) {
    for (final (ms, db) in parts) {
      for (var t = 0; t < ms; t += 100) {
        r.ear.levels.add(db);
        r.pass(100);
      }
    }
  }

  test('tapping through asks everything and answers nothing', () {
    for (final grants in [true, false]) {
      _inRoom((r) {
        r.ear.grants = grants;
        unawaited(r.jury.enter());
        for (var i = 0; i < 40 && r.jury.phase != JuryPhase.summary; i++) {
          r.until(
            () =>
                r.jury.phase == JuryPhase.turn ||
                r.jury.phase == JuryPhase.summary,
          );
          r.jury.next();
          r.pass(400);
        }
        expect(r.jury.phase, JuryPhase.summary);
        expect(r.jury.gone, contains(JurySection.singleTone));
        expect(r.jury.gone, contains(JurySection.piece));
        expect(r.jury.answered, isEmpty);
      });
    }
  });

  test('a sung answer counts; asked again and left quiet, it does not', () {
    _inRoom((r) {
      r.go(JuryTurn.singNote);
      levels(r, [(800, -60), (1500, -30)]);
      r.jury.next();
      r.pass(400);
      expect(r.jury.answered, {JurySection.singleTone});

      r.go(JuryTurn.singMelody);
      levels(r, [(800, -60), (1500, -30)]);
      r.jury.again();
      r.pass(400);
      r.untilTurn(JuryTurn.singMelody);
      r.jury.next();
      r.pass(400);
      expect(r.jury.gone, contains(JurySection.melody));
      expect(r.jury.answered, isNot(contains(JurySection.melody)));
    });
  });

  for (final whileClosing in [false, true]) {
    test(
      'capture transport failure leaves a question unconfirmed (closing=$whileClosing)',
      () {
        _inRoom((r) {
          r.go(JuryTurn.singNote);
          levels(r, [(800, -60), (1500, -30)]);
          if (whileClosing) {
            r.ear.closing = Completer<void>();
            r.jury.next();
            r.time.flushMicrotasks();
          }
          r.ear.events.add(AudioLabInterruption.captureFailed);
          r.time.flushMicrotasks();
          if (whileClosing) {
            r.ear.closing!.complete();
            r.ear.closing = null;
            r.time.flushMicrotasks();
          } else {
            expect(r.jury.phase, JuryPhase.turn);
            expect(r.jury.micOpen, isFalse);
            r.jury.next();
          }
          r.pass(400);
          expect(r.jury.gone, contains(JurySection.singleTone));
          expect(r.jury.answered, isNot(contains(JurySection.singleTone)));
        });
      },
    );
  }

  for (final closes in [false, true]) {
    test('level stream loss keeps the question manual (closed=$closes)', () {
      _inRoom((r) {
        r.go(JuryTurn.singNote);
        levels(r, [(800, -60), (1500, -30)]);
        if (closes) {
          unawaited(r.ear.levels.close());
        } else {
          r.ear.levels.addError(StateError('level stream failed'));
        }
        r.time.flushMicrotasks();
        expect(r.jury.phase, JuryPhase.turn);
        expect(r.ear.isOpen, isFalse);
        expect(r.jury.micOpen, isFalse);
        r.jury.next();
        r.pass(400);
        expect(r.jury.gone, contains(JurySection.singleTone));
        expect(r.jury.answered, isNot(contains(JurySection.singleTone)));
      });
    });
  }

  test('an answer stays heard after the microphone reaches its limit', () {
    _inRoom((r) {
      r.go(JuryTurn.singNote);
      // Breaths too short to end the turn, up to the limit.
      levels(r, [
        (800, -60),
        for (var i = 0; i < 15; i++) ...[(1500, -30), (900, -58)],
      ]);
      expect(r.jury.micOpen, isFalse);
      expect(r.jury.phase, JuryPhase.turn);
      r.jury.next();
      r.pass(400);
      expect(r.jury.answered, {JurySection.singleTone});
    });
  });

  test('a piece counts from ten seconds on', () {
    for (final (seconds, counts) in [(9, false), (10, true), (95, true)]) {
      _inRoom((r) {
        r.go(JuryTurn.singPiece);
        r.pass(seconds * 1000);
        if (seconds < 90) r.jury.next();
        r.pass(400);
        expect(r.jury.gone, contains(JurySection.piece));
        expect(
          r.jury.answered.contains(JurySection.piece),
          counts,
          reason: '$seconds s',
        );
      });
    }
  });

  for (final routeUnavailable in [false, true]) {
    test(
      'unannounced route drift blocks capture (unavailable=$routeUnavailable)',
      () {
        _inRoom((r) {
          r.go(JuryTurn.getReady);
          r.jury.next();
          r.until(() => r.jury.phase == JuryPhase.handover);
          if (routeUnavailable) {
            r.ear.routeFails = true;
          } else {
            r.ear.route = const AudioRouteSnapshot(
              input: AudioRouteKind.builtIn,
              output: AudioRouteKind.builtIn,
            );
          }
          r.until(() => r.jury.phase == JuryPhase.paused);
          expect(r.log, isNot(contains('open')));
          expect(r.jury.repeats, 0);
          expect(r.jury.gone, isNot(contains(JurySection.singleTone)));
          r.ear.routeFails = false;
          unawaited(r.jury.resume());
          r.untilTurn(JuryTurn.singNote);
          expect(r.piano.plays, 2);
          expect(r.jury.micOpen, isTrue);
        });
      },
    );
  }

  for (final probeStalls in [false, true]) {
    test('route is verified after microphone startup (stall=$probeStalls)', () {
      _inRoom((r) {
        r.go(JuryTurn.getReady);
        final opening = r.ear.opening = Completer<void>();
        var advertisedOpen = false;
        r.jury.addListener(() => advertisedOpen |= r.jury.micOpen);
        r.jury.next();
        r.until(() => r.log.contains('open'));
        if (probeStalls) {
          r.ear.routeProbe = Completer<AudioRouteSnapshot>();
        } else {
          r.ear.route = const AudioRouteSnapshot(
            input: AudioRouteKind.builtIn,
            output: AudioRouteKind.bluetooth,
          );
        }
        opening.complete();
        r.ear.opening = null;
        r.until(() => r.jury.phase == JuryPhase.paused && !r.ear.isOpen);
        expect(advertisedOpen, isFalse);
        expect(r.jury.repeats, 0);
        expect(r.jury.gone, isNot(contains(JurySection.singleTone)));
        r.ear.routeProbe = null;
        unawaited(r.jury.resume());
        r.untilTurn(JuryTurn.singNote);
        expect(r.piano.plays, 2);
        expect(r.jury.micOpen, isTrue);
      });
    });
  }

  test('pausing during a post-open route probe closes the mic immediately', () {
    _inRoom((r) {
      r.go(JuryTurn.getReady);
      final opening = r.ear.opening = Completer<void>();
      r.jury.next();
      r.until(() => r.log.contains('open'));
      final probe = r.ear.routeProbe = Completer<AudioRouteSnapshot>();
      opening.complete();
      r.ear.opening = null;
      r.time.flushMicrotasks();
      expect(r.ear.isOpen, isTrue);
      expect(r.jury.micOpen, isFalse);

      r.jury.pause();
      r.time.flushMicrotasks();
      expect(r.ear.isOpen, isFalse);
      expect(r.jury.phase, JuryPhase.paused);
      expect(probe.isCompleted, isFalse);

      r.ear.routeProbe = null;
      unawaited(r.jury.resume());
      r.time.flushMicrotasks();
      probe.complete(const AudioRouteSnapshot.unknown());
      r.untilTurn(JuryTurn.singNote);
      expect(r.ear.isOpen, isTrue);
      expect(r.piano.plays, 2);
      expect(r.jury.repeats, 0);
    });
  });

  test('natural completion waits for player stop before the handover', () {
    _inRoom((r) {
      r.go(JuryTurn.getReady);
      final stop = r.piano.stopping = Completer<void>();
      r.jury.next();
      r.until(() => r.log.contains('stop'));
      expect(r.log, contains('played'));
      r.pass(5000);
      expect(r.jury.phase, JuryPhase.playing);
      expect(r.log, isNot(contains('open')));
      stop.complete();
      r.piano.stopping = null;
      r.time.flushMicrotasks();
      expect(r.jury.phase, JuryPhase.handover);
      r.pass(499);
      expect(r.log, isNot(contains('open')));
      r.pass(1);
      expect(r.jury.micOpen, isTrue);
    });
  });

  test(
    'a completed reference with a failed stop never opens the microphone',
    () {
      _inRoom((r) {
        r.go(JuryTurn.getReady);
        r.piano.stopFails = true;
        r.jury.next();
        r.until(() => r.jury.phase == JuryPhase.paused);
        expect(r.log, contains('played'));
        expect(r.jury.pianoCleanupFailed, isTrue);
        expect(r.log, isNot(contains('open')));
        r.piano.stopFails = false;
      });
    },
  );

  test('the microphone opens half a second after the piano', () {
    _inRoom((r) {
      unawaited(r.jury.enter());
      r.untilTurn(JuryTurn.sayName);
      expect(r.jury.micOpen, isFalse);
      r.jury.next();
      r.untilTurn(JuryTurn.getReady);
      r.jury.next();
      r.until(() => r.log.contains('played'));
      expect(r.log, isNot(contains('open')));
      expect(r.jury.phase, JuryPhase.handover);
      r.pass(300);
      expect(r.log, isNot(contains('open')));
      r.pass(300);
      expect(r.jury.micOpen, isTrue);
    });
  });

  test('"microphone on" waits for the microphone', () {
    _inRoom((r) {
      r.go(JuryTurn.getReady);
      r.ear.opening = Completer();
      r.jury.next();
      r.until(() => r.log.contains('open'));
      r.pass(2000);
      expect(r.jury.phase, JuryPhase.handover);
      expect(r.jury.micOpen, isFalse);
      r.ear.opening!.complete();
      r.pass(10);
      expect(r.jury.phase, JuryPhase.turn);
      expect(r.jury.micOpen, isTrue);
    });
  });

  test('the piano waits until the microphone is closed', () {
    _inRoom((r) {
      r.go(JuryTurn.singNote);
      r.ear.closing = Completer();
      final plays = r.piano.plays;
      r.jury.again();
      r.pass(5000);
      expect(r.piano.plays, plays);
      expect(r.jury.phase, isNot(JuryPhase.speaking));
      r.ear.closing!.complete();
      r.ear.closing = null;
      r.until(() => r.piano.plays > plays);
    });
  });

  test('microphone cleanup failure blocks replay and both resume modes', () {
    _inRoom((r) {
      r.go(JuryTurn.singNote);
      final log = List<String>.of(r.log);
      r.ear.shutFails = true;
      r.jury.again();
      r.pass(10);
      expect(r.jury.phase, JuryPhase.paused);
      expect(r.jury.micCleanupFailed, isTrue);
      expect(r.jury.repeats, 0);
      r.ear.shutFails = false;
      unawaited(r.jury.resume());
      unawaited(r.jury.resume(withMic: false));
      r.pass(5000);
      expect(r.jury.phase, JuryPhase.paused);
      expect(r.log, log);
    });
  });

  test(
    'a synchronous pause on the playing phase prevents a late piano start',
    () {
      _inRoom((r) {
        r.go(JuryTurn.getReady);
        r.jury.addListener(() {
          if (r.jury.phase == JuryPhase.playing) r.jury.pause();
        });
        r.jury.next();
        r.until(() => r.jury.phase == JuryPhase.paused);
        expect(r.piano.plays, 0);
        expect(r.log, isNot(contains('open')));
      });
    },
  );

  test('one repeat per question', () {
    _inRoom((r) {
      r.go(JuryTurn.singNote);
      expect(r.jury.canRepeat, isTrue);
      r.jury.again();
      r.pass(100);
      expect(r.said.last, JuryLine.p04);
      r.untilTurn(JuryTurn.singNote);
      expect(r.jury.step.count, (1, 3));
      expect(r.jury.repeats, 1);
      expect(r.jury.canRepeat, isFalse);
      r.jury.again();
      r.pass(200);
      expect(r.jury.phase, JuryPhase.turn, reason: 'a second one is refused');
      r.jury.next();
      r.pass(400);
      r.untilTurn(JuryTurn.singNote);
      expect(r.jury.step.count, (2, 3));
      expect(r.jury.canRepeat, isTrue);
    });
  });

  test('going quiet after singing ends the turn', () {
    _inRoom((r) {
      r.go(JuryTurn.singNote);
      void level(int ms, double db) {
        for (var i = 0; i < ms; i += 50) {
          r.ear.levels.add(db);
          r.pass(50);
        }
      }

      level(600, -58);
      expect(r.jury.level.value, -58);
      level(1500, -30);
      level(1500, -58);
      expect(r.jury.step.count, (1, 3));
      level(1000, -58);
      expect(r.jury.step.count, (2, 3));
      expect(r.ear.isOpen, isFalse);
    });
  });

  test('forty silent seconds are not an interruption', () {
    _inRoom((r) {
      r.go(JuryTurn.singNote);
      r.pass(35000);
      expect(r.jury.micOpen, isTrue);
      r.pass(2000);
      expect(r.jury.micOpen, isFalse);
      expect(r.ear.isOpen, isFalse);
      r.pass(60000);
      expect(r.jury.phase, JuryPhase.turn, reason: 'the turn is still theirs');
      r.jury.next();
      r.pass(400);
      expect(r.jury.step.count, (2, 3));
    });
  });

  test('without permission every turn still works', () {
    _inRoom((r) {
      r.ear.grants = false;
      r.go(JuryTurn.singLower);
      expect(r.log, isNot(contains('open')));
      r.jury.next();
      r.until(() => r.jury.phase == JuryPhase.summary);
    });
  });

  test('a microphone that will not open costs one turn, not the exam', () {
    _inRoom((r) {
      r.ear.openFails = true;
      r.go(JuryTurn.singNote);
      expect(r.jury.micOpen, isFalse);
      r.ear.openFails = false;
      r.jury.next();
      r.pass(400);
      r.untilTurn(JuryTurn.singNote);
      expect(r.jury.micOpen, isTrue);
      r.ear.events.add(AudioLabInterruption.captureFailed);
      r.pass(100);
      expect(r.jury.phase, JuryPhase.turn);
      expect(r.jury.micOpen, isFalse);
    });
  });

  test('capture failure during opening leaves only a manual answer', () {
    _inRoom((r) {
      r.go(JuryTurn.getReady);
      final opening = r.ear.opening = Completer<void>();
      var advertisedOpen = false;
      r.jury.addListener(() => advertisedOpen |= r.jury.micOpen);
      r.jury.next();
      r.until(() => r.log.contains('open'));
      r.ear.events.add(AudioLabInterruption.captureFailed);
      r.pass(10);
      expect(r.jury.phase, JuryPhase.handover);
      opening.complete();
      r.ear.opening = null;
      r.untilTurn(JuryTurn.singNote);
      expect(advertisedOpen, isFalse);
      expect(r.ear.isOpen, isFalse);
      expect(r.log.last, 'shut');
      r.pass(40000);
      expect(r.jury.step.turn, JuryTurn.singNote);
      expect(r.piano.plays, 1);
      r.jury.next();
      r.until(() => r.piano.plays == 2 && r.jury.micOpen);
      expect(r.ear.isOpen, isTrue);
    });
  });

  test('a sound that fails opens nothing and uses no repeat', () {
    _inRoom((r) {
      r.go(JuryTurn.getReady);
      r.piano.fails = true;
      r.jury.next();
      r.until(() => r.jury.phase == JuryPhase.soundFailed);
      r.pass(5000);
      expect(r.log, isNot(contains('open')));
      r.piano.fails = false;
      r.jury.again();
      r.untilTurn(JuryTurn.singNote);
      expect(r.jury.repeats, 0);
      expect(r.jury.canRepeat, isTrue);
      expect(r.jury.step.count, (1, 3));
    });
  });

  test('a skipped sound does not count as gone through', () {
    _inRoom((r) {
      r.go(JuryTurn.singNote);
      r.piano.fails = true;
      while (r.jury.step.section != JurySection.rhythm) {
        r.jury.next();
        r.pass(300);
      }
      expect(r.jury.gone, isNot(contains(JurySection.melody)));
      expect(r.jury.gone, contains(JurySection.singleTone));
    });
  });

  test('the piece: finished, or thanked when it runs long', () {
    for (final (wait, thanks) in [
      (30000, JuryLine.a09),
      (89000, JuryLine.a09),
      (91000, JuryLine.a08),
    ]) {
      _inRoom((r) {
        r.go(JuryTurn.singPiece);
        expect(r.log.last, isNot('open'));
        expect(r.ear.isOpen, isFalse);
        r.pass(wait);
        r.jury.next();
        r.until(() => r.said.contains(JuryLine.p08));
        expect(r.said, contains(thanks), reason: '$wait');
        expect(
          r.said,
          isNot(contains(thanks == JuryLine.a08 ? JuryLine.a09 : JuryLine.a08)),
        );
      });
    }
  });

  group('cut off', () {
    test('resume waits for the interrupted piano to stop', () {
      _inRoom((r) {
        r.go(JuryTurn.getReady);
        r.jury.next();
        r.until(() => r.piano.sounding);
        r.piano.stopping = Completer<void>();
        r.jury.pause();
        unawaited(r.jury.resume());
        r.pass(30000);
        expect(r.jury.phase, JuryPhase.paused);
        expect(r.piano.plays, 1);
        expect(r.log, isNot(contains('open')));
        r.piano.stopping!.complete();
        r.piano.stopping = null;
        r.untilTurn(JuryTurn.singNote);
        expect(r.piano.plays, 2);
      });
    });

    test('a failed piano stop prevents even a mic-free resume', () {
      _inRoom((r) {
        r.go(JuryTurn.getReady);
        r.jury.next();
        r.until(() => r.piano.sounding);
        r.piano.stopFails = true;
        r.jury.pause();
        unawaited(r.jury.resume(withMic: false));
        r.pass(10000);
        expect(r.jury.phase, JuryPhase.paused);
        expect(r.jury.pianoCleanupFailed, isTrue);
        r.piano.stopFails = false;
        unawaited(r.jury.resume());
        r.pass(10000);
        expect(r.piano.plays, 1);
        expect(r.log, isNot(contains('open')));
      });
    });

    test('a failed reference cannot be skipped before stopping the piano', () {
      _inRoom((r) {
        r.go(JuryTurn.getReady);
        r.piano.fails = true;
        r.piano.stopFails = true;
        r.jury.next();
        r.until(() => r.jury.phase == JuryPhase.paused);
        expect(r.jury.pianoCleanupFailed, isTrue);
        r.jury.next();
        r.jury.again();
        r.pass(5000);
        expect(r.piano.plays, 1);
        expect(r.log, isNot(contains('open')));
        r.piano.stopFails = false;
      });
    });

    test('a call asks the same question again and takes no repeat', () {
      _inRoom((r) {
        r.go(JuryTurn.singMelody);
        r.ear.events.add(AudioLabInterruption.audioFocusLost);
        r.pass(10);
        expect(r.jury.phase, JuryPhase.paused);
        expect(r.ear.isOpen, isFalse);
        r.pass(60000);
        expect(r.jury.phase, JuryPhase.paused, reason: 'waits for the learner');
        unawaited(r.jury.resume());
        r.untilTurn(JuryTurn.singMelody);
        expect(r.jury.micOpen, isTrue);
        expect(r.jury.canRepeat, isTrue);
        expect(r.jury.repeats, 0);
      });
    });

    test('while the piano plays, while someone speaks', () {
      _inRoom((r) {
        r.go(JuryTurn.getReady);
        r.jury.next();
        r.until(() => r.jury.phase == JuryPhase.speaking);
        r.jury.lifecycle(AppLifecycleState.paused);
        expect(r.jury.phase, JuryPhase.paused);
        unawaited(r.jury.resume());
        r.until(() => r.jury.phase == JuryPhase.playing);
        r.jury.lifecycle(AppLifecycleState.inactive);
        expect(r.piano.sounding, isFalse);
        r.pass(10000);
        expect(r.jury.phase, JuryPhase.paused);
        expect(r.log, isNot(contains('open')));
      });
    });

    test('a microphone still opening is closed as soon as it has', () {
      _inRoom((r) {
        r.go(JuryTurn.getReady);
        r.ear.opening = Completer();
        r.jury.next();
        r.until(() => r.log.contains('open'));
        r.jury.pause();
        unawaited(r.jury.resume());
        r.pass(1000);
        expect(r.jury.phase, JuryPhase.paused, reason: 'closes it first');
        r.ear.opening!.complete();
        r.ear.opening = null;
        r.pass(10);
        expect(r.ear.isOpen, isFalse);
        r.untilTurn(JuryTurn.singNote);
        expect(r.jury.micOpen, isTrue);
      });
    });

    test('going on without the microphone keeps it closed', () {
      _inRoom((r) {
        r.go(JuryTurn.singNote);
        r.ear.events.add(AudioLabInterruption.routeChanged);
        r.pass(10);
        final opened = r.log.where((e) => e == 'open').length;
        unawaited(r.jury.resume(withMic: false));
        r.go(JuryTurn.singLower);
        expect(r.log.where((e) => e == 'open'), hasLength(opened));
      });
    });

    test('after the piece the jury does not ask for it again', () {
      _inRoom((r) {
        r.go(JuryTurn.singPiece);
        r.jury.next();
        r.until(() => r.jury.line == JuryLine.a09);
        r.jury.pause();
        unawaited(r.jury.resume());
        r.pass(400);
        expect(r.jury.line, JuryLine.a09);
        r.until(() => r.jury.line == JuryLine.p08);
      });
    });

    test('the permission window is not leaving; going home is', () {
      _inRoom((r) {
        r.ear.permission = Completer();
        unawaited(r.jury.enter());
        r.jury.lifecycle(AppLifecycleState.inactive);
        r.ear.permission!.complete();
        r.pass(100);
        expect(r.jury.phase, JuryPhase.speaking);
      });
      _inRoom((r) {
        r.ear.permission = Completer();
        unawaited(r.jury.enter());
        r.jury.lifecycle(AppLifecycleState.paused);
        r.ear.permission!.complete();
        r.pass(100);
        expect(r.jury.phase, JuryPhase.door);
        expect(r.jury.entering, isFalse);
        unawaited(r.jury.enter());
        r.pass(100);
        expect(r.jury.phase, JuryPhase.speaking);
      });
    });
  });

  for (final permissionFails in [false, true]) {
    test(
      'leaving waits for permission before disposing (error=$permissionFails)',
      () {
        fakeAsync((time) {
          final r = _Room(time);
          final permission = r.ear.permission = Completer<void>();
          unawaited(r.jury.enter());
          time.flushMicrotasks();
          expect(r.log, ['permission']);

          r.jury.dispose();
          time.flushMicrotasks();
          expect(r.ear.disposed, isFalse);
          if (permissionFails) {
            permission.completeError(StateError('permission failed'));
          } else {
            permission.complete();
          }
          time.flushMicrotasks();
          expect(r.ear.disposed, isTrue);
          expect(r.log.where((call) => call == 'dispose'), hasLength(1));
          expect(r.log, isNot(contains('open')));
          expect(r.piano.plays, 0);
        });
      },
    );
  }

  test('leaving closes a microphone that opens late', () {
    fakeAsync((time) {
      final r = _Room(time)..go(JuryTurn.getReady);
      r.ear.opening = Completer();
      r.jury.next();
      r.until(() => r.log.contains('open'));
      r.jury.dispose();
      r.pass(100);
      expect(r.ear.disposed, isFalse);
      r.ear.opening!.complete();
      r.pass(100);
      expect(r.ear.isOpen, isFalse);
      expect(r.ear.disposed, isTrue);
      time.flushTimers();
    });
  });

  test('with a screen reader the words and the names wait', () {
    _inRoom((r) {
      r.jury.holdLines = true;
      unawaited(r.jury.enter());
      r.pass(60000);
      expect(r.jury.line, JuryLine.a01);
      r.jury.next();
      r.untilTurn(JuryTurn.sayName);
      r.pass(60000);
      expect(r.jury.step.turn, JuryTurn.sayName);
    });
  });

  test('the app piano says "heard" only when the player got to the end', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    fakeAsync((time) {
      final sound = buildJurySteps((
        53,
        69,
      ), Random(2)).firstWhere((s) => s.sound != null).sound!;
      expect(TrainerJuryPiano(TrainerAudio.silent()).play(sound), completes);
      bool? heard;
      TrainerJuryPiano(
        TrainerAudio.silent(),
      ).play(sound).then((v) => heard = v);
      time.flushMicrotasks();
      expect(heard, isFalse);
    });
  });

  test('a failing player is not "heard"', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final sound = buildJurySteps((
      53,
      69,
    ), Random(2)).firstWhere((s) => s.sound != null).sound!;
    final broken = FakeClipPlayer()..playFailure = StateError('speaker');
    final audio = TrainerAudio(player: broken);
    expect(await TrainerJuryPiano(audio).play(sound), isFalse);
    final good = FakeClipPlayer()..end.complete();
    expect(
      await TrainerJuryPiano(TrainerAudio(player: good)).play(sound),
      isTrue,
    );
  });
}
