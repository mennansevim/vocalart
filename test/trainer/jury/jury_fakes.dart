import 'dart:async';
import 'dart:ui' show VoidCallback;

import 'package:resonia/domain/audio/audio_capture.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/domain/trainers.dart';
import 'package:resonia/trainer/exam/jury/jury_controller.dart';
import 'package:resonia/trainer/exam/jury/jury_ear.dart';
import 'package:resonia/trainer/exam/jury/jury_film.dart';
import 'package:resonia/trainer/exam/jury/jury_lines.dart';
import 'package:resonia/trainer/exam/jury/jury_marks.dart';
import 'package:resonia/trainer/exam/jury/jury_music.dart';

/// Plays for as long as the notes last, unless told otherwise.
class FakePiano implements JuryPiano {
  FakePiano(this.log);
  final List<String> log;
  bool fails = false, sounding = false;
  bool stopFails = false;
  Completer<void>? stopping;
  int plays = 0;

  @override
  Future<bool> play(SoundSpec spec, {VoidCallback? onStarted}) async {
    plays++;
    log.add('play');
    if (fails) return false;
    sounding = true;
    onStarted?.call();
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

class FakeEar implements JuryEar, JuryPitchEar, AudioRouteProbe {
  FakeEar(this.log);
  final List<String> log;
  final levels = StreamController<double>.broadcast();
  final pitches = StreamController<double?>.broadcast();
  @override
  Stream<double?> get livePitchHz => pitches.stream;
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
  Future<void> open({bool keep = true}) async {
    log.add(keep ? 'open' : 'open for the level');
    keeps = keep;
    await opening?.future;
    if (openFails) throw StateError('microphone');
    isOpen = true;
  }

  /// What the open microphone has heard.
  JuryHeard? hears;
  @override
  JuryHeard? heard() => isOpen && keeps ? hears : null;
  bool keeps = true;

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

/// Films of a given length; what is asked of them goes to [log].
class FakeFilm implements JuryFilm {
  FakeFilm(this.log);
  final List<String> log;
  Duration door = const Duration(seconds: 4),
      line = const Duration(seconds: 3),
      glance = const Duration(milliseconds: 600);

  /// Films that cannot be played, and films that never end.
  bool broken = false, stuck = false;
  final ready = <String>{};

  /// What the jury was made to show, in order.
  final faces = <String>[];

  Future<void> _lasts(Duration d) =>
      stuck ? Completer<void>().future : Future<void>.delayed(d);

  @override
  Future<void>? openDoor() {
    log.add('film door');
    return _lasts(door);
  }

  @override
  void prepare({List<JuryLine> lines = const [], Duration? piano}) =>
      ready.addAll([for (final l in lines) l.clip, if (piano != null) 'piano']);
  @override
  Future<bool>? say(JuryLine line) async {
    log.add('film ${line.clip}');
    faces.add(line.clip);
    if (broken) return false;
    await _lasts(this.line);
    return true;
  }

  @override
  Future<void>? toTheKeys(Duration length) {
    log.add('film down');
    faces.add('keys');
    return _lasts(glance);
  }

  @override
  void sounding() => log.add('film sounding');
  @override
  Future<void>? fromTheKeys() {
    log.add('film up');
    return _lasts(const Duration(milliseconds: 900));
  }

  @override
  void hold() => faces.add('hold');
  @override
  void listen() => faces.add('listen');
  @override
  void hush() => log.add('film hush');
  @override
  void end() => log.add('film end');
  @override
  void dispose() => log.add('film dispose');
}

/// Sounds until a fade is over, like the real one.
class FakeMusic implements JuryMusic {
  FakeMusic(this.log);
  final List<String> log;
  bool sounding = false, stuck = false, disposed = false;

  @override
  void play() {
    if (sounding) return;
    log.add('music');
    sounding = true;
  }

  @override
  Future<void> stop({Duration fade = const Duration(milliseconds: 280)}) async {
    if (!sounding) return;
    if (stuck) return Completer<void>().future;
    if (fade > Duration.zero) await Future<void>.delayed(fade);
    if (sounding) log.add('music off');
    sounding = false;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    sounding = false;
  }
}
