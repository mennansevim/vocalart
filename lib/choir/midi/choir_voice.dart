import 'dart:math' as math;
import 'dart:typed_data';

import '../domain/choir.dart';
import '../domain/singer_profile.dart';
import 'midi_check.dart';
import 'midi_section.dart';
import 'part_renderer.dart';
import 'smf_reader.dart';

/// One singer of the made-up choir. Without a [span] they sing every note.
class ChoirVoice {
  const ChoirVoice(this.part, {this.span, this.desk});
  final ChoirPart part;
  final NoteSpan? span;
  final PartDesk? desk;
}

/// More voices than this in a part are not told apart; the rest are heard
/// as loudness.
const maxVoicesAPart = 6;
const choirVoiceRateHz = 22050;

/// The choir singing [section] on "a" with computed voices (KORO-KIMLIK-01
/// §5): one voice for each real singer, silent on the notes that singer does
/// not reach, so a part that thins out is heard thinning out. No words, no
/// recordings and no human voice. Pure, the same for the same input, and
/// isolate-safe.
RenderedPart renderChoir({
  required MidiFile file,
  required MidiSection section,
  required Map<int, ChoirPart> trackParts,
  required List<ChoirVoice> voices,
  Set<ChoirPart> octaves = const {},
  int shift = 0,
}) {
  final sung = octaveDown(file, trackParts, octaves);
  final body =
      file.secondsAt(section.endTick) - file.secondsAt(section.startTick);
  final total = body + _tail;
  if (total > maxRenderSeconds) throw RenderTooLong(total);
  final out = Float32List((total * choirVoiceRateHz).ceil());

  for (final part in ChoirPart.values) {
    final all = [
      for (final v in voices)
        if (v.part == part) v,
    ];
    if (all.isEmpty) continue;
    final notes = partNotes(
      file: sung,
      section: section,
      trackParts: trackParts,
      part: part,
    );
    final desks = _desks(notes);
    final heard = [
      for (var i = 0; i < math.min(all.length, maxVoicesAPart); i++)
        all[i * all.length ~/ math.min(all.length, maxVoicesAPart)],
    ];
    // Voices that do not move together add up by the root of their number.
    final gain = math.sqrt(all.length / heard.length);
    for (final (i, voice) in heard.indexed) {
      final person = _Person(part, i);
      for (final (n, note) in notes.indexed) {
        final (rank, of) = desks[n];
        if (of > 1 && rank != _deskOf(voice, i, of)) continue;
        final key = note.key + shift;
        if (voice.span != null && !voice.span!.reaches(key)) continue;
        person.sing(out, key, note.start, note.end, gain);
      }
    }
  }
  _room(out);

  var peak = 0.0;
  for (final s in out) {
    if (s.abs() > peak) peak = s.abs();
  }
  final scale = peak > 0 ? 0.85 * 32767 / peak : 0.0;
  final samples = Int16List(out.length);
  for (var i = 0; i < out.length; i++) {
    samples[i] = (out[i] * scale).round();
  }
  return RenderedPart(
    samples: samples,
    sampleRateHz: choirVoiceRateHz,
    countInSamples: 0,
  );
}

const _tail = 1.2;

/// For each note its place from the top among the notes of the part that
/// sound with it, and how many they are.
List<(int, int)> _desks(List<PartNote> notes) => [
  for (final n in notes)
    if (!n.divided)
      (0, 1)
    else
      () {
        final keys = {
          for (final o in notes)
            if (o.divided && o.start < n.end - 0.06 && o.end > n.start + 0.06)
              o.key,
        }.toList()..sort((a, b) => b - a);
        return (keys.indexOf(n.key), keys.length);
      }(),
];

int _deskOf(ChoirVoice voice, int i, int of) => switch (voice.desk) {
  PartDesk.first => 0,
  PartDesk.second => of - 1,
  null => i % of,
};

/// Resonances of a sung "a": centre Hz, width Hz, level dB.
const _formants = {
  ChoirPart.soprano: [(800, 80, 0), (1150, 90, -6), (2900, 120, -32)],
  ChoirPart.alto: [(800, 80, 0), (1150, 90, -4), (2800, 120, -20)],
  ChoirPart.tenor: [(650, 80, 0), (1080, 90, -6), (2650, 120, -7)],
  ChoirPart.bass: [(600, 60, 0), (1040, 70, -7), (2250, 110, -9)],
};

const _size = 1024;
final _waves = <(ChoirPart, int), Float32List>{};

Float32List _waveOf(ChoirPart part, int key) => _waves[(part, key)] ??= () {
  final hz = _hz(key.toDouble());
  final table = Float32List(_size + 1);
  var power = 0.0;
  for (var h = 1; h * hz < 5000; h++) {
    final f = h * hz;
    var envelope = 0.02;
    for (final (centre, width, db) in _formants[part]!) {
      // Wider than in speech: a choir's "a" is many mouths.
      final x = (f - centre) / (width * 1.6);
      envelope += math.pow(10, db / 20) / (1 + x * x);
    }
    final a = envelope / math.pow(h, 0.9);
    power += a * a;
    // Spread phases keep the wave from being one sharp pulse.
    final phase = h * h * 0.7;
    for (var i = 0; i <= _size; i++) {
      table[i] += a * math.sin(2 * math.pi * h * i / _size + phase);
    }
  }
  final scale = power > 0 ? 1 / math.sqrt(power) : 0;
  for (var i = 0; i <= _size; i++) {
    table[i] *= scale;
  }
  return table;
}();

double _hz(double key) => 440 * math.pow(2, (key - 69) / 12).toDouble();

/// Small lasting differences between singers, from a fixed seed: no two
/// start, tune or swing alike, and a render can be repeated exactly.
class _Person {
  _Person(this.part, int i) : _random = math.Random(part.index * 97 + i * 13) {
    _cents = (_random.nextDouble() - 0.5) * 14;
    _rate = 4.9 + _random.nextDouble() * 1.1;
    _depth = 12 + _random.nextDouble() * 14;
    _level = 0.85 + _random.nextDouble() * 0.3;
  }
  final ChoirPart part;
  final math.Random _random;
  late final double _cents, _rate, _depth, _level;

  void sing(Float32List out, int key, double from, double to, double gain) {
    const rate = choirVoiceRateHz;
    final table = _waveOf(part, key);
    final late = (_random.nextDouble() - 0.35) * 0.04;
    final start = math.max(0, ((from + late) * rate).round());
    final hold = math.max(1, ((to - from) * rate).round());
    final attack = math.min((0.07 * rate).round(), hold ~/ 2 + 1);
    final release = (0.1 * rate).round();
    final end = math.min(out.length, start + hold + release);
    final base = _hz(key + _cents / 100) * _size / rate;
    final swing = base * (math.pow(2, _depth / 1200) - 1);
    final turn = 2 * math.pi * _rate / rate;
    final vibratoIn = 0.35 * rate;
    var phase = _random.nextDouble() * _size;
    var step = base;
    final level = gain * _level;
    for (var at = start; at < end; at++) {
      final i = at - start;
      // The swing moves slowly: once every 32 samples is enough.
      if (i & 31 == 0) {
        step = base + swing * math.min(1, i / vibratoIn) * math.sin(turn * i);
      }
      var env = level;
      if (i < attack) env *= i / attack;
      if (i > hold) env *= 1 - (i - hold) / release;
      final index = phase.toInt();
      final frac = phase - index;
      out[at] +=
          env * (table[index] + (table[index + 1] - table[index]) * frac);
      phase += step;
      if (phase >= _size) phase -= _size;
    }
  }
}

/// A little room around the voices: four echoes feeding back, mixed low.
void _room(Float32List out) {
  final wet = Float32List(out.length);
  for (final (delay, back) in const [
    (653, 0.74),
    (743, 0.72),
    (859, 0.70),
    (967, 0.68),
  ]) {
    final line = Float32List(delay);
    var at = 0, low = 0.0;
    for (var i = 0; i < out.length; i++) {
      final v = line[at];
      low += (v - low) * 0.55;
      line[at] = out[i] + low * back;
      wet[i] += v;
      if (++at == delay) at = 0;
    }
  }
  for (var i = 0; i < out.length; i++) {
    out[i] += wet[i] * 0.11;
  }
}
