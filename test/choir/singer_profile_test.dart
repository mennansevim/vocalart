// KORO-KIMLIK-01: birthdays, ranges, the choir's figures and the reminders.
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/domain/birthday_plan.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/choir/domain/choir_identity.dart';
import 'package:resonia/choir/domain/range_result.dart';
import 'package:resonia/choir/domain/singer_profile.dart';

final now = DateTime(2027, 1, 1, 12);

Birthday? parse(String s) => Birthday.parse(s, today: now);

RosterSinger singer(
  String id,
  ChoirPart? part, {
  (int, int)? heard,
  Birthday? birthday,
  Map<SingerSkill, SkillLevel> skills = const {},
  SharedRange? test,
  DateTime? heardOn,
}) => RosterSinger(
  id: id,
  name: id,
  part: part,
  test: test,
  profile: SingerProfile(
    id: id,
    birthday: birthday,
    skills: skills,
    heard: heard == null
        ? null
        : HeardRange(NoteSpan(heard.$1, heard.$2), heardOn ?? now.toUtc()),
  ),
);

void main() {
  group('a birthday', () {
    test('is read from what people type', () {
      expect(parse('14.03.1998')!.text, '14.03.1998');
      expect(parse('4/3/1998')!.text, '04.03.1998');
      expect(parse('14.03')!.year, isNull);
      expect(parse('29.02')!.text, '29.02');
      for (final bad in [
        '',
        '14',
        '31.02.1998',
        '29.02.1999',
        '14.13.1998',
        '14.03.98',
        '14.03.1850',
        '02.01.2027', // tomorrow
      ]) {
        expect(parse(bad), isNull, reason: bad);
      }
    });

    test('counts the age from the day itself', () {
      final b = Birthday(day: 14, month: 3, year: 1998);
      expect(b.ageOn(DateTime(2027, 3, 13, 23, 59)), 28);
      expect(b.ageOn(DateTime(2027, 3, 14)), 29);
      expect(b.daysUntil(DateTime(2027, 3, 14, 20)), 0);
      expect(b.daysUntil(DateTime(2027, 3, 15)), 365);
      expect(Birthday(day: 14, month: 3).ageOn(now), isNull);
    });

    test('of 29 February is kept on the 28th in other years', () {
      final b = Birthday(day: 29, month: 2, year: 2008);
      expect(b.next(DateTime(2027, 1, 1)), DateTime(2027, 2, 28));
      expect(b.next(DateTime(2028, 1, 1)), DateTime(2028, 2, 29));
      expect(b.ageOn(DateTime(2027, 2, 27)), 18);
      expect(b.ageOn(DateTime(2027, 2, 28)), 19);
    });
  });

  test('a profile survives storage', () {
    final p = SingerProfile(
      id: 'x',
      name: 'Ali',
      part: ChoirPart.tenor,
      desk: PartDesk.second,
      birthday: Birthday(day: 1, month: 2, year: 1990),
      heard: HeardRange(NoteSpan(48, 69), DateTime.utc(2026, 12, 1)),
      skills: const {SingerSkill.tuning: SkillLevel.strong},
      solo: true,
      instrument: 'keman',
      note: 'Salı gelemez',
      photo: 'a1.png',
    );
    expect(SingerProfile.fromJson(p.toJson()).toJson(), p.toJson());
    expect(p.joinedAs('m1').photo, 'a1.png');
    expect(p.withPhoto(null).photo, isNull);
    expect(p.withPhoto('b.png').note, p.note);
    expect(SingerProfile(id: 'x', photo: 'a.png').isEmpty, isFalse);
    // A stored name cannot lead out of the pictures' folder.
    expect(
      () => SingerProfile.fromJson({'id': 'x', 'photo': '../a.png'}),
      throwsA(anything),
    );
    expect(SingerProfile(id: 'x').isEmpty, isTrue);
    expect(p.joinedAs('m1').offApp, isFalse);
    expect(p.joinedAs('m1').heard!.span, NoteSpan(48, 69));
  });

  test('names stand in the order of the Turkish alphabet', () {
    final names = [
      'Zeynep', 'Çiğdem', 'İpek', 'Irmak', 'Cem', 'Şule', 'Ali Can', //
      'Ali', 'Umut', 'Ümit', 'Su', 'ibo',
    ]..sort(compareNames);
    expect(names, [
      'Ali', 'Ali Can', 'Cem', 'Çiğdem', 'Irmak', 'ibo', 'İpek', //
      'Su', 'Şule', 'Umut', 'Ümit', 'Zeynep',
    ]);
  });

  test('the newer range counts, and it says which one it is', () {
    SharedRange test(DateTime at) => SharedRange(
      choirId: 'c',
      memberId: 'a',
      lowMidi: 60,
      highMidi: 79,
      matchScore: 80,
      modelVersion: 'v',
      measuredAt: at.toUtc(),
    );
    final heard = singer(
      'a',
      ChoirPart.soprano,
      heard: (57, 81),
      heardOn: DateTime.utc(2026, 12, 1),
      test: test(DateTime(2026, 11, 1)),
    );
    expect(heard.rangeSource, RangeSource.heard);
    expect(heard.range, NoteSpan(57, 81));
    final tested = singer(
      'a',
      ChoirPart.soprano,
      heard: (57, 81),
      heardOn: DateTime.utc(2026, 12, 1),
      test: test(DateTime(2026, 12, 2)),
    );
    expect(tested.rangeSource, RangeSource.test);
    expect(tested.range, NoteSpan(60, 79));
    expect(singer('b', ChoirPart.alto).range, isNull);
  });

  group('the choir', () {
    test('counts only what is known', () {
      final c = ChoirIdentity([
        singer(
          'a',
          ChoirPart.soprano,
          birthday: Birthday(day: 1, month: 1, year: 2007),
          heard: (60, 81),
        ),
        singer(
          'b',
          ChoirPart.soprano,
          birthday: Birthday(day: 1, month: 6, year: 1987),
        ),
        singer('c', ChoirPart.alto, birthday: Birthday(day: 2, month: 1)),
      ], now);
      expect(c.ages, [20, 39]);
      expect(c.averageAge, 29.5);
      expect(c.medianAge, 29.5);
      expect(c.rangesKnown, 1);
      expect(c.parts.keys, [ChoirPart.soprano, ChoirPart.alto]);
      expect(c.parts[ChoirPart.alto]!.averageAge, isNull);
      expect(c.parts[ChoirPart.alto]!.everyone, isNull);
      expect(c.withoutRange.map((s) => s.id), ['b', 'c']);
      expect(
        [for (final (s, d) in c.birthdays()) '${s.id} $d'],
        ['a 0', 'c 1'],
      );
      expect(ChoirIdentity(const [], now).averageAge, isNull);
    });

    test('finds who could sing in two parts', () {
      final c = ChoirIdentity([
        singer('genis', ChoirPart.tenor, heard: (40, 69)),
        singer('dar', ChoirPart.tenor, heard: (50, 67)),
        singer('kadin', ChoirPart.alto, heard: (53, 79)),
      ], now);
      expect(
        [for (final t in c.twoParts) '${t.singer.id} ${t.upper.name}'],
        ['genis tenor', 'kadin soprano'],
      );
      // One line a singer, with every part they reach.
      expect(
        [
          for (final (s, parts) in c.flexible)
            '${s.id} ${parts.map((p) => p.name).join(' ')}',
        ],
        ['genis tenor bass', 'kadin soprano alto'],
      );
    });

    test('never takes an alto for a tenor, nor a tenor for an alto', () {
      // Both reach over 80% of the other one's notes.
      final c = ChoirIdentity([
        singer('alto', ChoirPart.alto, heard: (52, 74)),
        singer('tenor', ChoirPart.tenor, heard: (48, 72)),
        // Nearer to the tenor's notes by far, and still a woman's voice.
        singer('pes', ChoirPart.alto, heard: (48, 62)),
      ], now);
      expect(coverOf(NoteSpan(52, 74), ChoirPart.tenor), greaterThan(0.8));
      expect(coverOf(NoteSpan(48, 72), ChoirPart.alto), greaterThan(0.8));
      for (final (s, parts) in c.flexible) {
        expect(parts.toSet(), {s.part, s.part!.neighbour}, reason: s.id);
      }
      expect(c.concerns.whereType<NearerPart>(), isEmpty);
    });

    test('points at what deserves a look', () {
      final c = ChoirIdentity([
        for (var i = 0; i < 6; i++)
          singer(
            's$i',
            ChoirPart.soprano,
            heard: (60, i == 0 ? 81 : 76),
            skills: const {SingerSkill.independence: SkillLevel.steady},
          ),
        singer(
          'b0',
          ChoirPart.bass,
          heard: (48, 69),
          birthday: Birthday(day: 1, month: 1, year: 2012),
        ),
      ], now);
      final found = c.concerns;
      expect(found.whereType<SmallPart>().single.count, 1);
      expect(found.whereType<UnevenParts>().single.leastCount, 1);
      final thin = found.whereType<ThinEdge>().single;
      expect((thin.midi, thin.reaching, thin.known), (81, 1, 6));
      expect(found.whereType<NoAnchor>().single.part, ChoirPart.soprano);
      expect(found.whereType<NearerPart>().single.other, ChoirPart.tenor);
      expect(found.whereType<YoungSingers>().single.count, 1);
      // One unknown judgement is not "nobody".
      expect(
        ChoirIdentity([
          singer('a', ChoirPart.alto),
        ], now).concerns.whereType<NoAnchor>(),
        isEmpty,
      );
    });
  });

  group('the reminders', () {
    final ali = ('Ali', Birthday(day: 5, month: 1, year: 1990));
    test('come at nine, on the chosen days, once for shared birthdays', () {
      final notes = planBirthdays([
        (
          choir: 'Koro',
          leads: {0, 7},
          people: [
            ('Veli', Birthday(day: 5, month: 1)),
            ali,
            ('Ece', Birthday(day: 1, month: 1)), // nine has passed today
          ],
        ),
      ], now);
      expect(notes.first.at, DateTime(2027, 1, 5, 9));
      expect(notes.first.title, contains('Ali, Veli'));
      expect(notes.first.body, contains('Ali: 37'));
      // A week before the 5th has passed: next year's.
      expect(
        notes.map((n) => n.at),
        containsAll([DateTime(2027, 12, 29, 9), DateTime(2028, 1, 1, 9)]),
      );
      expect(notes, hasLength(4));
    });

    test('stay few enough for the phone, the nearest first', () {
      final notes = planBirthdays([
        (
          choir: 'Koro',
          leads: {0, 1, 7},
          people: [
            for (var i = 0; i < 60; i++)
              ('k$i', Birthday(day: i % 28 + 1, month: i % 12 + 1)),
          ],
        ),
      ], now);
      expect(notes, hasLength(maxBirthdayNotes));
      expect([
        for (final n in notes) n.at,
      ], [for (final n in notes) n.at]..sort());
      expect(notes.first.at.isAfter(now), isTrue);
    });
  });
}
