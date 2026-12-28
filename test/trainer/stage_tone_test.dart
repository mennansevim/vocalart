import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/app/ui/jelly.dart';
import 'package:resonia/trainer/ui/exercise_header.dart';
import 'package:resonia/trainer/ui/exercise_page.dart';
import 'package:resonia/trainer/ui/jelly_stage.dart';
import 'package:resonia/trainer/ui/kit.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

Widget _page(StageTone tone) => MaterialApp(
  home: ExercisePage(
    tone: tone,
    header: const ExerciseHeader(
      title: 'Başlık',
      progress: 0.5,
      chips: [ExerciseChip('Seviye 1')],
    ),
    body: const StagePage(
      stage: JellyStage(title: 'Dinle', scene: SizedBox.expand()),
    ),
    pinned: [BigButton(label: 'Başla', onPressed: () {})],
  ),
);

void main() {
  tearDown(() => TC.use(TrainerBrightness.light));

  for (final tone in StageTone.values) {
    for (final dark in [false, true]) {
      test('${tone.name} reads, ${dark ? 'dark' : 'light'}', () {
        TC.use(dark ? TrainerBrightness.dark : TrainerBrightness.light);
        final c = tone.of(dark: dark);
        final arc = Color.alphaBlend(c.lift.withValues(alpha: 0.16), c.field);
        for (final under in [c.field, arc, c.deep]) {
          expect(_contrast(Colors.white, under), greaterThanOrEqualTo(4.5));
          expect(_contrast(JellyColors.caught, under), greaterThan(3));
          expect(_contrast(JellyColors.shifted, under), greaterThan(3));
        }
        // The microphone note is small ice text on the dark band.
        expect(_contrast(JellyColors.ice, c.deep), greaterThanOrEqualTo(4.5));
        for (final under in [c.soft, ?c.page, TC.canvas, TC.card]) {
          expect(_contrast(c.ink, under), greaterThanOrEqualTo(4.5));
        }
        if (c.page case final page?) {
          // A filled bar stands out from its empty part.
          expect(_contrast(c.ink, c.rail), greaterThanOrEqualTo(3));
          for (final text in [TC.ink, TC.body, TC.muted]) {
            expect(_contrast(text, page), greaterThanOrEqualTo(4.5));
          }
        }
        // The word on the button, and the microphone's word on the stage.
        if (c.action case final action?) {
          for (final other in [c.field, c.deep]) {
            expect(_contrast(action, other), greaterThanOrEqualTo(4.5));
          }
        }
      });
    }
  }

  test('"done" in an exam reads on its page, a card and its own tag', () {
    addTearDown(() => TC.use(TrainerBrightness.light));
    for (final dark in [false, true]) {
      TC.use(dark ? TrainerBrightness.dark : TrainerBrightness.light);
      final done = StageTone.done(dark: dark);
      for (final under in [StageTone.exam.of(dark: dark).page!, TC.card]) {
        expect(_contrast(done, under), greaterThanOrEqualTo(4.5));
      }
    }
  });

  testWidgets('a page paints its stage, button, bar and chip in its tone', (
    tester,
  ) async {
    for (final tone in StageTone.values) {
      await tester.pumpWidget(_page(tone));
      await tester.pumpAndSettle();
      final c = tone.light;
      Finder filled(bool Function(BoxDecoration d) test) =>
          find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                test(w.decoration! as BoxDecoration),
          );
      expect(filled((d) => d.color == c.field), findsOneWidget);
      expect(filled((d) => d.color == c.soft), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is AnimatedContainer &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).gradient?.colors.first ==
                  (c.action ?? c.field),
        ),
        findsOneWidget,
      );
      final bar = tester.widget<ProgressBar>(find.byType(ProgressBar));
      expect(bar.color, c.ink);
      expect(bar.track, c.page == null ? TC.line : c.rail);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        c.page ?? TC.canvas,
      );
    }
  });

  testWidgets('a button outside an exercise keeps the app blue', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BigButton(label: 'Başla', onPressed: () {}),
        ),
      ),
    );
    final box = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer),
    );
    expect((box.decoration! as BoxDecoration).gradient!.colors.first, TC.sun);
  });
}
