import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../app/theme/resonia_theme.dart';
import '../../../app/ui/jelly.dart' show JellyInk;
import '../../../app/ui/stage_tone.dart';
import '../../../domain/lang.dart';
import 'jury_lines.dart';
import 'jury_player.dart';

/// How the picture moves from two jurors to one and back.
const juryZoom = Duration(milliseconds: 500);
const juryZoomCurve = Cubic(0.3, 0, 0.1, 1);

const _photo = 'assets/jury';

/// The exam room. Whoever speaks or plays fills it; on the learner's turn
/// both jurors look at them side by side. Without films their photos stay.
class JuryRoom extends StatelessWidget {
  const JuryRoom({super.key, this.player, this.focus});
  final JuryPlayer? player;

  /// Null: both, side by side.
  final Juror? focus;

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr(
      'Jüriden iki kişi karşında oturuyor',
      'Two members of the jury sit in front of you',
    ),
    child: ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) => TweenAnimationBuilder<double>(
          tween: Tween(
            end: switch (focus) {
              null => 0.5,
              Juror.greeter => 1.0,
              Juror.pianist => 0.0,
            },
          ),
          duration: ResoniaMotion.of(context, juryZoom),
          curve: juryZoomCurve,
          builder: (context, share, _) => Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: box.maxWidth * share,
                child: _Seat(Juror.greeter, player),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: box.maxWidth * (1 - share),
                child: _Seat(Juror.pianist, player),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// One juror: the photo, the film before, and the film that fades in over it.
class _Seat extends StatelessWidget {
  const _Seat(this.juror, this.player);
  final Juror juror;
  final JuryPlayer? player;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: RepaintBoundary(
      child: ListenableBuilder(
        listenable: player ?? const _Still(),
        builder: (context, _) {
          final seat = player?.seat(juror);
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                '$_photo/${juror.code}.jpg',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
              for (final film in [?seat?.below, ?seat?.on])
                _FadeIn(
                  key: ObjectKey(film),
                  onShown: () => player?.shown(juror),
                  child: film.view(),
                ),
            ],
          );
        },
      ),
    ),
  );
}

/// Never changes: the photos need no player.
class _Still implements Listenable {
  const _Still();
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}

class _FadeIn extends StatefulWidget {
  const _FadeIn({super.key, required this.child, required this.onShown});
  final Widget child;
  final VoidCallback onShown;

  @override
  State<_FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<_FadeIn> with SingleTickerProviderStateMixin {
  late final _fade =
      AnimationController(vsync: this, duration: ResoniaMotion.quick)
        ..addStatusListener((status) {
          if (status.isCompleted) widget.onShown();
        })
        ..forward();

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _fade, child: widget.child);
}

/// The door of the exam room, over everything else. It opens, the learner
/// walks towards it, and it fades into the room.
class JuryDoor extends StatelessWidget {
  const JuryDoor({super.key, this.player});
  final JuryPlayer? player;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ListenableBuilder(
      listenable: player ?? const _Still(),
      builder: (context, _) {
        final stage = player?.door ?? JuryDoorStage.shut;
        final film = player?.doorFilm;
        return AnimatedOpacity(
          opacity: stage == JuryDoorStage.open ? 0 : 1,
          duration: ResoniaMotion.of(context, JuryPlayer.doorFade),
          curve: Curves.easeIn,
          child: AnimatedScale(
            scale: stage.index >= JuryDoorStage.near.index ? 1.75 : 1,
            alignment: const Alignment(0, -0.16),
            duration: ResoniaMotion.of(context, const Duration(seconds: 2)),
            curve: const Cubic(0.4, 0, 0.6, 1),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  '$_photo/kapi.jpg',
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
                ?film?.view(),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Whether something clearly louder than this room reaches the microphone.
/// The same rule as [soundHeard], for the eye: it says nothing about the
/// answer.
class VoiceLight {
  static const _above = 10.0, _quietest = -62.0;
  double _floor = -60, _time = 0, _last = -1;

  /// 0–1, and whether it is a sound at all.
  double strength = 0;
  bool heard = false;

  void add(double db, double dt) {
    _time += dt;
    if (db > -100) {
      _floor = math.min(
        -42,
        db < _floor
            ? _floor + (db - _floor) * math.min(1, dt * 6)
            : _floor + dt * 0.8,
      );
    }
    if (db > _floor + _above && db > _quietest) _last = _time;
    heard = _last >= 0 && _time - _last < 0.3;
    strength = ((db - math.max(_floor, _quietest) - 6) / 30).clamp(0.0, 1.0);
  }
}

/// The light under the jury while the microphone is open: thin dots at rest,
/// a wave from the middle outwards as soon as a voice or a clap arrives.
class JuryWave extends StatefulWidget {
  const JuryWave({
    super.key,
    required this.open,
    required this.level,
    this.onHeard,
  });
  final bool open;

  /// dBFS.
  final ValueListenable<double> level;
  final ValueChanged<bool>? onHeard;

  @override
  State<JuryWave> createState() => _JuryWaveState();
}

class _JuryWaveState extends State<JuryWave>
    with SingleTickerProviderStateMixin {
  static const _memory = 48;
  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier<int>(0);
  var _light = VoiceLight();
  Duration _last = Duration.zero;
  double _time = 0, _swell = 0, _glow = 0, _owed = 0;
  final _past = List<double>.filled(_memory, 0, growable: true);
  bool _heard = false, _reduced = false;

  void _tick(Duration now) {
    final dt = math.min(0.1, (now - _last).inMicroseconds / 1e6);
    _last = now;
    _time += dt;
    _light.add(widget.level.value, dt);
    final heard = widget.open && _light.heard;
    final goal = heard ? math.max(0.18, _light.strength) : 0.0;
    _swell += (goal - _swell) * math.min(1, dt * (goal > _swell ? 24 : 7));
    _glow += ((heard ? 1 : 0) - _glow) * math.min(1, dt * 9);
    for (_owed += dt * 60; _owed >= 1; _owed--) {
      _past
        ..insert(0, _swell)
        ..removeLast();
    }
    if (heard != _heard) {
      _heard = heard;
      widget.onHeard?.call(heard);
    }
    _frame.value++;
  }

  void _sync() {
    _reduced = ResoniaMotion.reduced(context);
    if (widget.open == _ticker.isActive) return;
    if (widget.open) {
      _light = VoiceLight();
      _last = Duration.zero;
      _ticker.start();
      return;
    }
    _ticker.stop();
    _swell = _glow = _owed = 0;
    _past.fillRange(0, _memory, 0);
    _heard = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(JuryWave old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _WavePainter(
          this,
          widget.open,
          SingerLight.of(StageTheme.of(context), dark: true),
        ),
      ),
    ),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.wave, this.open, this.light) : super(repaint: wave._frame);
  final _JuryWaveState wave;
  final bool open;
  final SingerLight light;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || !open) return;
    final width = size.width, middle = size.height / 2;
    // The tallest swing stays inside, whatever the height.
    final scale = math.min(1.0, size.height / 96);
    if (wave._glow > 0.02) {
      final radius = width * 0.46;
      canvas
        ..save()
        ..translate(width / 2, middle)
        ..scale(1, size.height / 2 / radius)
        ..drawCircle(
          Offset.zero,
          radius,
          Paint()
            ..shader =
                RadialGradient(
                  colors: [
                    light.glow.withValues(
                      alpha: 0.34 * wave._glow * (0.45 + wave._swell),
                    ),
                    light.glow.withValues(alpha: 0),
                  ],
                ).createShader(
                  Rect.fromCircle(center: Offset.zero, radius: radius),
                ),
        )
        ..restore();
    }
    final columns = (width / 8).round();
    // Without motion the level still shows, in three steps.
    final steady = (wave._swell * 3).round() / 3;
    for (var i = 0; i < columns; i++) {
      final u = (i + 0.5) / columns, out = (u - 0.5).abs() * 2;
      final arch = math.cos(out * math.pi / 2);
      final past = (out * 34).round().clamp(0, _JuryWaveState._memory - 1);
      final h = (wave._reduced ? steady : wave._past[past]) * arch;
      final phase = wave._reduced ? 0.0 : wave._time * 5;
      for (var row = -2; row <= 2; row++) {
        final y =
            middle +
            scale *
                (row * (2.5 + 13 * h) +
                    math.sin(out * 9 - phase + row * 0.55) * 13 * h);
        final weight = 1 - row.abs() * 0.16;
        final alpha = math.min(
          1.0,
          (row == 0 ? 0.42 : 0.1) * arch + h * 1.5 * weight,
        );
        JellyInk.disc(
          canvas,
          u * width,
          y,
          1.25 + 2.1 * h * weight,
          light.dot.withValues(alpha: alpha),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.open != open || old.light != light;
}
