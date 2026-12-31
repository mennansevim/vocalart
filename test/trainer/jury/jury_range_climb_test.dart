import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/app/ui/stage_tone.dart';
import 'package:resonia/domain/lang.dart';
import 'package:resonia/trainer/domain/music.dart';
import 'package:resonia/trainer/exam/jury/jury_ear.dart';
import 'package:resonia/trainer/exam/jury/jury_range_climb.dart';
import 'package:resonia/trainer/koro/range_ladder.dart';

import '../../support/tour_fonts.dart';

double hzOf(num midi) => 440 * math.pow(2, (midi - 69) / 12).toDouble();

void main() {
  tearDown(() => Lang.en = false);

  group('what is sung at this moment', () {
    RangeLive sung(double hz, {int target = 60, int looks = 10}) {
      final live = RangeLive(target);
      for (var i = 0; i < looks; i++) {
        live.add(hz);
      }
      return live;
    }

    test('the percentage follows the rule of the ladder', () {
      for (final cents in [-100, -60, -41, -39, 0, 20, 39, 41, 80, 100]) {
        final hz = hzOf(60 + cents / 100), live = sung(hz);
        final judged = judgeRangeTake(hz, 60);
        expect(live.fit, closeTo(judged.closeness! / 100, 1e-9));
        expect(live.reached, judged.match == RangeMatch.matched);
        expect(live.reached, live.fit! >= rangePassMark / 100);
      }
      expect(sung(hzOf(60)).fit, closeTo(1, 1e-9));
    });

    test('another octave never looks right', () {
      for (final off in [-24, -12, 12, 24]) {
        final live = sung(hzOf(60 + off));
        expect(live.fit, 0);
        expect(live.reached, isFalse);
        expect(live.judgement!.match, RangeMatch.octaveOff);
        expect(live.note, 60 + off);
      }
    });

    test('one misread look does not show', () {
      final live = sung(hzOf(60))..add(hzOf(72));
      expect(live.note, 60);
      expect(live.fit, closeTo(1, 1e-9));
    });

    test('without a clear pitch there is no number', () {
      expect(RangeLive(60).fit, isNull);
      expect(sung(hzOf(60), looks: 2).fit, isNull);
      final live = sung(hzOf(60))
        ..add(null)
        ..pass(.2);
      expect(live.fit, isNotNull, reason: 'a short break');
      live.pass(.2);
      expect((live.fit, live.note, live.reached), (null, null, false));
    });
  });

  test('whoever has held the note may let it go', () {
    final live = RangeLive(60);
    for (var i = 0; i < 30; i++) {
      live
        ..add(hzOf(60))
        ..pass(.05);
      if (i < 20) expect(live.heldEnough, isFalse);
      if (i > 22) expect(live.heldEnough, isTrue);
    }
    live
      ..add(hzOf(62))
      ..add(hzOf(62))
      ..pass(.05);
    expect(live.heldEnough, isFalse);
  });

  group('the picture', () {
    late ValueNotifier<SungPitch> pitch;
    late ValueNotifier<double> level;
    setUp(() {
      pitch = ValueNotifier(SungPitch.none);
      level = ValueNotifier(-160);
    });

    Future<void> show(
      WidgetTester tester, {
      int target = 60,
      Set<int> reached = const {},
      bool open = true,
      bool still = false,
    }) async {
      await loadTourFonts();
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              disableAnimations: still,
              textScaler: const TextScaler.linear(2),
            ),
            child: StageTheme(
              colors: StageTone.exam.light,
              child: Center(
                child: SizedBox(
                  width: 288,
                  height: JuryRangeClimb.height,
                  child: Material(
                    child: JuryRangeClimb(
                      target: target,
                      reached: reached,
                      open: open,
                      pitch: pitch,
                      level: level,
                      notation: NoteNotation.solfege,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    String words(WidgetTester tester, String key) {
      // A name that is fading out may still be there.
      final text = tester.widgetList<Text>(find.byKey(Key(key))).last;
      return text.data ?? text.textSpan!.toPlainText();
    }

    /// As on a phone: a new look every third frame.
    Future<void> frames(WidgetTester tester, [int n = 90]) async {
      final hz = pitch.value.hz;
      for (var i = 0; i < n; i++) {
        if (i % 3 == 0) pitch.value = pitch.value.then(hz);
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    testWidgets('names the note and says how well it fits', (tester) async {
      await show(tester);
      level.value = -60;
      await frames(tester);
      expect(words(tester, 'jury_live_fit'), '–');
      level.value = -25;
      pitch.value = pitch.value.then(hzOf(60));
      await frames(tester);
      expect(words(tester, 'jury_live_note'), 'Do4');
      expect(words(tester, 'jury_live_fit'), '%100');
      pitch.value = pitch.value.then(hzOf(59.5));
      await frames(tester);
      expect(words(tester, 'jury_live_fit'), '%50');
      expect(words(tester, 'jury_live_advice'), 'Biraz daha ince');
      pitch.value = pitch.value.then(hzOf(48));
      await frames(tester);
      expect(words(tester, 'jury_live_note'), 'Do3');
      expect(words(tester, 'jury_live_fit'), '%0');
      expect(words(tester, 'jury_live_advice'), 'Hedef Do4, ince oktavda');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a hum of the room is nobody singing', (tester) async {
      await show(tester);
      level.value = -60;
      pitch.value = pitch.value.then(hzOf(60));
      await frames(tester);
      expect(words(tester, 'jury_live_fit'), '–');
    });

    testWidgets('empty again once the microphone has closed', (tester) async {
      await show(tester);
      level.value = -25;
      pitch.value = pitch.value.then(hzOf(60));
      await frames(tester);
      expect(words(tester, 'jury_live_fit'), '%100');
      await show(tester, target: 62, reached: {60}, open: false);
      await frames(tester, 3);
      expect(words(tester, 'jury_live_fit'), '–');
      expect(words(tester, 'jury_live_note'), 'Re4');
      // Everything comes to rest: nothing is drawn in vain.
      await tester.pumpAndSettle();
    });

    testWidgets('a misread look that stays for a while does not show', (
      tester,
    ) async {
      await show(tester);
      level.value = -25;
      pitch.value = pitch.value.then(hzOf(60));
      await frames(tester);
      // The next look comes only after a big piece of sound.
      pitch.value = pitch.value.then(hzOf(72));
      for (var i = 0; i < 9; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(words(tester, 'jury_live_fit'), '%100');
        expect(words(tester, 'jury_live_note'), 'Do4');
      }
    });

    testWidgets('no motion, and any width of the range', (tester) async {
      for (final reached in [
        <int>{},
        {rangeLadderNotes[5]},
        {...rangeLadderNotes.where((n) => n >= 40 && n <= 84)},
      ]) {
        await show(tester, reached: reached, still: true);
        level.value = -25;
        pitch.value = pitch.value.then(hzOf(96));
        await frames(tester, 20);
        expect(tester.takeException(), isNull);
      }
      expect(words(tester, 'jury_live_reach'), 'Mi2 – Do6');
    });
  });
}
