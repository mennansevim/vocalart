import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../domain/audio/capture_quality.dart';
import '../domain/submission.dart';
import '../midi/part_renderer.dart';
import 'take_engine.dart';
import 'wav_io.dart';

enum TakePhase {
  idle,
  preparing,
  recording,
  mixing,
  review,
  interrupted,
  failed,
}

/// One recording attempt: prepare the accompaniment, sing, hear the result,
/// correct the alignment. Unscored; nothing here judges the singing.
class TakeController extends ChangeNotifier {
  TakeController({
    required this.capture,
    required this.workDirectory,
    required this.maxSeconds,
    this.render,
    this.expectedRoute,
    Timer Function(Duration, void Function())? timer,
  }) : _timer = timer ?? Timer.new;

  final TakeCapture capture;
  final Directory workDirectory;
  final int maxSeconds;

  /// Null records with no accompaniment.
  final Future<RenderedPart> Function()? render;

  /// Optional route continuity check for the experimental quartet.
  final AudioRouteSnapshot? expectedRoute;
  final Timer Function(Duration, void Function()) _timer;

  TakePhase phase = TakePhase.idle;
  TakeInterruption? interruption;

  /// Why the last attempt failed, for logs and tests; never shown as is.
  Object? failure;
  bool get cleanupFailed => _cleanupFailed;
  bool _cleanupFailed = false;

  /// How the correction slider reads: ms the voice is moved earlier.
  int alignmentMs = 0;
  int? resultDurationMs;
  double levelDb = -60;

  /// Newest last: the real microphone level for the live wave.
  final recentLevels = <double>[];
  static const levelHistory = 46;

  static const alignmentRangeMs = 500;
  static const _routeDeadline = Duration(seconds: 2);

  RenderedPart? _part;
  int _lagMs = 0;
  Timer? _limit;
  StreamSubscription<TakeInterruption>? _interruptions;
  StreamSubscription<double>? _levels;
  bool _finishingCapture = false;
  var _epoch = 0;

  bool get accompanied => render != null;
  String get _vocalPath => '${workDirectory.path}/vocal.wav';
  String get _accompanimentPath => '${workDirectory.path}/accompaniment.wav';
  String get resultPath => '${workDirectory.path}/take.wav';
  TakeKind get kind =>
      accompanied ? TakeKind.accompaniedMix : TakeKind.unaccompanied;

  /// Count-in the singer hears before the first note, for the UI.
  Duration get countIn {
    final part = _part;
    if (part == null) return Duration.zero;
    return Duration(
      microseconds:
          part.countInSamples *
          Duration.microsecondsPerSecond ~/
          part.sampleRateHz,
    );
  }

  /// The singer's own sound of a reviewed take over a rendered part, with
  /// where that part's first sample lies in it. The correction slider is
  /// left out: it moves what is heard, not what was sung.
  ({String path, int lagMs, RenderedPart part})? get dryVoice {
    final part = _part;
    if (phase != TakePhase.review || part == null) return null;
    return (path: _vocalPath, lagMs: _lagMs, part: part);
  }

  void _set(TakePhase next) {
    phase = next;
    notifyListeners();
  }

  /// Renders first so singing starts on time, then opens the mic.
  Future<void> begin() async {
    if (_cleanupFailed) return;
    if (phase != TakePhase.idle &&
        phase != TakePhase.review &&
        phase != TakePhase.interrupted &&
        phase != TakePhase.failed) {
      return;
    }
    final epoch = ++_epoch;
    interruption = null;
    alignmentMs = 0;
    resultDurationMs = null;
    recentLevels.clear();
    _set(TakePhase.preparing);
    var startAttempted = false;
    try {
      final make = render;
      if (make != null) {
        final part = _part ??= await make();
        if (epoch != _epoch) return;
        await File(
          _accompanimentPath,
        ).writeAsBytes(await _encodeOff(part), flush: true);
      }
      if (epoch != _epoch) return;
      final sameRoute = expectedRoute == null || await _sameRoute();
      if (epoch != _epoch) return;
      if (!sameRoute || interruption != null) {
        interruption ??= TakeInterruption.routeChanged;
        _set(TakePhase.interrupted);
        return;
      }
      _interruptions = capture.interruptions.listen(_onInterrupted);
      _levels = capture.levelsDb.listen((db) {
        if (_finishingCapture || epoch != _epoch) return;
        levelDb = db;
        recentLevels.add(((db + 60) / 60).clamp(0.0, 1.0));
        if (recentLevels.length > levelHistory) recentLevels.removeAt(0);
        notifyListeners();
      });
      startAttempted = true;
      _lagMs = await capture.start(
        vocalPath: _vocalPath,
        accompanimentPath: make == null ? null : _accompanimentPath,
      );
      if (epoch != _epoch) return;
      if (expectedRoute != null) {
        final heldRoute = interruption == null && await _sameRoute();
        if (epoch != _epoch) return;
        if (!heldRoute || interruption != null) {
          interruption ??= TakeInterruption.routeChanged;
          await _stopWatching();
          startAttempted = false;
          await _checkedCleanup(capture.cancel);
          if (epoch == _epoch) _set(TakePhase.interrupted);
          return;
        }
      }
      final part = _part;
      final limit = part != null
          ? part.duration
          : Duration(seconds: maxSeconds);
      _limit = _timer(limit, finish);
      _set(TakePhase.recording);
    } catch (e) {
      if (epoch != _epoch) return;
      failure = e;
      await _stopWatching();
      if (expectedRoute != null && startAttempted) {
        // Startup may fail after acquiring the microphone.
        try {
          await _checkedCleanup(capture.cancel);
        } catch (cleanupError) {
          failure = cleanupError;
        }
      }
      if (epoch == _epoch) _set(TakePhase.failed);
    }
  }

  Future<void> _checkedCleanup(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (expectedRoute != null) _cleanupFailed = true;
      rethrow;
    }
  }

  Future<bool> _sameRoute() async {
    final expected = expectedRoute;
    if (expected == null) return true;
    AudioRouteSnapshot actual;
    try {
      actual = await capture.route().timeout(_routeDeadline);
    } on TimeoutException {
      // A stalled probe cannot verify continuity, even if the initial
      // route was unknown. In particular, do not hold the microphone open.
      return false;
    } catch (_) {
      actual = const AudioRouteSnapshot.unknown();
    }
    return actual.signature == expected.signature;
  }

  Future<void> _stopWatching() async {
    _limit?.cancel();
    _limit = null;
    await _interruptions?.cancel();
    await _levels?.cancel();
    _interruptions = null;
    _levels = null;
  }

  /// Throws the running take away, as a call or an unplugged cable does.
  Future<void> interrupt() => _onInterrupted(TakeInterruption.focusLost);

  Future<void> _onInterrupted(TakeInterruption reason) async {
    if (_finishingCapture) {
      interruption ??= reason;
      return;
    }
    if (phase == TakePhase.preparing && expectedRoute != null) {
      // Let a pending native start settle before cancelling it.
      interruption ??= reason;
      return;
    }
    if (phase != TakePhase.recording) return;
    final epoch = ++_epoch;
    interruption = reason;
    _set(TakePhase.mixing);
    try {
      await _stopWatching();
      if (epoch != _epoch) return;
      await _checkedCleanup(capture.cancel);
      if (epoch == _epoch) _set(TakePhase.interrupted);
    } catch (e) {
      if (epoch != _epoch) return;
      failure = e;
      _set(TakePhase.failed);
    }
  }

  /// The singer stopped, or the piece ended.
  Future<void> finish() async {
    if (phase != TakePhase.recording) return;
    final epoch = ++_epoch;
    _finishingCapture = expectedRoute != null;
    _set(TakePhase.mixing);
    try {
      bool sameRoute;
      try {
        if (!_finishingCapture) await _stopWatching();
        if (epoch != _epoch) return;
        await _checkedCleanup(capture.stop);
        sameRoute = expectedRoute == null || await _sameRoute();
      } finally {
        if (_finishingCapture) {
          await _stopWatching();
          _finishingCapture = false;
        }
      }
      if (epoch != _epoch) return;
      if (!sameRoute || interruption != null) {
        final vocal = File(_vocalPath);
        if (await vocal.exists()) await vocal.delete();
        if (epoch != _epoch) return;
        interruption ??= TakeInterruption.routeChanged;
        _set(TakePhase.interrupted);
        return;
      }
      await _produce(epoch);
      if (epoch != _epoch) return;
      _set(TakePhase.review);
    } catch (e) {
      if (epoch != _epoch) return;
      failure = e;
      _set(TakePhase.failed);
    }
  }

  Future<void> _produce(int epoch) async {
    final vocalFile = File(_vocalPath);
    final part = _part;
    if (part == null) {
      final durationMs = await _durationOff(await vocalFile.readAsBytes());
      if (durationMs <= 0) throw const FormatException('Empty take');
      await vocalFile.copy(resultPath);
      resultDurationMs = durationMs;
      return;
    }
    final bytes = await vocalFile.readAsBytes();
    final out = await _mixOff(bytes, part, _lagMs - alignmentMs);
    if (epoch != _epoch) return;
    await File(resultPath).writeAsBytes(out, flush: true);
    resultDurationMs = (out.length - 44) ~/ 2 * 1000 ~/ part.sampleRateHz;
  }

  /// After an accompanied take: the same part with this take's voice laid in
  /// at the current alignment, so a second part can be sung over it. Null
  /// before a reviewed accompanied take. Local only; nothing is sent.
  Future<RenderedPart?> duetAccompaniment() async {
    final part = _part;
    if (phase != TakePhase.review || part == null) return null;
    final bytes = await File(_vocalPath).readAsBytes();
    final samples = await _layerOff(bytes, part, _lagMs - alignmentMs);
    return RenderedPart(
      samples: samples,
      sampleRateHz: part.sampleRateHz,
      countInSamples: part.countInSamples,
    );
  }

  /// Moves the voice against the accompaniment and mixes again.
  Future<void> setAlignment(int ms) async {
    if (phase != TakePhase.review || _part == null) return;
    final epoch = ++_epoch;
    alignmentMs = ms.clamp(-alignmentRangeMs, alignmentRangeMs);
    _set(TakePhase.mixing);
    try {
      await _produce(epoch);
      if (epoch != _epoch) return;
      _set(TakePhase.review);
    } catch (e) {
      if (epoch != _epoch) return;
      failure = e;
      _set(TakePhase.failed);
    }
  }

  @override
  void dispose() {
    _epoch++;
    final recording = phase == TakePhase.recording;
    unawaited(_stopWatching());
    if (recording) unawaited(capture.cancel().catchError((Object _) {}));
    super.dispose();
  }
}

// Top level on purpose: a closure made inside the controller would drag it,
// listeners and all, into the isolate message.

Future<Uint8List> _encodeOff(RenderedPart part) =>
    Isolate.run(() => encodeWav(part.samples, part.sampleRateHz));

Future<Int16List> _layerOff(Uint8List vocal, RenderedPart part, int offsetMs) =>
    Isolate.run(
      () => layerVocal(
        vocal: readWav(vocal),
        accompaniment: part.samples,
        sampleRateHz: part.sampleRateHz,
        countInSamples: part.countInSamples,
        offsetMs: offsetMs,
      ),
    );

Future<int> _durationOff(Uint8List bytes) =>
    Isolate.run(() => readWav(bytes).durationMs);

Future<Uint8List> _mixOff(Uint8List vocal, RenderedPart part, int offsetMs) =>
    Isolate.run(() {
      final mixed = mixTake(
        vocal: readWav(vocal),
        accompaniment: part.samples,
        sampleRateHz: part.sampleRateHz,
        countInSamples: part.countInSamples,
        offsetMs: offsetMs,
      );
      if (mixed.isEmpty) throw const FormatException('Empty take');
      return encodeWav(mixed, part.sampleRateHz);
    });
