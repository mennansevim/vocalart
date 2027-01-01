// KORO-SEKME-01: a singer with an invite comes in from the welcome. The code
// is asked for first and once; signing in happens on the way.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/app/choir_scope.dart';
import 'package:resonia/choir/data/choir_bundle.dart';
import 'package:resonia/choir/online/online_choir_controller.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/app/scope.dart';
import 'package:resonia/trainer/audio/trainer_audio.dart';
import 'package:resonia/trainer/home/home_shell.dart';
import 'package:resonia/trainer/onboarding/onboarding_flow.dart';
import 'package:resonia/trainer/state/trainer_store.dart';
import 'package:resonia/trainer/ui/kit.dart';

import 'choir_screens_test.dart' show FakeCapture, FakeFiles, FakePlayer;
import 'support/choir_lab.dart';
import 'support/fake_choir_backend.dart';

void main() {
  late ChoirLab lab;
  setUp(() async => lab = await ChoirLab.open());
  tearDown(() => lab.close());

  Finder key(String k) => find.byKey(Key(k));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await settle(tester);
    await tester.tap(f);
    await settle(tester);
  }

  /// The app's first run on a new phone, as [TrainerApp] switches it.
  Future<(TrainerStore, OnlineChoirController)> firstRun(
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final trainer = TrainerStore(MemoryTrainerPersistence());
    final store = (await tester.runAsync(() async {
      await trainer.load();
      return lab.phone('yeni', synced: false);
    }))!;
    final online = OnlineChoirController(
      FakeChoirBackend(lab.server),
      now: () => lab.server.now,
    )..start();
    addTearDown(online.dispose);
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
          child: OnlineChoirScope(
            controller: online,
            child: MaterialApp(
              theme: trainerTheme(),
              locale: const Locale('tr'),
              supportedLocales: const [Locale('en'), Locale('tr')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: ListenableBuilder(
                listenable: trainer,
                builder: (_, _) => trainer.onboardingDone
                    ? const HomeShell()
                    : OnboardingFlow(onFinished: (_) {}),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    await tap(tester, key('ob_lets_go'));
    await settle(tester);
    await tap(tester, key('ob_choir'));
    return (trainer, online);
  }

  /// Through the sheet and the e-mailed code.
  Future<void> signIn(WidgetTester tester) async {
    await tap(tester, key('choice_email'));
    await tester.enterText(key('sign_in_email'), 'yeni@koro.org');
    await tap(tester, key('sign_in_consent'));
    await tap(tester, key('sign_in_send'));
    await tester.enterText(key('sign_in_code'), '123456');
    await tester.pump();
    await tap(tester, key('sign_in_verify'));
  }

  testWidgets('the code is typed once, and the app opens on the Koro tab', (
    tester,
  ) async {
    final code = (await tester.runAsync(
      () => FakeChoirBackend(
        lab.server,
        signedInAs: 'sef',
      ).createInvite(lab.choirId),
    ))!;
    final (trainer, online) = await firstRun(tester);
    await tester.enterText(key('join_code'), code);
    await tester.pump();
    await tap(tester, key('join_find'));
    expect(online.signedIn, isFalse);
    await signIn(tester);
    // Straight to the choir the code belongs to.
    expect(key('join_code'), findsNothing);
    await tester.enterText(key('join_online_name'), 'Deniz');
    await tester.pump();
    await tap(tester, key('join_request'));

    expect(find.text('Şef onayı bekleniyor'), findsOneWidget);
    expect(key('tab_choir'), findsOneWidget);
    expect(trainer.shellTab, 'tab_choir');
    expect(trainer.choirFirst, isTrue);
    expect(trainer.setupDone, isFalse);
  });

  testWidgets('leaving the door leaves the welcome as it was', (tester) async {
    final (trainer, _) = await firstRun(tester);
    await tester.tap(find.byType(BackSquare));
    await settle(tester);
    expect(key('ob_choir'), findsOneWidget);
    expect(trainer.onboardingDone, isFalse);
  });

  testWidgets('a conductor sets the choir up from the same door', (
    tester,
  ) async {
    final (trainer, online) = await firstRun(tester);
    await tap(tester, key('join_set_up'));
    await signIn(tester);
    await tester.enterText(key('online_choir_name'), 'Yeni Koro');
    await tester.enterText(key('online_my_name'), 'Deniz');
    await tester.pump();
    await tap(tester, key('online_create_confirm'));
    expect(online.choirs.single.choir.name, 'Yeni Koro');
    expect(trainer.onboardingDone, isTrue);
    expect(trainer.shellTab, 'tab_choir');
  });
}
