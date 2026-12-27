import 'package:flutter/material.dart';

import '../../domain/content/rhythm_concepts.dart';
import '../../features/rhythm_imitation/rhythm_imitation_screen.dart';
import '../../trainer/app/scope.dart';
import '../../trainer/koro/clap_rhythm.dart';
import '../../trainer/koro/exercise_catalog.dart';
import '../../trainer/koro/exercise_tab_parts.dart';
import '../../trainer/sing/sing_note_station_screen.dart';
import '../../trainer/ui/kit.dart';
import '../domain/choir.dart';
import '../domain/guided_blocks.dart';
import '../domain/guided_practice_blocks.dart';
import '../domain/pulse_measure.dart';
import 'choir_home_cards.dart' show HomeSection;
import 'choir_mode.dart';
import 'choir_routine_screen.dart';
import 'choir_scope.dart';
import 'choir_text.dart';
import 'guided_block_screen.dart';
import 'part_lesson_screen.dart';
import 'pulse_screen.dart';

/// What the choir's exercises tab opens, one row per exercise: the tab, its
/// group pages and the week card all take their rows from here, so there is
/// one way from an exercise to its screen. A row's icon wears the colour of
/// the family it leads to (TEMA-01).
class ChoirExerciseRows {
  ChoirExerciseRows(this.context, {required this.choirId, required this.part})
    : text = CT.of(context),
      _range = rangeLabel(TrainerScope.of(context).store),
      _byKey = {
        for (final e in exerciseEntries(context, part: part?.voice))
          if (e.key case ValueKey<String>(:final value)) value: e,
      };

  final BuildContext context;
  final String choirId;

  /// The singer's own part; null until the conductor sets it.
  final ChoirPart? part;
  final CT text;
  final String? _range;
  final Map<String, ExerciseEntry> _byKey;

  /// Existing screens the shared catalog does not list on their own: the
  /// voice side reaches them through its lessons (KORO-YIL-01 §10 step 2).
  static const _singleNote = 'single_note';
  static const _syncopation = 'syncopation';

  /// Catalog keys, guided blocks and pulse drills per group, in the order
  /// a session runs: get ready, voice, words, your part, ear, rhythm, cool
  /// down. Reading waits for staff rendering.
  static final groups = <(String, List<Object>)>[
    (
      'prepare',
      [
        bodyBlock,
        ...practiceBlocksOf(BlockArea.prepare),
        'lib_breath',
        strawBlock,
        sirenBlock,
        'lib_warmup',
      ],
    ),
    ('voice', practiceBlocksOf(BlockArea.voice)),
    ('diction', practiceBlocksOf(BlockArea.diction)),
    ('part', practiceBlocksOf(BlockArea.part)),
    (
      'ear',
      [
        _singleNote,
        'koro_melody_echo',
        'koro_voices',
        'koro_melodic_dictation',
        'koro_wrong_note',
      ],
    ),
    (
      'rhythm',
      [
        'koro_rhythm_echo',
        'koro_clap',
        PulseDrill.attack,
        PulseDrill.count,
        PulseDrill.inner,
        'koro_rhythm_dictation',
        _syncopation,
        ...practiceBlocksOf(BlockArea.rhythm),
      ],
    ),
    ('cooldown', [coolDownBlock]),
  ];

  static const icons = <String, IconData>{
    'prepare': Ic.wind,
    'voice': Ic.micVocal,
    'diction': Ic.speech,
    'part': Ic.users,
    'ear': Ic.ear,
    'rhythm': Ic.timer,
    'cooldown': Ic.moon,
  };

  static StageTone toneOf(String group) => switch (group) {
    'rhythm' => StageTone.rhythm,
    'ear' => StageTone.distance,
    _ => StageTone.voice,
  };

  static StageTone _blockTone(GuidedBlock b) =>
      b.area == BlockArea.rhythm ? StageTone.rhythm : StageTone.voice;

  String title(String group) => switch (group) {
    'prepare' => text.exPrepare,
    'voice' => text.exVoice,
    'diction' => text.exDiction,
    'part' => text.exPart,
    'ear' => text.exEar,
    'rhythm' => text.exRhythm,
    _ => text.exCoolDown,
  };

  /// How many rows [group]'s page has.
  int count(String group) => rows(group).length;

  static IconData _blockIcon(GuidedBlock b) => switch (b.id) {
    _ when b.area == BlockArea.rhythm => Ic.timer,
    'body' => Ic.user,
    'straw' => Ic.wind,
    'siren' => Ic.audioLines,
    'cooldown' => Ic.moon,
    _ => Ic.micVocal,
  };

  void push(Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<Object?>(builder: (_) => screen));

  ExerciseRow blockRow(GuidedBlock b) => plain(
    _blockIcon(b),
    text.blockTitle(b),
    text.blockSub(b),
    () => push(GuidedBlockScreen(block: b)),
    tone: _blockTone(b),
  );

  ExerciseRow partRow(ChoirPart p) => plain(
    Ic.micVocal,
    text.blockTitle(partBlock(p)),
    text.partLessonSub(partBlock(p).steps.length),
    () => push(PartLessonScreen(part: p, myPart: part)),
    tone: StageTone.voice,
  );

  /// The silent ready routine that opens a singing day.
  ExerciseRow routineRow(ChoirRoutine r, {String? title, String? subtitle}) =>
      plain(
        Ic.timer,
        title ?? text.routineTitle(r.minutes),
        subtitle ?? text.routineSub(r.items.length),
        () => push(ChoirRoutineScreen(routine: r, part: part)),
        tone: StageTone.voice,
      );

  /// Without a [tone] the row leads to choir work, not to an exercise, and
  /// keeps the app's own colour.
  ExerciseRow plain(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap, {
    String? tag,
    StageTone? tone,
  }) {
    final (fill, ink) = tone == null
        ? (TC.primarySoft, TC.primary)
        : familyTint(tone);
    return ExerciseRow(
      icon: icon,
      fill: fill,
      ink: ink,
      title: title,
      subtitle: subtitle,
      tag: tag == null ? null : text.caps(tag),
      onTap: onTap,
    );
  }

  ExerciseRow work(IconData icon, String title) => plain(
    icon,
    title,
    text.weekFromWork,
    () => push(ChoirWorkTab(choirId: choirId)),
  );

  /// The one way from an exercise to its screen; null when it has none
  /// here (the part card before a part is set).
  ExerciseRow? rowOf(Object item) => switch (item) {
    final GuidedBlock b => blockRow(b),
    final PulseDrill d => plain(
      d == PulseDrill.count ? Ic.hash : Ic.timer,
      pulseTitle(d),
      pulseSubtitle(d),
      () => push(ChoirPulseScreen(drill: d)),
      tag: d == PulseDrill.inner ? text.exExperimental : null,
      tone: StageTone.rhythm,
    ),
    _singleNote => plain(
      Ic.micVocal,
      text.exSingleNote,
      text.exSingleNoteSub,
      () => pushExercise(
        context,
        SingNoteStationScreen(category: text.exEar),
        deviceOnly: true,
      ),
      tag: text.exExperimental,
      tone: StageTone.voice,
    ),
    _syncopation => plain(
      Ic.pointer,
      text.exSyncopation,
      text.exSyncopationSub,
      () => push(
        RhythmImitationScreen(
          title: text.exSyncopation,
          patterns: [
            rhythmConceptPatterns.firstWhere(
              (p) => p.exercise.exercise.id == 'concept-syncopation',
            ),
          ],
          history: TrainerScope.read(context).history,
        ),
      ),
      tone: StageTone.rhythm,
    ),
    'range' => plain(
      Ic.ruler,
      text.exRangeTitle,
      text.exRangeSub(part == null ? null : text.partName(part!), _range),
      () => openRangeTest(context),
      tag: text.exExperimental,
      tone: StageTone.voice,
    ),
    'part' => part == null ? null : partRow(part!),
    'work_ladder' => work(Ic.layers, text.weekLadder),
    'work_duet' => work(Ic.users, text.weekDuet),
    'work_self_duet' => work(Ic.users, text.weekSelfDuet),
    'work_record' => work(Ic.headphones, text.weekRecord),
    final String s when s.startsWith('clap_') => plain(
      Ic.hand,
      text.weekClap,
      '',
      () => push(ClapRhythmScreen(lessonRhythmId: s.substring(5))),
      tone: StageTone.rhythm,
    ),
    final String s when s.startsWith('pulse_') => rowOf(
      PulseDrill.values.byName(s.substring(6)),
    ),
    _ when _byKey[item] != null => ExerciseRow.entry(
      _byKey[item]!,
      without: text.caps(text.exDraft),
    ),
    _ => switch (allGuidedBlocks.where((b) => b.id == item).firstOrNull) {
      final b? => blockRow(b),
      null => null,
    },
  };

  static String _id(Object item) => switch (item) {
    GuidedBlock(:final id) => id,
    PulseDrill(:final name) => 'pulse_$name',
    _ => '$item',
  };

  /// Every row of [group], in the order a session runs, with its id.
  List<(String, ExerciseRow)> rows(String group) => [
    if (group == 'prepare')
      for (final r in choirRoutines) (r.id, routineRow(r)),
    if (group == 'part') ...[
      ('range', rowOf('range')!),
      if (part case final p?) (partBlock(p).id, partRow(p)),
      // Women singing tenor work on both cards (KORO-YIL-01 §10/4).
      (
        'other_parts',
        plain(
          Ic.users,
          text.exOtherParts,
          text.exOtherPartsSub,
          _otherParts,
          tone: StageTone.voice,
        ),
      ),
    ],
    for (final (g, items) in groups)
      if (g == group)
        for (final item in items)
          if (rowOf(item) case final row?) (_id(item), row),
  ];

  void _otherParts() => push(
    ChoirPage(
      title: text.exOtherParts,
      crumb: ChoirScope.read(context).store.choir(choirId)?.name ?? '',
      children: [
        for (final p in ChoirPart.values)
          if (p != part) ...[
            HomeSection(text.partName(p)),
            KeyedSubtree(
              key: Key('choir_ex_${partBlock(p).id}'),
              child: partRow(p),
            ),
          ],
      ],
    ),
  );
}

/// One group's exercises on a page of their own.
class ChoirExerciseGroupScreen extends StatelessWidget {
  const ChoirExerciseGroupScreen({
    super.key,
    required this.choirId,
    required this.group,
  });
  final String choirId;
  final String group;

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final rows = ChoirExerciseRows(
      context,
      choirId: choirId,
      part: store.meIn(choirId)?.part,
    );
    return ChoirPage(
      title: rows.title(group),
      crumb: store.choir(choirId)?.name ?? '',
      children: [
        if (group == 'part' && rows.part == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              rows.text.exNoPart,
              key: const Key('choir_ex_no_part'),
              style: TT.body,
            ),
          ),
        for (final (id, row) in rows.rows(group))
          KeyedSubtree(key: Key('choir_ex_$id'), child: row),
      ],
    );
  }
}
