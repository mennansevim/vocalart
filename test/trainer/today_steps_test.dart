import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/domain/curriculum.dart';
import 'package:resonia/trainer/domain/trainers.dart';
import 'package:resonia/trainer/home/today_steps.dart';
import 'package:resonia/trainer/koro/range_test.dart';
import 'package:resonia/trainer/learn/lesson_flow.dart';
import 'package:resonia/trainer/prepare/breath_screen.dart';
import 'package:resonia/trainer/state/trainer_store.dart';

import 'trainer_app_test.dart' show app, memoryStore, settle, tapKey;

Map<String, Object?> _home({int minutes = 10}) => {
  'onboardingDone': true,
  'setupDone': true,
  'dailyMinutes': minutes,
};

void main() {
  testWidgets('"Şimdilik bitir" ends the walk even when the step is done', (
    tester,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: nav, home: const Text('home')),
    );
    TodayStep step(String id, Widget page) => TodayStep(
      id: id,
      short: id,
      title: id,
      subtitle: '',
      startWith: id,
      icon: Icons.circle,
      // Done as soon as it opens, like a package round played today.
      isDone: () => true,
      page: () => page,
    );
    final stop = Builder(
      builder: (c) => TextButton(
        key: const Key('stop'),
        onPressed: () => stopForNow(c),
        child: const Text('stop'),
      ),
    );
    final walk = walkToday(nav.currentState!, [
      step('first', stop),
      step('second', const Text('second page')),
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('stop')));
    await tester.pumpAndSettle();
    await walk;
    expect(find.text('second page'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('the today card names every step and marks the next one', (
    tester,
  ) async {
    final store = memoryStore(_home());
    await store.load();
    await tester.pumpWidget(app(store));
    await settle(tester);

    expect(find.textContaining('3 çalışma, yaklaşık'), findsOneWidget);
    final path = trainerPaths[TrainerKind.pitch]!;
    final lesson = store.nextNode(TrainerKind.pitch)!;
    expect(lesson.kind, NodeKind.intro);
    // The lesson is named by its path and title, not just "Ders".
    final rows = find.byKey(const Key('daily_plan'));
    final name = '${TrainerKind.pitch.shortTitle}: ${lesson.title}';
    expect(
      find.descendant(of: rows, matching: find.text(name)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: rows, matching: find.text('Ses aralığı testi')),
      findsOneWidget,
    );
    // The next step is the open card, with the only start button.
    expect(
      find.descendant(
        of: find.byKey(const Key('route_breath')),
        matching: find.byKey(const Key('today_begin')),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('today_begin')), findsOneWidget);
    expect(find.byKey(const Key('today_done')), findsNothing);
    expect(path.introSlides, isNotEmpty);
  });

  testWidgets('skip moves through the steps without ticking them', (
    tester,
  ) async {
    final store = memoryStore(_home());
    await store.load();
    await tester.pumpWidget(app(store));
    await settle(tester);

    await tapKey(tester, 'today_begin');
    expect(find.byType(BreathScreen), findsOneWidget);
    expect(find.textContaining('Adım 1/3'), findsOneWidget);
    expect(find.textContaining('Sırada: Ders'), findsOneWidget);

    await tapKey(tester, 'today_step_skip');
    expect(find.byType(LessonFlow), findsOneWidget);
    expect(find.textContaining('Adım 2/3'), findsOneWidget);
    expect(find.textContaining('Sırada: Ses'), findsOneWidget);

    await tapKey(tester, 'today_step_skip');
    expect(find.byType(RangeTestScreen), findsOneWidget);
    expect(find.textContaining('Adım 3/3'), findsOneWidget);
    expect(find.text('Atla ve bitir'), findsOneWidget);

    await tapKey(tester, 'today_step_skip');
    expect(find.byKey(const Key('daily_plan')), findsOneWidget);
    // Skipping is not doing: nothing is ticked, no evidence written.
    expect(store.breathedToday, isFalse);
    expect(store.sessionToday, isFalse);
    expect(store.voicedToday, isFalse);
    expect(store.xp, 0);
    expect(find.text('3 çalışma, yaklaşık 10 dk'), findsOneWidget);
  });

  testWidgets('tapping a row opens it; its button starts the walk there', (
    tester,
  ) async {
    final store = memoryStore(_home());
    await store.load();
    await tester.pumpWidget(app(store));
    await settle(tester);

    await tapKey(tester, 'today_row_lesson');
    // Opened in place: nothing started, and the first row closed.
    expect(find.byType(LessonFlow), findsNothing);
    expect(find.byKey(const Key('today_row_breath')), findsOneWidget);
    expect(find.byKey(const Key('today_begin')), findsOneWidget);
    await tapKey(tester, 'today_begin');
    expect(find.byType(LessonFlow), findsOneWidget);
    expect(find.textContaining('Adım 2/3'), findsOneWidget);

    // Closing the lesson leaves the walk.
    await tester.tap(find.byTooltip('Geri').first);
    await settle(tester);
    expect(find.byKey(const Key('daily_plan')), findsOneWidget);
  });

  testWidgets('a finished breath folds away and the lesson opens', (
    tester,
  ) async {
    final store = memoryStore(_home());
    await store.load();
    store.markBreathDone();
    await tester.pumpWidget(app(store));
    await settle(tester);

    expect(find.text('3 çalışmadan 1 tanesi yapıldı'), findsOneWidget);
    expect(find.text('1 çalışma yapıldı'), findsOneWidget);
    expect(find.byKey(const Key('route_breath')), findsNothing);
    await tapKey(tester, 'today_begin');
    expect(find.byType(LessonFlow), findsOneWidget);
    expect(find.textContaining('Adım 2/3'), findsOneWidget);
  });

  test('a voice step is done once marked today and persists', () async {
    final persistence = MemoryTrainerPersistence(_home());
    final store = TrainerStore(
      persistence,
      clock: () => DateTime(2026, 10, 29, 9),
    );
    await store.load();
    expect(store.voicedToday, isFalse);
    store.markVoiceDone();
    await store.flush();
    expect(store.voicedToday, isTrue);
    final tomorrow = TrainerStore(
      persistence,
      clock: () => DateTime(2026, 10, 30, 9),
    );
    await tomorrow.load();
    expect(tomorrow.voiceDay, '2026-10-29');
    expect(tomorrow.voicedToday, isFalse);
  });
}
