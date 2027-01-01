import 'package:flutter/material.dart';

import '../../app/theme/resonia_theme.dart';
import '../../app/ui/stage_tone.dart';
import '../../domain/lang.dart';
import '../ui/kit.dart';
import '../ui/mascot_catalog.dart';
import '../ui/opening_rows.dart';
import 'today_steps.dart';

/// Today's exercises as rows that open in place (BUGUN-SATIR-01, the
/// direction the user chose on 2027-01-01). One row is open and says what
/// the exercise is, why it is on today and how to start it; the others wait
/// as one line each. What is done folds into a single green row, and the
/// day after stands at the end as the way into the plan.
class TodayRows extends StatefulWidget {
  const TodayRows({
    super.key,
    required this.steps,
    required this.done,
    required this.tomorrow,
    required this.onStart,
    required this.onDefer,
    required this.onPlan,
    this.onFree,
  });
  final List<TodayStep> steps;
  final List<bool> done;

  /// "Yarın: …", or null when the app cannot name it yet.
  final String? tomorrow;
  final void Function(int i) onStart;

  /// "Sona bırak": moves the exercise to the end of the day.
  final void Function(String id) onDefer;
  final VoidCallback onPlan;

  /// "Serbest çalış" once the day is done; null leaves the button out.
  final VoidCallback? onFree;

  @override
  State<TodayRows> createState() => _TodayRowsState();
}

class _TodayRowsState extends State<TodayRows> {
  /// The row the learner opened, by id; null follows the day.
  String? _picked;

  /// The day's own next exercise when [_picked] was set: once it moves on,
  /// the open row follows it again.
  String? _pickedAt;

  /// Whether the done list is open; null = open only on a finished day.
  bool? _doneOpen;

  final _dayDone = GlobalKey();

  @override
  void didUpdateWidget(TodayRows old) {
    super.didUpdateWidget(old);
    // Coming back from the day's last exercise: its card is the news.
    if (nextRequiredStep(old.steps, old.done) >= 0 &&
        nextRequiredStep(widget.steps, widget.done) < 0) {
      revealCard(() => _dayDone.currentContext);
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.steps, done = widget.done;
    final next = nextRequiredStep(steps, done);
    final nextId = next < 0 ? null : steps[next].id;
    final left = [
      for (var i = 0; i < steps.length; i++)
        if (!done[i]) i,
    ];
    final picked = _pickedAt == nextId ? _picked : null;
    final open = left.any((i) => steps[i].id == picked) ? picked : nextId;
    final finished = [
      for (var i = 0; i < steps.length; i++)
        if (done[i]) steps[i],
    ];
    return Column(
      key: const Key('daily_plan'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (next < 0) ...[
          _DayDoneCard(key: _dayDone, steps: finished, onFree: widget.onFree),
          const SizedBox(height: 10),
        ],
        for (final i in left)
          Padding(
            key: ValueKey('step_${steps[i].id}'),
            padding: const EdgeInsets.only(bottom: 10),
            child: _StepSection(
              step: steps[i],
              open: steps[i].id == open,
              onOpen: () => setState(() {
                _picked = steps[i].id;
                _pickedAt = nextId;
              }),
              onStart: () => widget.onStart(i),
              onDefer: canDefer(steps, done, i)
                  ? () {
                      setState(() => _picked = null);
                      widget.onDefer(steps[i].id);
                    }
                  : null,
            ),
          ),
        if (finished.isNotEmpty) ...[
          _DoneSection(
            steps: finished,
            open: _doneOpen ?? next < 0,
            onToggle: (open) => setState(() => _doneOpen = !open),
          ),
          const SizedBox(height: 4),
        ],
        _PlanRow(line: widget.tomorrow, onTap: widget.onPlan),
      ],
    );
  }
}

/// One exercise still to do: a line that opens, or the open card.
class _StepSection extends StatelessWidget {
  const _StepSection({
    required this.step,
    required this.open,
    required this.onOpen,
    required this.onStart,
    required this.onDefer,
  });
  final TodayStep step;
  final bool open;
  final VoidCallback onOpen;
  final VoidCallback onStart;
  final VoidCallback? onDefer;

  @override
  Widget build(BuildContext context) {
    final colors = step.tone.of(dark: TC.isDark);
    return OpeningBox(
      key: Key('route_${step.id}'),
      open: open,
      color: open ? colors.soft : TC.card,
      border: open ? colors.soft : TC.line,
      radius: open ? 28 : 22,
      child: open
          ? _OpenCard(
              step: step,
              colors: colors,
              onStart: onStart,
              onDefer: onDefer,
            )
          : _ClosedRow(step: step, colors: colors, onOpen: onOpen),
    );
  }
}

class _ClosedRow extends StatelessWidget {
  const _ClosedRow({
    required this.step,
    required this.colors,
    required this.onOpen,
  });
  final TodayStep step;
  final StageColors colors;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    expanded: false,
    label: '${step.title}. ${step.subtitle}',
    excludeSemantics: true,
    onTap: onOpen,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: Key('today_row_${step.id}'),
        onTap: () {
          tapHaptic(context);
          onOpen();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 66),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: colors.soft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(step.icon, size: 22, color: colors.ink),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(step.title, style: rowTitle),
                      const SizedBox(height: 2),
                      Text(step.subtitle, style: rowLine),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Ic.chevronDown, size: 21, color: TC.muted),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The open exercise, in its family's colours.
class _OpenCard extends StatelessWidget {
  const _OpenCard({
    required this.step,
    required this.colors,
    required this.onStart,
    required this.onDefer,
  });
  final TodayStep step;
  final StageColors colors;
  final VoidCallback onStart;
  final VoidCallback? onDefer;

  @override
  Widget build(BuildContext context) {
    final big = bigText(context);
    final picture = big ? null : _picture(context);
    final start = CardButton(
      key: const Key('today_begin'),
      label: tr('Başla', 'Start'),
      hint: step.title,
      icon: Ic.circlePlay,
      fill: colors.field,
      ink: TC.contrastOn(colors.field),
      onTap: onStart,
    );
    final later = onDefer == null
        ? null
        : CardButton(
            key: const Key('today_defer'),
            label: tr('Sona bırak', 'Leave for last'),
            hint: step.title,
            fill: TC.card,
            ink: colors.ink,
            small: true,
            onTap: onDefer!,
          );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 304),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(17, 15, 15, 15),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: picture == null ? 0 : 92,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (step.tag case final tag?)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    tag,
                                    key: const Key('today_tag'),
                                    style: TT.body.copyWith(
                                      color: colors.ink,
                                      height: 1.3,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              if (step.levelDays case final days?
                                  when days.isNotEmpty) ...[
                                const SizedBox(height: 9),
                                LevelDaysBar(
                                  key: const Key('today_level_bar'),
                                  days: days,
                                  fill: TC.isDark ? colors.ink : colors.field,
                                  track: TC.card,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (picture != null) ...[
                          const SizedBox(width: 8),
                          picture,
                        ],
                      ],
                    ),
                  ),
                  if (picture == null) const SizedBox(height: 10),
                  Semantics(
                    header: true,
                    child: Text(
                      step.title,
                      key: const Key('today_title'),
                      style: TT.display.copyWith(
                        fontSize: 25,
                        height: 1.2,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FactLine(
                    key: const Key('today_what'),
                    icon: step.icon,
                    text: step.what ?? step.subtitle,
                    ink: colors.ink,
                  ),
                  if (step.why case final why?)
                    FactLine(
                      key: const Key('today_why'),
                      icon: Ic.calendar,
                      text: why,
                      ink: colors.ink,
                    ),
                  if (step.note case final note?)
                    FactLine(
                      key: const Key('today_note'),
                      icon: Ic.info,
                      text: note,
                      ink: colors.ink,
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: later == null
                    ? start
                    : big
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [start, const SizedBox(height: 10), later],
                      )
                    : Row(
                        children: [
                          Expanded(child: start),
                          const SizedBox(width: 10),
                          SizedBox(width: 112, child: later),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The exercise's own picture, or the bird where there is none.
  Widget? _picture(BuildContext context) {
    final art = step.art;
    if (art == null) {
      return mascotEnabled(context)
          ? MascotView(_stepMascot(step.id), size: 92)
          : null;
    }
    final width = switch (art) {
      'breath' => 136.0,
      'voice' => 92.0,
      _ => 122.0,
    };
    return Image.asset(
      'assets/today/$art.webp',
      width: width,
      height: 88,
      fit: BoxFit.contain,
      alignment: Alignment.topRight,
      excludeFromSemantics: true,
    );
  }
}

/// The bird that fits a step without a picture of its own.
MascotState _stepMascot(String id) => switch (id) {
  'review' => MascotState.reading,
  'voice' => MascotState.listening,
  'echo' => MascotState.yourTurn,
  _ => MascotState.lessonStart,
};

/// The day's last card: every exercise the day asked for is done.
class _DayDoneCard extends StatelessWidget {
  const _DayDoneCard({super.key, required this.steps, required this.onFree});
  final List<TodayStep> steps;
  final VoidCallback? onFree;

  @override
  Widget build(BuildContext context) {
    final played = [for (final s in steps) ...s.played];
    final milestone = played.map((p) => p.milestone).nonNulls.lastOrNull;
    final count = steps.where((s) => !s.optional).length;
    return Container(
      constraints: const BoxConstraints(minHeight: 306),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      decoration: BoxDecoration(
        color: TC.streak,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // The trophy belongs to a measured, clean round; a day without
          // one ends with the bird that only marks progress.
          if (!bigText(context) && mascotEnabled(context))
            MascotView(
              played.any((p) => p.clean)
                  ? MascotState.celebrate
                  : MascotState.progress,
              size: 146,
            ),
          Column(
            children: [
              Semantics(
                header: true,
                child: Text(
                  tr('Bugünlük tamam', 'Done for today'),
                  key: const Key('today_title'),
                  textAlign: TextAlign.center,
                  style: TT.display.copyWith(
                    fontSize: 28,
                    height: 1.2,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                milestone ??
                    (count == 1
                        ? tr(
                            'Bugünün çalışmasını yaptın.',
                            'You did today’s exercise.',
                          )
                        : tr(
                            '$count çalışmanın hepsini yaptın.',
                            'You did all $count exercises.',
                          )),
                key: const Key('today_done_line'),
                textAlign: TextAlign.center,
                style: TT.body.copyWith(color: TC.ink),
              ),
            ],
          ),
          if (onFree != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: CardButton(
                key: const Key('today_free'),
                label: tr('Serbest çalış', 'Free practice'),
                icon: Ic.layoutGrid,
                fill: TC.card,
                ink: TC.onStreak,
                onTap: onFree!,
              ),
            ),
        ],
      ),
    );
  }
}

/// What was done today, in one green row that opens to the names. The word
/// is "yapıldı": whether an exercise is finished is said beside its name.
class _DoneSection extends StatelessWidget {
  const _DoneSection({
    required this.steps,
    required this.open,
    required this.onToggle,
  });
  final List<TodayStep> steps;
  final bool open;
  final void Function(bool open) onToggle;

  @override
  Widget build(BuildContext context) {
    // The same count as the page's own line: an optional one is only named.
    final n = steps.where((s) => !s.optional).length;
    final label = n == 0
        ? tr('İsteğe bağlı çalışma yapıldı', 'Optional exercise done')
        : tr(
            '$n çalışma yapıldı',
            n == 1 ? '1 exercise done' : '$n exercises done',
          );
    final time = ResoniaMotion.of(context, ResoniaMotion.medium);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: open,
          label: label,
          excludeSemantics: true,
          onTap: () => onToggle(open),
          child: Material(
            color: TC.greenSoft,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('today_done'),
              onTap: () {
                tapHaptic(context);
                onToggle(open);
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 16, 8),
                  child: Row(
                    children: [
                      Icon(Ic.circleCheckFilled, size: 28, color: TC.green),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          label,
                          style: rowTitle.copyWith(fontSize: 16),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: open ? 0.5 : 0,
                        duration: time,
                        child: Icon(Ic.chevronDown, size: 21, color: TC.green),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: time,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  key: const Key('today_done_list'),
                  padding: const EdgeInsets.fromLTRB(60, 8, 8, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final s in steps) ..._names(s)],
                  ),
                ),
        ),
      ],
    );
  }

  /// The step's name, or the programme exercises played for it, each with
  /// how it went.
  List<Widget> _names(TodayStep s) => [
    if (s.played.isEmpty)
      _name(
        s.doneTitle ?? s.title,
        s.optional ? tr('İsteğe bağlı', 'Optional') : null,
      )
    else
      for (final p in s.played) _name(p.title, p.status),
  ];

  Widget _name(String title, [String? status]) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TT.body.copyWith(color: TC.ink, height: 1.3)),
          if (status != null) Text(status, style: rowLine),
        ],
      ),
    ),
  );
}

/// The day after, and the way into the plan, the session length and the
/// routine. Always there, whether or not tomorrow can be named yet.
class _PlanRow extends StatelessWidget {
  const _PlanRow({required this.line, required this.onTap});
  final String? line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = TT.body.copyWith(color: TC.ink, height: 1.35);
    final text = line ?? tr('Plan ve günün süresi', 'Plan and session length');
    final colon = line == null ? -1 : text.indexOf(':');
    return Semantics(
      button: true,
      label: '$text. ${tr('Plan ve çalışma düzeni', 'Plan and routine')}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const Key('today_details'),
          borderRadius: BorderRadius.circular(22),
          onTap: () {
            tapHaptic(context);
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
              child: Row(
                children: [
                  Icon(Ic.calendar, size: 22, color: TC.muted),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: text.substring(0, colon + 1),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: text.substring(colon + 1)),
                        ],
                      ),
                      key: line == null ? null : const Key('today_tomorrow'),
                      style: style,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Ic.chevronRight, size: 20, color: TC.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
