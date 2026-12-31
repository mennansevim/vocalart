import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/audio/take_controller.dart';
import 'package:resonia/choir/audio/take_engine.dart';
import 'package:resonia/choir/audio/wav_io.dart';
import 'package:resonia/choir/domain/submission.dart';
import 'package:resonia/choir/midi/part_renderer.dart';
import 'package:resonia/domain/audio/capture_quality.dart';

class FakeCapture implements TakeCapture {
  final events = StreamController<TakeInterruption>.broadcast();
  final levels = StreamController<double>.broadcast();
  var lagMs = 100;
  var stopped = 0, cancelled = 0;
  String? vocalPath, accompanimentPath;
  Object? failStart;
  bool failCleanup = false;
  int started = 0;
  AudioRouteSnapshot currentRoute = const AudioRouteSnapshot.unknown();
  Completer<void>? startGate;
  Completer<void>? stopGate;
  int routeReads = 0;
  int? stallRouteRead;
  int? failRouteRead;
  final stalledRoute = Completer<AudioRouteSnapshot>();

  /// What the mic "heard", written on stop like a real recorder.
  Int16List recorded = Int16List(0);

  @override
  Stream<TakeInterruption> get interruptions => events.stream;
  @override
  Stream<double> get levelsDb => levels.stream;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<AudioRouteSnapshot> route() async {
    final read = ++routeReads;
    if (read == failRouteRead) throw StateError('route failed');
    return read == stallRouteRead ? stalledRoute.future : currentRoute;
  }

  @override
  Future<int> start({
    required String vocalPath,
    String? accompanimentPath,
  }) async {
    if (failStart != null) throw failStart!;
    started++;
    this.vocalPath = vocalPath;
    this.accompanimentPath = accompanimentPath;
    if (startGate case final pending?) await pending.future;
    return lagMs;
  }

  @override
  Future<void> stop() async {
    stopped++;
    if (failCleanup) throw StateError('stop failed');
    if (stopGate case final pending?) await pending.future;
    await File(vocalPath!).writeAsBytes(encodeWav(recorded, 1000));
  }

  @override
  Future<void> cancel() async {
    cancelled++;
    if (failCleanup) throw StateError('cancel failed');
  }

  @override
  Future<void> close() async {}
}

void main() {
  late Directory dir;
  late FakeCapture capture;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('take-');
    capture = FakeCapture();
  });
  tearDown(() => dir.delete(recursive: true));

  RenderedPart part() => RenderedPart(
    samples: Int16List(3000),
    sampleRateHz: 1000,
    countInSamples: 1000,
  );

  TakeController controller({bool accompanied = true}) => TakeController(
    capture: capture,
    workDirectory: dir,
    maxSeconds: 600,
    render: accompanied ? () async => part() : null,
  );

  for (final stallAt in [1, 2]) {
    test('quartet times out a stalled route probe (read=$stallAt)', () async {
      final audio = FakeCapture()..stallRouteRead = stallAt;
      final take = TakeController(
        capture: audio,
        workDirectory: dir,
        maxSeconds: 600,
        expectedRoute: audio.currentRoute,
      );
      addTearDown(take.dispose);
      await take.begin().timeout(const Duration(seconds: 6));
      expect(audio.started, stallAt - 1);
      expect(take.phase, TakePhase.interrupted);
      expect(audio.cancelled, stallAt - 1);
      expect(take.dryVoice, isNull);
      expect(audio.stalledRoute.isCompleted, isFalse);
      audio.stalledRoute.complete(audio.currentRoute);
      await pumpEventQueue();
      expect(take.phase, TakePhase.interrupted);
    });
  }

  for (final failAt in [1, 2, 3]) {
    test(
      'quartet rejects failed route read on unknown route ($failAt)',
      () async {
        capture.failRouteRead = failAt;
        final take = TakeController(
          capture: capture,
          workDirectory: dir,
          maxSeconds: 600,
          render: () async => part(),
          expectedRoute: capture.currentRoute,
        );
        addTearDown(take.dispose);
        await take.begin();
        if (failAt == 3) {
          expect(take.phase, TakePhase.recording);
          await take.finish();
          expect(await File(capture.vocalPath!).exists(), isFalse);
        }
        expect(take.phase, TakePhase.interrupted);
        expect(take.dryVoice, isNull);
        expect(capture.started, failAt == 1 ? 0 : 1);
        expect(capture.cancelled, failAt == 2 ? 1 : 0);
        expect(capture.stopped, failAt == 3 ? 1 : 0);
      },
    );
  }

  for (final reportsInterruption in [false, true]) {
    test(
      'quartet rejects audio changes while native start is pending (event=$reportsInterruption)',
      () async {
        final take = TakeController(
          capture: capture,
          workDirectory: dir,
          maxSeconds: 600,
          expectedRoute: capture.currentRoute,
        );
        addTearDown(take.dispose);
        final phases = <TakePhase>[];
        take.addListener(() => phases.add(take.phase));
        final start = capture.startGate = Completer<void>();
        final beginning = take.begin();
        await pumpEventQueue();
        expect(capture.vocalPath, isNotNull);
        if (reportsInterruption) {
          capture.events.add(TakeInterruption.focusLost);
        } else {
          capture.currentRoute = const AudioRouteSnapshot(
            input: AudioRouteKind.builtIn,
            output: AudioRouteKind.builtIn,
          );
        }
        await pumpEventQueue();
        expect(capture.cancelled, 0);
        start.complete();
        await beginning;
        expect(take.phase, TakePhase.interrupted);
        expect(
          take.interruption,
          reportsInterruption
              ? TakeInterruption.focusLost
              : TakeInterruption.routeChanged,
        );
        expect(capture.cancelled, 1);
        expect(phases, isNot(contains(TakePhase.recording)));
        expect(take.dryVoice, isNull);
      },
    );
  }

  test(
    'quartet rejects a reported interruption while stopping on the same route',
    () async {
      final take = TakeController(
        capture: capture,
        workDirectory: dir,
        maxSeconds: 600,
        render: () async => part(),
        expectedRoute: capture.currentRoute,
      );
      addTearDown(take.dispose);
      await take.begin();
      capture.recorded = Int16List(3200)..[1500] = 9000;
      final stop = capture.stopGate = Completer<void>();
      final finishing = take.finish();
      expect(take.phase, TakePhase.mixing);
      await take.finish();
      expect(capture.stopped, 1);
      capture.events.add(TakeInterruption.focusLost);
      await pumpEventQueue();
      stop.complete();
      await finishing;
      expect(take.phase, TakePhase.interrupted);
      expect(take.interruption, TakeInterruption.focusLost);
      expect(take.dryVoice, isNull);
      expect(await File(capture.vocalPath!).exists(), isFalse);
      expect(await File(take.resultPath).exists(), isFalse);
    },
  );

  for (final interrupted in [false, true]) {
    test(
      'quartet locks after unconfirmed capture cleanup (interrupt=$interrupted)',
      () async {
        final take = TakeController(
          capture: capture,
          workDirectory: dir,
          maxSeconds: 600,
          expectedRoute: capture.currentRoute,
        );
        addTearDown(take.dispose);
        await take.begin();
        capture.failCleanup = true;
        if (interrupted) {
          capture.events.add(TakeInterruption.focusLost);
          await pumpEventQueue();
        } else {
          await take.finish();
        }
        expect(take.phase, TakePhase.failed);
        expect(take.cleanupFailed, isTrue);
        expect(take.dryVoice, isNull);
        capture.failCleanup = false;
        await take.begin();
        expect(capture.started, 1);
        expect(take.phase, TakePhase.failed);
      },
    );
  }

  test('an accompanied take plays the render and joins the voice', () async {
    final take = controller();
    await take.begin();
    expect(take.phase, TakePhase.recording);
    expect(capture.accompanimentPath, isNotNull);
    expect(await File(capture.accompanimentPath!).exists(), isTrue);
    expect(take.countIn, const Duration(seconds: 1));

    capture.recorded = Int16List(3200)..[1500] = 9000;
    await take.finish();
    expect(take.phase, TakePhase.review);
    expect(take.kind, TakeKind.accompaniedMix);
    expect(capture.stopped, 1);
    final mixed = readWav(await File(take.resultPath).readAsBytes());
    expect(mixed.samples.length, 2000);
    expect(mixed.samples.indexWhere((s) => s != 0), 400);
    take.dispose();
  });

  test('alignment moves the voice and re-mixes', () async {
    final take = controller();
    await take.begin();
    capture.recorded = Int16List(3200)..[1500] = 9000;
    await take.finish();
    await take.setAlignment(150);
    expect(take.phase, TakePhase.review);
    final mixed = readWav(await File(take.resultPath).readAsBytes());
    expect(mixed.samples.indexWhere((s) => s != 0), 550);
    await take.setAlignment(9999);
    expect(take.alignmentMs, TakeController.alignmentRangeMs);
    take.dispose();
  });

  test('with no accompaniment the take is the voice itself', () async {
    final take = controller(accompanied: false);
    await take.begin();
    expect(capture.accompanimentPath, isNull);
    capture.recorded = Int16List(500)..[10] = 1;
    await take.finish();
    expect(take.kind, TakeKind.unaccompanied);
    expect(take.resultDurationMs, 500);
    take.dispose();
  });

  test('an interruption discards the take and nothing resumes', () async {
    final take = controller();
    await take.begin();
    capture.events.add(TakeInterruption.routeChanged);
    await pumpEventQueue();
    expect(take.phase, TakePhase.interrupted);
    expect(take.interruption, TakeInterruption.routeChanged);
    expect(capture.cancelled, 1);
    await take.finish();
    expect(capture.stopped, 0);
    await take.begin();
    expect(take.phase, TakePhase.recording);
    take.dispose();
  });

  test(
    'stopping before the first note is a failure, not a silent file',
    () async {
      final take = controller();
      await take.begin();
      capture.recorded = Int16List(500);
      await take.finish();
      expect(take.phase, TakePhase.failed);
      take.dispose();
    },
  );

  test('a capture that cannot start reports failure', () async {
    capture.failStart = StateError('no mic');
    final take = controller();
    await take.begin();
    expect(take.phase, TakePhase.failed);
    take.dispose();
  });

  test('leaving mid-take cancels the recorder', () async {
    final take = controller();
    await take.begin();
    take.dispose();
    await pumpEventQueue();
    expect(capture.cancelled, 1);
  });

  test('the piece ending stops the take', () async {
    late void Function() fire;
    Duration? limit;
    final take = TakeController(
      capture: capture,
      workDirectory: dir,
      maxSeconds: 600,
      render: () async => part(),
      timer: (d, f) {
        limit = d;
        fire = f;
        return Timer(const Duration(days: 1), () {});
      },
    );
    await take.begin();
    expect(limit, const Duration(seconds: 3));
    capture.recorded = Int16List(3200);
    fire();
    await pumpEventQueue(times: 200);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(take.phase, TakePhase.review);
    take.dispose();
  });

  test('a reviewed take becomes the accompaniment for a second part', () async {
    final take = controller();
    expect(await take.duetAccompaniment(), isNull, reason: 'no take yet');
    await take.begin();
    capture.recorded = Int16List(3200)..[1500] = 9000;
    await take.finish();
    final layered = await take.duetAccompaniment();
    expect(layered, isNotNull);
    expect(layered!.countInSamples, 1000);
    expect(layered.sampleRateHz, 1000);
    expect(layered.samples.length, 3000);
    // Same clock as the mix (voice at 1500 ms, lag 100 ms) plus the count-in.
    expect(layered.samples.indexWhere((s) => s != 0), 1400);
    expect(layered.samples[1400], (9000 * 0.9).round());
    take.dispose();
  });

  test('an unaccompanied take offers no duet', () async {
    final take = controller(accompanied: false);
    await take.begin();
    capture.recorded = Int16List(500)..[10] = 1;
    await take.finish();
    expect(await take.duetAccompaniment(), isNull);
    take.dispose();
  });

  test('layering keeps the count-in clean and never wraps', () {
    final clicks = Int16List(300)..[10] = 5000;
    final voice = Int16List(300);
    for (var i = 0; i < 300; i++) {
      voice[i] = 30000;
    }
    final out = layerVocal(
      vocal: WavData(samples: voice, sampleRateHz: 1000),
      accompaniment: clicks,
      sampleRateHz: 1000,
      countInSamples: 100,
      offsetMs: 0,
    );
    expect(out.length, 300);
    expect(out.sublist(0, 100).where((s) => s != 0).length, 1);
    expect(out.every((s) => s.abs() <= 32000), isTrue);
  });
}
