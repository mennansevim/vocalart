import 'dart:async';

import 'package:resonia/domain/audio/audio_capture.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/domain/trainers.dart';
import 'package:resonia/trainer/exam/jury/jury_controller.dart';
import 'package:resonia/trainer/exam/jury/jury_ear.dart';

/// Plays for as long as the notes last, unless told otherwise.
class FakePiano implements JuryPiano {
  FakePiano(this.log);
  final List<String> log;
  bool fails = false, sounding = false;
  bool stopFails = false;
  Completer<void>? stopping;
  int plays = 0;

  @override
  Future<bool> play(SoundSpec spec) async {
    plays++;
    log.add('play');
    if (fails) return false;
    sounding = true;
    await Future<void>.delayed(
      Duration(milliseconds: (spec.durationSeconds * 1000).round()),
    );
    sounding = false;
    log.add('played');
    return true;
  }

  @override
  Future<void> stop() async {
    log.add('stop');
    if (stopping case final pending?) await pending.future;
    if (stopFails) throw StateError('piano stop');
    sounding = false;
  }
}

class FakeEar implements JuryEar, AudioRouteProbe {
  FakeEar(this.log);
  final List<String> log;
  final levels = StreamController<double>.broadcast();
  final events = StreamController<AudioLabInterruption>.broadcast();
  bool grants = true, openFails = false, isOpen = false, disposed = false;
  bool shutFails = false;
  AudioRouteSnapshot route = const AudioRouteSnapshot(
    input: AudioRouteKind.builtIn,
    output: AudioRouteKind.wired,
  );
  bool routeFails = false;
  Completer<AudioRouteSnapshot>? routeProbe;

  @override
  Future<AudioRouteSnapshot> currentRoute() async {
    if (routeFails) throw StateError('route unavailable');
    if (routeProbe case final pending?) return pending.future;
    return route;
  }

  /// Holds the next opening, closing or permission answer until completed.
  Completer<void>? opening, closing, permission;

  @override
  Stream<double> get levelDb => levels.stream;
  @override
  Stream<AudioLabInterruption> get interruptions => events.stream;

  @override
  Future<bool> requestPermission() async {
    log.add('permission');
    await permission?.future;
    return grants;
  }

  @override
  Future<void> open() async {
    log.add('open');
    await opening?.future;
    if (openFails) throw StateError('microphone');
    isOpen = true;
  }

  @override
  Future<void> shut() async {
    await closing?.future;
    if (shutFails) throw StateError('microphone cleanup');
    if (isOpen) log.add('shut');
    isOpen = false;
  }

  @override
  Future<void> dispose() async {
    log.add('dispose');
    disposed = true;
  }
}
