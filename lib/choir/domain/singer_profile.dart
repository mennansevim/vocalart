import 'choir.dart';
import 'choir_json.dart';

/// What the conductor writes down about one singer (KORO-KIMLIK-01); what
/// the singer enters is a MemberCard. It
/// stays on the conductor's phone: never in the sync, the choir package or a
/// singer's app. Everything is optional, and what is not known stays null:
/// an unknown age or range is never counted as zero or as "cannot".

/// A day to celebrate. The year is optional: without it there is a birthday
/// but no age.
class Birthday {
  Birthday({required this.day, required this.month, this.year}) {
    // 2000 is a leap year: 29 February without a year is a real birthday.
    final d = DateTime(year ?? 2000, month, day);
    if (month < 1 || month > 12 || d.month != month || d.day != day) {
      throw ArgumentError('Not a day of the year');
    }
    if (year != null && year! < 1900) throw ArgumentError('Birth year');
  }

  final int day;
  final int month;
  final int? year;

  /// "14.3.1998", "14/03/98"-like input: day, month and, if given, a
  /// four-digit year. Null when it is not a day, or is after [today].
  static Birthday? parse(String raw, {required DateTime today}) {
    final bits = raw.trim().split(RegExp(r'[^0-9]+'))
      ..removeWhere((b) => b.isEmpty);
    if (bits.length < 2 || bits.length > 3) return null;
    if (bits[0].length > 2 || bits[1].length > 2) return null;
    if (bits.length == 3 && bits[2].length != 4) return null;
    final year = bits.length == 3 ? int.parse(bits[2]) : null;
    try {
      final b = Birthday(
        day: int.parse(bits[0]),
        month: int.parse(bits[1]),
        year: year,
      );
      if (year != null && DateTime(year, b.month, b.day).isAfter(today)) {
        return null;
      }
      return b;
    } on ArgumentError {
      return null;
    }
  }

  /// "14.03.1998", or "14.03" without a year: what [parse] reads back.
  String get text => [
    day.toString().padLeft(2, '0'),
    month.toString().padLeft(2, '0'),
    if (year != null) '$year',
  ].join('.');

  /// The day it is kept in [inYear]: 29 February is kept on the 28th when
  /// that year has none.
  DateTime inYear(int inYear) {
    final d = DateTime(inYear, month, day);
    return d.month == month ? d : DateTime(inYear, month, day - 1);
  }

  /// The next one from [today] on, today included.
  DateTime next(DateTime today) {
    final start = DateTime(today.year, today.month, today.day);
    final d = inYear(today.year);
    return d.isBefore(start) ? inYear(today.year + 1) : d;
  }

  /// Whole days until [next]; 0 is today.
  int daysUntil(DateTime today) {
    final n = next(today);
    return DateTime.utc(
      n.year,
      n.month,
      n.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  }

  /// Age on [date] in whole years; null without a year.
  int? ageOn(DateTime date) {
    final y = year;
    if (y == null) return null;
    final had = !DateTime(
      date.year,
      date.month,
      date.day,
    ).isBefore(inYear(date.year));
    final age = date.year - y - (had ? 0 : 1);
    return age < 0 ? null : age;
  }

  Map<String, Object?> toJson() => {
    'day': day,
    'month': month,
    if (year != null) 'year': year,
  };

  factory Birthday.fromJson(Map<String, Object?> json) {
    try {
      return Birthday(
        day: req<int>(json, 'day'),
        month: req<int>(json, 'month'),
        year: opt<int>(json, 'year'),
      );
    } on ArgumentError catch (e) {
      throw FormatException('choir: birthday ${e.message}');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Birthday &&
      other.day == day &&
      other.month == month &&
      other.year == year;
  @override
  int get hashCode => Object.hash(day, month, year);
}

/// Lowest and highest note, both sung.
class NoteSpan {
  NoteSpan(this.low, this.high) {
    if (low < minMidi || high > maxMidi || high <= low) {
      throw ArgumentError('Two different notes in $minMidi–$maxMidi');
    }
  }

  /// The same bounds as a shared range test.
  static const minMidi = 24, maxMidi = 96;

  final int low;
  final int high;

  int get semitones => high - low;
  bool reaches(int midi) => midi >= low && midi <= high;

  /// Share of the notes [from]–[to] inside this span, 0–1.
  double cover(int from, int to) {
    final a = from > low ? from : low, b = to < high ? to : high;
    return b < a ? 0 : (b - a + 1) / (to - from + 1);
  }

  @override
  bool operator ==(Object other) =>
      other is NoteSpan && other.low == low && other.high == high;
  @override
  int get hashCode => Object.hash(low, high);
}

/// A range the conductor heard and wrote down. Kept beside the singer's own
/// test, never mixed with it.
class HeardRange {
  const HeardRange(this.span, this.heardOn);
  final NoteSpan span;

  /// UTC.
  final DateTime heardOn;

  Map<String, Object?> toJson() => {
    'low': span.low,
    'high': span.high,
    'heardOn': writeTime(heardOn),
  };

  factory HeardRange.fromJson(Map<String, Object?> json) {
    try {
      return HeardRange(
        NoteSpan(req<int>(json, 'low'), req<int>(json, 'high')),
        reqTime(json, 'heardOn'),
      );
    } on ArgumentError catch (e) {
      throw FormatException('choir: heard range ${e.message}');
    }
  }
}

/// What a conductor listens for. Names live in the text layer.
enum SingerSkill {
  /// Sings in tune.
  tuning,
  rhythm,

  /// Reads music.
  reading,

  /// Learns and remembers quickly.
  learning,

  /// Holds the part alone against the others.
  independence,

  /// Fits into the choir's sound.
  blend,

  /// Carries long phrases.
  breath,
}

/// Three steps are enough to plan with, and too few to rank people by.
enum SkillLevel { needsHelp, steady, strong }

/// First or second voice of a divided part.
enum PartDesk { first, second }

/// One singer as the conductor knows them. [id] is the member's user id;
/// for someone who is not in the app it is made here, and [name] and [part]
/// are the conductor's own.
class SingerProfile {
  SingerProfile({
    required this.id,
    this.name,
    this.part,
    this.desk,
    this.birthday,
    this.heard,
    Map<SingerSkill, SkillLevel> skills = const {},
    this.solo = false,
    this.instrument = '',
    this.note = '',
    this.photo,
  }) : skills = Map.unmodifiable(skills) {
    if (id.trim().isEmpty) throw ArgumentError('A profile needs an id');
    if (name != null && (name!.trim().isEmpty || name!.length > maxName)) {
      throw ArgumentError('Name');
    }
    if (instrument.length > maxInstrument || note.length > maxNote) {
      throw ArgumentError('Too long');
    }
    // A bare file name: the stored notes must not reach outside the folder.
    if (photo != null && !RegExp(r'^[\w-]+\.png$').hasMatch(photo!)) {
      throw ArgumentError('Photo');
    }
  }

  static const maxName = 60, maxInstrument = 60, maxNote = 600;

  final String id;

  /// Set only for a singer who is not in the app.
  final String? name;
  final ChoirPart? part;
  final PartDesk? desk;
  final Birthday? birthday;
  final HeardRange? heard;

  /// Only what the conductor has judged.
  final Map<SingerSkill, SkillLevel> skills;

  /// Can take a solo.
  final bool solo;
  final String instrument;
  final String note;

  /// The file name of the singer's picture, beside the notes on this phone.
  final String? photo;

  bool get offApp => name != null;

  /// Nothing written down: no need to keep it.
  bool get isEmpty =>
      !offApp &&
      desk == null &&
      birthday == null &&
      heard == null &&
      skills.isEmpty &&
      !solo &&
      instrument.trim().isEmpty &&
      note.trim().isEmpty &&
      photo == null;

  /// The same notes with another birthday, or none.
  SingerProfile withBirthday(Birthday? next) => _copy(birthday: () => next);

  /// The same notes with another picture, or none.
  SingerProfile withPhoto(String? next) => _copy(photo: () => next);

  /// The same notes for [memberId]: the singer has joined in the app.
  SingerProfile joinedAs(String memberId) =>
      _copy(id: memberId, name: () => null, part: () => null);

  SingerProfile _copy({
    String? id,
    String? Function()? name,
    ChoirPart? Function()? part,
    Birthday? Function()? birthday,
    String? Function()? photo,
  }) => SingerProfile(
    id: id ?? this.id,
    name: name == null ? this.name : name(),
    part: part == null ? this.part : part(),
    desk: desk,
    birthday: birthday == null ? this.birthday : birthday(),
    heard: heard,
    skills: skills,
    solo: solo,
    instrument: instrument,
    note: note,
    photo: photo == null ? this.photo : photo(),
  );

  Map<String, Object?> toJson() => {
    'id': id,
    if (name != null) 'name': name,
    if (part != null) 'part': part!.name,
    if (desk != null) 'desk': desk!.name,
    if (birthday != null) 'birthday': birthday!.toJson(),
    if (heard != null) 'heard': heard!.toJson(),
    if (skills.isNotEmpty)
      'skills': {for (final e in skills.entries) e.key.name: e.value.name},
    if (solo) 'solo': true,
    if (instrument.isNotEmpty) 'instrument': instrument,
    if (note.isNotEmpty) 'note': note,
    if (photo != null) 'photo': photo,
  };

  factory SingerProfile.fromJson(Map<String, Object?> json) {
    final skills = opt<Map<String, Object?>>(json, 'skills') ?? const {};
    final birthday = opt<Map<String, Object?>>(json, 'birthday');
    final heard = opt<Map<String, Object?>>(json, 'heard');
    try {
      return SingerProfile(
        id: reqId(json, 'id'),
        name: opt<String>(json, 'name'),
        part: optEnum(json, 'part', ChoirPart.values),
        desk: optEnum(json, 'desk', PartDesk.values),
        birthday: birthday == null ? null : Birthday.fromJson(birthday),
        heard: heard == null ? null : HeardRange.fromJson(heard),
        skills: {
          for (final key in skills.keys)
            reqEnum({'skill': key}, 'skill', SingerSkill.values): reqEnum(
              skills,
              key,
              SkillLevel.values,
            ),
        },
        solo: opt<bool>(json, 'solo') ?? false,
        instrument: opt<String>(json, 'instrument') ?? '',
        note: opt<String>(json, 'note') ?? '',
        photo: opt<String>(json, 'photo'),
      );
    } on ArgumentError catch (e) {
      throw FormatException('choir: profile ${e.message}');
    }
  }
}
