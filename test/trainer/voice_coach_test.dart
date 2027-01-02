import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/home/home_shell.dart';
import 'package:resonia/trainer/prepare/breath_screen.dart';
import 'package:resonia/trainer/prepare/voice_coach_figure.dart';
import 'package:resonia/trainer/prepare/voice_coach_guide_screen.dart';
import 'package:resonia/trainer/state/trainer_store.dart';

import '../support/tour_fonts.dart';
import 'trainer_app_test.dart' show app, memoryStore, settle, tapKey;

/// Set to a folder to keep pictures of the screens.
final _shots = Platform.environment['SES_KOCU_SHOTS'];

Future<void> shot(WidgetTester tester, String name) async {
  if (_shots == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('shot')),
  );
  await tester.runAsync(() async {
    for (final name in ['singer', 'device']) {
      await precacheImage(
        AssetImage('assets/voice_coach/$name.webp'),
        tester.element(find.byKey(const Key('shot'))),
      );
    }
  });
  await tester.pump();
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File(
      '$_shots/$name.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List(), flush: true);
  });
}

Future<TrainerStore> openScreen(
  WidgetTester tester,
  Widget screen, {
  Map<String, Object?> answers = const {},
  bool dark = false,
  Size size = const Size(390, 844),
  ValueChanged<Object?>? onPop,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final store = memoryStore({
    'onboardingDone': true,
    'setupDone': true,
    'darkMode': dark,
    'answers': answers,
  });
  await store.load();
  await tester.pumpWidget(
    RepaintBoundary(key: const Key('shot'), child: app(store)),
  );
  await settle(tester);
  Navigator.of(tester.element(find.byType(HomeShell)))
      .push<Object?>(MaterialPageRoute(builder: (_) => screen))
      .then((v) => onPop?.call(v));
  await settle(tester);
  return store;
}

Future<void> run(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

String coachLine(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('breath_coach_line'))).data!;

void main() {
  setUpAll(loadTourFonts);

  group('button plan', () {
    List<int> plan(int cycles, int most) => [
      for (var c = 0; c < cycles; c++) closedButtonsAt(c, cycles, most),
    ];

    test('starts open, closes one at a time and reaches the most', () {
      expect(plan(10, 4), [0, 0, 1, 1, 2, 2, 3, 3, 4, 4]);
      expect(plan(5, 3), [0, 0, 1, 2, 3]);
      for (final cycles in [5, 10, 15]) {
        for (var most = 1; most <= 4; most++) {
          final p = plan(cycles, most);
          expect(p.first, 0);
          expect(p.last, most);
          for (var i = 1; i < p.length; i++) {
            expect(p[i] - p[i - 1], inInclusiveRange(0, 1));
          }
        }
      }
    });

    test('a very short guide stays in range', () {
      expect(plan(1, 4), [0]);
      expect(closedButtonsAt(99, 10, 3), 3);
      expect(closedButtonsAt(0, 0, 3), 0);
    });

    test('the farthest button closes first; with four only the nose', () {
      expect(openButtons(0), [1, 2, 3, 4]);
      expect(openButtons(1), [2, 3, 4]);
      expect(openButtons(4), isEmpty);
    });
  });

  testWidgets('without the device the guide is as it was', (tester) async {
    await openScreen(tester, const BreathScreen(totalSeconds: 60));
    expect(find.byKey(const Key('breath_tool')), findsOneWidget);
    expect(find.byType(VoiceCoachStrip), findsNothing);
    await tapKey(tester, 'breath_start');
    expect(find.byKey(const Key('breath_tool')), findsNothing);
    await run(tester, 7);
    expect(find.text('Yavaşça ver'), findsOneWidget);
    expect(find.byKey(const Key('breath_coach_line')), findsNothing);
    await leave(tester);
  });

  testWidgets('with the device the guide asks for the buttons in turn', (
    tester,
  ) async {
    final store = await openScreen(
      tester,
      const BreathScreen(totalSeconds: 60),
    );
    await shot(tester, 'nefes-aparatsiz');
    await tester.ensureVisible(find.text('Ses Koçu ile'));
    await tester.tap(find.text('Ses Koçu ile'));
    await settle(tester);
    expect(store.breathWithVoiceCoach, isTrue);
    await shot(tester, 'nefes-ses-kocu');
    await tapKey(tester, 'breath_start');
    expect(coachLine(tester), 'Düğmelerin hepsi açık');
    await run(tester, 7);
    expect(find.text('“U” ile ver'), findsOneWidget);
    // 60 s, three buttons: two breaths open, then one more at each breath.
    await run(tester, 18);
    expect(coachLine(tester), 'Şimdi 1. düğmeyi kapat');
    await shot(tester, 'nefes-kapat');
    await run(tester, 6);
    expect(coachLine(tester), '1 düğme kapalı');
    await run(tester, 24);
    expect(coachLine(tester), '3 düğme kapalı');
    await run(tester, 8);
    expect(find.byKey(const Key('breath_continue')), findsOneWidget);
    expect(find.byType(VoiceCoachStrip), findsNothing);
    expect(store.breathedToday, isTrue);
    await leave(tester);
  });

  testWidgets('the guide page opens from the exercise and picks the device', (
    tester,
  ) async {
    final store = await openScreen(tester, const BreathScreen());
    await tester.ensureVisible(find.byKey(const Key('breath_tool_guide')));
    await tapKey(tester, 'breath_tool_guide');
    expect(find.byType(VoiceCoachGuideScreen), findsOneWidget);
    await tapKey(tester, 'voice_coach_use');
    expect(find.byType(VoiceCoachGuideScreen), findsNothing);
    expect(store.breathWithVoiceCoach, isTrue);
    expect(find.byType(VoiceCoachStrip), findsOneWidget);
    await leave(tester);
  });

  testWidgets('the sign on Today leads to the guide and the exercise', (
    tester,
  ) async {
    for (final size in const [Size(390, 844), Size(320, 568)]) {
      final store = await openScreen(tester, const SizedBox(), size: size);
      Navigator.of(tester.element(find.byType(SizedBox).last)).pop();
      await settle(tester);
      await shot(tester, 'bugun-${size.width.round()}');
      expect(tester.takeException(), isNull);
      await tapKey(tester, 'open_voice_coach');
      expect(find.byType(VoiceCoachGuideScreen), findsOneWidget);
      await tapKey(tester, 'voice_coach_use');
      await settle(tester);
      expect(find.byType(BreathScreen), findsOneWidget);
      expect(store.breathWithVoiceCoach, isTrue);
      await leave(tester);
    }
  });

  testWidgets('the picture walks the buttons until one is picked', (
    tester,
  ) async {
    await openScreen(tester, const VoiceCoachGuideScreen());
    int closed() =>
        tester.widget<VoiceCoachScene>(find.byType(VoiceCoachScene)).closed;
    final first = closed();
    await run(tester, 4);
    await shot(tester, 'rehber-acik');
    await run(tester, 6);
    expect(closed(), greaterThan(first));
    for (final n in [3, 4]) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('voice_coach_steps')),
          matching: find.text('$n'),
        ),
      );
      await run(tester, 7);
      expect(closed(), n);
      await shot(tester, 'rehber-$n');
    }
    await run(tester, 5);
    expect(closed(), 4);
    for (final (i, drag) in [500.0, 600.0, 600.0].indexed) {
      await tester.drag(
        find.byKey(const Key('voice_coach_guide')),
        Offset(0, -drag),
      );
      await settle(tester);
      await shot(tester, 'rehber-alt-$i');
    }
    await leave(tester);
  });

  testWidgets('the most buttons are kept, links open, refusals are told', (
    tester,
  ) async {
    final opened = <Uri>[];
    var works = true;
    final store = await openScreen(
      tester,
      VoiceCoachGuideScreen(
        openLink: (u) async {
          opened.add(u);
          return works;
        },
      ),
    );
    expect(store.voiceCoachButtons, 3);
    final list = find.descendant(
      of: find.byKey(const Key('voice_coach_guide')),
      matching: find.byType(Scrollable),
    );
    final four = find.descendant(
      of: find.byKey(const Key('voice_coach_most')),
      matching: find.text('4'),
    );
    await tester.scrollUntilVisible(four, 200, scrollable: list.first);
    await tester.ensureVisible(four);
    await settle(tester);
    await tester.tap(four);
    await settle(tester);
    expect(store.voiceCoachButtons, 4);
    final video = find.byKey(const Key('voice_coach_video'));
    await tester.scrollUntilVisible(video, 200, scrollable: list.first);
    await tester.tap(video);
    await settle(tester);
    works = false;
    final product = find.byKey(const Key('voice_coach_product'));
    await tester.scrollUntilVisible(product, 100, scrollable: list.first);
    await tester.tap(product);
    await settle(tester);
    expect(opened.map((u) => u.host), ['www.youtube.com', 'www.trendyol.com']);
    expect(find.text('Sayfa açılamadı. Tekrar dene.'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('the picture says what the breath does; the device is shown', (
    tester,
  ) async {
    await openScreen(tester, const VoiceCoachGuideScreen());
    String phase() =>
        tester.widget<Text>(find.byKey(const Key('voice_coach_phase'))).data!;
    Future<void> pick(int n) async {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('voice_coach_steps')),
          matching: find.text('$n'),
        ),
      );
      await tester.pump();
    }

    // Every phase of a whole breath, whatever moment it starts at.
    Future<Set<String>> breath() async {
      final seen = <String>{};
      for (var i = 0; i < 70; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        seen.add(phase());
      }
      return seen;
    }

    await pick(3);
    expect(await breath(), {'Burnundan al', '“U” diye üfle'});
    await pick(4);
    expect(await breath(), {'Burnundan al', 'Burnundan gider'});
    await tester.scrollUntilVisible(
      find.byKey(const Key('voice_coach_photo')),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('voice_coach_guide')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
    await leave(tester);
  });

  testWidgets('a picked number pushes in every key up to it, and they stay', (
    tester,
  ) async {
    await openScreen(tester, const VoiceCoachGuideScreen());
    Finder key(int n) => find.descendant(
      of: find.byKey(const Key('voice_coach_steps')),
      matching: find.text('$n'),
    );
    double y(int n) => tester.getCenter(key(n)).dy;
    List<int> pushedIn() {
      final open = [for (var n = 1; n <= 4; n++) y(n)].reduce(math.min);
      final low = y(0) + 2;
      return [
        for (var n = 1; n <= 4; n++)
          if (y(n) > open + 1 || y(n) > low) n,
      ];
    }

    for (final (pick, expected) in [
      (2, [1, 2]),
      (4, [1, 2, 3, 4]),
      (1, [1]),
      (0, <int>[]),
      (3, [1, 2, 3]),
    ]) {
      await tester.tap(key(pick));
      await run(tester, 1);
      expect(pushedIn(), expected);
      // Longer than a whole breath: nothing springs back.
      await run(tester, 13);
      expect(pushedIn(), expected);
      expect(
        tester.widget<VoiceCoachScene>(find.byType(VoiceCoachScene)).closed,
        pick,
      );
      if (pick == 2) await shot(tester, 'rehber-2');
    }
    await leave(tester);
  });

  testWidgets('with reduced motion the picture stands still', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await openScreen(tester, const VoiceCoachGuideScreen());
    expect(find.byKey(const Key('voice_coach_play')), findsNothing);
    await run(tester, 14);
    expect(
      tester.widget<VoiceCoachScene>(find.byType(VoiceCoachScene)).closed,
      0,
    );
    await leave(tester);
  });

  testWidgets('fits a small phone, dark', (tester) async {
    await openScreen(
      tester,
      const BreathScreen(totalSeconds: 60),
      answers: const {'breathVoiceCoach': true, 'voiceCoachButtons': 4},
      dark: true,
      size: const Size(320, 568),
    );
    await shot(tester, 'kucuk-koyu-once');
    await tapKey(tester, 'breath_start');
    await run(tester, 56);
    expect(coachLine(tester), '4 düğme kapalı, ses burnundan gider');
    await shot(tester, 'kucuk-koyu-4');
    await leave(tester);
  });
}
