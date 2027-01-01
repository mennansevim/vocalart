import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/domain/exam_plan.dart';
import 'package:resonia/trainer/domain/progress_insight.dart';
import 'package:resonia/trainer/domain/trainers.dart';
import 'package:resonia/trainer/exam/mock_exam_screen.dart';
import 'package:resonia/trainer/home/home_shell.dart';
import 'package:resonia/trainer/state/trainer_store.dart';

import 'trainer_app_test.dart' show app, memoryStore, settle, tapKey;

final _none = ProgressInsight.from(const []);
final _weakInterval = ProgressInsight.from([
  (kind: TrainerKind.pitch, correct: 18, answers: 20),
  (kind: TrainerKind.interval, correct: 8, answers: 20),
]);

/// Scrolls [target] into view and a little further, clear of the bottom
/// bar or button that sits over the end of the list.
Future<void> reveal(WidgetTester tester, Finder target) async {
  final list = find.byType(Scrollable).first;
  await tester.scrollUntilVisible(target, 200, scrollable: list);
  // Mid-screen, clear of the bottom bar or button over the list's end.
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.4);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('exam plan', () {
    test('days to the exam count whole days; a past exam has none', () {
      final now = DateTime(2026, 12, 5, 22, 30);
      expect(daysToExam(DateTime(2026, 12, 5), now), 0);
      expect(daysToExam(DateTime(2026, 12, 12), now), 7);
      expect(daysToExam(DateTime(2026, 12, 4), now), isNull);
      expect(daysToExam(null, now), isNull);
    });

    test('the week starts on Monday', () {
      expect(weekKeyOf(DateTime(2026, 10, 29)), '2026-10-26');
      expect(weekKeyOf(DateTime(2026, 10, 26)), '2026-10-26');
      expect(weekKeyOf(DateTime(2026, 11, 1, 23)), '2026-10-26');
      expect(weekKeyOf(DateTime(2026, 11, 2)), '2026-11-02');
    });

    test('date and area are optional, stored and cleared', () {
      final a = <String, Object?>{};
      writeExamPlan(a, date: DateTime(2027, 6, 20), focus: ExamFocus.rhythm);
      expect(examDateFrom(a), DateTime(2027, 6, 20));
      expect(examFocusFrom(a), ExamFocus.rhythm);
      writeExamPlan(a);
      expect(examDateFrom(a), isNull);
      expect(examFocusFrom(a), isNull);
      expect(examFocusFrom({examFocusKey: 'nope'}), isNull);
      expect(examDateFrom({examDateKey: 'x'}), isNull);
    });

    test('focus order: exam week, chosen area, weakest skill, start', () {
      expect(
        pickWeeklyExamFocus(
          chosen: ExamFocus.rhythm,
          daysLeft: 3,
          insight: _none,
        ),
        (
          focus: ExamFocus.mock,
          reason: ExamFocusReason.examWeek,
          trainer: null,
        ),
      );
      expect(
        pickWeeklyExamFocus(
          chosen: ExamFocus.rhythm,
          daysLeft: 3,
          insight: _none,
          mockExamOpen: false,
        ).focus,
        ExamFocus.rhythm,
        reason: 'a locked mock exam is never pushed',
      );
      expect(
        pickWeeklyExamFocus(
          chosen: ExamFocus.rhythm,
          daysLeft: 30,
          insight: _weakInterval,
        ),
        (
          focus: ExamFocus.rhythm,
          reason: ExamFocusReason.chosen,
          trainer: null,
        ),
      );
      expect(
        pickWeeklyExamFocus(
          chosen: null,
          daysLeft: null,
          insight: _weakInterval,
        ),
        (
          focus: ExamFocus.ear,
          reason: ExamFocusReason.weakest,
          trainer: TrainerKind.interval,
        ),
      );
      expect(
        pickWeeklyExamFocus(
          chosen: ExamFocus.ear,
          daysLeft: null,
          insight: _weakInterval,
        ).trainer,
        TrainerKind.interval,
      );
      expect(
        pickWeeklyExamFocus(chosen: null, daysLeft: null, insight: _none),
        (focus: ExamFocus.melody, reason: ExamFocusReason.start, trainer: null),
      );
    });

    test('the focus holds for the week, then is picked again', () {
      final a = <String, Object?>{};
      final mon = DateTime(2026, 10, 26, 9);
      expect(
        weeklyExamFocus(a, now: mon, insight: _none).focus,
        ExamFocus.melody,
      );
      // New evidence mid-week does not flip it.
      expect(
        weeklyExamFocus(
          a,
          now: mon.add(const Duration(days: 3)),
          insight: _weakInterval,
        ).focus,
        ExamFocus.melody,
      );
      // Next week it does.
      expect(
        weeklyExamFocus(
          a,
          now: mon.add(const Duration(days: 7)),
          insight: _weakInterval,
        ).focus,
        ExamFocus.ear,
      );
      // A changed plan picks again at once.
      writeExamPlan(a, focus: ExamFocus.piece);
      expect(
        weeklyExamFocus(
          a,
          now: mon.add(const Duration(days: 8)),
          insight: _none,
        ).focus,
        ExamFocus.piece,
      );
    });
  });

  group('Today card', () {
    Future<TrainerStore> pumpToday(
      WidgetTester tester,
      Map<String, Object?> answers, {
      double textScale = 1,
    }) async {
      final store = memoryStore({
        'onboardingDone': true,
        'setupDone': true,
        'dailyMinutes': 10,
        'answers': answers,
      });
      await store.load();
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(app(store));
      await settle(tester);
      return store;
    }

    /// The exam section of free practice, where the exam's date is set.
    Future<void> openExamArea(WidgetTester tester) async {
      await tapKey(tester, 'tab_free');
      await tapKey(tester, 'cat_exam');
    }

    for (final goal in ['ear', 'exam']) {
      testWidgets('the mock exam stands first on Today (goal=$goal)', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final semantics = tester.ensureSemantics();
        await pumpToday(tester, {'goal': goal});
        final exam = find.byKey(const Key('exam_today'));
        final card = tester.getRect(exam);
        expect(
          card.top,
          greaterThan(
            tester.getRect(find.byKey(const Key('today_greeting'))).bottom,
          ),
        );
        // Above the day's own steps, whose button still shows as well.
        final begin = find.byKey(const Key('today_begin'));
        expect(card.bottom, lessThan(tester.getRect(begin).top));
        expect(begin.hitTestable(), findsOneWidget);
        expect(find.byKey(const Key('exam_focus_card')), findsNothing);
        // One control, read with its name and line.
        expect(
          tester.getSemantics(exam),
          isSemantics(
            label: 'Konservatuvar denemesi\nJüri önünde, yaklaşık 5 dakika',
            isButton: true,
            hasTapAction: true,
          ),
        );
        semantics.dispose();

        // One tap anywhere on it, without scrolling.
        await tester.tapAt(card.centerLeft + const Offset(30, 0));
        await settle(tester);
        expect(find.byType(MockExamScreen), findsOneWidget);
      });
    }

    testWidgets('a date kept from an earlier exam goal is not counted down', (
      tester,
    ) async {
      await pumpToday(tester, {'goal': 'ear', examDateKey: '2026-11-28'});
      expect(find.byKey(const Key('exam_today')), findsOneWidget);
      expect(find.text('Sınava 30 gün'), findsNothing);
    });

    testWidgets('exam goal with no plan or data: the mock exam, no focus', (
      tester,
    ) async {
      await pumpToday(tester, {'goal': 'exam'});
      // No card that says it does not know yet (usability review
      // 2026-12-06), and nothing on Today asks for the date.
      expect(find.byKey(const Key('exam_focus_card')), findsNothing);
      expect(find.byKey(const Key('exam_plan_edit')), findsNothing);
      expect(find.byKey(const Key('today_begin')), findsOneWidget);
      await openExamArea(tester);
      expect(find.text('Sınav tarihin'), findsOneWidget);
      expect(find.byKey(const Key('exam_days_left')), findsNothing);
      await tapKey(tester, 'exam_plan_edit');
      expect(find.byKey(const Key('exam_date_pick')), findsOneWidget);
    });

    testWidgets('with a date and an area', (tester) async {
      // The test clock is 29 Oct 2026.
      await pumpToday(tester, {
        'goal': 'exam',
        examDateKey: '2026-11-28',
        examFocusKey: 'rhythm',
      });
      expect(
        tester.widget<Text>(find.byKey(const Key('exam_today_line'))).data,
        'Sınava 30 gün',
      );
      await reveal(tester, find.byKey(const Key('exam_focus_title')));
      expect(
        tester.widget<Text>(find.byKey(const Key('exam_focus_title'))).data,
        'Ritim tekrarı',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('exam_focus_reason'))).data,
        'Seçtiğin alan.',
      );
    });

    testWidgets('exam week: the mock exam, and the area sheet changes it', (
      tester,
    ) async {
      final store = await pumpToday(tester, {
        'goal': 'exam',
        examDateKey: '2026-11-02',
      });
      // The mock exam stands on top; it is not offered twice.
      expect(find.byKey(const Key('exam_today')), findsOneWidget);
      expect(find.byKey(const Key('exam_focus_card')), findsNothing);
      await openExamArea(tester);
      await tapKey(tester, 'exam_plan_edit');
      await tester.tap(find.byKey(const Key('exam_date_clear')));
      await settle(tester);
      await tester.scrollUntilVisible(
        find.byKey(const Key('exam_focus_piece')),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const Key('exam_focus_piece'))),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('exam_focus_piece')));
      await settle(tester);
      expect(store.answers[examFocusKey], 'piece');
      await tester.scrollUntilVisible(
        find.byKey(const Key('exam_plan_done')),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const Key('exam_plan_done'))),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('exam_plan_done')));
      await settle(tester);
      expect(find.byKey(const Key('exam_days_left')), findsNothing);
      Navigator.of(
        tester.element(find.byKey(const Key('area_exam'))),
      ).popUntil((r) => r.isFirst);
      await settle(tester);
      await tapKey(tester, 'tab_today');
      await reveal(tester, find.byKey(const Key('exam_focus_title')));
      expect(
        tester.widget<Text>(find.byKey(const Key('exam_focus_title'))).data,
        'Eser seslendirme',
      );
    });

    testWidgets('large text keeps the card readable', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpToday(tester, {'goal': 'exam'}, textScale: 2);
      // Two words, two lines: neither is broken.
      final title = find.byKey(const Key('exam_title'));
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: title, matching: find.byType(RichText)),
      );
      expect(
        paragraph.getMinIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(paragraph.size.width + 0.01),
      );
      expect(find.byKey(const Key('exam_today')).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a finished mock exam offers practice with aids', (tester) async {
    final store = memoryStore({'onboardingDone': true, 'setupDone': true});
    await store.load();
    await tester.pumpWidget(app(store));
    await settle(tester);
    Navigator.of(
      tester.element(find.byType(HomeShell)),
    ).push(MaterialPageRoute<void>(builder: (_) => const MockExamScreen()));
    await settle(tester);
    expect(find.byKey(const Key('exam_after')), findsNothing);
    await tester.tap(find.byKey(const Key('exam_finish')));
    await settle(tester);
    await reveal(tester, find.byKey(const Key('exam_after_ear')));
    expect(find.byKey(const Key('exam_after_drill')), findsOneWidget);
    expect(find.byKey(const Key('exam_after_rhythm')), findsOneWidget);
    await tester.tap(find.byKey(const Key('exam_after_drill')));
    await settle(tester);
    expect(find.text('Bu çalışma yalnız cihazda açılır.'), findsOneWidget);
  });
}
