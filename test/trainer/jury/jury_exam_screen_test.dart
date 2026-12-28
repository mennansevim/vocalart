import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/application/result_history.dart';
import 'package:resonia/domain/audio/audio_capture.dart';
import 'package:resonia/domain/lang.dart';
import 'package:resonia/trainer/app/scope.dart';
import 'package:resonia/trainer/audio/trainer_audio.dart';
import 'package:resonia/trainer/exam/jury/jury_exam_screen.dart';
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
  }) async {
    await loadTourFonts();
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    ear = FakeEar([]);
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
              ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  }

  Finder key(String k) => find.byKey(Key(k));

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

  /// Goes through the room to the summary, looking at each page.
  Future<void> sitThrough(
    WidgetTester tester, {
    void Function()? onTurn,
    String? reason,
  }) async {
    await tap(tester, 'jury_enter');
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
        expect(says, ear.isOpen);
        if (says) open++;
        expect(key('jury_draft_label'), findsOneWidget);
      },
    );
    expect(open, 9);
    expect(ear.isOpen, isFalse);
    expect(find.text('Bu bir puan değildir.'), findsOneWidget);
    expect(find.text('Piyano kayıtları bekleniyor'), findsOneWidget);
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
    expect(key('jury_enter'), findsNothing);
    expect(key('jury_over'), findsNothing);
    expect(find.text('Ses kaynakları kapatılıyor…'), findsOneWidget);
    stopping.complete();
    piano.stopping = null;
    await until(tester, () => key('jury_enter').evaluate().isNotEmpty);
    await tester.pumpWidget(const SizedBox());
    expect(ear.disposed, isTrue);
  });

  testWidgets('silence reads as asked, and is reported as such', (
    tester,
  ) async {
    final reports = <Set<JurySection>>[];
    await show(tester, onFinished: reports.add);
    await sitThrough(tester);
    expect(find.text('Yapıldı'), findsNothing);
    expect(find.text('Soruldu'), findsNWidgets(5));
    expect(key('jury_asked_note'), findsOneWidget);
    expect(reports, [isEmpty]);
    // Ticking something afterwards does not report again.
    await tap(tester, 'jury_hard_melody');
    expect(reports, hasLength(1));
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

    await tap(tester, 'jury_enter');
    var sung = false;
    await until(tester, () {
      if (!sung && ear.isOpen && key('jury_done').evaluate().isNotEmpty) {
        return true;
      }
      for (final k in ['jury_done', 'jury_skip']) {
        if (key(k).evaluate().isNotEmpty) {
          tester.widget<BigButton>(key(k)).onPressed!();
        }
      }
      return false;
    });
    await sing();
    sung = true;
    await until(tester, () {
      for (final k in ['jury_done', 'jury_skip']) {
        if (key(k).evaluate().isNotEmpty) {
          tester.widget<BigButton>(key(k)).onPressed!();
        }
      }
      return key('jury_summary').evaluate().isNotEmpty;
    });
    expect(find.text('Yapıldı'), findsOneWidget);
    expect(find.text('Soruldu'), findsNWidgets(4));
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
    expect(key('jury_enter'), findsNothing);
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

  testWidgets('the clip places follow the exam', (tester) async {
    await show(tester);
    await tap(tester, 'jury_enter');
    expect(key('jury_clip_A01-karsilama'), findsOneWidget);
    expect(key('jury_clip_P-dinliyor'), findsOneWidget);
    await until(tester, () => key('jury_done').evaluate().isNotEmpty);
    expect(key('jury_clip_A-yaziyor'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tap(tester, 'jury_done');
    for (var i = 0; i < 3; i++) {
      await until(tester, () => key('jury_skip').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 300));
      await tap(tester, 'jury_skip');
      await tester.pump(const Duration(milliseconds: 300));
    }
    await until(tester, () => find.text('Hazırım').evaluate().isNotEmpty);
    await tester.pump(const Duration(milliseconds: 300));
    await tap(tester, 'jury_done');
    await until(tester, () => piano.sounding);
    await tester.pump(const Duration(milliseconds: 100));
    expect(key('jury_clip_P-dinliyor'), findsOneWidget);
    expect(find.text('Mikrofon kapalı'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('one polite repeat, and a pause that can go on without', (
    tester,
  ) async {
    await show(tester);
    await tap(tester, 'jury_enter');
    await until(tester, () {
      if (key('jury_again').evaluate().isNotEmpty) return true;
      for (final k in ['jury_done', 'jury_skip']) {
        if (key(k).evaluate().isNotEmpty) {
          tester.widget<BigButton>(key(k)).onPressed!();
        }
      }
      return false;
    });
    await tap(tester, 'jury_again');
    expect(find.text('Tabii, bir kez daha çalıyorum.'), findsOneWidget);
    await until(tester, () => key('jury_done').evaluate().isNotEmpty);
    expect(key('jury_again'), findsNothing);

    ear.events.add(AudioLabInterruption.routeChanged);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Sınav durdu'), findsOneWidget);
    expect(ear.isOpen, isFalse);
    await tap(tester, 'jury_resume_no_mic');
    await until(tester, () => key('jury_done').evaluate().isNotEmpty);
    expect(find.text('Mikrofon kapalı'), findsOneWidget);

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
        await show(tester, size: const Size(320, 568), scale: scale);
        await sitThrough(tester, reason: 'en=$en $scale×');
        for (final s in ['singleTone', 'melody', 'rhythm', 'piece', 'range']) {
          await tap(tester, 'jury_hard_$s');
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('the jurors keep their place while the words change', (
    tester,
  ) async {
    for (final size in const [Size(390, 844), Size(320, 568)]) {
      await show(tester, size: size);
      double top() => tester.getRect(find.byType(JuryRoom)).top;
      final places = <double>{};
      await sitThrough(tester, onTurn: () => places.add(top()));
      expect(places, hasLength(1), reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the microphone light is on screen on a small phone', (
    tester,
  ) async {
    await show(tester, size: const Size(320, 568));
    await sitThrough(
      tester,
      onTurn: () => expect(
        tester.getRect(find.byType(MicBand)).bottom,
        lessThanOrEqualTo(tester.getRect(key('jury_done')).top),
      ),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with a screen reader the words wait for a tap', (tester) async {
    await show(tester, reader: true);
    await tap(tester, 'jury_enter');
    await tester.pump(const Duration(seconds: 40));
    expect(find.text('Merhaba, hoş geldin. Adını alalım.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('leaving in the middle closes the microphone', (tester) async {
    await show(tester);
    await tap(tester, 'jury_enter');
    await until(tester, () {
      if (ear.isOpen) return true;
      for (final k in ['jury_done', 'jury_skip']) {
        if (key(k).evaluate().isNotEmpty) {
          tester.widget<BigButton>(key(k)).onPressed!();
        }
      }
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
