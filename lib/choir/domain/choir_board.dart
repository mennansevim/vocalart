import 'assignment.dart';
import 'choir.dart';
import 'event.dart';
import 'submission.dart';

/// What happens in the choir now, for the conductor's board
/// (KORO-KIMLIK-01): who said they are coming, who sent their homework, and
/// who has gone quiet. Counts of answers and takes only. An answer is not
/// attendance, and no answer is never counted as absent.

class PartTurnout {
  const PartTurnout({
    required this.coming,
    required this.maybe,
    required this.notComing,
    required this.silent,
  });
  final int coming, maybe, notComing, silent;
  int get total => coming + maybe + notComing + silent;

  /// Everyone who has not said no.
  int get possible => total - notComing;
}

class EventTurnout {
  EventTurnout(this.event, this.singers, Iterable<EventRsvp> answers)
    : _answers = {
        for (final r in answers)
          if (r.eventId == event.id) r.memberId: r.answer,
      };

  final ChoirEvent event;
  final List<ChoirMember> singers;
  final Map<String, RsvpAnswer> _answers;

  PartTurnout _of(Iterable<ChoirMember> who) {
    int n(RsvpAnswer? a) => who.where((m) => _answers[m.userId] == a).length;
    return PartTurnout(
      coming: n(RsvpAnswer.coming),
      maybe: n(RsvpAnswer.maybe),
      notComing: n(RsvpAnswer.notComing),
      silent: n(null),
    );
  }

  PartTurnout get all => _of(singers);
  PartTurnout part(ChoirPart p) => _of(singers.where((m) => m.part == p));

  /// Parts that someone's "no" leaves with one singer or none, however the
  /// others answer. [unasked] are the singers outside the app: nobody asked
  /// them, so they still count as possible.
  List<(ChoirPart, int)> thin([Map<ChoirPart, int> unasked = const {}]) => [
    for (final p in ChoirPart.values)
      if (part(p) case final t when t.notComing > 0)
        if (t.possible + (unasked[p] ?? 0) case final left when left <= 1)
          (p, left),
  ];
}

/// Where one assignment stands, singer by singer.
class HomeworkState {
  HomeworkState(
    this.assignment,
    Iterable<ChoirMember> singers,
    Iterable<Submission> takes, [
    Iterable<ReadyMark> marks = const [],
  ]) : asked = [
         for (final m in singers)
           if (m.part != null && assignment.includes(m.part!)) m,
       ],
       _sent = {
         for (final s in takes)
           if (s.assignmentId == assignment.id &&
               s.status != SubmissionStatus.draft &&
               s.status != SubmissionStatus.revisionRequested)
             (s.memberId, s.pieceId, s.part),
       },
       _marked = {
         for (final r in marks)
           if (r.assignmentId == assignment.id) (r.memberId, r.pieceId, r.part),
       };

  final Assignment assignment;
  final List<ChoirMember> asked;
  final Set<(String, String, ChoirPart)> _sent, _marked;

  /// Every piece is sent and none is asked for again. A take sung for a part
  /// the singer has left does not count, as on the assignment's own page.
  bool isDone(ChoirMember m) =>
      assignment.pieces.every((p) => _sent.contains((m.userId, p.id, m.part!)));

  /// Singers who said "ready" for every piece: their own word, not a check.
  int get ready => asked
      .where(
        (m) => assignment.pieces.every(
          (p) => _marked.contains((m.userId, p.id, m.part!)),
        ),
      )
      .length;

  int get done => asked.where(isDone).length;
  List<ChoirMember> get waiting => [
    for (final m in asked)
      if (!isDone(m)) m,
  ];

  /// (done, asked) in [p]; null when the assignment is not for it.
  (int, int)? part(ChoirPart p) {
    if (!assignment.includes(p)) return null;
    final who = asked.where((m) => m.part == p);
    return (who.where(isDone).length, who.length);
  }
}

/// How many finished assignments in a row say that a singer is quiet.
const quietAfter = 3;

/// Singers who sent nothing at all for the last [quietAfter] assignments
/// that were theirs to do: past their date or closed, for their part, and
/// given after they joined. Fewer than that says nothing about anyone, and
/// one who marked a piece ready is at work, take or no take.
List<ChoirMember> quietSingers({
  required Iterable<ChoirMember> singers,
  required Iterable<Assignment> assignments,
  required Iterable<Submission> takes,
  Iterable<ReadyMark> marks = const [],
  required DateTime now,
}) {
  final over = [
    for (final a in assignments)
      if (a.isClosed || a.isLate(now)) a,
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  final sent = {
    for (final s in takes)
      if (s.status != SubmissionStatus.draft) (s.memberId, s.assignmentId),
    for (final r in marks) (r.memberId, r.assignmentId),
  };
  return [
    for (final m in singers)
      if (m.part case final part?)
        if (over
                .where(
                  (a) => a.includes(part) && a.createdAt.isAfter(m.joinedAt),
                )
                .take(quietAfter)
                .toList()
            case final theirs
            when theirs.length == quietAfter &&
                !theirs.any((a) => sent.contains((m.userId, a.id))))
          m,
  ];
}

/// Singers who joined within [within].
List<ChoirMember> newSingers(
  Iterable<ChoirMember> singers,
  DateTime now, {
  Duration within = const Duration(days: 30),
}) => [
  for (final m in singers)
    if (now.difference(m.joinedAt) < within) m,
];
