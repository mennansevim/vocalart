// Pictures of the conductor's dashboard for design review, not a gate.
// Made-up singers, real fonts:
//   flutter test test/choir/roster_tour_test.dart \
//     --dart-define=TOUR_DIR=/absolute/output/dir
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/app/birthdays_screen.dart';
import 'package:resonia/choir/app/choir_scope.dart';
import 'package:resonia/choir/app/choir_screen.dart';
import 'package:resonia/choir/app/face_photo.dart';
import 'package:resonia/choir/app/my_card_screen.dart';
import 'package:resonia/choir/app/piece_fit_screen.dart';
import 'package:resonia/choir/app/roster_screen.dart';
import 'package:resonia/choir/app/singer_screen.dart';
import 'package:resonia/choir/data/birthday_reminders.dart';
import 'package:resonia/choir/data/choir_bundle.dart';
import 'package:resonia/choir/domain/assignment.dart';
import 'package:resonia/choir/domain/birthday_plan.dart';
import 'package:resonia/choir/domain/singer_profile.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/ui/kit.dart';

import '../support/tour_fonts.dart';
import 'choir_screens_test.dart' show FakeCapture, FakeFiles, FakePlayer;
import 'support/choir_lab.dart';
import 'support/sample_choir.dart';

const _dir = String.fromEnvironment('TOUR_DIR');

class _Notifier implements BirthdayNotifier {
  @override
  Future<bool> askPermission() async => true;
  @override
  Future<void> plan(List<BirthdayNote> notes) async {}
}

class _Files extends FakeFiles implements PhotoFiles {
  @override
  Future<Uint8List?> pickPhoto() async => null;
}

void main() {
  testWidgets('pictures', skip: _dir.isEmpty, (tester) async {
    await tester.runAsync(loadTourFonts);
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final lab = (await tester.runAsync(ChoirLab.open))!;
    lab.server.now = DateTime(2027, 1, 1, 12);
    lab.work.migrated = true;
    final cid = lab.choirId;
    final sef = (await tester.runAsync(() => lab.phone('sef')))!;
    final reminders = BirthdayReminders(sef, _Notifier());
    late String workId;
    await tester.runAsync(() async {
      reminders.start();
      for (final (title, high) in [
        ('Ave verum', false),
        ('Kızılcıklar oldu mu', true),
      ]) {
        final f = File('${lab.tmp.path}/$title.mid')
          ..writeAsBytesSync(sampleMidi(tenorHigh: high));
        final midi = await sef.addMidi(
          choir: sef.choir(cid)!,
          sourcePath: f.path,
          fileName: '$title.mid',
          rights: RightsDeclaration.publicDomain,
          trackParts: sampleParts,
        );
        final w = await sef.workRepo.create(
          choirId: cid,
          title: title,
          composer: '',
          voicing: 'SATB',
        );
        await sef.workRepo.update(w, (n) => n.revised(midiIds: [midi.id]));
        if (!high) workId = w.id;
      }
      // Last: a change of works reads the members again.
      await fillChoir(sef, cid);
      fillLive(sef, cid);
      await sef.roster.setLeads(cid, {0, 7});
      for (final i in [0, 1, 3, 4, 5, 7, 8, 9]) {
        final image = (await readPicture(await samplePicture(i)))!;
        final cut = await cutFace(image, const Rect.fromLTWH(20, 40, 260, 260));
        await sef.roster.setPhoto(cid, 'k$i', cut);
      }
    });

    final boundary = GlobalKey();
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    var scale = 1.0;
    var shown = sef;
    Widget app(Widget home) => RepaintBoundary(
      key: boundary,
      child: ChoirScope(
        store: shown,
        birthdays: reminders,
        bundles: ChoirBundles(shown, () async => lab.tmp),
        files: _Files(),
        newPlayer: FakePlayer.new,
        newCapture: () => FakeCapture(() => AudioRouteKind.wired),
        workDirectory: () async => lab.tmp,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: trainerTheme(),
          locale: const Locale('tr'),
          supportedLocales: const [Locale('en'), Locale('tr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: home,
        ),
      ),
    );

    var n = 0;
    Future<void> shot(String name) async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await render.toImage(pixelRatio: 1.5);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '$_dir/${(++n).toString().padLeft(2, '0')}_$name.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    Future<void> long(String name) async {
      await settle();
      await shot(name);
      for (var i = 2; i < 14; i++) {
        final pos = tester
            .state<ScrollableState>(
              find
                  .byWidgetPredicate(
                    (w) =>
                        w is Scrollable &&
                        w.axisDirection == AxisDirection.down,
                  )
                  .first,
            )
            .position;
        if (pos.pixels >= pos.maxScrollExtent - 4) return;
        pos.jumpTo(
          (pos.pixels + pos.viewportDimension * 0.85).clamp(
            0,
            pos.maxScrollExtent,
          ),
        );
        await settle();
        await shot('$name-$i');
      }
    }

    Future<void> show(Widget home) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(home));
      await settle();
    }

    await show(RosterScreen(choirId: cid));
    await long('pano');
    await show(RosterScreen(choirId: cid));
    await tester.tap(find.text('Koristler').first);
    await long('koristler');
    await show(RosterScreen(choirId: cid));
    await tester.tap(find.text('Koristler').first);
    await settle();
    await tester.tap(find.byKey(const Key('roster_reminder')));
    await settle();
    await shot('hatirlatma');
    await show(RosterScreen(choirId: cid));
    await tester.tap(find.text('Eserler').first);
    await long('eserler');
    await show(SingerScreen(choirId: cid, singerId: 'k0'));
    await long('korist');
    await show(SingerEditor(choirId: cid, singerId: 'k0'));
    await long('duzenle');
    await show(BirthdaysScreen(choirId: cid));
    await long('dogum_gunleri');
    await show(PieceFitScreen(workId: workId));
    await long('eser_uyumu');
    await tester.tap(find.byKey(const Key('listen_more')));
    await settle();
    await shot('eser_dinle');
    final face = (await tester.runAsync(
      () async => readPicture(await samplePicture(2)),
    ))!;
    await show(FaceCropScreen(image: face, crumb: 'Pano'));
    await shot('resim_yerlestir');
    scale = 1.6;
    await show(RosterScreen(choirId: cid));
    await long('pano_buyuk_yazi');
    scale = 1;
    TC.use(TrainerBrightness.dark);
    await show(RosterScreen(choirId: cid));
    await long('pano_koyu');
    TC.use(TrainerBrightness.light);
    await tester.runAsync(() => fillLarge(sef, cid));
    await show(RosterScreen(choirId: cid));
    await long('pano_kalabalik');
    // A singer's own phone.
    shown = (await tester.runAsync(() async {
      final ece = await lab.phone('ece')
        ..cards.on = true;
      return ece;
    }))!;
    await show(ChoirScreen(choirId: cid));
    await shot('korist_koro');
    await show(MyCardScreen(choirId: cid));
    await long('korist_bilgi_bos');
    await tester.runAsync(() async {
      final image = (await readPicture(await samplePicture(4)))!;
      await shown.cards.save(
        cid,
        birthday: Birthday(day: 14, month: 3, year: 1998),
        photo: await cutFace(image, const Rect.fromLTWH(20, 40, 260, 260)),
      );
      sef.cards.on = true;
      await sef.syncOnline(cid);
      await sef.cards.fetch(cid);
    });
    await show(MyCardScreen(choirId: cid));
    await long('korist_bilgi_dolu');
    scale = 1.6;
    await show(MyCardScreen(choirId: cid));
    await long('korist_bilgi_buyuk_yazi');
    scale = 1;
    TC.use(TrainerBrightness.dark);
    await show(MyCardScreen(choirId: cid));
    await long('korist_bilgi_koyu');
    TC.use(TrainerBrightness.light);
    shown = sef;
    await show(SingerScreen(choirId: cid, singerId: 'ece'));
    await long('sef_korist_karti');
    await show(BirthdaysScreen(choirId: cid));
    await long('sef_dogum_gunleri');
    reminders.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(lab.close);
  });
}
