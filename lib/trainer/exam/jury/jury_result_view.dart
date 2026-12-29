import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/resonia_theme.dart';
import '../../../app/ui/stage_tone.dart';
import '../../../domain/lang.dart';
import '../../domain/music.dart' show NoteNotation, PitchClass;
import '../../koro/range_ladder.dart';
import '../../koro/range_visuals.dart';
import '../../ui/kit.dart';
import '../../ui/round_streak.dart' show ratioPercent;
import 'jury_lines.dart';
import 'jury_marks.dart';
import 'jury_measure.dart';
import 'jury_notes.dart';
import 'jury_steps.dart';

String juryPercent(double ratio) =>
    tr('%${ratioPercent(ratio)}', '${ratioPercent(ratio)}%');

/// Under an octave the fraction says little.
String juryWidth(RangeBounds bounds) => bounds.semitones < 12
    ? tr('${bounds.semitones} yarım ses', '${bounds.semitones} semitones')
    : tr(
        '${bounds.octaves.toStringAsFixed(1).replaceAll('.', ',')} oktav',
        '${bounds.octaves.toStringAsFixed(1)} octaves',
      );

/// One part of the exam as the jury saw it. A part that was not measured
/// says why, and keeps to one line.
class JuryNoteCard extends StatelessWidget {
  const JuryNoteCard({
    super.key,
    required this.note,
    required this.gone,
    required this.hard,
    required this.onHard,
    required this.notation,
    this.listen,
  });
  final JuryNote note;

  /// The questions and answers of the part to listen to, if there are any.
  final Widget? listen;

  /// Whether the part was asked at all.
  final bool gone;
  final bool hard;
  final VoidCallback onHard;
  final NoteNotation notation;

  @override
  Widget build(BuildContext context) {
    final section = note.section;
    if (!note.measured) {
      return _Shell(
        filled: false,
        children: [
          _spread([
            _heading(section.title),
            if (gone) _HardButton(section, hard: hard, onTap: onHard),
          ]),
          Text(
            section == JurySection.chords
                ? tr(
                    'Piyano kayıtları bekleniyor, değerlendirilmedi.',
                    'Awaiting piano recordings; not assessed.',
                  )
                : gone
                ? note.remarks.join(' ')
                : tr('Bu sınavda atlandı.', 'Left out of this exam.'),
            style: TT.small,
          ),
          ?listen,
        ],
      );
    }
    final colors = StageTheme.of(context);
    return _Shell(
      children: [
        _spread([
          _heading(section.title),
          if (note.percent case final ratio?)
            Text(
              juryPercent(ratio),
              key: Key('jury_percent_${section.name}'),
              style: TT.h2.copyWith(color: colors.ink),
            ),
          if (note.range?.bounds case final bounds?)
            Text(
              juryWidth(bounds),
              key: const Key('jury_range_width'),
              style: TT.h2.copyWith(color: colors.ink),
            ),
        ]),
        Text(note.summary, style: TT.small),
        const SizedBox(height: 8),
        // Several melodies or rhythms; elsewhere it is one train of thought.
        if (section == JurySection.rhythm ||
            (section == JurySection.melody && note.titles.isNotEmpty))
          for (final words in note.remarks) _paragraph(words)
        else
          _paragraph(note.remarks.join(' ')),
        ..._drawings(colors),
        ?listen,
        if (note.caution case final words?) ...[
          const SizedBox(height: 4),
          Text(words, style: TT.small),
        ],
        if (note.practice case final words?) ...[
          const SizedBox(height: 10),
          Divider(height: 1, color: colors.rail),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: tr('Çalış  ', 'Practise  '),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                  ),
                ),
                TextSpan(text: words),
              ],
            ),
            style: TT.body.copyWith(color: TC.ink),
          ),
        ],
        const SizedBox(height: 4),
        _spread([
          Text(
            (section == JurySection.piece ? Juror.greeter : Juror.pianist)
                .title,
            style: TT.small,
          ),
          _HardButton(section, hard: hard, onTap: onHard),
        ]),
      ],
    );
  }

  static Widget _heading(String words) =>
      Semantics(header: true, child: Text(words, style: TT.h3));
  static Widget _paragraph(String words) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(words, style: TT.body.copyWith(color: TC.ink)),
  );

  static Widget _chartTitle(String words) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(words, style: TT.small.copyWith(fontWeight: FontWeight.w600)),
  );

  List<Widget> _drawings(StageColors colors) {
    final marks = note.marks;
    switch (note.section) {
      case JurySection.singleTone:
        return [
          DeviationChart(
            // Three questions side by side, each with its one note.
            asked: [for (final m in marks) m.asked.first],
            tallies: [
              for (final (i, m) in marks.indexed)
                for (final t in m.tallies)
                  JuryTally(t.hit, asked: i, given: t.given, off: t.off),
            ],
            notation: notation,
          ),
        ];
      case JurySection.melody:
        return [
          for (final (i, m) in marks.indexed) ...[
            if (note.titles.isNotEmpty) _chartTitle(note.titles[i]),
            DeviationChart(
              asked: m.asked,
              tallies: m.tallies,
              notation: notation,
            ),
          ],
        ];
      case JurySection.rhythm:
        return [
          for (final (i, m) in marks.indexed)
            if (m.asked.isNotEmpty) ...[
              _chartTitle(note.titles[i]),
              BeatChart(m),
            ],
          Text(
            tr(
              'Üstte piyano, altta alkışın.',
              'The piano above, your claps below.',
            ),
            style: TT.small,
          ),
        ];
      case JurySection.range:
        final ladder = note.range!.ladder, bounds = ladder.bounds!;
        return [
          const SizedBox(height: 6),
          KeyboardMap(
            low: math.max(rangeLadderNotes.first, bounds.lowMidi - 3),
            high: math.min(rangeLadderNotes.last, bounds.highMidi + 3),
            reached: ladder.reached,
            notation: notation,
            bracket: true,
            accent: colors.ink,
          ),
        ];
      case _:
        final p = note.piece!;
        String tenths(double v) =>
            tr(v.toStringAsFixed(1).replaceAll('.', ','), v.toStringAsFixed(1));
        return [
          JuryFold(
            tr('Ölçümün ayrıntısı', 'The measurements'),
            children: [
              for (final (name, value) in [
                (
                  tr('Söylediğin süre', 'Time you sang'),
                  tr('${p.seconds.round()} sn', '${p.seconds.round()} s'),
                ),
                (
                  tr('Duraksız en uzun', 'Longest without a pause'),
                  tr(
                    '${tenths(p.longestPhrase)} sn',
                    '${tenths(p.longestPhrase)} s',
                  ),
                ),
                (tr('Durak', 'Pauses'), '${p.pauses.length}'),
                if (p.wobbleCents case final cents?)
                  (
                    tr('Uzun seste dalgalanma', 'Wavering in long notes'),
                    tr('${cents.round()} sent', '${cents.round()} cents'),
                  ),
                if (p.vibrato case final v?)
                  (
                    'Vibrato',
                    tr(
                      '${tenths(v.hz)}/sn, ±${v.cents.round()} sent',
                      '${tenths(v.hz)}/s, ±${v.cents.round()} cents',
                    ),
                  ),
                (
                  tr('Hafif–güçlü farkı', 'Soft to loud'),
                  '${p.dynamicsDb.round()} dB',
                ),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: _spread([
                    Text(name, style: TT.small),
                    Text(
                      value,
                      style: TT.small.copyWith(
                        color: TC.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ]),
                ),
            ],
          ),
        ];
    }
  }
}

/// What the learner did in the exam itself.
class JuryConductCard extends StatelessWidget {
  const JuryConductCard(this.words, {super.key});
  final List<String> words;

  @override
  Widget build(BuildContext context) => _Shell(
    children: [
      JuryNoteCard._heading(
        tr('Sınav içindeki halin', 'How you were in the exam'),
      ),
      const SizedBox(height: 6),
      JuryNoteCard._paragraph(words.join(' ')),
    ],
  );
}

/// Large text drops the second one under the first.
Widget _spread(List<Widget> two) => SizedBox(
  width: double.infinity,
  child: Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 10,
    children: two,
  ),
);

class _Shell extends StatelessWidget {
  const _Shell({required this.children, this.filled = true});
  final List<Widget> children;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: EdgeInsets.fromLTRB(16, filled ? 14 : 8, 16, filled ? 8 : 10),
    decoration: BoxDecoration(
      color: filled ? TC.card : null,
      borderRadius: BorderRadius.circular(22),
      border: filled ? null : Border.all(color: StageTheme.of(context).rail),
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

class _HardButton extends StatelessWidget {
  const _HardButton(this.section, {required this.hard, required this.onTap});
  final JurySection section;
  final bool hard;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = StageTheme.of(context);
    final label = tr('Zorlandım', 'It was hard');
    return Semantics(
      container: true,
      button: true,
      enabled: true,
      toggled: hard,
      label: '${section.title}: $label',
      onTap: onTap,
      excludeSemantics: true,
      child: TextButton.icon(
        key: Key('jury_hard_${section.name}'),
        onPressed: () {
          tapHaptic(context);
          onTap();
        },
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: hard ? colors.field : colors.soft,
          foregroundColor: hard ? Colors.white : colors.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: hard ? const Icon(Ic.check, size: 16) : null,
        label: Text(label),
      ),
    );
  }
}

/// Folded away until asked for.
class JuryFold extends StatefulWidget {
  const JuryFold(this.label, {super.key, required this.children});
  final String label;
  final List<Widget> children;

  @override
  State<JuryFold> createState() => _JuryFoldState();
}

class _JuryFoldState extends State<JuryFold> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final ink = StageTheme.of(context).ink;
    void toggle() => setState(() => _open = !_open);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          button: true,
          expanded: _open,
          label: widget.label,
          onTap: toggle,
          excludeSemantics: true,
          child: TextButton.icon(
            onPressed: toggle,
            style: TextButton.styleFrom(
              foregroundColor: ink,
              minimumSize: const Size(48, 48),
              padding: EdgeInsets.zero,
            ),
            icon: AnimatedRotation(
              turns: _open ? 0.25 : 0,
              duration: ResoniaMotion.of(context, ResoniaMotion.quick),
              child: const Icon(Ic.chevronRight, size: 18),
            ),
            label: Text(widget.label),
          ),
        ),
        if (_open) ...widget.children,
      ],
    );
  }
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
