import 'choir.dart';
import 'choir_json.dart';

/// What the choir meets for.
enum EventKind { rehearsal, concert }

/// A rehearsal or a concert on the choir's calendar. The conductor writes
/// it; every member sees it.
class ChoirEvent {
  ChoirEvent({
    required this.id,
    required this.choirId,
    required this.kind,
    required this.title,
    required this.startsAt,
    required this.createdAt,
    this.place = '',
    this.note = '',
    this.seriesId,
    this.week,
    this.seriesEnds = false,
  }) {
    if (id.trim().isEmpty || choirId.trim().isEmpty) {
      throw ArgumentError('Event needs ids');
    }
    if ((seriesId == null) != (week == null)) {
      throw ArgumentError('A weekly event needs both its series and its week');
    }
    if (title.trim().isEmpty) throw ArgumentError('Event needs a title');
    if (title.length > maxTitle ||
        place.length > maxPlace ||
        note.length > maxNote) {
      throw ArgumentError('Event text is too long');
    }
  }

  static const maxTitle = 80;
  static const maxPlace = 120;
  static const maxNote = 500;

  final String id;
  final String choirId;
  final EventKind kind;
  final String title;

  /// UTC; shown in the device's time zone.
  final DateTime startsAt;
  final DateTime createdAt;
  final String place;
  final String note;

  /// The weekly rehearsal this one belongs to, and its number in it; null
  /// for a rehearsal or concert of its own (see `weekly_rehearsal.dart`).
  /// Every week is an event like any other, so an older app, which does not
  /// know these two, still shows and answers each of them.
  final String? seriesId;
  final int? week;

  /// The conductor ended the series with this week: no more are added.
  final bool seriesEnds;

  bool get isWeekly => seriesId != null;

  ChoirEvent copyWith({
    String? id,
    String? title,
    DateTime? startsAt,
    String? place,
    String? note,
    int? week,
    bool? seriesEnds,
  }) => ChoirEvent(
    id: id ?? this.id,
    choirId: choirId,
    kind: kind,
    title: title ?? this.title,
    startsAt: startsAt ?? this.startsAt,
    createdAt: createdAt,
    place: place ?? this.place,
    note: note ?? this.note,
    seriesId: seriesId,
    week: week ?? this.week,
    seriesEnds: seriesEnds ?? this.seriesEnds,
  );

  /// Still to come, or started less than [grace] ago.
  bool isUpcoming(DateTime now, {Duration grace = const Duration(hours: 3)}) =>
      startsAt.add(grace).isAfter(now);

  Map<String, Object?> toJson() => {
    'id': id,
    'choirId': choirId,
    'kind': kind.name,
    'title': title,
    'startsAt': writeTime(startsAt),
    'createdAt': writeTime(createdAt),
    'place': place,
    'note': note,
    if (isWeekly) ...{
      'seriesId': seriesId,
      'week': week,
      if (seriesEnds) 'seriesEnds': true,
    },
  };

  factory ChoirEvent.fromJson(Map<String, Object?> json) => ChoirEvent(
    id: reqId(json, 'id'),
    choirId: reqId(json, 'choirId'),
    kind: reqEnum(json, 'kind', EventKind.values),
    title: req<String>(json, 'title'),
    startsAt: reqTime(json, 'startsAt'),
    createdAt: reqTime(json, 'createdAt'),
    place: opt<String>(json, 'place') ?? '',
    note: opt<String>(json, 'note') ?? '',
    seriesId: opt<String>(json, 'seriesId'),
    week: opt<int>(json, 'week'),
    seriesEnds: opt<bool>(json, 'seriesEnds') ?? false,
  );
}

/// A member's answer to "are you coming?".
enum RsvpAnswer { coming, maybe, notComing }

/// One member's answer for one event. The member writes it; the member and
/// the conductor read it (see `ChoirAccess.canSeeRsvp`).
class EventRsvp {
  EventRsvp({
    required this.choirId,
    required this.eventId,
    required this.memberId,
    required this.answer,
    required this.updatedAt,
    this.note = '',
  }) {
    if (choirId.trim().isEmpty ||
        eventId.trim().isEmpty ||
        memberId.trim().isEmpty) {
      throw ArgumentError('Answer needs ids');
    }
    if (note.length > maxNote) throw ArgumentError('Answer note is too long');
  }

  static const maxNote = 200;

  final String choirId;
  final String eventId;
  final String memberId;
  final RsvpAnswer answer;
  final DateTime updatedAt;
  final String note;

  Map<String, Object?> toJson() => {
    'choirId': choirId,
    'eventId': eventId,
    'memberId': memberId,
    'answer': answer.name,
    'updatedAt': writeTime(updatedAt),
    'note': note,
  };

  factory EventRsvp.fromJson(Map<String, Object?> json) => EventRsvp(
    choirId: reqId(json, 'choirId'),
    eventId: reqId(json, 'eventId'),
    memberId: reqId(json, 'memberId'),
    answer: reqEnum(json, 'answer', RsvpAnswer.values),
    updatedAt: reqTime(json, 'updatedAt'),
    note: opt<String>(json, 'note') ?? '',
  );
}

/// A singer's own word that they can hold their part of a piece alone
/// (the last step of the part ladder). A self-report, never a measurement:
/// nothing checks it, and screens label it so.
class ReadyMark {
  ReadyMark({
    required this.choirId,
    required this.assignmentId,
    required this.pieceId,
    required this.memberId,
    required this.part,
    required this.markedAt,
  }) {
    if (choirId.trim().isEmpty ||
        assignmentId.trim().isEmpty ||
        pieceId.trim().isEmpty ||
        memberId.trim().isEmpty) {
      throw ArgumentError('Ready mark needs ids');
    }
  }

  final String choirId;
  final String assignmentId;
  final String pieceId;
  final String memberId;

  /// The part the singer held when they marked it.
  final ChoirPart part;
  final DateTime markedAt;

  Map<String, Object?> toJson() => {
    'choirId': choirId,
    'assignmentId': assignmentId,
    'pieceId': pieceId,
    'memberId': memberId,
    'part': part.name,
    'markedAt': writeTime(markedAt),
  };

  factory ReadyMark.fromJson(Map<String, Object?> json) => ReadyMark(
    choirId: reqId(json, 'choirId'),
    assignmentId: reqId(json, 'assignmentId'),
    pieceId: reqId(json, 'pieceId'),
    memberId: reqId(json, 'memberId'),
    part: reqEnum(json, 'part', ChoirPart.values),
    markedAt: reqTime(json, 'markedAt'),
  );
}

/// How many of [part]'s current singers marked [pieceId] ready. A mark made
/// under another part (the singer was moved since) does not count.
int readyCount({
  required String assignmentId,
  required String pieceId,
  required ChoirPart part,
  required List<ChoirMember> members,
  required List<ReadyMark> marks,
}) {
  final singers = {
    for (final m in members)
      if (m.isSinger && m.part == part) m.userId,
  };
  return marks
      .where(
        (r) =>
            r.assignmentId == assignmentId &&
            r.pieceId == pieceId &&
            r.part == part &&
            singers.contains(r.memberId),
      )
      .map((r) => r.memberId)
      .toSet()
      .length;
}
