import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/ui/stage_tone.dart';
import '../../../domain/lang.dart';
import '../../domain/music.dart' show NoteNotation, PitchClass;
import '../../koro/range_ladder.dart' show rangeLadderNotes;
import '../../koro/range_visuals.dart';
import '../../ui/kit.dart';
import '../../ui/round_streak.dart' show ratioPercent;
import '../exam_history.dart';
import 'jury_listen.dart';
import 'jury_marks.dart';
import 'jury_measure.dart';
import 'jury_notes.dart';
import 'jury_result_view.dart';
import 'jury_steps.dart';

/// The parts of the report, each on a page of its own (SINAV-RAPOR-01). Two,
/// three and four notes wait for their recordings: never asked, so no page.
const juryReportParts = [
  JurySection.singleTone,
  JurySection.melody,
  JurySection.rhythm,
  JurySection.range,
  JurySection.piece,
];

/// The one number of a part: a percentage, a width or a length.
String? _value(JuryNote note) {
  if (note.percent case final ratio?) return juryPercent(ratio);
  if (note.range?.bounds case final bounds?) return juryWidth(bounds);
  if (note.piece case final piece?) {
    return tr('${piece.seconds.round()} sn', '${piece.seconds.round()} s');
  }
  return null;
}

String _said(JuryNote note) {
  final name = note.section.title;
  final value = _value(note);
  return value == null
      ? tr('$name: ölçülmedi', '$name: not measured')
      : note.percent == null
      ? '$name: $value'
      : tr(
          '$name: yüzde ${ratioPercent(note.percent!)}',
          '$name: ${ratioPercent(note.percent!)} percent',
        );
}

/// The summary's list: every part with its number, a tap opens its page.
class JuryPartList extends StatelessWidget {
  const JuryPartList({
    super.key,
    required this.notes,
    required this.notation,
    required this.onOpen,
  });
  final JuryNotes notes;
  final NoteNotation notation;
  final ValueChanged<JurySection> onOpen;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 10),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: TC.card,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      children: [
        for (final (i, s) in juryReportParts.indexed) ...[
          if (i > 0) Divider(height: 1, color: StageTheme.of(context).rail),
          _row(context, notes.cards[s] ?? JuryNote(s)),
        ],
      ],
    ),
  );

  Widget _row(BuildContext context, JuryNote note) {
    final colors = StageTheme.of(context);
    final value = _value(note);
    final bounds = note.range?.bounds;
    final scaler = MediaQuery.textScalerOf(context);
    final large = scaler.scale(10) > 13;
    final name = Text(
      note.section.title,
      style: TT.body.copyWith(color: TC.ink, fontWeight: FontWeight.w700),
    );
    final number = Text(
      value ?? tr('ölçülmedi', 'not measured'),
      key: Key('jury_bar_${note.section.name}'),
      style: value == null
          ? TT.small
          : TT.h3.copyWith(
              color: TC.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
    );
    final Widget between = switch (note) {
      JuryNote(:final percent?) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: 8,
          child: LinearProgressIndicator(
            value: percent,
            color: TC.isDark ? colors.action : colors.field,
            backgroundColor: colors.soft,
          ),
        ),
      ),
      _ when bounds != null => Text(
        '${PitchClass.midiName(bounds.lowMidi, notation)} – '
        '${PitchClass.midiName(bounds.highMidi, notation)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TT.small.copyWith(fontFamilyFallback: const ['Helvetica Neue']),
      ),
      _ => const SizedBox.shrink(),
    };
    return Semantics(
      container: true,
      button: true,
      label: _said(note),
      onTap: () => onOpen(note.section),
      excludeSemantics: true,
      child: InkWell(
        key: Key('jury_open_${note.section.name}'),
        onTap: () => onOpen(note.section),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 10, 6),
            child: Row(
              children: [
                if (large)
                  Expanded(child: jurySpread([name, number]))
                else ...[
                  SizedBox(width: scaler.scale(104), child: name),
                  Expanded(child: between),
                  const SizedBox(width: 12),
                  number,
                ],
                const SizedBox(width: 6),
                Icon(Ic.chevronRight, size: 18, color: TC.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The last exams in one row; a tap opens the chart.
class JuryHistoryRow extends StatelessWidget {
  const JuryHistoryRow(this.records, {super.key, required this.onTap});
  final List<ExamRecord> records;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = records.length == 1
        ? tr('Kayıtlı sınavın', 'Your saved exam')
        : tr(
            'Son ${records.length} sınavın',
            'Your last ${records.length} exams',
          );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        container: true,
        button: true,
        label: '$title: ${[for (final r in records) r.overall].join(', ')}',
        onTap: onTap,
        excludeSemantics: true,
        child: Material(
          color: StageTheme.of(context).soft,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 50),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 10, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: jurySpread([
                        Text(
                          title,
                          style: TT.body.copyWith(
                            color: TC.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          [
                            for (final r in records)
                              tr('%${r.overall}', '${r.overall}%'),
                          ].join(' · '),
                          style: TT.body.copyWith(
                            color: TC.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(width: 6),
                    Icon(Ic.chevronRight, size: 18, color: TC.muted),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// All parts side by side above a part's page: one tap from each to any.
class JuryPartStrip extends StatelessWidget {
  const JuryPartStrip({
    super.key,
    required this.notes,
    required this.open,
    required this.onOpen,
  });
  final JuryNotes notes;
  final JurySection open;
  final ValueChanged<JurySection> onOpen;

  static String _short(JurySection s) =>
      s == JurySection.range ? tr('Genişlik', 'Range') : s.title;

  @override
  Widget build(BuildContext context) {
    final colors = StageTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      // Five in a row: it cannot grow with the text, the page's title does.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Material(
          color: colors.soft,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (final s in juryReportParts)
                  Expanded(child: _cell(colors, notes.cards[s] ?? JuryNote(s))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(StageColors colors, JuryNote note) {
    final on = note.section == open;
    final ink = on ? Colors.white : TC.ink;
    void tap() => onOpen(note.section);
    Widget line(String words, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(words, maxLines: 1, style: style),
    );
    return Semantics(
      container: true,
      button: true,
      selected: on,
      label: _said(note),
      onTap: tap,
      excludeSemantics: true,
      child: InkWell(
        key: Key('jury_tab_${note.section.name}'),
        onTap: tap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: on ? colors.field : null,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              line(
                _value(note) ?? '–',
                TT.h3.copyWith(color: ink, fontSize: 15),
              ),
              const SizedBox(height: 2),
              line(
                _short(note.section),
                TT.small.copyWith(
                  color: ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One part of the exam as the jury saw it. Several questions stand behind
/// one another, one at a time. A part that was not measured says why.
class JuryPartPage extends StatefulWidget {
  const JuryPartPage({
    super.key,
    required this.note,
    required this.gone,
    required this.notation,
    required this.answers,
    required this.titles,
    required this.listening,
  });
  final JuryNote note;

  /// Whether the part was asked at all.
  final bool gone;
  final NoteNotation notation;

  /// What was heard, to listen to, with each question's name.
  final List<JuryAnswer> answers;
  final List<String> titles;

  /// Null when there is nothing to listen to.
  final JuryListening? listening;

  @override
  State<JuryPartPage> createState() => _JuryPartPageState();
}

class _JuryPartPageState extends State<JuryPartPage> {
  int _at = 0;

  JuryNote get note => widget.note;

  void _choose(int i) {
    if (i == _at) return;
    widget.listening?.stop();
    setState(() => _at = i);
  }

  @override
  Widget build(BuildContext context) {
    final colors = StageTheme.of(context);
    final titles = widget.titles.isNotEmpty ? widget.titles : note.titles;
    final at = _at < titles.length ? _at : 0;
    final title = titles.isEmpty ? null : titles[at];
    final tones = note.section == JurySection.singleTone;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        JuryCard(
          children: [
            jurySpread([
              Semantics(
                header: true,
                child: Text(
                  note.section.title,
                  style: TT.h2.copyWith(color: TC.ink),
                ),
              ),
              if (_value(note) case final value?)
                Text(
                  value,
                  key: Key('jury_percent_${note.section.name}'),
                  style: TT.h2.copyWith(color: colors.ink),
                ),
            ]),
            if (!note.measured)
              _paragraph(
                widget.gone
                    ? note.remarks.join(' ')
                    : tr('Bu sınavda atlandı.', 'Left out of this exam.'),
              )
            else ...[
              if (note.summary.isNotEmpty) Text(note.summary, style: TT.small),
              // The single notes share one picture; the choice under it is
              // only for listening.
              if (tones) ..._tones(),
            ],
            if (titles.length > 1) ...[
              const SizedBox(height: 10),
              _chooser(colors, titles, at),
            ],
            if (note.measured && !tones) ..._question(colors, title),
            if (widget.listening case final listening?
                when at < widget.answers.length) ...[
              const SizedBox(height: 12),
              JuryListen(
                key: Key('jury_listen_${note.section.name}'),
                answer: widget.answers[at],
                title: title ?? note.section.title,
                listening: listening,
                notation: widget.notation,
              ),
            ],
            if (note.caution case final words?) ...[
              const SizedBox(height: 8),
              Text(words, style: TT.small),
            ],
          ],
        ),
        if (note.practice case final words?)
          JuryCard(
            soft: true,
            children: [
              Text(
                tr('Jürinin önerisi', 'The jury’s advice'),
                style: TT.small.copyWith(
                  color: colors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(words, style: TT.body.copyWith(color: TC.ink)),
            ],
          ),
      ],
    );
  }

  static Widget _paragraph(String words) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(words, style: TT.body.copyWith(color: TC.ink)),
  );

  /// Which question: all in one row, or under one another in large type.
  Widget _chooser(StageColors colors, List<String> titles, int at) {
    Widget choice(int i) => Semantics(
      container: true,
      button: true,
      selected: i == at,
      label: titles[i],
      onTap: () => _choose(i),
      excludeSemantics: true,
      child: TextButton(
        key: Key('jury_question_$i'),
        onPressed: () => _choose(i),
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          backgroundColor: i == at ? colors.soft : null,
          foregroundColor: i == at ? colors.ink : TC.body,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          titles[i],
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
      ),
    );
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return large
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (var i = 0; i < titles.length; i++) choice(i)],
          )
        : Row(
            children: [
              for (var i = 0; i < titles.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(child: choice(i)),
              ],
            ],
          );
  }

  List<Widget> _tones() {
    final tallies = [
      for (final (i, m) in note.marks.indexed)
        for (final t in m.tallies)
          JuryTally(t.hit, asked: i, given: t.given, off: t.off),
    ];
    return [
      DeviationChart(
        // Three questions side by side, each with its one note.
        asked: [for (final m in note.marks) m.asked.first],
        tallies: tallies,
        notation: widget.notation,
      ),
      DeviationLegend(tallies),
      _paragraph(note.remarks.join(' ')),
    ];
  }

  List<Widget> _question(StageColors colors, String? title) {
    final marks = note.marks;
    switch (note.section) {
      case JurySection.melody || JurySection.rhythm:
        // The questions that could not be measured have no mark.
        final i = note.titles.isEmpty ? 0 : note.titles.indexOf(title ?? '');
        final mark = i < 0 || i >= marks.length ? null : marks[i];
        final about = title == null ? null : note.about(title);
        return [
          if (mark == null)
            _paragraph(
              tr(
                'Bu soru ölçülemedi, yüzdeye katılmadı.',
                'This question could not be measured and is not part of the percentage.',
              ),
            )
          else if (note.section == JurySection.melody) ...[
            DeviationChart(
              asked: mark.asked,
              tallies: mark.tallies,
              notation: widget.notation,
            ),
            DeviationLegend(mark.tallies),
          ] else if (mark.asked.isNotEmpty) ...[
            const SizedBox(height: 6),
            BeatChart(mark),
            Text(
              [
                tr(
                  'Üstte piyano, altta alkışın.',
                  'The piano above, your claps below.',
                ),
                if (mark.extra > 0)
                  tr('Çarpı: fazla vuruş.', 'Cross: an extra clap.'),
                if (mark.right < mark.expected)
                  tr('Noktalı: duyulmadı.', 'Dotted: not heard.'),
              ].join(' '),
              style: TT.small,
            ),
          ],
          if (about != null) _paragraph(about),
          if (note.general.isNotEmpty) _paragraph(note.general.join(' ')),
        ];
      case JurySection.range:
        final ladder = note.range!.ladder, bounds = ladder.bounds!;
        return [
          const SizedBox(height: 10),
          KeyboardMap(
            low: math.max(rangeLadderNotes.first, bounds.lowMidi - 3),
            high: math.min(rangeLadderNotes.last, bounds.highMidi + 3),
            reached: ladder.reached,
            notation: widget.notation,
            bracket: true,
            accent: colors.ink,
          ),
          _paragraph(note.remarks.join(' ')),
        ];
      case _:
        return [_paragraph(note.remarks.join(' ')), ..._piece(note.piece!)];
    }
  }

  List<Widget> _piece(PieceReading p) {
    String tenths(double v) =>
        tr(v.toStringAsFixed(1).replaceAll('.', ','), v.toStringAsFixed(1));
    return [
      const SizedBox(height: 6),
      for (final (name, value) in [
        (
          tr('Duraksız en uzun', 'Longest without a pause'),
          tr('${tenths(p.longestPhrase)} sn', '${tenths(p.longestPhrase)} s'),
        ),
        (tr('Durak', 'Pauses'), '${p.pauses.length}'),
        if ((p.low, p.high) case (final low?, final high?))
          (
            tr('Güvenle ölçülen sesler', 'Notes measured for certain'),
            '${PitchClass.midiName(low, widget.notation)} – '
                '${PitchClass.midiName(high, widget.notation)}',
          ),
        if (HeldHabit.of(p.held, least: 3).vibrato case final v?)
          (
            'Vibrato',
            tr('saniyede ${tenths(v.hz)}', '${tenths(v.hz)} a second'),
          ),
      ])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: jurySpread([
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
    ];
  }
}
