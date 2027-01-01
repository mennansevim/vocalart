import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/resonia_theme.dart';
import '../../trainer/ui/kit.dart';
import '../domain/birthday_plan.dart';
import '../domain/choir.dart';
import '../domain/choir_board.dart';
import '../domain/choir_identity.dart';
import '../domain/event.dart';
import '../domain/singer_profile.dart';
import '../online/online_choir_controller.dart';
import '../online/online_choir_screen.dart';
import '../online/online_section.dart';
import 'birthdays_screen.dart';
import 'choir_board_view.dart';
import 'choir_home_cards.dart';
import 'choir_scope.dart';
import 'choir_screen.dart';
import 'choir_text.dart';
import 'choir_voices_view.dart';
import 'identity_text.dart';
import 'piece_fit_screen.dart';
import 'range_lines.dart';
import 'sample_choir_screen.dart';
import 'singer_face.dart';
import 'singer_screen.dart';

enum _Section { board, singers, voices, works }

/// Whom the list of singers shows.
enum _Filter { all, leads, solo, players, fresh, missing }

/// The conductor's board (KORO-KIMLIK-01), four sections side by side: the
/// choir at a glance, its singers, what their voices reach, and how its
/// works sit with it. A tap or a swipe changes the section. Invites,
/// parts and Drive keep their own page behind the singers' first row.
class RosterScreen extends StatefulWidget {
  const RosterScreen({super.key, required this.choirId});
  final String choirId;
  @override
  State<RosterScreen> createState() => _RosterScreenState();
}

class _RosterScreenState extends State<RosterScreen> {
  var _section = _Section.board;
  var _filter = _Filter.all;
  final _scroll = ScrollController();
  var _requests = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ChoirScope.read(context).store.roster.load(widget.choirId));
      unawaited(_countRequests());
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// From a line far down the board the other section opens at its top.
  void _show(_Section s) {
    setState(() {
      _section = s;
      _filter = _Filter.all;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _swipe(DragEndDetails drag) {
    final speed = drag.primaryVelocity ?? 0;
    if (speed.abs() < 300) return;
    final forward =
        (speed < 0) == (Directionality.of(context) == TextDirection.ltr);
    final to = _section.index + (forward ? 1 : -1);
    if (to >= 0 && to < _Section.values.length) _show(_Section.values[to]);
  }

  Future<void> _openInvites() async {
    await _push(OnlineChoirScreen(choirId: widget.choirId));
    await _countRequests();
  }

  /// Quietly: the page behind the row reports its own errors.
  Future<void> _countRequests() async {
    final online = OnlineChoirScope.maybeOf(context);
    final store = ChoirScope.read(context).store;
    if (online == null || !store.isOnline(widget.choirId)) return;
    try {
      final n = (await online.backend.joinRequests(widget.choirId)).length;
      if (mounted) setState(() => _requests = n);
    } catch (_) {}
  }

  Future<void> _push(Widget screen) => Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(builder: (_) => screen));

  /// Opens a page where birthdays are written. After the first one the
  /// reminder is offered, once: without it nobody would be told.
  Future<void> _pushNotes(Widget screen) async {
    final scope = ChoirScope.read(context);
    final roster = scope.store.roster;
    bool any() => roster.singers(widget.choirId).any((s) => s.birthday != null);
    final before = any();
    await _push(screen);
    if (!mounted || scope.birthdays == null || before || !any()) return;
    if (roster.leads(widget.choirId).isNotEmpty) return;
    await showTrainerSheet<void>(
      context,
      (_) => _ReminderSheet(choirId: widget.choirId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final choir = store.choir(widget.choirId);
    if (choir == null) return const ChoirPage(title: '', children: []);
    final identity = ChoirIdentity(store.roster.singers(choir.id), store.now);
    final page = ChoirPage(
      title: text.boardTab,
      crumb: choir.name,
      pinned: _SectionTabs(
        key: const Key('roster_sections'),
        labels: [text.summaryTab, text.rosterTab, text.voicesTab, text.fitTab],
        selected: _section.index,
        onPick: (i) => _show(_Section.values[i]),
      ),
      children: [
        if (store.roster.broken(choir.id)) ...[
          Text(text.rosterBroken, key: const Key('roster_broken')),
          const SizedBox(height: 20),
        ],
        ...switch (_section) {
          _Section.board => [
            ChoirBoard(
              choir: choir,
              identity: identity,
              requests: _requests,
              push: _push,
              onRequests: _openInvites,
              onSingers: () => _show(_Section.singers),
              onVoices: () => _show(_Section.voices),
              birthdayLine: (s, days) =>
                  _birthdayLine(context, choir.id, s, days),
            ),
          ],
          _Section.singers => _singers(context, choir, identity),
          _Section.voices => [
            ChoirVoices(choirId: choir.id, identity: identity, push: _push),
          ],
          _Section.works => [PieceFitList(choirId: choir.id)],
        },
      ],
    );
    // The page's list takes this controller; a tab beside it keeps its own.
    return PrimaryScrollController(
      controller: _scroll,
      automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
      child: GestureDetector(onHorizontalDragEnd: _swipe, child: page),
    );
  }

  List<Widget> _singers(
    BuildContext context,
    Choir choir,
    ChoirIdentity identity,
  ) {
    final scope = ChoirScope.of(context);
    final store = scope.store;
    final text = CT.of(context);
    final ready = store.roster.ready(choir.id);
    final left = store.roster.left(choir.id);
    final soon = identity.birthdays();
    final missing = identity.withoutBirthday.length;
    final leads = store.roster.leads(choir.id).toList()..sort();
    final shown = {
      for (final f in _Filter.values) f: _filtered(choir.id, identity, f),
    };
    // What was picked may be empty by now: the last gap has been filled.
    final filter = shown[_filter]!.isEmpty ? _Filter.all : _filter;
    final everyone = filter == _Filter.all;
    return [
      if (shown.entries.any((e) => e.key != _Filter.all && e.value.isNotEmpty))
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final f in _Filter.values)
                if (f == _Filter.all || shown[f]!.isNotEmpty)
                  OptionChip(
                    key: Key('singers_${f.name}'),
                    label: '${text.singerFilter(f.name)} ${shown[f]!.length}',
                    selected: f == filter,
                    onTap: () => setState(() => _filter = f),
                  ),
            ],
          ),
        ),
      if (everyone)
        RowGroup(
          children: [
            if (store.isOnline(choir.id) &&
                OnlineChoirScope.maybeOf(context) != null)
              GroupRow(
                key: const Key('roster_invites'),
                leading: const HomeIcon(Ic.userPlus),
                title: text.invitesAndParts,
                subtitle: _requests > 0
                    ? text.joinRequestsWaiting(_requests)
                    : text.invitesAndPartsSub,
                onTap: _openInvites,
              )
            else
              Builder(
                builder: (context) => GroupRow(
                  key: const Key('members_share'),
                  leading: const HomeIcon(Ic.share2),
                  title: text.shareChoir,
                  subtitle: text.shareChoirSub,
                  onTap: () => shareChoirPackage(context, choir),
                ),
              ),
          ],
        ),
      if (identity.singers.isEmpty) ...[
        const SizedBox(height: 26),
        Text(text.noSingersYet, style: TT.body),
        const SampleChoirButton(),
      ] else if (ready && (everyone || filter == _Filter.missing)) ...[
        if (everyone) const SizedBox(height: 26),
        HomeSection(text.birthdays),
        RowGroup(
          children: [
            for (final (s, days)
                in everyone ? soon.take(3) : const <(RosterSinger, int)>[])
              GroupRow(
                key: Key('birthday_${s.id}'),
                leading: SingerFace(s, choirId: choir.id),
                title: s.name,
                subtitle: _birthdayLine(context, choir.id, s, days),
                onTap: () =>
                    _push(SingerScreen(choirId: choir.id, singerId: s.id)),
              ),
            GroupRow(
              key: const Key('roster_birthdays'),
              leading: soon.isEmpty ? const HomeIcon(Ic.calendarDays) : null,
              title: text.enterBirthdays,
              subtitle: [
                if (soon.isEmpty && missing < identity.singers.length)
                  text.noBirthdaysSoon,
                if (missing > 0) text.birthdaysMissing(missing),
              ].join(' · '),
              onTap: () => _pushNotes(BirthdaysScreen(choirId: choir.id)),
            ),
            if (everyone && scope.birthdays != null)
              GroupRow(
                key: const Key('roster_reminder'),
                title: text.reminder,
                trailing: Text(
                  leads.isEmpty
                      ? text.reminderOff
                      : leads.map(text.lead).join(', '),
                  textAlign: TextAlign.end,
                  style: TT.small,
                ),
                onTap: () => showTrainerSheet<void>(
                  context,
                  (_) => _ReminderSheet(choirId: choir.id),
                ),
              ),
          ],
        ),
      ],
      for (final part in [...ChoirPart.values, null])
        if (shown[filter]!.where((s) => s.part == part).toList()
            case final group when group.isNotEmpty) ...[
          const SizedBox(height: 26),
          SectionHead(
            title: part == null ? text.noPart : text.partName(part),
            count: '${group.length}',
          ),
          RowGroup(
            children: [
              for (final s in group)
                GroupRow(
                  key: Key('members_${s.id}'),
                  leading: SingerFace(s, choirId: choir.id),
                  title: s.name,
                  subtitle: switch (filter) {
                    _Filter.players => s.profile!.instrument.trim(),
                    _Filter.missing => _missing(text, s).join(' · '),
                    _ => _known(text, s, store.now),
                  },
                  subtitleMaxLines: null,
                  trailing: s.range == null
                      ? null
                      : SizedBox(
                          width: 96,
                          child: RangeLine(
                            height: 16,
                            colors: part == null ? null : partColors(part),
                            band: part == null
                                ? null
                                : (part.voice.low, part.voice.high),
                            solid: (s.range!.low, s.range!.high),
                          ),
                        ),
                  onTap: () => _pushNotes(
                    SingerScreen(choirId: choir.id, singerId: s.id),
                  ),
                ),
            ],
          ),
        ],
      if (ready && everyone) ...[
        const SizedBox(height: 18),
        SoftButton(
          key: const Key('roster_add'),
          label: text.addOffApp,
          onPressed: () => _pushNotes(SingerEditor(choirId: choir.id)),
        ),
        const SizedBox(height: 12),
        Text(text.onlyYouSee, style: TT.small, textAlign: TextAlign.center),
        if (left.isNotEmpty)
          TextLink(
            text.leftSingers(left.length),
            key: const Key('roster_left'),
            onTap: () => _clearLeft(choir.id, left),
          ),
      ],
    ];
  }

  List<RosterSinger> _filtered(String choirId, ChoirIdentity c, _Filter f) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final fresh = {
      for (final m in newSingers(store.singersOf(choirId), c.now)) m.userId,
    };
    // A choir that has just begun is all new: nothing to point at.
    final begun = fresh.length * 2 > c.singers.length;
    return [
      for (final s in c.singers)
        if (switch (f) {
          _Filter.all => true,
          _Filter.leads => s.leads,
          _Filter.solo => s.profile?.solo ?? false,
          _Filter.players => s.profile?.instrument.trim().isNotEmpty ?? false,
          _Filter.fresh => !begun && fresh.contains(s.id),
          _Filter.missing => _missing(text, s).isNotEmpty,
        })
          s,
    ];
  }

  List<String> _missing(CT text, RosterSinger s) => [
    if (s.part == null) text.gapPart,
    if (s.range == null) text.gapRange,
    if (s.birthday == null) text.gapBirthday,
    if (s.profile?.skills.isEmpty ?? true) text.gapSkills,
  ];

  String _known(CT text, RosterSinger s, DateTime now) {
    final bits = [
      if (s.ageOn(now) case final a?) text.age(a),
      if (s.range case final r?) text.span(r.low, r.high),
      if (s.offApp) text.offAppTag,
    ];
    return bits.isEmpty ? text.nothingKnown : bits.join(' · ');
  }

  String _birthdayLine(
    BuildContext context,
    String choirId,
    RosterSinger s,
    int days,
  ) {
    final text = CT.of(context);
    final store = ChoirScope.of(context).store;
    final day = s.birthday!.next(store.now);
    final event = [
      for (final e in store.eventsOf(choirId))
        if (DateUtils.isSameDay(e.startsAt.toLocal(), day)) e.kind,
    ];
    return [
      days < 2
          ? text.inDays(days)
          : MaterialLocalizations.of(context).formatMediumDate(day),
      if (s.ageOn(day) case final a?) text.turning(a),
      if (event.contains(EventKind.concert))
        text.concertThatDay
      else if (event.isNotEmpty)
        text.rehearsalThatDay,
    ].join(' · ');
  }

  Future<void> _clearLeft(String choirId, List<SingerProfile> left) async {
    final text = CT.of(context);
    final store = ChoirScope.read(context).store;
    if (!await confirmDialog(
          context,
          title: text.leftSingers(left.length),
          message: text.leftSingersBody,
          cancel: text.cancel,
          confirm: text.delete,
        ) ||
        !mounted) {
      return;
    }
    await runOnline(
      context,
      () => store.roster.remove(choirId, [for (final p in left) p.id]),
    );
  }
}

/// The board's sections, always in reach: a line under the open one.
class _SectionTabs extends StatelessWidget {
  const _SectionTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onPick,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: TC.line)),
    ),
    // Four words on one line: they grow together, and only so far.
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Stack(
        children: [
          Row(
            children: [
              for (final (i, label) in labels.indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == selected,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        tapHaptic(context);
                        onPick(i);
                      },
                      child: Container(
                        height: 50,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            style: TT.title.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: i == selected ? TC.primary : TC.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedAlign(
                duration: ResoniaMotion.quick,
                curve: Curves.easeOutCubic,
                alignment: AlignmentDirectional(
                  labels.length == 1
                      ? 0
                      : selected / (labels.length - 1) * 2 - 1,
                  1,
                ),
                child: FractionallySizedBox(
                  widthFactor: 1 / labels.length,
                  child: Center(
                    heightFactor: 1,
                    child: Container(
                      width: 36,
                      height: 3,
                      decoration: BoxDecoration(
                        color: TC.primary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// When the phone should say that a birthday is near.
class _ReminderSheet extends StatefulWidget {
  const _ReminderSheet({required this.choirId});
  final String choirId;
  @override
  State<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<_ReminderSheet> {
  var _denied = false;
  var _busy = false;

  Future<void> _toggle(int lead) async {
    if (_busy) return;
    final scope = ChoirScope.read(context);
    final now = {...scope.store.roster.leads(widget.choirId)};
    if (!now.remove(lead)) now.add(lead);
    _busy = true;
    var allowed = true;
    await runOnline(context, () async {
      allowed = await scope.birthdays!.choose(widget.choirId, now);
    });
    _busy = false;
    if (mounted) setState(() => _denied = !allowed);
  }

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final leads = ChoirScope.of(context).store.roster.leads(widget.choirId);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text.reminder, style: TT.h3),
        const SizedBox(height: 6),
        Text(text.reminderBody, style: TT.body),
        const SizedBox(height: 14),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final l in birthdayLeads)
              OptionChip(
                key: Key('reminder_$l'),
                label: text.lead(l),
                selected: leads.contains(l),
                onTap: () => _toggle(l),
              ),
          ],
        ),
        if (_denied) ...[
          const SizedBox(height: 10),
          Text(
            text.reminderDenied,
            key: const Key('reminder_denied'),
            style: TT.small,
          ),
        ],
        const SizedBox(height: 18),
        BigButton(
          label: text.done,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
