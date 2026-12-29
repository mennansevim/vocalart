import 'dart:math' as math;
import 'dart:typed_data';

/// A drawn voice and drawn claps with known pitches, times and slips: the
/// same sound, sample for sample, as
/// `design-exports/juri-sinavi-2026-12-25/ornek.js`. It checks the
/// arithmetic. It is no human voice and proves nothing about one.

double Function() seeded(int seed) {
  var t = seed;
  int mul(int a, int b) => (a * b) & 0xffffffff;
  return () {
    t = (t + 0x6D2B79F5) & 0xffffffff;
    var q = mul(t ^ (t >> 15), 1 | t);
    q = (q + mul(q ^ (q >> 7), 61 | q)) & 0xffffffff ^ q;
    return (q ^ (q >> 14)) / 4294967296;
  };
}

final _table = Float32List.fromList([
  for (var i = 0; i < 65536; i++) math.sin(2 * math.pi * i / 65536),
]);
double _sine(double turns) =>
    _table[((turns - turns.floorToDouble()) * 65536).floor() & 65535];

Float32List _room(double seconds, int rate, double db, double Function() r) {
  final x = Float32List((seconds * rate).round());
  final gain = math.pow(10, db / 20).toDouble();
  var a = 0.0;
  for (var i = 0; i < x.length; i++) {
    a = .9 * a + .1 * (r() * 2 - 1);
    x[i] = gain * (a * 6 + .4 * (r() * 2 - 1));
  }
  return x;
}

Int16List _pcm(Float32List x) => Int16List.fromList([
  for (final v in x) (v.clamp(-1.0, 1.0) * 32767 + .5).floor(),
]);

/// One note: [key] a MIDI number with its fraction, [rest] the silence
/// before it, [scoop] semitones it is entered from below, [slide] semitones
/// it moves while it lasts.
class Sung {
  const Sung(
    this.key,
    this.seconds, {
    this.rest = 0,
    this.scoop = 0,
    this.slide = 0,
    this.loud = 1,
  });
  final double key, seconds, rest, scoop, slide, loud;
}

Int16List drawVoice(
  List<Sung> notes, {
  int rate = 48000,
  int seed = 1,
  double before = .8,
  double after = .5,
  double loud = .16,
  double glide = .07,
  double vibrato = 0,
  double vibratoHz = 5.6,
  double unsteady = .06,
  double roomDb = -62,
}) {
  final r = seeded(seed);
  final from = <double>[], to = <double>[];
  var t = before;
  for (final n in notes) {
    t += n.rest;
    from.add(t);
    t += n.seconds;
    to.add(t);
  }
  final x = _room(t + after, rate, roomDb, r);
  const formants = [
    (750.0, 130.0, 1.0),
    (1200.0, 150.0, .55),
    (2700.0, 220.0, .3),
    (3400.0, 300.0, .18),
  ];
  double shape(double f, bool nasal) => nasal
      ? math.exp(-f / 320)
      : .06 +
            formants.fold(0.0, (a, p) {
              final d = (f - p.$1) / p.$2;
              return a + p.$3 / (1 + d * d);
            });
  var phase = 0.0, w1 = 0.0, w2 = 0.0, aim = 0.0;
  List<double>? gains;
  for (var j = 0; j < notes.length; j++) {
    final n = notes[j];
    final joined = j > 0 && from[j] - to[j - 1] < .001;
    final goesOn = j + 1 < notes.length && from[j + 1] - to[j] < .001;
    aim = 0;
    for (
      var i = (from[j] * rate + .5).floor();
      i < (to[j] * rate + .5).floor();
      i++
    ) {
      final u = i / rate - from[j];
      if (i % 480 == 0) aim = (r() * 2 - 1) * unsteady;
      w1 += (aim - w1) * .0006;
      w2 += (w1 - w2) * .002;
      var k = n.key + n.slide * u / n.seconds + w2;
      if (joined && u < glide) {
        final o = notes[j - 1];
        k +=
            (o.key + o.slide - n.key) *
            (.5 + .5 * math.cos(math.pi * u / glide));
      }
      if (n.scoop != 0 && u < .22) {
        k -= n.scoop * (.5 + .5 * math.cos(math.pi * u / .22));
      }
      if (vibrato != 0) {
        k +=
            vibrato *
            math.min(1, math.max(0, (u - .15) / .25)) *
            math.sin(2 * math.pi * vibratoHz * u);
      }
      final f = 440 * math.pow(2, (k - 69) / 12).toDouble();
      phase += f / rate;
      final nasal = u < .06;
      if (gains == null || i % 96 == 0) {
        final count = math.min(28, (5200 / f).floor());
        gains = [
          for (var h = 0; h < count; h++)
            shape(f * (h + 1), nasal) / math.pow(h + 1, .6),
        ];
      }
      var v = 0.0;
      for (var h = 0; h < gains.length; h++) {
        v += gains[h] * _sine((h + 1) * phase + h * h * .111);
      }
      final edge =
          math.min(1.0, joined ? 1.0 : u / .04) *
          math.min(1.0, goesOn ? 1.0 : (to[j] - from[j] - u) / .08) *
          (nasal ? .7 : 1);
      x[i] += loud * n.loud * edge * (v * .55 + .012 * (r() * 2 - 1) * 4);
    }
  }
  return _pcm(x);
}

/// Claps [at] these seconds: noise that opens in 2 ms and dies in 40.
Int16List drawClaps(
  List<double> at, {
  int rate = 48000,
  int seed = 1,
  double before = .8,
  double after = .5,
  double loud = .5,
  double roomDb = -62,
}) {
  final r = seeded(seed);
  final x = _room(before + at.last + after, rate, roomDb, r);
  for (final t in at) {
    final gain = loud * (.7 + .6 * r());
    var b = 0.0;
    for (var i = 0; i < rate * .18; i++) {
      final u = i / rate, j = ((before + t) * rate + .5).floor() + i;
      if (j >= x.length) break;
      b = .55 * b + .45 * (r() * 2 - 1);
      x[j] +=
          gain *
          b *
          (math.min(1, u / .002) * math.exp(-u / .012) +
              .06 * math.exp(-u / .05));
    }
  }
  return _pcm(x);
}

/// A sound as the prototype's `olcum-beklenen.js` and `yorum-beklenen.js`
/// write it down.
Int16List drawSound(Map<String, dynamic> sound) {
  double number(Object? v, [double or = 0]) => (v as num?)?.toDouble() ?? or;
  final s = sound['s'] as Map<String, dynamic>;
  final seed = s['tohum'] as int, rate = s['hz'] as int;
  if (sound['tur'] == 'alkis') {
    return drawClaps(
      [for (final t in sound['anlar'] as List) number(t)],
      rate: rate,
      seed: seed,
      loud: number(s['guc'], .5),
    );
  }
  return drawVoice(
    [
      for (final n in (sound['notalar'] as List).cast<Map<String, dynamic>>())
        Sung(
          number(n['k']),
          number(n['sn']),
          rest: number(n['ara']),
          scoop: number(n['alt']),
          slide: number(n['kay']),
          loud: number(n['guc'], 1),
        ),
    ],
    rate: rate,
    seed: seed,
    vibrato: number(s['vib']),
    loud: number(s['guc'], .16),
  );
}
