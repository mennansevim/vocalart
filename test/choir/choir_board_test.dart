// KORO-KIMLIK-01: who is coming, whose homework is in, who has gone quiet.
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/domain/assignment.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/choir/domain/choir_board.dart';
import 'package:resonia/choir/domain/event.dart';
import 'package:resonia/choir/domain/submission.dart';

final now = DateTime.utc(2027, 1, 1, 12);
DateTime day(int d) => now.add(Duration(days: d));

ChoirMember singer(String id, ChoirPart? part, {int joined = -200}) =>
    ChoirMember(
      userId: id,
      choirId: 'c',
      displayName: id,
      role: ChoirRole.singer,
      part: part,
      joinedAt: day(joined),
    );

Assignment give(
  String id, {
  int given = -10,
  int? due,
  List<ChoirPart> parts = ChoirPart.values,
  int pieces = 1,
  bool closed = false,
}) => Assignment(
  id: id,
  choirId: 'c',
  title: id,
  parts: parts,
  pieces: [
    for (var i = 1; i <= pieces; i++)
      AssignmentPiece(id: 'p$i', title: 'p$i', mode: PieceMode.lyrics),
  ],
  createdAt: day(given),
  dueAt: due == null ? null : day(due),
  closedAt: closed ? now : null,
);

Submission take(Assignment a, ChoirMember m, {String piece = 'p1'}) =>
    Submission.start(
          id: '${a.id}${m.userId}$piece',
          assignment: a,
          pieceId: piece,
          member: m,
        )
        .attachRecording(
          assignment: a,
          recordingId: 'r',
          durationMs: 9000,
          kind: TakeKind.values.first,
        )
        .submit(a.createdAt.add(const Duration(hours: 1)));

ReadyMark ready(Assignment a, ChoirMember m, {String piece = 'p1'}) =>
    ReadyMark(
      choirId: 'c',
      assignmentId: a.id,
      pieceId: piece,
      memberId: m.userId,
      part: m.part!,
      markedAt: now,
    );

final conductor = ChoirMember(
  userId: 'sef',
  choirId: 'c',
  displayName: 'sef',
  role: ChoirRole.conductor,
  joinedAt: day(-300),
);

void main() {
  group('the turnout', () {
    final event = ChoirEvent(
      id: 'e',
      choirId: 'c',
      kind: EventKind.rehearsal,
      title: 'Prova',
      startsAt: day(2),
      createdAt: day(-2),
    );
    EventRsvp says(String who, RsvpAnswer a, {String to = 'e'}) => EventRsvp(
      choirId: 'c',
      eventId: to,
      memberId: who,
      answer: a,
      updatedAt: now,
    );
    final singers = [
      singer('s1', ChoirPart.soprano),
      singer('s2', ChoirPart.soprano),
      singer('t1', ChoirPart.tenor),
      singer('t2', ChoirPart.tenor),
      singer('b1', ChoirPart.bass),
      singer('x', null),
    ];

    test('keeps those who have not answered apart from those who cannot', () {
      final t = EventTurnout(event, singers, [
        says('s1', RsvpAnswer.coming),
        says('s2', RsvpAnswer.maybe),
        says('t1', RsvpAnswer.notComing),
        says('t2', RsvpAnswer.notComing, to: 'another'),
      ]);
      expect(
        (t.all.coming, t.all.maybe, t.all.notComing, t.all.silent),
        (1, 1, 1, 3),
      );
      final tenor = t.part(ChoirPart.tenor);
      expect((tenor.notComing, tenor.silent, tenor.total), (1, 1, 2));
    });

    test('warns only where a "no" thins a part', () {
      EventTurnout of(List<EventRsvp> a) => EventTurnout(event, singers, a);
      // One bass and no answer is not news about this rehearsal.
      expect(of([]).thin(), isEmpty);
      expect(of([says('s1', RsvpAnswer.notComing)]).thin(), [
        (ChoirPart.soprano, 1),
      ]);
      final basses = of([says('b1', RsvpAnswer.notComing)]);
      expect(basses.thin(), [(ChoirPart.bass, 0)]);
      // Two more basses who are not in the app may still come.
      expect(basses.thin({ChoirPart.bass: 2}), isEmpty);
    });
  });

  group('homework', () {
    final ece = singer('ece', ChoirPart.soprano);
    final nur = singer('nur', ChoirPart.alto);
    final bora = singer('bora', ChoirPart.bass);

    test('is done when every piece is in', () {
      final a = give(
        'a',
        pieces: 2,
        parts: [ChoirPart.soprano, ChoirPart.alto],
      );
      final h = HomeworkState(
        a,
        [ece, nur, bora],
        [take(a, ece), take(a, ece, piece: 'p2'), take(a, nur)],
      );
      expect((h.done, h.asked.length), (1, 2));
      expect(h.waiting, [nur]);
      expect(h.part(ChoirPart.soprano), (1, 1));
      expect(h.part(ChoirPart.alto), (0, 1));
      // Not theirs to do, so nothing rather than nought.
      expect(h.part(ChoirPart.bass), isNull);
    });

    test('"ready" is their word and does not finish the work', () {
      final a = give('a', pieces: 2);
      final h = HomeworkState(
        a,
        [ece, nur, bora],
        [take(a, nur), take(a, nur, piece: 'p2')],
        [
          // One piece of two is not ready yet.
          ready(a, ece),
          ready(a, nur),
          ready(a, nur, piece: 'p2'),
          ready(a, bora),
          ready(a, bora, piece: 'p2'),
          ready(give('b'), ece, piece: 'p2'),
        ],
      );
      expect((h.done, h.ready), (1, 2));
      expect(h.waiting, [ece, bora]);
    });

    test('asked for again is not done; an old part does not count', () {
      final a = give('a');
      final again = take(a, ece).review(
        conductor: conductor,
        outcome: ReviewOutcome.revisionRequested,
        now: now,
        text: 'Bir daha.',
      );
      expect(HomeworkState(a, [ece], [again]).done, 0);
      final moved = singer('ece', ChoirPart.alto);
      expect(HomeworkState(a, [moved], [take(a, ece)]).done, 0);
    });
  });

  group('a quiet singer', () {
    final ece = singer('ece', ChoirPart.soprano);
    List<ChoirMember> quiet(
      List<Assignment> given, {
      List<Submission> takes = const [],
      List<ReadyMark> marks = const [],
      ChoirMember? who,
    }) => quietSingers(
      singers: [who ?? ece],
      assignments: given,
      takes: takes,
      marks: marks,
      now: now,
    );
    final three = [
      give('a', given: -40, due: -30),
      give('b', given: -30, due: -20),
      give('c', given: -20, closed: true),
    ];

    test('sent nothing for the last three that are over', () {
      expect(quiet(three), [ece]);
      expect(quiet(three.take(2).toList()), isEmpty);
      // One still open says nothing yet.
      expect(quiet([...three.take(2), give('d', due: 4)]), isEmpty);
    });

    test('is not one who sent any of them, or sent and must redo', () {
      expect(quiet(three, takes: [take(three[1], ece)]), isEmpty);
      final again = take(three[2], ece).review(
        conductor: conductor,
        outcome: ReviewOutcome.revisionRequested,
        now: now,
        text: 'Bir daha.',
      );
      expect(quiet(three, takes: [again]), isEmpty);
      // Who says "ready" is at work, take or no take.
      expect(quiet(three, marks: [ready(three[0], ece)]), isEmpty);
      // An older one does not hide three in a row.
      final old = give('z', given: -90, due: -80);
      expect(quiet([old, ...three], takes: [take(old, ece)]), [ece]);
    });

    test('is not a newcomer, nor one whose part was not asked', () {
      expect(
        quiet(three, who: singer('ece', ChoirPart.soprano, joined: -25)),
        isEmpty,
      );
      expect(quiet(three, who: singer('ece', null)), isEmpty);
      final altos = [
        for (final a in ['a', 'b', 'c'])
          give(a, given: -20, due: -10, parts: [ChoirPart.alto]),
      ];
      expect(quiet(altos), isEmpty);
    });
  });

  test('new singers are those of the last thirty days', () {
    final fresh = singer('yeni', null, joined: -29);
    expect(newSingers([fresh, singer('eski', null, joined: -30)], now), [
      fresh,
    ]);
  });
}
