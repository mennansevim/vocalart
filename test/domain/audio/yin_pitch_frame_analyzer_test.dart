import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/audio/pitch_deviation.dart';
import 'package:resonia/domain/audio/yin_pitch_frame_analyzer.dart';

List<double> tone(
  int count,
  int rate,
  double hz, {
  double amplitude = 0.25,
  double phase = 0,
  double dc = 0,
}) => List.generate(
  count,
  (i) => dc + amplitude * math.sin(2 * math.pi * hz * i / rate + phase),
);

void main() {
  final analyzer = YinPitchFrameAnalyzer();
  for (final rate in [8000, 16000, 44100, 48000]) {
    for (final hz in [65.406, 130.813, 261.626, 440.0, 880.0, 1200.0]) {
      test('synthetic sine $hz Hz at $rate Hz retains note and octave', () {
        final samples = tone(analyzer.recommendedFrameSamples(rate), rate, hz);
        final result = analyzer.analyze(samples, sampleRateHz: rate);
        expect(result.status, PitchFrameStatus.pitched);
        final deviation = PitchDeviation(
          detectedHz: result.frequencyHz!,
          targetHz: hz,
        );
        expect(deviation.absoluteCents.abs(), lessThan(15));
        expect(deviation.octaveOffset, 0);
        expect(result.periodicity, inInclusiveRange(0.85, 1));
        expect(result.rmsDb!.isFinite, isTrue);
        expect(samples, tone(samples.length, rate, hz));
        final repeat = analyzer.analyze(samples, sampleRateHz: rate);
        expect(repeat.frequencyHz, result.frequencyHz);
        expect(repeat.periodicity, result.periodicity);
      });
    }
  }

  test(
    'weak fundamental with stronger second/third harmonics stays fundamental',
    () {
      const rate = 48000;
      final samples = List.generate(analyzer.recommendedFrameSamples(rate), (
        i,
      ) {
        final phase = 2 * math.pi * 220 * i / rate;
        return 0.08 * math.sin(phase) +
            0.3 * math.sin(2 * phase) +
            0.15 * math.sin(3 * phase);
      });
      final result = analyzer.analyze(samples, sampleRateHz: rate);
      expect(result.status, PitchFrameStatus.pitched);
      expect(
        PitchDeviation(
          detectedHz: result.frequencyHz!,
          targetHz: 220,
        ).absoluteCents.abs(),
        lessThan(5),
      );
    },
  );

  test('phase, gain and DC shift do not force the pitch toward a target', () {
    const rate = 48000;
    for (final amplitude in [0.02, 0.25, 0.5]) {
      final result = analyzer.analyze(
        tone(
          analyzer.recommendedFrameSamples(rate),
          rate,
          330,
          amplitude: amplitude,
          phase: 1.7,
          dc: 0.2,
        ),
        sampleRateHz: rate,
      );
      expect(result.status, PitchFrameStatus.pitched);
      expect(
        PitchDeviation(
          detectedHz: result.frequencyHz!,
          targetHz: 330,
        ).absoluteCents.abs(),
        lessThan(5),
      );
    }
  });

  test('octave above/below remain octave errors in separate comparison', () {
    for (final hz in [220.0, 880.0]) {
      final result = analyzer.analyze(
        tone(4096, 48000, hz),
        sampleRateHz: 48000,
      );
      final deviation = PitchDeviation(
        detectedHz: result.frequencyHz!,
        targetHz: 440,
      );
      expect(deviation.octaveOffset, hz < 440 ? -1 : 1);
      expect(deviation.absoluteCents.abs(), closeTo(1200, 5));
      expect(deviation.pitchClassCents.abs(), lessThan(5));
    }
  });

  for (final value in [0.0, 0.3, -0.3]) {
    test('silence/constant DC $value yields finite neutral evidence', () {
      final result = analyzer.analyze(
        List.filled(4096, value),
        sampleRateHz: 48000,
      );
      expect(result.status, PitchFrameStatus.silence);
      expect(result.frequencyHz, isNull);
      expect(result.rmsDb, -120);
      expect(result.periodicity, 0);
    });
  }
  test('below-gate tone is not a guessed pitch', () {
    final result = analyzer.analyze(
      tone(4096, 48000, 440, amplitude: 0.001),
      sampleRateHz: 48000,
    );
    expect(result.status, PitchFrameStatus.silence);
    expect(result.frequencyHz, isNull);
  });
  for (final seed in [17, 42, 100]) {
    test('seeded broadband noise $seed abstains, not a voice classifier', () {
      final random = math.Random(seed);
      final result = analyzer.analyze(
        List.generate(4096, (_) => (random.nextDouble() - 0.5) * 0.6),
        sampleRateHz: 48000,
      );
      expect(result.status, PitchFrameStatus.unreliable);
      expect(result.frequencyHz, isNull);
      expect(result.periodicity, 0);
    });
  }
  test('clipped periodic signal is not accepted', () {
    final result = analyzer.analyze(
      List.generate(4096, (i) => i % 100 < 50 ? 1.0 : -1.0),
      sampleRateHz: 48000,
    );
    expect(result.status, PitchFrameStatus.clipped);
    expect(result.frequencyHz, isNull);
    expect(result.rmsDb!.isFinite, isTrue);
  });
  for (final count in [0, 1, 256, 2048, 2881]) {
    test('short buffer $count terminates without recursion or guessed Hz', () {
      final result = analyzer.analyze(
        tone(count, 48000, 440),
        sampleRateHz: 48000,
      );
      expect(result.status, PitchFrameStatus.insufficientData);
      expect(result.frequencyHz, isNull);
      expect(result.rmsDb, isNull);
    });
  }
  for (final sample in [
    double.nan,
    double.infinity,
    double.negativeInfinity,
    1.01,
    -1.01,
  ]) {
    test('invalid PCM $sample is rejected even in short input', () {
      final result = analyzer.analyze([sample], sampleRateHz: 48000);
      expect(result.status, PitchFrameStatus.invalidInput);
      expect(result.frequencyHz, isNull);
      expect(result.rmsDb, isNull);
    });
  }
  for (final rate in [0, 7999, 48001, 96000]) {
    test('unsupported sample rate $rate is never silently reinterpreted', () {
      expect(
        analyzer.analyze(tone(4096, 48000, 440), sampleRateHz: rate).status,
        PitchFrameStatus.invalidInput,
      );
      expect(() => analyzer.recommendedFrameSamples(rate), throwsArgumentError);
    });
  }
  test('oversized input is rejected before touching its samples', () {
    final result = analyzer.analyze(
      List.filled(8193, double.nan),
      sampleRateHz: 48000,
    );
    expect(result.status, PitchFrameStatus.invalidInput);
  });
  test('minimum and maximum supported window sizes are safe', () {
    final count = analyzer.minimumFrameSamples(48000);
    expect(count, 2882);
    for (final size in [count, 8192]) {
      expect(
        analyzer.analyze(tone(size, 48000, 65.406), sampleRateHz: 48000).status,
        PitchFrameStatus.pitched,
      );
    }
    expect(analyzer.recommendedFrameSamples(8000), 512);
    expect(analyzer.recommendedFrameSamples(48000), 4096);
  });
  test('invalid configuration is rejected at runtime', () {
    for (final factory in <YinPitchFrameAnalyzer Function()>[
      () => YinPitchFrameAnalyzer(minFrequencyHz: double.nan),
      () => YinPitchFrameAnalyzer(minFrequencyHz: 39),
      () => YinPitchFrameAnalyzer(maxFrequencyHz: 2001),
      () => YinPitchFrameAnalyzer(minFrequencyHz: 100, maxFrequencyHz: 90),
      () => YinPitchFrameAnalyzer(silenceDb: double.infinity),
      () => YinPitchFrameAnalyzer(silenceDb: -121),
      () => YinPitchFrameAnalyzer(silenceDb: -9),
      () => YinPitchFrameAnalyzer(differenceThreshold: 0),
      () => YinPitchFrameAnalyzer(differenceThreshold: 0.31),
      () => YinPitchFrameAnalyzer(maxClippedRatio: -0.1),
      () => YinPitchFrameAnalyzer(maxClippedRatio: 0.06),
    ]) {
      expect(factory, throwsArgumentError);
    }
  });

  group('a breathy voice', () {
    const rate = 48000;
    // Ten falling harmonics and white breath, [breathDb] under the voice.
    List<double> breathy(int seed, double hz, double breathDb) {
      final random = math.Random(seed);
      final breath = .1 * math.pow(10, -breathDb / 20) * math.sqrt(3);
      return List.generate(analyzer.recommendedFrameSamples(rate), (i) {
        var v = 0.0;
        for (var h = 1; h <= 10; h++) {
          v += .11 / h * math.sin(2 * math.pi * hz * h * i / rate + h + seed);
        }
        return v + breath * (2 * random.nextDouble() - 1);
      });
    }

    double? cents(PitchFrameEstimate e, double hz) => e.frequencyHz == null
        ? null
        : 1200 * math.log(e.frequencyHz! / hz) / math.ln2;

    test('is heard in every window and not too high', () {
      for (final hz in [110.0, 220.0, 330.0]) {
        final off = [
          for (var seed = 0; seed < 12; seed++)
            cents(
              analyzer.analyze(breathy(seed, hz, 6), sampleRateHz: rate),
              hz,
            ),
        ];
        expect(off, everyElement(isNotNull), reason: '$hz Hz');
        expect(off, everyElement(closeTo(0, 15)), reason: '$hz Hz');
        final mean = off.fold(0.0, (sum, v) => sum + v!) / off.length;
        expect(mean, closeTo(0, 3), reason: '$hz Hz');
      }
    });

    test('buried in breath is read only near a pitch already known', () {
      final buried = breathy(1, 220, -7);
      PitchFrameEstimate read({double? nearHz}) =>
          analyzer.analyze(buried, sampleRateHz: rate, nearHz: nearHz);
      expect(read().status, PitchFrameStatus.unreliable);
      expect(cents(read(nearHz: 225), 220), closeTo(0, 30));
      expect(read(nearHz: 300).status, PitchFrameStatus.unreliable);
    });

    test('a known pitch does not turn silence into a note', () {
      final result = analyzer.analyze(
        List.filled(analyzer.recommendedFrameSamples(rate), 0),
        sampleRateHz: rate,
        nearHz: 220,
      );
      expect(result.status, PitchFrameStatus.silence);
    });
  });

  test('a low voice is not read at the resonance of its vowel', () {
    // A bass near C2 whose vowel lifts the harmonics around 620 Hz above the
    // fundamental: a dip lies there too, but the one of the period is deeper.
    const rate = 48000;
    for (final hz in [65.4, 70.0, 77.8]) {
      for (var seed = 0; seed < 6; seed++) {
        final random = math.Random(seed);
        final samples = List.generate(analyzer.recommendedFrameSamples(rate), (
          i,
        ) {
          var v = .004 * (2 * random.nextDouble() - 1);
          for (var h = 1; h <= 30; h++) {
            final off = (h * hz - 620) / 40;
            final level = .02 / h + .15 / (1 + off * off);
            v += level * math.sin(2 * math.pi * hz * h * i / rate + h * seed);
          }
          return v;
        });
        final heard = analyzer.analyze(samples, sampleRateHz: rate);
        expect(
          1200 * math.log(heard.frequencyHz! / hz) / math.ln2,
          closeTo(0, 15),
          reason: '$hz Hz, seed $seed',
        );
      }
    }
  });

  test('a noisy short window is not read octaves too low', () {
    // As the live line cuts them, 64 ms at 16 kHz, with white noise about as
    // loud as the voice. Without the rule one in four of those found is wrong.
    const rate = 16000, size = 1024;
    final live = YinPitchFrameAnalyzer(
      minFrequencyHz: 60,
      maxFrequencyHz: 1100,
    );
    final random = math.Random(9);
    var found = 0, low = 0;
    for (var k = 0; k < 300; k++) {
      final hz = 200 * math.pow(2, 2 * random.nextDouble());
      final window = List.generate(size, (i) {
        var v = .09 * math.sqrt(3) * (2 * random.nextDouble() - 1);
        for (var h = 1; h <= 8; h++) {
          v += .11 / h * math.sin(2 * math.pi * hz * h * i / rate + h);
        }
        return v;
      });
      final heard = live.analyze(window, sampleRateHz: rate).frequencyHz;
      if (heard == null) continue;
      found++;
      if (heard < hz * .9) low++;
    }
    expect(found, greaterThan(100));
    expect(low, lessThanOrEqualTo(found ~/ 50));
  });
}
