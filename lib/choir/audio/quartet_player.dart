import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'quartet_audio.dart';
import 'stem_mixer.dart';
import 'take_engine.dart';

/// Plays a set of voices as one file, so they cannot drift apart, and swaps
/// that file when a voice is turned on or off (KORO-DORTSES-01 §7, way A).
/// The old mix goes on until the new one is ready; the new one takes over
/// at the place reached by then. A short gap at the swap is expected.
class QuartetPlayer extends ChangeNotifier {
  QuartetPlayer({
    required this._player,
    required this.directory,
    required this.samples,
    required this.seconds,
    this.bars = 46,
    Stopwatch Function()? clock,
    this._mix = writeMix,
  }) : _sinceEvent = (clock ?? Stopwatch.new)() {
    _subs
      ..add(_player.positions.listen(_onPosition))
      ..add(_player.playingChanges.listen(_onPlaying));
  }

  final ChoirPlayer _player;
  final Directory directory;
  final int samples;
  final double seconds;
  final int bars;
  final Future<List<double>> Function(List<Stem>, int, String, int) _mix;

  /// Position events come some hundred milliseconds apart; the time since
  /// the last one fills the gap.
  final Stopwatch _sinceEvent;
  final _subs = <StreamSubscription<Object?>>[];
  var _generation = 0;
  var _swapping = false;
  var _closed = false;
  Future<bool> _swap = Future.value(false);

  /// Whether the listener wants sound: [playing] follows the player, which
  /// also stops for a moment while the files change places.
  var _wanted = false;
  Duration _last = Duration.zero;
  String? _file;

  var playing = false;

  /// A mix is being made.
  var busy = false;
  var failed = false;
  List<double> peaks = const [];

  bool get ready => _file != null;
  Duration get length => Duration(milliseconds: (seconds * 1000).round());

  Duration get position {
    final now = playing ? _last + _sinceEvent.elapsed : _last;
    return now > length ? length : now;
  }

  void _onPosition(Duration at) {
    // While the files change places the player reports the new file's start.
    if (_swapping) return;
    _last = at;
    _sinceEvent
      ..reset()
      ..start();
    notifyListeners();
  }

  void _onPlaying(bool now) {
    if (_swapping || now == playing) return;
    _last = position;
    _sinceEvent.reset();
    playing = now;
    _wanted = now;
    notifyListeners();
  }

  /// Puts [stems] in place of what plays. Of several calls in a row only
  /// the last one is heard.
  Future<void> show(List<Stem> stems) async {
    final generation = ++_generation;
    busy = true;
    failed = false;
    notifyListeners();
    // The orphan cleaner knows this name.
    final path = '${directory.path}/mix-$generation.wav';
    try {
      final outline = await _mix(stems, samples, path, bars);
      if (_closed || generation != _generation) {
        await _delete(path);
        return;
      }
      // One swap at a time, or two files would open into each other.
      final turn = _swap.then((_) => _take(path, generation));
      _swap = turn.catchError((Object _) => false);
      if (!await turn) {
        await _delete(path);
        return;
      }
      peaks = outline;
    } catch (_) {
      if (!_closed && generation == _generation) failed = true;
    }
    if (_closed || generation != _generation) return;
    busy = false;
    notifyListeners();
  }

  /// Opens [path] where the old mix is now. False when a newer mix is on
  /// its way.
  Future<bool> _take(String path, int generation) async {
    if (_closed || generation != _generation) return false;
    final before = _file;
    // Read before the swap: opening a file resets the player's own place.
    final at = position;
    _swapping = true;
    try {
      await _player.open(path);
      if (at > Duration.zero) await _player.seek(at);
      // The listener may have paused while the files changed places.
      if (_wanted && !_closed) await _player.play();
    } finally {
      _swapping = false;
    }
    if (_closed) return false;
    if (playing && !_wanted) await _player.pause();
    _file = path;
    _last = at;
    _sinceEvent
      ..reset()
      ..start();
    playing = _wanted;
    if (before != null) await _delete(before);
    return true;
  }

  Future<void> _delete(String path) async {
    try {
      await File(path).delete();
    } catch (_) {}
  }

  Future<void> toggle() async {
    if (_file == null) return;
    if (_wanted) return pause();
    _wanted = true;
    // A swap under way starts the new file itself.
    if (_swapping) return;
    if (position >= length) await seek(Duration.zero);
    await _player.play();
  }

  Future<void> pause() async {
    if (!_wanted && !playing) return;
    _wanted = false;
    await _player.pause();
  }

  Future<void> seek(Duration to) async {
    final at = to < Duration.zero
        ? Duration.zero
        : to > length
        ? length
        : to;
    await _player.seek(at);
    _last = at;
    _sinceEvent.reset();
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    for (final s in _subs) {
      s.cancel();
    }
    _player.close();
    super.dispose();
  }
}
