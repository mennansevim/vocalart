import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/application/result_history.dart';
import 'package:resonia/infrastructure/audio/orphan_audio_cleaner.dart';
import 'package:resonia/infrastructure/audio/welcome_sound.dart';
import 'package:resonia/trainer/app/trainer_app.dart';
import 'package:resonia/trainer/audio/trainer_audio.dart';
import 'package:resonia/trainer/state/trainer_store.dart';
import 'package:resonia/trainer/ui/launch_scene.dart';

class _Welcome implements WelcomeSound {
  _Welcome({this.sounds = true, this.delay = Duration.zero});
  final bool sounds;
  final Duration delay;
  int stops = 0;
  @override
  bool get available => sounds;
  @override
  Future<void> prepare() async {}
  @override
  Future<bool> play({bool short = false}) => delay == Duration.zero
      ? Future.value(sounds)
      : Future.delayed(delay, () => sounds);
  @override
  Future<void> stop() async => stops++;
}

void main() {
  final scene = find.byType(LaunchScene);

  Future<TrainerStore> learner({bool newcomer = false}) async {
    final store = TrainerStore(
      MemoryTrainerPersistence(),
      clock: () => DateTime(2026, 12, 24, 9),
    );
    await store.load();
    return store
      ..onboardingDone = !newcomer
      ..showMascot = false;
  }

  Future<void> open(
    WidgetTester tester,
    TrainerStore store, {
    WelcomeSound? welcome,
    bool drawable = true,
  }) async {
    final art = drawable ? await tester.runAsync(LaunchArt.load) : null;
    if (drawable) expect(art, isNotNull, reason: 'shader and images load');
    await tester.pumpWidget(
      TrainerApp(
        store: store,
        audio: TrainerAudio.silent(),
        welcome: welcome,
        launchArt: () async => art,
        history: InMemoryResultHistory(),
        liveAudio: false,
        startupCleanup: () async {},
        purgeTempAudio: () async => const OrphanCleanupReport(),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  LaunchCut? cut(WidgetTester tester) => tester.widget<LaunchScene>(scene).cut;

  testWidgets('full scene first, the short one later that day', (tester) async {
    final store = await learner();
    await open(tester, store, welcome: _Welcome());
    expect(cut(tester), LaunchCut.long);
    await tester.pump(const Duration(milliseconds: 4700));
    expect(scene, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(scene, findsNothing);

    await tester.pumpWidget(const SizedBox());
    await open(tester, store, welcome: _Welcome());
    expect(cut(tester), LaunchCut.short);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(scene, findsNothing);
  });

  testWidgets('a launch without sound is short and keeps the day', (
    tester,
  ) async {
    final store = await learner();
    await open(tester, store, welcome: _Welcome(sounds: false));
    expect(cut(tester), LaunchCut.short);
    expect(store.welcomeDay, isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a slow player does not hold back or shorten the scene', (
    tester,
  ) async {
    final store = await learner();
    await open(
      tester,
      store,
      welcome: _Welcome(delay: const Duration(seconds: 2)),
    );
    expect(cut(tester), isNull);
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pump();
    expect(cut(tester), LaunchCut.long);
    await tester.pump(const Duration(seconds: 2));
    expect(store.welcomeDay, '2026-12-24');
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('a tap fades it out and ends the sound', (tester) async {
    final welcome = _Welcome();
    await open(tester, await learner(), welcome: welcome);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tapAt(const Offset(200, 300));
    expect(welcome.stops, 1);
    await tester.pump(const Duration(milliseconds: 100));
    expect(scene, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(scene, findsNothing);
  });

  testWidgets('leaving the app or opening a page drops it', (tester) async {
    await open(tester, await learner(), welcome: _Welcome());
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pump();
    expect(scene, findsNothing);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a newcomer and a phone that cannot draw it go straight in', (
    tester,
  ) async {
    await open(tester, await learner(newcomer: true), welcome: _Welcome());
    expect(scene, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await open(tester, await learner(), drawable: false);
    expect(scene, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('reduced motion rests on one picture', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester, await learner(), welcome: _Welcome());
    expect(tester.widget<LaunchScene>(scene).still, isTrue);
    await tester.pump(const Duration(milliseconds: 950));
    expect(scene, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(scene, findsNothing);
  });

  testWidgets('a screen reader gets the app at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester, await learner(), welcome: _Welcome());
    expect(scene, findsNothing);
    await tester.pump(const Duration(seconds: 1));
  });

  // Without runAsync no further picture of the film is ever decoded.
  testWidgets('the scene ends on time when its film stands still', (
    tester,
  ) async {
    final art = (await tester.runAsync(LaunchArt.load))!;
    var ended = false;
    await tester.pumpWidget(
      LaunchScene(art: art, cut: LaunchCut.long, onDone: () => ended = true),
    );
    await tester.pump(const Duration(milliseconds: 4700));
    expect(art.blend, 1, reason: 'rests on the last picture it has');
    expect(ended, isFalse);
    await tester.pump(const Duration(milliseconds: 200));
    expect(ended, isTrue);
    await tester.pumpWidget(const SizedBox());
    art.dispose();
  });

  testWidgets('the film plays to its end and can close at any point', (
    tester,
  ) async {
    await tester.runAsync(() async {
      Future<void> settle(LaunchArt art) async {
        final late = DateTime.now().add(const Duration(seconds: 10));
        while (art.blend == 1 && DateTime.now().isBefore(late)) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      }

      final art = (await LaunchArt.load())!;
      expect(art.blend, 0);
      art.playTo(4.8);
      await settle(art);
      expect(art.blend, closeTo(.6, .001), reason: 'caught up at 4.8 s');
      art.playTo(60);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(art.blend, 1, reason: 'past its end it rests');
      art
        ..dispose()
        ..dispose();

      // A picture still on its way finds the film gone.
      (await LaunchArt.load())!
        ..playTo(2)
        ..dispose()
        ..playTo(3);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
  });

  testWidgets('the wall fills every screen', (tester) async {
    addTearDown(tester.view.reset);
    for (final size in const [
      Size(390, 845),
      Size(375, 667),
      Size(820, 1180),
    ]) {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      final art = (await tester.runAsync(LaunchArt.load))!;
      const key = Key('shot');
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: ColoredBox(
            color: const Color(0xFF000000),
            child: LaunchScene(art: art, cut: LaunchCut.long, onDone: () {}),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      final data = await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(key))
            .toImage();
        final bytes = await image.toByteData();
        image.dispose();
        return bytes!;
      });
      final w = size.width.toInt(), h = size.height.toInt();
      int at(int x, int y, int channel) =>
          data!.getUint8((y * w + x) * 4 + channel);
      // Pale wall in all four corners; the yellow note in the middle.
      for (final (x, y) in [(2, 2), (w - 3, 2), (2, h - 3), (w - 3, h - 3)]) {
        expect(at(x, y, 2), greaterThan(110), reason: '$size $x,$y');
      }
      final unit = size.width < size.height / 2.1667
          ? size.width
          : size.height / 2.1667;
      final note = (
        x: w ~/ 2 - (unit * .1).round(),
        y: (h / 2 + unit * .16).round(),
      );
      expect(
        at(note.x, note.y, 0) - at(note.x, note.y, 2),
        greaterThan(80),
        reason: '$size note',
      );
      await tester.pumpWidget(const SizedBox());
      art.dispose();
    }
  });
}
