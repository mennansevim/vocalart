// SERBEST-02: a topic's page: its stages open in place, the next lesson is
// the open card, and every lesson says what it is and whether it can be
// played.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/lang.dart';
import 'package:resonia/trainer/domain/curriculum.dart';
import 'package:resonia/trainer/domain/trainers.dart';
import 'package:resonia/trainer/learn/lesson_flow.dart';
import 'package:resonia/trainer/learn/skill_screen.dart';
import 'package:resonia/trainer/practice/practice_setup.dart';
import 'package:resonia/trainer/state/trainer_store.dart';
import 'package:resonia/trainer/stats/stats_tab.dart';

import '../support/tour_fonts.dart';
import 'trainer_app_test.dart' show app, memoryStore, settle, tapKey;

void main() {
  setUpAll(loadTourFonts);
  tearDown(() => Lang.en = false);

  final pitch = trainerPaths[TrainerKind.pitch]!;

  Future<TrainerStore> open(
    WidgetTester tester, {
    TrainerKind kind = TrainerKind.pitch,
    int lessons = 0,
    Map<String, Object?> doc = const {},
  }) async {
    final store = memoryStore({
      'onboardingDone': true,
      'setupDone': true,
      ...doc,
    });
    await store.load();
    for (final n in trainerPaths[kind]!.nodes.take(lessons)) {
      store.completeNode(n, 1);
    }
    await tester.pumpWidget(app(store));
    await settle(tester);
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(
          MaterialPageRoute<void>(builder: (_) => SkillScreen(trainer: kind)),
        );
    await settle(tester);
    return store;
  }

  Finder lesson(int i) => find.byKey(ValueKey(pitch.nodes[i].id));

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  test('a stage is named by what it adds, in Turkish and English', () {
    expect(nameList(['Do']), 'Do');
    expect(nameList(['Do', 'Mi', 'Sol']), 'Do, Mi ve Sol');
    expect(pitch.nodes[1].name, 'Yeni: Do');
    expect(pitch.nodes[1].learnedName, 'Do');
    expect(pitch.nodes[3].name, 'Karışık tekrar');
    expect(pitch.nodes[3].subtitle, 'Do ve Mi yan yana; hangisi, onu bul.');
    Lang.en = true;
    expect(nameList(['C', 'E', 'G']), 'C, E and G');
  });

  testWidgets('the stage in hand is open at the next lesson', (tester) async {
    final store = await open(tester, lessons: 3);
    expect(find.text('Do, Mi ve Sol'), findsOneWidget);
    expect(find.text('Basamak 1, 3/7 bitti'), findsOneWidget);
    expect(find.text('Basamak 2, 0/7 bitti'), findsOneWidget);
    // Only the open stage lists its lessons.
    expect(lesson(0), findsOneWidget);
    expect(lesson(7), findsNothing);
    expect(find.text('Do ve Mi yan yana; hangisi, onu bul.'), findsOneWidget);
    await tapKey(tester, 'skill_next');
    expect(
      tester.widget<LessonFlow>(find.byType(LessonFlow)).node.id,
      store.nextNode(TrainerKind.pitch)!.id,
    );
    await close(tester);
  });

  testWidgets('a done lesson opens in place, a closed one does not', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester, lessons: 3);
    expect(
      find.bySemanticsLabel('1. Yeni: Do, tamamlandı, 3/3 yıldız'),
      findsOneWidget,
    );
    await tester.tap(lesson(1));
    await settle(tester);
    expect(find.byKey(const Key('skill_begin')), findsOneWidget);
    expect(find.text('Yeniden çalış'), findsOneWidget);
    // The next lesson waits as a row meanwhile.
    expect(find.byKey(const Key('skill_next')), findsNothing);
    expect(
      find.bySemanticsLabel('3. Karışık tekrar, sıradaki ders'),
      findsOneWidget,
    );
    await tester.tap(lesson(4));
    await settle(tester);
    expect(
      find.descendant(
        of: lesson(1),
        matching: find.byKey(const Key('skill_begin')),
      ),
      findsOneWidget,
    );
    await tapKey(tester, 'skill_begin');
    expect(
      tester.widget<LessonFlow>(find.byType(LessonFlow)).node.id,
      pitch.nodes[1].id,
    );
    semantics.dispose();
    await close(tester);
  });

  testWidgets('a checkpoint can be tried early and says what it does', (
    tester,
  ) async {
    await open(tester, lessons: 1);
    await tester.ensureVisible(lesson(6));
    await tester.pump();
    await tester.tap(lesson(6));
    await settle(tester);
    expect(
      find.textContaining('geçersen önceki dersler de tamamlanır'),
      findsOneWidget,
    );
    await tapKey(tester, 'skill_begin');
    expect(
      tester.widget<LessonFlow>(find.byType(LessonFlow)).node.id,
      pitch.nodes[6].id,
    );
    await close(tester);
  });

  testWidgets('past the checkpoint the next stage opens by itself', (
    tester,
  ) async {
    final store = await open(tester, lessons: 6);
    // The learner's own pick holds only until the next lesson changes.
    await tapKey(tester, 'skill_stage_1');
    expect(lesson(6), findsNothing);
    store.completeNode(pitch.nodes[6], 1);
    await settle(tester);
    expect(find.text('Basamak 1, 7/7 bitti'), findsOneWidget);
    expect(lesson(6), findsNothing);
    expect(
      find.descendant(
        of: lesson(7),
        matching: find.byKey(const Key('skill_next')),
      ),
      findsOneWidget,
    );
    await close(tester);
  });

  testWidgets('a finished topic says so and keeps its two ways on', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester, lessons: pitch.lessonCount);
    expect(find.byKey(const Key('skill_all_done')), findsOneWidget);
    // A node of its own, not the name of the whole page.
    final note = find.semantics.byLabel(RegExp('^Bütün dersleri bitirdin'));
    expect(note.evaluate().single.rect.height, lessThan(120));
    semantics.dispose();
    expect(find.byKey(const Key('skill_next')), findsNothing);
    await tapKey(tester, 'skill_stats');
    expect(find.byType(TrainerStatsScreen), findsOneWidget);
    Navigator.of(tester.element(find.byType(TrainerStatsScreen))).pop();
    await settle(tester);
    await tapKey(tester, 'skill_free');
    expect(find.byType(PracticeSetupScreen), findsOneWidget);
    await close(tester);
  });

  for (final (name, size, scale, dark, lang) in const [
    ('320 px', Size(320, 568), 1.0, false, 'tr'),
    ('320 px, 2x text, dark', Size(320, 640), 2.0, true, 'tr'),
    ('landscape, English', Size(844, 390), 1.0, false, 'en'),
  ]) {
    testWidgets('every stage of every topic fits: $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final kind in TrainerKind.values) {
        await open(
          tester,
          kind: kind,
          lessons: 8,
          doc: {'language': lang, 'darkMode': dark},
        );
        expect(tester.takeException(), isNull, reason: kind.id);
        final path = trainerPaths[kind]!;
        for (var s = 1; s <= path.stageOf(path.nodes.last.id); s++) {
          if (s != 2) await tapKey(tester, 'skill_stage_$s');
          expect(tester.takeException(), isNull, reason: '${kind.id} $s');
        }
        await close(tester);
      }
    });
  }
}
