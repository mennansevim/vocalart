import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/lang.dart';
import '../app/scope.dart';
import '../domain/curriculum.dart';
import '../domain/trainers.dart';
import '../practice/practice_setup.dart';
import '../state/trainer_store.dart';
import '../stats/stats_tab.dart';
import '../ui/kit.dart';
import '../ui/opening_rows.dart';
import '../ui/soft_page.dart';
import 'lesson_flow.dart';

/// Opens a skill's page (its lessons, its settings and its figures).
Future<void> openSkill(BuildContext context, TrainerKind kind) => Navigator.of(
  context,
).push<void>(MaterialPageRoute(builder: (_) => SkillScreen(trainer: kind)));

/// Starts a skill's next lesson; the skill's page once every lesson is done.
/// [LessonFlow] shows the Premium lock itself, wherever it is opened from.
Future<void> openNextLesson(BuildContext context, TrainerKind kind) async {
  final next = TrainerScope.read(context).store.nextNode(kind);
  if (next == null) return openSkill(context, kind);
  await Navigator.of(
    context,
  ).push<bool>(MaterialPageRoute(builder: (_) => LessonFlow(node: next)));
}

/// One topic ("Nota", "Aralıklar"…; SERBEST-02, the drawing "Açılan
/// satırlar" the user approved on 2027-01-01): its stages ("Basamak") as
/// sections, the one the learner is in open with its lessons. The next
/// lesson is an open card; any other lesson that may be played opens into
/// one when tapped. Under them the learner's own settings and figures.
class SkillScreen extends StatefulWidget {
  const SkillScreen({super.key, required this.trainer});
  final TrainerKind trainer;
  @override
  State<SkillScreen> createState() => _SkillScreenState();
}

class _SkillScreenState extends State<SkillScreen> {
  /// The stage the learner opened (0 = they closed them all); null follows
  /// the next lesson.
  int? _stage;

  /// The lesson the learner opened; null follows the next one.
  String? _lesson;

  /// The next lesson when they picked: once it is done both follow again.
  String? _pickedAt;

  @override
  Widget build(BuildContext context) {
    final kind = widget.trainer;
    final store = TrainerScope.of(context).store;
    final path = trainerPaths[kind]!;
    final next = store.nextNode(kind);
    final here = next == null ? 0 : path.stageOf(next.id);
    final picked = _pickedAt == next?.id;
    final open = picked ? _stage ?? here : here;
    void page(Widget screen) => unawaited(
      Navigator.of(
        context,
      ).push<void>(MaterialPageRoute(builder: (_) => screen)),
    );
    return SoftPage(
      title: kind.shortTitle,
      children: [
        if (next == null) ...[const _AllDone(), const SizedBox(height: 10)],
        for (var s = 1; s <= path.stageOf(path.nodes.last.id); s++) ...[
          _StageSection(
            key: ValueKey(s),
            number: s,
            nodes: path.stageNodes(s),
            next: next,
            open: open == s,
            picked: picked ? _lesson : null,
            onToggle: () => setState(() {
              _stage = open == s ? 0 : s;
              _lesson = null;
              _pickedAt = next?.id;
            }),
            onPick: (id) => setState(() {
              _stage = s;
              _lesson = id;
              _pickedAt = next?.id;
            }),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 4),
        _LinkRow(
          key: const Key('skill_free'),
          label: tr('Kendin ayarla', 'Set it up yourself'),
          onTap: () => page(PracticeSetupScreen(trainer: kind)),
        ),
        const SizedBox(height: 10),
        _LinkRow(
          key: const Key('skill_stats'),
          label: tr('İstatistik', 'Statistics'),
          onTap: () => page(TrainerStatsScreen(trainer: kind)),
        ),
      ],
    );
  }
}

/// What a stage is about: the sounds it adds, or what it leads to when it
/// adds none.
String _stageTitle(List<LessonNode> nodes, {required bool wrap}) {
  String label(LessonNode n, String id) {
    final text = itemLabel(n.trainer, id, long: true);
    // "Tam 4'lü" stays on one line.
    return wrap ? text : text.replaceAll(' ', '\u00A0');
  }

  final adds = [
    for (final n in nodes)
      for (final id in n.newItems) label(n, id),
  ];
  return adds.isEmpty ? nodes.last.name : nameList(adds);
}

class _StageSection extends StatelessWidget {
  const _StageSection({
    super.key,
    required this.number,
    required this.nodes,
    required this.next,
    required this.open,
    required this.picked,
    required this.onToggle,
    required this.onPick,
  });
  final int number;
  final List<LessonNode> nodes;

  /// The path's next lesson, in this stage or another.
  final LessonNode? next;
  final bool open;
  final String? picked;
  final VoidCallback onToggle;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final colors = StageTone.distance.of(dark: TC.isDark);
    final done = nodes.where((n) => store.isComplete(n.id)).length;
    final here = nodes.any((n) => n.id == next?.id);
    final premium = nodes.any(store.isProLocked);
    final stage = tr('Basamak $number', 'Stage $number');
    bool playable(LessonNode n) =>
        !store.isProLocked(n) &&
        (store.isComplete(n.id) || n.id == next?.id || store.isUnlocked(n));
    final shown = nodes.any((n) => n.id == picked && playable(n))
        ? picked
        : next?.id;
    return OpeningSection(
      headerKey: Key('skill_stage_$number'),
      leading: done == nodes.length
          ? const SectionBadge(passed: true)
          : premium
          // D4: a Premium stage wears the crown, never the grey order lock.
          ? SectionBadge(key: Key('stage_premium_$number'), icon: Ic.crown)
          : here
          ? FamilyIcon(
              icon: trainerIcon(nodes.first.trainer),
              colors: (colors.soft, colors.ink),
              size: 36,
            )
          : SectionBadge(number: number),
      title: _stageTitle(nodes, wrap: bigText(context)),
      line: premium
          ? '$stage, Premium'
          : tr(
              '$stage, $done/${nodes.length} bitti',
              '$stage, $done/${nodes.length} done',
            ),
      outline: here ? (TC.isDark ? colors.lift : colors.field) : null,
      open: open,
      onToggle: onToggle,
      body: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final n in nodes)
              OpeningBox(
                key: ValueKey(n.id),
                open: n.id == shown,
                color: n.id == shown
                    ? colors.soft
                    : colors.soft.withValues(alpha: 0),
                border: Colors.transparent,
                borderWidth: 0,
                radius: n.id == shown ? 20 : 0,
                margin: n.id == shown
                    ? const EdgeInsets.fromLTRB(10, 2, 10, 6)
                    : EdgeInsets.zero,
                child: n.id == shown
                    ? _LessonCard(node: n, next: n.id == next?.id)
                    : _LessonRow(
                        node: n,
                        next: n.id == next?.id,
                        onOpen: playable(n)
                            ? () => onPick(n.id)
                            // The lock page says what Premium adds.
                            : store.isProLocked(n)
                            ? () => _openLesson(context, n)
                            : null,
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

void _openLesson(BuildContext context, LessonNode node) => unawaited(
  Navigator.of(
    context,
  ).push<bool>(MaterialPageRoute(builder: (_) => LessonFlow(node: node))),
);

/// A lesson as one line: done with its stars, open, or still closed.
class _LessonRow extends StatelessWidget {
  const _LessonRow({
    required this.node,
    required this.next,
    required this.onOpen,
  });
  final LessonNode node;
  final bool next;

  /// Null while the lessons before it are not done.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final progress = store.progressOf(node.id);
    final done = progress != null;
    final premium = store.isProLocked(node);
    final locked = onOpen == null;
    final consolidated =
        node.isGate && (store.gateEvidence(node.id)?.consolidated ?? false);
    final spoken = done
        ? [
            tr(
              'tamamlandı, ${progress.stars}/3 yıldız',
              'done, ${progress.stars} of 3 stars',
            ),
            if (consolidated)
              tr('iki ayrı günde doğrulandı', 'confirmed on two separate days'),
            if (progress.review) tr('tekrar önerilir', 'a review is suggested'),
          ].join(', ')
        : premium
        ? tr('Premium dersi, kilitli', 'Premium lesson, locked')
        : next
        ? tr('sıradaki ders', 'next lesson')
        : locked
        ? tr('kilitli', 'locked')
        : tr('açık', 'open');
    final state = done
        ? _LessonStars(node: node, progress: progress, badge: consolidated)
        : premium || locked
        ? null
        : Text(
            next ? tr('sırada', 'next') : tr('açık', 'open'),
            style: rowLine,
          );
    final name = Text(
      done ? node.learnedName : node.name,
      style: TT.body.copyWith(
        color: locked ? TC.muted : TC.ink,
        fontWeight: FontWeight.w500,
        height: 1.3,
      ),
    );
    return Semantics(
      container: true,
      button: !locked,
      enabled: !locked,
      expanded: locked || premium ? null : false,
      label: '${node.title}, $spoken',
      excludeSemantics: true,
      onTap: onOpen,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: locked
              ? null
              : () {
                  tapHaptic(context);
                  onOpen!();
                },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 7, 16, 7),
              child: Row(
                children: [
                  _LessonMark(
                    icon: done
                        ? Ic.check
                        : premium
                        ? Ic.crown
                        : node.kind == NodeKind.finalExam
                        ? Ic.trophy
                        : node.isGate
                        ? Ic.flag
                        : locked
                        ? Ic.lock
                        : Ic.play,
                    done: done,
                  ),
                  const SizedBox(width: 12),
                  if (bigText(context) && state != null)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [name, state],
                      ),
                    )
                  else ...[
                    Expanded(child: name),
                    if (state != null) ...[const SizedBox(width: 8), state],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small round mark in front of a lesson.
class _LessonMark extends StatelessWidget {
  const _LessonMark({required this.icon, required this.done});
  final IconData icon;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final fill = done ? TC.green : TC.primarySoft;
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: Icon(
        icon,
        size: done ? 18 : 15,
        color: done ? TC.contrastOn(fill) : TC.muted,
      ),
    );
  }
}

class _LessonStars extends StatelessWidget {
  const _LessonStars({
    required this.node,
    required this.progress,
    required this.badge,
  });
  final LessonNode node;
  final NodeProgress progress;

  /// A checkpoint passed on two separate days.
  final bool badge;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (progress.review) ...[
        Icon(Ic.rotateCcw, size: 15, color: TC.warn),
        const SizedBox(width: 6),
      ],
      if (badge) ...[
        Tooltip(
          message: tr(
            'iki ayrı günde doğrulandı',
            'confirmed on two separate days',
          ),
          child: Icon(
            Ic.badgeCheck,
            key: Key('gate_consolidated_${node.id}'),
            size: 16,
            color: TC.green,
          ),
        ),
        const SizedBox(width: 6),
      ],
      for (var s = 0; s < 3; s++)
        Icon(
          Ic.starFilled,
          size: 14,
          color: s < progress.stars ? TC.amber : TC.line,
        ),
    ],
  );
}

/// An opened lesson: what it asks, and the button that starts it.
class _LessonCard extends StatelessWidget {
  const _LessonCard({required this.node, required this.next});
  final LessonNode node;
  final bool next;

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final colors = StageTone.distance.of(dark: TC.isDark);
    final progress = store.progressOf(node.id);
    final name = progress == null ? node.name : node.learnedName;
    final path = trainerPaths[node.trainer]!;
    // A passed gate also completes every lesson before it.
    final ahead =
        node.isGate &&
        path.nodes
            .take(path.indexOf(node.id))
            .any((n) => !store.isComplete(n.id));
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(name, style: TT.display.copyWith(fontSize: 20)),
            ),
            const SizedBox(height: 10),
            FactLine(icon: Ic.ear, text: node.subtitle, ink: colors.ink),
            if (store.isProLocked(node))
              FactLine(
                icon: Ic.crown,
                text: tr('Premium ile açılır.', 'Opens with Premium.'),
                ink: colors.ink,
              )
            else if (ahead)
              FactLine(
                icon: Ic.flag,
                text: tr(
                  'Hazırsan şimdi dene: geçersen önceki dersler de tamamlanır.',
                  'Try it now if you are ready: passing it also completes the '
                      'lessons before it.',
                ),
                ink: colors.ink,
              )
            else if (progress?.review ?? false)
              FactLine(
                icon: Ic.rotateCcw,
                text: tr('Tekrar önerilir.', 'A review is suggested.'),
                ink: colors.ink,
              ),
            const SizedBox(height: 3),
            CardButton(
              key: Key(next ? 'skill_next' : 'skill_begin'),
              label: progress != null
                  ? tr('Yeniden çalış', 'Practise again')
                  : next && store.completedCount(node.trainer) > 0
                  ? tr('Devam et', 'Continue')
                  : tr('Başla', 'Start'),
              hint: name,
              icon: Ic.circlePlay,
              fill: colors.field,
              ink: TC.contrastOn(colors.field),
              onTap: () => _openLesson(context, node),
            ),
          ],
        ),
      ),
    );
  }
}

/// Every lesson of the topic is done.
class _AllDone extends StatelessWidget {
  const _AllDone();

  @override
  Widget build(BuildContext context) => Padding(
    key: const Key('skill_all_done'),
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
    child: Semantics(
      container: true,
      child: Text(
        tr(
          'Bütün dersleri bitirdin. İstediğini yeniden açabilir ya da aşağıdan '
              'kendin ayarlayabilirsin.',
          'You finished every lesson. Open any of them again, or set up your '
              'own practice below.',
        ),
        style: TT.body.copyWith(color: TC.body, height: 1.4),
      ),
    ),
  );
}

/// A line of its own that leads to another page.
class _LinkRow extends StatelessWidget {
  const _LinkRow({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      color: TC.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: TC.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          tapHaptic(context);
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TT.title.copyWith(fontSize: 16, color: TC.primary),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Ic.chevronRight, size: 19, color: TC.primary),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
