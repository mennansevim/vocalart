import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../domain/assignment.dart';
import '../domain/choir.dart';
import 'assignment_editor.dart';
import 'assignment_screen.dart';
import 'choir_exercises_tab.dart';
import 'choir_home_cards.dart';
import 'choir_refresh.dart';
import 'choir_scope.dart';
import 'choir_screen.dart';
import 'choir_text.dart';
import 'events_screen.dart';
import 'identity_text.dart';
import 'review_screen.dart';
import 'roster_screen.dart';
import 'sample_choir_screen.dart';
import 'works_screen.dart';
import 'works_text.dart';

/// One destination of a bottom bar: the key the tests and the bar use, its
/// icon and label, and the page it shows.
class ShellTab {
  const ShellTab(this.key, this.icon, this.label, this.body, {this.badge = 0});
  final String key;
  final IconData icon;
  final String label;
  final Widget body;

  /// Things waiting behind this tab; none shows no mark.
  final int badge;
}

/// The choir the Koro tab shows: [preferred] while it is still on this
/// device, else the first one. Null when there is no choir yet.
Choir? choirModeChoir(BuildContext context, String? preferred) {
  final store = ChoirScope.of(context).store;
  return store.choir(preferred ?? '') ?? store.choirs.firstOrNull;
}

/// The choir's pages for [choir], by role (STRAT-03 Faz 1): singers get
/// Choir · Assignments · Exercises · Calendar; a section leader also
/// Listening; the conductor Choir · Assignments · Listening · Calendar ·
/// Members. In the app they live inside the Koro tab ([choirPages]); the
/// sample choir still shows them as a bar of its own.
List<ShellTab> choirTabs(
  BuildContext context,
  Choir choir, {
  VoidCallback? onPickChoir,
  ValueChanged<String>? onOpenPage,
}) {
  final store = ChoirScope.of(context).store;
  final text = CT.of(context);
  final conductor = store.isConductor(choir);
  final leads = store.meIn(choir.id)?.leadsPart ?? false;
  Widget framed(String tag, Widget page) => ChoirTabFrame(
    key: ValueKey('$tag-${choir.id}'),
    onPickChoir: onPickChoir,
    onOpenPage: onOpenPage,
    child: page,
  );
  final queue = store.reviewQueue(choir.id).length;
  return [
    ShellTab(
      'choir_tab_home',
      Ic.users,
      text.tabHome,
      framed('home', ChoirScreen(choirId: choir.id)),
    ),
    ShellTab(
      'choir_tab_work',
      Ic.clipboardList,
      text.tabWork,
      framed('work', ChoirWorkTab(choirId: choir.id)),
    ),
    if (conductor || leads)
      ShellTab(
        'choir_tab_listen',
        Ic.headphones,
        queue == 0 ? text.tabListen : '${text.tabListen} · $queue',
        framed('listen', ChoirListenTab(choirId: choir.id)),
      ),
    if (!conductor)
      ShellTab(
        'choir_tab_exercises',
        Ic.layoutGrid,
        text.tabExercises,
        framed('exercises', ChoirExercisesTab(choirId: choir.id)),
      ),
    ShellTab(
      'choir_tab_calendar',
      Ic.calendarDays,
      text.tabCalendar,
      framed('calendar', EventsScreen(choirId: choir.id)),
    ),
    if (conductor)
      ShellTab(
        'choir_tab_members',
        Ic.layoutGrid,
        text.boardTab,
        framed('members', RosterScreen(choirId: choir.id)),
      ),
  ];
}

/// Every page of the choir in the app's Koro tab: the home first, then what
/// its tiles open (KORO-SEKME-01).
List<ShellTab> choirPages(
  BuildContext context,
  Choir choir, {
  required VoidCallback onPickChoir,
  required ValueChanged<String> onOpenPage,
}) => [
  ...choirTabs(
    context,
    choir,
    onPickChoir: onPickChoir,
    onOpenPage: onOpenPage,
  ),
  if (hasWorksPage(ChoirScope.of(context).store, choir))
    ShellTab(
      'choir_tab_works',
      Ic.music2,
      CT.of(context).works,
      ChoirTabFrame(
        key: ValueKey('works-${choir.id}'),
        child: WorksScreen(choirId: choir.id),
      ),
    ),
];

void _push(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

/// Every assignment of the choir I take part in: all of them for the
/// conductor, those with my part for a singer. Soonest due first.
class ChoirWorkTab extends StatelessWidget {
  const ChoirWorkTab({super.key, required this.choirId});
  final String choirId;

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final choir = store.choir(choirId);
    if (choir == null) return const ChoirPage(title: '', children: []);
    final conductor = store.isConductor(choir);
    final me = store.meIn(choirId);
    final work = [
      for (final a in store.assignmentsOf(choirId))
        if (conductor || (me?.part != null && a.includes(me!.part!))) a,
    ];
    final closed = work.where((a) => a.isClosed);
    final open = work.where((a) => !a.isClosed);
    final stray = store.strayDrafts(choirId);
    Widget list(Iterable<Assignment> work) => RowGroup(
      children: [
        for (final a in work)
          WorkRow(
            key: Key('work_${a.id}'),
            assignment: a,
            conductor: conductor,
            onTap: () => _push(context, AssignmentScreen(assignmentId: a.id)),
          ),
      ],
    );
    return ChoirPage(
      title: text.tabWork,
      crumb: choir.name,
      bottom: conductor
          ? BigButton(
              key: const Key('work_new_assignment'),
              label: text.newAssignment,
              icon: Ic.plus,
              onPressed: () => _push(context, AssignmentEditor(choir: choir)),
            )
          : null,
      children: [
        ChoirSyncLine(choirId: choirId, onlyWhenFailed: true),
        if (open.isEmpty)
          Text(
            conductor ? text.noAssignments : text.noAssignmentsSinger,
            style: TT.body,
          )
        else
          list(open),
        if (stray.isNotEmpty) ...[
          const SizedBox(height: 26),
          HomeSection(text.strayDrafts),
          Text(text.strayDraftsHint, style: TT.small),
          const SizedBox(height: 8),
          for (final s in stray)
            Row(
              key: Key('stray_${s.id}'),
              children: [
                Expanded(
                  child: FilePlayButton(
                    mediaId: s.recordingId!,
                    label: text.listen,
                  ),
                ),
                TextLink(
                  text.deleteTake,
                  key: Key('stray_delete_${s.id}'),
                  onTap: () async {
                    if (await confirmDialog(
                      context,
                      title: text.deleteTake,
                      message: text.strayDeleteBody,
                      cancel: text.cancel,
                      confirm: text.delete,
                    )) {
                      await store.removeDraft(s);
                    }
                  },
                ),
              ],
            ),
        ],
        if (closed.isNotEmpty) ...[
          const SizedBox(height: 26),
          HomeSection(text.closedWork),
          list(closed),
        ],
      ],
    );
  }
}

/// Takes waiting for my decision, oldest first: the conductor's queue, or a
/// section leader's part.
class ChoirListenTab extends StatelessWidget {
  const ChoirListenTab({super.key, required this.choirId});
  final String choirId;

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final choir = store.choir(choirId);
    if (choir == null) return const ChoirPage(title: '', children: []);
    final queue = store.reviewQueue(choirId);
    String singer(String id) =>
        store.members
            .where((m) => m.choirId == choirId && m.userId == id)
            .firstOrNull
            ?.displayName ??
        '';
    String work(String id) =>
        store.assignments.where((a) => a.id == id).firstOrNull?.title ?? '';
    return ChoirPage(
      title: store.isConductor(choir) ? text.listeningQueue : text.leaderQueue,
      crumb: choir.name,
      // The empty line below says it better than a zero.
      subtitle: queue.isEmpty ? null : text.queueCount(queue.length),
      children: [
        ChoirSyncLine(choirId: choirId, onlyWhenFailed: true),
        if (queue.isEmpty)
          Text(text.queueEmpty, style: TT.body)
        else
          RowGroup(
            children: [
              for (final s in queue)
                GroupRow(
                  key: Key('listen_${s.id}'),
                  leading: const HomeIcon(Ic.headphones),
                  title: singer(s.memberId),
                  subtitle:
                      '${text.partName(s.part)} · ${work(s.assignmentId)}',
                  onTap: () => _push(context, ReviewScreen(submissionId: s.id)),
                ),
            ],
          ),
      ],
    );
  }
}

/// Picks which choir the choir mode shows, or opens the full choir list to
/// add or join one.
Future<void> showChoirPicker(
  BuildContext context, {
  required String? selected,
  required ValueChanged<String> onPick,
  required VoidCallback onManage,
}) => showTrainerSheet<void>(context, (sheet) {
  final store = ChoirScope.of(sheet).store;
  final text = CT.of(sheet);
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(text.pickChoir, style: TT.h3),
      const SizedBox(height: 12),
      for (final c in store.choirs)
        ChoirRow(
          key: Key('pick_choir_${c.id}'),
          icon: c.id == selected ? Ic.check : Ic.users,
          title: c.name,
          subtitle: store.isConductor(c)
              ? text.conductorTag
              : store.meIn(c.id)?.part == null
              ? null
              : text.partName(store.meIn(c.id)!.part!),
          onTap: () {
            Navigator.of(sheet).pop();
            onPick(c.id);
          },
        ),
      TextLink(
        text.manageChoirs,
        onTap: () {
          Navigator.of(sheet).pop();
          onManage();
        },
      ),
      SampleChoirButton(onOpen: () => Navigator.of(sheet).pop()),
    ],
  );
});
