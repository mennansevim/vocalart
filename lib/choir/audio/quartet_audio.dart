import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import '../../domain/models/measurement_provenance.dart';
import '../domain/choir.dart';
import '../domain/part_score.dart';
import '../domain/quartet.dart';
import '../midi/midi_check.dart';
import '../midi/midi_section.dart';
import '../midi/part_renderer.dart';
import '../midi/smf_reader.dart';
import 'stem_mixer.dart';
import 'take_pitch_track.dart';
import 'wav_io.dart';

/// The music of one session: its own copy of the MIDI and how to read it.
/// Plain data for the isolates; every function here works off the UI thread
/// from the same corrected file, so what is played, sung over and compared
/// can never drift apart.
class QuartetMusic {
  const QuartetMusic({
    required this.midi,
    required this.trackParts,
    required this.octaveDown,
    required this.from,
    required this.to,
    required this.tempoFactor,
  });

  factory QuartetMusic.of(QuartetSession s, Uint8List midi) => QuartetMusic(
    midi: midi,
    trackParts: s.trackParts,
    octaveDown: s.octaveDown,
    from: s.fromMeasure,
    to: s.toMeasure,
    tempoFactor: s.tempo / 100,
  );

  final Uint8List midi;
  final Map<int, ChoirPart> trackParts;
  final Set<ChoirPart> octaveDown;
  final int from;
  final int to;
  final double tempoFactor;

  MidiFile _file() => _corrected(readSmf(midi), trackParts, octaveDown);
}

MidiFile _corrected(
  MidiFile file,
  Map<int, ChoirPart> map,
  Set<ChoirPart> parts,
) => octaveDown(file, map, parts);

/// What the player shows: when each measure starts, and how long it lasts.
class QuartetTimes {
  const QuartetTimes(this.measures, this.samples);

  /// (measure number, start in seconds).
  final List<(int, double)> measures;

  /// Length of every stem and mix at [choirSampleRateHz].
  final int samples;

  double get seconds => samples / choirSampleRateHz;

  int measureAt(double seconds) {
    var current = measures.first.$1;
    for (final (m, at) in measures) {
      if (at > seconds + 0.02) break;
      current = m;
    }
    return current;
  }
}

Future<MidiCheck> checkQuartetMidi(
  Uint8List midi,
  Map<int, ChoirPart> trackParts,
  Set<ChoirPart> octaveDownParts, {
  int? from,
  int? to,
  required double tempoFactor,
}) => Isolate.run(
  () => checkMidi(
    file: _corrected(readSmf(midi), trackParts, octaveDownParts),
    trackParts: trackParts,
    from: from,
    to: to,
    tempoFactor: tempoFactor,
  ),
);

/// What the singer hears. For a scored take their own part is silent but
/// for its first note; a guided take plays it and is never scored.
Future<RenderedPart> renderBacking(
  QuartetMusic music,
  ChoirPart part, {
  required bool guided,
}) => Isolate.run(() {
  final file = music._file();
  return renderPart(
    file: file,
    section: MidiSection.of(file, from: music.from, to: music.to),
    trackParts: music.trackParts,
    mix: PartMix(
      ownPart: part,
      ownGain: guided ? 1 : 0,
      metronomeGain: 0.5,
      tempoFactor: music.tempoFactor,
      countInBars: 1,
      cueOwnPart: !guided,
    ),
  );
});

/// Writes [part]'s first note to [out], to check the octave by ear.
Future<void> writeFirstNote(QuartetMusic music, ChoirPart part, String out) =>
    Isolate.run(() {
      final file = music._file();
      final cue = renderPart(
        file: file,
        section: MidiSection.of(file, from: music.from, to: music.to),
        trackParts: music.trackParts,
        mix: PartMix(
          ownPart: part,
          ownGain: 0,
          othersGain: 0,
          cueOwnPart: true,
        ),
      );
      final samples = Int16List.sublistView(cue.samples, 0, cue.countInSamples);
      File(out).writeAsBytesSync(encodeWav(samples, cue.sampleRateHz));
    });

/// The seconds into the dry voice at which the section starts.
double sectionLead(RenderedPart backing, int lagMs) =>
    backing.countInSamples / backing.sampleRateHz + lagMs / 1000;

/// Compares the dry voice at [vocalPath] with the part's notes.
Future<PartScore> scoreTake({
  required QuartetMusic music,
  required ChoirPart part,
  required String vocalPath,
  required RenderedPart backing,
  required int lagMs,
  required bool delayUnknown,
  MeasurementSource source = MeasurementSource.microphone,
}) => Isolate.run(() {
  final file = music._file();
  final vocal = readWav(File(vocalPath).readAsBytesSync());
  return scorePart(
    notes: partNotes(
      file: file,
      section: MidiSection.of(file, from: music.from, to: music.to),
      trackParts: music.trackParts,
      part: part,
      tempoFactor: music.tempoFactor,
    ),
    voice: trackVoice(vocal, sectionStartSeconds: sectionLead(backing, lagMs)),
    bleed: hearsCountIn(vocal, backing, lagMs),
    delayUnknown: delayUnknown,
    provenance: MeasurementProvenance(
      source: source,
      analyzerVersion: '$partScoreVersion/$takePitchVersion',
    ),
  );
});

/// The MIDI sound of each of [parts], one file each in [dir], and the
/// session's clock.
Future<(Map<ChoirPart, String>, QuartetTimes)> renderMidiStems(
  QuartetMusic music,
  Set<ChoirPart> parts,
  String dir,
) => Isolate.run(() {
  final file = music._file();
  final section = MidiSection.of(file, from: music.from, to: music.to);
  final paths = <ChoirPart, String>{};
  for (final part in parts) {
    final out = renderPart(
      file: file,
      section: section,
      trackParts: music.trackParts,
      mix: PartMix(
        ownPart: part,
        othersGain: 0,
        tempoFactor: music.tempoFactor,
      ),
    );
    final path = '$dir/midi-${part.name}.wav';
    File(path).writeAsBytesSync(encodeWav(out.samples, out.sampleRateHz));
    paths[part] = path;
  }
  final starts = file.measureStarts();
  final origin = file.secondsAt(section.startTick);
  double at(int tick) => (file.secondsAt(tick) - origin) / music.tempoFactor;
  return (
    paths,
    QuartetTimes([
      for (var m = section.fromMeasure; m <= section.toMeasure; m++)
        (m, at(starts[m - 1])),
    ], ((at(section.endTick) + 0.6) * choirSampleRateHz).ceil()),
  );
});

/// Writes the mix of [stems] to [out]; returns its outline for the strip.
Future<List<double>> writeMix(
  List<Stem> stems,
  int samples,
  String out,
  int bars,
) => Isolate.run(() {
  final mixed = mixStems(
    stems,
    length: samples,
    sampleRateHz: choirSampleRateHz,
  );
  File(out).writeAsBytesSync(encodeWav(mixed, choirSampleRateHz));
  return wavePeaks(mixed, bars);
});

/// A stretch of one voice, to hear a single measure of it.
Future<void> writeClip(
  Stem stem,
  double fromSeconds,
  double toSeconds,
  String out,
) => Isolate.run(() {
  final mixed = mixStems(
    [
      Stem(
        path: stem.path,
        leadSeconds: stem.leadSeconds + fromSeconds,
        shiftMs: stem.shiftMs,
      ),
    ],
    length: ((toSeconds - fromSeconds) * choirSampleRateHz).round(),
    sampleRateHz: choirSampleRateHz,
  );
  File(out).writeAsBytesSync(encodeWav(mixed, choirSampleRateHz));
});
