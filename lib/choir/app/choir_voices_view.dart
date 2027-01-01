import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../domain/choir_identity.dart';
import '../domain/singer_profile.dart';
import 'choir_home_cards.dart';
import 'choir_text.dart';
import 'identity_text.dart';
import 'range_lines.dart';
import 'singer_face.dart';
import 'singer_screen.dart';

/// What the choir can sing (KORO-PANO-SADE-01): how far each part reaches,
/// who could sing in two, and where the strong ones stand.
class ChoirVoices extends StatefulWidget {
  const ChoirVoices({
    super.key,
    required this.choirId,
    required this.identity,
    required this.push,
  });
  final String choirId;
  final ChoirIdentity identity;
  final Future<void> Function(Widget) push;

  @override
  State<ChoirVoices> createState() => _ChoirVoicesState();
}

class _ChoirVoicesState extends State<ChoirVoices> {
  var _allFlexible = false;
  static const _shown = 4;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final c = widget.identity;
    if (c.singers.isEmpty) return Text(text.noSingersYet, style: TT.body);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._ranges(context, c),
        ..._strengths(context, c),
        const SizedBox(height: 22),
        Text(text.notesStay, style: TT.small, textAlign: TextAlign.center),
      ],
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: 26),
    child: HomeSection(title),
  );

  Widget _helper(String words) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(words, style: TT.small),
  );

  List<Widget> _ranges(BuildContext context, ChoirIdentity c) {
    final text = CT.of(context);
    final flexible = c.flexible;
    final some = _allFlexible || flexible.length <= _shown + 1
        ? flexible
        : flexible.take(_shown).toList();
    return [
      HomeSection(text.partRanges),
      if (c.rangesKnown == 0)
        Text(text.noRangesYet, style: TT.body)
      else ...[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final p in c.parts.values) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(text.partName(p.part), style: TT.title),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        text.knownOf(p.spans.length, p.count),
                        textAlign: TextAlign.end,
                        style: TT.small,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                RangeLine(
                  colors: partColors(p.part),
                  band: (p.part.voice.low, p.part.voice.high),
                  faint: p.anyone,
                  solid: p.everyone,
                  label: [
                    if (p.anyone case final a?)
                      '${text.legendAnyone}: ${text.span(a.$1, a.$2)}',
                    if (p.everyone case final e?)
                      '${text.legendEveryone}: ${text.span(e.$1, e.$2)}',
                  ].join(', '),
                ),
                if (p.anyone case final a?) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (p.everyone case final e?)
                        text.spanEveryone(text.span(e.$1, e.$2)),
                      text.spanAnyone(text.span(a.$1, a.$2)),
                    ].join(' · '),
                    style: TT.small,
                  ),
                ],
                const SizedBox(height: 14),
              ],
              const RangeAxis(),
              const SizedBox(height: 12),
              const RangeLegend(),
            ],
          ),
        ),
        _helper(text.rangeLimits),
        _section(text.twoPartsTitle),
        if (flexible.isEmpty)
          Text(text.twoPartsEmpty, style: TT.body)
        else ...[
          RowGroup(
            children: [
              for (final (s, parts) in some)
                GroupRow(
                  key: Key('two_${s.id}'),
                  leading: SingerFace(s, choirId: widget.choirId),
                  title: s.name,
                  subtitle: [
                    for (final p in parts)
                      '${text.partName(p)} ${text.share(coverOf(s.range!, p))}',
                  ].join(' · '),
                  subtitleMaxLines: null,
                  trailing: SizedBox(
                    width: 96,
                    child: RangeLine(
                      height: 16,
                      colors: s.part == null ? null : partColors(s.part),
                      band: (parts.last.voice.low, parts.first.voice.high),
                      solid: (s.range!.low, s.range!.high),
                    ),
                  ),
                  onTap: () => widget.push(
                    SingerScreen(choirId: widget.choirId, singerId: s.id),
                  ),
                ),
            ],
          ),
          if (some.length < flexible.length)
            TextLink(
              text.showAllSingers(flexible.length),
              key: const Key('two_all'),
              onTap: () => setState(() => _allFlexible = true),
            ),
          _helper(text.twoPartsHelp),
        ],
      ],
    ];
  }

  List<Widget> _strengths(BuildContext context, ChoirIdentity c) {
    final text = CT.of(context);
    final parts = c.parts.values.toList();
    final judged = [
      for (final s in SingerSkill.values)
        if (parts.any((p) => p.strongIn(s).$2 > 0)) s,
    ];
    return [
      _section(text.strengths),
      if (judged.isEmpty)
        Text(text.noStrengths, style: TT.body)
      else ...[
        AppCard(
          child: _PartTable(
            parts: parts,
            rows: [
              for (final s in judged)
                (
                  text.skill(s),
                  [
                    for (final p in parts)
                      switch (p.strongIn(s)) {
                        (_, 0) => null,
                        (final strong, final of) => (
                          text.outOf(strong, of),
                          null,
                        ),
                      },
                  ],
                ),
            ],
          ),
        ),
        _helper(text.strengthsHelp),
      ],
    ];
  }
}

/// A figure and, where it is an average, how many people it comes from.
typedef _Cell = (String value, String? from);

/// The parts as columns. What is not known is a dash, never a zero.
class _PartTable extends StatelessWidget {
  const _PartTable({required this.parts, required this.rows});
  final List<PartSummary> parts;
  final List<(String, List<_Cell?>)> rows;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    Widget cell(String words, TextStyle style, [String? from]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          children: [
            Text(words, style: style),
            if (from != null) Text(from, style: TT.small),
          ],
        ),
      ),
    );
    final heads = [
      for (final p in parts)
        cell(
          text.partName(p.part),
          TT.small.copyWith(
            color: partColors(p.part).ink,
            fontWeight: FontWeight.w700,
          ),
        ),
    ];
    // Large words leave no room for a first column: each label takes the
    // width, its numbers stand under the parts below it.
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      Widget line(List<Widget> cells) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in cells)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: c,
              ),
            ),
        ],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (label, cells)) in rows.indexed) ...[
            if (i > 0) Divider(height: 20, color: TC.line),
            Text(label, style: TT.title),
            line(heads),
            line([for (final v in cells) cell(v?.$1 ?? '–', TT.title, v?.$2)]),
          ],
        ],
      );
    }
    return Table(
      columnWidths: {
        0: const FlexColumnWidth(2.2),
        for (var i = 0; i < parts.length; i++) i + 1: const FlexColumnWidth(),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(children: [const SizedBox.shrink(), ...heads]),
        for (final (label, cells) in rows)
          TableRow(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: TC.line)),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Text(label, style: TT.small),
              ),
              for (final v in cells) cell(v?.$1 ?? '–', TT.title, v?.$2),
            ],
          ),
      ],
    );
  }
}
