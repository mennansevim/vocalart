// The last three mock exams (SINAV-GECMIS-01): what is kept, and what the
// picture says of it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/lang.dart';
import 'package:resonia/trainer/app/scope.dart';
import 'package:resonia/trainer/audio/trainer_audio.dart';
import 'package:resonia/trainer/exam/exam_history.dart';
import 'package:resonia/trainer/exam/mock_exam_screen.dart';
import 'package:resonia/trainer/state/trainer_store.dart';

ExamRecord exam(int day, int overall, {int hour = 18}) => ExamRecord(
  at: DateTime(2026, 12, day, hour, 5),
  overall: overall,
  singleTone: 67,
  melody: overall,
  rhythm: 80,
);

void main() {
  tearDown(() => Lang.en = false);

  Future<TrainerStore> load(MemoryTrainerPersistence disk) async {
    final store = TrainerStore(disk);
    await store.load();
    return store;
  }

  List<int> kept(TrainerStore s) => [for (final r in s.examResults) r.overall];

  test(
    'the last three stay, through a restart, and go with the rest',
    () async {
      final disk = MemoryTrainerPersistence();
      final store = await load(disk);
      for (var i = 1; i <= 5; i++) {
        store.addExamResult(exam(i, 10 * i));
      }
      expect(kept(store), [30, 40, 50]);
      await store.flush();
      final again = await load(MemoryTrainerPersistence(disk.document));
      expect(kept(again), [30, 40, 50]);
      expect(again.examResults.last.at, DateTime(2026, 12, 5, 18, 5));
      await again.resetAll();
      expect(again.examResults, isEmpty);
    },
  );

  test('a bad row and another way of counting are dropped', () async {
    final good = exam(3, 55).toJson();
    final store = await load(
      MemoryTrainerPersistence({
        'version': 1,
        'examScoreModel': examScoreModelVersion,
        'examResults': [
          {...good, 'overall': 101},
          {...good, 'melody': null},
          {...good, 'at': 'dün'},
          'x',
          good,
        ],
      }),
    );
    expect(store.loadFailed, isFalse);
    expect(kept(store), [55]);
    final other = await load(
      MemoryTrainerPersistence({
        'version': 1,
        'examScoreModel': 'jury-0',
        'examResults': [good],
      }),
    );
    expect(other.examResults, isEmpty);
  });

  Future<void> show(
    WidgetTester tester,
    List<ExamRecord> records, {
    double scale = 1,
  }) async {
    tester.view
      ..physicalSize = const Size(320, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await load(
      MemoryTrainerPersistence({'onboardingDone': true, 'setupDone': true}),
    );
    records.forEach(store.addExamResult);
    await tester.pumpWidget(
      TrainerScope(
        store: store,
        audio: TrainerAudio.silent(),
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const MockExamScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  }

  Finder key(String k) => find.byKey(Key(k));
  String words(WidgetTester t, String k) => t.widget<Text>(key(k)).data!;

  testWidgets('nothing is drawn before the first exam', (tester) async {
    await show(tester, const []);
    expect(key('exam_progress'), findsNothing);
  });

  testWidgets('one exam has nothing to be compared with', (tester) async {
    await show(tester, [exam(1, 40)]);
    expect(words(tester, 'exam_progress_0'), '%40');
    expect(key('exam_progress_change'), findsNothing);
  });

  testWidgets('down is said as plainly as up', (tester) async {
    await show(tester, [exam(1, 40), exam(9, 72), exam(20, 61)]);
    expect(words(tester, 'exam_progress_change'), contains('11 puan azaldı'));
    expect(words(tester, 'exam_progress_melody'), '%72 → %61, 11 puan azaldı');
    expect(words(tester, 'exam_progress_rhythm'), '%80 → %80, aynı');
    expect(find.bySemanticsLabel('20 Ara: yüzde 61'), findsOneWidget);
  });

  testWidgets('two exams of one day are told apart by the hour', (
    tester,
  ) async {
    await show(tester, [exam(9, 40, hour: 9), exam(9, 100)]);
    expect(find.text('9 Ara\n09:05'), findsOneWidget);
    expect(find.text('9 Ara\n18:05'), findsOneWidget);
  });

  testWidgets('large text and English fit a small phone', (tester) async {
    Lang.en = true;
    await show(tester, [exam(1, 0), exam(9, 100), exam(20, 99)], scale: 2);
    expect(words(tester, 'exam_progress_change'), contains('down 1 point'));
  });
}
