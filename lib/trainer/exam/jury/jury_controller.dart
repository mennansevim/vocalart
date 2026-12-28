import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;

import '../../../domain/audio/audio_capture.dart';
import '../../../domain/audio/capture_quality.dart';
import '../../audio/trainer_audio.dart';
import '../../domain/trainers.dart';
import 'jury_ear.dart';
import 'jury_lines.dart';
import 'jury_steps.dart';

/// Where the sitting stands.
enum JuryPhase {
  /// In front of the door: nothing runs.
  door,

  /// Someone on the jury speaks.
  speaking,

  /// The piano plays.
  playing,

  /// The piano has stopped and the microphone is not open yet.
  handover,

  /// The learner's turn.
  turn,

  /// The piano could not be heard to its end.
  soundFailed,

  /// A call, headphones or leaving the app stopped it.
  paused,

  /// Over.
  summary,
}

/// The piano, as the exam needs it.
abstract interface class JuryPiano {
  /// True only when [spec] was played to its end.
  Future<bool> play(SoundSpec spec);
  Future<void> stop();
}

/// The app's recorded piano, at even loudness.
class TrainerJuryPiano implements JuryPiano {
  TrainerJuryPiano(this.audio);
  final TrainerAudio audio;

  @override
  Future<bool> play(SoundSpec spec) async {
    // The player swallows its errors: only this callback says it was heard.
    var heard = false;
    await audio.play(
      spec,
      recordedPiano: true,
      evenLevels: true,
      onPresented: () => heard = true,
    );
    return heard;
  }

  @override
  Future<void> stop() => audio.stopAndVerify();
}

/// Why a wait ended.
enum _Cue { time, tap, again, dropped }

/// Leads one sitting from the door to the summary. It owns the microphone
/// and makes sure that it is never open while the jury speaks or the piano
/// plays. Nothing is measured, scored or stored: what is left at the end is
/// which parts were gone through and answered, and how often the learner
/// asked again.
class JuryController extends ChangeNotifier {
  JuryController({
    required this.steps,
    required this.piano,
    required this.ear,
    this.holdLines = false,
    Duration Function()? clock,
  }) : _clock = clock ?? _stopwatch() {
    _interruptions = ear.interruptions.listen(
      _onInterruption,
      onError: (Object _) => pause(),
    );
  }

  final List<JuryStep> steps;
  final JuryPiano piano;
  final JuryEar ear;

  /// With a screen reader the jury's words wait for a tap, so the reader's
  /// voice neither runs late nor reaches the microphone.
  bool holdLines;

  final Duration Function() _clock;
  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// Silence between the piano and the microphone, and between two people.
  static const settle = Duration(milliseconds: 500);
  static const breath = Duration(milliseconds: 260);
  static const _routeDeadline = Duration(seconds: 2);

  /// The backend's buffer takes about 44 s. A learner who is still quiet by
  /// then keeps the turn, without the microphone.
  static const micLimit = Duration(seconds: 36);

  /// The piece is sung without the microphone, so only its length says that
  /// something was sung. A rule for the status, not a measurement.
  static const pieceAtLeast = Duration(seconds: 10);

  JuryPhase get phase => _phase;
  JuryPhase _phase = JuryPhase.door;

  int _index = 0;
  JuryStep get step => steps[_index];

  /// 0–1 through the sitting.
  double get progress =>
      _phase == JuryPhase.summary ? 1 : _index / steps.length;

  /// What is being said, in [JuryPhase.speaking].
  JuryLine? get line => _line;
  JuryLine? _line;

  /// True only while the microphone is really open.
  bool get micOpen => _micOpen;
  bool _micOpen = false;
  int? _captureStartingRun;
  bool _captureFailed = false;

  /// Resource ownership is unknown; only leaving the sitting can recover.
  bool get micCleanupFailed => _micCleanupFailed;
  bool _micCleanupFailed = false;
  bool get pianoCleanupFailed => _pianoCleanupFailed;
  bool _pianoCleanupFailed = false;

  /// False when permission was refused or the learner chose to go on without.
  bool get micAllowed => _micAllowed;
  bool _micAllowed = false;

  /// While the microphone is open, for the light.
  final ValueNotifier<double> level = ValueNotifier(_noLevel);
  static const _noLevel = -160.0;

  /// The door was tapped and the system may be asking for the microphone.
  bool get entering => _entering;
  bool _entering = false;

  /// How often the learner asked to hear a question again.
  int get repeats => _askedAgain.length;
  final _askedAgain = <int>{};

  /// One repeat per question. A pause or a failed sound does not use it.
  bool get canRepeat =>
      _phase == JuryPhase.turn &&
      (step.turn?.repeatable ?? false) &&
      !_askedAgain.contains(_index);

  /// The parts with at least one finished turn.
  Set<JurySection> get gone => Set.unmodifiable(_gone);
  final _gone = <JurySection>{};

  /// The parts with at least one answer: heard by the microphone, or a piece
  /// of some length. It never says that the answer was right. A part that is
  /// only in [gone] was asked, and whether it was answered is not known.
  Set<JurySection> get answered => Set.unmodifiable(_answered);
  final _answered = <JurySection>{};
  bool _heardAnswer = false;

  late final StreamSubscription<AudioLabInterruption> _interruptions;
  Completer<_Cue>? _waiting;
  Timer? _timer;
  Future<void>? _opening, _shutting;
  Future<bool>? _permission;
  Future<void>? _pianoStopping;
  Future<void>? _shutdown;
  bool _closed = false, _cut = false, _resuming = false;

  /// Grows with every start, pause and exit: whatever still waits for an
  /// older one then does nothing.
  int _run = 0;
  bool _live(int run) => !_closed && run == _run;

  void _set(VoidCallback change) {
    if (_closed) return;
    change();
    notifyListeners();
  }

  // ---- What the learner can do ----

  /// Goes in. The microphone is asked for here, so no system window opens in
  /// front of the jury.
  Future<void> enter() async {
    if (_closed || _entering || _phase != JuryPhase.door) return;
    final run = ++_run;
    _set(() => _entering = true);
    var granted = false;
    try {
      if (_live(run)) {
        granted = await (_permission = Future<bool>.microtask(
          () => _live(run) ? ear.requestPermission() : false,
        ));
      }
    } catch (_) {
      // Goes on without a microphone.
    } finally {
      _permission = null;
    }
    if (_closed) return;
    _set(() {
      _entering = false;
      _micAllowed = granted;
    });
    if (_live(run)) await _go(run);
  }

  /// "Skip", "I am done", "I am ready", "Go on".
  void next() => _give(_Cue.tap);

  /// "May I hear it again?", or the piano once more after it failed.
  void again() {
    if (canRepeat || _phase == JuryPhase.soundFailed) _give(_Cue.again);
  }

  /// Back into the room, at the step that was cut off.
  Future<void> resume({bool withMic = true}) async {
    if (_closed ||
        _resuming ||
        _micCleanupFailed ||
        _pianoCleanupFailed ||
        _phase != JuryPhase.paused) {
      return;
    }
    _resuming = true;
    if (!withMic) _micAllowed = false;
    final run = ++_run;
    await Future.wait([_shut(), _pianoStopping ?? Future<void>.value()]);
    _resuming = false;
    if (_live(run)) await _go(run);
  }

  /// Leaving the app stops the sitting.
  void lifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    // The system's permission window can briefly inactivate the app.
    if (state == AppLifecycleState.inactive && _entering) return;
    pause();
  }

  void _onInterruption(AudioLabInterruption event) {
    if (event != AudioLabInterruption.captureFailed) return pause();
    _captureLost();
  }

  void _captureLost() {
    if (_closed) return;
    // The recorder gave up, not the outside world: the turn goes on without.
    if (_captureStartingRun == _run || _micOpen) {
      _captureFailed = true;
      if (_micOpen) _give(_Cue.time);
    }
  }

  /// Stops everything where it stands.
  void pause() {
    if (_closed) return;
    switch (_phase) {
      case JuryPhase.door:
        // Whoever left while the door opened knocks again.
        if (_entering) ++_run;
      case JuryPhase.paused || JuryPhase.summary:
        // Coming back was cut off too: still paused.
        if (_resuming) ++_run;
      case _:
        ++_run;
        _give(_Cue.dropped);
        _stopPiano().ignore();
        _shut().ignore();
        _set(() {
          _phase = JuryPhase.paused;
          _line = null;
        });
    }
  }

  Future<void> shutdown() {
    if (_shutdown case final pending?) return pending;
    _closed = true;
    ++_run;
    _give(_Cue.dropped);
    _interruptions.cancel().ignore();
    return _shutdown = Future.wait<void>([
      _stopPiano(),
      _disposeEar(),
    ]).then<void>((_) {});
  }

  @override
  void dispose() {
    shutdown().ignore();
    level.dispose();
    super.dispose();
  }

  Future<void> _disposeEar() async {
    if (_permission case final pending?) {
      try {
        await pending;
      } catch (_) {
        // The permission request can fail after initializing the backend.
      }
    }
    try {
      await _shut();
    } finally {
      await ear.dispose();
    }
  }

  // ---- The sitting ----

  Future<void> _go(int run) async {
    while (true) {
      if (!await _take(step, run) || !_live(run)) return;
      if (_index + 1 == steps.length) break;
      _index++;
    }
    _set(() {
      _phase = JuryPhase.summary;
      _line = null;
    });
  }

  /// One step; false when it was cut off.
  Future<bool> _take(JuryStep step, int run) async {
    final cut = step.linesIfCut;
    for (final line in _cut && cut != null ? cut : step.lines) {
      if (!await _say(line, run)) return false;
    }
    final turn = step.turn;
    if (turn == null) return true;
    while (true) {
      AudioRouteSnapshot? referenceRoute;
      if (step.sound case final sound?) {
        _set(() => _phase = JuryPhase.playing);
        if (!_live(run)) return false;
        if (turn.opensMic && _micAllowed && ear is AudioRouteProbe) {
          referenceRoute = await _readRoute(ear as AudioRouteProbe);
          if (!_live(run)) return false;
        }
        var heard = false;
        try {
          heard = await piano.play(sound);
        } catch (_) {}
        if (!_live(run)) return false;
        // Natural completion says the reference was heard, not that the
        // player has released its audio resources for the microphone.
        await _stopPiano();
        if (!_live(run)) return false;
        if (!heard) {
          _set(() => _phase = JuryPhase.soundFailed);
          if (!_live(run)) return false;
          final cue = await _wait();
          if (!_live(run)) return false;
          if (cue == _Cue.again) continue;
          // Went on without having heard the question: not gone through.
          return true;
        }
      }
      _set(() => _phase = JuryPhase.handover);
      if (!_live(run)) return false;
      await _wait(step.sound == null ? breath : settle, false);
      if (!_live(run)) return false;
      if (referenceRoute != null) {
        final answerRoute = await _readRoute(ear as AudioRouteProbe);
        if (!_live(run)) return false;
        if (answerRoute.signature != referenceRoute.signature) {
          pause();
          return false;
        }
      }
      final cue = await _listen(turn, run, referenceRoute);
      if (!_live(run)) return false;
      if (cue == _Cue.again) {
        _askedAgain.add(_index);
        if (!await _say(JuryLine.p04, run)) return false;
        continue;
      }
      if (turn == JuryTurn.singPiece) _cut = cue == _Cue.time;
      _gone.add(step.section);
      if (_heardAnswer) _answered.add(step.section);
      return true;
    }
  }

  Future<AudioRouteSnapshot> _readRoute(AudioRouteProbe probe) async {
    try {
      return await probe.currentRoute().timeout(_routeDeadline);
    } catch (_) {
      return const AudioRouteSnapshot.unknown();
    }
  }

  Future<bool> _say(JuryLine line, int run) async {
    _set(() {
      _phase = JuryPhase.speaking;
      _line = line;
    });
    if (!_live(run)) return false;
    // The second tap of a double tap must not skip what comes next.
    await _wait(breath, false);
    if (!_live(run)) return false;
    await _wait(holdLines ? null : line.reading);
    if (!_live(run)) return false;
    _set(() => _line = null);
    if (!_live(run)) return false;
    await _wait(breath, false);
    return _live(run);
  }

  /// The learner's turn, from the moment the microphone opens until it is
  /// closed again.
  Future<_Cue> _listen(
    JuryTurn turn,
    int run,
    AudioRouteSnapshot? referenceRoute,
  ) async {
    var open = false;
    _captureFailed = false;
    _heardAnswer = false;
    if (turn.opensMic && _micAllowed) {
      _captureStartingRun = run;
      var routeChanged = false;
      try {
        try {
          await (_opening = ear.open());
        } finally {
          _opening = null;
        }
        if (!_live(run)) return _Cue.dropped;
        if (referenceRoute != null && !_captureFailed) {
          // Starting capture may itself switch the input or output.
          // This read must not delay closing the already open microphone.
          final openedRoute = await _readRoute(ear as AudioRouteProbe);
          if (!_live(run)) return _Cue.dropped;
          routeChanged = openedRoute.signature != referenceRoute.signature;
        }
        // A stream can terminate before the native start future settles.
        // Do not publish a live microphone for that failed attempt.
        open = !_captureFailed;
        if (!open && _live(run)) await _shut();
      } catch (_) {
        // This turn goes on without it; the next one tries again.
        if (_live(run)) await _shut();
      } finally {
        if (_captureStartingRun == run) _captureStartingRun = null;
      }
      // Whoever cut it off closes the microphone, see [_shut].
      if (!_live(run)) return _Cue.dropped;
      if (routeChanged) {
        pause();
        return _Cue.dropped;
      }
    }
    StreamSubscription<double>? levels;
    final end = AnswerEndDetector(claps: turn.claps);
    final from = _clock();
    if (open) {
      void loseLevels() {
        if (_live(run)) _captureLost();
      }

      levels = ear.levelDb.listen(
        (db) {
          if (!_live(run) || !_micOpen || _captureFailed) return;
          level.value = db;
          if (end.add(_clock() - from, db)) _give(_Cue.tap);
        },
        onError: (Object _) => loseLevels(),
        onDone: loseLevels,
      );
    }
    _set(() {
      _phase = JuryPhase.turn;
      _micOpen = open;
    });
    if (!_live(run)) {
      levels?.cancel().ignore();
      return _Cue.dropped;
    }
    var cue = open && _captureFailed
        ? _Cue.time
        : await _wait(open ? micLimit : _limitOf(turn));
    levels?.cancel().ignore();
    if (!_live(run)) return _Cue.dropped;
    if (!open) {
      _heardAnswer =
          turn == JuryTurn.singPiece &&
          (cue == _Cue.time || _clock() - from >= pieceAtLeast);
      return cue;
    }
    await _shut();
    if (!_live(run)) return _Cue.dropped;
    // An invalidated stream is not completion evidence, even if it had
    // already emitted enough levels to look like an answer.
    _heardAnswer = !_captureFailed && end.heardAnswer;
    // Still singing, or still thinking: the app stopped listening, not they.
    if (cue == _Cue.time) cue = await _wait();
    return cue;
  }

  Duration? _limitOf(JuryTurn turn) =>
      // Someone who listens to the screen reader first needs their own time.
      holdLines && turn != JuryTurn.singPiece ? null : turn.limit;

  Future<void> _stopPiano() => _pianoStopping ??= _stopPianoOnce().whenComplete(
    () => _pianoStopping = null,
  );

  Future<void> _stopPianoOnce() async {
    try {
      await piano.stop();
    } catch (_) {
      if (_closed) rethrow;
      ++_run;
      _give(_Cue.dropped);
      _set(() {
        _pianoCleanupFailed = true;
        _phase = JuryPhase.paused;
        _line = null;
      });
    }
  }

  /// Closes the microphone, waiting for one that is still opening.
  Future<void> _shut() => _shutting ??= _shutOnce().whenComplete(() {
    _shutting = null;
  });

  Future<void> _shutOnce() async {
    if (_opening case final opening?) {
      try {
        await opening;
      } catch (_) {
        // A failed start may still have taken the microphone.
      }
    }
    try {
      await ear.shut();
    } catch (_) {
      if (_closed) rethrow;
      ++_run;
      _give(_Cue.dropped);
      _set(() {
        _micCleanupFailed = true;
        _micOpen = false;
        _phase = JuryPhase.paused;
        _line = null;
        level.value = _noLevel;
      });
      return;
    }
    _set(() {
      _micOpen = false;
      level.value = _noLevel;
    });
  }

  /// Waits for a tap, at most [limit]; ends at once when the run is dropped.
  /// [tappable] false: only time and a drop end it.
  Future<_Cue> _wait([Duration? limit, bool tappable = true]) async {
    final waiting = _waiting = Completer<_Cue>();
    _tappable = tappable;
    _timer?.cancel();
    if (limit != null) _timer = Timer(limit, () => _end(_Cue.time));
    return waiting.future;
  }

  bool _tappable = false;

  void _give(_Cue cue) {
    if (cue == _Cue.dropped || _tappable) _end(cue);
  }

  void _end(_Cue cue) {
    _timer?.cancel();
    final waiting = _waiting;
    _waiting = null;
    if (waiting != null && !waiting.isCompleted) waiting.complete(cue);
  }
}
