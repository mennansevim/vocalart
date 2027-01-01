// KORO-SEKME-01: the choir is the fifth tab of the app's one bottom bar.
// Going there and back loses nothing, and the bar never leaves.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/app/choir_scope.dart';
import 'package:resonia/choir/data/choir_bundle.dart';
import 'package:resonia/choir/data/choir_store.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/app/scope.dart';
import 'package:resonia/trainer/audio/trainer_audio.dart';
import 'package:resonia/trainer/home/home_shell.dart';
import 'package:resonia/trainer/home/shell_nav_bar.dart';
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
    String tab = 'tab_today',
    bool withChoir = true,
    Map<String, Object?> saved = const {},
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final trainer = TrainerStore(MemoryTrainerPersistence({...saved}));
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
    if (saved.isEmpty) trainer.shellTab = tab;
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

  testWidgets('voice training is where it was left after the choir', (
    tester,
  ) async {
    await open(tester);
    final before = today(tester);
    before.jumpTo(160);
    await tester.pumpAndSettle();
    await tester.tap(key('tab_choir'));
    await tester.pumpAndSettle();
    expect(key('choir_doors'), findsOneWidget);
    // The same bar, all five of it.
    for (final tab in ['today', 'levels', 'free', 'progress', 'choir']) {
      expect(key('tab_$tab').hitTestable(), findsOneWidget, reason: tab);
    }
    await tester.tap(key('tab_today'));
    await tester.pumpAndSettle();
    expect(identical(today(tester), before), isTrue);
    expect(today(tester).pixels, 160);
  });

  testWidgets('each choir page keeps the bar and has three ways home', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    await open(tester, tab: 'tab_choir');
    Future<void> into(String page) async {
      await tester.ensureVisible(key('choir_tab_$page'));
      await tester.pumpAndSettle();
      await tester.tap(key('choir_tab_$page'));
      await tester.pumpAndSettle();
      expect(key('choir_doors'), findsNothing);
    }

    final ways = <String, Future<void> Function()>{
      'work': () => tester.tap(key('choir_back')),
      'exercises': () => tester.tap(key('tab_choir')),
      'calendar': () =>
          tester.flingFrom(const Offset(4, 400), const Offset(220, 0), 900),
    };
    for (final MapEntry(key: page, value: home) in ways.entries) {
      await into(page);
      final list = tester
          .stateList<ScrollableState>(find.byType(Scrollable).hitTestable())
          .firstWhere((s) => s.axisDirection == AxisDirection.down);
      final bottom = tester.getBottomLeft(find.byWidget(list.widget)).dy;
      final bar = tester.getTopLeft(find.byType(ShellNavBar)).dy;
      expect(bottom, moreOrLessEquals(bar, epsilon: 1), reason: page);
      await home();
      await tester.pumpAndSettle();
      expect(key('choir_doors'), findsOneWidget, reason: page);
    }
    // Android's back does the same before it would leave the app.
    await into('work');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(key('choir_doors'), findsOneWidget);
  });

  testWidgets('without a choir nothing on Today or the bar speaks of one', (
    tester,
  ) async {
    await open(tester, withChoir: false);
    expect(key('tab_choir'), findsNothing);
    expect(
      find.byKey(const Key('today_choir'), skipOffstage: false),
      findsNothing,
    );
  });

  testWidgets('the tab is remembered, and the old saved mode is not', (
    tester,
  ) async {
    final t = await open(
      tester,
      saved: {'onboardingDone': true, 'appMode': 'choir'},
    );
    expect(t.shellTab, 'tab_today');
    expect(t.choirTab, isTrue);
  });

  testWidgets('someone who came for the choir opens on it; Today asks first', (
    tester,
  ) async {
    final t = await open(
      tester,
      saved: {
        'onboardingDone': true,
        'answers': {'choirFirst': true},
      },
    );
    expect(key('choir_doors'), findsOneWidget);
    await tester.tap(key('tab_today'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayTab), findsNothing);
    await tester.tap(key('voice_start'));
    await tester.pumpAndSettle();
    // The first question, not the sign-in page; back leaves the questions.
    expect(key('ob_speaker'), findsOneWidget);
    await tester.tap(find.byType(BackSquare));
    await tester.pumpAndSettle();
    expect(key('voice_start'), findsOneWidget);
    expect(t.choirFirst, isTrue);
  });
}
