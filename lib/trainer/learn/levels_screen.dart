import 'package:flutter/material.dart';

import '../../app/ui/stage_tone.dart';
import '../../domain/lang.dart';
import '../app/scope.dart';
import '../domain/learning_package.dart';
import '../domain/step_review.dart';
import '../home/today_facts.dart';
import '../ranking/daily_challenge_view.dart' show openDailyChallenge;
import '../state/trainer_store.dart';
import '../ui/kit.dart';
import '../ui/opening_rows.dart';
import '../ui/soft_page.dart';
import 'level_facts.dart';
import 'level_path.dart';
import 'package_flow.dart';

/// The Seviyeler tab (SEKME-DORT-01; the drawing "Açılan satırlar" the user
/// approved on 2027-01-01): the levels behind the learner in one row, the
/// level they are on open with its exercises, the next one and the chapters
/// after it closed below. One section is open at a time.
///
/// Two cursors, never mixed. The *ladder* (the programme cursor without a
/// date) says which level the learner is on and draws the sections. The
/// store's own cursor says what comes next today, which on a review day is
/// an exercise of an earlier level: that one stands in a card of its own.
class LevelsScreen extends StatefulWidget {
  const LevelsScreen({super.key, this.asTab = false});

  /// Shown as a home tab: no back button, a profile button.
  final bool asTab;

  @override
  State<LevelsScreen> createState() => _LevelsScreenState();
}

class _LevelsScreenState extends State<LevelsScreen> {
  /// The section the learner opened ('' = they closed them all); null
  /// follows the ladder.
  String? _picked;

  /// The level the learner stood on when they picked: the tab stays alive
  /// under the others, so once that level is passed the next one opens.
  String? _pickedAt;

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final cursor = store.packageCursor;
    final ladder = programmeCursor(store.ledgerOf);
    final active = cursor != null;
    final current = active && !ladder.finished ? ladder.level : null;
    LevelState stateOf(PackageLevel l) =>
        levelStateOf(ladder, l, store.ledgerOf);
    final behind = <PackageLevel>[], ahead = <PackageLevel>[];
    for (final l in programmeLevels) {
      switch (stateOf(l)) {
        case LevelState.passed || LevelState.open:
          behind.add(l);
        case LevelState.locked:
          ahead.add(l);
        case LevelState.current:
          // Without the programme no level is being worked on.
          if (!active) ahead.add(l);
      }
    }
    final next = current == null ? null : ahead.firstOrNull;
    final at = current?.id ?? '';
    final open = _pickedAt == at && _picked != null
        ? _picked!
        : current == null
        ? ''
        : 'now';
    void toggle(String id) => setState(() {
      _picked = open == id ? '' : id;
      _pickedAt = at;
    });
    // What comes next today belongs to the level on screen, or to another.
    final here =
        cursor?.step != null &&
        !cursor!.programmeDone &&
        current?.id == cursor.level.id;

    final sections = <Widget>[
      if (!active) const PackageStartCard(),
      if (behind.isNotEmpty)
        _BehindSection(
          levels: behind,
          open: open == 'behind',
          onToggle: () => toggle('behind'),
        ),
      if (cursor != null && cursor.finished)
        const _FinishedCard()
      else if (cursor != null && !here)
        _ReviewCard(cursor: cursor),
      if (current != null)
        _CurrentSection(
          ladder: ladder,
          next: here ? cursor : null,
          open: open == 'now',
          onToggle: () => toggle('now'),
        ),
      if (next != null)
        _Section(
          key: Key('pkg_level_${next.number}'),
          leading: _Badge(number: next.number),
          title: next.title,
          line: tr(
            'Seviye ${current!.number} kontrolüyle açılır',
            'Opens with the Level ${current.number} check',
          ),
          semantics: tr(
            'Seviye ${next.number}: ${next.title}',
            'Level ${next.number}: ${next.title}',
          ),
          open: open == 'next',
          onToggle: () => toggle('next'),
          body: Padding(
            padding: EdgeInsets.fromLTRB(_indent(context), 0, 16, 14),
            child: Text(
              next.goal,
              style: TT.body.copyWith(color: TC.body, height: 1.4),
            ),
          ),
        ),
      for (final (package, levels) in _chapters(
        next == null ? ahead : ahead.skip(1),
      ))
        _Section(
          key: Key('pkg_chapter_${package.id}'),
          leading: const _Badge(),
          title: package.title,
          line: _levelRange(levels),
          open: open == package.id,
          onToggle: () => toggle(package.id),
          body: Padding(
            padding: EdgeInsets.fromLTRB(_indent(context), 0, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final l in levels)
                  Padding(
                    key: Key('pkg_locked_${l.number}'),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      '${l.number}. ${l.title}',
                      style: TT.body.copyWith(color: TC.muted, height: 1.35),
                    ),
                  ),
              ],
            ),
          ),
        ),
      if (!programmeComplete)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
          child: Text(
            comingLevelLine,
            key: const Key('pkg_coming'),
            style: rowLine,
          ),
        ),
      if (active)
        Center(
          child: TextLink(
            tr('Programı bırak', 'Leave the programme'),
            key: const Key('pkg_leave'),
            onTap: () => _leave(context, store),
          ),
        ),
    ];
    return SoftPage(
      title: tr('Seviyeler', 'Levels'),
      asTab: widget.asTab,
      children: [
        for (final (i, s) in sections.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          s,
        ],
      ],
    );
  }

  Future<void> _leave(BuildContext context, TrainerStore store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr('Programı bırak?', 'Leave the programme?')),
        content: Text(
          tr(
            'İlerlemen silinmez, buradan yeniden başlatabilirsin.',
            'Your progress is kept; you can start it again here.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(tr('Vazgeç', 'Cancel')),
          ),
          TextButton(
            key: const Key('pkg_leave_confirm'),
            onPressed: () => Navigator.pop(d, true),
            child: Text(tr('Bırak', 'Leave')),
          ),
        ],
      ),
    );
    if (ok == true) store.choosePackage(null);
  }
}

/// [levels] by the chapter (package) they belong to, in programme order.
List<(LearningPackage, List<PackageLevel>)> _chapters(
  Iterable<PackageLevel> levels,
) {
  final chapters = <(LearningPackage, List<PackageLevel>)>[];
  for (final l in levels) {
    final package = packageOfLevel(l);
    if (chapters.isEmpty || chapters.last.$1.id != package.id) {
      chapters.add((package, []));
    }
    chapters.last.$2.add(l);
  }
  return chapters;
}

/// "Seviye 9–11", or "Seviye 5" for one level.
String _levelRange(List<PackageLevel> levels) {
  final a = levels.first.number, b = levels.last.number;
  return a == b
      ? tr('Seviye $a', 'Level $a')
      : tr('Seviye $a–$b', 'Levels $a–$b');
}

/// Where an opened section's text starts: under the title, or at the edge
/// when large text needs the whole width.
double _indent(BuildContext context) => bigText(context) ? 12 : 60;

/// One section of the page: a header that opens and closes it, then [body].
class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.leading,
    required this.title,
    required this.line,
    this.semantics,
    required this.open,
    required this.onToggle,
    required this.body,
    this.current = false,
  });
  final Widget leading;
  final String title, line;

  /// The title for a screen reader, with what the badge shows.
  final String? semantics;
  final bool open;
  final VoidCallback onToggle;
  final Widget body;

  /// The level being worked on: a blue outline, and nothing else in blue.
  final bool current;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TT.h3.copyWith(height: 1.25, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(line, style: rowLine),
      ],
    );
    final arrow = Icon(
      open ? Ic.chevronUp : Ic.chevronDown,
      size: 21,
      color: TC.muted,
    );
    return OpeningBox(
      open: open,
      color: TC.card,
      border: current ? TC.primary : TC.line,
      borderWidth: current ? 2 : 1,
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            label: '${semantics ?? title}. $line',
            excludeSemantics: true,
            onTap: onToggle,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: () {
                  tapHaptic(context);
                  onToggle();
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 66),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
                    // Large text needs the whole width, or a long word breaks.
                    child: bigText(context)
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(children: [leading, const Spacer(), arrow]),
                              const SizedBox(height: 8),
                              text,
                            ],
                          )
                        : Row(
                            children: [
                              leading,
                              const SizedBox(width: 12),
                              Expanded(child: text),
                              const SizedBox(width: 8),
                              arrow,
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
          if (open) body,
        ],
      ),
    );
  }
}

/// The round mark in front of a section: a tick, the level's number, or
/// [icon] (a lock).
class _Badge extends StatelessWidget {
  const _Badge({
    this.number,
    this.passed = false,
    this.current = false,
    this.icon = Ic.lock,
  });
  final int? number;
  final bool passed, current;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final fill = passed
        ? TC.green
        : current
        ? TC.primary
        : TC.primarySoft;
    final ink = passed || current ? TC.contrastOn(fill) : TC.muted;
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: passed
          ? Icon(Ic.check, size: 22, color: ink)
          : number == null
          ? Icon(icon, size: 19, color: ink)
          : Text(
              '$number',
              textScaler: TextScaler.noScaling,
              style: TT.h3.copyWith(height: 1, color: ink),
            ),
    );
  }
}

/// The levels before the current one, each with its stars and a way back
/// into its exercises.
class _BehindSection extends StatelessWidget {
  const _BehindSection({
    required this.levels,
    required this.open,
    required this.onToggle,
  });
  final List<PackageLevel> levels;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    bool passed(PackageLevel l) =>
        store.ledgerOf(packageOfLevel(l).id).checkPassed(l.check.id);
    int stars(PackageLevel l) =>
        levelStars(l, store.ledgerOf(packageOfLevel(l).id), store.stepReviews);
    final n = levels.length;
    final done = levels.where(passed).length;
    final earned = levels.fold(0, (sum, l) => sum + stars(l));
    final starLine = tr(
      '${n * 3} yıldızdan $earned tanesi',
      '$earned of ${n * 3} stars',
    );
    // A learner may have started further on: a level behind them is only
    // called passed when its own check was.
    final title = done < n
        ? tr(
            'Önceki $n seviye',
            n == 1 ? 'The level before' : 'The $n levels before',
          )
        : n == programmeLevels.length
        ? tr('$n seviyenin hepsini geçtin', 'You passed all $n levels')
        : n == 1
        ? tr('İlk seviyeyi geçtin', 'You passed the first level')
        : tr('İlk $n seviyeyi geçtin', 'You passed the first $n levels');
    return _Section(
      key: const Key('pkg_behind'),
      leading: done < n
          ? const _Badge(icon: Ic.stairs)
          : const _Badge(passed: true),
      title: title,
      line: done < n
          ? tr('$done tanesini geçtin, $starLine', '$done passed, $starLine')
          : starLine,
      open: open,
      onToggle: onToggle,
      body: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final l in levels)
              _LevelRow(level: l, passed: passed(l), stars: stars(l)),
            Padding(
              padding: EdgeInsets.fromLTRB(_indent(context), 6, 16, 0),
              child: Text(starRule, style: rowLine),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the three stars of a level mean.
String get starRule => tr(
  'Yıldızlar: geçtin, pekiştirdin, $starLateDays gün sonra da temiz.',
  'Stars: passed, consolidated, still clean after $starLateDays days.',
);

/// One earlier level in the opened list; a tap opens its exercises.
class _LevelRow extends StatelessWidget {
  const _LevelRow({
    required this.level,
    required this.passed,
    required this.stars,
  });
  final PackageLevel level;
  final bool passed;
  final int stars;

  @override
  Widget build(BuildContext context) {
    void open() => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => LevelPage(level: level)));
    final name = Text(
      '${level.number}. ${level.title}',
      style: TT.body.copyWith(color: TC.ink, height: 1.3),
    );
    // Skipped over, its check not passed: open, and never called passed.
    final notPassed = tr('açık', 'open');
    final state = passed
        ? LevelStars(key: Key('pkg_stars_${level.number}'), stars: stars)
        : Text(notPassed, style: rowLine);
    return Semantics(
      button: true,
      label:
          '${tr('Seviye', 'Level')} ${level.number}: ${level.title}. '
          '${passed ? tr('3 yıldızdan $stars', '$stars of 3 stars') : notPassed}',
      excludeSemantics: true,
      onTap: open,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: Key('pkg_level_${level.number}'),
          onTap: () {
            tapHaptic(context);
            open();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: EdgeInsets.fromLTRB(_indent(context), 6, 16, 6),
              child: Row(
                children: [
                  if (bigText(context))
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [name, state],
                      ),
                    )
                  else ...[
                    Expanded(child: name),
                    const SizedBox(width: 8),
                    state,
                  ],
                  const SizedBox(width: 6),
                  Icon(Ic.chevronRight, size: 18, color: TC.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The level being worked on: its days as a bar, then its exercises.
class _CurrentSection extends StatelessWidget {
  const _CurrentSection({
    required this.ladder,
    required this.next,
    required this.open,
    required this.onToggle,
  });
  final PackageCursor ladder;

  /// Today's next exercise when it is one of this level's.
  final PackageCursor? next;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final level = ladder.level;
    final ledger = TrainerScope.of(context).store.ledgerOf(ladder.package.id);
    return _Section(
      key: const Key('pkg_now'),
      current: true,
      leading: _Badge(number: level.number, current: true),
      title: level.title,
      line: tr(
        'Her çalışma iki ayrı günde biter',
        'Each exercise takes two days',
      ),
      semantics: tr(
        'Seviye ${level.number}, şu an: ${level.title}',
        'Level ${level.number}, now: ${level.title}',
      ),
      open: open,
      onToggle: onToggle,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: LevelDaysBar(
              key: const Key('pkg_level_bar'),
              // The ladder's cursor: a review day's own stands elsewhere.
              days: levelCleanDays(ladder, ledger) ?? const [],
              fill: TC.primary,
              track: TC.primarySoft,
              full: true,
            ),
          ),
          LevelExercises(level: level, next: next),
        ],
      ),
    );
  }
}

/// The exercises of an open level as rows; one opens at a time into a card
/// that says what it asks and starts it. [next] is open by itself.
class LevelExercises extends StatefulWidget {
  const LevelExercises({super.key, required this.level, this.next});
  final PackageLevel level;
  final PackageCursor? next;

  @override
  State<LevelExercises> createState() => _LevelExercisesState();
}

class _LevelExercisesState extends State<LevelExercises> {
  /// The row the learner opened; null follows [LevelExercises.next].
  String? _picked;
  String? _pickedAt;

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final level = widget.level;
    final package = packageOfLevel(level);
    final ledger = store.ledgerOf(package.id);
    final next = widget.next;
    final at = '${level.id} ${next?.step?.id}';
    final picked = _pickedAt == at ? _picked : null;
    bool playable(PackageStep s) => !stepProgress(s, level, ledger).locked;
    final open = level.steps.any((s) => s.id == picked && playable(s))
        ? picked
        : next?.step?.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, s) in level.steps.indexed)
          _exercise(
            context,
            store: store,
            package: package,
            ledger: ledger,
            step: s,
            open: s.id == open,
            divided: i > 0 && s.id != open && level.steps[i - 1].id != open,
            onOpen: () => setState(() {
              _picked = s.id;
              _pickedAt = at;
            }),
          ),
      ],
    );
  }

  Widget _exercise(
    BuildContext context, {
    required TrainerStore store,
    required LearningPackage package,
    required PackageLedger ledger,
    required PackageStep step,
    required bool open,
    required bool divided,
    required VoidCallback onOpen,
  }) {
    final next = widget.next;
    final isNext = next?.step?.id == step.id;
    final colors = stepTone(step).of(dark: TC.isDark);
    return OpeningBox(
      key: Key('pkg_ex_${step.id}'),
      open: open,
      color: open ? colors.soft : colors.soft.withValues(alpha: 0),
      border: Colors.transparent,
      borderWidth: 0,
      radius: open ? 20 : 0,
      margin: open ? const EdgeInsets.fromLTRB(10, 0, 10, 6) : EdgeInsets.zero,
      child: open
          ? ExerciseCard(
              key: isNext ? const Key('pkg_hero') : null,
              buttonKey: Key(isNext ? 'pkg_continue' : 'pkg_begin'),
              step: step,
              title: exerciseName(step, ledger),
              why: isNext
                  ? packageReason(store, next!, ruleSaid: true)
                  : stepNote(store, step, ledger),
              onStart: () => openPackageStep(context, package, step),
            )
          : _ExerciseRow(
              step: step,
              name: step.isCheck
                  ? tr('Kontrol', 'Check')
                  : exerciseName(step, ledger),
              progress: stepProgress(step, widget.level, ledger),
              colors: colors,
              divided: divided,
              onOpen: onOpen,
            ),
    );
  }
}

/// The family an exercise is coloured by; a check belongs to none.
StageTone stepTone(PackageStep step) =>
    step.task == null ? StageTone.distance : taskTone(step.task!);

IconData _stepIcon(PackageStep step) =>
    step.task == null ? Ic.flag : skillIcon(step.task!.skill);

/// One exercise as a line: its name and how far it is.
class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    required this.step,
    required this.name,
    required this.progress,
    required this.colors,
    required this.divided,
    required this.onOpen,
  });
  final PackageStep step;
  final String name;
  final StepProgress progress;
  final StageColors colors;
  final bool divided;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final locked = progress.locked;
    final check = step.isCheck;
    final status = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            progress.text,
            style: rowLine.copyWith(color: progress.done ? TC.green : TC.muted),
          ),
        ),
        if (progress.done || locked) ...[
          const SizedBox(width: 6),
          Icon(
            locked ? Ic.lock : Ic.circleCheck,
            size: 18,
            color: locked ? TC.muted : TC.green,
          ),
        ],
      ],
    );
    final title = Text(
      name,
      style: TT.body.copyWith(
        color: locked ? TC.muted : TC.ink,
        fontWeight: FontWeight.w500,
        height: 1.3,
      ),
    );
    return Semantics(
      // A locked row has no action, and would melt into the text around it.
      container: true,
      button: !locked,
      expanded: locked ? null : false,
      label: '$name. ${progress.spoken}',
      excludeSemantics: true,
      onTap: locked ? null : onOpen,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: locked
              ? null
              : () {
                  tapHaptic(context);
                  onOpen();
                },
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.fromLTRB(14, 7, 16, 7),
            decoration: divided
                ? BoxDecoration(
                    border: Border(top: BorderSide(color: TC.line)),
                  )
                : null,
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: check ? TC.primarySoft : colors.soft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _stepIcon(step),
                      size: 18,
                      color: check ? TC.muted : colors.ink,
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (bigText(context))
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [title, status],
                      ),
                    )
                  else ...[
                    Expanded(child: title),
                    const SizedBox(width: 10),
                    // Wraps rather than squeezing the name out.
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth * .5),
                      child: status,
                    ),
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

/// An opened exercise in its family's colours: what it asks, why now, and
/// the button that starts it.
class ExerciseCard extends StatelessWidget {
  const ExerciseCard({
    super.key,
    required this.buttonKey,
    required this.step,
    required this.title,
    this.tag,
    this.why,
    required this.onStart,
  });
  final Key buttonKey;
  final PackageStep step;
  final String title;

  /// Above the title: where an exercise from another level belongs.
  final String? tag;
  final String? why;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final colors = stepTone(step).of(dark: TC.isDark);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (tag != null) ...[
              Text(
                tag!,
                style: TT.body.copyWith(
                  color: colors.ink,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Semantics(
              header: true,
              child: Text(title, style: TT.display.copyWith(fontSize: 20)),
            ),
            const SizedBox(height: 10),
            FactLine(
              icon: _stepIcon(step),
              text: step.subtitle,
              ink: colors.ink,
            ),
            if (why != null)
              FactLine(icon: Ic.calendar, text: why!, ink: colors.ink),
            const SizedBox(height: 3),
            CardButton(
              key: buttonKey,
              label: tr('Başla', 'Start'),
              hint: title,
              icon: Ic.circlePlay,
              fill: colors.field,
              ink: TC.contrastOn(colors.field),
              onTap: onStart,
            ),
          ],
        ),
      ),
    );
  }
}

/// Today's next exercise when it belongs to another level than the one
/// being worked on: a review comes before new work.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.cursor});
  final PackageCursor cursor;

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final step = cursor.step!;
    final n = cursor.level.number;
    final name = exerciseName(step, store.ledgerOf(cursor.package.id));
    final round = store.stepReviews.doneOn(dayKey(store.now)) + 1;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: stepTone(step).of(dark: TC.isDark).soft,
        borderRadius: BorderRadius.circular(24),
      ),
      child: ExerciseCard(
        key: const Key('pkg_hero'),
        buttonKey: const Key('pkg_continue'),
        step: step,
        title: cursor.spaced == null
            ? name
            : tr('Tekrar: $name', 'Review: $name'),
        tag: cursor.programmeDone
            ? tr(
                'Bugünün tekrarı $round/$spacedPerDayAfterProgramme, seviye $n',
                "Today's review $round/$spacedPerDayAfterProgramme, level $n",
              )
            : tr('Önce bir tekrar, seviye $n', 'A review first, level $n'),
        why: packageReason(store, cursor),
        onStart: () => openPackageStep(context, cursor.package, step),
      ),
    );
  }
}

/// Every level passed and today's reviews done.
class _FinishedCard extends StatelessWidget {
  const _FinishedCard();

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('pkg_hero'),
    padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
    decoration: BoxDecoration(
      color: TC.streak,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            comingLevelTitle,
            style: TT.display.copyWith(fontSize: 20),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          programmeComplete
              ? tr(
                  'Bugünkü tekrarların tamam. Yarın yeni tekrarlar gelir, '
                      'günün meydan okuması her gün yeni.',
                  'Today’s reviews are done. New ones come tomorrow, and a '
                      'new challenge every day.',
                )
              : comingLevelParagraph,
          style: TT.body.copyWith(color: TC.ink),
        ),
        const SizedBox(height: 14),
        CardButton(
          key: const Key('pkg_daily_challenge'),
          label: tr('Günün meydan okuması', "Today's challenge"),
          icon: Ic.zap,
          fill: TC.card,
          ink: TC.onStreak,
          onTap: () => openDailyChallenge(context),
        ),
      ],
    ),
  );
}

/// One earlier level on a page of its own: its goal, its stars and its
/// exercises, open for repeating.
class LevelPage extends StatelessWidget {
  const LevelPage({super.key, required this.level});
  final PackageLevel level;

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final ledger = store.ledgerOf(packageOfLevel(level).id);
    final cursor = store.packageCursor;
    return SoftPage(
      title: level.title,
      subtitle: tr('Seviye ${level.number}', 'Level ${level.number}'),
      children: [
        if (ledger.checkPassed(level.check.id)) ...[
          LevelStars(stars: levelStars(level, ledger, store.stepReviews)),
          const SizedBox(height: 10),
        ],
        Text(level.goal, style: TT.body.copyWith(color: TC.body)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: TC.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: TC.line),
          ),
          child: LevelExercises(
            level: level,
            // A re-check is not one of the level's own rows.
            next: cursor?.level.id == level.id && !cursor!.consolidation
                ? cursor
                : null,
          ),
        ),
      ],
    );
  }
}

/// For a learner who left the programme: the way back into it.
class PackageStartCard extends StatelessWidget {
  const PackageStartCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final levels = programmeLevels;
    final steps = levels.fold(0, (n, l) => n + l.steps.length);
    final ladder = programmeCursor(store.ledgerOf);
    final started = learningPackages.any((p) {
      final ledger = store.ledgerOf(p.id);
      return ledger.practice.isNotEmpty || ledger.checks.isNotEmpty;
    });
    return Container(
      key: const Key('pkg_start_card'),
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
      decoration: BoxDecoration(
        color: TC.primarySoft,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              started
                  ? tr('Programa dön', 'Back to the programme')
                  : tr('Programa başla', 'Start the programme'),
              style: TT.display.copyWith(fontSize: 20),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            started && !ladder.finished
                ? tr(
                    'Seviye ${ladder.level.number} seni bekliyor. İlerlemen '
                        'duruyor.',
                    'Level ${ladder.level.number} is waiting. Your progress '
                        'is kept.',
                  )
                : tr(
                    '${levels.length} seviye, $steps kısa çalışma. Ücretsiz.',
                    '${levels.length} levels, $steps short exercises. Free.',
                  ),
            style: TT.body.copyWith(color: TC.ink),
          ),
          const SizedBox(height: 14),
          CardButton(
            key: const Key('pkg_start'),
            label: started ? tr('Devam et', 'Continue') : tr('Başla', 'Start'),
            fill: TC.primary,
            ink: TC.contrastOn(TC.primary),
            onTap: () => _confirmStart(context, store),
          ),
        ],
      ),
    );
  }
}

/// One confirmation before a tap rearranges Today.
Future<void> _confirmStart(BuildContext context, TrainerStore store) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(tr('Program başlasın mı?', 'Start the programme?')),
      content: Text(
        tr(
          'Günlük dersin bu programdan gelir. Öbür dersler Serbest '
              'sekmesinde açık kalır; programı istediğin zaman '
              'bırakabilirsin.',
          'Your daily lesson comes from the programme. Your other lessons '
              'stay open in Free practice; you can leave the programme any '
              'time.',
        ),
      ),
      actions: [
        TextButton(
          key: const Key('pkg_start_cancel'),
          onPressed: () => Navigator.pop(d, false),
          child: Text(tr('Vazgeç', 'Cancel')),
        ),
        TextButton(
          key: const Key('pkg_start_confirm'),
          onPressed: () => Navigator.pop(d, true),
          child: Text(tr('Başlat', 'Start')),
        ),
      ],
    ),
  );
  if (ok == true) store.choosePackage(musicIntro.id, everyDay: true);
}
