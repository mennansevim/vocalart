// SERBEST-01/02: free practice is reachable with a programme, goes on with the
// lesson that was really left, and fits small phones and very large text.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/lang.dart';
import 'package:resonia/trainer/domain/curriculum.dart';
import 'package:resonia/trainer/domain/music.dart';
import 'package:resonia/trainer/domain/trainers.dart';
import 'package:resonia/trainer/learn/lesson_flow.dart';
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
    // Two taps from Today, a learner with a programme too.
    await tapKey(tester, 'tab_free');
    return store;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  String title(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('free_resume_title'))).data!;

  void finish(TrainerStore s, TrainerKind kind, {int? lessons}) {
    final nodes = trainerPaths[kind]!.nodes;
    for (final n in nodes.take(lessons ?? nodes.length)) {
      s.completeNode(n, 1);
    }
  }

  testWidgets('the second tap from Today starts the first lesson', (
    tester,
  ) async {
    await openFree(tester);
    // Nothing was begun, so nothing was left anywhere.
    expect(title(tester), 'Nota: Başlarken');
    expect(find.byKey(const Key('free_resume_start')), findsOneWidget);
    expect(find.text('Kaldığın yer'), findsNothing);
    await tapKey(tester, 'free_resume_start');
    expect(
      tester.widget<LessonFlow>(find.byType(LessonFlow)).node.id,
      trainerPaths[TrainerKind.pitch]!.nodes.first.id,
    );
    await close(tester);
  });

  testWidgets('it goes on with the topic that was practised last', (
    tester,
  ) async {
    final store = await openFree(tester, (s) {
      finish(s, TrainerKind.pitch, lessons: 2);
      finish(s, TrainerKind.interval, lessons: 3);
    });
    expect(title(tester), 'Aralıklar: Karışık tekrar');
    expect(find.text('Kaldığın yer'), findsOneWidget);
    expect(find.text('3/32'), findsOneWidget);
    await tapKey(tester, 'free_resume_start');
    expect(
      tester.widget<LessonFlow>(find.byType(LessonFlow)).node.id,
      store.nextNode(TrainerKind.interval)!.id,
    );
    await close(tester);
  });

  testWidgets('a topic only picked at the start is not called left', (
    tester,
  ) async {
    await openFree(tester, (s) => s.lastTrainer = TrainerKind.chord.id);
    expect(title(tester), 'Akorlar: Başlarken');
    expect(find.text('Kaldığın yer'), findsNothing);
    await close(tester);
  });

  testWidgets('a finished topic gives way to another, then to none', (
    tester,
  ) async {
    final store = await openFree(
      tester,
      (s) => finish(s, TrainerKind.interval),
    );
    expect(title(tester), 'Nota: Başlarken');
    expect(find.text('Yeni konu'), findsOneWidget);
    for (final k in TrainerKind.values) {
      finish(store, k);
    }
    await settle(tester);
    expect(find.byKey(const Key('free_resume')), findsNothing);
    await close(tester);
  });

  testWidgets('a Premium lesson says so and shows its lock', (tester) async {
    await openFree(tester, (s) {
      s.proGate = true;
      for (final n in trainerPaths[TrainerKind.interval]!.nodes) {
        if (s.isProLocked(n)) break;
        s.completeNode(n, 1);
      }
    });
    expect(find.text('Kaldığın yer, Premium'), findsOneWidget);
    await tapKey(tester, 'free_resume_start');
    expect(find.byKey(const Key('pro_lock')), findsOneWidget);
    await close(tester);
  });

  testWidgets('one section is open at a time, and rows say what they are', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openFree(tester, (s) => finish(s, TrainerKind.pitch, lessons: 3));
    expect(find.byKey(const Key('area_ear')), findsOneWidget);
    expect(
      find.bySemanticsLabel('Nota. 28 dersten 3 tanesi bitti'),
      findsOneWidget,
    );
    await tapKey(tester, 'cat_rhythm');
    expect(find.byKey(const Key('area_rhythm')), findsOneWidget);
    expect(find.byKey(const Key('area_ear')), findsNothing);
    expect(
      find.bySemanticsLabel('Ritim tekrarı. Dokunarak tekrar et. Taslak'),
      findsOneWidget,
    );
    // The same header closes it again.
    await tapKey(tester, 'cat_rhythm');
    expect(find.byKey(const Key('area_rhythm')), findsNothing);
    // The note under the sections is a node of its own, not the page's name.
    final note = find.semantics.byLabel(RegExp('^Deneysel ve taslak'));
    expect(note.evaluate().single.rect.height, lessThan(120));
    // Back from another tab it is as it was left.
    await tapKey(tester, 'tab_today');
    await tapKey(tester, 'tab_free');
    expect(find.byKey(const Key('area_ear')), findsNothing);
    semantics.dispose();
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
      await tapKey(tester, 'tab_free');
      expect(find.byKey(const Key('free_resume')), findsOneWidget);
      for (final area in ['ear', 'rhythm', 'voice', 'exam']) {
        if (area != 'ear') await tapKey(tester, 'cat_$area');
        expect(find.byKey(Key('area_$area')), findsOneWidget);
        expect(tester.takeException(), isNull, reason: area);
      }
      // The search sits in the header, back at the top of the page.
      await tester.drag(find.byType(ListView).last, const Offset(0, 4000));
      await settle(tester);
      await tapKey(tester, 'lib_all');
      expect(find.byKey(const Key('lib_search')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }
}
