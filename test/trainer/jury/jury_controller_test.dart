import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/audio/audio_capture.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';
import 'package:resonia/trainer/audio/trainer_audio.dart';
import 'package:resonia/trainer/exam/jury/jury_controller.dart';
import 'package:resonia/trainer/exam/jury/jury_film.dart';
import 'package:resonia/trainer/exam/jury/jury_lines.dart';
import 'package:resonia/trainer/exam/jury/jury_marks.dart';
import 'package:resonia/trainer/exam/jury/jury_measure.dart'
    show JuryHit, JuryTally;
import 'package:resonia/trainer/exam/jury/jury_steps.dart';
import 'package:resonia/trainer/domain/music.dart' show midiToHz;
import 'package:resonia/trainer/koro/range_ladder.dart'
    show RangeDirection, RangeLadder, rangeLadderNotes;

import '../../support/fake_clip_player.dart';
import 'jury_fakes.dart';

final _heard = JuryHeard(Int16List(4), 48000, MeasurementSource.microphone);

class _Room {
  _Room(this.time, {bool films = false}) {
    if (films) film = FakeFilm(log);
    jury = JuryController(
      film: film ?? const NoJuryFilm(),
      music: music,
      steps: buildJurySteps((53, 69), Random(2)),
      piano: piano,
      ear: ear,
      clock: () => time.elapsed,
      measure: (task, heard) async {
        reads.add(task);
        rooms.add(heard.roomDb);
        lengths.add(heard.samples.length);
        await reading?.future;
        return reads.length <= marks.length
            ? marks[reads.length - 1]
            : task.turn == JuryTurn.singRange
            ? sung(task.notes.single, heard.source)
            : JuryMark(source: heard.source, right: 1, expected: 1);
      },
    )..addListener(_watch);
  }
  final FakeAsync time;
  final log = <String>[];
  final reads = <JuryTask>[];
  final rooms = <double?>[];
  final lengths = <int>[];

  /// This voice ends somewhere: beyond it only the last note comes.
  int lowest = 48, highest = 67, off = 0;
  JuryMark sung(int note, MeasurementSource source) => JuryMark(
    source: source,
    right: 1,
    expected: 1,
    given: [note.clamp(lowest, highest).toDouble() + off],
  );

  /// What the reader says, in this order; then everything is right.
  final marks = <JuryReading>[];
  FakeFilm? film;
  Completer<void>? reading;
  late final piano = FakePiano(log);
  late final ear = FakeEar(log);
  late final music = FakeMusic([]);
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
    if (music.sounding && (ear.isOpen || piano.sounding || jury.line != null)) {
      broken.add('music during ${jury.phase}');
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

void _inRoom(void Function(_Room room) body, {bool films = false}) =>
    fakeAsync((time) {
      final room = _Room(time, films: films);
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
      // Nine questions, and one note up and one down.
      expect(r.piano.plays, 11);
      expect(r.log.where((e) => e == 'open'), hasLength(13));
      // The two names.
      expect(r.log.where((e) => e == 'open for the level'), hasLength(2));
      expect(r.log.where((e) => e == 'shut'), hasLength(15));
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

  test('a silent piece is not sung; pauses do not end one', () {
    _inRoom((r) {
      r.go(JuryTurn.singPiece);
      r.pass(20000);
      r.jury.next();
      r.pass(400);
      expect(r.jury.gone, contains(JurySection.piece));
      expect(r.jury.answered, isNot(contains(JurySection.piece)));
    });
    _inRoom((r) {
      r.go(JuryTurn.singPiece);
      levels(r, [(500, -60), (6000, -30), (4000, -60), (3000, -30)]);
      expect(r.jury.phase, JuryPhase.turn);
      expect(r.jury.micOpen, isTrue);
      r.jury.next();
      r.pass(400);
      expect(r.jury.answered, contains(JurySection.piece));
    });
  });

  test('a recorder that fails does not cut the piece short', () {
    for (final toTheEnd in [false, true]) {
      _inRoom((r) {
        r.go(JuryTurn.singPiece);
        r.ear.hears = _heard;
        levels(r, [(500, -60), (8000, -30)]);
        r.ear.events.add(AudioLabInterruption.captureFailed);
        r.pass(1000);
        expect(r.jury.phase, JuryPhase.turn);
        expect(r.jury.micOpen, isFalse);
        expect(r.ear.isOpen, isFalse);
        r.pass(toTheEnd ? 79000 : 5000);
        expect(r.jury.phase, JuryPhase.turn);
        if (toTheEnd) {
          r.pass(3000);
        } else {
          r.jury.next();
        }
        r.until(() => r.said.contains(JuryLine.p10));
        expect(r.said, contains(toTheEnd ? JuryLine.a08 : JuryLine.a09));
        expect(r.jury.pieceCut, toTheEnd);
        expect(r.jury.answered, contains(JurySection.piece));
        expect(r.jury.readings, isEmpty);
      });
    }
  });

  test('each answer is read once, after the microphone has closed', () {
    _inRoom((r) {
      final read = r.reads;
      r.go(JuryTurn.singNote);
      r.ear.hears = _heard;
      r.jury.next();
      r.pass(400);
      expect(read, hasLength(1));
      expect(read.single.turn, JuryTurn.singNote);
      expect(r.jury.readings, hasLength(1));
      expect(r.jury.measuring, isFalse);

      // Asked again: only what is sung after that counts.
      r.go(JuryTurn.singMelody);
      final before = read.length;
      r.jury.again();
      r.pass(400);
      expect(read, hasLength(before));
      r.untilTurn(JuryTurn.singMelody);
      r.jury.next();
      r.pass(400);
      expect(read, hasLength(before + 1));

      // A lost recording is not read.
      r.go(JuryTurn.clap);
      final claps = read.length;
      r.ear.events.add(AudioLabInterruption.captureFailed);
      r.pass(100);
      r.jury.next();
      r.pass(400);
      expect(read, hasLength(claps));
    });
  });

  test('the exam does not wait for a reading, and survives a bad one', () {
    _inRoom((r) {
      final slow = r.reading = Completer<void>();
      r.ear.hears = _heard;
      // Nothing but the vocal range, which goes by the answers, waits.
      r.go(JuryTurn.singRange);
      expect(r.jury.measuring, isTrue);
      expect(r.jury.readings, isEmpty);
      slow.completeError(StateError('reader'));
      r.time.flushMicrotasks();
      expect(r.jury.measuring, isFalse);
      expect(
        r.jury.readings.values.map((m) => (m as JuryMark).status).toSet(),
        {JuryMarkStatus.failed},
      );
    });
  });

  test('without the microphone a piece counts from ten seconds on', () {
    for (final (seconds, counts) in [(9, false), (10, true), (95, true)]) {
      _inRoom((r) {
        r.ear.grants = false;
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
      r.pass(199);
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

  test('the microphone opens a fifth of a second after the piano', () {
    for (final films in [false, true]) {
      _inRoom(films: films, (r) {
        r.go(JuryTurn.getReady);
        expect(r.jury.micOpen, isFalse);
        r.jury.next();
        r.until(() => r.jury.phase == JuryPhase.playing);
        while (!r.log.contains('played')) {
          r.pass(10);
        }
        r.pass(180);
        expect(r.log, isNot(contains('open')));
        r.pass(30);
        // Not kept waiting by the pianist, who is still looking up.
        expect(r.jury.phase, JuryPhase.turn);
        expect(r.jury.micOpen, isTrue);
        if (!films) return;
        expect(r.film!.faces.last, 'keys');
        r.pass(1000);
        expect(r.film!.faces.last, 'listen');
      });
    }
  });

  test('a slow look up does not come after the learner', () {
    _inRoom(films: true, (r) {
      r.go(JuryTurn.singNote);
      r.jury.next();
      r.until(() => r.jury.phase == JuryPhase.speaking);
      final faces = r.film!.faces.length;
      r.pass(1000);
      expect(r.film!.faces.skip(faces), isNot(contains('listen')));
    });
  });

  test('a question without the piano hands over at once', () {
    _inRoom(films: true, (r) {
      unawaited(r.jury.enter());
      r.until(() => r.jury.line == JuryLine.a01b);
      while (r.jury.phase == JuryPhase.speaking) {
        r.pass(10);
      }
      r.pass(10);
      expect(r.jury.phase, JuryPhase.turn);
      expect(r.jury.step.turn, JuryTurn.sayName);
      expect(r.jury.micOpen, isTrue);
    });
  });

  test('a name is only listened for, and moves on by itself', () {
    _inRoom((r) {
      r.ear.hears = _heard;
      unawaited(r.jury.enter());
      r.untilTurn(JuryTurn.sayName);
      expect(r.jury.micOpen, isTrue);
      expect(r.ear.keeps, isFalse);
      levels(r, [(900, -60), (500, -30), (1200, -60)]);
      expect(r.jury.step.turn, JuryTurn.sayName);
      levels(r, [(400, -60)]);
      expect(r.jury.micOpen, isFalse);
      r.until(() => r.jury.line == JuryLine.a02);
      expect(r.reads, isEmpty);
      expect(r.jury.answered, isEmpty);
    });
  });

  test('a name nobody says does not hold the exam up', () {
    _inRoom((r) {
      unawaited(r.jury.enter());
      r.untilTurn(JuryTurn.sayName);
      r.pass(8500);
      expect(r.jury.line, JuryLine.a02);
      expect(r.jury.unheard, 0);
    });
  });

  test('the name of the piece is not the piece', () {
    _inRoom((r) {
      r.go(JuryTurn.sayPiece);
      levels(r, [(900, -60), (1500, -30), (1500, -60)]);
      r.until(() => r.jury.line == JuryLine.a07);
      expect(r.jury.answered, isNot(contains(JurySection.piece)));
    });
  });

  test('the phone gets a name for its input only once it has recorded', () {
    // An iPhone reports no input before; that is not a new device.
    _inRoom((r) {
      const before = AudioRouteSnapshot(
        input: AudioRouteKind.unknown,
        output: AudioRouteKind.builtIn,
      );
      const after = AudioRouteSnapshot(
        input: AudioRouteKind.builtIn,
        output: AudioRouteKind.builtIn,
      );
      r.go(JuryTurn.getReady);
      r.ear.route = before;
      final opening = r.ear.opening = Completer<void>();
      r.jury.next();
      r.until(() => r.log.contains('open'));
      r.ear.route = after;
      opening.complete();
      r.ear.opening = null;
      r.pass(10);
      expect(r.jury.phase, JuryPhase.turn);
      expect(r.jury.micOpen, isTrue);
      expect(r.jury.deviceChanged, isFalse);
    });
    // Headphones that come at the same moment are one.
    _inRoom((r) {
      r.go(JuryTurn.getReady);
      r.ear.route = const AudioRouteSnapshot(
        input: AudioRouteKind.unknown,
        output: AudioRouteKind.builtIn,
      );
      final opening = r.ear.opening = Completer<void>();
      r.jury.next();
      r.until(() => r.log.contains('open'));
      r.ear.route = const AudioRouteSnapshot(
        input: AudioRouteKind.bluetooth,
        output: AudioRouteKind.bluetooth,
      );
      opening.complete();
      r.ear.opening = null;
      r.pass(10);
      expect(r.jury.phase, JuryPhase.paused);
      expect(r.jury.deviceChanged, isTrue);
      unawaited(r.jury.resume());
      r.pass(10);
      expect(r.jury.deviceChanged, isFalse);
    });
  });

  group('the microphone test at the door', () {
    void listening(_Room r) {
      unawaited(r.jury.testMic());
      r.pass(300);
      expect(r.jury.micTest, JuryMicTest.listening);
      expect(r.jury.micOpen, isTrue);
      expect(r.ear.keeps, isFalse);
    }

    test('hears a voice, closes, and asks for nothing again', () {
      _inRoom((r) {
        listening(r);
        levels(r, [(900, -60), (500, -30)]);
        // Still on for a moment, so the learner sees it.
        expect(r.jury.micTest, JuryMicTest.listening);
        levels(r, [(1500, -60)]);
        expect(r.jury.micTest, JuryMicTest.heard);
        expect(r.ear.isOpen, isFalse);
        expect(r.jury.phase, JuryPhase.door);
        unawaited(r.jury.enter());
        r.untilTurn(JuryTurn.sayName);
        expect(r.jury.micOpen, isTrue);
        expect(r.log.where((e) => e == 'permission'), hasLength(1));
      });
    });

    test('a room without a voice, or a dead microphone, is said', () {
      for (final db in [-60.0, -160.0]) {
        _inRoom((r) {
          listening(r);
          levels(r, [(9900, db)]);
          expect(r.jury.micTest, JuryMicTest.listening);
          r.pass(200);
          expect(r.jury.micTest, JuryMicTest.quiet);
          expect(r.ear.isOpen, isFalse);
          listening(r);
        });
      }
    });

    test('refused: in without it, or again after the settings', () {
      _inRoom((r) {
        r.ear.grants = false;
        unawaited(r.jury.testMic());
        r.pass(300);
        expect(r.jury.micTest, JuryMicTest.refused);
        expect(r.log, ['permission']);
        r.jury.lifecycle(AppLifecycleState.paused);
        r.jury.lifecycle(AppLifecycleState.resumed);
        expect(r.jury.micTest, JuryMicTest.waiting);
        unawaited(r.jury.testMic());
        r.pass(300);
        unawaited(r.jury.enter(withMic: false));
        r.untilTurn(JuryTurn.sayName);
        expect(r.jury.micAllowed, isFalse);
        expect(r.log.where((e) => e == 'permission'), hasLength(2));
        expect(r.log, isNot(contains('open for the level')));
      });
    });

    test('one that fails says so and can be tried again', () {
      _inRoom((r) {
        r.ear.openFails = true;
        unawaited(r.jury.testMic());
        r.pass(300);
        expect(r.jury.micTest, JuryMicTest.failed);
        r.ear.openFails = false;
        listening(r);
        r.ear.events.add(AudioLabInterruption.captureFailed);
        r.pass(300);
        expect(r.jury.micTest, JuryMicTest.failed);
        expect(r.ear.isOpen, isFalse);
        listening(r);
        r.ear.events.add(AudioLabInterruption.routeChanged);
        r.pass(300);
        expect(r.jury.micTest, JuryMicTest.failed);
        expect(r.jury.phase, JuryPhase.door);
        expect(r.ear.isOpen, isFalse);
      });
    });

    test('leaving the app stops it, the permission window does not', () {
      _inRoom((r) {
        r.ear.permission = Completer();
        unawaited(r.jury.testMic());
        r.jury.lifecycle(AppLifecycleState.inactive);
        r.ear.permission!.complete();
        r.ear.permission = null;
        r.pass(300);
        expect(r.jury.micTest, JuryMicTest.listening);
        r.jury.lifecycle(AppLifecycleState.paused);
        r.pass(300);
        expect(r.jury.micTest, JuryMicTest.waiting);
        expect(r.ear.isOpen, isFalse);

        final opening = r.ear.opening = Completer<void>();
        unawaited(r.jury.testMic());
        r.pass(300);
        r.jury.lifecycle(AppLifecycleState.paused);
        opening.complete();
        r.ear.opening = null;
        r.pass(300);
        expect(r.jury.micTest, JuryMicTest.waiting);
        expect(r.ear.isOpen, isFalse);
        listening(r);
      });
    });

    test('nobody walks in while it runs', () {
      _inRoom((r) {
        listening(r);
        unawaited(r.jury.enter());
        r.pass(100);
        expect(r.jury.phase, JuryPhase.door);
        expect(r.jury.micOpen, isTrue);
      });
    });
  });

  group('the music at the door', () {
    test('until they are inside, and silent for the microphone', () {
      _inRoom(films: true, (r) {
        expect(r.music.sounding, isTrue);
        unawaited(r.jury.testMic());
        r.pass(200);
        expect(r.ear.isOpen, isFalse, reason: 'it still fades');
        r.pass(100);
        expect(r.music.sounding, isFalse);
        expect(r.ear.isOpen, isTrue);
        r.pass(11000);
        expect(r.jury.micTest, JuryMicTest.quiet);
        expect(r.music.sounding, isTrue, reason: 'on again after the test');
        unawaited(r.jury.enter());
        r.pass(1000);
        expect(r.jury.phase, JuryPhase.opening);
        expect(r.music.sounding, isTrue, reason: 'fades while it opens');
        r.until(() => r.jury.phase == JuryPhase.speaking);
        expect(r.music.log, ['music', 'music off', 'music', 'music off']);
        r.go(JuryTurn.singLower);
        expect(r.music.log, hasLength(4));
      });
    });

    test('leaving the app silences it, coming back starts it again', () {
      _inRoom((r) {
        r.jury.lifecycle(AppLifecycleState.paused);
        r.pass(10);
        expect(r.music.sounding, isFalse);
        r.jury.lifecycle(AppLifecycleState.resumed);
        expect(r.music.sounding, isTrue);
        // Inside it never comes back.
        r.go(JuryTurn.singNote);
        r.jury.lifecycle(AppLifecycleState.paused);
        r.jury.lifecycle(AppLifecycleState.resumed);
        r.pass(1000);
        expect(r.music.sounding, isFalse);
      });
    });

    test('leaving while it fades does not start the exam behind the back', () {
      _inRoom((r) {
        unawaited(r.jury.enter());
        r.pass(200);
        expect(r.jury.phase, JuryPhase.door);
        r.jury.lifecycle(AppLifecycleState.paused);
        r.pass(5000);
        expect(r.jury.phase, JuryPhase.door);
        expect(r.jury.entering, isFalse);
        expect(r.said, isEmpty);
        r.jury.lifecycle(AppLifecycleState.resumed);
        unawaited(r.jury.enter());
        r.until(() => r.jury.phase == JuryPhase.speaking);
      });
    });

    test('one that does not end holds nobody up', () {
      fakeAsync((time) {
        final r = _Room(time)..music.stuck = true;
        unawaited(r.jury.testMic());
        r.pass(2100);
        expect(r.jury.micTest, JuryMicTest.listening);
        r.pass(11000);
        unawaited(r.jury.enter());
        r.pass(5100);
        expect(r.jury.phase, JuryPhase.speaking);
        r.jury.dispose();
        time.flushTimers();
        expect(r.music.disposed, isTrue);
      });
    });
  });

  group('the octave they sing in', () {
    const mic = MeasurementSource.microphone;
    JuryMark lower(int octaves) => JuryMark(
      source: mic,
      right: 0,
      expected: 1,
      octave: 1,
      tallies: [
        JuryTally(JuryHit.octave, asked: 0, given: 0, off: -1200.0 * octaves),
      ],
    );
    const right = JuryMark(source: mic, right: 1, expected: 1);
    List<int> keys(_Room r) => [
      for (final s in r.jury.steps)
        // Claps have no octave.
        if (s.turn != JuryTurn.clap)
          for (final e in s.sound?.events ?? const []) ...e.midiNotes,
    ];

    test('the piano follows, asks once more, and the new answer counts', () {
      _inRoom((r) {
        final before = keys(r);
        r.go(JuryTurn.singNote);
        r.ear.hears = _heard;
        r.marks.addAll([lower(1), right]);
        r.jury.next();
        r.until(() => r.piano.plays == 2);
        expect(r.jury.octave, -1);
        expect(r.jury.newOctave, isTrue);
        expect(keys(r), [for (final k in before) k - 12]);
        expect(r.said, isNot(contains(JuryLine.y15)), reason: 'no reproach');
        r.untilTurn(JuryTurn.singNote);
        expect(r.jury.step.count, (1, 3));
        expect(r.jury.canRepeat, isTrue);
        r.jury.next();
        r.pass(400);
        expect((r.jury.readings.values.single as JuryMark).right, 1);
        expect(r.jury.answers, hasLength(1));
        r.untilTurn(JuryTurn.singNote);
        expect(r.jury.step.count, (2, 3));
        expect(r.jury.newOctave, isFalse);
      });
    });

    test('a misread note finds its way back, and then it stays', () {
      _inRoom((r) {
        final before = keys(r);
        r.go(JuryTurn.singNote);
        r.ear.hears = _heard;
        r.marks.addAll([lower(1), lower(-1), lower(1)]);
        r.jury.next();
        r.pass(400);
        r.untilTurn(JuryTurn.singNote);
        r.jury.next();
        r.pass(400);
        r.untilTurn(JuryTurn.singNote);
        expect(r.jury.octave, 0);
        expect(keys(r), before);
        r.jury.next();
        r.pass(600);
        expect(r.jury.octave, 0);
        expect(r.jury.step.count, (2, 3));
        final first = r.jury.readings.values.single as JuryMark;
        expect((first.right, first.octave), (0, 1), reason: 'never a success');
      });
    });

    test('nowhere the piano or a voice cannot follow', () {
      _inRoom((r) {
        r.go(JuryTurn.singNote);
        r.ear.hears = _heard;
        r.marks.add(lower(3));
        r.jury.next();
        r.pass(600);
        expect(r.jury.octave, 0);
        expect(r.jury.step.count, (2, 3));
      });
    });
  });

  test('answers to the piano can be heard until the exam is left', () {
    fakeAsync((time) {
      final r = _Room(time);
      r.ear.hears = _heard;
      r.go(JuryTurn.sayPiece);
      final kept = r.jury.answers;
      expect(kept, hasLength(9));
      for (final i in kept.keys) {
        final step = r.jury.steps[i];
        expect(step.sound, isNotNull, reason: 'never the piece');
        // The many notes of the vocal range are not kept.
        expect(step.turn, isNot(JuryTurn.singRange));
      }
      r.go(JuryTurn.singPiece);
      expect(r.jury.answers.keys, kept.keys);
      r.jury.dispose();
      time.flushTimers();
      expect(r.jury.answers, isEmpty);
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
      level(900, -58);
      expect(r.jury.step.count, (1, 3));
      level(600, -58);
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
      while (r.jury.phase != JuryPhase.summary) {
        r.jury.next();
        r.pass(300);
      }
      expect(r.log, isNot(contains('open')));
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
        expect(r.jury.micOpen, isTrue);
        r.pass(wait);
        r.jury.next();
        r.until(() => r.said.contains(JuryLine.p10));
        expect(r.said, contains(thanks), reason: '$wait');
        expect(
          r.said,
          isNot(contains(thanks == JuryLine.a08 ? JuryLine.a09 : JuryLine.a08)),
        );
      });
    }
  });

  // One second of an empty room, and of a voice in it.
  final quiet = JuryHeard(
    Int16List.fromList([for (var i = 0; i < 48000; i++) i.isEven ? 9 : -9]),
    48000,
    MeasurementSource.microphone,
  );
  JuryHeard voice([int seconds = 2]) => JuryHeard(
    Int16List.fromList([
      for (var i = 0; i < 48000 * seconds; i++)
        i < 24000 || i > 48000 * seconds - 12000
            ? (i.isEven ? 9 : -9)
            : (6000 * sin(i * 2 * pi * 220 / 48000)).round(),
    ]),
    48000,
    MeasurementSource.microphone,
  );
  const mic = MeasurementSource.microphone;

  group('asking again', () {
    test('silence: twice, then the exam goes on', () {
      _inRoom((r) {
        r.go(JuryTurn.singNote);
        r.ear.hears = quiet;
        for (var time = 1; time <= 2; time++) {
          r.jury.next();
          r.until(() => r.jury.line == JuryLine.y15);
          expect(r.jury.hint, JuryHint.closer);
          expect(r.jury.unheard, time);
          r.untilTurn(JuryTurn.singNote);
          expect(r.jury.step.count, (1, 3));
          expect(r.piano.plays, 1 + time, reason: 'the question sounds again');
        }
        r.jury.next();
        r.until(() => r.jury.line == JuryLine.y14);
        r.untilTurn(JuryTurn.singNote);
        expect(r.jury.step.count, (2, 3));
        expect(r.jury.hint, isNull);
        expect(r.jury.unheard, 2);
        expect(r.jury.repeats, 0, reason: "the learner's own is not used");
        expect(r.jury.canRepeat, isTrue);
        expect(r.jury.answered, isEmpty);
        expect(r.jury.gone, contains(JurySection.singleTone));
        expect(r.reads, isEmpty, reason: 'nothing to measure');
        expect(
          (r.jury.readings.values.single as JuryMark).status,
          JuryMarkStatus.unheard,
        );
      });
    });

    test('nobody has to tap: a silent microphone asks by itself', () {
      _inRoom((r) {
        r.go(JuryTurn.singNote);
        r.ear.hears = quiet;
        r.pass(11900);
        expect(r.jury.phase, JuryPhase.turn);
        r.pass(200);
        expect(r.jury.line, JuryLine.y15);
        expect(r.ear.isOpen, isFalse);
      });
    });

    test('someone who is just starting is not cut off', () {
      _inRoom((r) {
        r.go(JuryTurn.singNote);
        r.ear.hears = quiet;
        levels(r, [(8800, -60), (400, -30)]);
        expect(r.jury.phase, JuryPhase.turn);
        r.ear.hears = voice();
        levels(r, [(1200, -30)]);
        expect(r.jury.micOpen, isTrue);
        r.jury.next();
        r.pass(100);
        expect(r.said, isNot(contains(JuryLine.y15)));
      });
    });

    test('with a screen reader the learner has all the time they need', () {
      _inRoom((r) {
        r.go(JuryTurn.singNote);
        r.jury.holdLines = true;
        r.jury.next();
        r.until(() => r.jury.phase == JuryPhase.speaking);
        r.pass(300);
        r.jury.next();
        r.ear.hears = quiet;
        r.untilTurn(JuryTurn.singNote);
        r.pass(60000);
        expect(r.jury.phase, JuryPhase.turn);
        r.jury.next();
        r.pass(100);
        expect(r.jury.line, JuryLine.y15);
      });
    });

    test('never without a microphone that is known to have worked', () {
      _inRoom((r) {
        r.ear
          ..grants = false
          ..hears = quiet;
        r.go(JuryTurn.singLower);
        expect(r.said, isNot(contains(JuryLine.y15)));
        r.jury.next();
        r.pass(400);
      });
      _inRoom((r) {
        r.go(JuryTurn.singNote);
        r.ear.hears = quiet;
        r.ear.events.add(AudioLabInterruption.captureFailed);
        r.pass(100);
        r.jury.next();
        r.pass(400);
        expect(r.said, isNot(contains(JuryLine.y15)));
      });
    });

    test('claps that have nothing to do with the rhythm', () {
      _inRoom((r) {
        r.go(JuryTurn.clap);
        r.ear.hears = voice();
        r.marks.addAll(const [
          JuryMark(source: mic, right: 1, expected: 6, unrelated: true),
          JuryMark.none(JuryMarkStatus.unheard, mic),
          JuryMark(source: mic, right: 2, expected: 6, unrelated: true),
        ]);
        r.jury.next();
        r.until(() => r.jury.line == JuryLine.y07);
        expect(r.jury.hint, JuryHint.listenFirst);
        r.untilTurn(JuryTurn.clap);
        r.jury.next();
        r.until(() => r.jury.line == JuryLine.y15);
        expect(r.jury.hint, JuryHint.clapClearly);
        r.untilTurn(JuryTurn.clap);
        final asked = r.jury.steps.indexOf(r.jury.step);
        expect(
          (r.jury.readings[asked]! as JuryMark).right,
          1,
          reason: 'what could not be measured does not replace what was',
        );
        r.jury.next();
        r.until(() => r.jury.line == JuryLine.y14);
        r.untilTurn(JuryTurn.clap);
        expect(r.jury.step.level, 2);
        expect((r.jury.readings[asked]! as JuryMark).right, 2);
        expect(r.jury.replays, {asked: 2});
        expect(r.jury.unheard, 0);
      });
    });

    test('a slip or two is no reason', () {
      _inRoom((r) {
        r.go(JuryTurn.clap);
        r.ear.hears = voice();
        r.marks.add(
          const JuryMark(source: mic, right: 4, expected: 6, missed: 2),
        );
        r.jury.next();
        r.pass(100);
        r.untilTurn(JuryTurn.clap);
        expect(r.jury.step.level, 2);
        expect(r.jury.replays, isEmpty);
      });
    });

    test('a measurement that broke down is not the learner\'s to repeat', () {
      _inRoom((r) {
        r.go(JuryTurn.clap);
        r.ear.hears = voice();
        r.reading = Completer()..completeError(StateError('reader'));
        r.reading!.future.ignore();
        r.jury.next();
        r.pass(100);
        r.untilTurn(JuryTurn.clap);
        expect(r.jury.step.level, 2);
      });
    });

    test('an unheard piece is not thanked for, nor asked for lower', () {
      _inRoom((r) {
        r.go(JuryTurn.singPiece);
        r.ear.hears = quiet;
        final before = r.said.length;
        for (var time = 0; time < 2; time++) {
          r.pass(19000);
          expect(r.jury.phase, JuryPhase.turn);
          r.until(() => r.jury.line == JuryLine.y15);
          r.untilTurn(JuryTurn.singPiece);
        }
        r.until(() => r.jury.line == JuryLine.a10);
        expect(
          r.said.sublist(before),
          [JuryLine.y15, JuryLine.y15, JuryLine.a10],
          reason: 'no "let us go on" when only the goodbye is left',
        );
        expect(r.jury.answered, isNot(contains(JurySection.piece)));
      });
    });

    test("the learner's repeat drops the answer before it", () {
      _inRoom((r) {
        r.go(JuryTurn.clap);
        r.ear.hears = voice();
        r.marks.add(
          const JuryMark(source: mic, right: 1, expected: 6, unrelated: true),
        );
        r.jury.next();
        r.until(() => r.jury.line == JuryLine.y07);
        final asked = r.jury.steps.indexOf(r.jury.step);
        r.untilTurn(JuryTurn.clap);
        expect(r.jury.readings, contains(asked));
        r.jury.again();
        r.pass(400);
        expect(r.jury.repeats, 1);
        expect(r.jury.readings, isNot(contains(asked)));
      });
    });
  });

  test('the tap itself is cut out of what was heard', () {
    _inRoom((r) {
      r.go(JuryTurn.singNote);
      r.ear.hears = voice(3);
      r.pass(1000);
      r.jury.touch();
      r.pass(200);
      r.jury.next();
      r.pass(100);
      expect(r.lengths, [48000 * 3 - 48000 * 200 ~/ 1000]);
      // Ending by itself takes nothing away.
      r.untilTurn(JuryTurn.singNote);
      levels(r, [(500, -60), (1500, -30), (2600, -60)]);
      expect(r.lengths.last, 48000 * 3);
    });
  });

  test('the quietest room so far is known to the next answers', () {
    _inRoom((r) {
      r.go(JuryTurn.singNote);
      r.ear.hears = voice();
      r.marks.addAll(const [
        JuryMark(source: mic, right: 1, expected: 1, roomDb: -61),
        JuryMark(source: mic, right: 1, expected: 1, roomDb: -48),
        JuryMark.none(JuryMarkStatus.noisy, mic, roomDb: -90),
      ]);
      r.go(JuryTurn.clap);
      expect(r.rooms, [
        null,
        // Two notes, the way up and down of the vocal range, two melodies and
        // the third.
        for (var i = 0; i < 7; i++) -61,
      ]);
    });
  });

  test('the piece is over when it stays quiet, not in a long pause', () {
    _inRoom((r) {
      r.go(JuryTurn.singPiece);
      r.ear.hears = voice();
      // Each pause is longer than what ends a melody.
      levels(r, [
        (500, -60),
        (8000, -30),
        (5500, -60),
        (6000, -30),
        (5500, -60),
        (4000, -30),
        (7500, -60),
      ]);
      expect(r.jury.phase, JuryPhase.turn);
      levels(r, [(1000, -60)]);
      expect(r.jury.phase, isNot(JuryPhase.turn));
      r.pass(400);
      expect(r.jury.answered, contains(JurySection.piece));
    });
  });

  test('a few notes and a silence are not yet the end of the piece', () {
    _inRoom((r) {
      r.go(JuryTurn.singPiece);
      r.ear.hears = voice();
      levels(r, [(500, -60), (3000, -30), (14000, -60)]);
      expect(r.jury.phase, JuryPhase.turn);
      levels(r, [(2500, -60)]);
      expect(r.jury.phase, isNot(JuryPhase.turn), reason: 'nor for ever');
    });
  });

  test('whoever asks the jury something hears it once more', () {
    _inRoom((r) {
      r.go(JuryTurn.singMelody);
      r.ear.hears = voice();
      // Once while it is quiet, once when the turn is over.
      const talked = JuryMark.none(JuryMarkStatus.spoken, mic);
      r.marks.addAll([talked, talked]);
      final step = r.jury.step;
      levels(r, [(500, -60), (1200, -30), (3500, -60)]);
      expect(r.jury.line, JuryLine.p04);
      expect(r.jury.repeats, 0, reason: 'their own is not used');
      r.untilTurn(JuryTurn.singMelody);
      expect(r.jury.step.sound, same(step.sound));
      expect(r.jury.hint, JuryHint.singIt);
    });
  });

  test('a question first, then the answer and the button', () {
    _inRoom((r) {
      r.go(JuryTurn.singMelody);
      r.ear.hears = voice();
      const answer = JuryMark(source: mic, right: 3, expected: 4, wrong: 1);
      r.marks.addAll([
        const JuryMark.none(JuryMarkStatus.spoken, mic),
        answer,
        answer,
      ]);
      levels(r, [(500, -60), (1200, -30), (900, -60), (2000, -30)]);
      expect(r.reads, hasLength(1), reason: 'looked at while they talked');
      r.jury.next();
      r.pass(400);
      expect(r.jury.answered, contains(JurySection.melody));
      expect(r.jury.readings.values.last, answer);
    });
  });

  test('a cough does not keep the jury waiting', () {
    _inRoom((r) {
      r.go(JuryTurn.singNote);
      r.ear.hears = voice();
      r.marks.add(const JuryMark.none(JuryMarkStatus.unclear, mic));
      levels(r, [(1000, -60), (100, -30), (12000, -60)]);
      expect(r.jury.line, JuryLine.y15);
    });
  });

  test('the lower start is heard, and does not count as the piece', () {
    _inRoom((r) {
      r.go(JuryTurn.singLower);
      r.ear.hears = voice();
      expect(r.jury.micOpen, isTrue);
      levels(r, [(500, -60), (3000, -30), (4000, -60)]);
      expect(r.jury.phase, JuryPhase.turn, reason: 'a pause is not its end');
      // Nobody has to find the button after it.
      levels(r, [(2700, -60)]);
      expect(r.jury.micOpen, isFalse);
      r.pass(400);
      expect(r.reads.single.turn, JuryTurn.singLower);
      expect(r.jury.answered, isEmpty);
      r.until(() => r.jury.line == JuryLine.a10);
    });
  });

  group('the vocal range', () {
    int note(_Room r) => r.jury.step.sound!.events.single.midiNotes.single;

    /// Sings one note after the other until the part is over; what was asked.
    List<int> climb(_Room r, {int most = 60}) {
      final asked = <int>[];
      while (asked.length < most) {
        r.until(
          () =>
              r.jury.phase == JuryPhase.turn ||
              r.jury.line == JuryLine.a05 ||
              r.jury.phase == JuryPhase.summary,
        );
        if (r.jury.step.turn != JuryTurn.singRange) break;
        asked.add(note(r));
        levels(r, [(500, -60), (900, -30), (1300, -60)]);
      }
      return asked;
    }

    test('note by note up and then down, as far as the voice goes', () {
      _inRoom(films: true, (r) {
        r.go(JuryTurn.singRange);
        final start = note(r), before = r.said.length;
        r.ear.hears = voice();
        final asked = climb(r);
        final up = [
          for (final n in rangeLadderNotes)
            if (n >= start && n <= 67) n,
        ];
        final down = [
          for (final n in rangeLadderNotes.reversed)
            if (n <= start && n >= 48) n,
        ];
        expect(asked, [...up, 69, 69, ...down, 47, 47]);
        final reading = r.jury.readings.values.last as RangeReading;
        expect(reading.bounds!.lowMidi, 48);
        expect(reading.bounds!.highMidi, 67);
        expect(r.jury.answered, contains(JurySection.range));
        // A good word now and then; no reproach at the end of the voice.
        r.until(() => r.jury.line == JuryLine.a05);
        final said = r.said.sublist(before);
        expect(said.removeLast(), JuryLine.a05);
        expect(said, everyElement(isIn(JuryLine.praises)));
        // The start sung again is no new note and earns no word.
        expect(said, hasLength(((up.length + down.length - 1) / 4).ceil()));
        expect(r.jury.unheard, 0);
      });
    });

    test('the way down begins at the start note', () {
      RangeLadder sing(RangeLadder l, int? midi) =>
          l.record(midi == null ? null : midiToHz(midi));
      final start = RangeLadder.start(60, downFromStart: true);
      // Past the start: back to it, and a miss there is not the lowest note.
      var l = sing(start, 60);
      expect(l.currentMidi, 62);
      l = sing(sing(l, null), null);
      expect((l.currentMidi, l.direction), (60, RangeDirection.down));
      expect(sing(l, 60).currentMidi, 59);
      l = sing(sing(l, null), null);
      expect((l.currentMidi, l.done), (59, false));
      expect(sing(sing(l, null), null).done, isTrue);
      // Never reached, or only just sung: straight to the one below.
      expect(sing(sing(start, null), null).currentMidi, 59);
      expect(sing(start, 60).skipDirection().currentMidi, 59);
      // The range test of its own goes on as before.
      l = sing(RangeLadder.start(60), 60);
      expect(l.skipDirection().currentMidi, 59);
      expect(sing(sing(l, null), null).currentMidi, 59);
    });

    test('it begins at a note that was just sung right', () {
      for (final right in [true, false]) {
        _inRoom((r) {
          final placed = r.jury.steps
              .firstWhere((s) => s.turn == JuryTurn.singRange)
              .sound!;
          final singles = [
            for (final s in r.jury.steps)
              if (s.turn == JuryTurn.singNote)
                s.sound!.events.single.midiNotes.single,
          ];
          r.ear.hears = voice();
          r.marks.addAll([
            // Only the last one, or none of them.
            for (final right in [false, false, right])
              JuryMark(source: mic, right: right ? 1 : 0, expected: 1),
          ]);
          r.go(JuryTurn.singRange);
          final start = note(r);
          if (right) {
            expect(singles.last - start, inInclusiveRange(0, 1));
          } else {
            expect(start, placed.events.single.midiNotes.single);
          }
          expect(rangeLadderNotes, contains(start));
          expect(
            r.said.sublist(r.said.length - 4),
            [JuryLine.p08, JuryLine.p14, JuryLine.p15, JuryLine.p16],
            reason: 'explained before the first note',
          );
        });
      }
    });

    test('the same note in another octave is not reached', () {
      _inRoom((r) {
        r.off = -12;
        r.go(JuryTurn.singRange);
        final start = note(r);
        r.ear.hears = voice();
        final asked = climb(r);
        expect(asked.take(2), [start, start]);
        expect(asked, hasLength(4));
        expect(r.jury.octave, 0, reason: 'the piano does not follow here');
        expect((r.jury.readings.values.last as RangeReading).bounds, isNull);
      });
    });

    test('silence ends a way, without asking for it again and again', () {
      _inRoom((r) {
        r.go(JuryTurn.singRange);
        final before = r.said.length;
        r.ear.hears = quiet;
        // Before the first note it only says that they did not understand.
        r.untilTurn(JuryTurn.singRange);
        r.pass(11900);
        expect(r.jury.phase, JuryPhase.turn);
        r.until(() => r.jury.line == JuryLine.y15);
        r.untilTurn(JuryTurn.singRange);
        r.pass(12100);
        // The second silence on a note is given more time than the first.
        for (final ms in [8100, 5100, 8100]) {
          r.untilTurn(JuryTurn.singRange);
          r.pass(ms - 200);
          expect(r.jury.phase, JuryPhase.turn);
          r.pass(200);
          expect(r.jury.phase, isNot(JuryPhase.turn));
        }
        r.until(() => r.jury.line == JuryLine.a05);
        expect(r.said.sublist(before), [JuryLine.y15, JuryLine.a05]);
        expect(r.jury.unheard, 1);
        final last = r.jury.readings.values.last as JuryMark;
        expect(last.status, JuryMarkStatus.unheard);
      });
    });

    test('"that is my limit" ends one way and keeps the note just sung', () {
      _inRoom((r) {
        r.go(JuryTurn.singRange);
        final start = note(r);
        r.ear.hears = voice();
        r.jury.next();
        r.pass(300);
        r.untilTurn(JuryTurn.singRange);
        expect(note(r), lessThan(start));
        expect(r.jury.ladder!.reached, {start});
        r.jury.next();
        r.until(() => r.jury.line == JuryLine.a05);
        expect(r.jury.ladder!.done, isTrue);
      });
    });

    test('a pause goes on from the same note', () {
      _inRoom((r) {
        r.go(JuryTurn.singRange);
        r.ear.hears = voice();
        final asked = climb(r, most: 3);
        r.untilTurn(JuryTurn.singRange);
        final at = note(r), reached = r.jury.ladder!.reached;
        expect(at, greaterThan(asked.last));
        r.jury.pause();
        r.pass(1000);
        final before = r.said.length;
        unawaited(r.jury.resume());
        r.untilTurn(JuryTurn.singRange);
        expect(note(r), at);
        expect(r.jury.ladder!.reached, reached);
        expect(r.said, hasLength(before), reason: 'no second introduction');
      });
    });

    test('without a microphone one tap is enough', () {
      _inRoom((r) {
        r.ear.grants = false;
        r.go(JuryTurn.singRange);
        r.jury.next();
        r.until(() => r.jury.line == JuryLine.a05);
        expect(r.jury.readings, isEmpty);
        expect(r.jury.gone, contains(JurySection.range));
      });
    });

    test('the bar never goes back', () {
      _inRoom((r) {
        var last = 0.0;
        r.jury.addListener(() {
          final now = r.jury.progress;
          if (now < last) r.broken.add('the bar went back to $now');
          last = now;
        });
        r.go(JuryTurn.singRange);
        r.ear.hears = voice();
        climb(r);
        r.go(JuryTurn.sayPiece);
      });
    });

    test('the pitch is followed only while a note of it is listened to', () {
      _inRoom((r) {
        void sing(double? hz) {
          r.ear.pitches.add(hz);
          r.pass(10);
        }

        r.go(JuryTurn.singNote);
        expect(r.ear.pitches.hasListener, isFalse);
        r.go(JuryTurn.singRange);
        var told = 0;
        r.jury.addListener(() => told++);
        sing(262);
        expect(r.jury.pitch.value.hz, 262);
        sing(null);
        expect(r.jury.pitch.value.hz, isNull);
        sing(330);
        final before = r.jury.pitch.value;
        sing(330);
        expect(r.jury.pitch.value, isNot(before), reason: 'a look of its own');
        expect(told, 0, reason: 'the whole page is not built for it');
        r.jury.pause();
        r.pass(100);
        expect(r.jury.pitch.value.hz, isNull);
        expect(r.ear.pitches.hasListener, isFalse);
        r.jury.resume();
        r.untilTurn(JuryTurn.singRange);
        sing(262);
        r.ear.pitches.addError(StateError('worker'));
        r.pass(10);
        expect(r.jury.pitch.value.hz, isNull);
        expect(r.jury.phase, JuryPhase.turn, reason: 'the turn goes on');
      });
    });
  });

  group('the good word comes at once', () {
    const all = JuryMark(source: mic, right: 4, expected: 4);
    const half = JuryMark(source: mic, right: 2, expected: 4, missed: 2);
    const slip = JuryMark(source: mic, right: 3, expected: 4, wrong: 1);

    /// Milliseconds of quiet until the turn is over.
    int quietUntilOver(_Room r) {
      for (var ms = 0; ms < 4000; ms += 100) {
        if (r.jury.phase != JuryPhase.turn) return ms;
        levels(r, [(100, -60)]);
      }
      return 4000;
    }

    test('after a right melody, not after the usual wait', () {
      for (final (mark, soonest, latest) in [
        (all, 300, 700),
        // Whole, with a slip: they may want to begin again.
        (slip, 2200, 2700),
        // Half of it is missing: they are remembering how it went on.
        (half, 3400, 3900),
      ]) {
        _inRoom(films: true, (r) {
          r.go(JuryTurn.singMelody);
          r.ear.hears = voice();
          r.marks.addAll([mark, mark]);
          levels(r, [(500, -60), (2800, -30)]);
          expect(quietUntilOver(r), inInclusiveRange(soonest, latest));
          r.pass(100);
          expect(r.ear.isOpen, isFalse);
          if (mark == all) {
            expect(JuryLine.praises, contains(r.jury.line));
            expect(r.reads, hasLength(1), reason: 'measured only once');
            expect(r.jury.readings.values.single, all);
            expect(r.jury.answers, hasLength(1));
          } else {
            expect(r.jury.line, isNull);
          }
        });
      }
    });

    test('a breath in the middle does not end the melody', () {
      _inRoom((r) {
        r.go(JuryTurn.singMelody);
        r.ear.hears = voice();
        r.marks.addAll([half, all]);
        levels(r, [(500, -60), (1400, -30), (900, -60)]);
        expect(r.reads, hasLength(1));
        expect(r.jury.micOpen, isTrue);
        levels(r, [(1400, -30)]);
        expect(quietUntilOver(r), lessThan(800));
        expect(r.jury.readings.values.single, all);
      });
    });

    test('what comes while it is measured belongs to the answer', () {
      _inRoom((r) {
        r.go(JuryTurn.singMelody);
        r.ear.hears = voice();
        r.marks.addAll([all, half, half]);
        final slow = r.reading = Completer<void>();
        levels(r, [(500, -60), (1400, -30), (500, -60)]);
        expect(r.reads, hasLength(1));
        levels(r, [(300, -30)]);
        slow.complete();
        r.pass(10);
        expect(r.jury.phase, JuryPhase.turn);
        expect(r.jury.readings, isEmpty);
      });
    });

    test('a rhythm is not over before its longest gap is', () {
      _inRoom((r) {
        r.go(JuryTurn.clap);
        r.ear.hears = voice();
        final onsets = [
          for (final e in r.jury.step.sound!.events) e.startSeconds * 1000,
        ];
        var gap = 0.0;
        for (var i = 1; i < onsets.length; i++) {
          gap = max(gap, onsets[i] - onsets[i - 1]);
        }
        levels(r, [
          (500, -60),
          for (var i = 0; i < 6; i++) ...[(100, -20), (300, -60)],
        ]);
        final quiet = 300 + quietUntilOver(r);
        expect(quiet, greaterThanOrEqualTo(gap));
        expect(quiet, lessThan(2600));
      });
    });
  });

  group('films', () {
    test('the door, then every line to its end', () {
      _inRoom(films: true, (r) {
        r.film!.line = const Duration(seconds: 20);
        unawaited(r.jury.enter());
        r.pass(3900);
        expect(r.jury.phase, JuryPhase.opening);
        r.pass(200);
        expect(r.jury.line, JuryLine.a01);
        expect(r.film!.ready, contains(JuryLine.a01b.clip));
        // Longer than it takes to read.
        r.pass(19500);
        expect(r.jury.line, JuryLine.a01);
        r.pass(1000);
        expect(r.jury.line, JuryLine.a01b);
      });
    });

    test('leaving while the door opens comes back into the room', () {
      _inRoom(films: true, (r) {
        unawaited(r.jury.enter());
        r.pass(1000);
        r.jury.pause();
        r.pass(10000);
        expect(r.jury.phase, JuryPhase.paused);
        expect(r.log, contains('film hush'));
        unawaited(r.jury.resume());
        r.pass(300);
        expect(r.jury.line, JuryLine.a01);
      });
    });

    test('a film that cannot be played leaves the words to be read', () {
      _inRoom(films: true, (r) {
        r.film!.broken = true;
        unawaited(r.jury.enter());
        r.until(() => r.jury.line == JuryLine.a01);
        r.pass(JuryLine.a01.reading.inMilliseconds - 300);
        expect(r.jury.line, JuryLine.a01);
        r.pass(1000);
        expect(r.jury.line, JuryLine.a01b);
      });
    });

    test('films that never end hold nobody up', () {
      _inRoom(films: true, (r) {
        r.film!.stuck = true;
        r.ear.hears = voice();
        r.go(JuryTurn.singRange);
        expect(r.jury.micOpen, isTrue);
      });
    });

    test('eyes down before the piano, up again before the microphone', () {
      _inRoom(films: true, (r) {
        r.go(JuryTurn.getReady);
        r.log.clear();
        r.jury.next();
        r.untilTurn(JuryTurn.singNote);
        expect(r.log.where((e) => !e.startsWith('film P')), [
          'film down',
          'play',
          'film sounding',
          'played',
          'stop',
          'film up',
          'open',
        ]);
      });
    });

    test('nobody goes back to listening between two lines', () {
      _inRoom(films: true, (r) {
        r.go(JuryTurn.getReady);
        final faces = r.film!.faces;
        expect(faces, [
          for (final l in [JuryLine.a01, JuryLine.a01b]) ...[l.clip, 'hold'],
          'listen',
          for (final l in [JuryLine.a02, JuryLine.a03, JuryLine.a04]) ...[
            l.clip,
            'hold',
          ],
          'listen',
        ]);
        faces.clear();
        r.jury.next();
        r.untilTurn(JuryTurn.singNote);
        r.pass(1000);
        expect(faces, [JuryLine.p01.clip, 'hold', 'keys', 'listen']);
      });
    });

    test('praise only when all of it was right, and at once', () {
      for (final (mark, praised) in [
        (const JuryMark(source: mic, right: 5, expected: 5), true),
        (const JuryMark(source: mic, right: 5, expected: 5, extra: 1), false),
        (const JuryMark(source: mic, right: 4, expected: 5, missed: 1), false),
        (const JuryMark.none(JuryMarkStatus.noisy, mic), false),
      ]) {
        _inRoom(films: true, (r) {
          r.go(JuryTurn.singMelody);
          expect(
            r.film!.ready.intersection({
              for (final l in JuryLine.praises) l.clip,
            }),
            hasLength(1),
            reason: 'its film is loaded before it is needed',
          );
          r.ear.hears = voice();
          r.marks.add(mark);
          final before = r.said.length;
          r.jury.next();
          r.pass(300);
          expect(r.ear.isOpen, isFalse);
          if (praised) {
            expect(JuryLine.praises, contains(r.jury.line));
            r.until(() => r.jury.line == JuryLine.s08);
          } else {
            expect(r.jury.phase, JuryPhase.reaction);
            expect(r.jury.line, isNull);
            r.pass(700);
            expect(r.jury.line, JuryLine.s08);
          }
          expect(r.said.length, before + (praised ? 2 : 1));
        });
      }
    });

    test('the praise changes until all of it was said', () {
      _inRoom((r) {
        r.ear.hears = voice();
        r.go(JuryTurn.sayPiece);
        final praise = [
          for (final l in r.said)
            if (JuryLine.praises.contains(l)) l,
        ];
        // Three each of single notes, melodies and rhythms, and the first note
        // of the vocal range.
        expect(praise, hasLength(10));
        expect(praise.take(6).toSet(), JuryLine.praises.toSet());
        expect(praise.skip(6), praise.take(4));
      });
    });

    test('a slow measurement does not hold the exam, and gets no praise', () {
      _inRoom(films: true, (r) {
        r.go(JuryTurn.singMelody);
        r.ear.hears = voice();
        final slow = r.reading = Completer<void>();
        r.jury.next();
        r.pass(2900);
        expect(r.jury.phase, JuryPhase.reaction);
        r.until(() => r.jury.phase == JuryPhase.speaking);
        expect(r.jury.line, JuryLine.s08);
        slow.complete();
        r.pass(10);
        expect(r.jury.readings, hasLength(1));
      });
    });

    test('a call during the praise does not ask the question again', () {
      _inRoom(films: true, (r) {
        r.go(JuryTurn.singMelody);
        r.ear.hears = voice();
        r.jury.next();
        r.pass(300);
        expect(JuryLine.praises, contains(r.jury.line));
        r.jury.pause();
        unawaited(r.jury.resume());
        r.until(() => r.jury.phase == JuryPhase.speaking);
        expect(r.jury.line, JuryLine.s08);
        expect(r.jury.readings, hasLength(1));
      });
    });

    test('nobody judges the piece; every singer is thanked', () {
      _inRoom(films: true, (r) {
        r.go(JuryTurn.singPiece);
        r.ear.hears = voice();
        final before = r.said.length;
        r.pass(12000);
        r.jury.next();
        r.untilTurn(JuryTurn.singLower);
        r.jury.next();
        r.until(() => r.jury.line == JuryLine.a10);
        expect(r.said.sublist(before), [
          JuryLine.a09,
          JuryLine.p10,
          JuryLine.s07,
          JuryLine.a10,
        ]);
      });
    });

    test('the films are let go at the end', () {
      _inRoom(films: true, (r) {
        r.go(JuryTurn.singRange);
        while (r.jury.phase != JuryPhase.summary) {
          r.jury.next();
          r.pass(300);
        }
        expect(r.log, contains('film end'));
      });
    });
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
        r.until(() => r.jury.line == JuryLine.p10);
      });
    });

    test('the permission window is not leaving; going home is', () {
      _inRoom((r) {
        r.ear.permission = Completer();
        unawaited(r.jury.enter());
        r.jury.lifecycle(AppLifecycleState.inactive);
        r.ear.permission!.complete();
        r.pass(600);
        expect(r.jury.phase, JuryPhase.speaking);
      });
      _inRoom((r) {
        r.ear.permission = Completer();
        unawaited(r.jury.enter());
        r.jury.lifecycle(AppLifecycleState.paused);
        r.ear.permission!.complete();
        r.pass(600);
        expect(r.jury.phase, JuryPhase.door);
        expect(r.jury.entering, isFalse);
        unawaited(r.jury.enter());
        r.pass(600);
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
      r.pass(60000);
      expect(r.jury.line, JuryLine.a01b);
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
