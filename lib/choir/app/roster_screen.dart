import 'dart:async';

import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../domain/birthday_plan.dart';
import '../domain/choir.dart';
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
import 'identity_text.dart';
import 'piece_fit_screen.dart';
import 'range_lines.dart';
import 'sample_choir_screen.dart';
import 'singer_face.dart';
import 'singer_screen.dart';

enum _Section { board, singers, works }

/// The conductor's board (KORO-KIMLIK-01): the whole choir on one page,
/// then its singers one by one, and how its works sit with it. Invites,
/// parts and Drive keep their own page behind the singers' first row.
class RosterScreen extends StatefulWidget {
  const RosterScreen({super.key, required this.choirId});
  final String choirId;
  @override
  State<RosterScreen> createState() => _RosterScreenState();
}

class _RosterScreenState extends State<RosterScreen> {
  var _section = _Section.board;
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
    setState(() => _section = s);
    if (_scroll.hasClients) _scroll.jumpTo(0);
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
      children: [
        Segmented<_Section>(
          key: const Key('roster_sections'),
          values: _Section.values,
          selected: _section,
          joined: true,
          label: (s) => switch (s) {
            _Section.board => text.summaryTab,
            _Section.singers => text.rosterTab,
            _Section.works => text.fitTab,
          },
          onChanged: _show,
        ),
        const SizedBox(height: 20),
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
              pushNotes: _pushNotes,
              onRequests: _openInvites,
              onSingers: () => _show(_Section.singers),
              onWorks: () => _show(_Section.works),
              birthdayLine: (s, days) =>
                  _birthdayLine(context, choir.id, s, days),
            ),
          ],
          _Section.singers => _singers(context, choir, identity),
          _Section.works => [PieceFitList(choirId: choir.id)],
        },
      ],
    );
    // The page's list takes this controller; a tab beside it keeps its own.
    return PrimaryScrollController(
      controller: _scroll,
      automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
      child: page,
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
    return [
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
      ] else if (ready) ...[
        const SizedBox(height: 26),
        HomeSection(text.birthdays),
        RowGroup(
          children: [
            for (final (s, days) in soon.take(3))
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
            if (scope.birthdays != null)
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
        if (identity.singers.where((s) => s.part == part).toList()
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
                  subtitle: _known(text, s, store.now),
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
      if (ready) ...[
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
