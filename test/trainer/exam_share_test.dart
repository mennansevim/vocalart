// SINAV-YAYIN-01: the exam's result as a picture for the phone's share menu.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/lang.dart';
import 'package:resonia/trainer/domain/music.dart' show NoteNotation;
import 'package:resonia/trainer/exam/exam_history.dart';
import 'package:resonia/trainer/exam/exam_share.dart';
import 'package:resonia/trainer/koro/range_ladder.dart' show RangeBounds;
import 'package:resonia/trainer/ui/kit.dart';

import '../support/tour_fonts.dart';

final _record = ExamRecord(
  at: DateTime(2027, 1, 1, 9),
  overall: 78,
  singleTone: 100,
  melody: 67,
  rhythm: 67,
);

void main() {
  tearDown(() {
    debugExamPictureSharer = null;
    Lang.en = false;
    TC.use(TrainerBrightness.light);
  });

  Future<void> open(
    WidgetTester tester, {
    RangeBounds? range = const RangeBounds(57, 77),
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    await loadTourFonts();
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: trainerTheme(),
        locale: Locale(Lang.en ? 'en' : 'tr'),
        supportedLocales: const [Locale('en'), Locale('tr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showExamShareSheet(
              context,
              record: _record,
              range: range,
              notation: NoteNotation.solfege,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Finder inPicture(String text) => find.descendant(
    of: find.byType(ExamPicture),
    matching: find.textContaining(text),
  );

  /// Taps the button and waits, in real time, until the picture is [handed]
  /// over: drawing it takes longer on a busy computer.
  Future<void> share(WidgetTester tester, bool Function() handed) async {
    final button = find.byKey(const Key('exam_picture_share'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(button);
      for (var i = 0; i < 400 && !handed(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    });
    expect(handed(), isTrue);
    await tester.pumpAndSettle();
  }

  testWidgets('outside a choir only the picture is offered', (tester) async {
    await open(tester);
    expect(find.text('Sonucunu paylaş'), findsOneWidget);
    expect(find.textContaining('Koroda yayınla'), findsNothing);
    expect(find.textContaining('ses genişliğin var; adın yok'), findsOneWidget);
    for (final text in [
      'Deneme sınavı sonucum',
      '%78',
      '%100',
      '1,7 oktav',
      'La3 – Fa5',
      '1 Ocak 2027',
      'Gerçek bir jüri ya da okul notu değildir',
    ]) {
      expect(inPicture(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('a range that was not measured is left out', (tester) async {
    await open(tester, range: null);
    expect(inPicture('%78'), findsOneWidget);
    expect(inPicture('Ses genişliği'), findsNothing);
    expect(inPicture('oktav'), findsNothing);
    expect(find.textContaining('genişliğin'), findsNothing);
  });

  testWidgets('a 1080 × 1920 picture goes out, on the tap only', (
    tester,
  ) async {
    final sent = <Uint8List>[];
    Rect? origin;
    debugExamPictureSharer = (png, from) async {
      sent.add(png);
      origin = from;
    };
    // In the dark and in large type too, the picture is the same size.
    TC.use(TrainerBrightness.dark);
    await open(tester, scale: 2);
    expect(sent, isEmpty);
    await share(tester, () => sent.isNotEmpty);
    final png = ByteData.sublistView(sent.single);
    expect((png.getUint32(16), png.getUint32(20)), (1080, 1920));
    expect(origin!.isEmpty, isFalse);
    expect(find.byKey(const Key('exam_picture_problem')), findsNothing);
    if (Platform.environment['EXAM_SHOTS'] case final dir?) {
      File('$dir/resim.png').writeAsBytesSync(sent.single);
    }
  });

  testWidgets('a failed share is told and can be tried again', (tester) async {
    var fails = true, tries = 0;
    debugExamPictureSharer = (_, _) async {
      tries++;
      if (fails) throw const FileSystemException('full');
    };
    await open(tester);
    await share(tester, () => tries == 1);
    expect(tester.takeException(), isA<FileSystemException>());
    expect(find.byKey(const Key('exam_picture_problem')), findsOneWidget);
    fails = false;
    await share(tester, () => tries == 2);
    expect(find.byKey(const Key('exam_picture_problem')), findsNothing);
  });

  for (final en in [false, true]) {
    testWidgets('fits 320 px in large type (${en ? 'English' : 'Turkish'})', (
      tester,
    ) async {
      Lang.en = en;
      await open(tester, size: const Size(320, 568), scale: 2);
      await tester.ensureVisible(find.byKey(const Key('exam_picture_share')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
