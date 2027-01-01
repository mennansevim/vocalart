import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/application/result_history.dart';
import 'package:resonia/domain/audio/audio_capture.dart';
import 'package:resonia/domain/lang.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';
import 'package:resonia/trainer/app/scope.dart';
import 'package:resonia/trainer/audio/trainer_audio.dart';
import 'package:resonia/trainer/exam/exam_history.dart';
import 'package:resonia/trainer/exam/exam_share.dart';
import 'package:resonia/trainer/exam/jury/jury_exam_screen.dart';
import 'package:resonia/trainer/exam/jury/jury_lines.dart';
import 'package:resonia/trainer/exam/jury/jury_marks.dart';
import 'package:resonia/trainer/exam/jury/jury_measure.dart';
import 'package:resonia/trainer/exam/jury/jury_range_climb.dart';
import 'package:resonia/trainer/exam/jury/jury_result_chart.dart';
import 'package:resonia/trainer/exam/jury/jury_room.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';
import 'package:resonia/trainer/exam/mock_exam_screen.dart';
import 'package:resonia/trainer/koro/clap_rhythm.dart';
import 'package:resonia/trainer/koro/range_visuals.dart';
import 'package:resonia/trainer/state/trainer_store.dart';
import 'package:resonia/trainer/ui/kit.dart';
import 'package:resonia/trainer/ui/mascot_catalog.dart';

import '../../support/tour_fonts.dart';
import 'jury_fakes.dart';

void main() {
  tearDown(() {
    Lang.en = false;
    TC.use(TrainerBrightness.light);
  });

  late FakeEar ear;
  late FakePiano piano;
  late TrainerStore store;
  late MemoryTrainerPersistence disk;
  late InMemoryResultHistory history;

  Future<void> show(
    WidgetTester tester, {
    Widget? home,
    Size size = const Size(390, 844),
    double scale = 1,
    bool reader = false,
    ValueChanged<Set<JurySection>>? onFinished,
    JuryReader? measure,
    JuryHeard? hears,
  }) async {
    await loadTourFonts();
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    ear = FakeEar([])..hears = hears;
    piano = FakePiano([]);
    disk = MemoryTrainerPersistence({
      'package': TrainerStore.noPackage,
      'onboardingDone': true,
      'setupDone': true,
    });
    store = TrainerStore(disk, clock: () => DateTime(2026, 12, 25, 9));
    await store.load();
    history = InMemoryResultHistory();
    await tester.pumpWidget(
      TrainerScope(
        store: store,
        history: history,
        audio: TrainerAudio.silent(),
        liveAudio: false,
        child: MaterialApp(
          theme: trainerTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(accessibleNavigation: reader),
            child: child!,
          ),
          home:
              home ??
              JuryExamScreen(
                key: UniqueKey(),
                onFinished: onFinished,
                ear: () => ear,
                piano: piano,
                random: Random(4),
                measure: measure ?? readJuryAnswerApart,
              ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  }

  Finder key(String k) => find.byKey(Key(k));
  String words(String k) => (key(k).evaluate().single.widget as Text).data!;

  /// Presses [k] without a finger; false when it is not there.
  bool press(WidgetTester tester, String k) {
    if (key(k).evaluate().isEmpty) return false;
    final button = tester.widget(key(k));
    button is BigButton
        ? button.onPressed!()
        : tester
              .widget<TextButton>(
                find.descendant(
                  of: key(k),
                  matching: find.byType(TextButton),
                  matchRoot: true,
                ),
              )
              .onPressed!();
    return true;
  }

  Future<void> tap(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.tap(key(k));
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Pumps until [found]; every frame on the way must be sound.
  Future<void> until(
    WidgetTester tester,
    bool Function() found, {
    String? reason,
  }) async {
    for (var i = 0; i < 600 && !found(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: reason);
    }
    expect(found(), isTrue, reason: reason);
  }

  /// Past the door. The controller's own clock does not run in these tests,
  /// so the microphone hears nobody.
  Future<void> goIn(WidgetTester tester) async {
    expect(key('jury_enter'), findsNothing);
    await tap(tester, 'jury_mic_test');
    await until(tester, () => key('jury_enter_anyway').evaluate().isNotEmpty);
    expect(ear.isOpen, isFalse);
    await tap(tester, 'jury_enter_anyway');
  }

  /// Goes through the room to the summary, looking at each page.
  Future<void> sitThrough(
    WidgetTester tester, {
    void Function()? onTurn,
    String? reason,
  }) async {
    await goIn(tester);
    for (var i = 0; i < 200; i++) {
      await until(
        tester,
        () => [
          'jury_done',
          'jury_skip',
          'jury_summary',
        ].any((k) => key(k).evaluate().isNotEmpty),
        reason: reason,
      );
      if (key('jury_summary').evaluate().isNotEmpty) return;
      // Past the short moment in which a tap does nothing.
      await tester.pump(const Duration(milliseconds: 300));
      if (key('jury_done').evaluate().isNotEmpty) {
        onTurn?.call();
        await tap(tester, 'jury_done');
      } else if (key('jury_skip').evaluate().isNotEmpty) {
        await tap(tester, 'jury_skip');
      }
      expect(tester.takeException(), isNull, reason: reason);
    }
    fail('no summary');
  }

  testWidgets('only what was asked is kept when nothing could be measured', (
    tester,
  ) async {
    await show(tester);
    expect(key('jury_draft_label'), findsOneWidget);
    expect(key('jury_chords_wait'), findsOneWidget);
    store.save();
    await tester.pump();
    final before = {...disk.document!};
    expect(store.examAsked, isEmpty, reason: 'nothing is used up at the door');
    var open = 0;
    await sitThrough(
      tester,
      onTurn: () {
        final says = find.text('Mikrofon açık').evaluate().isNotEmpty;
        expect(find.text('Mikrofon kapalı'), findsNothing);
        expect(says, ear.isOpen);
        if (says) open++;
        expect(key('jury_draft_label'), findsOneWidget);
      },
    );
    // Two of them for the vocal range: "that is my limit", up and down.
    expect(open, 14);
    expect(ear.isOpen, isFalse);
    expect(find.text('Sınavın bitti'), findsOneWidget);
    expect(key('jury_percent_note'), findsNothing);
    expect(
      find.text('Piyano kayıtları bekleniyor, değerlendirilmedi.'),
      findsOneWidget,
    );
    expect(key('jury_hard_chords'), findsNothing);
    expect(
      tester.getSemantics(key('jury_hard_melody')),
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );

    expect(key('jury_practise_melody'), findsNothing);
    expect(tester.widget(key('jury_close')), isA<BigButton>());
    // What was hard becomes the main button; the first in exam order leads.
    await tap(tester, 'jury_hard_rhythm');
    expect(tester.widget(key('jury_practise_rhythm')), isA<BigButton>());
    expect(tester.widget(key('jury_close')), isA<TextLink>());
    await tap(tester, 'jury_hard_melody');
    expect(tester.widget(key('jury_practise_melody')), isA<BigButton>());
    expect(tester.widget(key('jury_practise_rhythm')), isA<SoftButton>());
    await tap(tester, 'jury_hard_melody');
    await tap(tester, 'jury_hard_rhythm');
    expect(key('jury_practise_melody'), findsNothing);
    expect(tester.widget(key('jury_close')), isA<BigButton>());

    final asked = [
      for (final id in store.examAsked)
        if (!id.startsWith('exam-note-')) id,
    ];
    expect(store.examAsked, hasLength(9));
    expect(asked, hasLength(6));
    expect(disk.document!['examAsked'], store.examAsked);
    before['examAsked'] = store.examAsked;
    expect(jsonEncode(disk.document), jsonEncode(before));
    expect(await history.load(), isEmpty);

    final stopping = piano.stopping = Completer<void>();
    await tap(tester, 'jury_over');
    expect(key('jury_mic_test'), findsNothing);
    expect(key('jury_over'), findsNothing);
    expect(find.text('Ses kaynakları kapatılıyor…'), findsOneWidget);
    stopping.complete();
    piano.stopping = null;
    await until(tester, () => key('jury_mic_test').evaluate().isNotEmpty);
    await tester.pumpWidget(const SizedBox());
    expect(ear.disposed, isTrue);
  });

  testWidgets('silence reads as asked, and is reported as such', (
    tester,
  ) async {
    final reports = <Set<JurySection>>[];
    await show(tester, onFinished: reports.add);
    await sitThrough(tester);
    expect(
      find.text('Mikrofondan ses alınmadı, bu bölüm değerlendirilmedi.'),
      findsNWidgets(5),
    );
    expect(find.textContaining('%'), findsNothing);
    expect(reports, [isEmpty]);
    // Ticking something afterwards does not report again.
    await tap(tester, 'jury_hard_melody');
    expect(reports, hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  const mic = MeasurementSource.microphone;
  final heard = JuryHeard(Int16List(4), 48000, mic);

  /// Every slip there is, and a piece.
  Future<JuryReading> slips(JuryTask task, JuryHeard _) async =>
      switch (task.turn) {
        JuryTurn.singNote => JuryMark(
          source: mic,
          right: 1,
          expected: 1,
          asked: [for (final n in task.notes) n.toDouble()],
          given: [for (final n in task.notes) n.toDouble()],
          tallies: const [JuryTally(JuryHit.right, asked: 0, given: 0, off: 8)],
          startedAt: 1.2,
        ),
        JuryTurn.singMelody => JuryMark(
          source: mic,
          right: switch (task.notes.length) {
            4 => 1,
            6 => 3,
            _ => 4,
          },
          expected: task.notes.length,
          wrong: 1,
          octave: 1,
          missed: task.notes.length == 8 ? 2 : 1,
          asked: [for (final n in task.notes) n.toDouble()],
          given: [for (final n in task.notes) n - 1.7],
          tallies: [
            const JuryTally(JuryHit.right, asked: 0, given: 0, off: -4),
            const JuryTally(JuryHit.wrong, asked: 1, given: 1, off: -170),
            const JuryTally(JuryHit.octave, asked: 2, given: 2, off: -1200),
            const JuryTally(JuryHit.missed, asked: 3),
            for (var i = 4; i < task.notes.length; i++)
              i == 7
                  ? JuryTally(JuryHit.missed, asked: i)
                  : JuryTally(JuryHit.right, asked: i, given: i - 1, off: 30),
          ],
        ),
        JuryTurn.clap => JuryMark(
          source: mic,
          right: task.onsetsMs.length,
          expected: task.onsetsMs.length,
          extra: task.onsetsMs.length,
          asked: [for (final t in task.onsetsMs) t.toDouble()],
          given: [
            for (final t in task.onsetsMs) ...[t.toDouble(), t + 90.0],
          ],
          tallies: [
            for (var i = 0; i < task.onsetsMs.length; i++) ...[
              JuryTally(JuryHit.right, asked: i, given: 2 * i, off: 0),
              JuryTally(JuryHit.extra, given: 2 * i + 1),
            ],
          ],
        ),
        JuryTurn.singPiece => const PieceReading(
          source: mic,
          seconds: 41.2,
          longestPhrase: 7.42,
          pauses: [.4, 1.3, .6],
          low: 60,
          high: 67,
        ),
        _ => JuryMark(
          source: mic,
          right: 1,
          expected: 1,
          given: [for (final n in task.notes) n.toDouble()],
        ),
      };

  testWidgets('the summary says how much was right and what was not', (
    tester,
  ) async {
    await show(tester, measure: slips, hears: heard);
    await sitThrough(tester);
    await tester.pump(const Duration(milliseconds: 100));
    // (100 + 44.4 + 50) / 3 = 64.8
    expect(words('jury_summary'), '%65');
    expect(tester.getSemantics(key('jury_summary')).label, 'Başarı yüzde 65');
    for (final words in ['3/3 ses', '8/18 nota', '41 saniye']) {
      expect(find.text(words), findsOneWidget, reason: words);
    }
    // The picture says the same as the cards.
    for (final (part, percent) in [
      ('singleTone', '%100'),
      ('melody', '%44'),
      ('rhythm', '%50'),
    ]) {
      expect(words('jury_bar_$part'), percent);
      expect(words('jury_percent_$part'), percent);
    }
    for (final said in [
      'Tek ses: yüzde 100',
      'Ezgi: yüzde 44',
      'Ritim: yüzde 50',
      RegExp('^Ses genişliği: .* ile .* arası, [12] yarım ses'),
    ]) {
      expect(find.bySemanticsLabel(said), findsOneWidget, reason: '$said');
    }
    expect(words('jury_chart_piece'), '41 sn, duraksız en uzun 7,4 sn');
    expect(find.byType(MascotView), findsNothing);
    for (final words in [
      'En güçlü bölümün tek ses (%100). Önce ezgi üzerinde çalış (%44).',
      'aşağıdaki oktavdan geldi; adı doğru, yeri değil.',
      'Duraksız en uzun söyleyişin 7,4 saniye; 3 durak var',
      'en az Do4–Sol4 arasını',
      'Eserinin notaları bilinmediği için yanlış nota söylenmez',
      'gerçek seslerle ve bir eğitimciyle henüz denetlenmedi',
    ]) {
      expect(find.textContaining(words), findsWidgets, reason: words);
    }
    expect(find.text('Deneme ölçümü'), findsOneWidget);
    expect(key('jury_percent_piece'), findsNothing);
    expect(key('jury_percent_range'), findsNothing);
    // Each tap on "that is my limit" ends one way: two notes were sung.
    expect(words('jury_range_width'), matches(RegExp(r'^[12] yarım ses$')));
    expect(find.byType(KeyboardMap), findsOneWidget);
    expect(key('jury_percent_note'), findsOneWidget);
    expect(key('jury_conduct'), findsOneWidget);
    // The drawings are read out in words.
    expect(
      find.bySemanticsLabel(RegExp('duyulmadı; .* doğru, [+]30 sent')),
      findsNWidgets(2),
    );
    expect(
      find.bySemanticsLabel(RegExp('vuruş yerinde, [0-9]+ fazla')),
      findsNWidgets(3),
    );
    // The details unfold.
    for (final (label, inside) in [
      ('Ölçümün ayrıntısı', 'Güvenle ölçülen sesler'),
    ]) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(find.text(inside), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('one unread part leaves no overall percentage', (tester) async {
    await show(
      tester,
      hears: heard,
      measure: (task, h) async => task.turn == JuryTurn.singMelody
          ? const JuryMark.none(JuryMarkStatus.tooLong, mic)
          : slips(task, h),
    );
    await sitThrough(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Sınavın bitti'), findsOneWidget);
    expect(find.textContaining('üçü de ölçülmeli'), findsOneWidget);
    expect(key('jury_percent_melody'), findsNothing);
    // An outline, not an empty bar: that would read as nought.
    expect(words('jury_bar_melody'), 'ölçülmedi');
    expect(find.bySemanticsLabel('Ezgi: ölçülmedi'), findsOneWidget);
    expect(words('jury_bar_rhythm'), '%50');
    expect(find.text('Cevap ölçülemeyecek kadar uzundu.'), findsOneWidget);
    expect(key('jury_percent_rhythm'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('nothing right is nought, and nothing measured no picture', (
    tester,
  ) async {
    await show(
      tester,
      hears: heard,
      measure: (task, h) async => switch (task.turn) {
        JuryTurn.singMelody => JuryMark(
          source: mic,
          right: 0,
          expected: task.notes.length,
          missed: task.notes.length,
        ),
        // No note of the range is reached, and the piece is not heard.
        JuryTurn.singRange ||
        JuryTurn.singPiece => const JuryMark.none(JuryMarkStatus.unclear, mic),
        _ => await slips(task, h),
      },
    );
    await sitThrough(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(words('jury_bar_melody'), '%0');
    expect(find.bySemanticsLabel('Ezgi: yüzde 0'), findsOneWidget);
    expect(key('jury_chart_range'), findsNothing);
    expect(key('jury_chart_piece'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await show(tester);
    await sitThrough(tester);
    expect(find.byType(JuryResultStage), findsNothing);
    expect(find.text('Sınavın bitti'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the whole picture is seen without scrolling', (tester) async {
    await show(
      tester,
      size: const Size(402, 874),
      measure: slips,
      hears: heard,
    );
    await sitThrough(tester);
    await tester.pump(const Duration(seconds: 1));
    final last = tester.getRect(key('jury_chart_piece'));
    expect(last.bottom, lessThan(tester.getRect(key('jury_close')).top));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no percentage is shown while answers are being read', (
    tester,
  ) async {
    final gate = Completer<void>();
    await show(
      tester,
      hears: heard,
      measure: (task, h) async {
        await gate.future;
        return slips(task, h);
      },
    );
    await sitThrough(tester);
    expect(find.textContaining('Cevapların ölçülüyor'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.byType(JuryResultStage), findsNothing);
    gate.complete();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(words('jury_summary'), '%65');
    // Kept when the last answer has been read, not before, and once.
    expect(store.examResults.single.overall, 65);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an exam without a percentage shows no older change as its own', (
    tester,
  ) async {
    await show(tester);
    for (final overall in [40, 60]) {
      store.addExamResult(
        ExamRecord(
          at: DateTime(2026, 12, overall ~/ 10),
          overall: overall,
          singleTone: overall,
          melody: overall,
          rhythm: overall,
        ),
      );
    }
    await sitThrough(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(store.examResults, hasLength(2));
    expect(words('exam_progress_missing'), contains('listeye girmedi'));
    expect(words('exam_progress_1'), '%60');
    expect(key('exam_progress_change'), findsNothing);
    expect(key('exam_progress_melody'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('every exam with a percentage joins the last three', (
    tester,
  ) async {
    ExamRecord old(int day, int overall) => ExamRecord(
      at: DateTime(2026, 12, day, 18, 5),
      overall: overall,
      singleTone: 67,
      melody: 50,
      rhythm: overall,
    );
    await show(tester, measure: slips, hears: heard);
    for (final (day, overall) in [(1, 90), (2, 40), (3, 60)]) {
      store.addExamResult(old(day, overall));
    }
    await sitThrough(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect([for (final r in store.examResults) r.overall], [40, 60, 65]);
    final saved = store.examResults.last;
    expect((saved.singleTone, saved.melody, saved.rhythm), (100, 44, 50));
    expect(words('exam_progress_0'), '%40');
    expect(words('exam_progress_2'), '%65');
    expect(words('exam_progress_change'), contains('5 puan arttı'));
    expect(words('exam_progress_melody'), '%50 → %44, 6 puan azaldı');
    expect(words('exam_progress_singleTone'), '%67 → %100, 33 puan arttı');
    expect(key('exam_progress_missing'), findsNothing);
    // The second sitting counts for itself.
    await tap(tester, 'jury_over');
    await until(tester, () => key('jury_mic_test').evaluate().isNotEmpty);
    expect(store.examResults, hasLength(3));
    await sitThrough(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect([for (final r in store.examResults) r.overall], [60, 65, 65]);
    expect(words('exam_progress_change'), contains('aynı'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the exam just sat can be shared, and survives the way out', (
    tester,
  ) async {
    await show(tester, measure: slips, hears: heard);
    store.addExamResult(
      ExamRecord(
        at: DateTime(2026, 12, 1),
        overall: 90,
        singleTone: 90,
        melody: 90,
        rhythm: 90,
      ),
    );
    await sitThrough(tester);
    await tester.pump(const Duration(milliseconds: 100));
    await tap(tester, 'jury_publish');
    await tester.pump(const Duration(seconds: 1));
    final sheet = tester.widget<ExamShareView>(find.byType(ExamShareView));
    expect(sheet.record.overall, 65);
    expect(sheet.range, isNotNull);
    // Another app comes to the front while the picture is sent.
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }
    Navigator.of(tester.element(find.byType(ExamShareView))).pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byType(ExamShareView), findsNothing);
    expect(words('jury_summary'), '%65');
    expect(key('jury_publish'), findsOneWidget);
    expect(store.examResults, hasLength(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('without an overall percentage there is nothing to share', (
    tester,
  ) async {
    await show(tester);
    await sitThrough(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(key('jury_summary'), findsOneWidget);
    expect(key('jury_publish'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a sung answer reads as done', (tester) async {
    final reports = <Set<JurySection>>[];
    await show(tester, onFinished: reports.add);
    // The controller times the levels with a real clock.
    Future<void> sing() async {
      for (final (ms, db) in [(500, -60.0), (1100, -25.0)]) {
        for (var t = 0; t < ms; t += 50) {
          ear.levels.add(db);
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
        }
      }
    }

    await goIn(tester);
    var sung = false;
    await until(tester, () {
      final asked = ear.isOpen && ear.keeps;
      if (!sung && asked && key('jury_done').evaluate().isNotEmpty) {
        return true;
      }
      press(tester, 'jury_done') || press(tester, 'jury_skip');
      return false;
    });
    await sing();
    sung = true;
    await until(tester, () {
      press(tester, 'jury_done') || press(tester, 'jury_skip');
      return key('jury_summary').evaluate().isNotEmpty;
    });
    expect(reports, [
      {JurySection.singleTone},
    ]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a failed final stop prevents starting another exam', (
    tester,
  ) async {
    await show(tester);
    await sitThrough(tester);
    piano.stopFails = true;
    await tap(tester, 'jury_over');
    expect(key('jury_mic_test'), findsNothing);
    expect(key('jury_over'), findsNothing);
    expect(key('jury_close'), findsOneWidget);
    await until(
      tester,
      () => find
          .textContaining('Ses kaynakları kapatılamadı')
          .evaluate()
          .isNotEmpty,
    );
  });

  for (final fails in [false, true]) {
    testWidgets('summary practice waits for audio cleanup (failure=$fails)', (
      tester,
    ) async {
      await show(tester);
      await sitThrough(tester);
      await tap(tester, 'jury_hard_rhythm');
      final stopping = piano.stopping = Completer<void>();
      await tap(tester, 'jury_practise_rhythm');
      expect(find.byType(ClapRhythmScreen), findsNothing);
      expect(key('jury_over'), findsNothing);
      expect(find.text('Ses kaynakları kapatılıyor…'), findsOneWidget);
      piano.stopFails = fails;
      stopping.complete();
      piano.stopping = null;
      if (fails) {
        await until(
          tester,
          () => find
              .textContaining('Ses kaynakları kapatılamadı')
              .evaluate()
              .isNotEmpty,
        );
        expect(find.byType(ClapRhythmScreen), findsNothing);
        expect(key('jury_close'), findsOneWidget);
      } else {
        await until(
          tester,
          () => find.byType(ClapRhythmScreen).evaluate().isNotEmpty,
        );
        expect(ear.disposed, isTrue);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('one polite repeat, and a pause that can go on without', (
    tester,
  ) async {
    await show(tester);
    await goIn(tester);
    await until(tester, () {
      if (key('jury_again').evaluate().isNotEmpty) return true;
      press(tester, 'jury_done') || press(tester, 'jury_skip');
      return false;
    });
    await tap(tester, 'jury_again');
    expect(find.text(JuryLine.p04.wordsTr), findsOneWidget);
    await until(tester, () => key('jury_done').evaluate().isNotEmpty);
    expect(key('jury_again'), findsNothing);

    ear.events.add(AudioLabInterruption.routeChanged);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Sınav durdu'), findsOneWidget);
    expect(find.textContaining('Kulaklık ya da hoparlör'), findsOneWidget);
    expect(ear.isOpen, isFalse);
    await tap(tester, 'jury_resume_no_mic');
    await until(tester, () => key('jury_done').evaluate().isNotEmpty);
    expect(find.text('Mikrofonsuz devam ediyorsun'), findsOneWidget);

    piano.fails = true;
    await tester.pump(const Duration(milliseconds: 300));
    await tap(tester, 'jury_done');
    await until(tester, () => key('jury_play_again').evaluate().isNotEmpty);
    expect(key('jury_skip_question'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  for (final en in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('fits 320 px, ${en ? 'English dark' : 'Turkish light'}, '
          '$scale×', (tester) async {
        Lang.en = en;
        TC.use(en ? TrainerBrightness.dark : TrainerBrightness.light);
        await show(
          tester,
          size: const Size(320, 568),
          scale: scale,
          measure: slips,
          hears: heard,
        );
        await sitThrough(tester, reason: 'en=$en $scale×');
        await tester.pump(const Duration(milliseconds: 100));
        for (final s in ['singleTone', 'melody', 'rhythm', 'piece', 'range']) {
          await tap(tester, 'jury_hard_$s');
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  for (final (en, mark, hint) in [
    for (final en in [false, true]) ...[
      (
        en,
        const JuryMark.none(JuryMarkStatus.spoken, mic),
        en ? 'Sing what you hear on “na”' : 'Duyduğunu “na” hecesiyle söyle',
      ),
      (
        en,
        const JuryMark(
          source: mic,
          right: 0,
          expected: 1,
          wrong: 1,
          lostStart: true,
        ),
        en
            ? 'Begin when the piano has ended and it is your turn'
            : 'Piyano bitince, sıra sana geçince başla',
      ),
    ],
  ]) {
    testWidgets('why it is asked again fits 320 px at 2×: $hint', (
      tester,
    ) async {
      Lang.en = en;
      await show(
        tester,
        size: const Size(320, 568),
        scale: 2,
        measure: (task, _) async => mark,
        hears: heard,
      );
      await goIn(tester);
      await until(tester, () {
        if (find.text(hint).evaluate().isNotEmpty &&
            key('jury_done').evaluate().isNotEmpty) {
          return true;
        }
        press(tester, 'jury_done') || press(tester, 'jury_skip');
        return false;
      });
      final text = tester.getRect(find.text(hint));
      expect(text.left, greaterThanOrEqualTo(0));
      expect(text.right, lessThanOrEqualTo(320));
      expect(
        text.bottom,
        lessThanOrEqualTo(tester.getRect(key('jury_done')).top),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }

  testWidgets('the picture stands still when the turn changes', (tester) async {
    for (final size in const [Size(390, 844), Size(320, 568)]) {
      await show(tester, size: size);
      Rect room() => tester.getRect(find.byType(JuryRoom));
      Juror focus() => tester.widget<JuryRoom>(find.byType(JuryRoom)).focus;
      final listening = <Juror>[];
      await goIn(tester);
      await until(tester, () => key('jury_skip').evaluate().isNotEmpty);
      var last = focus();
      expect(last, Juror.greeter);
      while (key('jury_summary').evaluate().isEmpty) {
        await until(tester, () {
          if (key('jury_done').evaluate().isNotEmpty ||
              key('jury_summary').evaluate().isNotEmpty) {
            return true;
          }
          // Whoever spoke or played last.
          last = focus();
          expect(room(), Offset.zero & size);
          press(tester, 'jury_skip');
          return false;
        });
        if (key('jury_done').evaluate().isEmpty) break;
        expect(focus(), last, reason: 'nobody changes places for the turn');
        expect(room(), Offset.zero & size);
        listening.add(last);
        await tester.pump(const Duration(milliseconds: 900));
        expect(
          tester.getRect(find.byType(JuryWave)).bottom,
          lessThanOrEqualTo(tester.getRect(key('jury_done')).top),
        );
        press(tester, 'jury_done');
        await tester.pump(const Duration(milliseconds: 100));
      }
      const a = Juror.greeter, p = Juror.pianist;
      expect(listening, [
        a, a, // the name, getting ready
        for (var i = 0; i < 9; i++) p,
        p, p, // the vocal range, up and down
        a, a, // the name of the piece, and the piece
      ], reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('every mark can be checked by ear', (tester) async {
    await show(tester, measure: slips, hears: heard);
    final audio = TrainerScope.read(
      tester.element(find.byType(JuryExamScreen)),
    ).audio;
    await sitThrough(tester);
    await tester.pump(const Duration(milliseconds: 100));
    for (final s in ['singleTone', 'melody', 'rhythm']) {
      expect(key('jury_listen_$s'), findsOneWidget, reason: s);
    }
    for (final s in ['range', 'piece']) {
      expect(key('jury_listen_$s'), findsNothing, reason: s);
    }
    final fold = find.descendant(
      of: key('jury_listen_melody'),
      matching: find.text('Dinle ve karşılaştır'),
    );
    await tester.ensureVisible(fold);
    await tester.tap(fold);
    await tester.pump(const Duration(milliseconds: 300));
    final shown = find.descendant(
      of: key('jury_listen_melody'),
      matching: find.byType(TextButton),
    );
    // The fold itself, and the piano and the learner for three melodies.
    expect(shown, findsNWidgets(7));
    expect(find.textContaining('Piyano: '), findsNWidgets(3));
    expect(audio.playing.value, isFalse);
    Future<void> hear(int i) async {
      await tester.ensureVisible(shown.at(i));
      await tester.tap(shown.at(i));
      await tester.pump(const Duration(milliseconds: 50));
    }

    bool on(String title) => find
        .bySemanticsLabel(title)
        .evaluate()
        .map((e) => tester.getSemantics(find.byWidget(e.widget)))
        .any((n) => n.flagsCollection.isToggled == Tristate.isTrue);
    for (final who in ['Piyano', 'Sen']) {
      final button = tester.getSemantics(
        find.bySemanticsLabel('1. ezgi, $who, dinle'),
      );
      expect(button.flagsCollection.isEnabled, Tristate.isTrue, reason: who);
    }
    await hear(1);
    expect(audio.playing.value, isTrue);
    expect(on('1. ezgi, Piyano, dinle'), isTrue);
    await hear(2);
    expect(on('1. ezgi, Sen, dinle'), isTrue);
    expect(on('1. ezgi, Piyano, dinle'), isFalse, reason: 'one at a time');
    await tester.pump(const Duration(seconds: 2));
    expect(audio.playing.value, isFalse);
    expect(on('1. ezgi, Sen, dinle'), isFalse);
    await hear(1);
    await hear(1);
    expect(audio.playing.value, isFalse, reason: 'the same again stops it');
    // Leaving for practice or another exam ends it as well.
    await hear(3);
    await tap(tester, 'jury_over');
    expect(audio.playing.value, isFalse);
    await until(tester, () => key('jury_mic_test').evaluate().isNotEmpty);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('the answers to hear fit a small screen in large type', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      TC.use(dark ? TrainerBrightness.dark : TrainerBrightness.light);
      await show(
        tester,
        size: const Size(320, 568),
        scale: 2,
        measure: slips,
        hears: heard,
      );
      await sitThrough(tester);
      await tester.pump(const Duration(milliseconds: 100));
      for (final s in ['singleTone', 'melody', 'rhythm']) {
        final fold = find.descendant(
          of: key('jury_listen_$s'),
          matching: find.text('Dinle ve karşılaştır'),
        );
        await tester.ensureVisible(fold);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(fold);
        await tester.pump(const Duration(milliseconds: 300));
        final buttons = find.descendant(
          of: key('jury_listen_$s'),
          matching: find.byType(TextButton),
        );
        for (var i = 0; i < buttons.evaluate().length; i++) {
          final box = tester.getRect(buttons.at(i));
          expect(box.left, greaterThanOrEqualTo(0), reason: '$s $i');
          expect(box.right, lessThanOrEqualTo(320), reason: '$s $i');
          expect(box.height, greaterThanOrEqualTo(48), reason: '$s $i');
        }
        expect(buttons, findsAtLeastNWidgets(3), reason: s);
      }
      expect(tester.takeException(), isNull, reason: 'dark: $dark');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the door tries the microphone first', (tester) async {
    for (final (size, scale) in [
      (const Size(390, 844), 1.0),
      (const Size(320, 568), 2.0),
    ]) {
      await show(tester, size: size, scale: scale);
      expect(key('jury_enter'), findsNothing);
      expect(key('jury_enter_anyway'), findsNothing);
      await tap(tester, 'jury_mic_test');
      expect(find.text('Mikrofon açık'), findsOneWidget);
      expect(find.byType(JuryWave), findsOneWidget);
      expect(tester.widget<BigButton>(key('jury_mic_test')).onPressed, isNull);
      expect(tester.takeException(), isNull);
      // A spoken word, in real time: the controller has its own clock.
      for (final (db, times) in [(-60.0, 10), (-30.0, 8), (-60.0, 4)]) {
        for (var i = 0; i < times; i++) {
          ear.levels.add(db);
          await tester.pump(const Duration(milliseconds: 50));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
        }
      }
      await until(tester, () => key('jury_enter').evaluate().isNotEmpty);
      expect(find.text('Sesin geliyor'), findsOneWidget);
      expect(ear.isOpen, isFalse);
      await tap(tester, 'jury_enter');
      await until(tester, () => key('jury_skip').evaluate().isNotEmpty);
      expect(ear.log.where((e) => e == 'permission'), hasLength(1));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    }
  });

  testWidgets('a refused microphone leads to the settings', (tester) async {
    await show(tester);
    ear.grants = false;
    await tap(tester, 'jury_mic_test');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Mikrofona izin yok'), findsOneWidget);
    expect(key('jury_settings'), findsOneWidget);
    // They do not open: the way there is written out instead.
    const settings = MethodChannel('flutter.baseflow.com/permissions/methods');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(settings, (_) async => false);
    addTearDown(() => messenger.setMockMethodCallHandler(settings, null));
    await tap(tester, 'jury_settings');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Ayarlar > Vocalart'), findsOneWidget);
    await tap(tester, 'jury_enter_anyway');
    await until(tester, () => key('jury_done').evaluate().isNotEmpty);
    expect(find.text('Mikrofonsuz devam ediyorsun'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the learner sees that they are heard', (tester) async {
    await show(tester);
    await goIn(tester);
    await until(tester, () {
      if (ear.isOpen && key('jury_done').evaluate().isNotEmpty) return true;
      press(tester, 'jury_done') || press(tester, 'jury_skip');
      return false;
    });
    Future<void> level(double db, int times) async {
      for (var i = 0; i < times; i++) {
        ear.levels.add(db);
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await level(-60, 20);
    expect(find.text('Mikrofon açık'), findsOneWidget);
    await level(-30, 6);
    expect(find.text('Seni duyuyorum'), findsOneWidget);
    await level(-60, 20);
    expect(find.text('Mikrofon açık'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the climb stays for the whole vocal range, and only there', (
    tester,
  ) async {
    for (final (size, scale) in const [
      (Size(390, 844), 1.0),
      (Size(320, 568), 1.0),
      (Size(320, 568), 2.0),
      (Size(430, 932), 1.0),
    ]) {
      await show(tester, size: size, scale: scale);
      await goIn(tester);
      final climb = key('jury_live_fit');
      bool inRange() => find.text('Ses genişliği').evaluate().isNotEmpty;
      while (!inRange()) {
        expect(climb, findsNothing);
        press(tester, 'jury_done') || press(tester, 'jury_skip');
        await tester.pump(const Duration(milliseconds: 100));
      }
      var turns = 0;
      while (inRange()) {
        expect(climb, findsOneWidget);
        if (key('jury_done').evaluate().isNotEmpty) {
          turns++;
          // Nothing but the turn itself ends this wait: no frame without it.
          await tester.pump(const Duration(milliseconds: 500));
          final panel = tester.getRect(find.byType(JuryRangeClimb));
          expect(
            panel.top,
            greaterThan(tester.getRect(find.byType(ProgressBar)).bottom),
          );
          // A line, not a page: the juror stays in sight.
          expect(panel.height, lessThan(size.height * .16));
          expect(
            panel.bottom,
            lessThanOrEqualTo(tester.getRect(key('jury_caps')).top),
          );
          // One sheet from edge to edge over the two on the piano: behind
          // the climb, off the face and off the words.
          final paper = tester.getRect(key('jury_climb_paper'));
          expect((paper.left, paper.right), (0, size.width));
          expect(
            paper.top,
            lessThanOrEqualTo(JuryPhoto.on(size, JuryPhoto.sheets)),
          );
          expect(paper.top, lessThanOrEqualTo(panel.top));
          if (scale == 1) {
            expect(
              paper.top,
              greaterThan(JuryPhoto.on(size, JuryPhoto.chin) - 12),
            );
          }
          expect(paper.bottom, greaterThan(panel.bottom));
          expect(paper.bottom, lessThan(tester.getRect(key('jury_caps')).top));
          press(tester, 'jury_done');
        } else {
          press(tester, 'jury_skip');
        }
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: '$size $scale');
      }
      expect(turns, 2, reason: 'up and down');
      await tester.pump(const Duration(seconds: 1));
      expect(climb, findsNothing);
      expect(key('jury_climb_paper'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    }
  });

  testWidgets('with a screen reader the words wait for a tap', (tester) async {
    await show(tester, reader: true);
    await goIn(tester);
    await tester.pump(const Duration(seconds: 40));
    expect(find.text(JuryLine.a01.wordsTr), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('leaving in the middle closes the microphone', (tester) async {
    await show(tester);
    await goIn(tester);
    await until(tester, () {
      if (ear.isOpen) return true;
      press(tester, 'jury_done') || press(tester, 'jury_skip');
      return false;
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
    expect(ear.isOpen, isFalse);
    expect(ear.disposed, isTrue);
  });

  testWidgets('the mock exam leads to it, on a device only', (tester) async {
    await show(tester, home: const MockExamScreen());
    expect(find.text('Jüri karşısında'), findsOneWidget);
    await tap(tester, 'exam_jury');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Bu istasyon yalnız cihazda açılır.'), findsOneWidget);
    expect(find.byType(JuryExamScreen), findsNothing);
    // The message leaves before the button under it can be reached.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, 'exam_finish');
    expect(key('exam_jury'), findsNothing);
  });
}
