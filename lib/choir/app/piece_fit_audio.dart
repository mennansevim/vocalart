import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import '../audio/wav_io.dart';
import '../data/choir_store.dart';
import '../domain/assignment.dart';
import '../domain/choir.dart';
import '../domain/choir_identity.dart';
import '../midi/choir_voice.dart';
import '../midi/midi_section.dart';
import '../midi/piece_fit.dart';
import '../midi/smf_reader.dart';

/// Reads how [midi] sits with [singers], off the UI thread.
Future<PieceFit> readFit({
  required ChoirStore store,
  required ReferenceAsset midi,
  required List<RosterSinger> singers,
  required Set<ChoirPart>? octaves,
  int shift = 0,
}) async {
  final bytes = await File(await store.ensureMedia(midi.id)).readAsBytes();
  return _fitOff(bytes, midi.trackParts, singers, octaves, shift);
}

/// The made-up choir singing [bars] (or everything) as a WAV, and its length.
Future<(Uint8List, Duration)> renderFit({
  required ChoirStore store,
  required ReferenceAsset midi,
  required List<ChoirVoice> voices,
  required Set<ChoirPart> octaves,
  required int shift,
  (int, int)? bars,
}) async {
  final bytes = await File(await store.ensureMedia(midi.id)).readAsBytes();
  return _renderOff(bytes, midi.trackParts, voices, octaves, shift, bars);
}

// Top level on purpose: a closure above would capture the store and fail at
// the isolate boundary.
Future<PieceFit> _fitOff(
  Uint8List bytes,
  Map<int, ChoirPart> parts,
  List<RosterSinger> singers,
  Set<ChoirPart>? octaves,
  int shift,
) => Isolate.run(
  () => fitPiece(
    file: readSmf(bytes),
    trackParts: parts,
    singers: singers,
    octaves: octaves,
    shift: shift,
  ),
);

Future<(Uint8List, Duration)> _renderOff(
  Uint8List bytes,
  Map<int, ChoirPart> parts,
  List<ChoirVoice> voices,
  Set<ChoirPart> octaves,
  int shift,
  (int, int)? bars,
) => Isolate.run(() {
  final file = readSmf(bytes);
  final sound = renderChoir(
    file: file,
    section: MidiSection.of(file, from: bars?.$1, to: bars?.$2),
    trackParts: parts,
    voices: voices,
    octaves: octaves,
    shift: shift,
  );
  return (encodeWav(sound.samples, sound.sampleRateHz), sound.duration);
});
