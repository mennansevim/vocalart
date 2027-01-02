import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

/// Timing of one launch scene, in seconds.
class LaunchCut {
  const LaunchCut._({
    required this.settle,
    required this.zoom,
    required this.opens,
    required this.ends,
  });

  /// The day's first launch, with the whole piano phrase.
  static const long = LaunchCut._(
    settle: 4.04,
    zoom: 1.05,
    opens: 4.2,
    ends: 4.8,
  );

  /// Later launches: only the opening notes.
  static const short = LaunchCut._(
    settle: 1.45,
    zoom: 1.03,
    opens: 1.4,
    ends: 1.9,
  );

  /// When the sun and the camera come to rest, how close the camera starts,
  /// and when the app begins to show and is through.
  final double settle, zoom, opens, ends;
}

/// The scene's shader, baked images and film. The first pictures are decoded
/// at launch, the rest of the film one by one while it plays.
class LaunchArt {
  LaunchArt._(this.shader, this._images, this._film);

  final ui.FragmentShader shader;
  final List<ui.Image> _images;

  /// The wall with the swaying leaf shadows. An animated picture, not a
  /// video: a video player would change the app's audio session, and the
  /// greeting would no longer follow the silent switch.
  final ui.Codec _film;
  static const _filmRate = 12;

  /// The film's picture on screen and the one after it; the shader blends
  /// from one to the other.
  late ui.Image _now, _next;
  int _index = 0;
  double _wanted = 0;
  bool _decoding = false, _broken = false, _disposed = false;

  static const _names = ['surface', 'normals', 'material'];

  /// Null when the scene cannot be drawn here; the app then simply opens.
  static Future<LaunchArt?> load() async {
    try {
      final program = ui.FragmentProgram.fromAsset('shaders/launch_light.frag');
      final film = _open('leaves');
      final images = await Future.wait([
        for (final name in _names) _still(name),
      ]);
      final art = LaunchArt._(
        (await program).fragmentShader(),
        images,
        await film,
      );
      art._now = (await art._film.getNextFrame()).image;
      art._next = (await art._film.getNextFrame()).image;
      for (final (i, image) in images.indexed) {
        art.shader.setImageSampler(i, image, filterQuality: FilterQuality.low);
      }
      art._bindFilm();
      return art;
    } catch (_) {
      return null;
    }
  }

  static Future<ui.Codec> _open(String name) async =>
      ui.instantiateImageCodecFromBuffer(
        await rootBundle.loadBuffer('assets/launch/$name.webp'),
      );

  static Future<ui.Image> _still(String name) async {
    final codec = await _open(name);
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return image;
  }

  void _bindFilm() {
    for (final (i, image) in [_now, _next].indexed) {
      shader.setImageSampler(
        _names.length + i,
        image,
        filterQuality: FilterQuality.low,
      );
    }
  }

  /// How far the film is from its picture on screen to the next, 0..1. A
  /// film that decodes too slowly rests on its last picture.
  double get blend => (_wanted - _index).clamp(0.0, 1.0);

  /// Moves the film on to [seconds]. The scene never waits for it.
  void playTo(double seconds) {
    _wanted = seconds * _filmRate;
    _decode();
  }

  Future<void> _decode() async {
    if (_decoding || _broken || _disposed) return;
    _decoding = true;
    try {
      while (!_disposed &&
          _wanted >= _index + 1 &&
          _index + 2 < _film.frameCount) {
        final image = (await _film.getNextFrame()).image;
        if (_disposed) {
          image.dispose();
          break;
        }
        final old = _now;
        _now = _next;
        _next = image;
        _index++;
        _bindFilm();
        old.dispose();
      }
    } catch (_) {
      _broken = true; // Rests on its last picture.
    }
    _decoding = false;
    if (_disposed) _film.dispose();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    shader.dispose();
    for (final image in [..._images, _now, _next]) {
      image.dispose();
    }
    // A picture on its way closes the film when it lands.
    if (!_decoding) _film.dispose();
  }
}

/// Covers the app at launch, then lets it through (ACILIS-02). Plain launch
/// colour until [art] and [cut] are given. [onDone] fires once, when nothing
/// is left to draw; a tap calls [onSkip] and fades at once.
class LaunchScene extends StatefulWidget {
  const LaunchScene({
    super.key,
    this.art,
    this.cut,
    this.still = false,
    required this.onDone,
    this.onSkip,
  });

  final LaunchArt? art;
  final LaunchCut? cut;

  /// Reduced motion: one resting picture, then a plain fade.
  final bool still;
  final VoidCallback onDone;
  final VoidCallback? onSkip;

  @override
  State<LaunchScene> createState() => _LaunchSceneState();
}

class _LaunchSceneState extends State<LaunchScene>
    with SingleTickerProviderStateMixin {
  static const _stillFor = .9, _fade = .22;

  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);
  double? _fadeFrom;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _start();
  }

  @override
  void didUpdateWidget(LaunchScene old) {
    super.didUpdateWidget(old);
    _start();
  }

  void _start() {
    if (widget.art != null && widget.cut != null && !_ticker.isActive) {
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final t = elapsed.inMicroseconds / 1e6;
    if (widget.still && t >= _stillFor) _fadeFrom ??= t;
    if (!widget.still) widget.art!.playTo(t);
    _time.value = t;
    final from = _fadeFrom;
    if (from != null ? t >= from + _fade : t >= widget.cut!.ends) _finish();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _ticker.stop();
    // A tick runs before build; the owner may drop this widget right away.
    widget.onDone();
  }

  void _skip() {
    if (!_ticker.isActive || _fadeFrom != null) return;
    _fadeFrom = _time.value;
    widget.onSkip?.call();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final art = widget.art, cut = widget.cut;
    // The app below is already there for a screen reader.
    return ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: art == null || cut == null
            ? ColoredBox(color: TC.canvas, child: const SizedBox.expand())
            : CustomPaint(
                size: Size.infinite,
                painter: _ScenePainter(
                  art: art,
                  cut: cut,
                  still: widget.still,
                  time: _time,
                  fade: () => switch (_fadeFrom) {
                    null => 1,
                    final from => 1 - _part(_time.value, from, from + _fade),
                  },
                ),
              ),
      ),
    );
  }
}

double _part(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);
double _ease(double x) => x * x * (3 - 2 * x);
double _slow(double x) => x * x * x * (x * (6 * x - 15) + 10);
double _mix(double a, double b, double x) => a + (b - a) * x;

class _ScenePainter extends CustomPainter {
  _ScenePainter({
    required this.art,
    required this.cut,
    required this.still,
    required this.time,
    required this.fade,
  }) : super(repaint: time);

  final LaunchArt art;
  final LaunchCut cut;
  final bool still;
  final ValueNotifier<double> time;
  final double Function() fade;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final now = time.value;
    final t = still ? cut.opens : now;
    final sun = _slow(_part(t, 0, cut.settle));
    final plain = TC.canvas;
    final values = <double>[
      size.width, size.height, t, //
      _mix(-2.85, -2.2, sun), _mix(.34, .94, sun), //
      _mix(cut.zoom, 1, sun),
      art.blend,
      // Out of the native launch screen's colour, without a jump.
      _ease(_part(now, 0, .35)),
      still ? 0 : _ease(_part(t, cut.opens, cut.ends)),
      plain.r, plain.g, plain.b,
    ];
    for (final (i, value) in values.indexed) {
      art.shader.setFloat(i, value);
    }
    final opacity = fade();
    final rect = Offset.zero & size;
    if (opacity < 1) {
      canvas.saveLayer(rect, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
    }
    canvas.drawRect(rect, Paint()..shader = art.shader);
    if (opacity < 1) canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.art != art || old.cut != cut || old.still != still;
}
