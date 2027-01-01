// Conservatory mock exam: stations in jury order, 2/3/4-note stations closed
// until the user's piano recordings exist, and no mark anywhere.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/app/scope.dart';
import 'package:resonia/trainer/audio/trainer_audio.dart';
import 'package:resonia/trainer/exam/jury/jury_exam_screen.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';
import 'package:resonia/trainer/exam/mock_exam.dart';
import 'package:resonia/trainer/exam/mock_exam_screen.dart';

import 'package:resonia/trainer/ui/kit.dart';
import 'package:resonia/trainer/ui/mascot_catalog.dart';
import 'package:resonia/trainer/ui/motion.dart';

import 'trainer_app_test.dart' show app, memoryStore, settle, tapKey;

void main() {
  group('sitting', () {
    test('jury order; chord stations await recordings', () {
      expect(ExamStation.values.map((s) => s.name), [
        'singleTone',
        'twoVoices',
        'threeVoices',
        'fourVoices',
        'melody',
        'rhythm',
        'piece',
      ]);
      final sitting = MockExamSitting();
      expect(sitting.open, [
        ExamStation.singleTone,
        ExamStation.melody,
        ExamStation.rhythm,
        ExamStation.piece,
      ]);
      expect(sitting.next, ExamStation.singleTone);
    });

    test('a closed station can be neither done nor skipped', () {
      final sitting = MockExamSitting()
        ..markDone(ExamStation.threeVoices)
        ..skip(ExamStation.fourVoices);
      expect(
        sitting.stateOf(ExamStation.threeVoices),
        ExamStationState.pending,
      );
      expect(sitting.stateOf(ExamStation.fourVoices), ExamStationState.pending);
      expect(sitting.doneCount, 0);
    });

    test('what the jury heard stands for the stations', () {
      expect(stationsOf(const {}), isEmpty);
      expect(stationsOf(JurySection.values.toSet()), {
        ExamStation.singleTone,
        ExamStation.melody,
        ExamStation.rhythm,
        ExamStation.piece,
      });
      expect(stationsOf({JurySection.range, JurySection.greeting}), isEmpty);
    });

    test('skip moves on; done is not undone by a later skip', () {
      final sitting = MockExamSitting()..skip(ExamStation.singleTone);
      expect(sitting.next, ExamStation.melody);
      sitting
        ..markDone(ExamStation.melody)
        ..skip(ExamStation.melody);
      expect(sitting.stateOf(ExamStation.melody), ExamStationState.done);
      expect(sitting.doneCount, 1);
    });
  });

  testWidgets('a sitting in front of the jury moves the counter', (
    tester,
  ) async {
    final store = memoryStore({'onboardingDone': true, 'setupDone': true});
    await store.load();
    await tester.pumpWidget(
      TrainerScope(
        store: store,
        audio: TrainerAudio.silent(),
        liveAudio: true,
        child: const MaterialApp(home: MockExamScreen()),
      ),
    );
    await settle(tester);
    expect(find.text('0 / 4'), findsOneWidget);
    await tapKey(tester, 'exam_jury');
    tester.widget<JuryExamScreen>(find.byType(JuryExamScreen)).onFinished!({
      JurySection.melody,
      JurySection.piece,
      JurySection.range,
    });
    Navigator.of(tester.element(find.byType(JuryExamScreen))).pop();
    await settle(tester);
    expect(find.text('2 / 4'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('going in is the main button until no station is left', (
    tester,
  ) async {
    final store = memoryStore({'onboardingDone': true, 'setupDone': true});
    await store.load();
    await tester.pumpWidget(
      TrainerScope(
        store: store,
        audio: TrainerAudio.silent(),
        liveAudio: false,
        child: const MaterialApp(home: MockExamScreen()),
      ),
    );
    await settle(tester);
    Widget at(String key) => tester.widget(find.byKey(Key(key)));
    expect(at('exam_jury'), isA<BigButton>());
    expect(at('exam_finish'), isA<TextLink>());
    // Nothing is done yet, so no trophy.
    expect(mascotCatalog[MascotState.examStart]!.still, isNot(MascotPose.kupa));
    for (final s in ['singleTone', 'melody', 'rhythm', 'piece']) {
      await tapKey(tester, 'exam_skip_$s');
    }
    expect(at('exam_finish'), isA<BigButton>());
    expect(at('exam_jury'), isA<TextLink>());
    await tapKey(tester, 'exam_finish');
    expect(find.text('0 / 4 istasyon yapıldı'), findsOneWidget);
  });

  testWidgets('library card opens the exam; piece station counts as done', (
    tester,
  ) async {
    final store = memoryStore({'onboardingDone': true, 'setupDone': true});
    await store.load();
    await tester.pumpWidget(app(store));
    await settle(tester);
    await tapKey(tester, 'tab_free');
    await tapKey(tester, 'cat_exam');
    await tapKey(tester, 'lib_mock_exam');
    // The list builds lazily; the model test pins all three closed stations.
    expect(find.text('Kayıt bekleniyor'), findsWidgets);
    expect(find.text('Sıradaki'), findsOneWidget);

    // Closed chord station does not open anything.
    await tapKey(tester, 'exam_twoVoices');
    expect(find.byKey(const Key('exam_finish')), findsOneWidget);

    await tapKey(tester, 'exam_piece');
    await tapKey(tester, 'piece_action');
    await tapKey(tester, 'piece_action');
    await tapKey(tester, 'piece_check_0');
    await tapKey(tester, 'piece_action');
    expect(find.text('Yapıldı'), findsOneWidget);

    await tapKey(tester, 'exam_finish');
    expect(find.byKey(const Key('exam_summary')), findsOneWidget);
    expect(find.text('1 / 4 istasyon yapıldı'), findsOneWidget);
  });
}
