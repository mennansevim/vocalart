// SERBEST-01: free practice is reachable with a programme and every page of it
// fits small phones and very large text, light and dark.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/lang.dart';
import 'package:resonia/trainer/domain/curriculum.dart';
import 'package:resonia/trainer/domain/music.dart';
import 'package:resonia/trainer/domain/trainers.dart';
import 'package:resonia/trainer/learn/lesson_flow.dart';
import 'package:resonia/trainer/learn/skill_screen.dart';
import 'package:resonia/trainer/state/trainer_store.dart';

import '../support/tour_fonts.dart';
import 'trainer_app_test.dart' show app, packageStore, settle, tapKey;

void main() {
  setUpAll(loadTourFonts);
  tearDown(() => Lang.en = false);

  test('one black key, two spellings', () {
    const n = NoteNotation.solfege;
    expect(PitchClass.spelled(61, n, sharp: true), 'Do♯');
    expect(PitchClass.spelled(61, n, sharp: false), 'Re♭');
    expect(PitchClass.spelled(70, n, sharp: true), 'La♯');
    expect(PitchClass.spelled(70, n, sharp: false), 'Si♭');
    expect(PitchClass.spelled(64, n, sharp: true), 'Mi');
  });

  Future<TrainerStore> openFree(
    WidgetTester tester, [
    void Function(TrainerStore)? prepare,
  ]) async {
    final store = packageStore({'onboardingDone': true, 'setupDone': true});
    await store.load();
    prepare?.call(store);
    await tester.pumpWidget(app(store));
    await settle(tester);
    // Three taps from Today, a learner with a programme too.
    await tapKey(tester, 'tab_1');
    await tapKey(tester, 'side_free');
    return store;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('the third tap from Today starts a lesson', (tester) async {
    final store = await openFree(tester);
    for (final kind in TrainerKind.values) {
      expect(find.byKey(Key('quick_${kind.id}')), findsOneWidget);
    }
    await tapKey(tester, 'quick_interval');
    expect(
      tester.widget<LessonFlow>(find.byType(LessonFlow)).node.id,
      store.nextNode(TrainerKind.interval)!.id,
    );
    Navigator.of(tester.element(find.byType(LessonFlow))).pop();
    await settle(tester);
    // The row above already offers it: not listed as opened again.
    expect(find.byKey(const Key('lib_recent')), findsNothing);
    await close(tester);
  });

  testWidgets('the switch stays put and the last tiles show', (tester) async {
    tester.view.physicalSize = const Size(402, 874); // iPhone 17 Pro
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = packageStore({'onboardingDone': true, 'setupDone': true});
    await store.load();
    await tester.pumpWidget(app(store));
    await settle(tester);
    await tapKey(tester, 'tab_1');
    final before = tester.getTopLeft(find.byKey(const Key('side_free')));
    // Not tapKey: that scrolls the switch to the top first.
    await tester.tap(find.byKey(const Key('side_free')));
    await settle(tester);
    expect(tester.getTopLeft(find.byKey(const Key('side_free'))), before);
    // Something of the second row above the bar says there is more.
    final list = tester.getRect(find.byType(ListView).last);
    expect(
      tester.getTopLeft(find.byKey(const Key('cat_exam'))).dy,
      lessThan(list.bottom - 20),
    );
    await close(tester);
  });

  testWidgets('a Premium lesson shows its lock from there too', (tester) async {
    final store = await openFree(tester, (s) {
      s.proGate = true;
      for (final n in trainerPaths[TrainerKind.interval]!.nodes) {
        if (s.isProLocked(n)) break;
        s.completeNode(n, 1);
      }
    });
    expect(store.isProLocked(store.nextNode(TrainerKind.interval)!), isTrue);
    await tapKey(tester, 'quick_interval');
    expect(find.byKey(const Key('pro_lock')), findsOneWidget);
    await close(tester);
  });

  testWidgets('a finished path opens its own page', (tester) async {
    await openFree(tester, (s) {
      for (final n in trainerPaths[TrainerKind.interval]!.nodes) {
        s.completeNode(n, 1);
      }
      expect(s.nextNode(TrainerKind.interval), isNull);
    });
    await tapKey(tester, 'quick_interval');
    expect(find.byType(SkillScreen), findsOneWidget);
    expect(find.byType(LessonFlow), findsNothing);
    await close(tester);
  });

  for (final (name, size, scale, dark, lang) in const [
    ('320 px', Size(320, 568), 1.0, false, 'tr'),
    ('320 px, 2x text, dark', Size(320, 640), 2.0, true, 'tr'),
    ('landscape, English', Size(844, 390), 1.0, false, 'en'),
  ]) {
    testWidgets('all free practice pages fit: $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final store = packageStore({
        'onboardingDone': true,
        'setupDone': true,
        'language': lang,
        'darkMode': dark,
      });
      await store.load();
      await tester.pumpWidget(app(store));
      await settle(tester);
      await tapKey(tester, 'tab_1');
      expect(find.byKey(const Key('pkg_hero')), findsOneWidget);
      await tapKey(tester, 'side_free');
      for (final page in ['ear', 'rhythm', 'voice', 'exam']) {
        await tapKey(tester, 'cat_$page');
        expect(find.byKey(Key('area_$page')), findsOneWidget);
        expect(tester.takeException(), isNull, reason: page);
        Navigator.of(tester.element(find.byKey(Key('area_$page')))).pop();
        await settle(tester);
      }
      await tapKey(tester, 'lib_all');
      expect(find.byKey(const Key('lib_search')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }
}
