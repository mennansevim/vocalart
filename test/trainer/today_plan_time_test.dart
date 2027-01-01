import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/learn/lesson_flow.dart';
import 'package:resonia/trainer/prepare/breath_screen.dart';

import 'trainer_app_test.dart' show app, memoryStore, settle, tapKey;

Map<String, Object?> _home({int minutes = 10}) => {
  'onboardingDone': true,
  'setupDone': true,
  'dailyMinutes': minutes,
};

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  testWidgets('the plan total and the next step time are told apart', (
    tester,
  ) async {
    final store = memoryStore(_home());
    await store.load();
    await tester.pumpWidget(app(store));
    await settle(tester);

    final total = _text(tester, 'today_plan_total');
    final tag = _text(tester, 'today_tag');
    expect(total, '3 çalışma, yaklaşık 10 dk');
    expect(_text(tester, 'today_title'), 'Nefes');
    // Neither borrows the other's number.
    expect(tag, '2 dk');
    expect(total, isNot(contains('2 dk')));

    // The button opens the step the line names.
    await tapKey(tester, 'today_begin');
    expect(find.byType(BreathScreen), findsOneWidget);
  });

  testWidgets('a step with no known time shows none, and the button goes '
      'to the step left', (tester) async {
    final store = memoryStore(_home());
    await store.load();
    store.markBreathDone();
    await tester.pumpWidget(app(store));
    await settle(tester);

    expect(_text(tester, 'today_plan_total'), '3 çalışmadan 1 tanesi yapıldı');
    expect(_text(tester, 'today_tag'), 'Ders');
    await tapKey(tester, 'today_begin');
    expect(find.byType(LessonFlow), findsOneWidget);
  });

  testWidgets('a short day without breath starts with the lesson, no time', (
    tester,
  ) async {
    final store = memoryStore(_home(minutes: 3));
    await store.load();
    await tester.pumpWidget(app(store));
    await settle(tester);
    expect(_text(tester, 'today_plan_total'), '1 çalışma, yaklaşık 3 dk');
    expect(_text(tester, 'today_tag'), 'Ders');
  });

  testWidgets('a finished day says so and offers no step', (tester) async {
    final store = memoryStore(_home());
    await store.load();
    store
      ..markBreathDone()
      ..recordSession()
      ..markVoiceDone();
    await tester.pumpWidget(app(store));
    await settle(tester);

    expect(_text(tester, 'today_title'), 'Bugünlük tamam');
    expect(_text(tester, 'today_plan_total'), 'Bugünlük tamam');
    expect(_text(tester, 'today_done_line'), '3 çalışmanın hepsini yaptın.');
    expect(find.byKey(const Key('today_begin')), findsNothing);
    expect(find.byKey(const Key('today_details')), findsOneWidget);
  });

  testWidgets('large text keeps both times whole', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = memoryStore(_home());
    await store.load();
    await tester.pumpWidget(app(store));
    await settle(tester);

    expect(_text(tester, 'today_plan_total'), '3 çalışma, yaklaşık 10 dk');
    expect(_text(tester, 'today_tag'), '2 dk');
    final line = tester.widget<Text>(find.byKey(const Key('today_tag')));
    // Wraps, never cut with an ellipsis.
    expect(line.maxLines, isNull);
    expect(line.overflow, isNot(TextOverflow.ellipsis));
    expect(tester.takeException(), isNull);
  });

  testWidgets('English wording', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    final store = memoryStore(_home());
    await store.load();
    await tester.pumpWidget(app(store));
    await settle(tester);
    expect(_text(tester, 'today_plan_total'), '3 exercises, about 10 min');
    expect(_text(tester, 'today_tag'), '2 min');
    expect(find.text('Leave for last'), findsOneWidget);

    store.markBreathDone();
    await tester.pumpWidget(app(store));
    await settle(tester);
    expect(_text(tester, 'today_plan_total'), '1 of 3 exercises done');
    expect(_text(tester, 'today_tag'), 'Lesson');
    expect(find.text('1 exercise done'), findsOneWidget);
  });
}
