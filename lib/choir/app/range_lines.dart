import 'package:flutter/material.dart';

import '../../app/ui/part_tone.dart';
import '../../trainer/ui/kit.dart';
import 'choir_text.dart';
import 'identity_text.dart';

/// Every range on one scale, so a glance down a list compares them: Do2–Do6
/// with a hairline at each Do between.
const rangeAxisLow = 36, rangeAxisHigh = 84;

/// Notes as bars on the shared scale. [band] is the usual notes of a part,
/// [faint] and [solid] the notes reached. One hue: what a bar means is told
/// by its weight and the legend.
class RangeLine extends StatelessWidget {
  const RangeLine({
    super.key,
    this.band,
    this.faint,
    this.solid,
    this.label,
    this.height = 22,
    this.colors,
  });

  /// The colours of the part the notes belong to; null keeps the app's own.
  final PartColors? colors;
  final (int, int)? band, faint, solid;
  final String? label;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    excludeSemantics: true,
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _RangePainter(
          band: band,
          faint: faint,
          solid: solid,
          grid: TC.line,
          bandColor: colors?.soft ?? TC.primarySoft,
          faintColor: (colors?.fill ?? TC.primary).withValues(alpha: 0.38),
          solidColor: colors?.fill ?? TC.primary,
        ),
      ),
    ),
  );
}

class _RangePainter extends CustomPainter {
  const _RangePainter({
    required this.band,
    required this.faint,
    required this.solid,
    required this.grid,
    required this.bandColor,
    required this.faintColor,
    required this.solidColor,
  });
  final (int, int)? band, faint, solid;
  final Color grid, bandColor, faintColor, solidColor;

  @override
  void paint(Canvas canvas, Size size) {
    double x(num midi) =>
        (midi - rangeAxisLow).clamp(0, rangeAxisHigh - rangeAxisLow) /
        (rangeAxisHigh - rangeAxisLow) *
        size.width;
    void bar((int, int)? notes, double thick, Color color) {
      if (notes == null) return;
      // Half a semitone on each side: one note alone still has a width.
      final left = x(notes.$1 - 0.5), right = x(notes.$2 + 0.5);
      canvas.drawRRect(
        RRect.fromLTRBR(
          left,
          (size.height - thick) / 2,
          right < left + 3 ? left + 3 : right,
          (size.height + thick) / 2,
          Radius.circular(thick < 8 ? thick / 2 : 4),
        ),
        Paint()..color = color,
      );
    }

    bar(band, size.height, bandColor);
    final line = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var c = rangeAxisLow + 12; c < rangeAxisHigh; c += 12) {
      canvas.drawLine(Offset(x(c), 0), Offset(x(c), size.height), line);
    }
    bar(faint, size.height * 0.36, faintColor);
    bar(solid, size.height * 0.36, solidColor);
  }

  @override
  bool shouldRepaint(_RangePainter old) =>
      old.band != band ||
      old.faint != faint ||
      old.solid != solid ||
      old.solidColor != solidColor ||
      old.bandColor != bandColor ||
      old.grid != grid;
}

/// The names of the scale's Do notes, under a column of [RangeLine]s.
class RangeAxis extends StatelessWidget {
  const RangeAxis({super.key});

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    return ExcludeSemantics(
      child: SizedBox(
        height: 16,
        child: Stack(
          children: [
            for (var c = rangeAxisLow + 12; c < rangeAxisHigh; c += 12)
              Align(
                alignment: Alignment(
                  (c - rangeAxisLow) / (rangeAxisHigh - rangeAxisLow) * 2 - 1,
                  0,
                ),
                child: Text(
                  text.note(c),
                  style: TT.small.copyWith(fontSize: 11, height: 1.2),
                  textScaler: TextScaler.noScaling,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// What the three weights of a [RangeLine] mean.
class RangeLegend extends StatelessWidget {
  const RangeLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    Widget item(Color color, double height, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: TT.small)),
      ],
    );
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        item(TC.muted, 7, text.legendEveryone),
        item(TC.muted.withValues(alpha: 0.38), 7, text.legendAnyone),
        item(TC.line, 14, text.legendUsual),
      ],
    );
  }
}
