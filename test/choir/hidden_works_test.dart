// KORO-GIZLI-01: a work only the conductor sees until they open it, its
// files, and what leaves a singer's phone when it is hidden again.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/app/assignment_editor.dart';
import 'package:resonia/choir/app/choir_scope.dart';
import 'package:resonia/choir/app/library_screen.dart';
import 'package:resonia/choir/app/works_screen.dart';
import 'package:resonia/choir/data/choir_bundle.dart';
import 'package:resonia/choir/data/choir_store.dart';
import 'package:resonia/choir/domain/assignment.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/choir/domain/resource.dart';
import 'package:resonia/choir/domain/work.dart';
import 'package:resonia/choir/online/choir_backend.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/ui/kit.dart';

import 'choir_screens_test.dart' show FakeCapture, FakeFiles, FakePlayer;
import 'support/choir_lab.dart';
import 'support/midi_file.dart';

class _Files extends FakeFiles {
  _Files(this.path);
  final String path;
  @override
  Future<PickedFile?> pick() async => PickedFile(path, path.split('/').last);
}

void main() {
  late ChoirLab lab;
  late ChoirStore sef, ece;

  Future<void> open() async {
    sef = await lab.phone('sef')
      ..hiddenWorksOn = true;
    ece = await lab.phone('ece');
  }

  setUp(() async {
    lab = await ChoirLab.open();
    lab.work.migrated = true;
    await open();
  });
  tearDown(() => lab.close());

  Future<String> file(String name) async {
    final f = File('${lab.tmp.path}/$name')..writeAsBytesSync(fourBarSatb());
    return f.path;
  }

  Future<ReferenceAsset> midi({bool hidden = false}) async => sef.addMidi(
    choir: sef.choir(lab.choirId)!,
    sourcePath: await file('gloria.mid'),
    fileName: 'gloria.mid',
    rights: RightsDeclaration.publicDomain,
    trackParts: const {1: ChoirPart.soprano},
    hidden: hidden,
  );

  Future<ChoirResource> score(String id, {bool hidden = false}) async {
    await sef.addResource(
      ChoirResource(
        id: id,
        choirId: lab.choirId,
        kind: ResourceKind.score,
        title: 'Nota $id',
        authorId: sef.meId(lab.choirId),
        createdAt: sef.now.toUtc(),
        fileId: await sef.addMedia(await file('$id.pdf'), '$id.pdf'),
        fileName: '$id.pdf',
        hidden: hidden,
      ),
    );
    return sef.resources.firstWhere((r) => r.id == id);
  }

  /// A hidden work with a MIDI file and a score.
  Future<(Work, ReferenceAsset, ChoirResource)> secret() async {
    final m = await midi(hidden: true);
    final s = await score('s1', hidden: true);
    final w = await sef.workRepo.create(
      choirId: lab.choirId,
      title: 'Gloria',
      midiIds: [m.id],
      hidden: true,
    );
    await sef.workRepo.update(w, (now) => now.revised(resourceIds: [s.id]));
    return (sef.workRepo.work(w.id)!, m, s);
  }

  Work now(Work w) => sef.workRepo.work(w.id)!;
  Matcher refused(BackendProblem p) => throwsA(
    isA<ChoirBackendException>().having((e) => e.problem, 'problem', p),
  );

  test('works saved before the mark are open; the mark is kept', () {
    final old = Work(
      id: 'w',
      choirId: 'c',
      title: 'Gloria',
      folder: 'Gloria',
      createdAt: DateTime.utc(2027),
    ).toJson()..remove('hidden');
    final w = Work.fromJson(old);
    expect(w.hidden, isFalse);
    expect(Work.fromJson(w.revised(hidden: true).toJson()).hidden, isTrue);
  });

  test('singers get neither a hidden work nor its files', () async {
    final (w, m, s) = await secret();
    await ece.syncOnline(lab.choirId);
    expect(ece.works, isEmpty);
    expect(ece.references, isEmpty);
    expect(ece.resources, isEmpty);
    await expectLater(
      ece.ensureMedia(m.id),
      refused(BackendProblem.notAllowed),
    );
    await expectLater(
      ece.ensureMedia(s.fileId!),
      refused(BackendProblem.notAllowed),
    );

    await sef.workRepo.setHidden(w, hidden: false);
    expect(sef.references.single.hidden, isFalse);
    expect(sef.resources.single.hidden, isFalse);
    await ece.syncOnline(lab.choirId);
    expect(ece.works.single.title, 'Gloria');
    expect(await File(await ece.ensureMedia(m.id)).exists(), isTrue);
  });

  test('hidden again, the files leave the singers\' phones', () async {
    final (w, m, s) = await secret();
    await sef.workRepo.setHidden(w, hidden: false);
    await ece.syncOnline(lab.choirId);
    final paths = [
      await ece.ensureMedia(m.id),
      await ece.ensureMedia(s.fileId!),
    ];
    await sef.workRepo.setHidden(now(w), hidden: true);
    await ece.syncOnline(lab.choirId);
    expect(ece.works, isEmpty);
    for (final p in paths) {
      expect(File(p).existsSync(), isFalse);
    }
    // The conductor's own copies stay.
    expect(File(await sef.mediaPath(m.id)).existsSync(), isTrue);
  });

  test('an assignment opens its work, which then cannot be hidden', () async {
    final (w, m, _) = await secret();
    await sef.publish(
      lab.assignment(
        pieces: [
          AssignmentPiece(
            id: 'p1',
            title: 'Gloria',
            mode: PieceMode.lyrics,
            midiReferenceId: m.id,
            workId: w.id,
          ),
        ],
      ),
    );
    expect(now(w).hidden, isFalse);
    expect(sef.resources.single.hidden, isFalse);
    await ece.syncOnline(lab.choirId);
    expect(ece.works.single.id, w.id);
    expect(ece.resources, hasLength(1));
    await expectLater(
      sef.workRepo.setHidden(now(w), hidden: true),
      refused(BackendProblem.outOfDate),
    );
    expect(now(w).hidden, isFalse);
  });

  test('a file an open work has too stays open', () async {
    final s = await score('s1');
    final a = await sef.workRepo.create(choirId: lab.choirId, title: 'Kyrie');
    await sef.workRepo.update(a, (n) => n.revised(resourceIds: [s.id]));
    final b = await sef.workRepo.create(
      choirId: lab.choirId,
      title: 'Gloria',
      hidden: true,
    );
    await sef.workRepo.update(b, (n) => n.revised(resourceIds: [s.id]));
    expect(sef.resources.single.hidden, isFalse);
    await ece.syncOnline(lab.choirId);
    expect(ece.works.single.title, 'Kyrie');
    expect(ece.resources.single.id, 's1');
  });

  test('files stay hidden when their hidden work is deleted', () async {
    final (w, _, _) = await secret();
    await sef.workRepo.remove(w);
    await sef.syncOnline(lab.choirId);
    expect(sef.resources.single.hidden, isTrue);
    await ece.syncOnline(lab.choirId);
    expect(ece.resources, isEmpty);
    expect(ece.references, isEmpty);
  });

  test('a server that would not hold to it gets no hidden work', () async {
    sef.hiddenWorksOn = false;
    final w = await sef.workRepo.create(
      choirId: lab.choirId,
      title: 'Gloria',
      hidden: true,
    );
    expect(w.hidden, isFalse);
    await expectLater(
      sef.workRepo.setHidden(w, hidden: true),
      throwsStateError,
    );
    expect(hiddenWorksServerEnabled, isFalse, reason: 'until it is deployed');
  });

  test('a device choir keeps hidden works out of its package', () async {
    Future<ChoirStore> device(String name) async {
      final root = await Directory('${lab.tmp.path}/$name').create();
      final store = ChoirStore(
        persistence: MemoryChoirPersistence(),
        mediaRoot: () async => root,
      );
      await store.load();
      return store;
    }

    final teacher = await device('ogretmen');
    final choir = await teacher.createChoir('Koro', 'Şef');
    final m = await teacher.addMidi(
      choir: choir,
      sourcePath: await file('gizli.mid'),
      fileName: 'gizli.mid',
      rights: RightsDeclaration.publicDomain,
      trackParts: const {},
      hidden: true,
    );
    final w = await teacher.workRepo.create(
      choirId: choir.id,
      title: 'Gloria',
      midiIds: [m.id],
      hidden: true,
    );
    await teacher.workRepo.create(choirId: choir.id, title: 'Kyrie');
    final bundles = ChoirBundles(teacher, () async => lab.tmp);

    Future<ChoirStore> handOut(String name) async {
      final singer = await device(name);
      final theirs = ChoirBundles(singer, () async => lab.tmp);
      final got = await theirs.open(await bundles.exportChoir(choir));
      await theirs.join(got.preview!, displayName: name, part: ChoirPart.alto);
      return singer;
    }

    final before = await handOut('bir');
    expect(before.works.map((w) => w.title), ['Kyrie']);
    expect(before.references, isEmpty);
    expect(await File(await before.mediaPath(m.id)).exists(), isFalse);

    await teacher.workRepo.setHidden(w, hidden: false);
    final after = await handOut('iki');
    expect(after.works, hasLength(2));
    expect(after.references.single.id, m.id);
  });

  // ------------------------------------------------------------- screens

  Widget app(ChoirStore store, Widget home, {ChoirFiles? files}) => ChoirScope(
    store: store,
    bundles: ChoirBundles(store, () async => lab.tmp),
    files: files ?? FakeFiles(),
    newPlayer: FakePlayer.new,
    newCapture: () => FakeCapture(() => AudioRouteKind.wired),
    workDirectory: () async => lab.tmp,
    child: MaterialApp(
      theme: trainerTheme(),
      locale: const Locale('tr'),
      supportedLocales: const [Locale('en'), Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Finder key(String k) => find.byKey(Key(k));
  Future<void> tap(WidgetTester tester, String k) async {
    // Long pages build their rows on the way down.
    for (var i = 0; i < 20 && key(k).evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(key(k));
    await tester.pumpAndSettle();
    await tester.tap(key(k));
    await settle(tester);
  }

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 3900);
    addTearDown(tester.view.reset);
  }

  testWidgets('a new work is the conductor\'s until they open it', (
    tester,
  ) async {
    tall(tester);
    final path = await tester.runAsync(() => file('gloria.pdf'));
    await tester.pumpWidget(
      app(sef, WorksScreen(choirId: lab.choirId), files: _Files(path!)),
    );
    await tap(tester, 'work_new');
    expect(key('work_new_hidden'), findsOneWidget);
    await tester.enterText(key('work_title'), 'Gloria');
    await tester.pump();
    await tap(tester, 'work_save');
    expect(lab.work.works.single.hidden, isTrue);
    expect(find.textContaining('Yalnız şef'), findsOneWidget);

    await tap(tester, 'work_${sef.works.single.id}');
    expect(key('work_hidden'), findsOneWidget);
    expect(key('work_hide'), findsNothing);

    // A score added here is never open, not even for a moment.
    await tap(tester, 'work_add_file');
    await tap(tester, 'kind_score');
    await tap(tester, 'resource_pick');
    await tap(tester, 'resource_save');
    expect(lab.work.resources.single.hidden, isTrue);
    expect(find.text('Kaydedildi. Yalnız sen görüyorsun.'), findsOneWidget);

    await tap(tester, 'work_open');
    expect(lab.work.works.single.hidden, isFalse);
    expect(lab.work.resources.single.hidden, isFalse);
    expect(key('work_hidden'), findsNothing);

    await tap(tester, 'work_hide');
    await tester.tap(find.text('Gizle'));
    await settle(tester);
    expect(lab.work.works.single.hidden, isTrue);
    expect(key('work_open'), findsOneWidget);
  });

  testWidgets('the library tells the conductor what only they see', (
    tester,
  ) async {
    tall(tester);
    await tester.runAsync(() async {
      await secret();
      await score('s2');
    });
    await tester.pumpWidget(app(sef, LibraryScreen(choirId: lab.choirId)));
    await tap(tester, 'library_type_score');
    expect(find.text('Yalnız şef'), findsOneWidget);
  });

  testWidgets('choosing a hidden work says that assigning opens it', (
    tester,
  ) async {
    tall(tester);
    final (w, _, _) = (await tester.runAsync(secret))!;
    final path = await tester.runAsync(() => file('yeni.mid'));
    await tester.pumpWidget(
      app(
        sef,
        PieceEditor(choir: sef.choir(lab.choirId)!),
        files: _Files(path!),
      ),
    );
    await settle(tester);
    await tap(tester, 'piece_pick_work');
    await tap(tester, 'pick_work_${w.id}');
    expect(key('piece_opens_work'), findsOneWidget);

    // A MIDI uploaded for it stays hidden until the assignment goes out.
    await tap(tester, 'piece_pick_midi');
    await tap(tester, 'rights_publicDomain');
    await tap(tester, 'piece_save');
    expect(lab.work.references, hasLength(2));
    expect(lab.work.references.every((r) => r.hidden), isTrue);
    expect(lab.work.works.single.hidden, isTrue);
  });
}
