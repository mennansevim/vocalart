import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/application/listen_choice_controller.dart';
import 'package:resonia/application/result_history.dart';
import 'package:resonia/domain/perception/pitch_comparison.dart';
import 'package:resonia/trainer/domain/learning_package.dart';
import 'package:resonia/trainer/home/home_shell.dart';
import 'package:resonia/trainer/home/week_plan_screen.dart';
import 'package:resonia/trainer/prepare/breath_screen.dart';
import 'package:resonia/trainer/state/trainer_store.dart';

import '../support/tour_fonts.dart';
import 'trainer_app_test.dart' show app, packageStore, settle, tapKey;

/// Today's rows, tomorrow's line and the small tiles.
Future<TrainerStore> _store() async {
  final store = packageStore({
    'onboardingDone': true,
    'setupDone': true,
    'dailyMinutes': 5,
    'answers': {
      'goals': ['beginner'],
      'goal': 'beginner',
      'goalsDay': '2026-10-29',
    },
  });
  await store.load();
  return store;
}

void _cleanRound(TrainerStore store) {
  final step = store.packageCursor!.step!;
  final level = draftPitchLevels.firstWhere(
    (l) => l.exerciseId == step.task!.exerciseId,
  );
  final round = PitchPairRound(level, Random(1));
  final ok = store.recordPackagePractice(
    musicIntro,
    step,
    ResultHistoryEntry(
      attemptId: 'attempt-0001',
      result: round.toResult(
        [for (var i = 0; i < round.length; i++) round.correctOf(i)],
        List.filled(round.length, 1),
        sessionId: 'attempt-0001',
        createdAt: DateTime.utc(2026, 10, 29, 8),
      ),
    ),
  );
  expect(ok, isTrue);
}

Finder _in(String key, Finder inner) =>
    find.descendant(of: find.byKey(Key(key)), matching: inner);

void main() {
  testWidgets('what is done folds away and the next exercise opens', (
    tester,
  ) async {
    final store = await _store();
    await tester.pumpWidget(app(store));
    await settle(tester);
    final first = store.packageCursor!.step!.title;
    expect(_in('route_lesson', find.text('Başla')), findsOneWidget);
    expect(_in('route_breath', find.text('Başla')), findsNothing);
    expect(find.byKey(const Key('today_tomorrow')), findsNothing);

    _cleanRound(store);
    await settle(tester);
    expect(find.byKey(const Key('route_lesson')), findsNothing);
    expect(_in('route_breath', find.text('Başla')), findsOneWidget);
    // The done row names the exercise that was played, not the next one.
    expect(find.text(first), findsNothing);
    await tapKey(tester, 'today_done');
    expect(_in('today_done_list', find.text(first)), findsOneWidget);
    await tapKey(tester, 'today_done');
    expect(find.byKey(const Key('today_done_list')), findsNothing);

    await tapKey(tester, 'today_begin');
    expect(find.byType(BreathScreen), findsOneWidget);
  });

  testWidgets('tomorrow is the step learned today, on every plan view', (
    tester,
  ) async {
    final store = await _store();
    final first = store.packageCursor!.step!;
    // Before the round nothing about tomorrow can be known.
    expect(tomorrowLessonLine(store), isNull);
    expect(
      WeekPlanScreen.programmeLesson(store, 1),
      'Programdaki sıradaki ders',
    );
    _cleanRound(store);
    // The next new step waits behind the second day of today's.
    expect(store.packageCursor!.step!.id, isNot(first.id));
    expect(store.tomorrowCursor!.step!.id, first.id);
    expect(store.tomorrowCursor!.dueReview, isTrue);
    await tester.pumpWidget(app(store));
    await settle(tester);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('today_tomorrow')))
          .textSpan!
          .toPlainText(),
      'Yarın: ${first.title}, ikinci kez',
    );
    // The row that names tomorrow opens the plan on tomorrow.
    await tapKey(tester, 'today_details');
    expect(_in('plan_tomorrow', find.text(first.title)), findsOneWidget);
    expect(find.textContaining('Aralıklar dersi'), findsNothing);
  });

  for (final (size, scale) in [
    (const Size(320, 640), 1.0),
    (const Size(320, 640), 1.35),
    (const Size(320, 640), 2.0),
    (const Size(390, 844), 1.3),
  ]) {
    testWidgets('Today fits ${size.width} at text $scale', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(loadTourFonts);
      final store = await _store();
      await tester.pumpWidget(app(store));
      await settle(tester);
      expect(tester.takeException(), isNull);
      _cleanRound(store);
      await settle(tester);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byKey(const Key('daily_challenge_card')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      store.markBreathDone();
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
