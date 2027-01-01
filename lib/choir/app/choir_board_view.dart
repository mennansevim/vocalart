import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/resonia_theme.dart';
import '../../trainer/ui/kit.dart';
import '../data/choir_store.dart';
import '../domain/assignment.dart';
import '../domain/choir.dart';
import '../domain/choir_board.dart';
import '../domain/choir_identity.dart';
import '../domain/event.dart';
import '../domain/league.dart';
import 'assignment_screen.dart';
import 'choir_faces.dart';
import 'choir_home_cards.dart';
import 'choir_mode.dart' show ChoirListenTab;
import 'choir_scope.dart';
import 'choir_text.dart';
import 'events_screen.dart';
import 'home_text.dart';
import 'identity_text.dart';
import 'range_lines.dart';
import 'singer_face.dart';
import 'singer_screen.dart';

/// What the board knows of the choir's days: what is next, who answered,
/// which homework is open. Read by the board and by the pages behind it.
class ChoirNow {
  ChoirNow(ChoirStore store, this.choirId)
    : now = store.now,
      online = store.isOnline(choirId),
      members = store.singersOf(choirId) {
    final ahead = [
      for (final e in store.eventsOf(choirId))
        if (e.isUpcoming(now)) e,
    ];
    next = ahead.firstOrNull;
    concert = ahead
        .where((e) => e.kind == EventKind.concert && e != next)
        .firstOrNull;
    EventTurnout? answers(ChoirEvent? e) =>
        e == null || !online || members.isEmpty
        ? null
        : EventTurnout(e, members, store.rsvpsOf(e));
    turnout = answers(next);
    // Months ahead "nobody answered" is not news; the first answer is.
    forConcert = switch (answers(concert)) {
      final t? when t.all.silent < t.all.total => t,
      _ => null,
    };

    final given = store.assignmentsOf(choirId);
    final takes = [
      for (final s in store.submissions)
        if (s.choirId == choirId) s,
    ];
    homework = [
      for (final a in <Assignment>[
        for (final a in given)
          if (!a.isClosed && !a.isLate(now)) a,
        for (final a in given.reversed)
          if (!a.isClosed && a.isLate(now)) a,
      ])
        HomeworkState(a, members, takes, store.readyMarks),
    ];
    quiet = online
        ? quietSingers(
            singers: members,
            assignments: given,
            takes: takes,
            marks: store.readyMarks,
            now: now,
          )
        : const [];
    practice = {
      if (store.leagueOf(choirId)?.enabled ?? false)
        for (final s in partLeague(
          weeks: store.visibleWeeks(choirId),
          members: store.members,
          weekStart: weekStartOf(now),
        ))
          s.part: (days: s.averageDays, reporters: s.reporters),
    };
  }
  final String choirId;
  final DateTime now;

  /// Answers and takes reach the conductor only from an online choir.
  final bool online;
  final List<ChoirMember> members;
  late final ChoirEvent? next, concert;
  late final EventTurnout? turnout, forConcert;

  /// Every open assignment, the one due next first, late ones last.
  late final List<HomeworkState> homework;
  late final List<ChoirMember> quiet;
  late final Map<ChoirPart, ({double days, int reporters})> practice;
}

/// The choir at a glance (KORO-KIMLIK-01, KORO-PANO-SADE-01). A part is
/// picked under the faces, and the figures below answer for that part in
/// place: no page is opened to compare them. Then what is next and what
/// deserves a look.
class ChoirBoard extends StatefulWidget {
  const ChoirBoard({
    super.key,
    required this.choir,
    required this.identity,
    required this.requests,
    required this.push,
    required this.onRequests,
    required this.onSingers,
    required this.onVoices,
    required this.birthdayLine,
  });
  final Choir choir;
  final ChoirIdentity identity;

  /// People waiting to be let in.
  final int requests;
  final Future<void> Function(Widget) push;
  final VoidCallback onRequests, onSingers, onVoices;
  final String Function(RosterSinger, int days) birthdayLine;

  @override
  State<ChoirBoard> createState() => _ChoirBoardState();
}

class _ChoirBoardState extends State<ChoirBoard> {
  var _allConcerns = false;
  static const _shown = 3;

  /// The part the figures are about; null is the whole choir.
  ChoirPart? _picked;

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final c = widget.identity;
    final id = widget.choir.id;
    final push = widget.push;
    final now = ChoirNow(store, id);
    final queue = store.reviewQueue(id).length;
    // The last singer of a part may leave while it is picked.
    final part = c.parts.containsKey(_picked) ? _picked : null;

    if (c.singers.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.requests > 0) ...[
            RowGroup(children: [_requests(text)]),
            const SizedBox(height: 16),
          ],
          Text(text.noSingersYet, style: TT.body),
        ],
      );
    }

    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(top: 26),
      child: HomeSection(title),
    );

    final concerns = <(Widget, String, String, VoidCallback?)>[
      if ((now.next, now.turnout) case (final next?, final turnout?))
        for (final (part, left) in turnout.thin({
          for (final p in c.parts.keys)
            p: c.singers.where((s) => s.offApp && s.part == p).length,
        }))
          (
            PartMark(part),
            text.thinTurnout(next.title, part, left),
            text.thinTurnoutWhy,
            () => push(EventScreen(eventId: next.id)),
          ),
      if (now.quiet.isNotEmpty)
        (
          const HomeIcon(Ic.micOff),
          text.quiet(now.quiet.length),
          shortNames([for (final m in now.quiet) m.displayName], most: 6),
          _goTo([for (final m in now.quiet) m.userId]),
        ),
      for (final x in c.concerns)
        (
          _markOf(x),
          text.concern(x).$1,
          text.concern(x).$2,
          _goTo([if (x is NearerPart) x.singer.id]),
        ),
    ];
    final shown = _allConcerns || concerns.length <= _shown + 1
        ? concerns
        : concerns.take(_shown).toList();

    final offApp = c.singers
        .where((s) => s.offApp && (part == null || s.part == part))
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChoirFaces(
                singers: c.singers,
                choirId: id,
                lit: part,
                onSinger: (s) => _goTo([s.id])(),
              ),
              const SizedBox(height: 14),
              _PartPicker(
                parts: c.parts.values.toList(),
                total: c.singers.length,
                selected: part,
                onPick: (p) => setState(() => _picked = p),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _Tiles(_tiles(context, c, now, part)),
        if (offApp > 0 &&
            now.online &&
            (now.turnout != null || now.homework.isNotEmpty))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(text.offAppNotCounted(offApp), style: TT.small),
          ),

        section(text.comingUp),
        RowGroup(
          children: [
            if (now.next case final next?)
              _event(context, next)
            else
              GroupRow(
                key: const Key('board_no_event'),
                leading: const HomeIcon(Ic.calendarDays),
                title: text.noEventAhead,
                onTap: () => push(EventsScreen(choirId: id)),
              ),
            if (queue > 0)
              GroupRow(
                key: const Key('board_queue'),
                leading: const HomeIcon(Ic.headphones),
                title: text.takesToHear(queue),
                onTap: () => push(ChoirListenTab(choirId: id)),
              ),
            if (widget.requests > 0) _requests(text),
            // The nearest one; the singers' section lists the next ones.
            if (c.birthdays().firstOrNull case (final s, final days)?)
              GroupRow(
                key: Key('board_birthday_${s.id}'),
                leading: SingerFace(s, choirId: id),
                title: s.name,
                subtitle: '${text.birthday}: ${widget.birthdayLine(s, days)}',
                onTap: () => push(SingerScreen(choirId: id, singerId: s.id)),
              ),
            if (now.concert case final concert?) _event(context, concert),
          ],
        ),

        if (concerns.isNotEmpty) ...[
          section(text.toLookAt),
          RowGroup(
            children: [
              for (final (i, (mark, title, why, go)) in shown.indexed)
                GroupRow(
                  key: Key('concern_$i'),
                  leading: mark,
                  title: title,
                  titleMaxLines: null,
                  subtitle: why,
                  subtitleMaxLines: null,
                  onTap: go,
                ),
            ],
          ),
          if (shown.length < concerns.length)
            TextLink(
              text.showRest(concerns.length),
              key: const Key('concerns_all'),
              onTap: () => setState(() => _allConcerns = true),
            ),
        ],
      ],
    );
  }

  /// The figures of [part], or of everyone. What is not known is a dash.
  List<Widget> _tiles(
    BuildContext context,
    ChoirIdentity c,
    ChoirNow now,
    ChoirPart? part,
  ) {
    final text = CT.of(context);
    final summary = c.parts[part];
    final color = part == null ? TC.primary : partColors(part).fill;
    final track = part == null ? TC.primarySoft : partColors(part).soft;
    Widget bar(double value) => ExcludeSemantics(
      child: ProgressBar(value: value, color: color, track: track),
    );

    Widget turnoutTile(EventTurnout t) {
      final who = part == null ? t.all : t.part(part);
      return _Tile(
        key: const Key('tile_turnout'),
        label: text.sayComing(t.event.kind),
        value: who.total == 0 ? '–' : text.outOf(who.coming, who.total),
        below: who.total == 0 ? null : _TurnoutLine(who, color: color),
        onTap: () => widget.push(EventScreen(eventId: t.event.id)),
      );
    }

    Widget homeworkTile(HomeworkState h) {
      final asked = [
        for (final m in h.asked)
          if (part == null || m.part == part) m,
      ];
      final waiting = [
        for (final m in asked)
          if (!h.isDone(m)) m.displayName,
      ];
      final done = asked.length - waiting.length;
      final a = h.assignment;
      final due = a.dueAt == null
          ? text.noDue
          : text.dueLabel(now.now, a.dueAt!);
      final given = part == null || a.includes(part);
      return _Tile(
        key: const Key('tile_homework'),
        label: now.online ? text.sentHomework : text.nextAssignment,
        // Takes reach the conductor only online; without them the date counts.
        value: !now.online
            ? due
            : asked.isEmpty
            ? '–'
            : text.outOf(done, asked.length),
        bar: !now.online || asked.isEmpty ? null : bar(done / asked.length),
        note: [
          now.online ? '${a.title}, $due' : a.title,
          if (!given)
            text.notForPart
          else if (now.online) ...[
            if (part == null && h.ready > 0) text.saidReady(h.ready),
            // Names while they still help; "everyone" needs no list.
            if (waiting.isNotEmpty && waiting.length < asked.length)
              text.stillWaiting(shortNames(waiting, most: 2)),
          ],
        ].join('\n'),
        onTap: () => widget.push(AssignmentScreen(assignmentId: a.id)),
      );
    }

    Widget practiceTile() {
      final who = [
        for (final e in now.practice.entries)
          if (part == null || e.key == part) e.value,
      ];
      final n = who.fold(0, (sum, p) => sum + p.reporters);
      final days = n == 0
          ? null
          : who.fold(0.0, (sum, p) => sum + p.days * p.reporters) / n;
      return _Tile(
        key: const Key('tile_practice'),
        label: text.practiceDays,
        value: days == null ? '–' : text.decimal(days),
        bar: days == null ? null : bar(days / 7),
        note: text.whoShared(n),
      );
    }

    final people = summary?.count ?? c.singers.length;
    final flexible = c.flexible.length;
    final ages = [...?summary?.ages];
    if (part == null) ages.addAll(c.ages);
    return [
      if (now.turnout case final t?) turnoutTile(t),
      if (now.homework.firstOrNull case final h?) homeworkTile(h),
      if (now.practice.isNotEmpty) practiceTile(),
      if (part == null || summary == null)
        _Tile(
          key: const Key('tile_range'),
          label: text.rangeKnown,
          value: text.outOf(c.rangesKnown, people),
          bar: bar(c.rangesKnown / people),
          note: flexible == 0 ? null : text.flexibleCount(flexible),
          onTap: widget.onVoices,
        )
      else
        _Tile(
          key: const Key('tile_range'),
          label: text.vocalRange,
          value: switch (summary.anyone) {
            final a? => text.span(a.$1, a.$2),
            null => '–',
          },
          bar: RangeLine(
            colors: partColors(part),
            band: (part.voice.low, part.voice.high),
            faint: summary.anyone,
            solid: summary.everyone,
            height: 16,
          ),
          note: [
            if (summary.everyone case final e?)
              text.spanEveryone(text.span(e.$1, e.$2)),
            if (summary.spans.length < people)
              text.knownOf(summary.spans.length, people),
          ].join(' · '),
          onTap: widget.onVoices,
        ),
      _AgeTile(ages: ages..sort(), people: people, color: color),
    ];
  }

  /// One singer's own page, or the list when it is about several.
  VoidCallback _goTo(List<String> ids) => ids.length == 1
      ? () => widget.push(
          SingerScreen(choirId: widget.choir.id, singerId: ids.single),
        )
      : widget.onSingers;

  /// Which part or which singer a line is about, at a glance.
  Widget _markOf(Concern x) => switch (x) {
    SmallPart(:final part) ||
    NoAnchor(:final part) ||
    ThinEdge(:final part) => PartMark(part),
    UnevenParts(:final least) => PartMark(least),
    NearerPart(:final singer) => SingerFace(singer, choirId: widget.choir.id),
    YoungSingers() => const HomeIcon(Ic.userRound),
    OldRanges() => const HomeIcon(Ic.moveVertical),
  };

  Widget _requests(CT text) => GroupRow(
    key: const Key('board_requests'),
    leading: const HomeIcon(Ic.userPlus),
    title: text.joinRequestsWaiting(widget.requests),
    onTap: widget.onRequests,
  );

  Widget _event(BuildContext context, ChoirEvent e) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final m = MaterialLocalizations.of(context);
    final local = e.startsAt.toLocal();
    final when = text.eventHeadline(
      store.now,
      e,
      m.formatMediumDate(local),
      m.formatTimeOfDay(TimeOfDay.fromDateTime(local)),
    );
    final away = text.eventIn(store.now, e.startsAt);
    return GroupRow(
      key: Key('board_event_${e.id}'),
      leading: HomeIcon(
        e.kind == EventKind.concert ? Ic.music2 : Ic.calendarDays,
      ),
      title: e.title,
      titleMaxLines: null,
      // "Yarın 19.30" already says how far it is.
      subtitle: when.startsWith(away) ? when : '$when · $away',
      subtitleMaxLines: null,
      onTap: () => widget.push(EventScreen(eventId: e.id)),
    );
  }
}

/// "Ece, Nur, +3".
String shortNames(List<String> names, {required int most}) => [
  ...names.take(most),
  if (names.length > most) '+${names.length - most}',
].join(', ');

/// True when the words are so large that things stand under one another.
bool _large(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

/// Everyone, or one part: how many they are, and whom the figures are about.
class _PartPicker extends StatelessWidget {
  const _PartPicker({
    required this.parts,
    required this.total,
    required this.selected,
    required this.onPick,
  });
  final List<PartSummary> parts;
  final int total;
  final ChoirPart? selected;
  final ValueChanged<ChoirPart?> onPick;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    Widget option(ChoirPart? part, String name, int count) {
      final on = part == selected;
      final soft = part == null ? TC.primarySoft : partColors(part).soft;
      final ink = part == null ? TC.primary : partColors(part).ink;
      void pick() {
        tapHaptic(context);
        // A second tap on a part goes back to the whole choir.
        onPick(on ? null : part);
      }

      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: '$name, ${text.people(count)}',
          excludeSemantics: true,
          onTap: pick,
          child: GestureDetector(
            key: Key('pick_${part?.name ?? 'all'}'),
            behavior: HitTestBehavior.opaque,
            onTap: pick,
            child: AnimatedContainer(
              duration: ResoniaMotion.quick,
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 3),
              decoration: BoxDecoration(
                color: on ? soft : soft.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(14),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$count', style: TT.h3.copyWith(color: ink)),
                    Text(
                      name,
                      style: TT.small.copyWith(
                        color: on ? ink : null,
                        fontWeight: on ? FontWeight.w700 : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Row(
        children: [
          option(null, text.everyPart, total),
          for (final p in parts) option(p.part, text.partName(p.part), p.count),
        ],
      ),
    );
  }
}

/// Tiles two by two; the last one takes the width, and with large words
/// each of them does.
class _Tiles extends StatelessWidget {
  const _Tiles(this.tiles);

  /// The last is the wide one.
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final small = tiles.sublist(0, tiles.length - 1);
    final step = _large(context) ? 1 : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < small.length; i += step) ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (j, tile)
                    in small
                        .sublist(i, math.min(i + step, small.length))
                        .indexed) ...[
                  if (j > 0) const SizedBox(width: 10),
                  Expanded(child: tile),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        tiles.last,
      ],
    );
  }
}

/// One figure: what it is, how much, and a picture of it.
class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.label,
    required this.value,
    this.bar,
    this.note,
    this.below,
    this.onTap,
  });
  final String label, value;
  final Widget? bar, below;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(label, style: TT.small)),
              if (onTap != null)
                Icon(Ic.chevronRight, size: 16, color: TC.muted),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: TT.h2),
          ),
          if (bar != null) ...[const SizedBox(height: 8), bar!],
          if (below != null) ...[const SizedBox(height: 8), below!],
          if (note?.isNotEmpty ?? false) ...[
            const SizedBox(height: 8),
            Text(note!, style: TT.small),
          ],
        ],
      ),
    ),
  );
}

/// The average age with the people behind it, band by band.
class _AgeTile extends StatelessWidget {
  const _AgeTile({
    required this.ages,
    required this.people,
    required this.color,
  });

  /// Youngest first.
  final List<int> ages;
  final int people;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final n = ages.length;
    final counts = {
      for (final b in AgeBand.values)
        b: ages.where((a) => a >= b.low && a <= b.high).length,
    };
    final most = counts.values.fold(1, math.max);
    final figure = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text.averageAge, style: TT.small),
        const SizedBox(height: 4),
        Text(
          n == 0 ? '–' : text.decimal(ages.reduce((a, b) => a + b) / n),
          key: const Key('fact_age'),
          style: TT.h2,
        ),
        const SizedBox(height: 4),
        Text(
          n == 0
              ? text.noAges
              : [
                  n == 1 ? '${ages.first}' : '${ages.first}–${ages.last}',
                  if (n > 2) text.median(ages[(n - 1) ~/ 2], ages[n ~/ 2]),
                  if (n < people) text.ageFrom(n, people),
                ].join(' · '),
          style: TT.small,
        ),
      ],
    );
    final chart = Semantics(
      label: [
        for (final e in counts.entries)
          '${text.ageBand(e.key)}: ${text.people(e.value)}',
      ].join(', '),
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final e in counts.entries)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${e.value}',
                      style: TT.small.copyWith(
                        color: e.value == 0 ? TC.muted : TC.ink,
                        fontWeight: FontWeight.w700,
                      ),
                      textScaler: TextScaler.noScaling,
                    ),
                    const SizedBox(height: 3),
                    AnimatedContainer(
                      duration: ResoniaMotion.quick,
                      height: e.value == 0 ? 3 : 8 + 36 * e.value / most,
                      decoration: BoxDecoration(
                        color: e.value == 0 ? TC.line : color,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        switch (e.key) {
                          AgeBand.under18 => '<18',
                          AgeBand.from60 => '60+',
                          final b => '${b.low}–${b.high}',
                        },
                        style: TT.small.copyWith(fontSize: 11),
                        textScaler: TextScaler.noScaling,
                        softWrap: false,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    return AppCard(
      key: const Key('tile_age'),
      padding: const EdgeInsets.all(14),
      child: n == 0
          ? figure
          : _large(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [figure, const SizedBox(height: 14), chart],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(flex: 2, child: figure),
                const SizedBox(width: 12),
                Expanded(flex: 3, child: chart),
              ],
            ),
    );
  }
}

/// The colour of a figure or of a piece of a bar, beside its words.
class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 9,
    height: 9,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// Who said what about a rehearsal: one bar, then the same in words.
class _TurnoutLine extends StatelessWidget {
  const _TurnoutLine(this.turnout, {required this.color});
  final Color color;
  final PartTurnout turnout;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final parts = [
      (RsvpAnswer.coming, turnout.coming, color),
      (RsvpAnswer.maybe, turnout.maybe, color.withValues(alpha: 0.45)),
      (RsvpAnswer.notComing, turnout.notComing, TC.faint),
      (null, turnout.silent, TC.line),
    ].where((p) => p.$2 > 0).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, (_, n, color)) in parts.indexed) ...[
                    if (i > 0) const SizedBox(width: 2),
                    Expanded(
                      flex: n,
                      child: ColoredBox(color: color),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (answer, n, color) in parts)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Dot(color),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(text.turnout(answer, n), style: TT.small),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
