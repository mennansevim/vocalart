import 'package:flutter/material.dart';

import '../../choir/app/assignment_screen.dart';
import '../../choir/app/choir_home_cards.dart' show HomeIcon;
import '../../choir/app/choir_mode.dart';
import '../../choir/app/choir_scope.dart';
import '../../choir/app/choir_text.dart';
import '../../choir/app/events_screen.dart';
import '../../domain/lang.dart';
import '../app/scope.dart';
import '../ui/kit.dart';

/// The choir on Today, for someone who has one: the door to the choir, then
/// what is close (a rehearsal within a week, work still to send). It stands
/// under the day's steps and never takes their place; without a choir there
/// is nothing.
class ChoirToday extends StatelessWidget {
  const ChoirToday({super.key});

  @override
  Widget build(BuildContext context) {
    final trainer = TrainerScope.of(context).store;
    final store = ChoirScope.maybeOf(context)?.store;
    if (store == null) return const SizedBox.shrink();
    final choir = choirModeChoir(context, trainer.choirModeId);
    if (choir == null) return const SizedBox.shrink();
    final text = CT.of(context);
    final part = store.meIn(choir.id)?.part;
    final event = store.nextEvent();
    final due = store.nextDue();
    void push(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    // Beside a large title a pill would leave no room for its words; there
    // the time leads the line under it.
    final big = MediaQuery.textScalerOf(context).scale(16) > 21;
    String line(String when, String rest) => big ? '$when · $rest' : rest;
    // Only another choir's row says whose it is.
    String of(String id, String line) =>
        id == choir.id ? line : '${store.choir(id)?.name ?? ''} · $line';

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        key: const Key('today_choir'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                tr('Koron', 'Your choir'),
                style: TT.title.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          RowGroup(
            children: [
              GroupRow(
                key: const Key('today_choir_open'),
                leading: const HomeIcon(Ic.users),
                title: choir.name,
                subtitle: store.isConductor(choir)
                    ? text.conductorTag
                    : part == null
                    ? text.noPart
                    : text.partName(part),
                onTap: () => trainer.openMode('choir'),
              ),
              if (event case (final c, final e))
                GroupRow(
                  key: const Key('today_choir_event'),
                  leading: const HomeIcon(Ic.calendarDays),
                  title: e.title,
                  subtitle: of(
                    c.id,
                    line(
                      text.eventIn(store.now, e.startsAt),
                      MaterialLocalizations.of(context).formatTimeOfDay(
                        TimeOfDay.fromDateTime(e.startsAt.toLocal()),
                      ),
                    ),
                  ),
                  trailing: big
                      ? null
                      : _When(
                          text.eventIn(store.now, e.startsAt),
                          fill: TC.primarySoft,
                          ink: TC.primary,
                        ),
                  onTap: () => push(EventScreen(eventId: e.id)),
                ),
              if (due case (final c, final a))
                GroupRow(
                  key: const Key('today_choir_due'),
                  leading: const HomeIcon(Ic.clipboardList),
                  title: a.title,
                  subtitle: of(
                    c.id,
                    line(
                      text.dueLabel(store.now, a.dueAt!),
                      tr('Koro ödevi', 'Choir assignment'),
                    ),
                  ),
                  // Red only once the date is past.
                  trailing: big
                      ? null
                      : a.dueAt!.isBefore(store.now)
                      ? _When(
                          text.dueLabel(store.now, a.dueAt!),
                          fill: TC.coralSoft,
                          ink: TC.coralDeep,
                        )
                      : _When(
                          text.dueLabel(store.now, a.dueAt!),
                          fill: TC.warnSoft,
                          ink: TC.warn,
                        ),
                  onTap: () => push(AssignmentScreen(assignmentId: a.id)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// How far away it is, in a small pill.
class _When extends StatelessWidget {
  const _When(this.label, {required this.fill, required this.ink});
  final String label;
  final Color fill, ink;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
    child: Text(label, style: TT.small.copyWith(color: ink)),
  );
}
