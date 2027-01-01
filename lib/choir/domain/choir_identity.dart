import 'dart:math' as math;

import 'choir.dart';
import 'member_card.dart';
import 'range_result.dart';
import 'singer_profile.dart';

/// The conductor's picture of the choir (KORO-KIMLIK-01): who sings where,
/// how old, how far each voice reaches, and what to look at. Fixed rules on
/// known facts only. Every figure says how many people it comes from;
/// nobody is ranked, and no voice type is named. The thresholds are drafts
/// without an educator's approval.

enum RangeSource {
  /// The singer's own range test, which they shared with the choir.
  test,

  /// What the conductor heard and wrote down.
  heard,
}

/// A member or a singer outside the app, with everything the conductor may
/// see of them.
class RosterSinger {
  const RosterSinger({
    required this.id,
    required this.name,
    required this.part,
    this.leads = false,
    this.test,
    this.profile,
    this.card,
  });

  final String id;
  final String name;
  final ChoirPart? part;
  final bool leads;
  final SharedRange? test;
  final SingerProfile? profile;

  /// What the singer entered themselves; it comes before the conductor's
  /// notes.
  final MemberCard? card;

  Birthday? get birthday => card?.birthday ?? profile?.birthday;

  bool get offApp => profile?.offApp ?? false;

  /// The newer of the two; they are never mixed.
  RangeSource? get rangeSource {
    final heard = profile?.heard;
    if (test == null) return heard == null ? null : RangeSource.heard;
    return heard != null && heard.heardOn.isAfter(test!.measuredAt)
        ? RangeSource.heard
        : RangeSource.test;
  }

  NoteSpan? get range => switch (rangeSource) {
    null => null,
    RangeSource.test => NoteSpan(test!.lowMidi, test!.highMidi),
    RangeSource.heard => profile!.heard!.span,
  };

  DateTime? get rangeOn => switch (rangeSource) {
    null => null,
    RangeSource.test => test!.measuredAt,
    RangeSource.heard => profile!.heard!.heardOn,
  };

  int? ageOn(DateTime date) => birthday?.ageOn(date);

  SkillLevel? skill(SingerSkill s) => profile?.skills[s];
}

/// The singers of one choir in part order, then by name.
List<RosterSinger> rosterOf({
  required Iterable<ChoirMember> singers,
  required Iterable<SharedRange> ranges,
  required Map<String, SingerProfile> profiles,
  Map<String, MemberCard> cards = const {},
}) {
  final tests = {for (final r in ranges) r.memberId: r};
  return [
    for (final m in singers)
      RosterSinger(
        id: m.userId,
        name: m.displayName,
        part: m.part,
        leads: m.leadsPart,
        test: tests[m.userId],
        profile: profiles[m.userId],
        card: cards[m.userId],
      ),
    for (final p in profiles.values)
      if (p.offApp)
        RosterSinger(id: p.id, name: p.name!, part: p.part, profile: p),
  ]..sort((a, b) {
    final byPart = (a.part?.index ?? 9) - (b.part?.index ?? 9);
    return byPart != 0 ? byPart : compareNames(a.name, b.name);
  });
}

const _letters = 'aâbcçdefgğhıiîjklmnoöpqrsştuûüvwxyz';

/// Names in the order of the Turkish alphabet: Çiğdem after Cem, İpek
/// before Kaan. By code unit both would come after Zeynep.
int compareNames(String a, String b) {
  List<int> keys(String name) => [
    for (final c
        in name
            .replaceAll('İ', 'i')
            .replaceAll('I', 'ı')
            .toLowerCase()
            .split(''))
      switch (_letters.indexOf(c)) {
        // Spaces and dots come before letters, other scripts after.
        -1 => c.codeUnitAt(0) < 0x80 ? c.codeUnitAt(0) : 1000 + c.codeUnitAt(0),
        final i => 200 + i,
      },
  ];
  final x = keys(a), y = keys(b);
  for (var i = 0; i < x.length && i < y.length; i++) {
    if (x[i] != y[i]) return x[i] - y[i];
  }
  return x.length - y.length;
}

/// Share of [part]'s usual notes that [span] reaches, 0–1.
double coverOf(NoteSpan span, ChoirPart part) =>
    span.cover(part.voice.low, part.voice.high);

class PartSummary {
  PartSummary(this.part, this.singers, DateTime now)
    : spans = [for (final s in singers) ?s.range],
      ages = [for (final s in singers) ?s.ageOn(now)];

  final ChoirPart part;
  final List<RosterSinger> singers;

  /// Ranges that are known; the others are not counted anywhere.
  final List<NoteSpan> spans;
  final List<int> ages;

  int get count => singers.length;
  double? get averageAge =>
      ages.isEmpty ? null : ages.reduce((a, b) => a + b) / ages.length;

  /// How many of the known ranges reach [midi].
  int reaching(int midi) => spans.where((s) => s.reaches(midi)).length;

  /// From the lowest to the highest note anyone reaches.
  (int, int)? get anyone => spans.isEmpty
      ? null
      : (
          spans.map((s) => s.low).reduce(math.min),
          spans.map((s) => s.high).reduce(math.max),
        );

  /// The notes every known range reaches; null when there is no such note.
  (int, int)? get everyone {
    if (spans.isEmpty) return null;
    final low = spans.map((s) => s.low).reduce(math.max);
    final high = spans.map((s) => s.high).reduce(math.min);
    return high < low ? null : (low, high);
  }

  /// Singers judged [SkillLevel.strong] in [skill], of those judged at all.
  (int, int) strongIn(SingerSkill skill) => (
    singers.where((s) => s.skill(skill) == SkillLevel.strong).length,
    singers.where((s) => s.skill(skill) != null).length,
  );
}

enum AgeBand {
  under18(0, 17),
  from18(18, 29),
  from30(30, 44),
  from45(45, 59),
  from60(60, 200);

  const AgeBand(this.low, this.high);
  final int low, high;
}

/// Someone whose range covers most of two neighbouring parts.
class TwoPartSinger {
  const TwoPartSinger(this.singer, this.upper, this.lower);
  final RosterSinger singer;
  final ChoirPart upper, lower;
  double get upperCover => coverOf(singer.range!, upper);
  double get lowerCover => coverOf(singer.range!, lower);
}

/// Something worth the conductor's look, as plain facts.
sealed class Concern {
  const Concern();
}

/// One or two singers: one missing leaves the part alone or empty.
class SmallPart extends Concern {
  const SmallPart(this.part, this.count);
  final ChoirPart part;
  final int count;
}

class UnevenParts extends Concern {
  const UnevenParts(this.most, this.mostCount, this.least, this.leastCount);
  final ChoirPart most, least;
  final int mostCount, leastCount;
}

/// Everyone in the part was judged and nobody holds it alone.
class NoAnchor extends Concern {
  const NoAnchor(this.part);
  final ChoirPart part;
}

/// Less than half of the known ranges reach an end of the part's usual
/// notes.
class ThinEdge extends Concern {
  const ThinEdge(this.part, this.midi, this.reaching, this.known);
  final ChoirPart part;
  final int midi, reaching, known;
}

class NearerPart extends Concern {
  const NearerPart(this.singer, this.other);
  final RosterSinger singer;
  final ChoirPart other;
  double get ownCover => coverOf(singer.range!, singer.part!);
  double get otherCover => coverOf(singer.range!, other);
}

class YoungSingers extends Concern {
  const YoungSingers(this.count);
  final int count;
}

class OldRanges extends Concern {
  const OldRanges(this.count);
  final int count;
}

/// Share of each part's notes that counts as "can sing in both".
const twoPartCover = 0.8;

/// How much better the other part must fit before it is mentioned.
const nearerBy = 0.2;
const smallPart = 2;
const oldRange = Duration(days: 180);

class ChoirIdentity {
  ChoirIdentity(this.singers, this.now)
    : parts = {
        for (final p in ChoirPart.values)
          if (singers.any((s) => s.part == p))
            p: PartSummary(p, [
              for (final s in singers)
                if (s.part == p) s,
            ], now),
      },
      ages = [for (final s in singers) ?s.ageOn(now)]..sort();

  final List<RosterSinger> singers;
  final DateTime now;

  /// Only parts that someone sings: a women's choir has no empty bass.
  final Map<ChoirPart, PartSummary> parts;

  /// Youngest first; people without a birth year are not here.
  final List<int> ages;

  double? get averageAge =>
      ages.isEmpty ? null : ages.reduce((a, b) => a + b) / ages.length;

  double? get medianAge => ages.isEmpty
      ? null
      : ages.length.isOdd
      ? ages[ages.length ~/ 2].toDouble()
      : (ages[ages.length ~/ 2 - 1] + ages[ages.length ~/ 2]) / 2;

  Map<AgeBand, int> get ageBands => {
    for (final b in AgeBand.values)
      b: ages.where((a) => a >= b.low && a <= b.high).length,
  };

  int get rangesKnown => singers.where((s) => s.range != null).length;

  List<RosterSinger> get withoutBirthday => [
    for (final s in singers)
      if (s.birthday == null) s,
  ];
  List<RosterSinger> get withoutRange => [
    for (final s in singers)
      if (s.range == null) s,
  ];
  List<RosterSinger> get withoutSkills => [
    for (final s in singers)
      if (s.profile?.skills.isEmpty ?? true) s,
  ];
  List<RosterSinger> get withoutPart => [
    for (final s in singers)
      if (s.part == null) s,
  ];

  /// The nearest birthdays within [days], soonest first.
  List<(RosterSinger, int)> birthdays({int days = 30}) => [
    for (final s in singers)
      if (s.birthday?.daysUntil(now) case final d? when d <= days) (s, d),
  ]..sort((a, b) => a.$2.compareTo(b.$2));

  static const _pairs = [
    (ChoirPart.soprano, ChoirPart.alto),
    (ChoirPart.alto, ChoirPart.tenor),
    (ChoirPart.tenor, ChoirPart.bass),
  ];

  /// Widest shared cover first. A singer with a part is listed only for
  /// pairs with that part.
  List<TwoPartSinger> get twoParts {
    double least(TwoPartSinger t) => math.min(t.upperCover, t.lowerCover);
    return [
      for (final s in singers)
        if (s.range != null)
          for (final (upper, lower) in _pairs)
            if (s.part == null || s.part == upper || s.part == lower)
              if (TwoPartSinger(s, upper, lower) case final t
                  when least(t) >= twoPartCover)
                t,
    ]..sort((a, b) => least(b).compareTo(least(a)));
  }

  /// [twoParts] by singer: the parts each reaches, highest first. An alto
  /// who could go either way is one person, not two.
  List<(RosterSinger, List<ChoirPart>)> get flexible {
    final out = <RosterSinger, Set<ChoirPart>>{};
    for (final t in twoParts) {
      (out[t.singer] ??= {}).addAll([t.upper, t.lower]);
    }
    return [
      for (final e in out.entries)
        (e.key, e.value.toList()..sort((a, b) => a.index - b.index)),
    ];
  }

  List<Concern> get concerns {
    final out = <Concern>[];
    for (final p in parts.values) {
      if (p.count <= smallPart) out.add(SmallPart(p.part, p.count));
    }
    if (parts.length > 1) {
      final bySize = parts.values.toList()
        ..sort((a, b) => a.count.compareTo(b.count));
      final least = bySize.first, most = bySize.last;
      if (most.count >= 2 * least.count && most.count - least.count >= 2) {
        out.add(UnevenParts(most.part, most.count, least.part, least.count));
      }
    }
    for (final p in parts.values) {
      final known = p.spans.length;
      if (known >= 2) {
        for (final midi in [p.part.voice.high, p.part.voice.low]) {
          final n = p.reaching(midi);
          if (n * 2 < known) out.add(ThinEdge(p.part, midi, n, known));
        }
      }
      final (strong, judged) = p.strongIn(SingerSkill.independence);
      if (judged == p.count && strong == 0) out.add(NoAnchor(p.part));
    }
    for (final s in singers) {
      final span = s.range, own = s.part;
      if (span == null || own == null) continue;
      ChoirPart? best;
      for (final (a, b) in _pairs) {
        final other = own == a ? b : (own == b ? a : null);
        if (other == null) continue;
        if (coverOf(span, other) - coverOf(span, own) < nearerBy) continue;
        if (best == null || coverOf(span, other) > coverOf(span, best)) {
          best = other;
        }
      }
      if (best != null) out.add(NearerPart(s, best));
    }
    final young = ages.where((a) => a < 18).length;
    if (young > 0) out.add(YoungSingers(young));
    final old = singers
        .where(
          (s) => s.rangeOn != null && now.difference(s.rangeOn!) > oldRange,
        )
        .length;
    if (old > 0) out.add(OldRanges(old));
    return out;
  }
}
