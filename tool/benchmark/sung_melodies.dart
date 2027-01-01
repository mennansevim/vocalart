// Random learners singing the app's own melodies, for engine_comparison.dart.
// SYNTHETIC: a drawn voice with human faults is still not a human voice.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:resonia/trainer/koro/melody_echo_levels.dart';

import 'detector_benchmark.dart' show formantGain, gauss, rms, twoPi, vowels;
import 'engine_comparison.dart' show reverb, withNoise;

/// What the learner does. Only [right] may pass.
enum Singing { right, semitone, quarterTone, octave, missing, extra, twice }

class SungTake {
  SungTake(this.kind, this.asked, this.sung, this.pcm, this.about);
  final Singing kind;
  final List<int> asked;

  /// MIDI of every note really sung, its own detune included.
  final List<double> sung;
  final Float64List pcm;
  final String about;
}

double _between(math.Random r, double a, double b) =>
    a + r.nextDouble() * (b - a);

/// One melody of the app, in a room the quality gate (SNR 15 dB) lets through.
SungTake singMelody(int seed, Singing kind, {int sr = 48000}) {
  final r = math.Random(seed);
  final pool = [for (final l in echoLevels) ...l.melodies];
  final steps = pool[r.nextInt(pool.length)].steps;
  final span = steps.reduce(math.max);
  final base = 41 + r.nextInt(83 - 41 - span);
  final asked = [for (final s in steps) base + s];
  // A right note lies well inside ±50 cents, a wrong one clearly outside.
  double near(int midi) => midi + _between(r, -.25, .25);
  final sung = [for (final m in asked) near(m)];
  final at = r.nextInt(sung.length);
  final sign = r.nextBool() ? 1 : -1;
  var twiceAt = -1;
  switch (kind) {
    case Singing.right:
      break;
    case Singing.semitone:
      sung[at] += sign;
    case Singing.quarterTone:
      sung[at] = asked[at] + sign * _between(r, .75, .9);
    case Singing.octave:
      sung[at] += asked[at] + 12 * sign < 40 || asked[at] + 12 * sign > 84
          ? -12 * sign
          : 12 * sign;
    case Singing.missing:
      sung.removeAt(at);
    case Singing.extra:
      // Two whole tones from the note before and never the next one's pitch.
      final next = at + 1 < asked.length ? asked[at + 1] : asked[at];
      final extra = asked[at] + 3 * sign == next
          ? asked[at] - 3 * sign
          : asked[at] + 3 * sign;
      sung.insert(at + 1, near(extra));
    case Singing.twice:
      sung.insert(at + 1, near(asked[at]));
      twiceAt = at + 1;
  }
  final slot = _between(r, .5, .85);
  final legato = r.nextBool();
  final notes = <(double, double, double)>[];
  var t = .05;
  for (final (i, midi) in sung.indexed) {
    // A note sung again needs a rest or nobody can tell it from a long one.
    if (i > 0) {
      t += i == twiceAt
          ? _between(r, .08, .2)
          : legato
          ? 0
          : _between(r, .03, .2);
    }
    notes.add((midi, t, t + slot));
    t += slot;
  }
  final about = _Voice(r);
  final pcm = _sing(notes, t + .1, sr, r, about);
  return SungTake(
    kind,
    asked,
    sung,
    pcm,
    '$about ${legato ? 'legato' : 'parted'} slot ${slot.toStringAsFixed(2)}',
  );
}

/// One held note of 1–3 s, [cents] away from [midi].
({Float64List pcm, String about}) singHeld(
  int seed,
  int midi,
  double cents, {
  int sr = 48000,
}) {
  final r = math.Random(seed);
  final end = .05 + _between(r, 1, 3);
  final about = _Voice(r);
  return (
    pcm: _sing([(midi + cents / 100, .05, end)], end + .1, sr, r, about),
    about: '$about',
  );
}

class _Voice {
  _Voice(math.Random r)
    : vowel = vowels.keys.elementAt(r.nextInt(vowels.length)),
      hnr = _between(r, 8, 30),
      vibCents = r.nextBool() ? 0 : _between(r, 20, 80),
      vibHz = _between(r, 4.8, 6.5),
      tremoloDb = _between(r, 0, 4),
      glide = _between(r, .02, .1),
      scoopCents = r.nextInt(3) == 0 ? _between(r, 50, 200) : 0,
      wanderCents = _between(r, 0, 15),
      wet = r.nextBool() ? 0 : _between(r, .2, .6),
      snr = _between(r, 15, 45);
  final String vowel;
  final double hnr,
      vibCents,
      vibHz,
      tremoloDb,
      glide,
      scoopCents,
      wanderCents,
      wet,
      snr;
  @override
  String toString() =>
      '$vowel hnr ${hnr.round()} vib ${vibCents.round()} trem ${tremoloDb.toStringAsFixed(1)} glide ${(1000 * glide).round()} scoop ${scoopCents.round()} wet ${wet.toStringAsFixed(1)} snr ${snr.round()}';
}

/// One unbroken voice: notes that touch slide into each other, a rest closes.
Float64List _sing(
  List<(double, double, double)> notes,
  double seconds,
  int sr,
  math.Random r,
  _Voice v,
) {
  final n = (seconds * sr).round();
  final lowest =
      440 *
      math.pow(2, (notes.map((e) => e.$1).reduce(math.min) - 69 - 2) / 12);
  final maxK = math.min(60, (5000 / lowest).floor());
  final out = Float64List(n), gain = Float64List(n);
  final vibPhase = r.nextDouble() * twoPi,
      tremPhase = r.nextDouble() * twoPi,
      wanderPhase = r.nextDouble() * twoPi;
  final amps = Float64List(maxK);
  var phase = r.nextDouble() * twoPi,
      jitter = 0.0,
      shimmer = 1.0,
      j = 0,
      tuned = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / sr;
    while (j + 1 < notes.length && t >= notes[j + 1].$2) {
      j++;
    }
    final (midi, from, to) = notes[j];
    final touches = j > 0 && from - notes[j - 1].$3 < .001;
    var key = midi;
    if (touches) {
      final done = ((t - from) / v.glide).clamp(0.0, 1.0);
      key =
          notes[j - 1].$1 +
          (midi - notes[j - 1].$1) * (.5 - .5 * math.cos(math.pi * done));
    } else if (v.scoopCents > 0) {
      key -= v.scoopCents / 100 * math.exp(-math.max(0, t - from) / .05);
    }
    key +=
        v.vibCents /
        100 *
        ((t - from) / .3).clamp(0.0, 1.0) *
        math.sin(twoPi * v.vibHz * t + vibPhase);
    key += v.wanderCents / 100 * math.sin(twoPi * .7 * t + wanderPhase);
    final f = 440 * math.pow(2, (key - 69) / 12) * (1 + jitter);
    if (i == 0 || (f - tuned).abs() > .01 * tuned) {
      tuned = f.toDouble();
      for (var k = 1; k <= maxK; k++) {
        amps[k - 1] = k * f > 5200
            ? 0
            : (1 / k) * (.15 + formantGain(k * tuned, vowels[v.vowel]!));
      }
    }
    phase += twoPi * f / sr;
    if (phase >= twoPi) {
      phase -= twoPi;
      jitter = gauss(r) * .005;
      shimmer = 1 + gauss(r) * .03;
    }
    final c = math.cos(phase);
    var before = 0.0, now = math.sin(phase), sum = amps[0] * now;
    for (var k = 1; k < maxK; k++) {
      final next = 2 * c * now - before;
      sum += amps[k] * next;
      before = now;
      now = next;
    }
    const attack = .03, release = .04;
    final last = j + 1 == notes.length || notes[j + 1].$2 - to > .001;
    final open = touches ? 1.0 : ((t - from) / attack).clamp(0.0, 1.0);
    final close = last ? ((to - t) / release).clamp(0.0, 1.0) : 1.0;
    gain[i] = t < from
        ? 0
        : math.min(open, close) *
              math.pow(
                10,
                v.tremoloDb / 40 * math.sin(twoPi * v.vibHz * t + tremPhase),
              );
    out[i] = sum * shimmer;
  }
  final breath = Float64List(n);
  var previous = 0.0;
  for (var i = 0; i < n; i++) {
    final w = gauss(r);
    breath[i] = w - previous;
    previous = w;
  }
  final level = rms(out), air = level / math.pow(10, v.hnr / 20) / rms(breath);
  for (var i = 0; i < n; i++) {
    out[i] = (out[i] + air * breath[i]) * gain[i] * .1 / level;
  }
  final room = v.wet == 0 ? out : reverb(out, sr, wet: v.wet);
  return withNoise(room, v.snr, .1, r);
}
