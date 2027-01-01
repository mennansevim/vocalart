import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../app/theme/resonia_theme.dart';
import '../../../app/ui/stage_tone.dart';
import '../../../domain/lang.dart';
import '../../domain/music.dart';
import '../../koro/range_ladder.dart';
import '../../ui/kit.dart';
import 'jury_ear.dart' show SungPitch;
import 'jury_result_view.dart' show juryPercent;
import 'jury_room.dart' show JuryPhoto, VoiceLight;
import 'jury_steps.dart' show juryRangeNotes;

/// What is sung at this moment, steady enough to read. For the eye only: the
/// answer is measured apart, from all of it.
///
/// How well it fits is [judgeRangeTake]'s closeness, so the picture and the
/// ladder follow one rule: the note is reached from [rangePassMark] on, and
/// another octave is not the note.
class RangeLive {
  RangeLive(this.target);
  final int target;

  /// The middle one of this many looks: a single misread one never shows,
  /// however long the next one takes to come.
  static const _looks = 3;

  /// A short break in the voice does not blank the picture.
  static const _hold = 0.3;

  /// Held for this long, the note can go: the turn only ends in silence.
  static const _enough = 1.0;
  final _last = <double>[];
  double _gone = 0, _heldFor = 0;

  /// Null while nothing with a clear pitch is sung.
  double? get hz => _hz;
  double? _hz;

  RangeJudgement? get judgement => _judgement;
  RangeJudgement? _judgement;

  /// 0–1; null when there is nothing to compare.
  double? get fit => switch (_judgement?.closeness) {
    final c? => c / 100,
    null => null,
  };
  bool get reached => _judgement?.match == RangeMatch.matched;
  bool get heldEnough => _heldFor >= _enough;

  /// The nearest note to what is sung, in its own octave.
  int? get note => _hz == null ? null : hzToMidi(_hz!).round();

  /// One new look at the pitch.
  void add(double? hz) {
    if (hz == null || !hz.isFinite || hz <= 0) return;
    _gone = 0;
    _last.add(hz);
    if (_last.length > _looks) _last.removeAt(0);
    if (_last.length < _looks) return;
    _hz = ([..._last]..sort())[_looks ~/ 2];
    _judgement = judgeRangeTake(_hz, target);
  }

  /// [dt] seconds went by.
  void pass(double dt) {
    if ((_gone += dt) >= _hold) return clear();
    _heldFor = reached ? _heldFor + dt : 0;
  }

  void clear() {
    _last.clear();
    _hz = null;
    _judgement = null;
    _heldFor = 0;
  }
}

/// The colours of the climb: navy and dark honey on one sheet of cream, the
/// same by day and by night (chosen 2027-01-01).
abstract final class _Ink {
  static final paper = StageTone.exam.light.soft;
  static final text = StageTone.exam.light.deep;
  static final reach = StageTone.exam.light.ink;

  /// Honey, dark enough to be seen on cream.
  static const line = Color(0xFFB87410);
}

/// One sheet of cream behind the climb, from edge to edge, in place of the
/// two sheets on the piano that would show through it. Under it the foot is
/// plain, as the two lie behind the words on a small phone.
class JuryClimbPaper extends StatelessWidget {
  const JuryClimbPaper({super.key, required this.foot, required this.strip});

  /// The heights of the words' foot and of the climb above it.
  final double foot, strip;

  static const _lead = 20.0, _below = 6.0;

  /// The top of the sheet on a screen of [size]: over both sheets in the
  /// picture, and no higher than the climb needs where the chin is near.
  static double topOn(
    Size size, {
    required double foot,
    required double strip,
  }) {
    final top = math.min(
      size.height - foot - strip,
      JuryPhoto.on(size, JuryPhoto.sheets),
    );
    final room = top - JuryPhoto.on(size, JuryPhoto.chin);
    return top - room.clamp(0.0, _lead);
  }

  @override
  Widget build(BuildContext context) {
    final night = SingerLight.of(StageTheme.of(context), dark: true).night;
    final top = topOn(MediaQuery.sizeOf(context), foot: foot, strip: strip);
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: foot + _lead,
          child: ColoredBox(color: night),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: top,
          bottom: foot - _below,
          child: DecoratedBox(
            key: const Key('jury_climb_paper'),
            decoration: BoxDecoration(
              color: _Ink.paper,
              borderRadius: BorderRadius.circular(_lead),
            ),
          ),
        ),
      ],
    );
  }
}

/// The climb through the vocal range in one thin line above the words: the
/// note being sung, a curve that lights up as far as the voice has reached,
/// with a light that glides to where the voice is, and how well it fits the
/// note that was asked. It is written on [JuryClimbPaper], so its ink is dark.
class JuryRangeClimb extends StatefulWidget {
  const JuryRangeClimb({
    super.key,
    required this.target,
    required this.reached,
    required this.open,
    required this.pitch,
    required this.level,
    required this.notation,
    this.side = 24,
  });
  final int target;
  final Set<int> reached;

  /// The microphone listens to a note.
  final bool open;
  final ValueListenable<SungPitch> pitch;

  /// dBFS.
  final ValueListenable<double> level;
  final NoteNotation notation;

  /// The page's own margin.
  final double side;

  static const height = 84.0, least = 68.0;

  @override
  State<JuryRangeClimb> createState() => _JuryRangeClimbState();
}

class _JuryRangeClimbState extends State<JuryRangeClimb>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier<int>(0);
  late var _live = RangeLive(widget.target);
  var _light = VoiceLight();
  Duration _last = Duration.zero;
  int _look = 0;
  bool _reduced = false;

  /// The curve's two ends on the screen, as places in the notes.
  late double _from, _to;

  /// Where the note that is asked stands, and the light of the voice.
  late double _aim, _at;

  /// How far it is lit, and how brightly.
  late double _low, _high;
  double _lit = 0, _glow = 0, _fit = 0, _held = 0;

  static const _fewest = 8;

  static double _placeOf(int midi) => juryRangeNotes.indexOf(midi).toDouble();

  /// The place of any pitch, between the white keys too.
  static double _placeOfPitch(double midi) {
    final notes = juryRangeNotes;
    if (midi <= notes.first) return 0;
    for (var i = 1; i < notes.length; i++) {
      if (midi <= notes[i]) {
        return i - 1 + (midi - notes[i - 1]) / (notes[i] - notes[i - 1]);
      }
    }
    return notes.length - 1;
  }

  /// One note more than what was reached on either side, never too few.
  (double, double) _view() {
    final places = [
      for (final n in {...widget.reached, widget.target}) _placeOf(n),
    ];
    var from = places.reduce(math.min) - 1, to = places.reduce(math.max) + 1;
    final last = juryRangeNotes.length - 1.0;
    while (to - from + 1 < _fewest) {
      to++;
      if (to - from + 1 < _fewest) from--;
    }
    if (from < 0) (from, to) = (0, to - from);
    if (to > last) (from, to) = (math.max(0, from - (to - last)), last);
    return (from, to);
  }

  /// The ends of what was reached; both at the target before the first note.
  (double, double) _reach() {
    if (widget.reached.isEmpty) return (_aim, _aim);
    return (
      _placeOf(widget.reached.reduce(math.min)),
      _placeOf(widget.reached.reduce(math.max)),
    );
  }

  @override
  void initState() {
    super.initState();
    final (from, to) = _view();
    _from = from;
    _to = to;
    _aim = _at = _placeOf(widget.target);
    final (low, high) = _reach();
    _low = low;
    _high = high;
    _lit = widget.reached.isEmpty ? 0 : 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = ResoniaMotion.reduced(context);
    _wake();
  }

  @override
  void didUpdateWidget(JuryRangeClimb old) {
    super.didUpdateWidget(old);
    if (old.target != widget.target) _live = RangeLive(widget.target);
    if (widget.open && !old.open) {
      _light = VoiceLight();
      _look = widget.pitch.value.look;
    }
    if (!widget.open) _live.clear();
    _wake();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = math.min(.1, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (widget.open) {
      _light.add(widget.level.value, dt);
      final sung = widget.pitch.value;
      if (sung.look != _look) {
        _look = sung.look;
        if (_light.heard) _live.add(sung.hz);
      }
      _live.pass(dt);
    }
    var moving = false;
    // The same glide at any frame rate.
    double glide(double from, double to, double speed) {
      final next = _reduced
          ? to
          : from + (to - from) * (1 - math.exp(-dt * speed));
      if ((next - to).abs() < .002) return to;
      moving = true;
      return next;
    }

    final (from, to) = _view();
    _from = glide(_from, from, 4);
    _to = glide(_to, to, 4);
    _aim = glide(_aim, _placeOf(widget.target), 7);
    final (low, high) = _reach();
    _low = glide(_low, low, 5);
    _high = glide(_high, high, 5);
    _lit = glide(_lit, widget.reached.isEmpty ? 0 : 1, 5);
    final hz = _live.hz;
    _glow = glide(_glow, hz == null ? 0 : 1, 7);
    _fit = glide(_fit, _live.fit ?? 0, 9);
    _held = glide(_held, _live.reached ? 1 : 0, 6);
    if (hz != null) {
      final place = _placeOfPitch(hzToMidi(hz));
      // A light that was out comes on where the voice is.
      _at = _glow < .15 ? place : glide(_at, place, 10);
    }
    _frame.value++;
    if (!moving && !widget.open) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  String _name(int midi) => PitchClass.midiName(midi, widget.notation);

  /// What to do about it, in as few words as can be read while singing.
  String _advice() {
    final target = _name(widget.target);
    final j = _live.judgement;
    if (j == null) return tr('Hedef $target', 'Aim for $target');
    return switch (j.match) {
      // Nobody is asked to hold on: the jury answers once it is quiet.
      RangeMatch.matched =>
        _live.heldEnough
            ? tr('Tamam, bırakabilirsin', 'Good, you can let go')
            : tr('Tam bu ses', 'That is the note'),
      RangeMatch.octaveOff =>
        j.octave < 0
            ? tr('Hedef $target, ince oktavda', 'Aim for $target, an octave up')
            : tr(
                'Hedef $target, kalın oktavda',
                'Aim for $target, an octave down',
              ),
      _ when j.cents!.abs() > 150 =>
        j.cents! < 0
            ? tr('Hedef $target, daha ince', 'Aim for $target, higher')
            : tr('Hedef $target, daha kalın', 'Aim for $target, lower'),
      _ =>
        j.cents! < 0
            ? tr('Biraz daha ince', 'A little higher')
            : tr('Biraz daha kalın', 'A little lower'),
    };
  }

  /// The notes reached so far, from the lowest to the highest.
  String _soFar() {
    if (widget.reached.isEmpty) return '';
    final low = widget.reached.reduce(math.min);
    final high = widget.reached.reduce(math.max);
    return low == high ? _name(low) : '${_name(low)} – ${_name(high)}';
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.reached.length;
    final target = _name(widget.target);
    final big = TT.h2.copyWith(color: _Ink.text, height: 1.1);
    final small = TT.small.copyWith(
      color: _Ink.text.withValues(alpha: .88),
      height: 1.2,
    );
    final fade = ResoniaMotion.of(context, const Duration(milliseconds: 180));
    // It is read at a glance and has one place: large type grows a little.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Semantics(
        container: true,
        label: tr(
          'Sıradaki nota $target. Şu ana kadar $count nota tuttun.',
          'The next note is $target. $count notes reached so far.',
        ),
        excludeSemantics: true,
        child: RepaintBoundary(
          child: Padding(
            padding: EdgeInsets.fromLTRB(widget.side, 0, widget.side, 5),
            child: AnimatedBuilder(
              animation: _frame,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 66,
                          child: AnimatedSwitcher(
                            duration: fade,
                            layoutBuilder: (now, before) => Stack(
                              alignment: Alignment.centerLeft,
                              children: [...before, ?now],
                            ),
                            child: FittedBox(
                              key: ValueKey(_live.note ?? -widget.target),
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _name(_live.note ?? widget.target),
                                key: const Key('jury_live_note'),
                                maxLines: 1,
                                style: _live.note == null
                                    ? big.copyWith(
                                        color: _Ink.text.withValues(alpha: .62),
                                      )
                                    : big,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: CustomPaint(
                            key: const Key('jury_climb_line'),
                            size: Size.infinite,
                            painter: _LinePainter(this),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox.square(
                          dimension: 50,
                          child: CustomPaint(
                            painter: _RingPainter(this),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _live.fit == null ? '–' : juryPercent(_fit),
                                  key: const Key('jury_live_fit'),
                                  maxLines: 1,
                                  style: TT.h3.copyWith(
                                    color: _Ink.text,
                                    fontSize: 14,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _advice(),
                          key: const Key('jury_live_advice'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: small,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _soFar(),
                        key: const Key('jury_live_reach'),
                        style: small.copyWith(color: _Ink.reach),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How well it fits, with a mark where the note counts as reached.
class _RingPainter extends CustomPainter {
  _RingPainter(this.climb) : super(repaint: climb._frame);
  final _JuryRangeClimbState climb;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 4.0, top = -math.pi / 2;
    final middle = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - width / 2 - 1;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width;
    if (climb._held > .01) {
      canvas.drawCircle(
        middle,
        radius,
        Paint()
          ..color = _Ink.line.withValues(alpha: .14 * climb._held)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.drawCircle(
      middle,
      radius,
      pen..color = _Ink.text.withValues(alpha: .2),
    );
    if (climb._fit > .005) {
      canvas.drawArc(
        Rect.fromCircle(center: middle, radius: radius),
        top,
        2 * math.pi * climb._fit,
        false,
        pen..color = _Ink.line,
      );
    }
    const mark = top + 2 * math.pi * rangePassMark / 100;
    canvas.drawCircle(
      middle + Offset(math.cos(mark), math.sin(mark)) * radius,
      1.6,
      Paint()..color = _Ink.text,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => false;
}

/// The notes on one soft rising curve.
class _LinePainter extends CustomPainter {
  _LinePainter(this.climb) : super(repaint: climb._frame);
  final _JuryRangeClimbState climb;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final from = climb._from, to = climb._to;
    // Room for the light at both ends.
    const edge = 12.0;
    final width = size.width - 2 * edge, height = size.height - 2 * edge;
    Offset on(double place) {
      final t = ((place - from) / (to - from)).clamp(0.0, 1.0);
      return Offset(
        edge + width * t,
        edge + height * (1 - t * t * (3 - 2 * t)),
      );
    }

    Path curve(double a, double b) {
      final path = Path()..moveTo(on(a).dx, on(a).dy);
      const pieces = 40;
      for (var i = 1; i <= pieces; i++) {
        final p = on(a + (b - a) * i / pieces);
        path.lineTo(p.dx, p.dy);
      }
      return path;
    }

    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      curve(from, to),
      pen
        ..strokeWidth = 2
        ..color = _Ink.text.withValues(alpha: .2),
    );
    if (climb._lit > .01) {
      canvas.drawPath(
        curve(climb._low, climb._high),
        pen
          ..strokeWidth = 4
          ..color = _Ink.line.withValues(alpha: climb._lit),
      );
    }
    // The note that is asked: an open ring the light goes into.
    final aim = on(climb._aim);
    canvas
      ..drawCircle(aim, 7, Paint()..color = _Ink.paper)
      ..drawCircle(
        aim,
        7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Color.lerp(_Ink.text, _Ink.line, climb._held)!,
      );
    if (climb._glow > .02) {
      final at = on(climb._at);
      canvas
        ..drawCircle(
          at,
          9 + 3 * climb._held,
          Paint()
            ..color = _Ink.line.withValues(alpha: .3 * climb._glow)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        )
        ..drawCircle(
          at,
          4.5,
          Paint()..color = _Ink.text.withValues(alpha: climb._glow),
        );
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => false;
}
