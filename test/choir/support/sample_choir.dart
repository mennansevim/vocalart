import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show HSLColor;
import 'package:resonia/choir/domain/assignment.dart';
import 'package:resonia/choir/domain/event.dart';
import 'package:resonia/choir/domain/submission.dart';
import 'package:resonia/choir/data/choir_store.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/choir/domain/league.dart';
import 'package:resonia/choir/domain/range_result.dart';
import 'package:resonia/choir/domain/singer_profile.dart';

import 'midi_file.dart';

/// Made-up singers: id, part, shared test, birth date, strong in.
const sampleSingers = [
  ('Ayşe Kaya', ChoirPart.soprano, (57, 84), (3, 1, 1998)),
  ('Ece Demir', ChoirPart.soprano, (60, 79), (14, 6, 2001)),
  ('Zeynep Ak', ChoirPart.soprano, (59, 76), (22, 1, 1985)),
  ('Selin Koç', ChoirPart.soprano, (60, 77), null),
  ('Derya Şen', ChoirPart.soprano, null, (8, 11, 1979)),
  ('Aylin Er', ChoirPart.alto, (52, 77), (19, 1, 1990)),
  ('Nur Yıldız', ChoirPart.alto, (55, 72), (2, 9, 1968)),
  ('Hande Uz', ChoirPart.alto, null, null),
  ('Kerem Bal', ChoirPart.tenor, (43, 67), (30, 4, 1994)),
  ('Tolga Su', ChoirPart.tenor, (40, 69), (11, 12, 2010)),
  ('Bora Can', ChoirPart.bass, (40, 62), (5, 5, 1959)),
];

/// Puts the sample singers into [cid] with their tests and the conductor's
/// notes.
Future<void> fillChoir(ChoirStore store, String cid) async {
  store.members.removeWhere(
    (m) => m.choirId == cid && m.role == ChoirRole.singer,
  );
  final at = store.now.toUtc();
  for (final (i, (name, part, test, _)) in sampleSingers.indexed) {
    store.members.add(
      ChoirMember(
        userId: 'k$i',
        choirId: cid,
        displayName: name,
        role: ChoirRole.singer,
        part: part,
        // One newcomer; the others have been here for months.
        joinedAt: at.subtract(Duration(days: i == 3 ? 10 : 200)),
      ),
    );
    if (test != null) {
      store.ranges.add(
        SharedRange(
          choirId: cid,
          memberId: 'k$i',
          lowMidi: test.$1,
          highMidi: test.$2,
          matchScore: 80,
          modelVersion: 'v',
          measuredAt: at.subtract(const Duration(days: 20)),
        ),
      );
    }
  }
  await store.roster.load(cid);
  await store.roster.putAll(cid, [
    for (final (i, (_, part, _, born)) in sampleSingers.indexed)
      SingerProfile(
        id: 'k$i',
        birthday: born == null
            ? null
            : Birthday(day: born.$1, month: born.$2, year: born.$3),
        skills: {
          SingerSkill.tuning: SkillLevel.values[i % 3],
          if (i.isEven) SingerSkill.reading: SkillLevel.values[(i ~/ 2) % 3],
          SingerSkill.independence: part == ChoirPart.tenor
              ? SkillLevel.steady
              : SkillLevel.strong,
        },
        solo: i == 0,
        instrument: i == 0 ? 'Keman' : '',
        note: i == 0 ? 'Salı provalarına 20 dakika geç kalıyor.' : '',
      ),
    SingerProfile(
      id: 'off1',
      name: 'Murat Öz',
      part: ChoirPart.bass,
      heard: HeardRange(NoteSpan(41, 64), at),
      birthday: Birthday(day: 7, month: 2),
    ),
  ]);
}

/// A rehearsal with answers, a concert, homework on its way and three old
/// assignments that one singer never answered. Call after [fillChoir].
void fillLive(ChoirStore store, String cid) {
  final now = store.now.toUtc();
  // Nur leads the altos.
  final lead = store.members.indexWhere(
    (m) => m.choirId == cid && m.userId == 'k6',
  );
  final nur = store.members[lead];
  store.members[lead] = ChoirMember(
    userId: nur.userId,
    choirId: cid,
    displayName: nur.displayName,
    role: nur.role,
    part: nur.part,
    joinedAt: nur.joinedAt,
    leadsPart: true,
  );
  final singers = store.singersOf(cid);
  ChoirEvent event(String id, EventKind kind, String title, int days) =>
      ChoirEvent(
        id: id,
        choirId: cid,
        kind: kind,
        title: title,
        startsAt: now.add(Duration(days: days, hours: 7)),
        place: '',
        createdAt: now.subtract(const Duration(days: 9)),
      );
  store.events.addAll([
    event('e1', EventKind.rehearsal, 'Salı provası', 4),
    event('e2', EventKind.concert, 'Bahar konseri', 90),
  ]);
  for (final (i, m) in singers.indexed) {
    if (i % 5 == 4) continue;
    store.rsvps.add(
      EventRsvp(
        choirId: cid,
        eventId: 'e1',
        memberId: m.userId,
        answer: m.part == ChoirPart.tenor
            ? RsvpAnswer.notComing
            : i % 7 == 6
            ? RsvpAnswer.maybe
            : RsvpAnswer.coming,
        updatedAt: now,
      ),
    );
  }
  Assignment give(String id, String title, int given, int due) => Assignment(
    id: id,
    choirId: cid,
    title: title,
    parts: ChoirPart.values,
    pieces: [AssignmentPiece(id: 'p1', title: title, mode: PieceMode.lyrics)],
    createdAt: now.subtract(Duration(days: given)),
    dueAt: now.add(Duration(days: due)),
  );
  store.leagues[cid] = ChoirLeague(choirId: cid, enabled: true, goalDays: 20);
  for (final i in [0, 1, 2, 5, 6, 8]) {
    store.weeks.add(
      PracticeWeek(
        choirId: cid,
        memberId: singers[i].userId,
        weekStart: weekStartOf(store.now),
        days: 1 + i % 5,
      ),
    );
  }
  final quiet = singers[1].userId;
  for (final (a, sends) in [
    (give('a1', 'Ave verum, 1–8', 3, 5), (int i) => i.isEven),
    (give('o1', 'Nefes çalışması', 60, -50), (int i) => true),
    (give('o2', 'Kyrie', 45, -35), (int i) => true),
    (give('o3', 'Gloria', 30, -20), (int i) => true),
  ]) {
    store.assignments.add(
      a.id == 'a1' ? a : a.withClosedAt(a.dueAt!.add(const Duration(days: 1))),
    );
    for (final (i, m) in singers.indexed) {
      if (m.userId == quiet || !sends(i)) continue;
      var take =
          Submission.start(
                id: 's_${a.id}_$i',
                assignment: a,
                pieceId: 'p1',
                member: m,
              )
              .attachRecording(
                assignment: a,
                recordingId: 'r_${a.id}_$i',
                durationMs: 20000,
                kind: TakeKind.values.first,
              )
              .submit(a.createdAt.add(const Duration(days: 1)));
      if (a.id != 'a1') {
        take = take.review(
          conductor: store.meIn(cid)!,
          outcome: ReviewOutcome.accepted,
          now: a.dueAt!,
          text: 'Güzel.',
        );
      }
      store.submissions.add(take);
    }
  }
}

/// A drawn head and shoulders, [tall] as a phone takes them: nobody's
/// picture.
Future<Uint8List> samplePicture(int i, {bool tall = true}) async {
  const w = 300.0;
  final h = tall ? 400.0 : 300.0;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  ui.Paint paint(double hue, double s, double l) =>
      ui.Paint()..color = HSLColor.fromAHSL(1, hue % 360, s, l).toColor();
  final middle = ui.Offset(w / 2, h * 0.42);
  canvas
    ..drawRect(ui.Rect.fromLTWH(0, 0, w, h), paint(i * 67.0, 0.28, 0.78))
    ..drawOval(
      ui.Rect.fromCenter(
        center: middle + const ui.Offset(0, 190),
        width: 250,
        height: 240,
      ),
      paint(i * 67.0 + 150, 0.35, 0.42),
    )
    ..drawCircle(middle - const ui.Offset(0, 12), 78, paint(22, 0.35, 0.22))
    ..drawOval(
      ui.Rect.fromCenter(center: middle, width: 116, height: 148),
      paint(26, 0.5, 0.58 + (i % 4) * 0.07),
    );
  final image = await recorder.endRecording().toImage(w.toInt(), h.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/// A choir of forty: the same made-up first names over and over.
Future<void> fillLarge(ChoirStore store, String cid) async {
  await fillChoir(store, cid);
  const names = ['Defne', 'Mehmet Ali', 'Gülşen', 'Cem', 'İpek', 'Naz', 'Ozan'];
  const last = ['Karahanoğlu', 'Ak', 'Yıldırım', 'Öztürk', 'Su'];
  final at = store.now.toUtc();
  for (var i = 0; i < 28; i++) {
    final part = i < 11 ? ChoirPart.soprano : ChoirPart.values[1 + i % 3];
    store.members.add(
      ChoirMember(
        userId: 'b$i',
        choirId: cid,
        displayName: '${names[i % 7]} ${last[i % 5]}',
        role: ChoirRole.singer,
        part: part,
        joinedAt: at.subtract(const Duration(days: 300)),
      ),
    );
    store.ranges.add(
      SharedRange(
        choirId: cid,
        memberId: 'b$i',
        lowMidi: part.voice.low - 3 - i % 5,
        highMidi: part.voice.high + i % 4 - 1,
        matchScore: 80,
        modelVersion: 'v',
        measuredAt: at.subtract(Duration(days: 20 + i)),
      ),
    );
  }
  await store.roster.putAll(cid, [
    for (var i = 0; i < 28; i++)
      SingerProfile(
        id: 'b$i',
        birthday: Birthday(day: 1 + i, month: 1 + i % 12, year: 1960 + i * 2),
      ),
  ]);
}

/// Four parts over twelve bars with a high tenor, a fast alto bar and a
/// soprano climb. The tenor is written an octave up when [tenorHigh].
Uint8List sampleMidi({bool tenorHigh = false}) {
  final up = tenorHigh ? 12 : 0;
  List<(int?, int)> bars(List<int> keys, {int up = 0}) => [
    for (final k in keys) (k + up, 1920),
  ];
  return Uint8List.fromList(
    midiOf({
      'Soprano': [
        ...bars([72, 74, 76, 77, 79, 81]),
        (null, 1920),
        ...bars([76, 74, 72, 71, 72]),
      ],
      'Alto': [
        ...bars([67, 65, 67, 69]),
        for (var i = 0; i < 16; i++) (67 + i % 3, 120),
        ...bars([69, 65, 64, 65, 67, 67, 67]),
      ],
      'Tenor': bars([
        60, 62, 64, 65, 67, 69, 68, 65, 62, 60, 55, 60, //
      ], up: up),
      'Bass': bars([48, 50, 48, 53, 55, 53, 52, 53, 50, 43, 43, 48]),
    }),
  );
}

const sampleParts = {
  1: ChoirPart.soprano,
  2: ChoirPart.alto,
  3: ChoirPart.tenor,
  4: ChoirPart.bass,
};
