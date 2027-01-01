import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../domain/choir.dart';
import '../domain/choir_board.dart';
import '../domain/choir_identity.dart';
import '../domain/event.dart';
import '../domain/league.dart';
import '../domain/singer_profile.dart';
import 'assignment_screen.dart';
import 'birthdays_screen.dart';
import 'choir_faces.dart';
import 'choir_home_cards.dart';
import 'choir_mode.dart' show ChoirListenTab;
import 'choir_scope.dart';
import 'choir_text.dart';
import 'events_screen.dart';
import 'home_text.dart';
import 'identity_text.dart';
import 'piece_fit_screen.dart';
import 'range_lines.dart';
import 'singer_face.dart';
import 'singer_screen.dart';

/// The whole choir on one page (KORO-KIMLIK-01): how many and how old, what
/// is next, what deserves a look, the parts side by side, homework and
/// works, then the detail. Every figure says how many people it comes from,
/// and every line opens the page it is about.
class ChoirBoard extends StatefulWidget {
  const ChoirBoard({
    super.key,
    required this.choir,
    required this.identity,
    required this.requests,
    required this.push,
    required this.pushNotes,
    required this.onRequests,
    required this.onSingers,
    required this.onWorks,
    required this.birthdayLine,
  });
  final Choir choir;
  final ChoirIdentity identity;

  /// People waiting to be let in.
  final int requests;
  final Future<void> Function(Widget) push, pushNotes;
  final VoidCallback onRequests, onSingers, onWorks;
  final String Function(RosterSinger, int days) birthdayLine;

  @override
  State<ChoirBoard> createState() => _ChoirBoardState();
}

class _ChoirBoardState extends State<ChoirBoard> {
  var _allConcerns = false, _allFlexible = false;

  /// Large parts shown whole.
  final _open = <ChoirPart?>{};
  static const _shown = 4;

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final c = widget.identity;
    final id = widget.choir.id;
    final push = widget.push;
    final now = store.now;
    final total = c.singers.length;
    // Answers and takes reach the conductor only from an online choir.
    final online = store.isOnline(id);
    final members = store.singersOf(id);

    final ahead = [
      for (final e in store.eventsOf(id))
        if (e.isUpcoming(now)) e,
    ];
    final next = ahead.firstOrNull;
    final concert = ahead
        .where((e) => e.kind == EventKind.concert && e != next)
        .firstOrNull;
    EventTurnout? answers(ChoirEvent? e) =>
        e == null || !online || members.isEmpty
        ? null
        : EventTurnout(e, members, store.rsvpsOf(e));
    final turnout = answers(next);
    // Months ahead "nobody answered" is not news; the first answer is.
    final forConcert = switch (answers(concert)) {
      final t? when t.all.silent < t.all.total => t,
      _ => null,
    };

    final given = store.assignmentsOf(id);
    final takes = [
      for (final s in store.submissions)
        if (s.choirId == id) s,
    ];
    final open = [
      for (final a in given)
        if (!a.isClosed && !a.isLate(now)) a,
      for (final a in given.reversed)
        if (!a.isClosed && a.isLate(now)) a,
    ];
    final homework = [
      for (final a in open.take(3))
        HomeworkState(a, members, takes, store.readyMarks),
    ];
    final quiet = online
        ? quietSingers(
            singers: members,
            assignments: given,
            takes: takes,
            marks: store.readyMarks,
            now: now,
          )
        : const <ChoirMember>[];
    final queue = store.reviewQueue(id).length;
    final soon = c.birthdays();

    if (total == 0) {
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
    Widget helper(String words) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(words, style: TT.small),
    );

    final concerns = <(Widget, String, String, VoidCallback?)>[
      if (turnout != null)
        for (final (part, left) in turnout.thin({
          for (final p in c.parts.keys)
            p: c.singers.where((s) => s.offApp && s.part == p).length,
        }))
          (
            PartMark(part),
            text.thinTurnout(next!.title, part, left),
            text.thinTurnoutWhy,
            () => push(EventScreen(eventId: next.id)),
          ),
      if (quiet.isNotEmpty)
        (
          const HomeIcon(Ic.micOff),
          text.quiet(quiet.length),
          _names([for (final m in quiet) m.displayName], most: 6),
          _goTo([for (final m in quiet) m.userId]),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChoirFaces(
                singers: c.singers,
                choirId: id,
                onSinger: (s) => _goTo([s.id])(),
              ),
              const SizedBox(height: 18),
              _Figures([
                for (final part in c.parts.values)
                  _Figure(
                    key: Key('balance_${part.part.name}'),
                    value: '${part.count}',
                    label: text.partName(part.part),
                    dot: partColors(part.part).fill,
                  ),
                if (c.withoutPart.isNotEmpty)
                  _Figure(
                    value: '${c.withoutPart.length}',
                    label: text.gapPart,
                    dot: partColors(null).fill,
                  ),
              ]),
              Divider(height: 1, color: TC.line),
              _Figures([
                _Figure(
                  key: const Key('fact_age'),
                  value: c.averageAge == null
                      ? '–'
                      : text.decimal(c.averageAge!),
                  label: text.averageAge,
                  note: c.ages.isEmpty || c.ages.length == total
                      ? null
                      : text.ageFrom(c.ages.length, total),
                ),
                _Figure(
                  key: const Key('fact_ranges'),
                  value: text.outOf(c.rangesKnown, total),
                  label: text.rangesKnown,
                ),
              ]),
            ],
          ),
        ),

        section(text.comingUp),
        RowGroup(
          children: [
            if (next == null)
              GroupRow(
                key: const Key('board_no_event'),
                leading: const HomeIcon(Ic.calendarDays),
                title: text.noEventAhead,
                onTap: () => push(EventsScreen(choirId: id)),
              )
            else
              _event(context, next, turnout),
            if (concert != null) _event(context, concert, forConcert),
            for (final (s, days) in soon.take(2))
              GroupRow(
                key: Key('board_birthday_${s.id}'),
                leading: SingerFace(s, choirId: id),
                title: s.name,
                subtitle: '${text.birthday}: ${widget.birthdayLine(s, days)}',
                onTap: () => push(SingerScreen(choirId: id, singerId: s.id)),
              ),
            if (queue > 0)
              GroupRow(
                key: const Key('board_queue'),
                leading: const HomeIcon(Ic.headphones),
                title: text.takesToHear(queue),
                onTap: () => push(ChoirListenTab(choirId: id)),
              ),
            if (widget.requests > 0) _requests(text),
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

        ..._parts(context, c, turnout, homework.firstOrNull, online, section),

        section(text.rosterTab),
        _everyone(context, c),

        if (homework.isNotEmpty) ...[
          section(text.homework),
          RowGroup(
            children: [for (final h in homework) _homework(context, h, online)],
          ),
          if (open.length > homework.length)
            helper(text.moreHomework(open.length - homework.length)),
        ],

        section(text.fitTab),
        PieceFitList(choirId: id, most: 3),
        if (store.workRepo.of(id).length > 3)
          TextLink(
            text.allWorks(store.workRepo.of(id).length),
            key: const Key('board_works'),
            onTap: widget.onWorks,
          ),

        ..._ranges(context, c, section, helper),
        ..._people(context, c, members, section),
        ..._ages(context, c, section, helper),
        ..._strengths(context, c, section, helper),
        ..._gaps(context, c, section),
        const SizedBox(height: 22),
        Text(text.notesStay, style: TT.small, textAlign: TextAlign.center),
      ],
    );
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

  Widget _event(BuildContext context, ChoirEvent e, EventTurnout? turnout) {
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
    final all = turnout?.all;
    return _BoardRow(
      key: Key('board_event_${e.id}'),
      leading: HomeIcon(
        e.kind == EventKind.concert ? Ic.music2 : Ic.calendarDays,
      ),
      title: e.title,
      // "Yarın 19.30" already says how far it is.
      subtitle: when.startsWith(away) ? when : '$when · $away',
      onTap: () => widget.push(EventScreen(eventId: e.id)),
      below: all == null ? null : _TurnoutLine(all),
    );
  }

  Widget _homework(BuildContext context, HomeworkState h, bool online) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final a = h.assignment;
    final waiting = h.waiting;
    return _BoardRow(
      key: Key('board_homework_${a.id}'),
      title: a.title,
      subtitle: a.dueAt == null
          ? text.noDue
          : text.dueLabel(store.now, a.dueAt!),
      onTap: () => widget.push(AssignmentScreen(assignmentId: a.id)),
      below: !online || h.asked.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeSemantics(
                  child: ProgressBar(
                    value: h.done / h.asked.length,
                    color: TC.primary,
                    track: TC.primarySoft,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  [
                    [
                      text.homeworkDone(h.done, h.asked.length),
                      if (h.ready > 0) text.saidReady(h.ready),
                    ].join(' · '),
                    // Names while they still help; "everyone" needs no list.
                    if (waiting.isNotEmpty && waiting.length < h.asked.length)
                      text.stillWaiting(
                        _names([
                          for (final m in waiting) m.displayName,
                        ], most: 4),
                      ),
                  ].join('\n'),
                  style: TT.small,
                ),
              ],
            ),
    );
  }

  List<Widget> _parts(
    BuildContext context,
    ChoirIdentity c,
    EventTurnout? turnout,
    HomeworkState? homework,
    bool online,
    Widget Function(String) section,
  ) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final parts = c.parts.values.toList();
    if (parts.isEmpty) {
      return [section(text.parts), Text(text.noParts, style: TT.body)];
    }
    final days = {
      if (store.leagueOf(widget.choir.id)?.enabled ?? false)
        for (final s in partLeague(
          weeks: store.visibleWeeks(widget.choir.id),
          members: store.members,
          weekStart: weekStartOf(store.now),
        ))
          s.part: s,
    };
    final rows = <(String, List<_Cell?>)>[
      if (c.ages.isNotEmpty)
        (
          text.averageAge,
          [
            for (final p in parts)
              p.averageAge == null
                  ? null
                  : (text.decimal(p.averageAge!), text.people(p.ages.length)),
          ],
        ),
      if (turnout != null)
        (
          text.sayComing(turnout.event.kind),
          [
            for (final p in parts)
              if (turnout.part(p.part) case final t)
                t.total == 0 ? null : (text.outOf(t.coming, t.total), null),
          ],
        ),
      if (online && homework != null)
        (
          text.sentHomework,
          [
            for (final p in parts)
              switch (homework.part(p.part)) {
                null || (_, 0) => null,
                (final done, final asked) => (text.outOf(done, asked), null),
              },
          ],
        ),
      if (days.isNotEmpty)
        (
          text.practiceDays,
          [
            for (final p in parts)
              if (days[p.part] case final d?)
                (text.decimal(d.averageDays), text.people(d.reporters))
              else
                null,
          ],
        ),
    ];
    final offApp = c.singers.where((s) => s.offApp).length;
    final notes = [
      if (days.isNotEmpty) text.practiceHelp,
      if (offApp > 0 && online && (turnout != null || homework != null))
        text.offAppNotCounted(offApp),
    ];
    if (rows.isEmpty) return const [];
    return [
      section(text.parts),
      AppCard(
        child: _PartTable(
          key: const Key('board_parts'),
          parts: parts,
          rows: rows,
        ),
      ),
      if (notes.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(notes.join(' '), style: TT.small),
        ),
    ];
  }

  /// Everyone by name on this page, part by part, with the age and the range
  /// where they are known. A large part opens in place.
  Widget _everyone(BuildContext context, ChoirIdentity c) {
    final groups = [
      for (final part in [...ChoirPart.values, null])
        (
          part,
          [
            for (final s in c.singers)
              if (s.part == part) s,
          ],
        ),
    ].where((g) => g.$2.isNotEmpty);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (part, who)) in groups.indexed) ...[
            if (i > 0) Divider(height: 18, color: TC.line),
            _Section(
              key: Key('everyone_${part?.name ?? 'none'}'),
              part: part,
              singers: who,
              choirId: widget.choir.id,
              now: c.now,
              open: _open.contains(part),
              onOpen: () => setState(() => _open.add(part)),
              onSinger: (s) => _goTo([s.id])(),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _ranges(
    BuildContext context,
    ChoirIdentity c,
    Widget Function(String) section,
    Widget Function(String) helper,
  ) {
    final text = CT.of(context);
    final flexible = c.flexible;
    final some = _allFlexible || flexible.length <= _shown + 1
        ? flexible
        : flexible.take(_shown).toList();
    return [
      section(text.partRanges),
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
        helper(text.rangeLimits),
        section(text.twoPartsTitle),
        if (flexible.isEmpty)
          Text(text.twoPartsEmpty, style: TT.body)
        else ...[
          RowGroup(
            children: [
              for (final (s, parts) in some)
                GroupRow(
                  key: Key('two_${s.id}'),
                  leading: SingerFace(s, choirId: widget.choir.id),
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
                  onTap: _goTo([s.id]),
                ),
            ],
          ),
          if (some.length < flexible.length)
            TextLink(
              text.showAllSingers(flexible.length),
              key: const Key('two_all'),
              onTap: () => setState(() => _allFlexible = true),
            ),
          helper(text.twoPartsHelp),
        ],
      ],
    ];
  }

  /// Whom to turn to: section leaders, soloists, players, and the new ones.
  List<Widget> _people(
    BuildContext context,
    ChoirIdentity c,
    List<ChoirMember> members,
    Widget Function(String) section,
  ) {
    final text = CT.of(context);
    final fresh = {for (final m in newSingers(members, c.now)) m.userId};
    String name(RosterSinger s) => s.name;
    final rows = [
      (
        text.leaders,
        c.singers.where((s) => s.leads).toList(),
        (RosterSinger s) => '${s.name} (${text.partName(s.part!)})',
      ),
      (
        text.solo,
        c.singers.where((s) => s.profile?.solo ?? false).toList(),
        name,
      ),
      (
        text.players,
        c.singers
            .where((s) => s.profile?.instrument.trim().isNotEmpty ?? false)
            .toList(),
        (RosterSinger s) => '${s.name} (${s.profile!.instrument.trim()})',
      ),
      // A choir that has just begun is all new: nothing to point at.
      (
        text.newSingers,
        fresh.length * 2 > c.singers.length
            ? const <RosterSinger>[]
            : c.singers.where((s) => fresh.contains(s.id)).toList(),
        name,
      ),
    ].where((r) => r.$2.isNotEmpty);
    if (rows.isEmpty) return const [];
    return [
      section(text.peopleTitle),
      RowGroup(
        children: [
          for (final (title, who, label) in rows)
            GroupRow(
              title: title,
              subtitle: _names(who.map(label).toList(), most: 8),
              subtitleMaxLines: null,
              trailing: FaceStack(who, choirId: widget.choir.id),
              onTap: _goTo([for (final s in who) s.id]),
            ),
        ],
      ),
    ];
  }

  List<Widget> _ages(
    BuildContext context,
    ChoirIdentity c,
    Widget Function(String) section,
    Widget Function(String) helper,
  ) {
    final text = CT.of(context);
    final bands = c.ageBands;
    final most = bands.values.fold(0, (m, n) => n > m ? n : m);
    return [
      section(text.ages),
      if (c.ages.isEmpty)
        Text(text.noAges, style: TT.body)
      else ...[
        AppCard(
          child: Column(
            children: [
              for (final e in bands.entries)
                _CountBar(
                  label: text.ageBand(e.key),
                  value: e.value,
                  most: most,
                ),
            ],
          ),
        ),
        helper(text.ageLine(c.ages.first, c.ages.last, c.medianAge!)),
      ],
    ];
  }

  List<Widget> _strengths(
    BuildContext context,
    ChoirIdentity c,
    Widget Function(String) section,
    Widget Function(String) helper,
  ) {
    final text = CT.of(context);
    final parts = c.parts.values.toList();
    final judged = [
      for (final s in SingerSkill.values)
        if (parts.any((p) => p.strongIn(s).$2 > 0)) s,
    ];
    return [
      section(text.strengths),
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
        helper(text.strengthsHelp),
      ],
    ];
  }

  List<Widget> _gaps(
    BuildContext context,
    ChoirIdentity c,
    Widget Function(String) section,
  ) {
    final text = CT.of(context);
    final gaps = [
      (text.gapPart, c.withoutPart, widget.onSingers),
      (text.gapRange, c.withoutRange, widget.onSingers),
      (
        text.gapBirthday,
        c.withoutBirthday,
        () {
          widget.pushNotes(BirthdaysScreen(choirId: widget.choir.id));
        },
      ),
      (text.gapSkills, c.withoutSkills, widget.onSingers),
    ].where((g) => g.$2.isNotEmpty);
    if (gaps.isEmpty) return const [];
    return [
      section(text.gaps),
      RowGroup(
        children: [
          for (final (title, people, go) in gaps)
            GroupRow(
              key: Key('gap_$title'),
              title: title,
              subtitle: people.length == c.singers.length
                  ? text.everybody
                  : _names([for (final s in people) s.name], most: 6),
              trailing: Text('${people.length}', style: TT.label),
              onTap: go,
            ),
        ],
      ),
    ];
  }
}

/// "Ece, Nur, +3".
String _names(List<String> names, {required int most}) => [
  ...names.take(most),
  if (names.length > most) '+${names.length - most}',
].join(', ');

/// Figures side by side; under one another when the text is large.
class _Figures extends StatelessWidget {
  const _Figures(this.figures);
  final List<_Figure> figures;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(children: figures),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final f in figures) Expanded(child: f)],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    super.key,
    required this.value,
    required this.label,
    this.note,
    this.dot,
  });
  final String value, label;
  final String? note;

  /// The part's colour beside its name.
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final name = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot != null) ...[_Dot(dot!), const SizedBox(width: 5)],
        Flexible(child: Text(label, style: TT.small)),
      ],
    );
    return MergeSemantics(
      child: large
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        name,
                        if (note != null) Text(note!, style: TT.small),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(value, style: TT.h3),
                ],
              ),
            )
          : Column(
              children: [
                Text(value, style: TT.h3),
                const SizedBox(height: 2),
                name,
                if (note != null) Text(note!, style: TT.small),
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

/// A row of the board with a picture of its numbers under the words; the
/// whole of it is one button.
class _BoardRow extends StatelessWidget {
  const _BoardRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.leading,
    this.below,
  });
  final String title, subtitle;
  final VoidCallback onTap;
  final Widget? leading, below;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () {
            tapHaptic(context);
            onTap();
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GroupRow(
                leading: leading,
                title: title,
                titleMaxLines: null,
                subtitle: subtitle,
                subtitleMaxLines: null,
                trailing: Icon(Ic.chevronRight, size: 18, color: TC.muted),
              ),
              if (below != null)
                Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    leading == null ? 12 : 60,
                    0,
                    14,
                    14,
                  ),
                  child: below,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Who said what about a rehearsal: one bar, then the same in words.
class _TurnoutLine extends StatelessWidget {
  const _TurnoutLine(this.turnout);
  final PartTurnout turnout;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final parts = [
      (RsvpAnswer.coming, turnout.coming, TC.primary),
      (RsvpAnswer.maybe, turnout.maybe, TC.primary.withValues(alpha: 0.45)),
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

/// One part's singers by face and name.
class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.part,
    required this.singers,
    required this.choirId,
    required this.now,
    required this.open,
    required this.onOpen,
    required this.onSinger,
  });
  final ChoirPart? part;
  final List<RosterSinger> singers;
  final String choirId;
  final DateTime now;
  final bool open;
  final VoidCallback onOpen;
  final ValueChanged<RosterSinger> onSinger;

  /// Three rows of three, less one place for "and the rest".
  static const _most = 9;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final shown = open || singers.length <= _most
        ? singers
        : singers.take(_most - 1).toList();
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    Widget tile(
      Key key,
      Widget face,
      String name,
      String known,
      VoidCallback go,
    ) => InkWell(
      key: key,
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        tapHaptic(context);
        go();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Column(
          children: [
            face,
            const SizedBox(height: 6),
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TT.small.copyWith(
                color: TC.ink,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
            if (known.isNotEmpty)
              Text(
                known,
                textAlign: TextAlign.center,
                style: TT.small.copyWith(height: 1.3),
              ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Semantics(
            header: true,
            child: Text(
              '${part == null ? text.gapPart : text.partName(part!)}'
              ' · ${singers.length}',
              style: TT.title.copyWith(color: partColors(part).ink),
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, box) {
            final columns = large ? 2 : math.max(3, box.maxWidth ~/ 130);
            final width = box.maxWidth / columns;
            return Wrap(
              children: [
                for (final s in shown)
                  SizedBox(
                    width: width,
                    child: tile(
                      Key('board_singer_${s.id}'),
                      SingerFace(s, choirId: choirId, size: 52),
                      s.name,
                      [
                        ?s.ageOn(now)?.toString(),
                        if (s.range case final r?) text.span(r.low, r.high),
                      ].join(' · '),
                      () => onSinger(s),
                    ),
                  ),
                if (shown.length < singers.length)
                  SizedBox(
                    width: width,
                    child: tile(
                      Key('everyone_rest_${part?.name ?? 'none'}'),
                      Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: partColors(part).soft,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '+${singers.length - shown.length}',
                          textScaler: TextScaler.noScaling,
                          style: TT.title.copyWith(color: partColors(part).ink),
                        ),
                      ),
                      text.showThem,
                      '',
                      onOpen,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// A count as a bar with its number: one hue, from a common start.
class _CountBar extends StatelessWidget {
  const _CountBar({
    required this.label,
    required this.value,
    required this.most,
  });
  final String label;
  final int value, most;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: scale.scale(92),
              child: Text(label, style: TT.title, softWrap: false),
            ),
            Expanded(
              child: ExcludeSemantics(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: most == 0 ? 0 : value / most,
                    child: Container(
                      height: 12,
                      decoration: BoxDecoration(
                        color: TC.primary,
                        borderRadius: const BorderRadiusDirectional.horizontal(
                          end: Radius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: scale.scale(28),
              child: Text(
                '$value',
                style: TT.title,
                textAlign: TextAlign.end,
                softWrap: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A figure and, where it is an average, how many people it comes from.
typedef _Cell = (String value, String? from);

/// The parts as columns. What is not known is a dash, never a zero.
class _PartTable extends StatelessWidget {
  const _PartTable({super.key, required this.parts, required this.rows});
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
