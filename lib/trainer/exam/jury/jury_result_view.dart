import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/ui/stage_tone.dart';
import '../../../domain/lang.dart';
import '../../domain/music.dart' show NoteNotation, PitchClass;
import '../../koro/range_ladder.dart';
import '../../ui/kit.dart';
import '../../ui/round_streak.dart' show ratioPercent;
import 'jury_marks.dart';
import 'jury_measure.dart';

String juryPercent(double ratio) =>
    tr('%${ratioPercent(ratio)}', '${ratioPercent(ratio)}%');

/// Under an octave the fraction says little.
String juryWidth(RangeBounds bounds) => bounds.semitones < 12
    ? tr('${bounds.semitones} yarım ses', '${bounds.semitones} semitones')
    : tr(
        '${bounds.octaves.toStringAsFixed(1).replaceAll('.', ',')} oktav',
        '${bounds.octaves.toStringAsFixed(1)} octaves',
      );

/// Large text drops the second one under the first.
Widget jurySpread(List<Widget> two) => SizedBox(
  width: double.infinity,
  child: Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 10,
    children: two,
  ),
);

/// The white card of the report.
class JuryCard extends StatelessWidget {
  const JuryCard({super.key, required this.children, this.soft = false});
  final List<Widget> children;

  /// In the exam's soft colour instead of white.
  final bool soft;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: soft ? StageTheme.of(context).soft : TC.card,
      borderRadius: BorderRadius.circular(22),
    ),
    // The app's fonts have no ♭ and ♯. Without a name iOS takes them from a
    // Japanese font, as wide as two letters: "La ♭ –La".
    child: DefaultTextStyle.merge(
      style: const TextStyle(fontFamilyFallback: ['Helvetica Neue']),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );
}

// ---- What was measured, drawn ----

/// Shapes tell the marks apart, colours only repeat it.
class _MarkInk {
  _MarkInk(BuildContext context)
    : colors = StageTheme.of(context),
      dark = TC.isDark;
  final StageColors colors;
  final bool dark;

  Color get right => dark ? colors.lift : colors.field;
  Color get wrong => colors.ink;
  Color get quiet => TC.muted;

  Paint line(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  void cross(Canvas canvas, Offset at, double r) {
    final paint = line(wrong, 3);
    canvas
      ..drawLine(at + Offset(-r, -r), at + Offset(r, r), paint)
      ..drawLine(at + Offset(r, -r), at + Offset(-r, r), paint);
  }
}

/// Every column is a note that was asked for: a dot inside the band of ±50
/// cents is right, a cross outside it is not, a triangle points to the
/// octave it came from, a dashed line was not heard.
class DeviationChart extends StatelessWidget {
  const DeviationChart({
    super.key,
    required this.asked,
    required this.tallies,
    required this.notation,
  });
  final List<double> asked;
  final List<JuryTally> tallies;
  final NoteNotation notation;

  String _name(int i) => PitchClass.name(asked[i].round() % 12, notation);

  static String _signed(double off) {
    final n = off.round();
    return n == 0 ? '0' : '${n < 0 ? '−' : '+'}${n.abs()}';
  }

  String _said(JuryTally t) {
    final name = _name(t.asked!);
    return switch (t.hit) {
      JuryHit.missed => tr('$name duyulmadı', '$name not heard'),
      JuryHit.octave => tr('$name başka oktavda', '$name in another octave'),
      JuryHit.right => tr(
        '$name doğru, ${_signed(t.off)} sent',
        '$name right, ${_signed(t.off)} cents',
      ),
      _ => tr(
        '$name yanlış, ${_signed(t.off)} sent',
        '$name wrong, ${_signed(t.off)} cents',
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (tallies.isEmpty) return const SizedBox.shrink();
    // The names stand in narrow columns; all of it is read out in words.
    final scaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: asked.length > 5 ? 1.1 : 1.4);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Semantics(
        label: [
          for (final t in tallies)
            if (t.asked != null) _said(t),
        ].join('; '),
        child: CustomPaint(
          size: Size(
            double.infinity,
            _DeviationPainter.band + scaler.scale(38),
          ),
          painter: _DeviationPainter(this, _MarkInk(context), scaler),
        ),
      ),
    );
  }
}

class _DeviationPainter extends CustomPainter {
  _DeviationPainter(this.chart, this.ink, this.scaler);
  final DeviationChart chart;
  final _MarkInk ink;
  final TextScaler scaler;
  static const band = 48.0;
  static const _half = 13.0;

  void _write(Canvas c, String words, double x, double y, TextStyle style) {
    final text = TextPainter(
      text: TextSpan(text: words, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    text.paint(c, Offset(x - text.width / 2, y));
    text.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    const middle = band / 2;
    final column = size.width / chart.asked.length;
    canvas
      ..drawRRect(
        RRect.fromLTRBR(
          0,
          middle - _half,
          size.width,
          middle + _half,
          const Radius.circular(8),
        ),
        Paint()..color = ink.colors.soft,
      )
      ..drawLine(
        const Offset(0, middle),
        Offset(size.width, middle),
        Paint()
          ..color = ink.colors.rail
          ..strokeWidth = 1.5,
      );
    final name = TT.small.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      color: TC.ink,
    );
    final number = TT.small.copyWith(fontSize: 12);
    for (final t in chart.tallies) {
      final i = t.asked;
      if (i == null) continue;
      final x = column * (i + 0.5);
      _write(canvas, chart._name(i), x, band + 2, name);
      switch (t.hit) {
        case JuryHit.missed:
          for (final dx in const [-7.0, 0.0, 7.0]) {
            canvas.drawCircle(
              Offset(x + dx, middle),
              1.8,
              Paint()..color = ink.quiet,
            );
          }
        case JuryHit.octave:
          final down = t.off < 0 ? 1.0 : -1.0;
          final y = t.off < 0 ? band - 4 : 4.0;
          canvas.drawPath(
            Path()
              ..moveTo(x, y)
              ..relativeLineTo(-6, -10 * down)
              ..relativeLineTo(12, 0)
              ..close(),
            Paint()..color = ink.wrong,
          );
        case _:
          final y = middle - (t.off / 50).clamp(-1.4, 1.4) * _half;
          t.hit == JuryHit.right
              ? canvas.drawCircle(Offset(x, y), 5.5, Paint()..color = ink.right)
              : ink.cross(canvas, Offset(x, y), 5);
          if (t.off.abs() < 1000) {
            _write(
              canvas,
              DeviationChart._signed(t.off),
              x,
              band + 2 + scaler.scale(17),
              number,
            );
          }
      }
    }
  }

  @override
  bool shouldRepaint(_DeviationPainter old) =>
      old.chart != chart || old.scaler != scaler || old.ink.dark != ink.dark;
}

/// What the marks of a [DeviationChart] mean: only the ones that are in it.
class DeviationLegend extends StatelessWidget {
  const DeviationLegend(this.tallies, {super.key});
  final List<JuryTally> tallies;

  @override
  Widget build(BuildContext context) {
    final there = {
      for (final t in tallies)
        if (t.asked != null) t.hit,
    };
    final ink = _MarkInk(context);
    return ExcludeSemantics(
      child: Wrap(
        spacing: 14,
        runSpacing: 2,
        children: [
          for (final (hit, name) in [
            (JuryHit.right, tr('Doğru', 'Right')),
            (JuryHit.wrong, tr('Yanlış', 'Wrong')),
            (JuryHit.octave, tr('Başka oktav', 'Another octave')),
            (JuryHit.missed, tr('Duyulmadı', 'Not heard')),
          ])
            if (there.contains(hit))
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomPaint(
                    size: const Size.square(16),
                    painter: _MarkPainter(hit, ink),
                  ),
                  const SizedBox(width: 4),
                  Flexible(child: Text(name, style: TT.small)),
                ],
              ),
        ],
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.hit, this.ink);
  final JuryHit hit;
  final _MarkInk ink;

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero);
    switch (hit) {
      case JuryHit.right:
        canvas.drawCircle(at, 5, Paint()..color = ink.right);
      case JuryHit.octave:
        canvas.drawPath(
          Path()
            ..moveTo(at.dx, at.dy + 5)
            ..relativeLineTo(-6, -10)
            ..relativeLineTo(12, 0)
            ..close(),
          Paint()..color = ink.wrong,
        );
      case JuryHit.missed:
        for (final dx in const [-5.0, 0.0, 5.0]) {
          canvas.drawCircle(
            at + Offset(dx, 0),
            1.6,
            Paint()..color = ink.quiet,
          );
        }
      case _:
        ink.cross(canvas, at, 4.5);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.hit != hit || old.ink.dark != ink.dark;
}

/// The piano's beats above, the claps below, at the piano's tempo.
class BeatChart extends StatelessWidget {
  const BeatChart(this.mark, {super.key});
  final JuryMark mark;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Semantics(
      label: tr(
        '${mark.right}/${mark.expected} vuruş yerinde, ${mark.extra} fazla',
        '${mark.right} of ${mark.expected} beats in place, ${mark.extra} extra',
      ),
      child: CustomPaint(
        size: const Size(double.infinity, 42),
        painter: _BeatPainter(mark, _MarkInk(context)),
      ),
    ),
  );
}

class _BeatPainter extends CustomPainter {
  _BeatPainter(this.mark, this.ink);
  final JuryMark mark;
  final _MarkInk ink;

  @override
  void paint(Canvas canvas, Size size) {
    final all = [0.0, ...mark.asked, ...mark.given];
    final from = all.reduce(math.min), to = all.reduce(math.max);
    double x(double t) =>
        10 + (size.width - 20) * (t - from) / math.max(1, to - from);
    canvas.drawLine(
      const Offset(0, 21),
      Offset(size.width, 21),
      Paint()
        ..color = ink.colors.rail
        ..strokeWidth = 1.5,
    );
    final missed = {
      for (final t in mark.tallies)
        if (t.hit == JuryHit.missed) t.asked,
    };
    final extra = {
      for (final t in mark.tallies)
        if (t.hit == JuryHit.extra) t.given,
    };
    for (final (i, t) in mark.asked.indexed) {
      if (missed.contains(i)) {
        for (final y in const [5.0, 11.0, 17.0]) {
          canvas.drawCircle(Offset(x(t), y), 1.6, Paint()..color = ink.quiet);
        }
      } else {
        canvas.drawLine(Offset(x(t), 4), Offset(x(t), 17), ink.line(TC.ink, 3));
      }
    }
    for (final (j, t) in mark.given.indexed) {
      extra.contains(j)
          ? ink.cross(canvas, Offset(x(t), 32), 4)
          : canvas.drawCircle(Offset(x(t), 32), 5, Paint()..color = ink.right);
    }
  }

  @override
  bool shouldRepaint(_BeatPainter old) =>
      old.mark != mark || old.ink.dark != ink.dark;
}
