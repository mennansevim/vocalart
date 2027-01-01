import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/resonia_theme.dart';
import '../../../app/ui/stage_tone.dart';
import '../../../domain/lang.dart';
import '../../domain/music.dart' show NoteNotation, PitchClass;
import '../../koro/range_ladder.dart' show RangeBounds;
import '../../ui/kit.dart';
import '../../ui/round_streak.dart' show ratioPercent;
import 'jury_marks.dart';
import 'jury_notes.dart';
import 'jury_result_view.dart';
import 'jury_steps.dart';

/// The whole result in one picture (asked for on 2026-12-29): an arc for the
/// percentage and one bar for each part it is the mean of, all from nought to
/// a hundred. The vocal range and the piece are not scores, so they stand
/// apart on the dark band, without a percentage. Everything in words is on
/// the cards below.
class JuryResultStage extends StatelessWidget {
  const JuryResultStage({
    super.key,
    required this.notes,
    required this.notation,
  });
  final JuryNotes notes;
  final NoteNotation notation;

  /// Whether there is anything to draw.
  static bool draws(JuryNotes notes) =>
      JuryResult.measuredSections.any((s) => _percent(notes, s) != null) ||
      _bounds(notes) != null;

  // The same numbers as on the cards.
  static double? _percent(JuryNotes notes, JurySection s) =>
      notes.cards[s]?.percent;
  static RangeBounds? _bounds(JuryNotes notes) =>
      notes.cards[JurySection.range]?.range?.bounds;

  @override
  Widget build(BuildContext context) {
    final colors = StageTheme.of(context);
    final overall = notes.overall, bounds = _bounds(notes);
    final piece = notes.cards[JurySection.piece]?.piece;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.field,
        borderRadius: BorderRadius.circular(28),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: ResoniaMotion.of(
          context,
          ResoniaMotion.slow + ResoniaMotion.slow,
        ),
        builder: (context, t, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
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
                    JuryArc(overall, _part(t, 0)),
                  const SizedBox(height: 8),
                  Text(
                    notes.opening.join(' '),
                    key: const Key('jury_result_text'),
                    textAlign: TextAlign.center,
                    style: TT.body.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  for (final (i, s) in JuryResult.measuredSections.indexed)
                    JuryBar(s, _percent(notes, s), _part(t, i + 1)),
                ],
              ),
            ),
            if (bounds != null || piece != null)
              Container(
                color: colors.deep,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (bounds != null) JuryKeys(bounds, notation),
                    if (bounds != null && piece != null)
                      const SizedBox(height: 12),
                    if (piece != null) _Piece(piece),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// One after the other: how far the drawing at [place] has come at [t].
  static double _part(double t, int place) => ResoniaMotion.curve.transform(
    ((t - place * .13) / (1 - 3 * .13)).clamp(0.0, 1.0),
  );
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

/// Its notes are unknown, so there is nothing to compare: only facts.
class _Piece extends StatelessWidget {
  const _Piece(this.piece);
  final PieceReading piece;

  @override
  Widget build(BuildContext context) {
    final longest = piece.longestPhrase.toStringAsFixed(1);
    return MergeSemantics(
      child: _apart(
        Text(JurySection.piece.title, style: _name),
        Text(
          tr(
            '${piece.seconds.round()} sn, duraksız en uzun ${longest.replaceAll('.', ',')} sn',
            '${piece.seconds.round()} s, longest without a pause $longest s',
          ),
          key: const Key('jury_chart_piece'),
          style: TT.small.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}
