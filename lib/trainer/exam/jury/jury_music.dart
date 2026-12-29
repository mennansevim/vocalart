import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../../../infrastructure/audio/platform_audio_session.dart';

/// What sounds in front of the door. Decoration only: it never delays the
/// exam, and a failure stays silent.
abstract interface class JuryMusic {
  /// Begins softly, or goes on from where [stop] left it.
  void play();

  /// Fades out and completes once nothing sounds any more; the microphone
  /// waits for that. Never throws.
  Future<void> stop({Duration fade});

  Future<void> dispose();
}

class NoJuryMusic implements JuryMusic {
  const NoJuryMusic();
  @override
  void play() {}
  @override
  Future<void> stop({Duration fade = Duration.zero}) async {}
  @override
  Future<void> dispose() async {}
}

/// Bach's first prelude on the owner's own piano recordings, over and over
/// (assets/audio/jury/README.md).
class DoorMusic implements JuryMusic {
  static const asset = 'assets/audio/jury/door.mp3';
  static const _rise = Duration(milliseconds: 900);
  static const _step = Duration(milliseconds: 40);

  AudioPlayer? _player;
  Directory? _directory;
  double _volume = 0;
  bool _wanted = false, _gone = false;

  /// One thing at a time; a start that is no longer [_wanted] gives way.
  Future<void> _last = Future.value();
  Future<void> _then(Future<void> Function() what) =>
      _last = _last.then((_) => what()).catchError((Object _) => _release());

  @override
  void play() {
    if (_wanted || _gone || kIsWeb) return;
    _wanted = true;
    unawaited(_then(_start));
  }

  Future<void> _start() async {
    if (!_wanted) return;
    // Someone listening to music keeps it.
    if (await PlatformAudioSession.instance.otherAudioPlaying()) return;
    final player = _player ?? await _load();
    if (!_wanted) return;
    await player.setVolume(_volume = 0);
    unawaited(player.play().catchError((Object _) {}));
    await _fade(player, 1, _rise, () => _wanted);
  }

  Future<AudioPlayer> _load() async {
    final data = await rootBundle.load(asset);
    final directory = _directory = await (await getTemporaryDirectory())
        .createTemp('resonia-door-');
    final file = File('${directory.path}/door.mp3');
    await file.writeAsBytes(Uint8List.sublistView(data), flush: true);
    // Like the greeting at launch, it leaves the audio session alone.
    final player = _player = AudioPlayer(
      handleInterruptions: false,
      handleAudioSessionActivation: false,
      androidApplyAudioAttributes: false,
    );
    if (Platform.isAndroid) {
      await player.setAndroidAudioAttributes(
        PlatformAudioSession.followsRingerMode,
      );
    }
    await player.setFilePath(file.path);
    await player.setLoopMode(LoopMode.one);
    return player;
  }

  Future<void> _fade(
    AudioPlayer player,
    double goal,
    Duration over,
    bool Function() on,
  ) async {
    final from = _volume;
    final steps = over.inMilliseconds ~/ _step.inMilliseconds;
    for (var i = 1; i <= steps && on(); i++) {
      await player.setVolume(_volume = from + (goal - from) * i / steps);
      await Future<void>.delayed(_step);
    }
  }

  @override
  Future<void> stop({Duration fade = const Duration(milliseconds: 280)}) {
    _wanted = false;
    return _then(() async {
      final player = _player;
      if (player == null || !player.playing) return;
      await _fade(player, 0, fade, () => !_wanted && !_gone);
      await player.pause();
    });
  }

  @override
  Future<void> dispose() {
    if (_gone) return _last;
    stop(fade: Duration.zero).ignore();
    _gone = true;
    return _then(_release);
  }

  Future<void> _release() async {
    final player = _player, directory = _directory;
    _player = null;
    _directory = null;
    try {
      await player?.dispose();
    } catch (_) {}
    try {
      await directory?.delete(recursive: true);
    } catch (_) {}
  }
}
