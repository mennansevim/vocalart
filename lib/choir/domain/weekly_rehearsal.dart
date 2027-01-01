import 'event.dart';

/// A rehearsal every week on one day (KORO-PROVA-01). Each week is an
/// ordinary [ChoirEvent] on the calendar, so one week can be moved or called
/// off without touching the others, and answers belong to a date.

/// How many weeks stand on the calendar, and when more are added: the
/// conductor's app fills them up again as the weeks pass.
const weeksPlanned = 12, weeksBeforeMore = 8;

/// How far ahead the calendar lists a weekly rehearsal. The later weeks are
/// there, but a list of twelve equal rows hides the concert among them.
const weeksListed = Duration(days: 28);

String weekId(String seriesId, int week) => '$seriesId-$week';

/// [weeks] weeks after [at] at the same time on the clock here, also over a
/// change to summer or winter time. UTC in and out.
DateTime weeksLater(DateTime at, int weeks) {
  final t = at.toLocal();
  return DateTime(t.year, t.month, t.day + 7 * weeks, t.hour, t.minute).toUtc();
}

/// The first [weekday] (1 is Monday) at [hour]:[minute] after [now], in UTC.
DateTime firstWeekday(DateTime now, int weekday, int hour, int minute) {
  final t = now.toLocal();
  final day = t.day + (weekday - t.weekday) % 7;
  final at = DateTime(t.year, t.month, day, hour, minute);
  return at.isAfter(t)
      ? at.toUtc()
      : DateTime(t.year, t.month, day + 7, hour, minute).toUtc();
}

/// Where [e] goes when its series moves to another day or time: the same
/// calendar week, or the next one when that is over already.
DateTime movedInWeek(
  ChoirEvent e,
  DateTime now,
  int weekday,
  int hour,
  int minute,
) {
  final t = e.startsAt.toLocal();
  final day = t.day + weekday - t.weekday;
  final at = DateTime(t.year, t.month, day, hour, minute);
  return at.isAfter(now.toLocal())
      ? at.toUtc()
      : DateTime(t.year, t.month, day + 7, hour, minute).toUtc();
}

ChoirEvent _weekAfter(ChoirEvent e, int weeks) => e.copyWith(
  id: weekId(e.seriesId!, e.week! + weeks),
  week: e.week! + weeks,
  startsAt: weeksLater(e.startsAt, weeks),
);

/// A new series from its [first] week on.
List<ChoirEvent> planWeeks(ChoirEvent first, {int count = weeksPlanned}) => [
  for (var i = 0; i < count; i++) _weekAfter(first, i),
];

/// One series' events in the order of their weeks.
List<ChoirEvent> seriesWeeks(Iterable<ChoirEvent> events, String seriesId) =>
    events.where((e) => e.seriesId == seriesId).toList()
      ..sort((a, b) => a.week!.compareTo(b.week!));

/// The weeks to add to [weeks] (one series, in order) at [now]. None when it
/// has enough, when it was ended, and when nothing of it is to come: a
/// series whose following weeks were deleted must not come back.
List<ChoirEvent> missingWeeks(List<ChoirEvent> weeks, DateTime now) {
  final left = weeks.where((e) => e.isUpcoming(now)).length;
  if (left == 0 || left >= weeksBeforeMore) return const [];
  if (weeks.any((e) => e.seriesEnds)) return const [];
  return [
    for (var i = 1; i <= weeksPlanned - left; i++) _weekAfter(weeks.last, i),
  ];
}

/// What to write before one week, [gone], is taken out of [weeks], so that
/// filling up does not bring it back: the end of the series moves to the
/// week before, or one more week is added after it.
ChoirEvent? keepWithout(List<ChoirEvent> weeks, ChoirEvent gone, DateTime now) {
  final rest = weeks.where((e) => e.week! < gone.week!).toList();
  final isLast = weeks.every((e) => e.week! <= gone.week!);
  if (!isLast || rest.isEmpty || !rest.last.isUpcoming(now)) return null;
  return weeks.any((e) => e.seriesEnds)
      ? rest.last.copyWith(seriesEnds: true)
      : _weekAfter(gone, 1);
}
