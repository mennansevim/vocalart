import 'dart:math' as math;
import 'dart:typed_data';

import '../../domain/audio/mpm_pitch_detector.dart';
import '../domain/part_score.dart';
import '../midi/part_renderer.dart';
import 'wav_io.dart';

/// Reads a whole dry take into [VoiceFrame]s. The detector is never told
/// which note is expected; comparing comes later, in `scorePart`.
///
/// A clear periodic frame is not proof of a singer. Loudness is gated here
/// because [MpmPitchDetector]'s own floor lies near −100 dBFS and would read
/// a pitch out of faint headphone sound.
const takePitchVersion = 'take-pitch-1/${MpmPitchDetector.version}';

const _workRateHz = 14700;
const _window = 1024; // 70 ms, five periods of the lowest bass notes
const _hopSeconds = 0.02;
const _minClarity = 0.85;
const _minHz = 60.0, _maxHz = 1400.0;

/// Starting values, not yet checked on real choir voices.
const _floorDb = -60.0, _ceilingDb = -40.0, _overNoiseDb = 10.0;

/// [sectionStartSeconds] is where in [vocal] the section begins; what lies
/// before it (the count-in) gives the room's own noise.
VoiceTrack trackVoice(WavData vocal, {required double sectionStartSeconds}) {
  final factor = math.max(1, (vocal.sampleRateHz / _workRateHz).round());
  final rate = vocal.sampleRateHz / factor;
  final length = vocal.samples.length ~/ factor;
  final x = Float64List(length);
  for (var i = 0; i < length; i++) {
    var sum = 0;
    for (var k = 0; k < factor; k++) {
      sum += vocal.samples[i * factor + k];
    }
    x[i] = sum / factor / 32768;
  }

  final hop = math.max(1, (_hopSeconds * rate).round());
  final count = length < _window ? 0 : (length - _window) ~/ hop + 1;
  final times = Float64List(count);
  final db = Float64List(count);
  for (var f = 0; f < count; f++) {
    final at = f * hop;
    var sum = 0.0;
    for (var i = at; i < at + _window; i++) {
      sum += x[i] * x[i];
    }
    times[f] = (at + _window / 2) / rate - sectionStartSeconds;
    db[f] = sum <= 0 ? -120 : 10 * math.log(sum / _window) / math.ln10;
  }

  final before = [
    for (var f = 0; f < count; f++)
      if (times[f] < -0.1) db[f],
  ]..sort();
  final noise = before.isEmpty ? -120.0 : before[before.length ~/ 5];
  final gate = (noise + _overNoiseDb).clamp(_floorDb, _ceilingDb);

  final detector = MpmPitchDetector(_window);
  final frames = <VoiceFrame>[];
  for (var f = 0; f < count; f++) {
    // Only what was sung in the section is read.
    if (times[f] < -0.5) continue;
    double? key;
    final loud = db[f] >= gate;
    if (loud) {
      final at = f * hop;
      // The rate stays fractional: rounding it would shift every pitch.
      final (hz, clarity) = detector.findPitch(
        Float64List.sublistView(x, at, at + _window),
        1 << 20,
      );
      final real = hz * rate / (1 << 20);
      if (clarity >= _minClarity && real >= _minHz && real <= _maxHz) {
        key = 69 + 12 * math.log(real / 440) / math.ln2;
      }
    }
    frames.add(VoiceFrame(times[f], loud: loud, key: key));
  }
  return VoiceTrack(
    frames: frames,
    endSeconds: length / rate - sectionStartSeconds,
  );
}

/// How far the real start of playback may lie from the software estimate.
const _clickFromMs = -100, _clickToMs = 500, _clickStepMs = 4;
const _clickMatch = 0.35;

/// Whether the count-in clicks can be found in the recording. The singer
/// makes no such sound, so the headphones reached the microphone and the
/// other parts may have too: no score is given then.
///
/// Each 30 ms click is matched against its own tone; a match of 1 means the
/// recording holds nothing else at that moment.
bool hearsCountIn(WavData vocal, RenderedPart part, int lagMs) {
  final clicks = part.countInClicks;
  if (clicks.isEmpty) return false;
  final rate = vocal.sampleRateHz;
  final length = (clickSeconds * rate).round();
  final sines = <bool, (Float64List, Float64List)>{
    for (final accent in const [true, false])
      accent: () {
        final w = 2 * math.pi * (accent ? accentClickHz : beatClickHz) / rate;
        final s = Float64List(length), c = Float64List(length);
        for (var i = 0; i < length; i++) {
          final fade = 1 - i / length;
          s[i] = fade * math.sin(w * i);
          c[i] = fade * math.cos(w * i);
        }
        return (s, c);
      }(),
  };

  double match(double seconds, bool accent) {
    final from = (seconds * rate).round();
    if (from < 0 || from + length > vocal.samples.length) return 0;
    final (s, c) = sines[accent]!;
    var xs = 0.0, xc = 0.0, xx = 0.0, ss = 0.0, cc = 0.0;
    for (var i = 0; i < length; i++) {
      final v = vocal.samples[from + i].toDouble();
      xs += v * s[i];
      xc += v * c[i];
      xx += v * v;
      ss += s[i] * s[i];
      cc += c[i] * c[i];
    }
    if (xx == 0) return 0;
    return math.sqrt((xs * xs / ss + xc * xc / cc) / xx);
  }

  // Half a beat away there is no click: a steady tone matches there too.
  final gap = clicks.length > 1
      ? (clicks[1].$1 - clicks[0].$1) / part.sampleRateHz / 2
      : 0.25;
  for (var ms = _clickFromMs; ms <= _clickToMs; ms += _clickStepMs) {
    var on = 0.0, off = 0.0;
    for (final (sample, accent) in clicks) {
      final at = sample / part.sampleRateHz + (lagMs + ms) / 1000;
      on += match(at, accent);
      off += match(at + gap, accent);
    }
    if (on / clicks.length >= _clickMatch && on > 1.8 * off) return true;
  }
  return false;
}
