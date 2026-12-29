import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import 'jury_film.dart';
import 'jury_lines.dart';

/// One film file, as [JuryPlayer] needs it.
abstract interface class FilmClip {
  /// Ready to start at once. Throws when it cannot be played.
  Future<void> load();
  Future<void> play();
  Future<void> pause();

  /// Back to the start, for a film that was cut off.
  Future<void> rewind();
  Future<Duration> position();

  /// Played to its end, or broken down on the way.
  Future<void> get ended;
  Widget view();
  Future<void> dispose();
}

/// A film from the app's own assets.
class AssetFilmClip implements FilmClip {
  AssetFilmClip(String name, {required this.loops, required this.silent})
    : _video = VideoPlayerController.asset(
        'assets/jury/$name.mp4',
        // On Android the film would otherwise ask for the audio focus and
        // take it from the piano. On iOS the option would replace the audio
        // session the microphone needs.
        videoPlayerOptions: defaultTargetPlatform == TargetPlatform.android
            ? VideoPlayerOptions(mixWithOthers: true)
            : null,
      );
  final bool loops, silent;
  final VideoPlayerController _video;
  Completer<void> _ended = Completer<void>();

  void _look() {
    final now = _video.value;
    if ((now.isCompleted || now.hasError) && !_ended.isCompleted) {
      _ended.complete();
    }
  }

  @override
  Future<void> load() async {
    await _video.initialize();
    await _video.setLooping(loops);
    if (silent) await _video.setVolume(0);
    _video.addListener(_look);
  }

  @override
  Future<void> play() => _video.play();
  @override
  Future<void> pause() => _video.pause();
  @override
  Future<void> rewind() async {
    await _video.seekTo(Duration.zero);
    if (_ended.isCompleted) _ended = Completer<void>();
  }

  @override
  Future<Duration> position() async => await _video.position ?? Duration.zero;
  @override
  Future<void> get ended => _ended.future;
  @override
  Widget view() => FittedBox(
    fit: BoxFit.cover,
    clipBehavior: Clip.hardEdge,
    child: SizedBox.fromSize(
      size: _video.value.size,
      child: VideoPlayer(_video),
    ),
  );
  @override
  Future<void> dispose() => _video.dispose();
}

/// A film that is loading, loaded, or known not to work.
class _Reel {
  _Reel(this.name, this.film) {
    ready = film
        .load()
        .timeout(const Duration(seconds: 4))
        .then((_) => true, onError: (Object _) => false);
  }
  final String name;
  final FilmClip film;
  late final Future<bool> ready;
}

/// What is seen of one juror: the film [on] top, and the one it replaces
/// until [on] has faded in. With neither, their photo.
class JurySeat {
  _Reel? _on, _below;
  String _wanted = '';
  int _turn = 0;

  FilmClip? get on => _on?.film;
  FilmClip? get below => _below?.film;

  /// The film's name, for the screen's keys.
  String get name => _on?.name ?? '';
}

/// How far the door is.
enum JuryDoorStage { shut, opening, near, open }

/// Where the pianist's films can stand still. Measured in the files: eyes on
/// the keys, the head at its calmest, eyes back on the learner.
class _KeysFilm {
  const _KeysFilm(this.name, this.longest, this.down, this.rest, this.up);
  final String name;

  /// Milliseconds: the longest sound it suits, then places in the film.
  final int longest, down, rest, up;
}

/// Plays the jury's films in `assets/jury`. They are never slowed down or
/// sped up: a piano that sounds longer than the film finds the pianist
/// resting over the keys (user decision, 2026-12-29).
class JuryPlayer extends ChangeNotifier implements JuryFilm {
  JuryPlayer({
    FilmClip Function(String name, {required bool loops, required bool silent})?
    open,
    this.muted = false,
    this.still = false,
  }) : _open = open ?? AssetFilmClip.new {
    _load(_door);
  }
  final FilmClip Function(
    String name, {
    required bool loops,
    required bool silent,
  })
  _open;

  /// The written words are read out instead.
  bool muted;

  /// Reduced motion: the door is simply open.
  bool still;

  static const _door = 'kapi';
  static const _short = _KeysFilm('P-caliyor-kisa', 2500, 600, 1600, 2900);
  static const _long = _KeysFilm('P-caliyor-orta', 1 << 30, 600, 3600, 5100);

  /// The head starts to rise half a second after the resting place, so the
  /// film goes on a little before the sound ends.
  static const _early = Duration(milliseconds: 400);

  /// The nod is over: the face is calm again. The second one waits, so they
  /// do not nod as one.
  static const _nods = {Juror.greeter: (0, 2600), Juror.pianist: (350, 2800)};

  static const _doorNear = Duration(milliseconds: 2200);
  static const _doorOpen = Duration(milliseconds: 3400);

  /// The door fades while the jury appears behind it.
  static const doorFade = Duration(milliseconds: 700);
  static const _look = Duration(milliseconds: 30);

  final _reels = <String, _Reel>{};
  final _seats = {for (final j in Juror.values) j: JurySeat()};
  Set<String> _next = const {_door};
  bool _over = false;

  JurySeat seat(Juror juror) => _seats[juror]!;

  JuryDoorStage get door => _doorStage;
  JuryDoorStage _doorStage = JuryDoorStage.shut;
  FilmClip? get doorFilm => _doorFilm;
  FilmClip? _doorFilm;

  static bool _loops(String name) => name.endsWith('-dinliyor');
  static String _listening(Juror juror) => '${juror.code}-dinliyor';
  bool _speaks(String name) => JuryLine.values.any((l) => l.clip == name);

  _Reel _load(String name) => _reels[name] ??= _Reel(
    name,
    _open(name, loops: _loops(name), silent: muted || !_speaks(name)),
  );

  /// Lets go of every film that is neither seen, nor next, nor a loop.
  void _sweep() {
    if (_over) return;
    final kept = {
      ..._next,
      for (final j in Juror.values) _listening(j),
      for (final s in _seats.values) ...[
        s._wanted,
        ?s._on?.name,
        ?s._below?.name,
      ],
    };
    for (final name in [..._reels.keys]) {
      if (kept.contains(name)) continue;
      _drop(_reels.remove(name)!);
    }
  }

  /// After the frame that stops showing it.
  void _drop(_Reel reel) {
    void dispose() => reel.film.dispose().ignore();
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) => dispose());
    binding.ensureVisualUpdate();
  }

  /// [seat] shows [name] as soon as it is loaded; until then whatever was
  /// there stays. Null when it cannot be shown or something else came first.
  Future<_Reel?> _show(Juror juror, String name) async {
    final seat = _seats[juror]!;
    final turn = ++seat._turn;
    seat._wanted = name;
    bool mine() => !_over && turn == seat._turn;
    final old = seat._on;
    if (old != null && old.name == name) {
      try {
        if (!_loops(name)) await old.film.rewind();
        if (mine()) await old.film.play();
      } catch (_) {
        return null;
      }
      return mine() ? old : null;
    }
    // Silent at once: the microphone may be next.
    if (old != null && _speaks(old.name)) old.film.pause().ignore();
    final reel = _load(name);
    if (!await reel.ready || !mine()) return null;
    try {
      await reel.film.play();
    } catch (_) {
      return null;
    }
    if (!mine()) {
      if (!identical(seat._on, reel)) reel.film.pause().ignore();
      return null;
    }
    // The first picture takes a moment longer than the first sound.
    await _until(
      reel,
      const Duration(milliseconds: 40),
      mine,
      most: const Duration(milliseconds: 400),
    );
    if (!mine()) {
      if (!identical(seat._on, reel)) reel.film.pause().ignore();
      return null;
    }
    seat
      .._below = seat._on
      .._on = reel;
    notifyListeners();
    return reel;
  }

  /// [juror]'s film has faded in: nothing shines through any more.
  void shown(Juror juror) {
    final seat = _seats[juror]!;
    final below = seat._below;
    if (below == null || _over) return;
    seat._below = null;
    below.film.pause().ignore();
    notifyListeners();
    // A film is played once; only the loops come back.
    if (!_loops(below.name)) {
      if (identical(_reels[below.name], below)) _reels.remove(below.name);
      _drop(below);
      if (_next.contains(below.name)) _load(below.name);
    }
    _sweep();
  }

  /// Waits until [reel] has played to [at], or is not [wanted] any more.
  Future<void> _until(
    _Reel reel,
    Duration at,
    bool Function() wanted, {
    Duration? most,
  }) async {
    var waited = Duration.zero;
    while (wanted()) {
      try {
        if (await reel.film.position() >= at) return;
      } catch (_) {
        return;
      }
      if (!wanted() || (most != null && waited >= most)) return;
      await Future<void>.delayed(_look);
      waited += _look;
    }
  }

  @override
  Future<void>? openDoor() {
    if (still) {
      _doorStage = JuryDoorStage.open;
      return null;
    }
    return _openDoor();
  }

  Future<void> _openDoor() async {
    listen();
    final reel = _load(_door);
    bool mine() => !_over && _doorStage != JuryDoorStage.open;
    if (await reel.ready && mine()) {
      try {
        await reel.film.play();
        _doorFilm = reel.film;
        _setDoor(JuryDoorStage.opening);
        await _until(reel, _doorNear, mine);
        if (mine()) _setDoor(JuryDoorStage.near);
        await _until(reel, _doorOpen, mine);
      } catch (_) {
        // The room is behind it either way.
      }
    }
    if (_over) return;
    _setDoor(JuryDoorStage.open);
    await Future<void>.delayed(doorFade);
    if (_over) return;
    _doorFilm = null;
    _next = _next.difference({_door});
    notifyListeners();
    _sweep();
  }

  void _setDoor(JuryDoorStage stage) {
    if (_doorStage == stage || _over) return;
    _doorStage = stage;
    notifyListeners();
  }

  @override
  void prepare({List<JuryLine> lines = const [], Duration? piano}) {
    if (_over) return;
    _next = {
      for (final l in lines) l.clip,
      if (piano != null) _keysFor(piano).name,
      if (_doorStage != JuryDoorStage.open || _doorFilm != null) _door,
    };
    _next.forEach(_load);
    _sweep();
  }

  _KeysFilm _keysFor(Duration sound) =>
      sound.inMilliseconds <= _short.longest ? _short : _long;

  @override
  Future<bool>? say(JuryLine line) async {
    if (_over) return false;
    final juror = line.speaker;
    for (final other in Juror.values) {
      if (other != juror) _show(other, _listening(other)).ignore();
    }
    final reel = await _show(juror, line.clip);
    if (reel == null) {
      _without(juror, line.clip);
      return false;
    }
    await reel.film.ended;
    return true;
  }

  /// [juror]'s film [name] cannot be shown: they listen meanwhile, unless
  /// something else is wanted of them by now.
  void _without(Juror juror, String name) {
    if (_over || _seats[juror]!._wanted != name) return;
    _show(juror, _listening(juror)).ignore();
  }

  @override
  void hold() {
    if (_over) return;
    for (final seat in _seats.values) {
      final on = seat._on;
      if (_speaks(seat._wanted)) {
        // Words that are still loading must not start any more.
        seat
          .._turn += 1
          .._wanted = on?.name ?? '';
      }
      if (on != null && _speaks(on.name)) on.film.pause().ignore();
    }
  }

  // ---- At the piano ----

  _KeysFilm? _keys;
  Duration _sound = Duration.zero;
  bool _resting = false;
  Timer? _rising;

  @override
  Future<void>? toTheKeys(Duration length) async {
    if (_over) return;
    final keys = _keysFor(length);
    _rising?.cancel();
    _keys = keys;
    _sound = length;
    _resting = true;
    _show(Juror.greeter, _listening(Juror.greeter)).ignore();
    final reel = await _show(Juror.pianist, keys.name);
    if (reel == null) return _without(Juror.pianist, keys.name);
    bool playing() => !_over && identical(_seats[Juror.pianist]!._on, reel);
    _rest(reel, keys, playing).ignore();
    await _until(reel, Duration(milliseconds: keys.down), playing);
  }

  Future<void> _rest(
    _Reel reel,
    _KeysFilm keys,
    bool Function() playing,
  ) async {
    bool resting() => _resting && playing();
    await _until(reel, Duration(milliseconds: keys.rest), resting);
    if (resting()) await reel.film.pause();
  }

  void _rise() {
    _rising?.cancel();
    if (!_resting || _over) return;
    _resting = false;
    final on = _seats[Juror.pianist]!._on;
    if (on != null && on.name == _keys?.name) on.film.play().ignore();
  }

  @override
  void sounding() {
    if (_over || !_resting) return;
    _rising?.cancel();
    final left = _sound - _early;
    _rising = Timer(left.isNegative ? Duration.zero : left, _rise);
  }

  @override
  Future<void>? fromTheKeys() async {
    _rise();
    final keys = _keys, seat = _seats[Juror.pianist]!, on = seat._on;
    if (keys == null || on == null || on.name != keys.name) return;
    await _until(
      on,
      Duration(milliseconds: keys.up),
      () => !_over && identical(seat._on, on) && seat._wanted == keys.name,
    );
  }

  @override
  Future<void>? nod() => Future.wait([
    for (final MapEntry(key: juror, value: (late, calm)) in _nods.entries)
      _nod(juror, Duration(milliseconds: late), Duration(milliseconds: calm)),
  ]);

  Future<void> _nod(Juror juror, Duration late, Duration calm) async {
    final seat = _seats[juror]!, turn = seat._turn;
    if (late > Duration.zero) await Future<void>.delayed(late);
    if (_over || seat._turn != turn) return;
    final reel = await _show(juror, '${juror.code}-onay');
    if (reel == null) return;
    await _until(reel, calm, () => !_over && identical(seat._on, reel));
  }

  @override
  void listen() {
    if (_over) return;
    for (final j in Juror.values) {
      _show(j, _listening(j)).ignore();
    }
  }

  @override
  void hush() {
    if (_over) return;
    _rising?.cancel();
    _resting = false;
    _setDoor(
      _doorStage == JuryDoorStage.shut
          ? JuryDoorStage.shut
          : JuryDoorStage.open,
    );
    for (final s in _seats.values) {
      s._turn++;
      s._on?.film.pause().ignore();
      s._below?.film.pause().ignore();
    }
  }

  @override
  void end() {
    if (_over) return;
    _over = true;
    _rising?.cancel();
    for (final s in _seats.values) {
      s
        .._turn += 1
        .._on = null
        .._below = null;
    }
    _doorFilm = null;
    notifyListeners();
    _reels.values.forEach(_drop);
    _reels.clear();
  }

  @override
  void dispose() {
    end();
    super.dispose();
  }
}
