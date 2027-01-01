import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show Rect;

import '../audio/wav_io.dart';
import '../data/choir_store.dart';
import '../domain/assignment.dart';
import '../domain/choir.dart';
import '../domain/event.dart';
import '../domain/league.dart';
import '../domain/range_result.dart';
import '../domain/resource.dart';
import '../domain/singer_profile.dart';
import '../domain/submission.dart';
import '../midi/choir_voice.dart';
import '../midi/midi_section.dart';
import '../midi/sample_music.dart';
import '../midi/smf_reader.dart';
import 'face_photo.dart';

/// The sample choir (KORO-ORNEK-01): a full choir of made-up people, so a
/// conductor can see every page filled before their own singers join. It has
/// a store of its own under [root]; nothing of it reaches the person's
/// choirs, Today, the reminders or a server.
class SampleChoir {
  SampleChoir._(this.store, this.choirId, this._root);
  final ChoirStore store;
  final String choirId;
  final Directory _root;

  static Future<SampleChoir> create({
    required Directory root,
    required bool english,
    DateTime Function()? clock,
  }) async {
    await _sweep(root);
    final home = await root.createTemp(_prefix);
    final store = ChoirStore(
      persistence: MemoryChoirPersistence(),
      mediaRoot: () async => home,
      clock: clock,
    );
    try {
      await store.load();
      final id = await _fill(store, home, (tr, en) => english ? en : tr);
      return SampleChoir._(store, id, home);
    } catch (_) {
      store.dispose();
      await _drop(home);
      rethrow;
    }
  }

  /// Forgets the choir and deletes its files.
  Future<void> close() async {
    store.dispose();
    await _drop(_root);
  }

  static const _prefix = 'sample-choir-';

  /// What an app that was stopped with the sample open left behind.
  static Future<void> _sweep(Directory root) async {
    try {
      await for (final old in root.list(followLinks: false)) {
        final name = old.uri.pathSegments.lastWhere((p) => p.isNotEmpty);
        if (old is Directory && name.startsWith(_prefix)) await _drop(old);
      }
    } on FileSystemException {
      return;
    }
  }

  static Future<void> _drop(Directory dir) async {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // A temporary folder: the system clears what is left.
    }
  }
}

typedef _Singer = ({
  String name,
  ChoirPart part,
  int age,

  /// Days from today to the next birthday.
  int birthdayIn,

  /// Shared range test; null when they have not shared one.
  (int, int)? range,

  /// Tuning, rhythm, reading, learning, independence, blend: 0–2.
  List<int> skills,

  /// Its picture in assets/sample_choir.
  String face,
});

const _singers = <_Singer>[
  (
    name: 'Defne Aksoy',
    part: ChoirPart.soprano,
    age: 27,
    birthdayIn: 3,
    range: (57, 84),
    skills: [2, 2, 2, 2, 2, 1],
    face: 'w01',
  ),
  (
    name: 'İpek Tunalı',
    part: ChoirPart.soprano,
    age: 22,
    birthdayIn: 48,
    range: (60, 83),
    skills: [1, 2, 1, 2, 1, 2],
    face: 'w02',
  ),
  (
    name: 'Selin Karaca',
    part: ChoirPart.soprano,
    age: 34,
    birthdayIn: 130,
    range: (59, 79),
    skills: [1, 1, 0, 1, 1, 2],
    face: 'w03',
  ),
  (
    name: 'Meryem Yalın',
    part: ChoirPart.soprano,
    age: 41,
    birthdayIn: 210,
    range: (58, 79),
    skills: [2, 1, 1, 1, 2, 2],
    face: 'w04',
  ),
  (
    name: 'Ceren Oktay',
    part: ChoirPart.soprano,
    age: 29,
    birthdayIn: 300,
    range: (60, 77),
    skills: [0, 1, 0, 1, 0, 1],
    face: 'w05',
  ),
  (
    name: 'Nazlı Erdem',
    part: ChoirPart.soprano,
    age: 52,
    birthdayIn: 88,
    range: null,
    skills: [1, 1, 2, 1, 1, 1],
    face: 'w06',
  ),
  (
    name: 'Aylin Sezer',
    part: ChoirPart.alto,
    age: 36,
    birthdayIn: 12,
    range: (52, 79),
    skills: [2, 2, 1, 2, 2, 2],
    face: 'w07',
  ),
  (
    name: 'Nur Baykal',
    part: ChoirPart.alto,
    age: 58,
    birthdayIn: 175,
    range: (53, 72),
    skills: [2, 1, 2, 1, 2, 2],
    face: 'w08',
  ),
  (
    name: 'Hande Ulusoy',
    part: ChoirPart.alto,
    age: 31,
    birthdayIn: 260,
    range: (54, 74),
    skills: [1, 2, 0, 1, 1, 1],
    face: 'w09',
  ),
  (
    name: 'Zehra Tekin',
    part: ChoirPart.alto,
    age: 46,
    birthdayIn: 330,
    range: (55, 73),
    skills: [1, 0, 1, 1, 1, 2],
    face: 'w10',
  ),
  (
    name: 'Elif Su Duran',
    part: ChoirPart.alto,
    age: 24,
    birthdayIn: 64,
    range: null,
    skills: [1, 1, 1, 2, 0, 1],
    face: 'w11',
  ),
  (
    name: 'Kerem Balcı',
    part: ChoirPart.tenor,
    age: 30,
    birthdayIn: 22,
    range: (45, 70),
    skills: [2, 1, 2, 2, 2, 1],
    face: 'm01',
  ),
  (
    name: 'Tolga Sunar',
    part: ChoirPart.tenor,
    age: 43,
    birthdayIn: 145,
    range: (42, 67),
    skills: [1, 1, 1, 1, 0, 2],
    face: 'm02',
  ),
  (
    name: 'Emre Yıldıran',
    part: ChoirPart.tenor,
    age: 25,
    birthdayIn: 285,
    range: (46, 69),
    skills: [1, 2, 0, 2, 1, 1],
    face: 'm03',
  ),
  (
    name: 'Bora Candan',
    part: ChoirPart.bass,
    age: 49,
    birthdayIn: 7,
    range: (38, 63),
    skills: [2, 2, 1, 1, 2, 1],
    face: 'm04',
  ),
  (
    name: 'Halil Demirtaş',
    part: ChoirPart.bass,
    age: 66,
    birthdayIn: 195,
    range: (40, 60),
    skills: [1, 1, 2, 0, 1, 2],
    face: 'm05',
  ),
  (
    name: 'Onur Kılıçay',
    part: ChoirPart.bass,
    age: 33,
    birthdayIn: 110,
    range: (41, 65),
    skills: [1, 2, 1, 2, 1, 1],
    face: 'm06',
  ),
  (
    name: 'Mert Alkan',
    part: ChoirPart.bass,
    age: 28,
    birthdayIn: 240,
    range: null,
    skills: [0, 1, 0, 1, 1, 1],
    face: 'm07',
  ),
];

/// How many singers the sample choir has, for the words that announce it.
int get sampleChoirSize => _singers.length;

/// Nobody's photo: the faces were made with AI
/// (assets/sample_choir/README.md).
Future<Uint8List?> _face(String name) async {
  final data = await rootBundle.load('assets/sample_choir/$name.jpg');
  final image = await readPicture(data.buffer.asUint8List());
  if (image == null) return null;
  try {
    return await cutFace(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    );
  } finally {
    image.dispose();
  }
}

Birthday _birthday(DateTime today, int inDays, int age) {
  var day = DateTime(today.year, today.month, today.day + inDays);
  // 29 February would not come round each year.
  if (day.month == 2 && day.day == 29) day = DateTime(day.year, 3, 1);
  return Birthday(day: day.day, month: day.month, year: day.year - age - 1);
}

Future<String> _fill(
  ChoirStore store,
  Directory home,
  String Function(String tr, String en) say,
) async {
  final now = store.now;
  final utc = now.toUtc();
  DateTime ago(int days) => utc.subtract(Duration(days: days));
  final choir = await store.createChoir(
    say('Örnek Koro', 'Sample Choir'),
    say('Örnek şef', 'Sample conductor'),
  );
  final cid = choir.id;
  String id(int i) => 'sample$i';

  for (final (i, s) in _singers.indexed) {
    store.members.add(
      ChoirMember(
        userId: id(i),
        choirId: cid,
        displayName: s.name,
        role: ChoirRole.singer,
        part: s.part,
        joinedAt: ago(i == 4 ? 12 : 240 - i * 6),
        // One leader in each of two parts.
        leadsPart: i == 7 || i == 14,
      ),
    );
    if (s.range case (final low, final high)) {
      store.ranges.add(
        SharedRange(
          choirId: cid,
          memberId: id(i),
          lowMidi: low,
          highMidi: high,
          matchScore: 72 + i * 5 % 24,
          modelVersion: 'match-1',
          measuredAt: ago(10 + i * 3),
        ),
      );
    }
  }

  // Works, each with its notes.
  final midi = <SamplePiece, ReferenceAsset>{};
  final works = <SamplePiece, String>{};
  final titles = {
    SamplePiece.chorale: say('Örnek Koral', 'Sample Chorale'),
    SamplePiece.concert: say('Örnek Konser Parçası', 'Sample Concert Piece'),
    SamplePiece.lullaby: say('Örnek Ninni', 'Sample Lullaby'),
  };
  for (final piece in SamplePiece.values) {
    final file = File('${home.path}/${piece.name}.mid');
    await file.writeAsBytes(sampleSmf(piece));
    final asset = midi[piece] = await store.addMidi(
      choir: choir,
      sourcePath: file.path,
      fileName: '${titles[piece]}.mid',
      rights: RightsDeclaration.publicDomain,
      trackParts: samplePieceParts,
    );
    final work = await store.workRepo.create(
      choirId: cid,
      title: titles[piece]!,
      composer: 'Vocalart',
      midiIds: [asset.id],
    );
    final files = await _addFiles(store, home, cid, piece, titles[piece]!, say);
    await store.workRepo.update(work, (now) => now.revised(resourceIds: files));
    works[piece] = work.id;
  }

  // Written where they sound, so nobody has to be asked about the octave.
  for (final asset in midi.values) {
    await store.roster.setOctaves(cid, asset.id, const {});
  }

  // What the conductor wrote about them, and their pictures.
  final today = DateTime(now.year, now.month, now.day);
  await store.roster.putAll(cid, [
    for (final (i, s) in _singers.indexed)
      SingerProfile(
        id: id(i),
        birthday: _birthday(today, s.birthdayIn, s.age),
        heard: s.range != null || i == 17
            ? null
            : HeardRange(
                s.part == ChoirPart.soprano
                    ? NoteSpan(60, 78)
                    : NoteSpan(55, 73),
                ago(30),
              ),
        skills: {
          for (final (k, skill) in SingerSkill.values.indexed)
            if (k < s.skills.length) skill: SkillLevel.values[s.skills[k]],
        },
        solo: i == 0 || i == 6 || i == 11,
        instrument: switch (i) {
          0 => say('Keman', 'Violin'),
          7 => say('Piyano', 'Piano'),
          11 => say('Gitar', 'Guitar'),
          _ => '',
        },
        note: switch (i) {
          4 => say(
            'Yeni geldi. İlk ay Defne’nin yanında dursun.',
            'New here. Should stand next to Defne for the first month.',
          ),
          15 => say(
            'Uzun provada oturarak söylüyor.',
            'Sings seated in long rehearsals.',
          ),
          _ => '',
        },
      ),
  ]);
  for (final (i, s) in _singers.indexed) {
    await store.roster.setPhoto(cid, id(i), await _face(s.face));
  }

  // The calendar and who comes.
  DateTime evening(int days) =>
      DateTime(now.year, now.month, now.day + days, 19, 30).toUtc();
  ChoirEvent event(String key, EventKind kind, String title, int days) =>
      ChoirEvent(
        id: key,
        choirId: cid,
        kind: kind,
        title: title,
        startsAt: evening(days),
        place: say('Örnek Kültür Merkezi', 'Sample Arts Centre'),
        createdAt: ago(20),
      );
  store.events.addAll([
    event(
      'e1',
      EventKind.rehearsal,
      say('Haftalık prova', 'Weekly rehearsal'),
      2,
    ),
    event(
      'e2',
      EventKind.rehearsal,
      say('Haftalık prova', 'Weekly rehearsal'),
      9,
    ),
    event('e3', EventKind.concert, say('Bahar konseri', 'Spring concert'), 45),
  ]);
  for (final i in Iterable<int>.generate(_singers.length)) {
    if (i == 4 || i == 10 || i == 17) continue;
    store.rsvps.add(
      EventRsvp(
        choirId: cid,
        eventId: 'e1',
        memberId: id(i),
        answer: switch (i) {
          12 || 8 => RsvpAnswer.notComing,
          2 || 15 => RsvpAnswer.maybe,
          _ => RsvpAnswer.coming,
        },
        updatedAt: ago(1),
      ),
    );
  }

  // Practice weeks.
  store.leagues[cid] = ChoirLeague(choirId: cid, enabled: true, goalDays: 50);
  for (final i in Iterable<int>.generate(_singers.length)) {
    if (i % 6 == 5) continue;
    store.weeks.add(
      PracticeWeek(
        choirId: cid,
        memberId: id(i),
        weekStart: weekStartOf(now),
        days: 1 + i * 2 % 5,
      ),
    );
  }

  await _giveWork(store, home, choir, titles, midi, works, say);
  await store.save();
  return cid;
}

/// The printed score of [piece], and what each part and the whole choir sing
/// in it, by the app's own artificial voice. Returns their ids.
Future<List<String>> _addFiles(
  ChoirStore store,
  Directory home,
  String cid,
  SamplePiece piece,
  String title,
  String Function(String tr, String en) say,
) async {
  final pdf = await rootBundle.load('assets/sample_choir/${piece.name}.pdf');
  final sung = await _singWhole(sampleSmf(piece));
  final ids = <String>[];
  // The library lists the newest first: the score, the choir, then the parts.
  final at = store.now.toUtc().subtract(Duration(days: 60 + piece.index));
  Future<void> add(
    ResourceKind kind,
    String name,
    String extension,
    Uint8List bytes,
  ) async {
    final fileName = '$title · $name.$extension';
    final file = File('${home.path}/${piece.name}-${ids.length}.$extension');
    await file.writeAsBytes(bytes);
    final resource = ChoirResource(
      id: store.newHex(),
      choirId: cid,
      kind: kind,
      title: '$title · $name',
      authorId: store.meId(cid),
      createdAt: at.subtract(Duration(minutes: ids.length)),
      fileId: await store.addMedia(file.path, fileName),
      fileName: fileName,
    );
    await file.delete();
    await store.addResource(resource);
    ids.add(resource.id);
  }

  await add(
    ResourceKind.score,
    say('Nota', 'Score'),
    'pdf',
    pdf.buffer.asUint8List(pdf.offsetInBytes, pdf.lengthInBytes),
  );
  for (final (part, wav) in sung) {
    await add(
      ResourceKind.rehearsalRecording,
      switch (part) {
        null => say('Bütün koro', 'Whole choir'),
        ChoirPart.soprano => 'Soprano',
        ChoirPart.alto => 'Alto',
        ChoirPart.tenor => 'Tenor',
        ChoirPart.bass => say('Bas', 'Bass'),
      },
      'wav',
      wav,
    );
  }
  return ids;
}

/// The whole piece by all four parts (null), then by each of them alone.
Future<List<(ChoirPart?, Uint8List)>> _singWhole(Uint8List smf) =>
    Isolate.run(() {
      final file = readSmf(smf);
      final section = MidiSection.of(
        file,
        from: 1,
        to: file.measureStarts().length,
      );
      return [
        for (final part in <ChoirPart?>[null, ...ChoirPart.values])
          (
            part,
            () {
              final sound = renderChoir(
                file: file,
                section: section,
                trackParts: samplePieceParts,
                voices: [
                  for (final p in part == null ? ChoirPart.values : [part])
                    ChoirVoice(p),
                ],
              );
              return encodeWav(sound.samples, sound.sampleRateHz);
            }(),
          ),
      ];
    });

/// One assignment on its way with takes to hear, two that are done. The
/// takes are sung by the app's own artificial voice.
Future<void> _giveWork(
  ChoirStore store,
  Directory home,
  Choir choir,
  Map<SamplePiece, String> titles,
  Map<SamplePiece, ReferenceAsset> midi,
  Map<SamplePiece, String> works,
  String Function(String tr, String en) say,
) async {
  final utc = store.now.toUtc();
  final takes = <ChoirPart, (String, int)>{};
  final sung = await _singTakes(sampleSmf(SamplePiece.chorale));
  for (final MapEntry(key: part, value: (wav, ms)) in sung.entries) {
    final file = File('${home.path}/${part.name}.wav');
    await file.writeAsBytes(wav);
    takes[part] = (await store.addMedia(file.path, '${part.name}.wav'), ms);
  }
  final singers = store.singersOf(choir.id);
  final conductor = store.meIn(choir.id)!;
  for (final (key, piece, given, due, missing) in [
    ('a1', SamplePiece.chorale, 4, 5, {1, 2, 4, 5, 8, 10, 12, 13, 15, 17}),
    ('a2', SamplePiece.lullaby, 30, -18, {4, 12}),
    ('a3', SamplePiece.chorale, 55, -42, {4, 17}),
  ]) {
    final created = utc.subtract(Duration(days: given));
    final open = due > 0;
    var work = Assignment(
      id: key,
      choirId: choir.id,
      title: open
          ? say('${titles[piece]}, 1–4. ölçü', '${titles[piece]}, bars 1–4')
          : titles[piece]!,
      parts: ChoirPart.values,
      pieces: [
        AssignmentPiece(
          id: 'p1',
          title: titles[piece]!,
          mode: PieceMode.lyrics,
          fromMeasure: 1,
          toMeasure: 4,
          midiReferenceId: midi[piece]!.id,
          workId: works[piece],
        ),
      ],
      createdAt: created,
      dueAt: utc.add(Duration(days: due)),
    );
    if (!open) {
      work = work.withClosedAt(work.dueAt!.add(const Duration(days: 1)));
    }
    store.assignments.add(work);
    for (final (i, m) in singers.indexed) {
      final n = int.parse(m.userId.substring('sample'.length));
      if (missing.contains(n)) continue;
      final (recording, ms) = takes[m.part]!;
      var take =
          Submission.start(
                id: 's-$key-$i',
                assignment: work,
                pieceId: 'p1',
                member: m,
              )
              .attachRecording(
                assignment: work,
                recordingId: recording,
                durationMs: ms,
                kind: TakeKind.unaccompanied,
              )
              .submit(created.add(Duration(days: 1, hours: i)));
      // Some of the open ones are already answered.
      if (!open || n == 0 || n == 14) {
        take = take.review(
          conductor: conductor,
          outcome: ReviewOutcome.accepted,
          now: open ? utc.subtract(const Duration(hours: 5)) : work.dueAt!,
          text: say('Güzel, böyle devam.', 'Good, keep going.'),
        );
      }
      store.submissions.add(take);
    }
  }
}

Future<Map<ChoirPart, (Uint8List, int)>> _singTakes(Uint8List smf) =>
    Isolate.run(() {
      final file = readSmf(smf);
      return {
        for (final part in ChoirPart.values)
          part: () {
            final sound = renderChoir(
              file: file,
              section: MidiSection.of(file, from: 1, to: 4),
              trackParts: samplePieceParts,
              voices: [ChoirVoice(part)],
            );
            return (
              encodeWav(sound.samples, sound.sampleRateHz),
              sound.duration.inMilliseconds,
            );
          }(),
      };
    });
