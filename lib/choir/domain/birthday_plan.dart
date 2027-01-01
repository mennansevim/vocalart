import '../../domain/lang.dart';
import 'singer_profile.dart';

/// The conductor's birthday reminders (KORO-KIMLIK-01), planned on the phone
/// from the notes kept there.

/// Days before a birthday that can be chosen.
const birthdayLeads = [0, 1, 7];

/// Local hour of a reminder.
const birthdayHour = 9;

/// iOS keeps 64 pending notifications for the whole app and the practice
/// plan uses up to 16. The plan is made again at every start, so the nearest
/// ones are enough.
const maxBirthdayNotes = 24;

/// One choir's birthdays and the days before them to speak up.
typedef BirthdayBook = ({
  String choir,
  Set<int> leads,
  List<(String, Birthday)> people,
});

class BirthdayNote {
  const BirthdayNote(this.at, this.title, this.body);

  /// Local time.
  final DateTime at;
  final String title;
  final String body;

  @override
  String toString() => '$at|$title|$body';
}

/// The nearest reminders after [now], soonest first. Birthdays of one choir
/// on one day share a reminder.
List<BirthdayNote> planBirthdays(Iterable<BirthdayBook> books, DateTime time) {
  final now = time.toLocal();
  final notes = <BirthdayNote>[];
  for (final book in books) {
    for (final lead in book.leads) {
      final byDay = <DateTime, List<(String, int?)>>{};
      for (final (name, birthday) in book.people) {
        DateTime at(DateTime day) =>
            DateTime(day.year, day.month, day.day - lead, birthdayHour);
        var day = birthday.next(now);
        if (!at(day).isAfter(now)) day = birthday.inYear(day.year + 1);
        (byDay[day] ??= []).add((name, birthday.ageOn(day)));
      }
      for (final MapEntry(key: day, value: people) in byDay.entries) {
        people.sort((a, b) => a.$1.compareTo(b.$1));
        notes.add(
          BirthdayNote(
            DateTime(day.year, day.month, day.day - lead, birthdayHour),
            _title(lead, [for (final p in people) p.$1]),
            _body(book.choir, people),
          ),
        );
      }
    }
  }
  notes.sort((a, b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.title.compareTo(b.title);
  });
  return notes.take(maxBirthdayNotes).toList();
}

String _title(int lead, List<String> names) {
  final who = names.join(', ');
  return switch (lead) {
    0 => tr('Bugün doğum günü: $who', 'Birthday today: $who'),
    1 => tr('Yarın doğum günü: $who', 'Birthday tomorrow: $who'),
    _ => tr('$lead gün sonra doğum günü: $who', 'Birthday in $lead days: $who'),
  };
}

/// "34 yaşına giriyor · Koro"; with several people each age has its name.
String _body(String choir, List<(String, int?)> people) {
  final ages = [
    for (final (name, age) in people)
      if (age != null && age > 0)
        people.length == 1
            ? tr('$age yaşına giriyor', 'Turning $age')
            : '$name: $age',
  ];
  return [...ages, choir].join(' · ');
}
