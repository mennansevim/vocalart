// KORO-GECIS-01: the choir never stands in front of voice training, and
// going there and back is a short fade that loses nothing.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/app/choir_scope.dart';
import 'package:resonia/choir/data/choir_bundle.dart';
import 'package:resonia/choir/data/choir_store.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/app/scope.dart';
import 'package:resonia/trainer/audio/trainer_audio.dart';
import 'package:resonia/trainer/home/home_shell.dart';
import 'package:resonia/trainer/home/mode_fade.dart';
import 'package:resonia/trainer/home/shell_nav_bar.dart';
import 'package:resonia/trainer/learn/levels_screen.dart';
import 'package:resonia/trainer/state/trainer_store.dart';
import 'package:resonia/trainer/ui/kit.dart';

import 'choir_screens_test.dart' show FakeCapture, FakeFiles, FakePlayer;
import 'support/choir_lab.dart';

void main() {
  late ChoirLab lab;
  setUp(() async => lab = await ChoirLab.open());
  tearDown(() => lab.close());

  Finder key(String k) => find.byKey(Key(k));

  /// Opens the shell for the alto Aylin, or for a phone without a choir.
  Future<TrainerStore> open(
    WidgetTester tester, {
    String mode = 'voice',
    bool withChoir = true,
    bool still = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final trainer = TrainerStore(MemoryTrainerPersistence());
    late ChoirStore store;
    await tester.runAsync(() async {
      await trainer.load();
      if (withChoir) {
        store = await lab.phone('aylin');
      } else {
        store = ChoirStore(
          persistence: MemoryChoirPersistence(),
          mediaRoot: () async => lab.tmp,
          clock: () => lab.server.now,
        );
        await store.load();
      }
    });
    trainer.appMode = mode;
    await tester.pumpWidget(
      TrainerScope(
        store: trainer,
        audio: TrainerAudio(),
        liveAudio: false,
        child: ChoirScope(
          store: store,
          bundles: ChoirBundles(store, () async => lab.tmp),
          files: FakeFiles(),
          newPlayer: FakePlayer.new,
          newCapture: () => FakeCapture(() => AudioRouteKind.wired),
          workDirectory: () async => lab.tmp,
          child: MaterialApp(
            theme: trainerTheme(),
            locale: const Locale('tr'),
            supportedLocales: const [Locale('en'), Locale('tr')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: still),
              child: child!,
            ),
            home: const HomeShell(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return trainer;
  }

  ScrollPosition today(WidgetTester tester) => tester
      .stateList<ScrollableState>(
        find.descendant(
          of: find.byType(PlayTab, skipOffstage: false),
          matching: find.byType(Scrollable, skipOffstage: false),
          skipOffstage: false,
        ),
      )
      .firstWhere((s) => s.axisDirection == AxisDirection.down)
      .position;

  double shown(WidgetTester tester) =>
      tester.widget<ModePage>(find.byType(ModePage).first).opacity.value;

  testWidgets('voice training is where it was left after the choir', (
    tester,
  ) async {
    final t = await open(tester);
    final before = today(tester);
    before.jumpTo(160);
    await tester.pumpAndSettle();
    t.openMode('choir');
    await tester.pumpAndSettle();
    expect(key('choir_tab_home'), findsOneWidget);
    expect(key('tab_today'), findsNothing);
    await tester.tap(key('mode_voice'));
    await tester.pumpAndSettle();
    expect(key('tab_today'), findsOneWidget);
    expect(identical(today(tester), before), isTrue);
    expect(today(tester).pixels, 160);
  });

  testWidgets('one mode is gone before the other shows', (tester) async {
    final t = await open(tester);
    t.openMode('choir');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    // Leaving: still voice training, half faded, deaf to taps.
    expect(key('tab_today'), findsOneWidget);
    expect(key('choir_tab_home'), findsNothing);
    expect(shown(tester), inExclusiveRange(0, 1));
    await tester.tap(key('tab_levels'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 70));
    await tester.pump(const Duration(milliseconds: 16));
    expect(key('tab_today'), findsNothing);
    expect(key('choir_tab_home'), findsOneWidget);
    expect(shown(tester), lessThan(.6));
    // The whole change is short.
    await tester.pump(const Duration(milliseconds: 240));
    await tester.pump();
    expect(shown(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a press on the way out fades with the page', (tester) async {
    await open(tester, mode: 'choir');
    // The ink is painted by the nearest Material: it must sit inside the fade.
    final ink = Material.of(tester.element(key('mode_voice')));
    RenderObject? at = ink as RenderObject;
    while (at != null && at is! RenderAnimatedOpacity) {
      at = at.parent;
    }
    expect(at, isNotNull);
  });

  testWidgets('a change of mind half-way turns back', (tester) async {
    final t = await open(tester);
    t.openMode('choir');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    t.openMode('voice');
    await tester.pumpAndSettle();
    expect(key('tab_today'), findsOneWidget);
    expect(key('choir_tab_home'), findsNothing);
    expect(shown(tester), 1);
  });

  testWidgets('with reduced motion the modes change at once', (tester) async {
    final t = await open(tester, still: true);
    t.openMode('choir');
    await tester.pump();
    expect(key('choir_tab_home'), findsOneWidget);
    expect(shown(tester), 1);
  });

  testWidgets('back leaves the choir, not the app', (tester) async {
    final t = await open(tester, mode: 'choir');
    expect(key('choir_tab_home'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(t.appMode, 'voice');
    expect(key('tab_today'), findsOneWidget);
  });

  testWidgets('from Profile and back lands on the tab it was opened from', (
    tester,
  ) async {
    final t = await open(tester);
    await tester.tap(key('tab_levels'));
    await tester.pumpAndSettle();
    await tester.tap(key('open_settings').hitTestable());
    await tester.pumpAndSettle();
    await tester.ensureVisible(key('mode_choir'));
    await tester.tap(key('mode_choir'));
    await tester.pumpAndSettle();
    expect(t.appMode, 'choir');
    await tester.tap(key('mode_voice'));
    await tester.pumpAndSettle();
    expect(find.byType(LevelsScreen).hitTestable(), findsOneWidget);
  });

  testWidgets('without a choir Today is silent and the door has a way out', (
    tester,
  ) async {
    final t = await open(tester, withChoir: false);
    expect(
      find.byKey(const Key('today_choir'), skipOffstage: false),
      findsNothing,
    );
    t.openMode('choir');
    await tester.pumpAndSettle();
    await tester.tap(key('mode_voice'));
    await tester.pumpAndSettle();
    expect(t.appMode, 'voice');
    expect(key('tab_today'), findsOneWidget);
  });

  testWidgets('every choir tab can go back, and none is cut above the bar', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    await open(tester, mode: 'choir');
    for (final tab in ['home', 'work', 'exercises', 'calendar']) {
      await tester.tap(key('choir_tab_$tab'));
      await tester.pumpAndSettle();
      expect(key('mode_voice').hitTestable(), findsOneWidget, reason: tab);
      final list = tester
          .stateList<ScrollableState>(find.byType(Scrollable).hitTestable())
          .firstWhere((s) => s.axisDirection == AxisDirection.down);
      final bottom = tester.getBottomLeft(find.byWidget(list.widget)).dy;
      final bar = tester.getTopLeft(find.byType(ShellNavBar)).dy;
      expect(bottom, moreOrLessEquals(bar, epsilon: 1), reason: tab);
    }
  });
}
