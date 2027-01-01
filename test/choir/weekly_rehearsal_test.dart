import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/domain/event.dart';
import 'package:resonia/choir/domain/weekly_rehearsal.dart';

ChoirEvent _first(DateTime at) => ChoirEvent(
  id: weekId('s', 0),
  choirId: 'c',
  kind: EventKind.rehearsal,
  title: 'Salı provası',
  startsAt: at.toUtc(),
  createdAt: DateTime.utc(2026, 9),
  seriesId: 's',
  week: 0,
);

void main() {
  test('the first weekday is today only while the time is still to come', () {
    // 2027-01-01 is a Friday.
    final noon = DateTime(2027, 1, 1, 12);
    DateTime at(int day, int hour) =>
        firstWeekday(noon, day, hour, 30).toLocal();
    expect(at(DateTime.friday, 19), DateTime(2027, 1, 1, 19, 30));
    expect(at(DateTime.friday, 9), DateTime(2027, 1, 8, 9, 30));
    expect(at(DateTime.tuesday, 19), DateTime(2027, 1, 5, 19, 30));
    expect(at(DateTime.thursday, 19), DateTime(2027, 1, 7, 19, 30));
  });

  test('every week keeps the time on the clock all year round', () {
    final weeks = planWeeks(_first(DateTime(2026, 9, 1, 19, 30)), count: 60);
    for (final (i, e) in weeks.indexed) {
      final t = e.startsAt.toLocal();
      expect((t.weekday, t.hour, t.minute), (DateTime.tuesday, 19, 30));
      expect((e.id, e.week), ('s-$i', i));
    }
    expect({for (final e in weeks) e.startsAt}.length, 60);
  });

  test('a moved series stays in its week, or takes the next one', () {
    final now = DateTime(2027, 1, 7, 12); // Thursday
    final friday = _first(DateTime(2027, 1, 8, 19));
    DateTime to(int day) => movedInWeek(friday, now, day, 20, 0).toLocal();
    expect(to(DateTime.saturday), DateTime(2027, 1, 9, 20));
    expect(to(DateTime.friday), DateTime(2027, 1, 8, 20));
    expect(to(DateTime.tuesday), DateTime(2027, 1, 12, 20));
  });

  test('the series survives JSON; an older event has none', () {
    final e = _first(DateTime.utc(2027, 1, 5, 16)).copyWith(seriesEnds: true);
    final back = ChoirEvent.fromJson(e.toJson());
    expect((back.seriesId, back.week, back.seriesEnds), ('s', 0, true));
    final own = ChoirEvent(
      id: 'e',
      choirId: 'c',
      kind: EventKind.concert,
      title: 'Konser',
      startsAt: DateTime.utc(2027, 1, 5, 16),
      createdAt: DateTime.utc(2027),
    );
    expect(own.toJson().keys, isNot(contains('seriesId')));
    expect(ChoirEvent.fromJson(own.toJson()).isWeekly, isFalse);
    // Older apps and the server know only these two kinds.
    expect(EventKind.values.map((k) => k.name), ['rehearsal', 'concert']);
  });
}
