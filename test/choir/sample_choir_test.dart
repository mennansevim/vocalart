// KORO-ORNEK-01: the sample choir is full, labelled, and keeps to itself.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/app/choir_scope.dart';
import 'package:resonia/choir/app/choir_tab.dart';
import 'package:resonia/choir/app/sample_choir.dart';
import 'package:resonia/choir/app/singer_face.dart';
import 'package:resonia/choir/data/choir_bundle.dart';
import 'package:resonia/choir/data/choir_store.dart';
import 'package:resonia/choir/domain/choir_identity.dart';
import 'package:resonia/choir/domain/resource.dart';
import 'package:resonia/choir/midi/sample_music.dart';
import 'package:resonia/choir/midi/smf_reader.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/ui/kit.dart';

import '../support/tour_fonts.dart';
import 'choir_screens_test.dart' show FakeCapture, FakeFiles, FakePlayer;

const _dir = String.fromEnvironment('TOUR_DIR');
final _now = DateTime(2027, 1, 1, 12);

void main() {
  late Directory tmp;
  setUp(() async => tmp = await Directory.systemTemp.createTemp('sample-'));
  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  testWidgets('every singer has a picture, a birthday and skills; most have '
      'a range', (tester) async {
    await tester.runAsync(() async {
      // Left by an app that was stopped with the sample open.
      Directory('${tmp.path}/sample-choir-old').createSync();
      final sample = await SampleChoir.create(
        root: tmp,
        english: false,
        clock: () => _now,
      );
      final store = sample.store;
      final singers = store.roster.singers(sample.choirId);
      expect(singers, hasLength(sampleChoirSize));
      for (final s in singers) {
        final photo = store.roster.photoPath(sample.choirId, s.id);
        expect(File(photo!).lengthSync(), greaterThan(1000), reason: s.name);
        expect(s.birthday, isNotNull, reason: s.name);
        expect(s.profile!.skills, isNotEmpty, reason: s.name);
      }
      final identity = ChoirIdentity(singers, _now);
      // Everyone is an adult, and nobody was given an age they do not have.
      expect(singers.every((s) => s.birthday!.year! <= 2005), isTrue);
      expect(identity.singers, hasLength(18));
      expect(store.workRepo.of(sample.choirId), hasLength(3));
      expect(store.workRepo.suggestions(sample.choirId), isEmpty);
      // No octave question is left open: the works show their result at once.
      for (final w in store.workRepo.of(sample.choirId)) {
        expect(store.roster.octaves(sample.choirId, w.midiIds.single), isEmpty);
        // Its score, the whole choir and each part: real files to open.
        final files = store.workRepo.resourcesOf(w);
        expect(
          [for (final r in files) r.title.split(' · ').last],
          ['Nota', 'Bütün koro', 'Soprano', 'Alto', 'Tenor', 'Bas'],
        );
        for (final r in files) {
          final bytes = File(
            await store.ensureMedia(r.fileId!),
          ).readAsBytesSync();
          expect(
            String.fromCharCodes(bytes.take(4)),
            r.kind == ResourceKind.score ? '%PDF' : 'RIFF',
          );
          expect(bytes.length, greaterThan(10000), reason: r.title);
        }
      }
      // A take to hear is a real file.
      final take = store.reviewQueue(sample.choirId).first;
      expect(
        await File(await store.ensureMedia(take.recordingId!)).exists(),
        isTrue,
      );
      await sample.close();
      expect(tmp.listSync(), isEmpty);
    });
  });

  test('the sample pieces can be read, and one of them is hard', () {
    for (final piece in SamplePiece.values) {
      final file = readSmf(sampleSmf(piece));
      expect(
        file.measureStarts().length,
        piece == SamplePiece.concert ? 12 : 8,
      );
    }
  });

  test('the scores were printed from the same notes', () {
    const titles = {
      SamplePiece.chorale: 'Örnek Koral',
      SamplePiece.concert: 'Örnek Konser Parçası',
      SamplePiece.lullaby: 'Örnek Ninni',
    };
    for (final MapEntry(key: piece, value: title) in titles.entries) {
      expect(
        File('tool/sample_choir/${piece.name}.musicxml').readAsStringSync(),
        sampleMusicXml(piece, title),
        reason: 'write it again and print the PDF again',
      );
    }
  });

  testWidgets('the button opens it, the line on top stays, and closing leaves '
      'the real choirs as they were', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final touring = _dir.isNotEmpty;
    if (touring) await tester.runAsync(loadTourFonts);
    final real = ChoirStore(
      persistence: MemoryChoirPersistence(),
      mediaRoot: () async => tmp,
      clock: () => _now,
    );
    await tester.runAsync(real.load);
    final files = FakeFiles();
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: ChoirScope(
          store: real,
          bundles: ChoirBundles(real, () async => tmp),
          files: files,
          newPlayer: FakePlayer.new,
          newCapture: () => FakeCapture(() => AudioRouteKind.wired),
          workDirectory: () async => tmp,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: trainerTheme(),
            locale: const Locale('tr'),
            supportedLocales: const [Locale('en'), Locale('tr')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const Scaffold(body: ChoirTab()),
          ),
        ),
      ),
    );
    var n = 0;
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump();
      }
      // Files and pictures are real work: real time passes as well.
      for (var i = 0; i < 3000 && tester.binding.hasScheduledFrame; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 4)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(tester.binding.hasScheduledFrame, isFalse);
    }

    Future<void> shot(String name) async {
      if (!touring) return;
      await settle();
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await render.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '$_dir/ornek_${++n}_$name.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    await shot('giris');
    await tester.ensureVisible(find.byKey(const Key('sample_choir_load')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sample_choir_load')));
    await settle();
    expect(tester.takeException(), isNull);
    final tag = find.byKey(const Key('sample_choir_tag'));
    expect(tag, findsOneWidget);
    // A screen reader finds the line and the way out as well.
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(find.semantics.byLabel('Kapat'), findsOne);
    expect(find.semantics.byLabel(RegExp('^Örnek koro, kişiler')), findsOne);
    semantics.dispose();
    // It opens on the board, full of faces.
    expect(find.byType(SingerFace), findsWidgets);
    await shot('pano');
    for (final key in ['home', 'work', 'listen', 'calendar', 'members']) {
      await tester.tap(find.byKey(Key('choir_tab_$key')));
      await settle();
      expect(tester.takeException(), isNull, reason: key);
      await shot(key);
    }
    // A part is picked in place; the sections lie side by side.
    await tester.tap(find.byKey(const Key('pick_alto')));
    await settle();
    expect(tester.takeException(), isNull);
    await shot('parti_secili');
    await tester.tap(find.text('Sesler').first);
    await settle();
    expect(tester.takeException(), isNull);
    await shot('sesler');
    // The singers, then one of them: a page of its own, still labelled.
    await tester.tap(find.text('Koristler').first);
    await settle();
    await shot('koristler');
    final name = find.text('Aylin Sezer').hitTestable();
    for (var i = 0; i < 12 && name.evaluate().isEmpty; i++) {
      await tester.drag(
        find.byType(Scrollable).hitTestable().first,
        const Offset(0, -250),
      );
      await settle();
    }
    await tester.tap(name.first);
    await settle();
    expect(tester.takeException(), isNull);
    expect(tag, findsOneWidget);
    await shot('korist');

    expect(real.choirs, isEmpty);
    expect(real.members, isEmpty);
    await tester.tap(find.byKey(const Key('sample_choir_close')));
    await settle();
    expect(tag, findsNothing);
    expect(find.byKey(const Key('sample_choir_load')), findsOneWidget);
    expect(real.choirs, isEmpty);
    expect(real.events, isEmpty);
    await settle();
    expect(tmp.listSync(), isEmpty);
  });
}
