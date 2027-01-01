import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/app/ui/part_tone.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/trainer/ui/kit.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

void main() {
  tearDown(() => TC.use(TrainerBrightness.light));

  test('every part has a colour', () {
    expect(PartTone.values, hasLength(ChoirPart.values.length));
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    for (final tone in PartTone.values) {
      test('${tone.name} can be read and seen, $name', () {
        TC.use(dark ? TrainerBrightness.dark : TrainerBrightness.light);
        final c = tone.of(dark: dark);
        // Initials on their disc, a part's name on a card and on the page.
        for (final under in [c.soft, TC.card, TC.canvas]) {
          expect(_contrast(c.ink, under), greaterThanOrEqualTo(4.5));
        }
        // Bars, dots and rings on a card.
        expect(_contrast(c.fill, TC.card), greaterThanOrEqualTo(3));
      });
    }

    test(
      'no part wears a colour that means right, wrong or careful, $name',
      () {
        TC.use(dark ? TrainerBrightness.dark : TrainerBrightness.light);
        for (final tone in PartTone.values) {
          final hue = HSLColor.fromColor(tone.of(dark: dark).fill).hue;
          // Green.
          expect(hue < 70 || hue > 170, isTrue, reason: '${tone.name}: $hue');
          // Red.
          expect(hue > 12 && hue < 345, isTrue, reason: '${tone.name}: $hue');
        }
      },
    );
  }
}
