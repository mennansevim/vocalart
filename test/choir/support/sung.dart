import 'dart:math';
import 'dart:typed_data';

import 'package:resonia/choir/midi/midi_check.dart';

/// A made-up voice for code tests. It proves nothing about real singers.
class Sung {
  Sung(double seconds, {this.rate = 44100, int seed = 7, double noise = 0.0005})
    : samples = Float64List((seconds * rate).round()) {
    final random = Random(seed);
    for (var i = 0; i < samples.length; i++) {
      samples[i] = (random.nextDouble() * 2 - 1) * noise;
    }
  }

  final int rate;
  final Float64List samples;

  void note(
    double key,
    double start,
    double end, {
    double gain = 0.2,
    double vibratoCents = 25,
  }) {
    var phase = 0.0;
    final from = max(0, (start * rate).round());
    final to = min(samples.length, (end * rate).round());
    for (var i = from; i < to; i++) {
      final t = (i - from) / rate;
      final cents = vibratoCents * sin(2 * pi * 5.5 * t);
      phase += 2 * pi * 440 * pow(2, (key - 69) / 12 + cents / 1200) / rate;
      final edge = min(1.0, min(t, (to - i) / rate) / 0.03);
      samples[i] +=
          gain *
          edge *
          (sin(phase) + 0.6 * sin(2 * phase) + 0.35 * sin(3 * phase)) /
          1.95;
    }
  }

  /// Sings [notes] from [at] on; [pitch] may change or drop (null) a note.
  void line(
    List<PartNote> notes, {
    required double at,
    double? Function(int index, PartNote n)? pitch,
    double gain = 0.2,
  }) {
    for (final (i, n) in notes.indexed) {
      final key = pitch == null ? n.key.toDouble() : pitch(i, n);
      if (key != null) note(key, at + n.start, at + n.end - 0.02, gain: gain);
    }
  }

  void add(Int16List other, {required double at, required double gain}) {
    final from = (at * rate).round();
    for (var i = 0; i < other.length && from + i < samples.length; i++) {
      if (from + i >= 0) samples[from + i] += other[i] / 32768 * gain;
    }
  }

  Int16List get pcm => Int16List.fromList([
    for (final s in samples) (s.clamp(-1.0, 1.0) * 32767).round(),
  ]);
}
