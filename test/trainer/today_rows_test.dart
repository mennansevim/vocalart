import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/application/listen_choice_controller.dart';
import 'package:resonia/application/result_history.dart';
import 'package:resonia/domain/perception/pitch_comparison.dart';
import 'package:resonia/trainer/domain/learning_package.dart';
import 'package:resonia/trainer/home/home_shell.dart';
import 'package:resonia/trainer/home/today_facts.dart';
import 'package:resonia/trainer/home/today_steps.dart';
import 'package:resonia/trainer/prepare/breath_screen.dart';
import 'package:resonia/trainer/state/trainer_store.dart';
import 'package:resonia/trainer/ui/mascot_catalog.dart';
import 'package:resonia/trainer/koro/koro_hub.dart';
import 'package:resonia/trainer/ui/opening_rows.dart';

import '../support/tour_fonts.dart';
import 'trainer_app_test.dart' show app, settle, tapKey;

/// Today's opening rows (BUGUN-SATIR-01): one open exercise, "Sona bırak",
/// the reason line, and the two words kept apart: "yapıldı" for a round
/// played today, "bitti" only under the two-day rule.
Map<String, Object?> _doc({String goal = 'beginner', int minutes = 10}) => {
  'onboardingDone': true,
  'setupDone': true,
  'dailyMinutes': minutes,
  'answers': {
    'goals': [goal],
    'goal': goal,
    'goalsDay': '2026-10-28',
  },
};

/// A store whose day the test can move.
class _Days {
  _Days(this.doc);
  final Map<String, Object?> doc;
  DateTime now = DateTime(2026, 10, 29, 9);
  late final persistence = MemoryTrainerPersistence(doc);

  Future<TrainerStore> open() async {
    final s = TrainerStore(persistence, clock: () => now);
    await s.load();
    return s;
  }
}

var _attempt = 0;

/// Plays the cursor's pitch exercise; unclean = two wrong answers.
void _play(TrainerStore store, {bool clean = true}) {
  final step = store.packageCursor!.step!;
  final round = PitchPairRound(
    draftPitchLevels.firstWhere((l) => l.exerciseId == step.task!.exerciseId),
    Random(1),
  );
  final id = 'attempt-${(++_attempt).toString().padLeft(4, '0')}';
  final ok = store.recordPackagePractice(
    musicIntro,
    step,
    ResultHistoryEntry(
      attemptId: id,
      result: round.toResult(
        [
          for (var i = 0; i < round.length; i++)
            clean || i > 1 ? round.correctOf(i) : 1 - round.correctOf(i),
        ],
        List.filled(round.length, 1),
        sessionId: id,
        createdAt: store.now.toUtc(),
      ),
    ),
  );
  expect(ok, isTrue);
}

List<String> _ids(TrainerStore s) => [
  for (final t in todaySteps(s, liveAudio: false)) t.id,
];

TodayStep _step(String id, {bool optional = false, bool done = false}) =>
    TodayStep(
      id: id,
      short: id,
      title: id,
      subtitle: id,
      icon: Icons.circle,
      isDone: () => done,
      page: () => null,
      startWith: id,
      optional: optional,
    );

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  group('Sona bırak', () {
    test('moves steps to the end in the order they were moved', () {
      final steps = [for (final id in 'abcd'.split('')) _step(id)];
      List<String> order(List<String> deferred) => [
        for (final s in withDeferredLast(steps, deferred)) s.id,
      ];
      expect(order(const []), ['a', 'b', 'c', 'd']);
      expect(order(const ['a']), ['b', 'c', 'd', 'a']);
      expect(order(const ['c', 'a']), ['b', 'd', 'c', 'a']);
      // An id that left the route (a shorter session) is ignored.
      expect(order(const ['gone', 'b']), ['a', 'c', 'd', 'b']);
    });

    test('is offered only where it changes something', () {
      final steps = [
        _step('a'),
        _step('b', optional: true),
        _step('c'),
        _step('d', optional: true),
      ];
      expect(canDefer(steps, [false, false, false, false], 0), isTrue);
      // The last required one, with only an optional one after it.
      expect(canDefer(steps, [false, false, false, false], 2), isFalse);
      expect(canDefer(steps, [false, false, true, false], 0), isFalse);
      expect(canDefer(steps, [false, false, false, false], 1), isFalse);
      expect(canDefer(steps, [true, false, false, false], 0), isFalse);
    });

    test('lasts the day, survives a restart and ticks nothing', () async {
      final days = _Days(_doc());
      final s = await days.open();
      expect(_ids(s), ['lesson', 'breath']);
      s.deferStep('lesson');
      expect(_ids(s), ['breath', 'lesson']);
      expect(s.packageDoneToday, isFalse);
      expect(s.breathDay, isNull);
      await s.flush();

      final again = await days.open();
      expect(_ids(again), ['breath', 'lesson']);
      // Moved twice = once, at the end.
      again
        ..deferStep('breath')
        ..deferStep('lesson');
      expect(again.deferredToday, ['breath', 'lesson']);
      await again.flush();

      days.now = DateTime(2026, 10, 30, 9);
      final tomorrow = await days.open();
      expect(tomorrow.deferredToday, isEmpty);
      expect(_ids(tomorrow), ['lesson', 'breath']);
      tomorrow.deferStep('lesson');
      expect(tomorrow.deferredToday, ['lesson'], reason: 'yesterday is gone');
    });

    test('a damaged save cannot put a step on the route twice', () async {
      final s = await _Days({
        ..._doc(),
        'deferDay': '2026-10-29',
        'deferred': ['lesson', 'lesson', 7, null],
      }).open();
      expect(_ids(s), ['breath', 'lesson']);
    });

    testWidgets('the next exercise opens, and the walk follows the new order', (
      tester,
    ) async {
      final s = await _Days(_doc()).open();
      await tester.pumpWidget(app(s));
      await settle(tester);
      expect(_text(tester, 'today_title'), 'İki sesin yönünü bul');
      await tapKey(tester, 'today_defer');
      expect(_text(tester, 'today_title'), 'Nefes');
      // The moved one waits below it, still to do.
      expect(
        tester.getTopLeft(find.byKey(const Key('route_breath'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('route_lesson'))).dy),
      );
      expect(find.byKey(const Key('today_done')), findsNothing);

      // The breath page counts from the new order and leads to the lesson
      // that now comes after it.
      await tapKey(tester, 'today_begin');
      expect(find.byType(BreathScreen), findsOneWidget);
      expect(find.textContaining('Adım 1/2'), findsOneWidget);
      expect(find.text('Hazırlık · Adım 1 / 2'), findsOneWidget);
      expect(find.text('Nefesi atla, derse geç'), findsOneWidget);
      await tester.tap(find.byTooltip('Geri').last);
      await settle(tester);
      expect(find.byType(BreathScreen), findsNothing);
    });

    testWidgets('undeferred, the breath closes the day', (tester) async {
      final s = await _Days(_doc()).open();
      _play(s);
      await tester.pumpWidget(app(s));
      await settle(tester);
      await tapKey(tester, 'today_begin');
      expect(find.text('Hazırlık · Adım 2 / 2'), findsOneWidget);
      expect(find.text('Nefesi atla, derse geç'), findsNothing);
    });
  });

  group('the reason line', () {
    Future<String?> why(TrainerStore s) async =>
        packageReason(s, s.packageCursor!);

    test('a new exercise states the rule, a failed one says so', () async {
      final s = await _Days(_doc()).open();
      expect(await why(s), 'Yeni çalışma: iki ayrı günde temiz yapınca biter.');
      _play(s, clean: false);
      expect(await why(s), 'Geçen sefer temiz olmadı, bir kez daha dene.');
    });

    test('"dün" only when it really was yesterday', () async {
      for (final (day, line) in [
        (30, 'Dün temiz yaptın. Bugün de temizse biter.'),
        (31, 'Bir gün temiz yaptın. Bugün de temizse biter.'),
      ]) {
        final days = _Days(_doc());
        final s = await days.open();
        _play(s);
        days.now = DateTime(2026, 10, day, 9);
        expect(s.packageCursor!.dueReview, isTrue);
        expect(await why(s), line);
      }
    });

    testWidgets('no reason, no line', (tester) async {
      final s = await _Days(_doc()).open();
      s.deferStep('lesson');
      await tester.pumpWidget(app(s));
      await settle(tester);
      expect(_text(tester, 'today_title'), 'Nefes');
      expect(find.byKey(const Key('today_why')), findsNothing);
    });
  });

  test('"Yeni:" leaves the name after the first round', () async {
    final s = await _Days(_doc()).open();
    final package = learningPackages.firstWhere(
      (p) => p.stepById('steps-leaps.l1.s3') != null,
    );
    final step = package.stepById('steps-leaps.l1.s3')!;
    final ledger = s.ledgerOf(package.id);
    expect(exerciseName(step, ledger), 'Yeni: ikilik ve birlik');
    ledger.addPractice(
      step.id,
      attemptId: 'half-notes-1',
      day: '2026-10-29',
      clean: false,
    );
    expect(exerciseName(step, ledger), 'İkilik ve birlik');
  });

  group('yapıldı / bitti', () {
    testWidgets('a round that was not clean is done, never finished', (
      tester,
    ) async {
      final s = await _Days(_doc()).open();
      _play(s, clean: false);
      await tester.pumpWidget(app(s));
      await settle(tester);
      expect(
        _text(tester, 'today_plan_total'),
        '2 çalışmadan 1 tanesi yapıldı',
      );
      await tapKey(tester, 'today_done');
      expect(find.text('Yapıldı, temiz olmadı'), findsOneWidget);
      expect(find.textContaining('bitti'), findsNothing);

      s.markBreathDone();
      await settle(tester);
      expect(_text(tester, 'today_title'), 'Bugünlük tamam');
      expect(find.textContaining('bitti'), findsNothing);
      // The trophy is for a measured result only.
      final bird = tester.widget<MascotView>(
        find.descendant(
          of: find.byKey(const Key('daily_plan')),
          matching: find.byType(MascotView),
        ),
      );
      expect(bird.state, isNot(MascotState.celebrate));
    });

    testWidgets('clean on the second day is finished, and says which one', (
      tester,
    ) async {
      final days = _Days(_doc());
      final s = await days.open();
      _play(s);
      expect(levelCleanDays(s.packageCursor!, s.ledgerOf(musicIntroId)), [
        1,
        0,
        0,
        0,
        0,
      ]);
      expect(packagePlayedToday(s).single.milestone, isNull);

      days.now = DateTime(2026, 10, 30, 9);
      expect(packagePlayedToday(s), isEmpty, reason: 'a new day');
      _play(s);
      final played = packagePlayedToday(s).single;
      // The cursor already names the next exercise; the list must not.
      expect(s.packageCursor!.step!.title, isNot(played.title));
      expect(played.title, 'İki sesin yönünü bul');
      expect(played.status, 'Bitti, iki ayrı günde temiz');
      s.markBreathDone();
      await tester.pumpWidget(app(s));
      await settle(tester);
      expect(
        _text(tester, 'today_done_line'),
        contains('"İki sesin yönünü bul" bitti.'),
      );
    });
  });

  group('rows', () {
    testWidgets('one row is open; when the day moves on, it follows', (
      tester,
    ) async {
      final s = await _Days(_doc(goal: 'voice')).open();
      await tester.pumpWidget(app(s));
      await settle(tester);
      final ids = _ids(s);
      expect(ids.length, greaterThan(2));
      for (final id in ids.skip(1)) {
        await tapKey(tester, 'today_row_$id');
        expect(find.byKey(const Key('today_begin')), findsOneWidget);
        expect(find.byKey(Key('today_row_$id')), findsNothing);
      }
      // The learner left the last row open; finishing the day's own next
      // exercise opens the one after it.
      final first = ids.first;
      if (first == 'breath') {
        s.markBreathDone();
      } else {
        _play(s);
      }
      await settle(tester);
      final next = todaySteps(s, liveAudio: false);
      final i = nextRequiredStep(next, [for (final t in next) t.isDone()]);
      expect(_text(tester, 'today_title'), next[i].title);
    });

    testWidgets('the level bar tells its days to a screen reader', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final s = await _Days(_doc()).open();
      await tester.pumpWidget(app(s));
      await settle(tester);
      expect(find.byType(LevelDaysBar), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(const Key('today_level_bar'))).label,
        isNotEmpty,
      );
      handle.dispose();
    });

    testWidgets('the plan opens from its row on a day with nothing known '
        'about tomorrow', (tester) async {
      final s = await _Days(_doc()).open();
      expect(tomorrowLessonLine(s), isNull);
      await tester.pumpWidget(app(s));
      await settle(tester);
      expect(find.byKey(const Key('today_tomorrow')), findsNothing);
      await tapKey(tester, 'today_details');
      // On today's tab: the session length sits there.
      expect(find.byKey(const Key('session_3')), findsOneWidget);
    });

    testWidgets('a finished day offers free practice', (tester) async {
      final s = await _Days(_doc()).open();
      _play(s);
      s.markBreathDone();
      await tester.pumpWidget(app(s));
      await settle(tester);
      expect(find.byKey(const Key('today_begin')), findsNothing);
      await tapKey(tester, 'today_free');
      expect(find.byKey(const Key('daily_plan')).hitTestable(), findsNothing);
      expect(find.byType(KoroHub).hitTestable(), findsOneWidget);
    });
  });

  // The card above closes as a row opens, so the row jumps up the page: its
  // name must still be on screen afterwards, even when the card is taller
  // than the phone. Reduced motion takes the path without animations.
  for (final still in [false, true]) {
    testWidgets('an opened row stays in view, reduced motion $still', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 47);
      tester.view.viewPadding = const FakeViewPadding(top: 47);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: still);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.runAsync(loadTourFonts);
      final s = await _Days(_doc(goal: 'voice')).open();
      await tester.pumpWidget(app(s));
      await settle(tester);
      void seen(String key, String when) {
        expect(tester.takeException(), isNull, reason: when);
        final title = tester.getRect(find.byKey(Key(key)));
        expect(title.top, greaterThanOrEqualTo(47), reason: when);
        expect(title.bottom, lessThan(560), reason: when);
      }

      for (final id in _ids(s).skip(1)) {
        await tapKey(tester, 'today_row_$id');
        await settle(tester);
        seen('today_title', id);
      }
      await tapKey(tester, 'today_row_${_ids(s).first}');
      await settle(tester);
      await tapKey(tester, 'today_defer');
      await settle(tester);
      seen('today_title', 'after a defer');

      await tapKey(tester, 'today_row_${_ids(s).last}');
      await settle(tester);
      _play(s);
      s
        ..markBreathDone()
        ..markVoiceDone();
      await settle(tester);
      expect(find.text('Bugünlük tamam'), findsNWidgets(2));
      seen('today_title', 'the day is done');
    });
  }

  for (final dark in [false, true]) {
    for (final scale in [1.0, 1.35, 2.0]) {
      testWidgets('every row opens at 320 pt, text $scale, dark $dark', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.runAsync(loadTourFonts);
        final s = await _Days({
          ..._doc(goal: 'voice'),
          'darkMode': dark,
        }).open();
        await tester.pumpWidget(app(s));
        await settle(tester);
        expect(tester.takeException(), isNull);
        for (final id in _ids(s).skip(1)) {
          await tapKey(tester, 'today_row_$id');
          expect(tester.takeException(), isNull, reason: id);
          final button = tester.getSize(find.byKey(const Key('today_begin')));
          expect(button.height, greaterThanOrEqualTo(48));
        }
        _play(s);
        s
          ..markBreathDone()
          ..markVoiceDone();
        await settle(tester);
        expect(tester.takeException(), isNull);
        await tapKey(tester, 'today_free');
        expect(tester.takeException(), isNull);
      });
    }
  }
}
