import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'wav_io.dart';

/// One voice of the four: a singer's dry recording or the part's MIDI
/// sound. Plain data, so it can cross to an isolate.
class Stem {
  const Stem({
    required this.path,
    this.leadSeconds = 0,
    this.shiftMs = 0,
    this.level = 1,
    this.on = true,
  });

  final String path;

  /// Where in the file the section starts.
  final double leadSeconds;

  /// Moves the voice earlier, set by ear.
  final int shiftMs;

  /// The listener's own balance; 1 leaves the evened-out level.
  final double level;
  final bool on;
}

/// Parts are brought near one loudness, but a hardly audible recording is
/// not blown up into noise.
const _targetRms = 2600.0, _maxGain = 6.0, _minGain = 0.05;

/// Every on/off choice gives the same length, and the voices that stay on
/// keep exactly the same samples: levels and the overall scale come from
/// all the stems together, on or off.
Int16List mixStems(
  List<Stem> stems, {
  required int length,
  required int sampleRateHz,
}) {
  final heard = Float32List(length);
  final all = Float32List(length);
  for (final stem in stems) {
    // One file in memory at a time.
    final wav = readWav(File(stem.path).readAsBytesSync());
    final ratio = wav.sampleRateHz / sampleRateHz;
    final from = (stem.leadSeconds + stem.shiftMs / 1000) * wav.sampleRateHz;
    final gain = _evenGain(wav, stem.leadSeconds) * stem.level;
    final samples = wav.samples;
    for (var i = 0; i < length; i++) {
      final at = from + i * ratio;
      if (at < 0) continue;
      final index = at.toInt();
      if (index + 1 >= samples.length) break;
      final v =
          (samples[index] +
              (samples[index + 1] - samples[index]) * (at - index)) *
          gain;
      all[i] += v;
      if (stem.on) heard[i] += v;
    }
  }
  var peak = 0.0;
  for (final v in all) {
    if (v.abs() > peak) peak = v.abs();
  }
  final scale = peak > 32000 ? 32000 / peak : 1.0;
  final out = Int16List(length);
  for (var i = 0; i < length; i++) {
    // Without a loud partner to cancel it, a single voice can still pass
    // the peak of the sum.
    out[i] = (heard[i] * scale).round().clamp(-32767, 32767);
  }
  return out;
}

/// From the sounding tenths of a second of the section, so rests and the
/// count-in do not raise a part.
double _evenGain(WavData wav, double leadSeconds) {
  final block = math.max(1, wav.sampleRateHz ~/ 10);
  final power = <double>[];
  final start = math.max(0, (leadSeconds * wav.sampleRateHz).round());
  for (var at = start; at + block <= wav.samples.length; at += block) {
    var sum = 0.0;
    for (var i = at; i < at + block; i++) {
      sum += wav.samples[i] * wav.samples[i].toDouble();
    }
    power.add(sum / block);
  }
  if (power.isEmpty) return 1;
  final top = power.reduce(math.max);
  // 25 dB below the loudest moment is a rest.
  final sounding = power.where((p) => p > top / 316);
  if (sounding.isEmpty) return 1;
  final rms = math.sqrt(sounding.reduce((a, b) => a + b) / sounding.length);
  return (_targetRms / rms).clamp(_minGain, _maxGain);
}
