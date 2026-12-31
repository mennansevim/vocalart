import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;

import '../../../domain/audio/audio_capture.dart';
import '../../../domain/audio/capture_quality.dart';
import '../../../domain/audio/live_pitch_tracker.dart';
import '../../../domain/models/measurement_provenance.dart';
import '../../../infrastructure/audio/plugin_audio_lab_backend.dart';
import 'jury_marks.dart';
import 'jury_steps.dart';

/// The jury exam's microphone. It gives the input level, for the light that
/// says "it is on" and to notice that the learner has answered and finished,
/// and what it heard in this turn, for the marks. Both stay in memory.
abstract interface class JuryEar {
  /// Input level in dBFS while open; not calibrated between phones.
  Stream<double> get levelDb;

  /// A call, headphones, another device.
  Stream<AudioLabInterruption> get interruptions;
  Future<bool> requestPermission();

  /// Completes once the microphone is really open. Without [keep] only the
  /// level is given out: [heard] stays null, and [shut] drops the rest.
  Future<void> open({bool keep = true});

  /// What was heard since it opened; null when that is nothing. To be read
  /// before [shut].
  JuryHeard? heard();

  /// Closes it and throws away what it heard. Safe when it is not open.
  Future<void> shut();
  Future<void> dispose();
}

/// A microphone that also follows the pitch while someone listens to it. Only
/// for the eye: no answer is judged by it.
abstract interface class JuryPitchEar {
  /// Hz, or null while there is no clear pitch.
  Stream<double?> get livePitchHz;
}

/// One look at the pitch being sung. Two looks at the same pitch are still
/// two: [look] tells them apart.
@immutable
class SungPitch {
  const SungPitch(this.look, this.hz);
  static const none = SungPitch(0, null);
  final int look;

  /// Null without a clear pitch.
  final double? hz;
  SungPitch then(double? hz) => SungPitch(look + 1, hz);
}

/// One backend for the whole sitting: opened and discarded at every turn.
class MicJuryEar implements JuryEar, JuryPitchEar, AudioRouteProbe {
  // Live PCM stays in memory and is dropped by discardCapture; the plugin's
  // file recorder would put the learner's voice on disk.
  final _backend = PluginAudioLabBackend(
    livePcm: true,
    // The piece may take a minute and a half.
    captureSeconds: JuryTurn.singPiece.limit!.inSeconds + 10,
  );
  final _chunks = <Int16List>[];
  StreamSubscription<List<double>>? _samples;
  final _pitch = StreamController<double?>.broadcast();
  LivePitchTracker? _tracker;

  @override
  Stream<double?> get livePitchHz => _pitch.stream;
  @override
  Stream<double> get levelDb => _backend.inputLevelDb;
  @override
  Stream<AudioLabInterruption> get interruptions => _backend.interruptions;
  @override
  Future<AudioRouteSnapshot> currentRoute() => _backend.currentRoute();
  @override
  Future<bool> requestPermission() => _backend.requestMicrophonePermission();
  @override
  Future<void> open({bool keep = true}) async {
    await _forget();
    if (keep) {
      _samples = _backend.liveSamples.listen((chunk) {
        _chunks.add(
          Int16List.fromList([for (final s in chunk) (s * 32768).round()]),
        );
        if (!_pitch.hasListener) return;
        (_tracker ??= LivePitchTracker(
          // The quietest the marks are read from, see [answerLevel].
          silenceDb: -58,
          onPitch: (hz) {
            if (!_pitch.isClosed) _pitch.add(hz);
          },
        )).add(chunk, _backend.liveSampleRateHz);
      });
    }
    await _backend.startCapture();
  }

  @override
  JuryHeard? heard() {
    if (_chunks.isEmpty) return null;
    final all = Int16List(_chunks.fold(0, (n, c) => n + c.length));
    var at = 0;
    for (final chunk in _chunks) {
      all.setAll(at, chunk);
      at += chunk.length;
    }
    return JuryHeard(
      all,
      _backend.liveSampleRateHz,
      MeasurementSource.microphone,
    );
  }

  Future<void> _forget() async {
    await _samples?.cancel();
    _samples = null;
    _tracker?.reset();
    _chunks.clear();
  }

  @override
  Future<void> shut() async {
    try {
      await _forget();
    } finally {
      await _backend.discardCapture();
    }
  }

  @override
  Future<void> dispose() async {
    try {
      await _forget();
      await _tracker?.close();
      await _pitch.close();
    } finally {
      await _backend.close();
    }
  }
}

/// Notices that the learner has stopped: an answer clearly louder than this
/// room was heard, then the room went quiet again.
///
/// Phones report different levels for the same sound, so nothing here is an
/// absolute loudness: the room is the quietest part of this turn so far. A
/// room is never still either: keys, a chair or a cup are as loud as a voice,
/// only shorter. So singing has to last, and claps have to be strong and
/// close together. In doubt it stays silent and the learner's "I am done"
/// ends the turn. It never judges the answer.
class AnswerEndDetector {
  AnswerEndDetector({
    this.claps = false,
    this.speech = false,
    this.oneNote = false,
    this.pause,
    this.atLeast = Duration.zero,
  });

  /// How long a pause can be that is not yet the end: people breathe and
  /// think in the middle of a piece. Null: by the kind of answer.
  final Duration? pause;

  /// Quiet that begins sooner than this has to last twice as long.
  final Duration atLeast;

  /// Claps are short with long gaps; singing holds and breathes.
  final bool claps;

  /// A name or a few words: much shorter than anything sung.
  final bool speech;

  /// Nothing comes after the one note: the jury need not wait for more.
  final bool oneNote;

  /// This far above the room it may be the learner; below [_nearRoomDb],
  /// silence.
  double get _aboveRoomDb => claps ? 18 : 12;
  static const _nearRoomDb = 7.0;

  /// The opening click, and the level before the microphone has settled.
  static const _settle = Duration(milliseconds: 250);
  static const _deadDb = -100.0;

  /// The shortest sung answer, in one go. A dip as short as [_dip], one
  /// reading of the level, does not cut it.
  Duration get _sungFor => Duration(milliseconds: speech ? 250 : 800);
  static const _dip = Duration(milliseconds: 250);

  /// Long enough to look whether the answer is already there, see
  /// [mayBeOver].
  static const _short = Duration(milliseconds: 100);
  // Level callbacks normally arrive every 100 ms or faster. A longer gap
  // is missing observation, not silence or a sustained sound.
  static const _maxLevelGap = Duration(milliseconds: 250);
  static const _leastClaps = 3;

  Duration get quietNeeded =>
      pause ??
      Duration(
        milliseconds: claps
            ? 2600
            : speech
            ? 1300
            : oneNote
            ? 1100
            : 1800,
      );

  /// The reader has found something to answer to in it, however short it was:
  /// a few clipped notes, a question to the jury. Quiet after that is enough.
  bool found = false;

  /// How much longer than [quietNeeded] it has to be quiet: what was heard so
  /// far looks unfinished.
  Duration more = Duration.zero;

  /// Everything heard in this turn. The room is only known once it has been
  /// quiet, so the start of the answer is looked at again then.
  final _heard = <(Duration, double)>[];

  /// Time spent at each whole dB, in microseconds.
  final _timeAt = List<int>.filled(101, 0);
  int _total = 0;
  bool _done = false;
  Duration? _quietSince;

  /// Feeds the level at [at] since the microphone opened. True once, when
  /// the answer is over.
  bool add(Duration at, double db) {
    if (_done || at < _settle || !db.isFinite || db <= _deadDb) return false;
    var spent = 0;
    if (_heard.isNotEmpty) {
      final gap = at - _heard.last.$1;
      if (gap <= Duration.zero) return false;
      if (gap > _maxLevelGap) {
        _heard.clear();
        _timeAt.fillRange(0, _timeAt.length, 0);
        _total = 0;
        _quietSince = null;
      } else {
        spent = gap.inMicroseconds;
      }
    }
    _heard.add((at, db));
    _timeAt[(db - _deadDb).round().clamp(0, 100)] += spent;
    _total += spent;
    final room = _room;
    if (room == null) return false;
    if (db >= room + _nearRoomDb) {
      _quietSince = null;
      return false;
    }
    final since = _quietSince ??= at;
    final needed = quietNeeded + more;
    if (at - since < (since < atLeast ? needed * 2 : needed)) return false;
    if (!found && !_answered(room)) return false;
    return _done = true;
  }

  /// The level under which the quietest twentieth of the turn lies. A
  /// learner who starts at once hides the room until they pause.
  double? get _room {
    if (_total == 0) return null;
    var time = 0;
    for (var i = 0; i < _timeAt.length; i++) {
      time += _timeAt[i];
      if (time * 20 >= _total) return i + _deadDb;
    }
    return null;
  }

  /// Nothing above the room at this moment, as far as is known.
  bool get quiet => _room == null || _quietSince != null;

  /// Since when nothing is above the room; null while something is.
  Duration? get quietSince => _quietSince;

  /// Something that could be the whole answer, and quiet for [calm] since.
  /// Worth measuring already: only what turns out to be all right may end
  /// the turn this early, anything else may still be going on.
  bool mayBeOver(Duration at, Duration calm) {
    final room = _room, since = _quietSince;
    if (_done || room == null || since == null || at - since < calm) {
      return false;
    }
    // Where claps were asked for, a voice is worth a look too.
    return claps
        ? _clapped(room) || _sang(room, _sungFor)
        : _sang(room, _short);
  }

  /// Whether an answer was heard, also when the learner ended the turn
  /// before the room went quiet. False is no proof of silence: without a
  /// quiet moment the room is unknown.
  bool get heardAnswer {
    final room = _room;
    return _done || (room != null && _answered(room));
  }

  /// Whether an answer is among the sounds heard so far.
  bool _answered(double room) => claps ? _clapped(room) : _sang(room, _sungFor);

  /// Only the time well above the room counts: a knock that dies away in a
  /// restless room would otherwise last as long as a short note.
  bool _sang(double room, Duration least) {
    Duration? start, last;
    for (final (at, db) in _heard) {
      if (db < room + _aboveRoomDb) continue;
      if (start == null || at - last! > _dip) start = at;
      if (at - start >= least) return true;
      last = at;
    }
    return false;
  }

  /// A clap starts well above the room and ends near it. Claps far apart are
  /// not one answer.
  bool _clapped(double room) {
    Duration? end;
    var clapping = false;
    var near = 0;
    for (final (at, db) in _heard) {
      if (!clapping && db >= room + _aboveRoomDb) {
        clapping = true;
        near = end != null && at - end < quietNeeded ? near + 1 : 1;
        if (near >= _leastClaps) return true;
      } else if (clapping && db < room + _nearRoomDb) {
        clapping = false;
        end = at;
      }
    }
    return false;
  }
}
