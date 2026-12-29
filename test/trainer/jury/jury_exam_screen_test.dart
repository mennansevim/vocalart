import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/application/result_history.dart';
import 'package:resonia/domain/audio/audio_capture.dart';
import 'package:resonia/domain/lang.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';
import 'package:resonia/trainer/app/scope.dart';
import 'package:resonia/trainer/audio/trainer_audio.dart';
import 'package:resonia/trainer/exam/jury/jury_exam_screen.dart';
import 'package:resonia/trainer/exam/jury/jury_lines.dart';
import 'package:resonia/trainer/exam/jury/jury_marks.dart';
import 'package:resonia/trainer/exam/jury/jury_measure.dart';
import 'package:resonia/trainer/exam/jury/jury_result_view.dart';
import 'package:resonia/trainer/exam/jury/jury_room.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';
import 'package:resonia/trainer/exam/mock_exam_screen.dart';
import 'package:resonia/trainer/koro/clap_rhythm.dart';
import 'package:resonia/trainer/state/trainer_store.dart';
import 'package:resonia/trainer/ui/kit.dart';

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

  testWidgets('door to summary leaves nothing behind', (tester) async {
    await show(tester);
    expect(key('jury_draft_label'), findsOneWidget);
    expect(key('jury_chords_wait'), findsOneWidget);
    store.save();
    await tester.pump();
    final before = jsonEncode(disk.document);
    var changes = 0;
    store.addListener(() => changes++);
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
    expect(open, 13);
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

    expect(changes, 0);
    store.save();
    await tester.pump();
    expect(jsonEncode(disk.document), before);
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
          right: 2,
          expected: 5,
          wrong: 1,
          octave: 1,
          missed: 1,
          asked: [for (final n in task.notes) n.toDouble()],
          given: [for (final n in task.notes) n - 1.7],
          tallies: const [
            JuryTally(JuryHit.right, asked: 0, given: 0, off: -4),
            JuryTally(JuryHit.wrong, asked: 1, given: 1, off: -170),
            JuryTally(JuryHit.octave, asked: 2, given: 2, off: -1200),
            JuryTally(JuryHit.missed, asked: 3),
            JuryTally(JuryHit.right, asked: 4, given: 3, off: 30),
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
        JuryTurn.singPiece || JuryTurn.singLower => const PieceReading(
          source: mic,
          seconds: 41.2,
          longestPhrase: 7.42,
          pauses: [.4, 1.3, .6],
          heldNotes: 6,
          wobbleCents: 17.6,
          low: 60,
          high: 67,
          opening: [],
          dynamicsDb: 11,
        ),
        _ => JuryMark(
          source: mic,
          right: 9,
          expected: 9,
          asked: [for (final n in task.notes) n.toDouble()],
          given: [for (final n in task.notes) n.toDouble()],
          tallies: [
            for (var i = 0; i < 9; i++)
              JuryTally(JuryHit.right, asked: i, given: i, off: 3),
          ],
        ),
      };

  testWidgets('the summary says how much was right and what was not', (
    tester,
  ) async {
    await show(tester, measure: slips, hears: heard);
    await sitThrough(tester);
    await tester.pump(const Duration(milliseconds: 100));
    // (100 + 40 + 50 + 100) / 4 = 72.5
    expect(find.text('%73'), findsOneWidget);
    expect(tester.getSemantics(key('jury_summary')).label, 'Başarı yüzde 73');
    for (final words in [
      '3/3 ses',
      '%40',
      '2/5 nota',
      '%50',
      '27/27 nota',
      '41 saniye',
    ]) {
      expect(find.text(words), findsOneWidget, reason: words);
    }
    for (final words in [
      'En güçlü bölümün tek ses (%100). Önce ezgi üzerinde çalış (%40).',
      'aşağıdaki oktavdan geldi; adı doğru, yeri değil.',
      'Duraksız en uzun söyleyişin 7,4 saniye; 3 durak var',
      'Söylediğin aralık yaklaşık Do4–Sol4.',
      'Eserinin notaları bilinmediği için yanlış nota ya da oktav söylenmez',
      'gerçek seslerle ve bir eğitimciyle henüz denetlenmedi',
    ]) {
      expect(find.textContaining(words), findsOneWidget, reason: words);
    }
    expect(find.text('Deneme ölçümü'), findsOneWidget);
    expect(key('jury_percent_piece'), findsNothing);
    expect(key('jury_percent_note'), findsOneWidget);
    expect(key('jury_conduct'), findsOneWidget);
    // The drawings are read out in words.
    expect(
      find.bySemanticsLabel(RegExp('duyulmadı; .* doğru, [+]30 sent')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('vuruş yerinde, [0-9]+ fazla')),
      findsNWidgets(2),
    );
    // The details unfold.
    for (final (label, inside) in [
      ('Ölçümün ayrıntısı', 'Hafif–güçlü farkı'),
      ('Notaların tek tek yeri', null),
    ]) {
      final charts = find.byType(DeviationChart).evaluate().length;
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      inside == null
          ? expect(find.byType(DeviationChart), findsNWidgets(charts + 3))
          : expect(find.text(inside), findsOneWidget);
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
    expect(find.textContaining('dördü de ölçülmeli'), findsOneWidget);
    expect(key('jury_percent_melody'), findsNothing);
    expect(find.text('Cevap ölçülemeyecek kadar uzundu.'), findsOneWidget);
    expect(key('jury_percent_rhythm'), findsOneWidget);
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
    gate.complete();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('%73'), findsOneWidget);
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

  testWidgets('who speaks fills the phone, who listens makes room', (
    tester,
  ) async {
    for (final size in const [Size(390, 844), Size(320, 568)]) {
      await show(tester, size: size);
      Rect room() => tester.getRect(find.byType(JuryRoom));
      Juror? focus() => tester.widget<JuryRoom>(find.byType(JuryRoom)).focus;
      final places = <Rect>{};
      await goIn(tester);
      await until(tester, () => key('jury_skip').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 600));
      expect(focus(), Juror.greeter);
      expect(room(), Offset.zero & size);
      while (key('jury_summary').evaluate().isEmpty) {
        await until(
          tester,
          () =>
              press(tester, 'jury_skip') ||
              [
                'jury_done',
                'jury_summary',
              ].any((k) => key(k).evaluate().isNotEmpty),
        );
        await tester.pump(const Duration(milliseconds: 300));
        if (key('jury_done').evaluate().isEmpty) continue;
        await tester.pump(const Duration(milliseconds: 600));
        expect(focus(), isNull);
        places.add(room());
        expect(
          tester.getRect(find.byType(JuryWave)).bottom,
          lessThanOrEqualTo(tester.getRect(key('jury_done')).top),
        );
        press(tester, 'jury_done');
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(places, hasLength(1), reason: '$size');
      // The words need their room, but faces do as well.
      expect(places.single.height, greaterThan(size.height * .4));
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
