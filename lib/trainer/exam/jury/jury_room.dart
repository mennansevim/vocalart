import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../app/theme/resonia_theme.dart';
import '../../../app/ui/jelly.dart' show JellyInk;
import '../../../app/ui/stage_tone.dart';
import '../../../domain/lang.dart';
import '../../ui/audio_reactive_orb.dart' show emaStep, orbAmplitude;
import '../../ui/kit.dart';
import 'jury_lines.dart';

/// What a juror is seen doing. The two silent ones are loops; a spoken
/// line has a clip of its own.
enum JurorPose {
  speaking(''),
  listening('dinliyor'),
  writing('yaziyor');

  const JurorPose(this._clip);
  final String _clip;

  /// The name of the clip that belongs here, as in the approved clip list
  /// (`A-dinliyor`, `P01-tek-ses`).
  String clipOf(Juror juror, JuryLine? line) =>
      this == speaking && line != null ? line.clip : '${juror.code}-$_clip';
}

/// The exam room: both jurors side by side, facing the learner all the time.
///
/// They are stand-ins, drawn without faces so nobody takes them for the
/// final picture. The user makes the real clips; each place is keyed by the
/// clip's name (`jury_clip_A-dinliyor`), which is where a video goes later.
class JuryRoom extends StatefulWidget {
  const JuryRoom({
    super.key,
    this.line,
    this.greeter = JurorPose.listening,
    this.pianist = JurorPose.listening,
    this.moving = true,
  });

  /// What the speaking juror says.
  final JuryLine? line;
  final JurorPose greeter, pianist;

  /// False while the exam is paused.
  final bool moving;

  @override
  State<JuryRoom> createState() => _JuryRoomState();
}

class _JuryRoomState extends State<JuryRoom>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _seconds = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((t) => _seconds.value = t.inMicroseconds / 1e6);
  }

  void _sync() {
    final moves = widget.moving && !ResoniaMotion.reduced(context);
    if (moves == _ticker.isActive) return;
    moves ? _ticker.start() : _ticker.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(JuryRoom old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stage = StageTheme.of(context);
    Widget seat(Juror juror, JurorPose pose) => Expanded(
      child: CustomPaint(
        key: Key('jury_clip_${pose.clipOf(juror, widget.line)}'),
        painter: _JurorPainter(juror, pose, stage, _seconds),
        size: Size.infinite,
      ),
    );
    return Semantics(
      label: tr(
        'Jüriden iki kişi karşında oturuyor',
        'Two members of the jury sit in front of you',
      ),
      child: ExcludeSemantics(
        child: ClipRect(
          child: RepaintBoundary(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                seat(Juror.greeter, widget.greeter),
                seat(Juror.pianist, widget.pianist),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A few flat tones of the stage's own colour. A dark stage (the dark theme,
/// the learner's turn) is lightened less, or its wall would turn grey.
class _Ink {
  factory _Ink(StageColors s) {
    final light = math.pow(HSLColor.fromColor(s.lift).lightness / 0.66, 2);
    Color pale(Color c, double t) =>
        Color.lerp(c, Colors.white, (t * light).clamp(0, 1))!;
    Color dim(Color c, double t) => Color.lerp(c, Colors.black, t)!;
    return _Ink._(
      wall: pale(s.lift, 0.42),
      skin: pale(s.lift, 0.12),
      hair: dim(s.deep, 0.34),
      coat: dim(s.deep, 0.16),
      knit: Color.lerp(s.field, s.lift, 0.18)!,
      wood: dim(s.deep, 0.24),
      piano: dim(s.deep, 0.56),
      edge: Color.lerp(s.deep, s.lift, 0.3)!,
      paper: pale(s.lift, 0.86),
    );
  }
  const _Ink._({
    required this.wall,
    required this.skin,
    required this.hair,
    required this.coat,
    required this.knit,
    required this.wood,
    required this.piano,
    required this.edge,
    required this.paper,
  });
  final Color wall, skin, hair, coat, knit, wood, piano, edge, paper;
}

/// One juror, from the waist up behind a table or a piano. Drawn on a square
/// of 200 that stands on the bottom edge.
class _JurorPainter extends CustomPainter {
  _JurorPainter(this.juror, this.pose, this.stage, this.seconds)
    : super(repaint: seconds);
  final Juror juror;
  final JurorPose pose;
  final StageColors stage;
  final ValueListenable<double> seconds;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final ink = _Ink(stage), t = seconds.value;
    canvas.drawRect(Offset.zero & size, JellyInk.fill(ink.wall));
    final unit = math.min(size.width / 118, size.height / 182);
    canvas
      ..save()
      ..translate(size.width / 2, size.height)
      ..scale(unit)
      ..translate(0, -200);
    // How far the wall shows on each side, in the drawing's own units.
    final side = size.width / 2 / unit;
    final breath = math.sin(t * 1.37) * 0.9;
    canvas
      ..save()
      ..translate(0, breath);
    juror == Juror.greeter ? _greeter(canvas, ink) : _pianist(canvas, ink);
    _head(canvas, ink, t);
    canvas.restore();
    juror == Juror.greeter
        ? _table(canvas, ink, side, t)
        : _piano(canvas, ink, side);
    canvas.restore();
  }

  void _shoulders(Canvas c, Color color) => c.drawPath(
    Path()
      ..moveTo(-52, 172)
      ..cubicTo(-52, 118, -34, 108, -12, 100)
      ..lineTo(12, 100)
      ..cubicTo(34, 108, 52, 118, 52, 172)
      ..close(),
    JellyInk.fill(color),
  );

  void _greeter(Canvas c, _Ink ink) {
    _shoulders(c, ink.coat);
    c.drawPath(
      Path()
        ..moveTo(-12, 100)
        ..lineTo(0, 132)
        ..lineTo(12, 100)
        ..close(),
      JellyInk.fill(ink.paper),
    );
  }

  void _pianist(Canvas c, _Ink ink) {
    _shoulders(c, ink.knit);
    c.drawPath(
      Path()
        ..moveTo(-12, 100)
        ..lineTo(0, 113)
        ..lineTo(12, 100)
        ..close(),
      JellyInk.fill(ink.paper),
    );
  }

  void _head(Canvas c, _Ink ink, double t) {
    final down = pose == JurorPose.writing;
    c
      ..drawRRect(
        RRect.fromLTRBR(-9, 78, 9, 106, const Radius.circular(8)),
        JellyInk.fill(Color.lerp(ink.skin, ink.hair, 0.2)!),
      )
      ..save()
      ..translate(0, down ? 5 : 0);
    if (pose == JurorPose.speaking) {
      c
        ..translate(0, 90)
        ..rotate(math.sin(t * 4.2) * 0.018)
        ..translate(0, -90 + math.sin(t * 5.1) * 0.9);
    }
    final greeter = juror == Juror.greeter;
    if (greeter) {
      // A bob: hair down to the jaw on both sides.
      c.drawRRect(
        RRect.fromLTRBAndCorners(
          -29,
          28,
          29,
          90,
          topLeft: const Radius.circular(29),
          topRight: const Radius.circular(29),
          bottomLeft: const Radius.circular(10),
          bottomRight: const Radius.circular(10),
        ),
        JellyInk.fill(ink.hair),
      );
    }
    c.drawOval(
      Rect.fromLTRB(-20, down ? 40 : 38, 20, 92),
      JellyInk.fill(ink.skin),
    );
    if (greeter) {
      c.drawPath(
        Path()
          ..moveTo(-21, 62)
          ..cubicTo(-20, 36, 20, 34, 21, 62)
          ..cubicTo(12, 58, 6, 52, 3, 46)
          ..cubicTo(-3, 54, -12, 60, -21, 62)
          ..close(),
        JellyInk.fill(ink.hair),
      );
      final glasses = JellyInk.line(ink.hair, 2);
      final y = down ? 70.0 : 66.0;
      c
        ..drawCircle(Offset(-9, y), 6.5, glasses)
        ..drawCircle(Offset(9, y), 6.5, glasses)
        ..drawLine(Offset(-2.5, y), Offset(2.5, y), glasses);
    } else {
      c
        // Short hair, then a beard.
        ..drawPath(
          Path()
            ..moveTo(-22, 60)
            ..cubicTo(-26, 26, 26, 26, 22, 60)
            ..cubicTo(18, 48, 12, 46, 0, 47)
            ..cubicTo(-12, 46, -18, 48, -22, 60)
            ..close(),
          JellyInk.fill(ink.hair),
        )
        ..drawPath(
          Path()
            ..moveTo(-20, 70)
            ..cubicTo(-19, 88, -10, 94, 0, 94)
            ..cubicTo(10, 94, 19, 88, 20, 70)
            ..cubicTo(14, 80, 8, 80, 0, 80)
            ..cubicTo(-8, 80, -14, 80, -20, 70)
            ..close(),
          JellyInk.fill(ink.hair),
        );
    }
    c.restore();
  }

  void _table(Canvas c, _Ink ink, double side, double t) {
    c
      ..drawRect(Rect.fromLTRB(-side, 164, side, 200), JellyInk.fill(ink.wood))
      ..drawRect(Rect.fromLTRB(-side, 160, side, 166), JellyInk.fill(ink.edge))
      ..drawPath(
        Path()
          ..moveTo(-24, 160)
          ..lineTo(16, 160)
          ..lineTo(20, 165)
          ..lineTo(-30, 165)
          ..close(),
        JellyInk.fill(ink.paper),
      );
    // The writing hand, resting beside the paper otherwise.
    final writes = pose == JurorPose.writing;
    final x = writes ? 4 + math.sin(t * 7) * 3 : 30.0;
    c
      ..drawLine(
        Offset(46, 158),
        Offset(x + 6, 159),
        JellyInk.line(ink.coat, 13),
      )
      ..drawCircle(Offset(x, 159), 6, JellyInk.fill(ink.skin));
    if (writes) {
      c.drawLine(
        Offset(x - 5, 163),
        Offset(x + 3, 146),
        JellyInk.line(ink.piano, 2.4),
      );
    }
  }

  /// The hands stay behind the music stand: the piano is only heard.
  void _piano(Canvas c, _Ink ink, double side) {
    c
      ..drawPath(
        Path()
          ..moveTo(-34, 128)
          ..lineTo(34, 128)
          ..lineTo(39, 158)
          ..lineTo(-39, 158)
          ..close(),
        JellyInk.fill(ink.hair),
      )
      ..drawRect(
        const Rect.fromLTRB(-29, 132, -1.5, 154),
        JellyInk.fill(ink.paper),
      )
      ..drawRect(
        const Rect.fromLTRB(1.5, 132, 29, 154),
        JellyInk.fill(ink.paper),
      )
      ..drawRect(Rect.fromLTRB(-side, 162, side, 200), JellyInk.fill(ink.piano))
      ..drawRect(Rect.fromLTRB(-side, 156, side, 163), JellyInk.fill(ink.edge));
  }

  @override
  bool shouldRepaint(_JurorPainter old) =>
      old.pose != pose || old.stage != stage || old.juror != juror;
}

/// The closed door of the exam room.
class JuryDoor extends StatelessWidget {
  const JuryDoor({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      painter: _DoorPainter(StageTheme.of(context)),
      size: Size.infinite,
    ),
  );
}

class _DoorPainter extends CustomPainter {
  _DoorPainter(this.stage);
  final StageColors stage;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final ink = _Ink(stage);
    final floor = size.height - 26;
    canvas
      ..drawRect(Offset.zero & size, JellyInk.fill(ink.wall))
      ..drawRect(
        Rect.fromLTRB(0, floor, size.width, size.height),
        JellyInk.fill(ink.edge),
      );
    final height = math.min(floor - 12, size.width * 0.9), width = height * 0.5;
    final door = Rect.fromLTWH(
      (size.width - width) / 2,
      floor - height,
      width,
      height,
    );
    final u = width / 100;
    canvas
      ..drawRect(
        Rect.fromLTRB(
          door.left - 6 * u,
          door.top - 6 * u,
          door.right + 6 * u,
          floor,
        ),
        JellyInk.fill(ink.wood),
      )
      ..drawRect(door, JellyInk.fill(ink.knit))
      ..drawRect(
        Rect.fromLTWH(
          door.left + 14 * u,
          door.top + 14 * u,
          72 * u,
          height * 0.4,
        ),
        JellyInk.fill(ink.wall),
      )
      ..drawRect(
        Rect.fromLTWH(
          door.left + 14 * u,
          door.top + height * 0.58,
          72 * u,
          height * 0.34,
        ),
        JellyInk.fill(ink.coat),
      )
      ..drawCircle(
        Offset(door.right - 9 * u, door.top + height * 0.53),
        4 * u,
        JellyInk.fill(ink.paper),
      );
  }

  @override
  bool shouldRepaint(_DoorPainter old) => old.stage != stage;
}

/// The row of dots under the room. Lit means that the microphone is open;
/// its swell is the input level. It says nothing about the answer.
class MicBand extends StatefulWidget {
  const MicBand({super.key, required this.open, required this.level});
  final bool open;

  /// dBFS.
  final ValueListenable<double> level;

  @override
  State<MicBand> createState() => _MicBandState();
}

class _MicBandState extends State<MicBand> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _frame = ValueNotifier<int>(0);
  Duration _last = Duration.zero;
  double _time = 0, _amp = 0;
  bool _reduced = false;

  double get _heard => widget.open ? orbAmplitude(widget.level.value) : 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    widget.level.addListener(_onLevel);
  }

  void _tick(Duration now) {
    final dt = math.min(0.25, (now - _last).inMicroseconds / 1e6);
    _last = now;
    _time += dt;
    _amp = emaStep(_amp, _heard, dt, attack: 0.08, release: 0.2);
    _frame.value++;
  }

  /// Without motion the level still shows, in three steps.
  void _onLevel() {
    final step = (_heard * 3).round() / 3;
    if (!_reduced || step == _amp) return;
    _amp = step;
    _frame.value++;
  }

  void _sync() {
    _reduced = ResoniaMotion.reduced(context);
    final moves = widget.open && !_reduced;
    if (!widget.open) _amp = 0;
    if (moves == _ticker.isActive) return;
    _last = Duration.zero;
    moves ? _ticker.start() : _ticker.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(MicBand old) {
    super.didUpdateWidget(old);
    if (old.level != widget.level) {
      old.level.removeListener(_onLevel);
      widget.level.addListener(_onLevel);
    }
    _sync();
  }

  @override
  void dispose() {
    widget.level.removeListener(_onLevel);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 44,
      child: CustomPaint(
        size: Size.infinite,
        painter: _BandPainter(
          this,
          widget.open,
          SingerLight.of(StageTheme.of(context), dark: TC.isDark),
        ),
      ),
    ),
  );
}

class _BandPainter extends CustomPainter {
  _BandPainter(this.s, this.open, this.light) : super(repaint: s._frame);
  final _MicBandState s;
  final bool open;
  final SingerLight light;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const columns = 28;
    final amp = s._amp, mid = size.height / 2;
    for (var i = 0; i < columns; i++) {
      final u = (i + 0.5) / columns, arch = math.sin(u * math.pi);
      final rows = open ? 2 : 0;
      for (var row = -rows; row <= rows; row++) {
        final wave = math.sin(u * 9 + s._time * 2.4 + row * 0.5) * 6 * amp;
        JellyInk.disc(
          canvas,
          u * size.width,
          mid + row * (4 + 4 * amp) + wave * arch,
          1.3 + 1.4 * amp * arch,
          light.dot.withValues(
            alpha: open
                ? (0.35 + 0.65 * amp) * arch * (1 - row.abs() * 0.24)
                : 0.22,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BandPainter old) =>
      old.open != open || old.light != light;
}
