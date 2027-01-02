import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../data/choir_store.dart';
import '../domain/choir.dart';
import '../domain/event.dart';
import '../domain/weekly_rehearsal.dart';
import '../online/online_section.dart';
import 'choir_home_cards.dart';
import 'choir_refresh.dart';
import 'choir_scope.dart';
import 'choir_text.dart';
import 'picture_choice.dart';
import 'rehearsal_warm_up_screen.dart';

String _when(BuildContext context, DateTime at) {
  final m = MaterialLocalizations.of(context);
  final local = at.toLocal();
  return '${m.formatMediumDate(local)} · '
      '${m.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}

String _clock(BuildContext context, DateTime at) => MaterialLocalizations.of(
  context,
).formatTimeOfDay(TimeOfDay.fromDateTime(at.toLocal()));

/// "Her Salı 19:30", from any week of the series.
String _every(BuildContext context, ChoirEvent e) => CT
    .of(context)
    .everyWeekday(e.startsAt.toLocal().weekday, _clock(context, e.startsAt));

/// The choir's calendar: rehearsals and concerts. The conductor adds them;
/// every member sees them and answers for themself.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key, required this.choirId});
  final String choirId;
  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  @override
  void initState() {
    super.initState();
    // Opened on its own, outside the choir mode's tabs.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final store = ChoirScope.read(context).store;
      await store.sync.refresh(widget.choirId);
      await store.fillWeeks(widget.choirId);
    });
  }

  void _push(Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final choir = store.choir(widget.choirId);
    if (choir == null) return const ChoirPage(title: '', children: []);
    final conductor = store.isConductor(choir);
    final all = store.eventsOf(choir.id);
    final upcoming = store.upcomingOf(choir.id);
    final weeklies = store.weekliesOf(choir.id);
    final past = [
      for (final e in all.reversed)
        if (!e.isUpcoming(store.now)) e,
    ].take(10);

    Widget row(ChoirEvent e) {
      final mine = store.myRsvp(e);
      return GroupRow(
        key: Key('event_${e.id}'),
        leading: HomeIcon(
          e.kind == EventKind.concert ? Ic.music2 : Ic.calendarDays,
        ),
        title: e.title,
        subtitle: [
          _when(context, e.startsAt),
          if (e.place.isNotEmpty) e.place,
        ].join(' · '),
        trailing: conductor || mine == null
            ? null
            : TiltTag(
                text.rsvp(mine.answer),
                color: mine.answer == RsvpAnswer.coming
                    ? TC.sun
                    : TC.primarySoft,
              ),
        onTap: () => _push(EventScreen(eventId: e.id)),
      );
    }

    return ChoirPage(
      title: text.events,
      crumb: choir.name,
      bottom: conductor
          ? BigButton(
              key: const Key('event_new'),
              label: weeklies.isEmpty ? text.newEvent : text.addExtraEvent,
              icon: Ic.plus,
              onPressed: () => _push(EventEditor(choir: choir)),
            )
          : null,
      children: [
        ChoirSyncLine(choirId: choir.id, onlyWhenFailed: true),
        if (weeklies.isNotEmpty) ...[
          HomeSection(text.everyWeek),
          RowGroup(
            children: [
              for (final e in weeklies)
                GroupRow(
                  key: Key('weekly_${e.seriesId}'),
                  leading: const HomeIcon(Ic.calendarRepeat),
                  title: _every(context, e),
                  subtitle: [
                    e.title,
                    if (e.place.isNotEmpty) e.place,
                  ].join(' · '),
                  onTap: () => _push(
                    conductor
                        ? EventEditor(choir: choir, event: e, following: true)
                        : EventScreen(eventId: e.id),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 26),
        ],
        if (all.isEmpty)
          Text(
            conductor ? text.noEventsConductor : text.noEvents,
            key: const Key('events_empty'),
            style: TT.body,
          ),
        if (upcoming.isNotEmpty) ...[
          HomeSection(text.upcoming),
          RowGroup(children: [for (final e in upcoming) row(e)]),
        ],
        if (past.isNotEmpty) ...[
          if (upcoming.isNotEmpty) const SizedBox(height: 26),
          HomeSection(text.pastEvents),
          RowGroup(children: [for (final e in past) row(e)]),
        ],
      ],
    );
  }
}

/// One rehearsal or concert. A singer answers "are you coming?"; the
/// conductor sees who answered what.
class EventScreen extends StatefulWidget {
  const EventScreen({super.key, required this.eventId});
  final String eventId;
  @override
  State<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends State<EventScreen> {
  final _note = TextEditingController();
  var _noteLoaded = false;
  var _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _answer(ChoirEvent e, RsvpAnswer? answer) async {
    if (_busy) return;
    final store = ChoirScope.read(context).store;
    setState(() => _busy = true);
    await runOnline(
      context,
      () =>
          store.answerEvent(e, answer, note: answer == null ? '' : _note.text),
    );
    if (!mounted) return;
    if (answer == null) _note.clear();
    setState(() => _busy = false);
  }

  Future<void> _delete(ChoirEvent e) async {
    final text = CT.of(context);
    final store = ChoirScope.read(context).store;
    final nav = Navigator.of(context);
    final ok = await confirmDialog(
      context,
      title: text.deleteEvent,
      message: text.deleteEventBody,
      cancel: text.cancel,
      confirm: text.delete,
    );
    if (!ok || !mounted) return;
    if (await runOnline(context, () => store.removeEvent(e))) nav.pop();
  }

  /// One week of a weekly rehearsal, or that week and all after it.
  Future<void> _callOff(ChoirEvent e, {required bool following}) async {
    final text = CT.of(context);
    final store = ChoirScope.read(context).store;
    final nav = Navigator.of(context);
    final ok = await confirmDialog(
      context,
      title: following ? text.endWeekly : text.cancelWeek,
      message: following
          ? text.endWeeklyBody
          : text.cancelWeekBody(_when(context, e.startsAt)),
      cancel: text.cancel,
      confirm: following ? text.endIt : text.delete,
    );
    if (!ok || !mounted) return;
    final done = await runOnline(
      context,
      () => following ? store.removeFollowing(e) : store.removeEvent(e),
    );
    if (done) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final e = store.event(widget.eventId);
    final choir = e == null ? null : store.choir(e.choirId);
    if (e == null || choir == null) {
      return const ChoirPage(title: '', children: []);
    }
    final conductor = store.isConductor(choir);
    final mine = store.myRsvp(e);
    if (!_noteLoaded) {
      _noteLoaded = true;
      _note.text = mine?.note ?? '';
    }
    return ChoirPage(
      title: e.title,
      crumb: choir.name,
      bottom: conductor
          ? BigButton(
              key: const Key('event_edit'),
              label: text.editEvent,
              icon: Ic.notebookPen,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => EventEditor(choir: choir, event: e),
                ),
              ),
            )
          : null,
      children: [
        HeroCard(
          key: const Key('event_card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      e.isWeekly
                          ? text.weeklyRehearsal
                          : text.eventKind(e.kind),
                      style: TT.label.copyWith(color: TC.heroMuted),
                    ),
                  ),
                  TiltTag(text.eventIn(store.now, e.startsAt)),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _when(context, e.startsAt),
                style: TT.display.copyWith(color: TC.onHero, fontSize: 26),
              ),
              if (e.place.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  e.place,
                  style: TextStyle(
                    color: TC.heroMuted,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
              if (e.note.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  e.note,
                  style: TextStyle(color: TC.onHero, fontSize: 13, height: 1.5),
                ),
              ],
            ],
          ),
        ),
        if (conductor && e.kind == EventKind.rehearsal)
          ChoirRow(
            key: const Key('event_warm_up'),
            icon: Ic.audioLines,
            title: text.rehearsalWarmUp,
            subtitle: text.rehearsalWarmUpSub,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const RehearsalWarmUpScreen(),
              ),
            ),
          ),
        if (conductor)
          _Answers(event: e, choir: choir)
        else ...[
          Caption(text.areYouComing),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in RsvpAnswer.values)
                OptionChip(
                  key: Key('rsvp_${a.name}'),
                  label: text.rsvp(a),
                  selected: mine?.answer == a,
                  // Tapping the chosen answer again takes it back.
                  onTap: () => _answer(e, mine?.answer == a ? null : a),
                ),
            ],
          ),
          if (mine != null && mine.answer != RsvpAnswer.coming) ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('rsvp_note'),
              controller: _note,
              maxLength: EventRsvp.maxNote,
              maxLines: 2,
              decoration: choirField(text.rsvpNoteHint),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: const Key('rsvp_note_save'),
                onPressed: _busy ? null : () => _answer(e, mine.answer),
                child: Text(text.rsvpNoteSave),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            store.isOnline(e.choirId) ? text.rsvpSeenBy : text.rsvpLocalOnly,
            key: const Key('rsvp_scope'),
            style: TT.small,
          ),
        ],
        if (conductor) ...[
          const SizedBox(height: 6),
          if (e.isWeekly && e.isUpcoming(store.now)) ...[
            TextLink(
              text.cancelWeek,
              key: const Key('event_cancel_week'),
              onTap: () => _callOff(e, following: false),
            ),
            TextLink(
              text.endWeekly,
              key: const Key('event_end_weekly'),
              onTap: () => _callOff(e, following: true),
            ),
          ] else
            TextLink(
              text.deleteEvent,
              key: const Key('event_delete'),
              onTap: () => _delete(e),
            ),
        ],
      ],
    );
  }
}

/// Conductor's view: who is coming, by answer. Singers who have not
/// answered are listed as such, never as absent.
class _Answers extends StatelessWidget {
  const _Answers({required this.event, required this.choir});
  final ChoirEvent event;
  final Choir choir;

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final singers = store.singersOf(choir.id);
    final byMember = {for (final r in store.rsvpsOf(event)) r.memberId: r};
    List<ChoirMember> of(RsvpAnswer? a) => [
      for (final m in singers)
        if (byMember[m.userId]?.answer == a) m,
    ];
    final none = of(null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Caption(text.answers),
        Text(
          text.rsvpSummary(
            of(RsvpAnswer.coming).length,
            of(RsvpAnswer.maybe).length,
            of(RsvpAnswer.notComing).length,
            none.length,
          ),
          key: const Key('rsvp_summary'),
          style: TT.body.copyWith(color: TC.ink),
        ),
        const SizedBox(height: 10),
        if (singers.isNotEmpty)
          RowGroup(
            children: [
              for (final a in RsvpAnswer.values)
                for (final m in of(a))
                  ChoirRow.grouped(
                    icon: Ic.userRound,
                    title: m.displayName,
                    subtitle: [
                      if (m.part != null) text.partName(m.part!),
                      if (byMember[m.userId]!.note.isNotEmpty)
                        byMember[m.userId]!.note,
                    ].join(' · '),
                    trailing: TiltTag(
                      text.rsvp(a),
                      color: a == RsvpAnswer.coming ? TC.sun : TC.primarySoft,
                    ),
                  ),
              for (final m in none)
                ChoirRow.grouped(
                  icon: Ic.userRound,
                  title: m.displayName,
                  subtitle: [
                    if (m.part != null) text.partName(m.part!),
                    text.noAnswer,
                  ].join(' · '),
                ),
            ],
          ),
        if (!store.isOnline(choir.id)) const SizedBox(height: 10),
        if (!store.isOnline(choir.id)) Text(text.deviceOnly, style: TT.small),
      ],
    );
  }
}

/// What the editor is adding.
enum _What { weekly, extra, concert }

/// Adds or changes a rehearsal or concert. A weekly rehearsal asks for a day
/// of the week and a time; an extra one and a concert ask for a date.
class EventEditor extends StatefulWidget {
  const EventEditor({
    super.key,
    required this.choir,
    this.event,
    this.following = false,
  });
  final Choir choir;
  final ChoirEvent? event;

  /// Opened on a weekly rehearsal as a whole: the change starts as one for
  /// this and the later weeks.
  final bool following;
  @override
  State<EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<EventEditor> {
  late final _title = TextEditingController();
  late final _place = TextEditingController(text: widget.event?.place ?? '');
  late final _note = TextEditingController(text: widget.event?.note ?? '');
  late final ChoirStore _store;
  late _What _what;

  /// The date and time of an extra rehearsal, a concert or a single week.
  late DateTime? _at = widget.event?.startsAt.toLocal();

  /// The day and time of a weekly rehearsal.
  late int? _weekday = widget.event?.startsAt.toLocal().weekday;
  late TimeOfDay _time = _at == null
      ? const TimeOfDay(hour: 19, minute: 0)
      : TimeOfDay.fromDateTime(_at!);

  /// The change is for this week and the later ones.
  late bool _following = widget.following && _canFollow;

  /// Made once: saving again after a failure writes the same events.
  late final String _newId = _store.newHex();
  var _busy = false;
  var _opened = false;

  bool get _canFollow =>
      widget.event != null &&
      widget.event!.isWeekly &&
      widget.event!.isUpcoming(_store.now);

  /// The day of the week is asked for, not a date.
  bool get _byWeekday =>
      widget.event == null ? _what == _What.weekly : _following;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opened) return;
    _opened = true;
    _store = ChoirScope.read(context).store;
    final e = widget.event;
    _what = e?.kind == EventKind.concert
        ? _What.concert
        // The first thing a choir needs is its weekly day; after that, what
        // is added is an exception.
        : e == null && _store.weekliesOf(widget.choir.id).isEmpty
        ? _What.weekly
        : _What.extra;
    // A title the app gave follows the day; it is not the conductor's own.
    final given = e == null ? null : _givenTitles(e);
    _title.text = e == null || given!.contains(e.title) ? '' : e.title;
  }

  Set<String> _givenTitles(ChoirEvent e) {
    final text = CT.of(context);
    return e.kind == EventKind.concert
        ? const {}
        : {
            text.extraRehearsal,
            text.weekdayRehearsal(e.startsAt.toLocal().weekday),
          };
  }

  /// What a rehearsal is called when nothing is typed.
  String? get _ownTitle {
    final text = CT.of(context);
    if (_what == _What.concert) return null;
    final weekly = widget.event?.isWeekly ?? _what == _What.weekly;
    if (!weekly) return text.extraRehearsal;
    final day = _byWeekday ? _weekday : _at?.weekday;
    return day == null ? null : text.weekdayRehearsal(day);
  }

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickWhen() async {
    final nav = context;
    final now = _store.now;
    final initial = _at ?? now.add(const Duration(days: 7));
    final day = await showDatePicker(
      context: context,
      firstDate: initial.isBefore(now) ? initial : now,
      lastDate: now.add(const Duration(days: 730)),
      initialDate: initial,
    );
    if (day == null || !nav.mounted) return;
    final time = await showTimePicker(
      context: nav,
      initialTime: _at == null ? _time : TimeOfDay.fromDateTime(_at!),
    );
    if (time == null || !mounted) return;
    setState(() {
      _at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    });
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: _time);
    if (time != null && mounted) setState(() => _time = time);
  }

  /// When the weekly rehearsal begins, or this week's new time.
  DateTime? get _first {
    final day = _weekday;
    if (day == null) return null;
    final e = widget.event;
    return e == null
        ? firstWeekday(_store.now, day, _time.hour, _time.minute)
        : movedInWeek(e, _store.now, day, _time.hour, _time.minute);
  }

  /// What to write; null while something is missing.
  List<ChoirEvent>? _events() {
    final e = widget.event;
    final typed = _title.text.trim();
    final title = typed.isEmpty ? _ownTitle : typed;
    final at = _byWeekday ? _first : _at?.toUtc();
    if (title == null || at == null) return null;
    final place = _place.text.trim(), note = _note.text.trim();
    if (e == null) {
      final weekly = _what == _What.weekly;
      final first = ChoirEvent(
        id: weekly ? weekId(_newId, 0) : _newId,
        choirId: widget.choir.id,
        kind: _what == _What.concert ? EventKind.concert : EventKind.rehearsal,
        title: title,
        startsAt: at,
        createdAt: _store.now.toUtc(),
        place: place,
        note: note,
        seriesId: weekly ? _newId : null,
        week: weekly ? 0 : null,
      );
      return weekly ? planWeeks(first) : [first];
    }
    return [
      for (final w in _following ? _store.followingOf(e) : [e])
        ChoirEvent(
          id: w.id,
          choirId: w.choirId,
          kind: _what == _What.concert
              ? EventKind.concert
              : EventKind.rehearsal,
          title: title,
          startsAt: _following ? weeksLater(at, w.week! - e.week!) : at,
          createdAt: w.createdAt,
          place: place,
          note: note,
          seriesId: w.seriesId,
          week: w.week,
          seriesEnds: w.seriesEnds,
        ),
    ];
  }

  Future<void> _save() async {
    final text = CT.of(context);
    final events = _events();
    if (events == null) {
      toast(context, _byWeekday ? text.needWeekday : text.needTitleWhen);
      return;
    }
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    final ok = await runOnline(context, () => _store.saveEvents(events));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final e = widget.event;
    final at = _at, first = _byWeekday ? _first : null;
    final ownTitle = _ownTitle;
    return ChoirPage(
      title: e == null
          ? text.newEvent
          : e.isWeekly
          ? text.weeklyRehearsal
          : text.editEvent,
      crumb: widget.choir.name,
      bottom: BigButton(
        key: const Key('event_save'),
        label: text.saveEvent,
        icon: Ic.check,
        busy: _busy,
        onPressed: _save,
      ),
      children: [
        if (e == null)
          PictureChoice<_What>(
            label: text.eventWhat,
            selected: _what,
            onChanged: (w) => setState(() => _what = w),
            options: [
              PictureOption(
                _What.weekly,
                Ic.calendarRepeat,
                text.weeklyRehearsal,
                key: const Key('event_kind_weekly'),
              ),
              PictureOption(
                _What.extra,
                Ic.calendarPlus,
                text.extraRehearsal,
                key: const Key('event_kind_rehearsal'),
              ),
              PictureOption(
                _What.concert,
                Ic.music2,
                text.eventKind(EventKind.concert),
                key: const Key('event_kind_concert'),
              ),
            ],
          )
        else if (!e.isWeekly)
          PictureChoice<_What>(
            label: text.eventWhat,
            selected: _what,
            onChanged: (w) => setState(() => _what = w),
            options: [
              PictureOption(
                _What.extra,
                Ic.calendarPlus,
                text.eventKind(EventKind.rehearsal),
                key: const Key('event_kind_rehearsal'),
              ),
              PictureOption(
                _What.concert,
                Ic.music2,
                text.eventKind(EventKind.concert),
                key: const Key('event_kind_concert'),
              ),
            ],
          )
        else if (_canFollow)
          PictureChoice<bool>(
            label: text.changeWhat,
            selected: _following,
            onChanged: (v) => setState(() => _following = v),
            options: [
              PictureOption(
                false,
                Ic.calendarDays,
                text.thisWeekOnly,
                key: const Key('event_scope_one'),
              ),
              PictureOption(
                true,
                Ic.calendarRepeat,
                text.followingWeeks,
                key: const Key('event_scope_following'),
              ),
            ],
          ),
        if (_byWeekday) ...[
          Caption(text.weeklyDay),
          _WeekdayRow(
            selected: _weekday,
            onChanged: (d) => setState(() => _weekday = d),
          ),
          Caption(text.rehearsalTime),
          ChoirRow(
            key: const Key('event_time'),
            icon: Ic.clock,
            title: MaterialLocalizations.of(context).formatTimeOfDay(_time),
            onTap: _pickTime,
          ),
          if (first != null)
            Text(
              e == null
                  ? text.firstRehearsal(_when(context, first))
                  : text.fromRehearsal(_when(context, first)),
              key: const Key('event_first'),
              style: TT.small,
            ),
        ] else ...[
          Caption(text.eventWhen),
          ChoirRow(
            key: const Key('event_when'),
            icon: Ic.calendarDays,
            title: at == null ? text.chooseWhen : _when(context, at),
            onTap: _pickWhen,
          ),
        ],
        Caption(text.eventPlace),
        TextField(
          key: const Key('event_place'),
          controller: _place,
          maxLength: ChoirEvent.maxPlace,
          decoration: choirField(text.eventPlaceHint),
        ),
        Caption(
          _what == _What.concert ? text.eventTitle : text.eventTitleOptional,
        ),
        TextField(
          key: const Key('event_title'),
          controller: _title,
          maxLength: ChoirEvent.maxTitle,
          decoration: choirField(
            _what == _What.concert
                ? text.concertTitleHint
                : ownTitle ?? text.eventTitleHint,
          ),
        ),
        Caption(text.eventNote),
        TextField(
          key: const Key('event_note'),
          controller: _note,
          maxLines: 4,
          maxLength: ChoirEvent.maxNote,
          decoration: choirField(text.eventNoteHint),
        ),
      ],
    );
  }
}

/// The seven days in one line; at very large text they wrap.
class _WeekdayRow extends StatelessWidget {
  const _WeekdayRow({required this.selected, required this.onChanged});
  final int? selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    Widget day(int d, double width) {
      final on = d == selected;
      return Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        selected: on,
        label: text.weekday(d),
        excludeSemantics: true,
        onTap: () => onChanged(d),
        child: SizedBox(
          width: width,
          child: Material(
            color: on ? TC.primarySoft : TC.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: on ? TC.primary : TC.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('event_weekday_$d'),
              onTap: () {
                tapHaptic(context);
                onChanged(d);
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Center(
                  child: Text(
                    text.weekdayShort(d),
                    style: TextStyle(
                      color: on ? TC.primary : TC.body,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        const gap = 5.0;
        final large = MediaQuery.textScalerOf(context).scale(13) > 18;
        final perRow = large ? 4 : 7;
        // A hair less than the exact share: rounding must not wrap a day.
        final width = (box.maxWidth - gap * (perRow - 1)) / perRow - 0.01;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (var d = 1; d <= 7; d++) day(d, width)],
        );
      },
    );
  }
}
