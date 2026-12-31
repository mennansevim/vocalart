import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;

import '../../../domain/audio/audio_capture.dart';
import '../../../domain/audio/capture_quality.dart';
import '../../../domain/models/measurement_provenance.dart';
import '../../audio/trainer_audio.dart';
import '../../domain/trainers.dart';
import '../../koro/range_ladder.dart';
import 'jury_ear.dart';
import 'jury_film.dart';
import 'jury_lines.dart';
import 'jury_marks.dart';
import 'jury_measure.dart' show soundHeard;
import 'jury_music.dart';
import 'jury_steps.dart';

/// Where the sitting stands.
enum JuryPhase {
  /// In front of the door: nothing runs.
  door,

  /// The door opens.
  opening,

  /// Someone on the jury speaks.
  speaking,

  /// The piano plays.
  playing,

  /// The piano has stopped and the microphone is not open yet.
  handover,

  /// The learner's turn.
  turn,

  /// An answer to the piano is over: the jury takes it in, and says so when all
  /// of it was right.
  reaction,

  /// The piano could not be heard to its end.
  soundFailed,

  /// A call, headphones or leaving the app stopped it.
  paused,

  /// Over.
  summary,
}

/// The piano, as the exam needs it.
abstract interface class JuryPiano {
  /// True only when [spec] was played to its end. [onStarted]: it now sounds.
  Future<bool> play(SoundSpec spec, {VoidCallback? onStarted});
  Future<void> stop();
}

/// The app's recorded piano, at even loudness.
class TrainerJuryPiano implements JuryPiano {
  TrainerJuryPiano(this.audio);
  final TrainerAudio audio;

  @override
  Future<bool> play(SoundSpec spec, {VoidCallback? onStarted}) async {
    // The player swallows its errors: only this callback says it was heard.
    var heard = false;
    await audio.play(
      spec,
      recordedPiano: true,
      evenLevels: true,
      onStarted: onStarted,
      onPresented: () => heard = true,
    );
    return heard;
  }

  @override
  Future<void> stop() => audio.stopAndVerify();
}

/// What helps the learner when the jury asks again.
enum JuryHint {
  /// Nothing was heard.
  closer,

  /// Something was, but no claps.
  clapClearly,

  /// The claps had nothing to do with the rhythm.
  listenFirst,

  /// They talked or clapped where a note was asked for.
  singIt,

  /// They had begun before the microphone was open.
  waitForIt,
}

/// The microphone test at the door.
enum JuryMicTest {
  waiting,

  /// The system may be asking for the microphone.
  asking,
  listening,
  heard,

  /// It was open and no voice stood out.
  quiet,

  /// It could not be opened, or stopped by itself.
  failed,
  refused;

  bool get running => this == asking || this == listening;
}

/// Why a wait ended. [answer]: the microphone noticed that the answer is
/// over. [silence]: it was open and heard nothing.
enum _Cue { time, tap, answer, again, silence, dropped }

/// Leads one sitting from the door to the summary. It owns the microphone
/// and makes sure that it is never open while the jury speaks or the piano
/// plays. What was heard is read by [measure] after each turn. Answers to the
/// piano stay in memory, so the learner can listen to them in the summary;
/// they and the readings go with this sitting and are never stored.
class JuryController extends ChangeNotifier {
  JuryController({
    required List<JuryStep> steps,
    required this.piano,
    required this.ear,
    this.film = const NoJuryFilm(),
    this.holdLines = false,
    this.measure = readJuryAnswerApart,
    this.music = const NoJuryMusic(),
    this.octave = 0,
    this.firstPraise = 0,
    Duration Function()? clock,
  }) : _steps = [...steps],
       _clock = clock ?? _stopwatch() {
    _interruptions = ear.interruptions.listen(
      _onInterruption,
      onError: (Object _) => pause(),
    );
    music.play();
  }

  /// What is asked, in order; see [octave] for the one thing that changes.
  late final List<JuryStep> steps = UnmodifiableListView(_steps);
  final List<JuryStep> _steps;
  final JuryPiano piano;
  final JuryEar ear;
  final JuryFilm film;

  /// Sounds in front of the door until the learner walks in, and never while
  /// the microphone is open.
  final JuryMusic music;

  /// Where in [JuryLine.praises] this sitting begins.
  final int firstPraise;

  final JuryReader measure;

  /// With a screen reader the jury's words wait for a tap, so the reader's
  /// voice neither runs late nor reaches the microphone.
  bool holdLines;

  final Duration Function() _clock;
  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// Silence between the piano and the microphone, and between two people.
  /// The piano has already died away when [settle] begins.
  static const settle = Duration(milliseconds: 200);
  static const breath = Duration(milliseconds: 260);
  static const _routeDeadline = Duration(seconds: 2);

  /// A learner who is still quiet by then keeps the turn, without the
  /// microphone.
  static const micLimit = Duration(seconds: 36);

  /// One note of the vocal range is measured by then, whatever was sung.
  static const rangeLimit = Duration(seconds: 12);

  /// Quiet for this long, an answer is measured while the microphone still
  /// listens. When all of it is right the turn ends there and the good word
  /// comes at once; otherwise the learner has the usual time to go on. A
  /// rhythm has to be quiet for longer than any gap in it.
  static const calmAfterNotes = Duration(milliseconds: 400);
  static const calmAfterClaps = Duration(milliseconds: 500);

  /// Among the many notes of the vocal range every fourth right one gets a
  /// good word, beginning with the first.
  static const _praiseEvery = 4;

  /// Someone who stopped in the middle is remembering how it went on; a few
  /// words may be followed by the answer; a wrong note by a better one.
  static const thinking = Duration(milliseconds: 1800);
  static const moreAfterWords = Duration(milliseconds: 1000);
  static const moreAfterSlip = Duration(milliseconds: 600);

  /// From [strayFrom] on: something was heard that is no answer, and it has
  /// been quiet for [strayQuiet]. The jury does not wait for a tap. Whoever
  /// has not made a sound yet gets [JuryTurn.silence].
  static const strayFrom = Duration(seconds: 9);
  static const strayQuiet = Duration(seconds: 3);

  /// Quiet for this long, a piece is over. Pauses in it are shorter.
  static const pieceQuiet = Duration(seconds: 8);
  static const lowerQuiet = Duration(milliseconds: 6500);

  /// A name that is being said when its time is up may be finished.
  static const nameEnds = Duration(seconds: 6);

  /// The first note of the vocal range is a question like any other; only
  /// after it silence says how far the voice goes.
  static const firstRangeSilence = Duration(seconds: 12);

  /// A second silence on one note closes that whole way, so whoever is only
  /// late gets more time before it.
  static const lastRangeSilence = Duration(seconds: 8);

  /// The start of the piece once more is short; nobody is cut off in it.
  static const lowerLimit = Duration(seconds: 60);

  /// The jury asks again at most this often per question, whatever for, then
  /// goes on. It never takes the learner's own repeat.
  static const reasks = 2;

  /// The face stays neutral for this long when there is nothing to nod at.
  static const calm = Duration(milliseconds: 500);

  /// The microphone test gives up after [testLimit]. Once it hears a voice it
  /// stays on for [testShown], so the learner sees it move.
  static const testLimit = Duration(seconds: 10);
  static const testShown = Duration(milliseconds: 1200);

  /// Nobody waits longer than this for a measurement or a film.
  static const _readingLimit = Duration(seconds: 3);
  static const _filmLimit = Duration(seconds: 5);
  static const _sayingLimit = Duration(seconds: 8);

  /// The music goes while the door opens, or quickly when it just is open.
  static const openingFade = Duration(milliseconds: 2800);
  static const doorFade = Duration(milliseconds: 500);

  /// A shorter piece does not count as sung. Without the microphone only
  /// this says that something was.
  static const pieceAtLeast = Duration(seconds: 10);

  JuryPhase get phase => _phase;
  JuryPhase _phase = JuryPhase.door;

  int _index = 0;
  JuryStep get step => _steps[_index];

  /// How many octaves the piano has moved to where this voice sings. A
  /// learner who finds the note but an octave away was asked in the wrong
  /// place: like a juror at a real piano, the exam asks once more in the
  /// octave they sang in and stays there. The answer that counts is the one
  /// to the question as it was then asked, in its exact octave. The second
  /// move is the way back when the first one came from a misread note.
  int octave;
  int _movesLeft = 2;

  /// The question is being asked again because the piano has just moved.
  bool get newOctave => _newOctave;
  bool _newOctave = false;

  /// How far the voice has reached so far; null before the first answer.
  RangeLadder? get ladder => _ladder;
  RangeLadder? _ladder;

  /// About as many notes as the range of a voice takes.
  static const _usualLadder = 18;

  /// 0–1 through the sitting.
  double get progress {
    if (_phase == JuryPhase.summary) return 1;
    final climbed = step.turn == JuryTurn.singRange
        ? math.min(.95, (_ladder?.log.length ?? 0) / _usualLadder)
        : 0;
    return (_index + climbed) / steps.length;
  }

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

  /// The microphone was wanted for this turn and could not be had.
  bool get micFailed => _captureFailed;

  JuryMicTest get micTest => _micTest;
  JuryMicTest _micTest = JuryMicTest.waiting;

  /// The exam stands still because headphones or a speaker came or went.
  bool get deviceChanged => _deviceChanged;
  bool _deviceChanged = false;

  /// While the microphone is open, for the light.
  final ValueNotifier<double> level = ValueNotifier(_noLevel);
  static const _noLevel = -160.0;

  /// What is being sung in the vocal range, for the picture of the climb. The
  /// answer itself is measured apart.
  final ValueNotifier<SungPitch> pitch = ValueNotifier(SungPitch.none);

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

  /// What this turn's microphone gave, and whether it is certain that there
  /// was no answer in it.
  JuryHeard? _heard;
  bool _silent = false;

  /// What [_heard] was already found to be, when that ended the turn.
  JuryMark? _early;
  Duration? _touchedAt;

  /// By the step's place in [steps]; the last measured answer counts.
  Map<int, JuryReading> get readings => Map.unmodifiable(_readings);
  final _readings = <int, JuryReading>{};

  /// What was heard of the answers to the piano that [readings] speaks of,
  /// for the learner to listen to. In memory only, until [dispose].
  Map<int, JuryHeard> get answers => Map.unmodifiable(_answers);
  final _answers = <int, JuryHeard>{};

  /// The quietest the room has been in an answer so far.
  double? _roomDb;

  /// Why the jury is asking again; null when it is not.
  JuryHint? get hint => _hint;
  JuryHint? _hint;

  /// How often it asked again because nothing was heard.
  int get unheard => _unheard;
  int _unheard = 0;

  /// By step: how often a rhythm was played again when the claps to it could
  /// not be used.
  Map<int, int> get replays => {
    for (final i in _clapsRefused) i: _reasked[i] ?? 0,
  };
  final _clapsRefused = <int>{};
  final _reasked = <int, int>{};

  /// Whether the jury ended the piece; null before it was sung.
  bool? get pieceCut => _cut;
  bool? _cut;

  /// The answer to this step is in: coming back from a pause goes on with
  /// the next one.
  bool _settled = false;
  bool _pieceUnheard = false;

  /// Answers are still being read.
  bool get measuring => _unread > 0;
  int _unread = 0;
  Future<void> _reading = Future.value();

  /// Why the last note of the vocal range could not be measured.
  JuryMark? _rangeProblem;

  late final StreamSubscription<AudioLabInterruption> _interruptions;
  Completer<_Cue>? _waiting;
  Timer? _timer;
  Future<void>? _opening, _shutting;
  Future<bool>? _permission;
  Future<void>? _pianoStopping;
  Future<void>? _shutdown;
  bool _closed = false, _resuming = false;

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

  /// Tries the microphone in front of the door: asks for it, opens it and
  /// waits for a voice. Only the level is looked at.
  ///
  /// On an iPhone the first opening also changes how the phone plays sound;
  /// better here than between the first question and its answer.
  Future<void> testMic() async {
    if (_closed || _entering || _micTest.running || _phase != JuryPhase.door) {
      return;
    }
    final run = ++_run;
    final quiet = music.stop();
    _set(() => _micTest = JuryMicTest.asking);
    final granted = await _askForMic(run);
    if (_live(run)) _micAllowed = granted;
    await quiet.timeout(_routeDeadline, onTimeout: () {});
    final result = granted ? await _tryMic(run) : JuryMicTest.refused;
    if (_live(run)) {
      _set(() => _micTest = result);
      return _playAtDoor();
    }
    // Cut off, and nothing was said about it yet.
    if (_micTest == JuryMicTest.asking) {
      _set(() => _micTest = JuryMicTest.waiting);
    }
  }

  void _playAtDoor() {
    if (!_closed &&
        _phase == JuryPhase.door &&
        !_micTest.running &&
        !_entering) {
      music.play();
    }
  }

  Future<JuryMicTest> _tryMic(int run) async {
    // One that was cut off may still be closing.
    if (_shutting case final closing?) await closing;
    if (!_live(run)) return JuryMicTest.waiting;
    _captureFailed = false;
    _captureStartingRun = run;
    try {
      await (_opening = ear.open(keep: false));
    } catch (_) {
      _captureFailed = true;
    } finally {
      _opening = null;
      if (_captureStartingRun == run) _captureStartingRun = null;
    }
    // Whoever cut it off closes the microphone, see [_shut].
    if (!_live(run)) return JuryMicTest.waiting;
    var heard = false;
    if (!_captureFailed) {
      final voice = AnswerEndDetector(speech: true);
      final from = _clock();
      final levels = _followLevel(run, (db) {
        voice.add(_clock() - from, db);
        if (!heard && voice.heardAnswer) {
          heard = true;
          _give(_Cue.tap);
        }
      });
      _set(() {
        _micTest = JuryMicTest.listening;
        _micOpen = true;
      });
      if (_live(run)) await _wait(testLimit);
      if (_live(run) && heard) await _wait(testShown, false);
      levels.cancel().ignore();
      if (!_live(run)) return JuryMicTest.waiting;
    }
    await _shut();
    return _captureFailed
        ? JuryMicTest.failed
        : heard
        ? JuryMicTest.heard
        : JuryMicTest.quiet;
  }

  /// [onLevel] for every level while the microphone is on in this [run].
  StreamSubscription<double> _followLevel(
    int run,
    void Function(double db) onLevel,
  ) {
    void lose() {
      if (_live(run)) _captureLost();
    }

    return ear.levelDb.listen(
      (db) {
        if (!_live(run) || !_micOpen || _captureFailed) return;
        level.value = db;
        onLevel(db);
      },
      onError: (Object _) => lose(),
      onDone: lose,
    );
  }

  StreamSubscription<double?>? _followPitch(int run) => switch (ear) {
    final JuryPitchEar sung => sung.livePitchHz.listen(
      (hz) {
        if (_live(run) && _micOpen && !_captureFailed) {
          pitch.value = pitch.value.then(hz);
        }
      },
      // Only the picture goes without it.
      onError: (Object _) {
        if (_live(run)) pitch.value = SungPitch.none;
      },
    ),
    _ => null,
  };

  Future<bool> _askForMic(int run) async {
    try {
      return await (_permission = Future<bool>.microtask(
        () => _live(run) ? ear.requestPermission() : false,
      ));
    } catch (_) {
      return false;
    } finally {
      _permission = null;
    }
  }

  /// Goes in. Whoever did not try the microphone first is asked for it here,
  /// so no system window opens in front of the jury.
  Future<void> enter({bool withMic = true}) async {
    if (_closed || _entering || _micTest.running || _phase != JuryPhase.door) {
      return;
    }
    final run = ++_run;
    _set(() => _entering = true);
    final granted =
        withMic && _live(run) && (_micAllowed || await _askForMic(run));
    if (_closed) return;
    _set(() => _micAllowed = granted);
    if (!_live(run)) return _set(() => _entering = false);
    final door = film.openDoor();
    final quiet = music.stop(fade: door == null ? doorFade : openingFade);
    if (door != null) {
      _set(() {
        _entering = false;
        _phase = JuryPhase.opening;
      });
      if (!_live(run)) return;
      await _waitFor(door, _filmLimit);
      if (!_live(run)) return;
    }
    // Nobody on the jury speaks into the music.
    await _waitFor(quiet, _filmLimit);
    if (_entering) _set(() => _entering = false);
    if (!_live(run)) return;
    await _go(run);
  }

  /// A finger goes down on "I am done". What the microphone hears from here
  /// on is the tap itself.
  void touch() => _touchedAt = _clock();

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
    _deviceChanged = false;
    final run = ++_run;
    await Future.wait([_shut(), _pianoStopping ?? Future<void>.value()]);
    _resuming = false;
    if (_live(run)) await _go(run);
  }

  /// Leaving the app stops the sitting.
  void lifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Perhaps from the phone's settings: it is worth asking again.
      if (_micTest == JuryMicTest.refused) {
        _set(() => _micTest = JuryMicTest.waiting);
      }
      return _playAtDoor();
    }
    // The system's permission window can briefly inactivate the app.
    if (state == AppLifecycleState.inactive &&
        (_entering || _micTest == JuryMicTest.asking)) {
      return;
    }
    pause();
  }

  void _onInterruption(AudioLabInterruption event) {
    if (event == AudioLabInterruption.captureFailed) return _captureLost();
    final testing = _phase == JuryPhase.door && _micTest.running;
    pause(newDevice: event == AudioLabInterruption.routeChanged);
    // Said aloud: a test that silently starts over would look broken.
    if (testing) _set(() => _micTest = JuryMicTest.failed);
    _playAtDoor();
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
  void pause({bool newDevice = false}) {
    if (_closed) return;
    switch (_phase) {
      case JuryPhase.door:
        music.stop(fade: Duration.zero).ignore();
        // Whoever left while the door opened knocks again.
        if (_entering || _micTest.running) ++_run;
        if (_micTest.running) {
          _give(_Cue.dropped);
          _shut().ignore();
        }
        if (_micTest == JuryMicTest.listening) {
          _set(() => _micTest = JuryMicTest.waiting);
        }
      case JuryPhase.paused || JuryPhase.summary:
        // Coming back was cut off too: still paused.
        if (_resuming) ++_run;
      case _:
        ++_run;
        _give(_Cue.dropped);
        film.hush();
        _stopPiano().ignore();
        _shut().ignore();
        _set(() {
          _phase = JuryPhase.paused;
          _line = null;
          _deviceChanged = newDevice;
        });
    }
  }

  Future<void> shutdown() {
    if (_shutdown case final pending?) return pending;
    _closed = true;
    ++_run;
    _give(_Cue.dropped);
    film.hush();
    music.stop(fade: Duration.zero).ignore();
    _interruptions.cancel().ignore();
    return _shutdown = Future.wait<void>([
      _stopPiano(),
      _disposeEar(),
    ]).then<void>((_) {});
  }

  @override
  void dispose() {
    shutdown().ignore();
    _answers.clear();
    film.dispose();
    music.dispose().ignore();
    level.dispose();
    pitch.dispose();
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
      if (!_settled && !await _take(step, run)) return;
      if (!_live(run)) return;
      var next = _index + 1;
      while (next < _steps.length && _steps[next].afterPiece && _pieceUnheard) {
        next++;
      }
      if (next == steps.length) break;
      _index = next;
      _settled = false;
    }
    film.end();
    _set(() {
      _phase = JuryPhase.summary;
      _line = null;
    });
  }

  List<JuryLine> _linesOf(JuryStep step) =>
      _cut == true ? step.linesIfCut ?? step.lines : step.lines;

  static Duration _lengthOf(SoundSpec sound) =>
      Duration(milliseconds: (sound.durationSeconds * 1000).round());

  /// Gets ready what follows [said] lines of this step.
  void _prepare(JuryStep step, List<JuryLine> lines, int said) {
    if (said < lines.length) return film.prepare(lines: [lines[said]]);
    if (step.sound case final sound?) {
      return film.prepare(piano: _lengthOf(sound));
    }
    if (step.turn == null) _prepareNext();
  }

  /// The words that open the next step, whichever they will be. On the turn
  /// also those that greet a right answer, so they come without a gap.
  void _prepareNext({bool praise = false}) {
    if (_index + 1 >= steps.length) return;
    final next = steps[_index + 1];
    // The next note of the vocal range may come first.
    final again = step.turn == JuryTurn.singRange ? step.sound : null;
    film.prepare(
      lines: [
        ?next.lines.firstOrNull,
        ?next.linesIfCut?.firstOrNull,
        if (praise && (again == null || _praisesInRange)) _praise,
      ],
      piano: switch (again ?? next.sound) {
        final sound? when again != null || next.lines.isEmpty => _lengthOf(
          sound,
        ),
        _ => null,
      },
    );
  }

  bool get _praisesInRange =>
      (_ladder?.reached.length ?? 0) % _praiseEvery == 0;

  /// One step; false when it was cut off.
  Future<bool> _take(JuryStep step, int run) async {
    _hint = null;
    _newOctave = false;
    if (step.turn == JuryTurn.singRange && _ladder == null) {
      step = _fromSungNote(step);
    }
    final lines = _linesOf(step);
    final turn = step.turn;
    for (final (i, line) in lines.indexed) {
      final said = await _say(
        line,
        run,
        meanwhile: () => _prepare(step, lines, i + 1),
        // The question is out: their turn begins at once.
        thenTurn: i == lines.length - 1 && turn != null && step.sound == null,
      );
      if (!said) return false;
    }
    if (turn == null) return true;
    while (true) {
      AudioRouteSnapshot? referenceRoute;
      if (step.sound case final sound?) {
        _set(() => _phase = JuryPhase.playing);
        if (!_live(run)) return false;
        if (film.toTheKeys(_lengthOf(sound)) case final down?) {
          await _waitFor(down, _filmLimit);
          if (!_live(run)) return false;
        }
        if (turn.opensMic && _micAllowed && ear is AudioRouteProbe) {
          referenceRoute = await _readRoute(ear as AudioRouteProbe);
          if (!_live(run)) return false;
        }
        var heard = false;
        try {
          heard = await piano.play(
            sound,
            onStarted: () {
              if (_live(run)) film.sounding();
            },
          );
        } catch (_) {}
        if (!_live(run)) return false;
        // Natural completion says the reference was heard, not that the
        // player has released its audio resources for the microphone.
        await _stopPiano();
        if (!_live(run)) return false;
        if (!heard) {
          film.listen();
          _set(() => _phase = JuryPhase.soundFailed);
          if (!_live(run)) return false;
          final cue = await _wait();
          if (!_live(run)) return false;
          if (cue == _Cue.again) continue;
          if (turn == JuryTurn.singRange) _endRange();
          // Went on without having heard the question: not gone through.
          return true;
        }
      }
      _set(() => _phase = JuryPhase.handover);
      if (!_live(run)) return false;
      if (step.sound == null) {
        film.listen();
      } else {
        _lookUp(run);
        await _wait(settle, false);
        if (!_live(run)) return false;
      }
      _prepareNext(praise: step.sound != null && !turn.ownPiece);
      if (referenceRoute != null) {
        final answerRoute = await _readRoute(ear as AudioRouteProbe);
        if (!_live(run)) return false;
        if (_moved(referenceRoute, answerRoute)) {
          pause(newDevice: true);
          return false;
        }
      }
      final cue = await _listen(step, run, referenceRoute);
      if (!_live(run)) return false;
      if (cue == _Cue.again) {
        _askedAgain.add(_index);
        _readings.remove(_index);
        _answers.remove(_index);
        _hint = null;
        _newOctave = false;
        if (!await _say(JuryLine.p04, run)) return false;
        continue;
      }
      if (turn == JuryTurn.singPiece) _cut = cue == _Cue.time;
      _gone.add(step.section);
      if (_heardAnswer && turn != JuryTurn.singLower) {
        _answered.add(step.section);
      }
      if (turn == JuryTurn.singRange) {
        if (!await _climb(cue, run)) return false;
        if (_settled) return true;
        step = this.step;
        _prepare(step, const [], 0);
        continue;
      }
      _settled = true;
      final (:refused, :right) = await _takeIn(step, run);
      if (!_live(run)) return false;
      if (_moveOctave()) {
        // No words and no reproach: the piano plays it where they sang.
        step = this.step;
        _settled = false;
        _hint = null;
        _prepare(step, const [], 0);
        await _wait(calm, false);
        if (!_live(run)) return false;
        continue;
      }
      if (refused == null) {
        return right == null ? _live(run) : _react(right, run);
      }
      final asked = _reasked[_index] ?? 0;
      if (asked == reasks) {
        if (turn.ownPiece) {
          // Only the goodbye is left: "let us go on" would lead nowhere.
          _pieceUnheard = true;
          return true;
        }
        return _say(JuryLine.y14, run);
      }
      _reasked[_index] = asked + 1;
      if (_silent) {
        _unheard++;
      } else if (turn.claps) {
        _clapsRefused.add(_index);
      }
      _settled = false;
      _hint = refused;
      final words = _talked
          // Whoever asks is answered.
          ? JuryLine.p04
          : refused == JuryHint.listenFirst
          ? JuryLine.y07
          : JuryLine.y15;
      if (!await _say(words, run, thenTurn: step.sound == null)) return false;
    }
  }

  /// The vocal range sets out from the middle one of the single notes that
  /// were right: nobody has to begin beyond their own voice.
  JuryStep _fromSungNote(JuryStep step) {
    final sung = [
      for (final MapEntry(:key, :value) in _readings.entries)
        if (_steps[key].turn == JuryTurn.singNote &&
            value is JuryMark &&
            value.full)
          _steps[key].sound!.events.single.midiNotes.single,
    ]..sort();
    if (sung.isEmpty) return step;
    return _steps[_index] = step.asking(
      juryRangeStart(sung[sung.length ~/ 2]),
      lines: step.lines,
    );
  }

  /// Takes one answer into the vocal range: the next note up or down stands
  /// in [step] then, or the part is over and [_settled]. False when it was
  /// cut off; the same note is asked again in that case.
  ///
  /// Nothing is said about a note that did not come. At the end of a voice
  /// that is what the question is for, and silence there is an answer.
  Future<bool> _climb(_Cue cue, int run) async {
    final heard = _heard;
    var mark = _early;
    _heard = _early = null;
    if (mark == null && heard != null && !_silent) {
      _set(() => _phase = JuryPhase.reaction);
      if (!_live(run)) return false;
      JuryReading? read;
      await _waitFor(
        _ask(JuryTask.of(step)!, heard).then((r) => read = r),
        _readingLimit,
      );
      if (!_live(run)) return false;
      if (read case final JuryMark m) mark = m;
    }
    if (heard != null) {
      mark ??= JuryMark.none(JuryMarkStatus.unheard, heard.source);
    }
    if (mark != null) _knowRoom(mark);
    _hint = null;
    if (_micAllowed && cue != _Cue.tap && mark != null) {
      final talked = mark.status == JuryMarkStatus.spoken;
      // Before any note, silence only says that they did not know what to do.
      final lost =
          _ladder == null &&
          (mark.status == JuryMarkStatus.unheard ||
              mark.status == JuryMarkStatus.unclear);
      final asked = _reasked[_index] ?? 0;
      if ((talked && asked < reasks) || (lost && asked == 0)) {
        _reasked[_index] = asked + 1;
        if (_silent) _unheard++;
        _hint = JuryHint.singIt;
        return _say(talked ? JuryLine.p04 : JuryLine.y15, run);
      }
    }
    final before = _ladder ??= RangeLadder.start(
      step.sound!.events.single.midiNotes.single,
      // As the jury says it: back to the same note, and then down.
      downFromStart: true,
    );
    // Without a microphone there is nothing to climb on.
    if (!_micAllowed) {
      _endRange();
      return true;
    }
    final hz = juryHz(mark);
    if (hz == null) _rangeProblem = mark;
    var next = before.record(
      hz,
      source: heard?.source ?? MeasurementSource.unverified,
    );
    if (cue == _Cue.tap && !next.done && next.direction == before.direction) {
      next = next.skipDirection();
    }
    while (!next.done &&
        (next.currentMidi < juryLowestKey ||
            next.currentMidi > juryHighestKey)) {
      next = next.skipDirection();
    }
    final praised =
        next.reached.length > before.reached.length && _praisesInRange;
    _set(() {
      _ladder = next;
      if (next.done) {
        _endRange();
      } else {
        _steps[_index] = step.asking(next.currentMidi);
      }
    });
    return praised ? _react(true, run) : _live(run);
  }

  /// The vocal range is as wide as it was found to be.
  void _endRange() {
    _settled = true;
    final measured = [
      for (final a in _ladder?.log ?? const <RangeAttempt>[])
        if (a.judgement.match != RangeMatch.unmeasured) a,
    ];
    if (measured.isNotEmpty) {
      _readings[_index] = RangeReading(_ladder!, measured.last.source);
    } else if (_rangeProblem case final problem?) {
      _readings[_index] = problem;
    }
  }

  /// Moves this and the following questions to the octave the answer just
  /// given was sung in; false when it was sung where it was asked, or not
  /// clearly in one other octave.
  bool _moveOctave() {
    if (_movesLeft == 0) return false;
    final by = switch (_readings[_index]) {
      final JuryMark m when m.status == JuryMarkStatus.measured => _octavesOff(
        m,
      ),
      _ => 0,
    };
    if (by == 0) return false;
    final moved = [for (final s in _steps.skip(_index)) s.moved(12 * by)];
    for (final s in moved) {
      if (s.sound == null || (s.turn?.claps ?? true)) continue;
      for (final e in s.sound!.events) {
        for (final n in e.midiNotes) {
          if (n < juryLowestKey || n > juryHighestKey) return false;
        }
      }
    }
    _steps.setRange(_index, _steps.length, moved);
    octave += by;
    _movesLeft--;
    _newOctave = true;
    _readings.remove(_index);
    _answers.remove(_index);
    return true;
  }

  static int _octavesOff(JuryMark m) {
    if (m.expected == 1) {
      return m.octave == 0 ? 0 : (m.tallies.single.off / 1200).round();
    }
    final shift = m.shift;
    if (shift == null) return 0;
    final octaves = (shift / 12).round();
    return (shift - 12 * octaves).abs() <= 0.5 ? octaves : 0;
  }

  /// The pianist looks up while the microphone opens: the learner need not
  /// wait for his head. Both listen once he has.
  void _lookUp(int run) {
    final up = film.fromTheKeys();
    if (up == null) return film.listen();
    void listen() {
      if (_live(run) &&
          (_phase == JuryPhase.handover || _phase == JuryPhase.turn)) {
        film.listen();
      }
    }

    up
        .timeout(_filmLimit, onTimeout: () {})
        .then((_) => listen(), onError: (Object _) => listen());
  }

  /// Whether another device came in between. An iPhone names no input until
  /// the microphone was opened for the first time; one that only then gets a
  /// name is the phone that was there all along.
  static bool _moved(AudioRouteSnapshot before, AudioRouteSnapshot now) =>
      before.signature != now.signature &&
      !(before.input == AudioRouteKind.unknown &&
          before.output != AudioRouteKind.unknown &&
          before.output == now.output &&
          before.certainty == now.certainty);

  /// Reads the answer just given. [JuryHint] says that it cannot be used and
  /// why; `right` whether all of it was, null when nobody waits for that.
  Future<({JuryHint? refused, bool? right})> _takeIn(
    JuryStep step,
    int run,
  ) async {
    final heard = _heard, early = _early;
    _heard = _early = null;
    _talked = false;
    if (heard != null && early != null) {
      _set(() {
        if (_keep(_index, early)) _answers[_index] = heard;
      });
      return (refused: null, right: true);
    }
    if (heard == null || JuryTask.of(step) == null) {
      return (refused: null, right: null);
    }
    if (_silent) {
      _keep(_index, JuryMark.none(JuryMarkStatus.unheard, heard.source));
      return (refused: JuryHint.closer, right: null);
    }
    final reading = _read(step, heard);
    // Nobody knows the notes of the learner's own piece.
    if (step.sound == null) return (refused: null, right: null);
    _set(() => _phase = JuryPhase.reaction);
    if (!_live(run)) return (refused: null, right: null);
    JuryReading? read;
    await _waitFor(reading.then((r) => read = r), _readingLimit);
    // Late: the exam goes on, and the answer still counts in the end.
    final mark = read;
    if (mark is! JuryMark) return (refused: null, right: false);
    _talked = mark.status == JuryMarkStatus.spoken;
    return (refused: _unusable(step.turn!, mark), right: mark.full);
  }

  /// The learner talked to the jury instead of answering.
  bool _talked = false;

  /// Why [mark] is no answer that can be judged; null when it is one, right
  /// or wrong, and when asking again would not help.
  static JuryHint? _unusable(JuryTurn turn, JuryMark mark) =>
      switch (mark.status) {
        JuryMarkStatus.failed => null,
        JuryMarkStatus.measured =>
          turn.claps && mark.unrelated
              ? JuryHint.listenFirst
              : mark.lostStart
              ? JuryHint.waitForIt
              : null,
        _ when turn.claps => JuryHint.clapClearly,
        JuryMarkStatus.spoken || JuryMarkStatus.unclear => JuryHint.singIt,
        JuryMarkStatus.unheard => JuryHint.closer,
        _ => null,
      };

  /// A nod and a good word at once when all of it was right, nothing
  /// otherwise: no face says "wrong". False when it was cut off.
  Future<bool> _react(bool right, int run) async {
    if (!right) {
      await _wait(calm, false);
      return _live(run);
    }
    final words = _praise;
    _praised++;
    return _say(words, run, meanwhile: _prepareNext, held: false);
  }

  /// Another one each time, all of them before the first comes back.
  JuryLine get _praise =>
      JuryLine.praises[(firstPraise + _praised) % JuryLine.praises.length];
  int _praised = 0;

  /// Reads an answer while the exam goes on, and keeps what comes out.
  Future<JuryReading?> _read(JuryStep step, JuryHeard heard) {
    final index = _index;
    _unread++;
    return _ask(JuryTask.of(step)!, heard).then((reading) {
      if (reading == null) return null;
      _set(() {
        _unread--;
        if (_keep(index, reading) && step.sound != null) {
          _answers[index] = heard;
        }
      });
      return reading;
    });
  }

  /// One measurement at a time; null when the sitting is over by then.
  Future<JuryReading?> _ask(JuryTask task, JuryHeard heard) {
    final reading = _reading.then<JuryReading?>((_) async {
      if (_closed) return null;
      try {
        return await measure(task, heard.inRoom(_roomDb));
      } catch (_) {
        return JuryMark.none(JuryMarkStatus.failed, heard.source);
      }
    });
    _reading = reading;
    return reading;
  }

  /// Asked again, an answer that cannot be measured does not take the place
  /// of one that was: false.
  bool _keep(int index, JuryReading reading) {
    bool measured(JuryReading? r) =>
        r is PieceReading ||
        (r is JuryMark && r.status == JuryMarkStatus.measured);
    if (!measured(reading)) {
      if (measured(_readings[index])) return false;
    } else {
      _knowRoom(reading);
    }
    _readings[index] = reading;
    return true;
  }

  void _knowRoom(JuryReading reading) {
    if (reading is JuryMark && reading.status != JuryMarkStatus.measured) {
      return;
    }
    if (reading.roomDb case final room?) {
      _roomDb = _roomDb == null || room < _roomDb! ? room : _roomDb;
    }
  }

  Future<AudioRouteSnapshot> _readRoute(AudioRouteProbe probe) async {
    try {
      return await probe.currentRoute().timeout(_routeDeadline);
    } catch (_) {
      return const AudioRouteSnapshot.unknown();
    }
  }

  /// One line; false when it was cut off. [thenTurn]: the learner answers
  /// right after it, without a pause. [held]: it waits for a tap, for the
  /// words a screen reader has to read out first.
  Future<bool> _say(
    JuryLine line,
    int run, {
    VoidCallback? meanwhile,
    bool thenTurn = false,
    bool? held,
  }) async {
    _set(() {
      _phase = JuryPhase.speaking;
      _line = line;
    });
    if (!_live(run)) return false;
    final from = _clock();
    final film = this.film.say(line);
    meanwhile?.call();
    // The second tap of a double tap must not skip what comes next.
    await _wait(breath, false);
    if (!_live(run)) return false;
    _Cue? cue;
    if (held ?? holdLines) {
      cue = await _wait();
    } else {
      var said = false;
      if (film != null) {
        cue = await _waitFor(
          film.then((whole) => said = whole),
          line.reading + _sayingLimit,
          true,
        );
        if (!_live(run)) return false;
      }
      // Without its film the line is there to be read.
      final left = film == null
          ? line.reading
          : line.reading - (_clock() - from);
      if (!said && cue != _Cue.tap && left > Duration.zero) {
        cue = await _wait(left);
      }
    }
    if (!_live(run)) return false;
    // Not back to listening yet: between two lines the head would jump there
    // and back. The learner's turn makes them listen.
    this.film.hold();
    _set(() => _line = null);
    if (!_live(run)) return false;
    // After a tap there may be a second one.
    if (!thenTurn || cue == _Cue.tap) await _wait(breath, false);
    return _live(run);
  }

  /// The learner's turn, from the moment the microphone opens until it is
  /// closed again.
  Future<_Cue> _listen(
    JuryStep step,
    int run,
    AudioRouteSnapshot? referenceRoute,
  ) async {
    final turn = step.turn!;
    final range = turn == JuryTurn.singRange;
    var open = false;
    _captureFailed = false;
    _heardAnswer = false;
    _heard = _early = null;
    _silent = false;
    _touchedAt = null;
    final piece = turn == JuryTurn.singPiece;
    // A screen reader's own voice would pass for the name.
    if (turn.opensMic && _micAllowed && !(turn.spoken && holdLines)) {
      _captureStartingRun = run;
      var routeChanged = false;
      try {
        try {
          await (_opening = ear.open(keep: turn.measured));
        } finally {
          _opening = null;
        }
        if (!_live(run)) return _Cue.dropped;
        if (referenceRoute != null && !_captureFailed) {
          // Starting capture may itself switch the input or output.
          // This read must not delay closing the already open microphone.
          final openedRoute = await _readRoute(ear as AudioRouteProbe);
          if (!_live(run)) return _Cue.dropped;
          routeChanged = _moved(referenceRoute, openedRoute);
        }
        // A stream can terminate before the native start future settles.
        // Do not publish a live microphone for that failed attempt.
        open = !_captureFailed;
        if (!open && _live(run)) await _shut();
      } catch (_) {
        // This turn goes on without it; the next one tries again.
        _captureFailed = true;
        if (_live(run)) await _shut();
      } finally {
        if (_captureStartingRun == run) _captureStartingRun = null;
      }
      // Whoever cut it off closes the microphone, see [_shut].
      if (!_live(run)) return _Cue.dropped;
      if (routeChanged) {
        pause(newDevice: true);
        return _Cue.dropped;
      }
    }
    StreamSubscription<double>? levels;
    StreamSubscription<double?>? pitches;
    final end = AnswerEndDetector(
      claps: turn.claps,
      speech: turn.spoken,
      oneNote: turn == JuryTurn.singNote || range,
      pause: piece
          ? pieceQuiet
          : turn.ownPiece
          ? lowerQuiet
          : null,
      // A few notes and a long silence are no piece yet.
      atLeast: piece ? pieceAtLeast : Duration.zero,
    );
    final from = _clock();
    var listening = true, looking = false;
    Duration? looked;
    // What the last look found, and since when it had been quiet then.
    (JuryMark, Duration?)? seen;
    // Measures what may be the whole answer; see [calmAfterNotes].
    void lookEarly(JuryTask task, Duration calm) {
      final since = end.quietSince;
      if (looking || since == looked || !end.mayBeOver(_clock() - from, calm)) {
        return;
      }
      final heard = ear.heard();
      if (heard == null) return;
      looking = true;
      looked = since;
      _ask(task, heard).then((reading) {
        looking = false;
        // Something came after it: that belongs to the answer too.
        if (!listening || !_live(run) || end.quietSince != since) return;
        if (reading is! JuryMark) return;
        if (!_allRight(task, reading)) {
          seen = (reading, since);
          end
            ..found =
                reading.status == JuryMarkStatus.measured ||
                reading.status == JuryMarkStatus.spoken
            ..more = _moreTime(task, reading);
          return;
        }
        _touchedAt = null;
        _early = reading;
        _heard = heard;
        _give(_Cue.answer);
      });
    }

    if (open) {
      final task = turn.ownPiece ? null : JuryTask.of(step);
      final calm = task == null ? Duration.zero : _calmAfter(task);
      levels = _followLevel(run, (db) {
        if (end.add(_clock() - from, db)) {
          _touchedAt = null;
          _give(_Cue.answer);
        } else if (task != null) {
          lookEarly(task, calm);
        }
      });
      if (range) pitches = _followPitch(run);
    }
    _set(() {
      _phase = JuryPhase.turn;
      _micOpen = open;
    });
    if (!_live(run)) {
      levels?.cancel().ignore();
      pitches?.cancel().ignore();
      return _Cue.dropped;
    }
    Timer? silence;
    final patience = !range
        ? turn.silence
        : switch (_ladder?.attempt) {
            null => firstRangeSilence,
            1 => turn.silence,
            _ => lastRangeSilence,
          };
    void look() {
      if (!_live(run) || !_micOpen || _captureFailed) return;
      final heard = ear.heard();
      // In the vocal range a croak ends the turn like silence does.
      if (!range) {
        if (heard == null) return;
        final sound = soundHeard(heard.samples, heard.sampleRateHz);
        if (sound == null) return;
        if (sound) {
          if (turn.ownPiece) return;
          // Something that was no answer: a cough, claps for a note. The
          // reader says so, and the jury asks again.
          final since = end.quietSince;
          if (since != null && _clock() - from - since >= strayQuiet) {
            return _give(_Cue.answer);
          }
          silence = Timer(const Duration(milliseconds: 500), look);
          return;
        }
        final left = patience - (_clock() - from);
        if (left > Duration.zero) {
          silence = Timer(left, look);
          return;
        }
      }
      if (end.quiet) return _give(_Cue.silence);
      // Someone may be starting this very moment.
      silence = Timer(const Duration(seconds: 1), look);
    }

    // With a screen reader the learner needs their own time.
    if (open && !holdLines) {
      silence = Timer(range || turn.ownPiece ? patience : strayFrom, look);
    }
    var cue = open && _captureFailed
        ? _Cue.time
        : await _wait(
            !open || piece || turn.spoken
                ? _limitOf(turn)
                : turn.ownPiece
                ? lowerLimit
                : range
                ? rangeLimit
                : micLimit,
          );
    if (turn.spoken && open && cue == _Cue.time && !end.quiet && _live(run)) {
      cue = await _wait(nameEnds);
    }
    listening = false;
    silence?.cancel();
    levels?.cancel().ignore();
    pitches?.cancel().ignore();
    if (!_live(run)) return _Cue.dropped;
    if (piece && open && _captureFailed) {
      // The recorder gave up, the singer did not: the jury listens on.
      await _shut();
      if (!_live(run)) return _Cue.dropped;
      open = false;
      final left = turn.limit! - (_clock() - from);
      cue = await _wait(left.isNegative ? Duration.zero : left);
      if (!_live(run)) return _Cue.dropped;
    }
    final longEnough = cue == _Cue.time || _clock() - from >= pieceAtLeast;
    if (!open) {
      _heardAnswer = piece && longEnough;
      return cue;
    }
    // What was found to be right is what was measured.
    final early = _early;
    var heard = early == null ? ear.heard() : _heard;
    if (_touchedAt case final at? when cue == _Cue.tap) {
      heard = heard?.without(_clock() - at);
    }
    await _shut();
    if (!_live(run)) return _Cue.dropped;
    // An invalidated stream is not completion evidence, even if it had
    // already emitted enough levels to look like an answer.
    if (!_captureFailed) {
      _heard = heard;
      _silent =
          early == null &&
          heard != null &&
          soundHeard(heard.samples, heard.sampleRateHz) == false;
      // Whoever goes on after it has given another answer.
      final found = switch (seen) {
        (final mark, final since) when since == end.quietSince => mark.status,
        _ => null,
      };
      _heardAnswer =
          turn.measured &&
          (early != null ||
              end.heardAnswer ||
              found == JuryMarkStatus.measured) &&
          found != JuryMarkStatus.spoken &&
          !_silent &&
          (!piece || longEnough);
    } else {
      _heard = _early = null;
    }
    if (piece || turn.spoken || range) return cue;
    // Still singing, or still thinking: the app stopped listening, not they.
    if (cue == _Cue.time) cue = await _wait();
    return cue;
  }

  /// How quiet it has to have been before [task] can be answered in full.
  static Duration _calmAfter(JuryTask task) {
    if (!task.turn.claps) return calmAfterNotes;
    var longest = 0;
    for (var i = 1; i < task.onsetsMs.length; i++) {
      longest = math.max(longest, task.onsetsMs[i] - task.onsetsMs[i - 1]);
    }
    final gap = Duration(milliseconds: longest + 150);
    return gap > calmAfterClaps ? gap : calmAfterClaps;
  }

  /// How much longer than usual the jury waits after what [mark] found.
  static Duration _moreTime(JuryTask task, JuryMark mark) =>
      mark.status == JuryMarkStatus.spoken
      ? moreAfterWords
      : mark.status != JuryMarkStatus.measured ||
            task.turn == JuryTurn.singRange
      ? Duration.zero
      : mark.heard < mark.expected - 1
      ? thinking
      : task.turn.claps
      ? Duration.zero
      : moreAfterSlip;

  /// Nothing is missing, wrong or too much, by the bounds of [task].
  static bool _allRight(JuryTask task, JuryMark mark) =>
      task.turn == JuryTurn.singRange
      ? judgeRangeTake(juryHz(mark), task.notes.single).match ==
            RangeMatch.matched
      : mark.full;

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
      film.hush();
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
      film.hush();
      _set(() {
        _micCleanupFailed = true;
        _micOpen = false;
        _phase = JuryPhase.paused;
        _line = null;
        level.value = _noLevel;
        pitch.value = SungPitch.none;
      });
      return;
    }
    _set(() {
      _micOpen = false;
      level.value = _noLevel;
      pitch.value = SungPitch.none;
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

  /// Waits for [done], at most [limit]: whatever hangs, the exam goes on.
  Future<_Cue> _waitFor(
    Future<void> done,
    Duration limit, [
    bool tappable = false,
  ]) {
    final cue = _wait(limit, tappable);
    final mine = _waiting;
    void end() {
      if (identical(_waiting, mine)) _end(_Cue.time);
    }

    done.then((_) => end(), onError: (Object _) => end());
    return cue;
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
