import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/resonia_theme.dart';
import '../../../app/ui/stage_tone.dart';
import '../../../domain/lang.dart';
import '../../domain/music.dart' show NoteNotation, PitchClass;
import '../../koro/range_ladder.dart' show RangeBounds;
import '../../ui/kit.dart';
import '../../ui/round_streak.dart' show ratioPercent;
import 'jury_notes.dart';
import 'jury_result_view.dart';
import 'jury_steps.dart';

/// The first thing of the report: the percentage and what to do about it.
/// The parts stand under it, one row each.
class JuryResultStage extends StatelessWidget {
  const JuryResultStage({super.key, required this.notes});
  final JuryNotes notes;

  /// Whether anything was measured.
  static bool draws(JuryNotes notes) =>
      notes.cards.values.any((c) => c.measured);

  @override
  Widget build(BuildContext context) {
    final overall = notes.overall;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: StageTheme.of(context).field,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (overall == null)
            Text(
              tr('Sınavın bitti', 'Your exam is over'),
              key: const Key('jury_summary'),
              textAlign: TextAlign.center,
              style: TT.h2.copyWith(color: Colors.white, fontSize: 25),
            )
          else
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: ResoniaMotion.of(context, ResoniaMotion.slow),
              curve: ResoniaMotion.curve,
              builder: (_, t, _) => JuryArc(overall, t),
            ),
          const SizedBox(height: 8),
          Text(
            notes.opening.join(' '),
            key: const Key('jury_result_text'),
            textAlign: TextAlign.center,
            style: TT.body.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// Nothing yet, or never; the fills are honey, like the exam's progress bar.
Color get _empty => Colors.white.withValues(alpha: .14);
Color _full(BuildContext context) => StageTheme.of(context).action!;

TextStyle get _name =>
    TT.body.copyWith(color: Colors.white, fontWeight: FontWeight.w700);
TextStyle get _value => TT.h3.copyWith(
  color: Colors.white,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// The overall percentage; [shown] is how far it has been drawn, 1 in full.
class JuryArc extends StatelessWidget {
  const JuryArc(this.ratio, this.shown, {super.key});
  final double ratio, shown;

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: 248,
      height: 132,
      child: CustomPaint(
        painter: _ArcPainter(ratio * shown, _full(context), _empty),
        // The number is large as it is, and the arc does not grow with it.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                tr('Deneme ölçümü', 'Trial measurement'),
                style: TT.small.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Semantics(
                liveRegion: true,
                label: tr(
                  'Başarı yüzde ${ratioPercent(ratio)}',
                  '${ratioPercent(ratio)} percent right',
                ),
                excludeSemantics: true,
                child: Text(
                  juryPercent(ratio),
                  key: const Key('jury_summary'),
                  style: TT.h2.copyWith(
                    color: Colors.white,
                    fontSize: 58,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.ratio, this.full, this.empty);
  final double ratio;
  final Color full, empty;
  static const _width = 16.0;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (size.width - _width) / 2;
    final box = Rect.fromCircle(
      center: Offset(size.width / 2, r + _width / 2),
      radius: r,
    );
    Paint line(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(box, math.pi, math.pi, false, line(empty));
    if (ratio <= 0) return;
    canvas.drawArc(box, math.pi, math.pi * ratio, false, line(full));
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.ratio != ratio || old.full != full || old.empty != empty;
}

/// One part: its name, how much of it was right, and the number. A part that
/// was not measured is only an outline, never an empty bar.
class JuryBar extends StatelessWidget {
  const JuryBar(this.section, this.ratio, this.shown, {super.key});
  final JurySection section;
  final double? ratio;
  final double shown;
  static const _height = 14.0;

  @override
  Widget build(BuildContext context) {
    final ratio = this.ratio;
    final round = BorderRadius.circular(_height / 2);
    final bar = Container(
      height: _height,
      decoration: BoxDecoration(
        color: ratio == null ? null : _empty,
        borderRadius: round,
        border: ratio == null
            ? Border.all(color: Colors.white.withValues(alpha: .45))
            : null,
      ),
      alignment: Alignment.centerLeft,
      child: ratio == null || ratio == 0
          ? null
          : FractionallySizedBox(
              widthFactor: ratio * shown,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _full(context),
                  borderRadius: round,
                ),
                child: const SizedBox.expand(),
              ),
            ),
    );
    final name = Text(section.title, style: _name);
    final value = Text(
      ratio == null ? tr('ölçülmedi', 'not measured') : juryPercent(ratio),
      key: Key('jury_bar_${section.name}'),
      textAlign: TextAlign.end,
      style: ratio == null ? TT.small.copyWith(color: Colors.white) : _value,
    );
    // The bars start and end together; large type puts them under the names.
    final scaler = MediaQuery.textScalerOf(context);
    final large = scaler.scale(10) > 13;
    return Semantics(
      container: true,
      label: ratio == null
          ? tr('${section.title}: ölçülmedi', '${section.title}: not measured')
          : tr(
              '${section.title}: yüzde ${ratioPercent(ratio)}',
              '${section.title}: ${ratioPercent(ratio)} percent',
            ),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [_apart(name, value), const SizedBox(height: 6), bar],
              )
            : Row(
                children: [
                  SizedBox(
                    width: scaler.scale(Lang.en ? 100 : 72),
                    child: name,
                  ),
                  Expanded(child: bar),
                  SizedBox(width: scaler.scale(66), child: value),
                ],
              ),
      ),
    );
  }
}

/// The value under the name when both do not fit in one line.
Widget _apart(Widget name, Widget value) => Wrap(
  alignment: WrapAlignment.spaceBetween,
  crossAxisAlignment: WrapCrossAlignment.center,
  spacing: 12,
  children: [name, value],
);

/// The notes that were reached, lit on a small piano of all that can be asked.
class JuryKeys extends StatelessWidget {
  const JuryKeys(this.bounds, this.notation, {super.key});
  final RangeBounds bounds;
  final NoteNotation notation;

  @override
  Widget build(BuildContext context) {
    final low = PitchClass.midiName(bounds.lowMidi, notation);
    final high = PitchClass.midiName(bounds.highMidi, notation);
    return Semantics(
      container: true,
      label: tr(
        'Ses genişliği: $low ile $high arası, ${juryWidth(bounds)}',
        'Vocal range: $low to $high, ${juryWidth(bounds)}',
      ),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _apart(
            Text(JurySection.range.title, style: _name),
            Text(juryWidth(bounds), style: _value),
          ),
          const SizedBox(height: 8),
          CustomPaint(
            size: const Size(double.infinity, 30),
            painter: _KeysPainter(
              bounds.lowMidi,
              bounds.highMidi,
              StageTheme.of(context).deep,
              _empty,
            ),
          ),
          const SizedBox(height: 6),
          // Under the lit keys.
          Align(
            alignment: Alignment(
              (_place(bounds.lowMidi) + _place(bounds.highMidi)) /
                      (juryRangeNotes.length - 1) -
                  1,
              0,
            ),
            child: Text(
              '$low – $high',
              key: const Key('jury_chart_range'),
              style: TT.small.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  static int _place(int midi) => juryRangeNotes.indexOf(midi);
}

class _KeysPainter extends CustomPainter {
  _KeysPainter(this.low, this.high, this.page, this.empty);
  final int low, high;
  final Color page, empty;

  @override
  void paint(Canvas canvas, Size size) {
    final whites = juryRangeNotes;
    final step = (size.width + 2) / whites.length;
    for (final (i, midi) in whites.indexed) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * step, 0, step - 2, size.height),
          const Radius.circular(3),
        ),
        Paint()..color = midi >= low && midi <= high ? Colors.white : empty,
      );
    }
    for (var i = 1; i < whites.length; i++) {
      if (whites[i] - whites[i - 1] < 2) continue;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(i * step - 1, size.height * .28),
            width: step * .62,
            height: size.height * .6,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = page,
      );
    }
  }

  @override
  bool shouldRepaint(_KeysPainter old) =>
      old.low != low || old.high != high || old.page != page;
}
