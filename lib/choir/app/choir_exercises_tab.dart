import 'package:flutter/material.dart';

import '../../app/ui/stage_tone.dart';
import '../../trainer/prepare/stair_scene.dart';
import '../../trainer/ui/jelly_stage.dart';
import '../../trainer/ui/kit.dart';
import '../domain/choir.dart';
import '../domain/choir_warm_ups.dart';
import '../domain/guided_blocks.dart';
import 'choir_exercise_rows.dart';
import 'choir_home_cards.dart' show HomeSection;
import 'choir_scope.dart';
import 'choir_text.dart';
import 'choir_warm_up_screen.dart';
import 'choir_week_card.dart';

/// The singer's "Egzersiz" tab in the choir mode (KORO-EX-01,
/// docs/product/KORO_EGZERSIZ_PLANI_2026-12-09.md). It answers "what do I
/// start with": the sung warm-up is the one main action, then this week's
/// work (KORO-YIL-01), then every exercise in seven groups, each on its own
/// page. Nothing here is scored by the choir; that it is all a draft is said
/// once, at the top.
class ChoirExercisesTab extends StatelessWidget {
  const ChoirExercisesTab({super.key, required this.choirId});
  final String choirId;

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final choir = store.choir(choirId);
    if (choir == null) return const ChoirPage(title: '', children: []);
    final part = store.meIn(choirId)?.part;
    final rows = ChoirExerciseRows(context, choirId: choirId, part: part);
    final opener = choirRoutines.first;
    return ChoirPage(
      title: text.tabExercises,
      crumb: choir.name,
      children: [
        // Said once, first, for the whole tab (user decision 2026-12-22):
        // no DRAFT tag on every row. EXPERIMENTAL stays on its own rows,
        // and each exercise says it again on its own screen.
        _Note(
          key: const Key('choir_ex_draft_note'),
          icon: Ic.info,
          ink: TC.primary,
          text: text.exDraftNote,
        ),
        const SizedBox(height: 16),
        _WarmUpStart(part: part),
        const SizedBox(height: 26),
        HomeSection(text.weekCaption),
        ChoirWeekCard(
          choirId: choirId,
          part: part,
          opener: rows.routineRow(
            opener,
            title: text.weekOpener,
            subtitle: text.weekOpenerSub(opener.minutes),
          ),
          rowFor: rows.rowOf,
        ),
        const SizedBox(height: 26),
        HomeSection(text.exAll),
        RowGroup(
          children: [
            for (final (group, _) in ChoirExerciseRows.groups)
              GroupRow(
                key: Key('choir_group_$group'),
                leading: TintIcon(
                  ChoirExerciseRows.icons[group]!,
                  tone: ChoirExerciseRows.toneOf(group),
                ),
                title: rows.title(group),
                subtitle: text.exCount(rows.count(group)),
                onTap: () => rows.push(
                  ChoirExerciseGroupScreen(choirId: choirId, group: group),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        _Note(
          key: const Key('choir_ex_health'),
          icon: Ic.heart,
          ink: TC.warn,
          text: text.exHealth,
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({
    super.key,
    required this.icon,
    required this.ink,
    required this.text,
  });
  final IconData icon;
  final Color ink;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 18, color: ink),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: TT.small)),
    ],
  );
}

/// The tab's one main action: the sung warm-up on its own stage, five or ten
/// minutes. The piano plays, the singer sings back; the microphone is off.
class _WarmUpStart extends StatefulWidget {
  const _WarmUpStart({required this.part});
  final ChoirPart? part;
  @override
  State<_WarmUpStart> createState() => _WarmUpStartState();
}

class _WarmUpStartState extends State<_WarmUpStart> {
  var _warmUp = singerWarmUps.first;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final start = BigButton(
      key: const Key('choir_ex_warmup_start'),
      label: text.warmUpCaption,
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<Object?>(
          builder: (_) => ChoirWarmUpScreen(warmUp: _warmUp, part: widget.part),
        ),
      ),
    );
    return StageTheme(
      colors: StageTone.voice.of(dark: TC.isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JellyStage(
            title: text.warmUpHero,
            text: text.warmUpSub(_warmUp.steps.length),
            titleLive: false,
            fill: false,
            minScene: 190,
            // The syllables stand under their own steps, part of the
            // drawing: larger, they would run into each other.
            scene: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: SungScene(pattern: fiveNotes),
            ),
          ),
          const SizedBox(height: 12),
          Segmented<ChoirWarmUp>(
            key: const Key('choir_ex_warmup_length'),
            values: singerWarmUps,
            selected: _warmUp,
            label: (w) => text.minutesShort(w.minutes),
            onChanged: (w) => setState(() => _warmUp = w),
          ),
          const SizedBox(height: 12),
          start,
        ],
      ),
    );
  }
}
