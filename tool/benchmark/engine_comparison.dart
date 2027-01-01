// YIN (what the exercises use) next to the REAL MPM port of the Agora site
// (`MpmPitchDetector`), through the same frames, gates, segmenter and aligner.
//
//   dart compile exe tool/benchmark/engine_comparison.dart -o /tmp/cmp && /tmp/cmp
//   /tmp/cmp --only 'echoing room' --repeat 3   (fewer conditions, more takes)
//   /tmp/cmp --mix 1000 --seed 1                 (random learners, app melodies)
//   /tmp/cmp --wav <folder of mono 16-bit wav files>
//
// `mpm` in detector_benchmark.dart is another implementation with a looser
// clarity (0.6); the site keeps frames from 0.85. Both limits are run here so
// that the algorithm and the limit can be told apart.
//
// The sweep is SYNTHETIC. The folder mode has no labels: it shows where the two
// engines agree, never which one is right. Neither passes BENCH-01, and nothing
// here changes a learner's result.
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:resonia/domain/audio/mpm_pitch_detector.dart';
import 'package:resonia/domain/audio/pitch_segmenter.dart';
import 'package:resonia/domain/audio/pitch_sequence_alignment.dart';
import 'package:resonia/domain/audio/recording_pitch_analyzer.dart';
import 'package:resonia/domain/audio/yin_pitch_frame_analyzer.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';
import 'package:resonia/infrastructure/audio/pcm16_wav.dart';

import 'detector_benchmark.dart' show hzOf, pink, prep, rms, synthVoice, vowels;
import 'sung_melodies.dart';

const engines = ['yin .15 (app)', 'yin .30', 'mpm .85 (site)', 'mpm .60'];
const _minHz = 50.0, _maxHz = 2000.0;

typedef Frames = List<SegmentationPitchFrame>;

/// The app's own analyzer, and every other engine over the same frames and
/// behind the same gates, so that only the detector differs.
Map<String, Frames> analyzeAll(Float64List x, int sr) {
  final app = RecordingPitchAnalyzer().analyze(samples: x, sampleRateHz: sr);
  final loose = YinPitchFrameAnalyzer(differenceThreshold: .30);
  final out = {for (final e in engines) e: <SegmentationPitchFrame>[]};
  if (app.frames.isEmpty) return out;
  final size = app.frameSize;
  final port = MpmPitchDetector(size);
  for (final f in app.frames) {
    void put(String engine, PitchFrameStatus status, double? hz) =>
        out[engine]!.add(
          SegmentationPitchFrame(
            startSample: f.startSample,
            sampleCount: size,
            status: status,
            frequencyHz: hz,
            levelDb: f.estimate.rmsDb,
            quietestDb: f.quietestDb,
          ),
        );
    put(engines[0], f.estimate.status, f.estimate.frequencyHz);
    final frame = Float64List.sublistView(
      x,
      f.startSample,
      f.startSample + size,
    );
    final b = loose.analyze(frame, sampleRateHz: sr);
    put(engines[1], b.status, b.frequencyHz);
    final gated = switch (f.estimate.status) {
      PitchFrameStatus.pitched || PitchFrameStatus.unreliable => false,
      _ => true,
    };
    final (hz, clarity) = gated
        ? (0.0, 0.0)
        : port.findPitch(prep(frame).x, sr);
    for (final (engine, least) in [(engines[2], .85), (engines[3], .60)]) {
      if (gated) {
        put(engine, f.estimate.status, null);
      } else if (clarity >= least &&
          hz.isFinite &&
          hz >= _minHz &&
          hz <= _maxHz) {
        put(engine, PitchFrameStatus.pitched, hz);
      } else {
        put(engine, PitchFrameStatus.unreliable, null);
      }
    }
  }
  return out;
}

double? lowerMedian(Frames frames) {
  final hz = [for (final f in frames) ?f.frequencyHz]..sort();
  return hz.isEmpty ? null : hz[(hz.length - 1) ~/ 2];
}

double centsOf(double hz, double target) =>
    1200 * math.log(hz / target) / math.ln2;

/// A small room: four combs and two all-passes (Schroeder), about 0.7 s.
Float64List reverb(Float64List x, int sr, {double wet = .5}) {
  var sum = Float64List(x.length);
  for (final ms in const [29.7, 37.1, 41.1, 43.7]) {
    final d = (ms * sr / 1000).round();
    final g = math.pow(10, -3 * ms / 700).toDouble();
    final y = Float64List(x.length);
    for (var i = 0; i < x.length; i++) {
      y[i] = x[i] + (i >= d ? g * y[i - d] : 0);
      sum[i] += y[i] / 4;
    }
  }
  for (final ms in const [5.0, 1.7]) {
    final d = (ms * sr / 1000).round();
    final y = Float64List(x.length);
    for (var i = 0; i < x.length; i++) {
      y[i] = -.7 * sum[i] + (i >= d ? sum[i - d] + .7 * y[i - d] : 0);
    }
    sum = y;
  }
  final k = wet * rms(x) / rms(sum);
  final out = Float64List(x.length);
  for (var i = 0; i < x.length; i++) {
    out[i] = (x[i] + k * sum[i]).clamp(-.98, .98);
  }
  return out;
}

Float64List withNoise(Float64List x, double? snr, double level, math.Random r) {
  if (snr == null) return x;
  final p = pink(x.length, r);
  final k = level / math.pow(10, snr / 20) / rms(p);
  return Float64List.fromList([
    for (var i = 0; i < x.length; i++) (x[i] + k * p[i]).clamp(-.98, .98),
  ]);
}

class Cond {
  const Cond(
    this.name, {
    this.snr,
    this.vib = 0,
    this.hnr = 30,
    this.room = false,
  });
  final String name;
  final double? snr;
  final double vib, hnr;
  final bool room;
}

const conds = [
  Cond('clean'),
  Cond('SNR 20 dB', snr: 20),
  Cond('SNR 15 dB (gate)', snr: 15),
  Cond('SNR 10 dB', snr: 10),
  Cond('SNR 5 dB', snr: 5),
  Cond('SNR 0 dB', snr: 0),
  Cond('vibrato ±60c', vib: 60),
  Cond('breathy HNR 8 dB', hnr: 8),
  Cond('echoing room', room: true),
  Cond('echoing room + SNR 15', room: true, snr: 15),
  // Quiet rooms the gate lets through. Without them the only step above 20 dB
  // is digital silence between two notes, which no microphone records.
  Cond('quiet SNR 30 dB', snr: 30),
  Cond('quiet SNR 40 dB', snr: 40),
  Cond('echoing room + quiet SNR 30', room: true, snr: 30),
  Cond('echoing room + quiet SNR 40', room: true, snr: 40),
  Cond('breathy HNR 8 dB + quiet SNR 30', hnr: 8, snr: 30),
];

/// Cents away from the asked note; within 50 is a pass in the exercise.
const detunes = [0, 30, -30, 70, -70, 1200];

/// engine → [asked-right, found, passed of right, passed of wrong, wrong n,
/// summed |error|, errors over 50 cents]
Map<String, List<double>> runSingle(Cond c, int seed0) {
  final out = {for (final e in engines) e: List<double>.filled(7, 0)};
  var seed = seed0;
  for (var midi = 36; midi <= 80; midi += 4) {
    for (final vowel in vowels.keys) {
      for (final detune in detunes) {
        final r = math.Random(++seed);
        final target = hzOf(midi);
        final sung = target * math.pow(2, detune / 1200);
        var x = synthVoice(
          f0: sung,
          sr: 48000,
          seconds: 1.2,
          vowel: vowel,
          hnrDb: c.hnr,
          vibCents: c.vib,
          scoop: false,
          snrDb: null,
          rnd: r,
        );
        final level = rms(x);
        if (c.room) x = reverb(x, 48000);
        x = withNoise(x, c.snr, level, r);
        final right = detune.abs() <= 50;
        for (final e in analyzeAll(x, 48000).entries) {
          final s = out[e.key]!;
          final hz = lowerMedian(e.value);
          right ? s[0]++ : s[4]++;
          if (hz == null) continue;
          s[1]++;
          final error = centsOf(hz, sung).abs();
          error > 50 ? s[6]++ : s[5] += error;
          if (centsOf(hz, target).abs() <= 50) right ? s[2]++ : s[3]++;
        }
      }
    }
  }
  return out;
}

/// engine → [right melodies, passed, wrong melodies, passed, exact note count,
/// right melodies with a note sung twice in a row, passed]
Map<String, List<double>> runMelody(Cond c, int seed0) {
  const melodies = [
    [0, 2, 4],
    [0, 4, 7, 4],
    [0, 0, 7, 5, 4],
    [0, 2, 3, 5, 7, 5, 3, 0],
  ];
  final out = {for (final e in engines) e: List<double>.filled(7, 0)};
  var seed = seed0;
  for (final base in const [43, 48, 55, 60, 67, 72]) {
    for (final m in melodies) {
      for (final gapMs in const [0, 80, 200]) {
        // Without a gap a repeated note cannot be told from a long one.
        if (gapMs == 0 && m[0] == m[1]) continue;
        for (final wrong in const [false, true]) {
          final r = math.Random(++seed);
          final odd = r.nextInt(m.length);
          final shift = const [1, -1, 12][r.nextInt(3)];
          final parts = <Float64List>[];
          for (var i = 0; i < m.length; i++) {
            final midi = base + m[i] + (wrong && i == odd ? shift : 0);
            parts.add(
              synthVoice(
                f0: hzOf(midi),
                sr: 48000,
                seconds: .8 - gapMs / 1000,
                vowel: vowels.keys.elementAt(r.nextInt(3)),
                hnrDb: c.hnr,
                vibCents: c.vib,
                scoop: false,
                snrDb: null,
                rnd: r,
              ),
            );
            parts.add(Float64List(gapMs * 48));
          }
          final level = rms(parts.first);
          var x = Float64List.fromList([for (final p in parts) ...p]);
          if (c.room) x = reverb(x, 48000);
          x = withNoise(x, c.snr, level, r);
          for (final e in analyzeAll(x, 48000).entries) {
            final s = out[e.key]!;
            final notes = segmentsOf(e.value, 48000, x.length);
            final passed =
                notes.isNotEmpty &&
                PitchSequenceAligner.align(
                      reference: events([for (final n in m) hzOf(base + n)]),
                      response: events(notes),
                      source: MeasurementSource.synthetic,
                    ).wholeSequenceCorrect ==
                    true;
            wrong ? s[2]++ : s[0]++;
            if (passed) wrong ? s[3]++ : s[1]++;
            if (!wrong && notes.length == m.length) s[4]++;
            if (!wrong && m[0] == m[1]) {
              s[5]++;
              if (passed) s[6]++;
            }
          }
        }
      }
    }
  }
  return out;
}

List<double> segmentsOf(Frames frames, int sr, int length) => [
  for (final s in PitchSegmenter.segment(
    frames: frames,
    sampleRateHz: sr,
    sampleCount: length,
    provenance: const MeasurementProvenance(
      source: MeasurementSource.synthetic,
      analyzerVersion: 'engine-comparison',
    ),
  ).segments)
    s.frequencyHz,
];

List<SequencePitchEvent> events(List<double> hz) => [
  for (var i = 0; i < hz.length; i++)
    SequencePitchEvent(frequencyHz: hz[i], onsetMs: i * 800, durationMs: 600),
];

/// Nobody sings: share of frames (and of takes) in which a pitch was "heard".
Map<String, Map<String, (double, double)>> runNobody() {
  const takes = 20;
  final kinds = <String, Float64List Function(math.Random)>{
    for (final db in const [-45, -35, -25])
      'pink noise $db dB': (r) {
        final p = pink(72000, r);
        final k = math.pow(10, db / 20) / rms(p);
        return Float64List.fromList([for (final v in p) v * k]);
      },
    for (final db in const [-55, -45])
      '100 Hz hum $db dB + noise': (r) {
        final p = pink(72000, r);
        final level = math.pow(10, db / 20).toDouble();
        final k = level / 3 / rms(p);
        return Float64List.fromList([
          for (var i = 0; i < p.length; i++)
            level * math.sqrt2 * math.sin(2 * math.pi * 100 * i / 48000) +
                k * p[i],
        ]);
      },
  };
  return {
    for (final k in kinds.entries)
      k.key: () {
        final frames = {for (final e in engines) e: 0};
        final heard = {for (final e in engines) e: 0};
        final any = {for (final e in engines) e: 0};
        for (var t = 0; t < takes; t++) {
          for (final e in analyzeAll(
            k.value(math.Random(9000 + t)),
            48000,
          ).entries) {
            final n = e.value
                .where((f) => f.status == PitchFrameStatus.pitched)
                .length;
            frames[e.key] = frames[e.key]! + e.value.length;
            heard[e.key] = heard[e.key]! + n;
            if (n > 0) any[e.key] = any[e.key]! + 1;
          }
        }
        return {
          for (final e in engines)
            e: (100 * heard[e]! / frames[e]!, 100 * any[e]! / takes),
        };
      }(),
  };
}

/// One random learner: what the app answers today, whole path, real classes.
({
  String kind,
  bool passed,
  int asked,
  List<double> notes,
  String about,
  double? held,
})
mixTake(int seed) {
  final kind = seed.isEven
      ? Singing.right
      : Singing.values[1 + (seed ~/ 2) % (Singing.values.length - 1)];
  final take = singMelody(seed, kind);
  final notes = appNotes(take.pcm, 48000);
  final passed =
      notes.isNotEmpty &&
      PitchSequenceAligner.align(
            reference: events([for (final n in take.asked) hzOf(n)]),
            response: events(notes),
            source: MeasurementSource.synthetic,
          ).wholeSequenceCorrect ==
          true;
  // Every fourth take also holds one note, off by up to a quarter tone.
  double? held;
  if (seed % 4 == 0) {
    final r = math.Random(seed + 7);
    final midi = 40 + r.nextInt(45), cents = r.nextInt(81) - 40.0;
    final hz = RecordingPitchAnalyzer()
        .analyze(
          samples: singHeld(seed + 11, midi, cents).pcm,
          sampleRateHz: 48000,
        )
        .representativeFrequencyHz;
    held = hz == null
        ? double.infinity
        : centsOf(hz, hzOf(midi) * math.pow(2, cents / 1200)).abs();
  }
  return (
    kind: kind.name,
    passed: passed,
    asked: take.asked.length,
    notes: notes,
    about:
        '#$seed ${take.about} asked ${take.asked} sung ${[for (final m in take.sung) m.toStringAsFixed(1)].join(' ')}',
    held: held,
  );
}

/// The notes the app hears in a recording.
List<double> appNotes(Float64List x, int sr) => [
  for (final s in PitchSegmenter.fromRecording(
    RecordingPitchAnalyzer().analyze(
      samples: x,
      sampleRateHz: sr,
      source: MeasurementSource.synthetic,
    ),
  ).segments)
    s.frequencyHz,
];

/// Two cores stay free: the computer is somebody's.
final _workers = math.max(1, Platform.numberOfProcessors - 2);

Future<List<T>> _inParallel<T>(List<Future<T> Function()> jobs) async {
  final done = List<T?>.filled(jobs.length, null);
  var next = 0;
  await Future.wait([
    for (var w = 0; w < math.min(_workers, jobs.length); w++)
      () async {
        while (next < jobs.length) {
          final i = next++;
          done[i] = await jobs[i]();
        }
      }(),
  ]);
  return done.cast<T>();
}

/// [show] also prints every take the app got wrong.
Future<void> runMix(int takes, int seed, {bool show = false}) async {
  final cores = _workers;
  final parts = await Future.wait([
    for (var c = 0; c < cores; c++)
      Isolate.run(
        () => [
          for (var i = c; i < takes; i += cores) mixTake(1000000 * seed + i),
        ],
      ),
  ]);
  final all = [for (final p in parts) ...p];
  stdout.writeln(
    '## Random learners, app melodies (synthetic), seed $seed\n| sung | takes | passes | % |\n|---|---|---|---|',
  );
  for (final k in Singing.values) {
    final of = [
      for (final t in all)
        if (t.kind == k.name) t,
    ];
    final passed = of.where((t) => t.passed).length;
    stdout.writeln(
      '| ${k.name} | ${of.length} | $passed | ${of.isEmpty ? '-' : (100 * passed / of.length).toStringAsFixed(1)} |',
    );
  }
  final right = [
    for (final t in all)
      if (t.kind == Singing.right.name) t,
  ];
  stdout.writeln(
    '| right, too many notes heard | ${right.length} | ${right.where((t) => t.notes.length > t.asked).length} | |\n'
    '| right, too few notes heard | ${right.length} | ${right.where((t) => t.notes.length < t.asked).length} | |',
  );
  final held = [for (final t in all) ?t.held]..sort();
  stdout.writeln(
    '| held note, more than 50 cents off | ${held.length} | ${held.where((e) => e > 50).length} | |\n\n'
    'Held note: median error ${held[held.length ~/ 2].toStringAsFixed(1)}, 95th percentile ${held[held.length * 95 ~/ 100].toStringAsFixed(1)}, worst ${held.last.toStringAsFixed(1)} cents',
  );
  if (!show) return;
  for (final t in all) {
    if (t.passed != (t.kind == Singing.right.name)) {
      stdout.writeln(
        '${t.kind} ${t.about} heard ${[for (final hz in t.notes) (69 + 12 * math.log(hz / 440) / math.ln2).toStringAsFixed(1)].join(' ')}',
      );
    }
  }
}

/// Two engines over recordings nobody has labelled.
void compareFolder(String path) {
  final files =
      Directory(path)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.wav'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  if (files.isEmpty) {
    stderr.writeln('No .wav file in the folder');
    exitCode = 2;
    return;
  }
  stdout.writeln(
    '| file | frames loud enough | both | within 50c | octave apart | other | only YIN | only MPM .85 | notes YIN / MPM |\n'
    '|---|---|---|---|---|---|---|---|---|',
  );
  for (final file in files) {
    final name = file.uri.pathSegments.last;
    final Pcm16Wav wav;
    try {
      wav = Pcm16Wav.decode(file.readAsBytesSync());
    } on FormatException catch (e) {
      stdout.writeln('| $name | not read: ${e.message} |');
      continue;
    }
    final sr = wav.sampleRateHz;
    var loud = 0, both = 0, near = 0, octave = 0, other = 0;
    var onlyYin = 0, onlyMpm = 0, notesYin = 0, notesMpm = 0;
    // The app reads at most ten seconds at once.
    for (var at = 0; at < wav.samples.length; at += sr * 10) {
      final x = Float64List.fromList(
        wav.samples.sublist(at, math.min(wav.samples.length, at + sr * 10)),
      );
      final all = analyzeAll(x, sr);
      final yin = all[engines[0]]!, mpm = all[engines[2]]!;
      notesYin += segmentsOf(yin, sr, x.length).length;
      notesMpm += segmentsOf(mpm, sr, x.length).length;
      for (var i = 0; i < yin.length; i++) {
        final a = yin[i].frequencyHz, b = mpm[i].frequencyHz;
        if (yin[i].status == PitchFrameStatus.pitched ||
            yin[i].status == PitchFrameStatus.unreliable) {
          loud++;
        }
        if (a == null && b == null) continue;
        if (b == null) {
          onlyYin++;
        } else if (a == null) {
          onlyMpm++;
        } else {
          both++;
          final cents = centsOf(b, a).abs();
          if (cents <= 50) {
            near++;
          } else if ((cents - 1200 * (cents / 1200).round()).abs() <= 100 &&
              cents > 600) {
            octave++;
          } else {
            other++;
          }
        }
      }
    }
    stdout.writeln(
      '| $name | $loud | $both | $near | $octave | $other | $onlyYin | $onlyMpm | $notesYin / $notesMpm |',
    );
  }
}

Future<void> main(List<String> args) async {
  if (args.length == 2 && args.first == '--wav') {
    compareFolder(args.last);
    return;
  }
  if (args.length >= 4 && args[0] == '--mix' && args[2] == '--seed') {
    await runMix(int.parse(args[1]), int.parse(args[3]), show: args.length > 4);
    return;
  }
  String? only;
  var repeat = 1;
  for (var i = 0; i + 1 < args.length; i += 2) {
    if (args[i] == '--only') only = args[i + 1];
    if (args[i] == '--repeat') repeat = int.tryParse(args[i + 1]) ?? 0;
  }
  final chosen = [
    for (final (i, c) in conds.indexed)
      if (only == null || c.name.contains(only)) (i, c),
  ];
  if (args.length !=
          (only == null ? 0 : 2) + (args.contains('--repeat') ? 2 : 0) ||
      repeat < 1 ||
      repeat > 9 ||
      chosen.isEmpty) {
    stderr.writeln(
      'usage: engine_comparison [--only <part of a condition>] [--repeat 1-9]\n'
      '       engine_comparison --mix <takes> --seed <n> [--show]\n'
      '       engine_comparison --wav <folder>',
    );
    exitCode = 2;
    return;
  }

  /// Every set of takes has seeds of its own; set 0 is the plain run.
  Future<List<Map<String, List<double>>>> runAll(
    Map<String, List<double>> Function(Cond, int) run,
    int seed0,
  ) async {
    final sets = await _inParallel([
      for (final (i, c) in chosen)
        for (var k = 0; k < repeat; k++)
          () => Isolate.run(() => run(c, seed0 + 10000 * i + 1000 * k)),
    ]);
    return [
      for (var at = 0; at < sets.length; at += repeat)
        {
          for (final e in engines)
            e: [
              for (var v = 0; v < sets[at][e]!.length; v++)
                sets
                    .sublist(at, at + repeat)
                    .fold(0.0, (sum, set) => sum + set[e]![v]),
            ],
        },
    ];
  }

  String p(double v, double n) =>
      n == 0 ? '-' : (100 * v / n).toStringAsFixed(0);
  final single = await runAll(runSingle, 10000);
  stdout.writeln(
    '## One note (synthetic)\n| condition | engine | found % | right note passes % | wrong note passes % | off by >50c % | mean error c |\n|---|---|---|---|---|---|---|',
  );
  for (final (i, (_, c)) in chosen.indexed) {
    for (final e in engines) {
      final s = single[i][e]!;
      final clean = s[1] - s[6];
      stdout.writeln(
        '| ${c.name} | $e | ${p(s[1], s[0] + s[4])} | ${p(s[2], s[0])} | ${p(s[3], s[4])} | ${p(s[6], s[1])} | ${clean == 0 ? '-' : (s[5] / clean).toStringAsFixed(1)} |',
      );
    }
  }
  final melody = await runAll(runMelody, 500000);
  stdout.writeln(
    '\n## Melody through the segmenter and aligner (synthetic)\n| condition | engine | right melody passes % | wrong melody passes % | exact number of notes % | same note twice in a row passes % | no such note (as in the app) passes % |\n|---|---|---|---|---|---|---|',
  );
  for (final (i, (_, c)) in chosen.indexed) {
    for (final e in engines) {
      final s = melody[i][e]!;
      stdout.writeln(
        '| ${c.name} | $e | ${p(s[1], s[0])} | ${p(s[3], s[2])} | ${p(s[4], s[0])} | ${p(s[6], s[5])} | ${p(s[1] - s[6], s[0] - s[5])} |',
      );
    }
  }
  if (only != null) return;
  final nobody = await Isolate.run(runNobody);
  stdout.writeln(
    '\n## Nobody sings: false pitch, % of frames (% of takes)\n| sound | ${engines.join(' | ')} |\n|---|---|---|---|---|',
  );
  for (final k in nobody.entries) {
    stdout.writeln(
      '| ${k.key} | ${[for (final e in engines) '${k.value[e]!.$1.toStringAsFixed(1)} (${k.value[e]!.$2.toStringAsFixed(0)})'].join(' | ')} |',
    );
  }
}
