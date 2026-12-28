import 'dart:async';

import '../../../domain/audio/audio_capture.dart';
import '../../../domain/audio/capture_quality.dart';
import '../../../infrastructure/audio/plugin_audio_lab_backend.dart';

/// The jury exam's microphone. It gives the input level and nothing else:
/// for the light that says "it is on", and to notice that the learner has
/// answered and finished. No pitch, no claps, no recording is read from it.
abstract interface class JuryEar {
  /// Input level in dBFS while open; not calibrated between phones.
  Stream<double> get levelDb;

  /// A call, headphones, another device.
  Stream<AudioLabInterruption> get interruptions;
  Future<bool> requestPermission();

  /// Completes once the microphone is really open.
  Future<void> open();

  /// Closes it and throws away what it heard. Safe when it is not open.
  Future<void> shut();
  Future<void> dispose();
}

/// One backend for the whole sitting: opened and discarded at every turn.
class MicJuryEar implements JuryEar, AudioRouteProbe {
  // Live PCM stays in memory and is dropped by discardCapture; the plugin's
  // file recorder would put the learner's voice on disk.
  final _backend = PluginAudioLabBackend(livePcm: true);

  @override
  Stream<double> get levelDb => _backend.inputLevelDb;
  @override
  Stream<AudioLabInterruption> get interruptions => _backend.interruptions;
  @override
  Future<AudioRouteSnapshot> currentRoute() => _backend.currentRoute();
  @override
  Future<bool> requestPermission() => _backend.requestMicrophonePermission();
  @override
  Future<void> open() => _backend.startCapture();
  @override
  Future<void> shut() => _backend.discardCapture();
  @override
  Future<void> dispose() => _backend.close();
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
  AnswerEndDetector({required this.claps});

  /// Claps are short with long gaps; singing holds and breathes.
  final bool claps;

  /// This far above the room it may be the learner; below [_nearRoomDb],
  /// silence.
  double get _aboveRoomDb => claps ? 18 : 12;
  static const _nearRoomDb = 7.0;

  /// The opening click, and the level before the microphone has settled.
  static const _settle = Duration(milliseconds: 250);
  static const _deadDb = -100.0;

  /// The shortest sung answer, in one go. A dip as short as [_dip], one
  /// reading of the level, does not cut it.
  static const _sungFor = Duration(milliseconds: 800);
  static const _dip = Duration(milliseconds: 250);
  // Level callbacks normally arrive every 100 ms or faster. A longer gap
  // is missing observation, not silence or a sustained sound.
  static const _maxLevelGap = Duration(milliseconds: 250);
  static const _leastClaps = 3;

  Duration get quietNeeded => claps
      ? const Duration(milliseconds: 2600)
      : const Duration(milliseconds: 1800);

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
    if (at - since < quietNeeded || !_answered(room)) return false;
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

  /// Whether an answer was heard, also when the learner ended the turn
  /// before the room went quiet. False is no proof of silence: without a
  /// quiet moment the room is unknown.
  bool get heardAnswer {
    final room = _room;
    return _done || (room != null && _answered(room));
  }

  /// Whether an answer is among the sounds heard so far.
  bool _answered(double room) => claps ? _clapped(room) : _sang(room);

  /// Only the time well above the room counts: a knock that dies away in a
  /// restless room would otherwise last as long as a short note.
  bool _sang(double room) {
    Duration? start, last;
    for (final (at, db) in _heard) {
      if (db < room + _aboveRoomDb) continue;
      if (start == null || at - last! > _dip) start = at;
      if (at - start >= _sungFor) return true;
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
