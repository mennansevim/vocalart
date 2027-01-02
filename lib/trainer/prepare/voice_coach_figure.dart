import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app/theme/resonia_theme.dart';
import '../../domain/lang.dart';
import '../ui/audio_reactive_orb.dart' show emaStep;
import '../ui/kit.dart';
import '../../app/ui/stage_tone.dart';

/// How many buttons the Vocalization voice coach has. Number 1 is the one
/// farthest from the lips: the maker's video closes them from there.
const voiceCoachButtonCount = 4;

/// The open exits breath can take through the mouth with [closed] buttons
/// pressed, as button numbers; empty when all four are closed and only the
/// nose is left.
List<int> openButtons(int closed) => [
  for (var n = closed + 1; n <= voiceCoachButtonCount; n++) n,
];

/// How many buttons are closed in breathing cycle [cycle] (from 0) of
/// [cycles]: all open first, then one more at a time up to [most], the
/// steps spread evenly over the guide.
int closedButtonsAt(int cycle, int cycles, int most) {
  if (cycles <= 0) return 0;
  return (cycle.clamp(0, cycles - 1) * (most + 1) ~/ cycles).clamp(0, most);
}

// The device from the side, measured on photographs of a real one: every
// number is a share of its length, lips at 0, the cord's loop at 1.
const _deviceHalf = 0.063;
const _pinWidth = 0.058;

/// How far a button stands out: above while open, below once pressed. Each
/// one is a pin that goes right through the body.
const _pinOut = 0.034;
double _buttonX(int number) => const [0.76, 0.645, 0.525, 0.405][number - 1];

Path _deviceShape(double l) {
  final h = _deviceHalf * l;
  return Path()
    ..moveTo(0.004 * l, -0.012 * l)
    ..cubicTo(0.03 * l, -0.036 * l, 0.07 * l, -h, 0.11 * l, -h)
    ..lineTo(0.83 * l, -h)
    ..cubicTo(0.9 * l, -h, 0.95 * l, -0.036 * l, 0.994 * l, -0.014 * l)
    ..quadraticBezierTo(1.004 * l, 0, 0.994 * l, 0.014 * l)
    ..cubicTo(0.95 * l, 0.036 * l, 0.9 * l, h, 0.83 * l, h)
    ..lineTo(0.11 * l, h)
    ..cubicTo(0.07 * l, h, 0.03 * l, 0.036 * l, 0.004 * l, 0.012 * l)
    ..quadraticBezierTo(-0.006 * l, 0, 0.004 * l, -0.012 * l)
    ..close();
}

/// Draws the device [length] long with its tip at [lips]. [press] is how far
/// each button is down (0 open, 1 closed), number 1 first. [cutaway] opens
/// the body, so the channel and the pins inside show.
void _paintDevice(
  Canvas canvas,
  Offset lips, {
  required double length,
  required List<double> press,
  required Color closedColor,
  Color? edge,
  bool cutaway = false,
}) {
  final l = length;
  final h = _deviceHalf * l;
  final shape = _deviceShape(l);
  final bounds = Rect.fromLTRB(0, -h, l, h);
  canvas
    ..save()
    ..translate(lips.dx, lips.dy);

  void pins() {
    for (var n = 1; n <= voiceCoachButtonCount; n++) {
      final down = press[n - 1];
      final x = _buttonX(n) * l;
      final shift = ui.lerpDouble(-_pinOut, _pinOut, down)! * l;
      final pin = Rect.fromLTRB(
        x - _pinWidth / 2 * l,
        // Level with the body on the side it does not stand out of.
        -h + math.min(shift, 0),
        x + _pinWidth / 2 * l,
        h + math.max(shift, 0),
      );
      final light = Color.lerp(const Color(0xFF6A737F), closedColor, down)!;
      final dark = Color.lerp(
        const Color(0xFF2C3138),
        Color.lerp(closedColor, Colors.black, 0.25),
        down,
      )!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(pin, Radius.circular(0.011 * l)),
        Paint()
          ..shader = ui.Gradient.linear(
            pin.topLeft,
            pin.topRight,
            [dark, light, dark],
            const [0, 0.38, 1],
          ),
      );
      // A raised pin leaves the channel free, a pressed one shuts it: a
      // sketch of the idea, the inside of a real one was not seen.
      if (cutaway && down < 1) {
        canvas.drawRect(
          Rect.fromLTRB(pin.left, -0.032 * l, pin.right, 0.032 * l),
          Paint()..color = const Color(0xFF20242A).withValues(alpha: 1 - down),
        );
      }
    }
  }

  if (!cutaway) pins();
  // Matt black plastic with the light along its upper side.
  canvas.drawPath(
    shape,
    Paint()
      ..shader = ui.Gradient.linear(
        bounds.topCenter,
        bounds.bottomCenter,
        const [
          Color(0xFF32373F),
          Color(0xFF535B66),
          Color(0xFF2A2E35),
          Color(0xFF14161A),
        ],
        const [0, 0.26, 0.62, 1],
      ),
  );
  if (edge != null) {
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = edge,
    );
  }
  if (cutaway) {
    final channel = RRect.fromRectAndRadius(
      Rect.fromLTRB(0.03 * l, -0.032 * l, 0.83 * l, 0.032 * l),
      Radius.circular(0.032 * l),
    );
    canvas.drawRRect(
      channel,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, -0.032 * l),
          Offset(0, 0.032 * l),
          const [Color(0xFF101216), Color(0xFF3A424D)],
        ),
    );
    pins();
  }
  canvas.restore();
}

/// A closed button's number sits in a lit disc.
void _paintNumbers(
  Canvas canvas,
  Offset lips, {
  required double length,
  required List<double> press,
  required Color closedColor,
  required Color numberColor,
}) {
  for (var n = 1; n <= voiceCoachButtonCount; n++) {
    final down = press[n - 1];
    final center =
        lips +
        Offset(
          _buttonX(n) * length,
          (_deviceHalf + _pinOut) * length + _numberRadius + 4,
        );
    canvas.drawCircle(
      center,
      _numberRadius,
      Paint()..color = closedColor.withValues(alpha: closedColor.a * down),
    );
    final label = TextPainter(
      text: TextSpan(
        text: '$n',
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: Color.lerp(numberColor, TC.contrastOn(closedColor), down),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label
      ..paint(canvas, center - Offset(label.width / 2, label.height / 2))
      ..dispose();
  }
}

const _numberRadius = 11.0;

/// The device alone, its buttons going down as [closed] grows: the small
/// reminder inside the breathing guide.
class VoiceCoachStrip extends StatelessWidget {
  const VoiceCoachStrip({super.key, required this.closed, this.width = 226});
  final int closed;
  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: closed.toDouble()),
      duration: ResoniaMotion.of(context, ResoniaMotion.slow),
      curve: ResoniaMotion.curve,
      builder: (context, value, _) => CustomPaint(
        size: Size(
          width,
          width * 2 * (_deviceHalf + _pinOut) + 2 * _numberRadius + 6,
        ),
        painter: _StripPainter(
          closed: value,
          closedColor: TC.amber,
          numberColor: TC.ink,
          edge: TC.isDark ? TC.muted : null,
        ),
      ),
    ),
  );
}

/// The device as a small sign, thicker than it is so it reads at icon size.
class VoiceCoachGlyph extends StatelessWidget {
  const VoiceCoachGlyph({super.key, required this.color, this.size = 26});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GlyphPainter(color));
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn flat on a 26 grid, then held at a slant.
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-math.pi / 5)
      ..scale(size.width / 26);
    final fill = Paint()..color = color;
    final body = Path()
      ..moveTo(-13, -2.5)
      ..lineTo(8, -2.5)
      ..quadraticBezierTo(13.5, -2, 13.5, 1)
      ..quadraticBezierTo(13.5, 4, 8, 4.5)
      ..lineTo(-13, 4.5)
      // The crescent the lips rest in.
      ..quadraticBezierTo(-9.5, 1, -13, -2.5)
      ..close();
    final loop = Path()
      ..addOval(Rect.fromCircle(center: const Offset(10, 1), radius: 1.5));
    canvas.drawPath(Path.combine(PathOperation.difference, body, loop), fill);
    for (final x in const [-5.5, -1.5, 2.5, 6.5]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 1.25, -6, 2.5, 4),
          const Radius.circular(0.8),
        ),
        fill,
      );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.color != color;
}

/// Picks how many buttons are closed, on keys that work like the device's:
/// closing number 3 pushes 1, 2 and 3 in, and they stay in.
class VoiceCoachKeys extends StatelessWidget {
  const VoiceCoachKeys({
    super.key,
    required this.closed,
    required this.onChanged,
    this.withNone = true,
  });
  final int closed;
  final ValueChanged<int> onChanged;

  /// Offers 0 too: all buttons open.
  final bool withNone;

  /// How far a key goes in.
  static const _travel = 5.0;

  Widget _cell(BuildContext context, int n) {
    final pressed = n > 0 && n <= closed;
    final duration = ResoniaMotion.of(context, ResoniaMotion.quick);
    final number = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '$n',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 16,
          color: n == 0
              ? TC.ink
              : pressed
              ? TC.contrastOn(TC.amber)
              : Colors.white,
        ),
      ),
    );
    return Expanded(
      child: Semantics(
        button: true,
        selected: n == closed,
        label: n == 0
            ? tr('Düğmelerin hepsi açık', 'All buttons open')
            : n == 1
            ? tr('1. düğmeyi kapat', 'Close button 1')
            : tr('İlk $n düğmeyi kapat', 'Close the first $n buttons'),
        excludeSemantics: true,
        onTap: () => onChanged(n),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            tapHaptic(context);
            onChanged(n);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: SizedBox(
              height: 48 + _travel,
              child: n == 0
                  ? AnimatedContainer(
                      duration: duration,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: closed == 0
                            ? StageTheme.maybeOf(context)?.soft ??
                                  TC.primarySoft
                            : TC.card,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: number,
                    )
                  : Stack(
                      children: [
                        // The side of the key, hidden once it is in.
                        Positioned.fill(
                          top: _travel,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xFF14161A),
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        AnimatedPositioned(
                          duration: duration,
                          curve: ResoniaMotion.curve,
                          left: 0,
                          right: 0,
                          top: pressed ? _travel : 0,
                          height: 48,
                          child: AnimatedContainer(
                            duration: duration,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: pressed
                                  ? TC.amber
                                  : const Color(0xFF4A525D),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: number,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
    decoration: BoxDecoration(
      color: TC.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: TC.line, width: 1.5),
    ),
    child: Row(
      children: [
        for (var n = withNone ? 0 : 1; n <= voiceCoachButtonCount; n++)
          _cell(context, n),
      ],
    ),
  );
}

class _StripPainter extends CustomPainter {
  const _StripPainter({
    required this.closed,
    required this.closedColor,
    required this.numberColor,
    required this.edge,
  });
  final double closed;
  final Color closedColor, numberColor;
  final Color? edge;

  @override
  void paint(Canvas canvas, Size size) {
    final length = size.width - 2;
    final lips = Offset(1, (_deviceHalf + _pinOut) * length + 1);
    final press = [
      for (var n = 1; n <= voiceCoachButtonCount; n++)
        (closed - n + 1).clamp(0.0, 1.0),
    ];
    _paintDevice(
      canvas,
      lips,
      length: length,
      press: press,
      closedColor: closedColor,
      edge: edge,
    );
    _paintNumbers(
      canvas,
      lips,
      length: length,
      press: press,
      closedColor: closedColor,
      numberColor: numberColor,
    );
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old.closed != closed ||
      old.closedColor != closedColor ||
      old.numberColor != numberColor ||
      old.edge != edge;
}

/// A singer from the side with the device at their lips, and under them the
/// device cut open: air comes in through the nose, and goes out through the
/// buttons that are still open, or through the nose when all four are closed.
///
/// A picture of the idea, drawn to a clock: nothing is measured. With
/// reduced motion, or while [playing] is false, the air stands still on its
/// way out.
class VoiceCoachScene extends StatefulWidget {
  const VoiceCoachScene({
    super.key,
    required this.closed,
    this.playing = true,
    this.onBreath,
  });
  final int closed;
  final bool playing;

  /// After each whole breath, in and out.
  final VoidCallback? onBreath;

  /// One breath of the picture, and the part of it that goes in.
  static const breathSeconds = 6.0;
  static const inhaleSeconds = 2.0;

  @override
  State<VoiceCoachScene> createState() => _VoiceCoachSceneState();
}

class _VoiceCoachSceneState extends State<VoiceCoachScene>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  late final _model = _SceneModel()
    ..setPress([for (var n = 1; n <= voiceCoachButtonCount; n++) _target(n)]);
  Duration? _last;
  bool _reduced = false;

  double _target(int number) => number <= widget.closed ? 1 : 0;

  /// Where the air stands while nothing moves: halfway out.
  static const _still =
      (VoiceCoachScene.inhaleSeconds + VoiceCoachScene.breathSeconds) / 2;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = ResoniaMotion.reduced(context);
    _sync();
  }

  @override
  void didUpdateWidget(VoiceCoachScene old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.playing && !_reduced) {
      if (!_ticker.isActive) {
        _last = null;
        _ticker.start();
      }
      return;
    }
    _ticker.stop();
    _model
      ..t = _still
      ..setPress([for (var n = 1; n <= voiceCoachButtonCount; n++) _target(n)]);
  }

  void _tick(Duration now) {
    final dt = _last == null
        ? 0.0
        : ((now - _last!).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = now;
    var t = _model.t + dt;
    final turned = t >= VoiceCoachScene.breathSeconds;
    if (turned) t -= VoiceCoachScene.breathSeconds;
    _model
      ..t = t
      ..setPress([
        for (var n = 1; n <= voiceCoachButtonCount; n++)
          emaStep(
            _model.press[n - 1],
            _target(n),
            dt,
            attack: 0.12,
            release: 0.12,
          ),
      ]);
    if (turned) widget.onBreath?.call();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = StageTone.direction.of(dark: TC.isDark);
    return RepaintBoundary(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: _FacePainter.width / _FacePainter.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/voice_coach/singer.webp',
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                ),
                CustomPaint(
                  painter: _FacePainter(
                    model: _model,
                    closed: widget.closed,
                    channel: colors.deep,
                    closedColor: TC.amber,
                  ),
                ),
                // Under the device, clear of the face.
                Positioned(
                  right: 16,
                  bottom: 14,
                  width: 132,
                  child: ExcludeSemantics(
                    child: ListenableBuilder(
                      listenable: _model,
                      builder: (context, _) => Text(
                        _model.breathingIn
                            ? tr('Burnundan al', 'In through your nose')
                            : widget.closed == voiceCoachButtonCount
                            ? tr('Burnundan gider', 'Out through your nose')
                            : tr('“U” diye üfle', 'Blow on “oo”'),
                        key: const Key('voice_coach_phase'),
                        textAlign: TextAlign.right,
                        style: TT.title.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ColoredBox(
            color: colors.deep,
            child: SizedBox(
              height: 120,
              child: CustomPaint(
                painter: _CutawayPainter(
                  model: _model,
                  closed: widget.closed,
                  closedColor: TC.amber,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SceneModel extends ChangeNotifier {
  double t = 0;
  List<double> press = const [0, 0, 0, 0];
  void setPress(List<double> value) {
    press = value;
    notifyListeners();
  }

  bool get breathingIn => t < VoiceCoachScene.inhaleSeconds;

  /// How much air shows: it fades in and out at each turn of the breath.
  double get strength {
    final into = breathingIn
        ? t / VoiceCoachScene.inhaleSeconds
        : (t - VoiceCoachScene.inhaleSeconds) /
              (VoiceCoachScene.breathSeconds - VoiceCoachScene.inhaleSeconds);
    return math.min(1.0, math.min(into, 1 - into) * 7);
  }
}

ui.PathMetric _measure(Path p) => p.computeMetrics().single;

/// Air as short streaks along [ways], [speed] and [trail] in the units of the
/// paths. Streaks are spaced along the longest way, so they never bunch up;
/// one with a shorter way out is gone for the rest of it.
void _paintAir(
  Canvas canvas,
  List<ui.PathMetric> ways, {
  required double t,
  required double strength,
  required double speed,
  required double spacing,
  required double trail,
  required double thickness,
  bool backwards = false,
}) {
  if (ways.isEmpty || strength <= 0) return;
  final longest = ways.fold(0.0, (l, w) => math.max(l, w.length));
  // A whole round of streaks, so none jumps when its turn comes again.
  final count = math.max(1, (longest / spacing).ceil()) * ways.length;
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final mist = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, thickness * 1.4);
  const parts = 5;
  for (var i = 0; i < count; i++) {
    final way = ways[i % ways.length];
    final head = (i / count * longest + t * speed) % longest;
    final from = math.max(0.0, head - trail);
    final to = math.min(head, way.length);
    if (to - from < thickness) continue;
    final sway = math.sin(i * 2.4) * thickness * 1.3;
    final points = [
      for (var k = 0; k <= parts; k++)
        () {
          final s = from + (to - from) * k / parts;
          final at = way.getTangentForOffset(backwards ? way.length - s : s)!;
          return at.position + Offset(-at.vector.dy, at.vector.dx) * sway;
        }(),
    ];
    final streak = Path()..addPolygon(points, false);
    final middle = (from + to) / 2;
    final ends = math.min(
      1.0,
      math.min(middle, way.length - middle) / (trail * 1.2),
    );
    final alpha = strength * ends;
    canvas
      ..drawPath(
        streak,
        mist
          ..strokeWidth = thickness * 3.4
          ..color = Colors.white.withValues(alpha: alpha * 0.2),
      )
      ..drawPath(
        streak,
        line
          ..strokeWidth = thickness
          ..shader = ui.Gradient.linear(points.first, points.last, [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: alpha),
          ]),
      );
  }
}

/// Over the singer's picture, in its pixels: the way of the air, the device
/// at its real size and the air.
class _FacePainter extends CustomPainter {
  _FacePainter({
    required this.model,
    required this.closed,
    required this.channel,
    required this.closedColor,
  }) : super(repaint: model);
  final _SceneModel model;
  final int closed;
  final Color channel, closedColor;

  /// The picture's own size.
  static const width = 710.0;
  static const height = 530.0;

  /// The device's tip, between the lips; its length against the face is that
  /// of a real one.
  static const _tip = Offset(320, 302);
  static const _length = 275.0;

  /// Windpipe to the fork behind the tongue.
  static Path _windpipe() => Path()
    ..moveTo(52, height)
    ..cubicTo(60, 480, 84, 430, 92, 375);

  static Path _toMouth() => _windpipe()
    ..cubicTo(98, 321, 150, 299, 210, 299)
    ..cubicTo(250, 299, 285, 302, _tip.dx, _tip.dy);

  static Path _toNose() => _windpipe()
    ..cubicTo(98, 295, 110, 205, 190, 193)
    ..cubicTo(250, 185, 305, 197, 334, 221);

  static final _noseChannel = _toNose();
  static final _mouthChannel = _toMouth();

  /// Out of button [number]: along the device, then up.
  static final _mouthWays = [
    for (var n = 1; n <= voiceCoachButtonCount; n++)
      _measure(
        _toMouth()
          ..lineTo(_tip.dx + _buttonX(n) * _length - 12, _tip.dy)
          ..relativeQuadraticBezierTo(12, 0, 12, -14)
          ..relativeCubicTo(0, -50, 26, -70, 20, -150),
      ),
  ];
  static final _noseWay = _measure(
    _toNose()..cubicTo(356, 245, 420, 236, 510, 196),
  );
  static final _inWay = _measure(
    _toNose()..cubicTo(356, 241, 410, 205, 470, 125),
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / width, size.height / height)
      ..clipRect(const Rect.fromLTWH(0, 0, width, height));

    final exits = openButtons(closed);
    final nose = model.breathingIn || exits.isEmpty;
    // As if seen through the skin: the way the air takes now is dark, the
    // other one only hinted at.
    void way(Path path, double alpha) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 30
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
          ..color = channel.withValues(alpha: alpha),
      );
    }

    canvas.saveLayer(null, Paint());
    way(nose ? _mouthChannel : _noseChannel, 0.16);
    way(nose ? _noseChannel : _mouthChannel, 0.72);
    canvas.restore();

    _paintDevice(
      canvas,
      _tip,
      length: _length,
      press: model.press,
      closedColor: closedColor,
    );
    _paintAir(
      canvas,
      model.breathingIn
          ? [_inWay]
          : exits.isEmpty
          ? [_noseWay]
          : [for (final n in exits) _mouthWays[n - 1]],
      t: model.t,
      strength: model.strength,
      speed: model.breathingIn ? 380 : 300,
      spacing: nose ? 38 : 92,
      trail: 42,
      thickness: 5.5,
      backwards: model.breathingIn,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.closed != closed ||
      old.channel != channel ||
      old.closedColor != closedColor;
}

/// The device large and cut open: what each button does to the air.
class _CutawayPainter extends CustomPainter {
  _CutawayPainter({
    required this.model,
    required this.closed,
    required this.closedColor,
  }) : super(repaint: model);
  final _SceneModel model;
  final int closed;
  final Color closedColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Room for the cord's end on the right and the breath on the left; on a
    // tablet the strip stays as tall, so the device stops growing.
    final length = math.min(size.width - 44, 340.0);
    final lips = Offset((size.width - length) / 2, 58);
    _paintDevice(
      canvas,
      lips,
      length: length,
      press: model.press,
      closedColor: closedColor,
      cutaway: true,
    );
    _paintNumbers(
      canvas,
      lips,
      length: length,
      press: model.press,
      closedColor: closedColor,
      numberColor: Colors.white,
    );
    if (model.breathingIn) return;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    _paintAir(
      canvas,
      [
        for (final n in openButtons(closed))
          _measure(
            Path()
              ..moveTo(0, lips.dy)
              ..lineTo(lips.dx + (_buttonX(n) - 0.07) * length, lips.dy)
              // Up just before the pin, which stands in the way.
              ..relativeQuadraticBezierTo(
                0.028 * length,
                0,
                0.028 * length,
                -0.05 * length,
              )
              ..relativeCubicTo(0, -22, 10, -24, 8, -50),
          ),
      ],
      t: model.t,
      strength: model.strength,
      speed: 130,
      spacing: 38,
      trail: 20,
      thickness: 3,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CutawayPainter old) =>
      old.closed != closed || old.closedColor != closedColor;
}
