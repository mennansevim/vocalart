// KORO-DORTSES-01 slice 1: MIDI check, reading a take, and the trial score.
// All voices here are synthetic: they test the code, not its accuracy on
// people.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/audio/take_pitch_track.dart';
import 'package:resonia/choir/audio/wav_io.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/choir/domain/part_score.dart';
import 'package:resonia/choir/midi/midi_check.dart';
import 'package:resonia/choir/midi/midi_section.dart';
import 'package:resonia/choir/midi/part_renderer.dart';
import 'package:resonia/choir/midi/smf_reader.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';

import 'support/midi_file.dart';
import 'support/sung.dart';

const _map = {
  1: ChoirPart.soprano,
  2: ChoirPart.alto,
  3: ChoirPart.tenor,
  4: ChoirPart.bass,
};
const _synthetic = MeasurementProvenance(
  source: MeasurementSource.synthetic,
  analyzerVersion: 'test',
);

MidiFile _file(List<int> bytes) => readSmf(Uint8List.fromList(bytes));

List<PartNote> _notes(MidiFile file, ChoirPart part) => partNotes(
  file: file,
  section: MidiSection.of(file),
  trackParts: _map,
  part: part,
);

RenderedPart _scoredBacking(MidiFile file, ChoirPart part) => renderPart(
  file: file,
  section: MidiSection.of(file),
  trackParts: _map,
  mix: PartMix(
    ownPart: part,
    ownGain: 0,
    metronomeGain: 0.5,
    countInBars: 1,
    cueOwnPart: true,
  ),
);

PartScore _score(
  Sung voice,
  List<PartNote> notes,
  RenderedPart backing, {
  int lagMs = 0,
  bool delayUnknown = false,
}) {
  final wav = WavData(samples: voice.pcm, sampleRateHz: voice.rate);
  return scorePart(
    notes: notes,
    voice: trackVoice(
      wav,
      sectionStartSeconds:
          backing.countInSamples / backing.sampleRateHz + lagMs / 1000,
    ),
    bleed: hearsCountIn(wav, backing, lagMs),
    delayUnknown: delayUnknown,
    provenance: _synthetic,
  );
}

void main() {
  final file = _file(breathingSatb());

  group('MIDI check', () {
    test('finds the parts, their length and their first notes', () {
      final check = checkMidi(file: file, trackParts: _map);
      expect(check.parts.keys, ChoirPart.values);
      expect(check.parts[ChoirPart.bass]!.firstKey, 48);
      expect(check.parts[ChoirPart.bass]!.notes, 9);
      expect(check.parts.values.any((p) => p.looksOctaveHigh), isFalse);
      expect(check.long, isFalse);
      expect(check.lastMeasure, 6);
      expect(
        checkMidi(file: file, trackParts: _map, tempoFactor: 0.5).seconds,
        closeTo(check.seconds * 2, 1e-6),
      );
    });

    test('a tenor written an octave high is asked about, then lowered', () {
      final high = _file(
        midiOf({
          'Tenor': [(72, 960), (71, 960), (69, 960)],
        }),
      );
      const map = {1: ChoirPart.tenor};
      final asked = checkMidi(file: high, trackParts: map);
      expect(asked.parts[ChoirPart.tenor]!.looksOctaveHigh, isTrue);
      final low = octaveDown(high, map, {ChoirPart.tenor});
      final check = checkMidi(file: low, trackParts: map);
      expect(check.parts[ChoirPart.tenor]!.firstKey, 60);
      expect(check.parts[ChoirPart.tenor]!.looksOctaveHigh, isFalse);
    });

    test('two voices in one part are not measured; unison and legato are', () {
      final divided = _file(
        midiOf({
          'S1': [(72, 960), (76, 960), (74, 960)],
          'S2': [(72, 960), (72, 960), (null, 960)],
        }),
      );
      const map = {1: ChoirPart.soprano, 2: ChoirPart.soprano};
      final notes = partNotes(
        file: divided,
        section: MidiSection.of(divided),
        trackParts: map,
        part: ChoirPart.soprano,
      );
      expect(notes.map((n) => (n.key, n.divided)), [
        (72, false),
        (72, true),
        (76, true),
        (74, false),
      ]);

      final legato = _file(
        midiOf({
          'S1': [(72, 1000), (null, 920), (72, 960)],
          'S2': [(null, 960), (74, 1000)],
        }),
      );
      final tied = partNotes(
        file: legato,
        section: MidiSection.of(legato),
        trackParts: map,
        part: ChoirPart.soprano,
      );
      expect(tied.any((n) => n.divided), isFalse);
      expect(tied.first.end, closeTo(1.0, 1e-6));
    });

    test('short notes are counted ahead of the recording', () {
      final quick = _file(
        midiOf({
          'Bass': [(48, 120), (50, 120), (52, 960)],
        }),
      );
      final check = checkMidi(
        file: quick,
        trackParts: const {1: ChoirPart.bass},
      );
      expect(check.parts[ChoirPart.bass]!.shortNotes, 2);
    });
  });

  test('a passage no take could be scored in is known beforehand', () {
    PartCheck bass(List<(int?, int)> notes) => checkMidi(
      file: _file(midiOf({'Bass': notes})),
      trackParts: const {1: ChoirPart.bass},
    ).parts[ChoirPart.bass]!;
    final quick = bass([(48, 120), (50, 120), (52, 960), (50, 960)]);
    expect(quick.scorable, isFalse);
    final legato = bass([(48, 960), (50, 960), (52, 960)]);
    expect((legato.scorable, legato.delayReadable), (true, false));
    final breathing = bass([(48, 960), (null, 480), (52, 960)]);
    expect(breathing.delayReadable, isTrue);
  });

  test('the scored backing gives the first note, then the clicks', () {
    final backing = _scoredBacking(file, ChoirPart.bass);
    expect(
      backing.countInSamples / backing.sampleRateHz,
      closeTo(cueSeconds + 2, 0.001),
    );
    expect(backing.countInClicks.length, 4);
    final cue = trackVoice(
      WavData(
        samples: Int16List.sublistView(backing.samples, 0, 44100),
        sampleRateHz: 44100,
      ),
      sectionStartSeconds: 0,
    ).frames.map((f) => f.key).nonNulls.toList()..sort();
    expect(cue[cue.length ~/ 2], closeTo(48, 0.1));
  });

  for (final part in ChoirPart.values) {
    test('${part.name}: in tune is 100, and a cent count stays honest', () {
      final notes = _notes(file, part);
      final backing = _scoredBacking(file, part);
      final start = backing.countInSamples / 44100;
      final sung = Sung(start + 13)..line(notes, at: start);
      final score = _score(sung, notes, backing);
      expect(score.status, ScoreStatus.scored);
      expect(score.percent, 100);
      expect(score.expected, 9);
      expect(score.driftCents, inInclusiveRange(5, 30));

      double sharp(PartNote n, double cents) => n.key + cents / 100;
      final near = Sung(start + 13)
        ..line(notes, at: start, pitch: (_, n) => sharp(n, 40));
      expect(_score(near, notes, backing).percent, 100);
      final far = Sung(start + 13)
        ..line(notes, at: start, pitch: (_, n) => sharp(n, 60));
      expect(_score(far, notes, backing).percent, 0);
    });
  }

  group('a take with mistakes', () {
    final notes = _notes(file, ChoirPart.bass);
    final backing = _scoredBacking(file, ChoirPart.bass);
    final start = backing.countInSamples / 44100;

    test('names the wrong note, the octave and the missed one', () {
      final sung = Sung(start + 13)
        ..line(
          notes,
          at: start,
          pitch: (i, n) => switch (i) {
            1 => n.key - 2.0,
            3 => n.key + 12.0,
            5 => null,
            _ => n.key.toDouble(),
          },
        );
      final score = _score(sung, notes, backing);
      expect(score.notes[1].outcome, NoteOutcome.wrong);
      expect(score.notes[1].heard, closeTo(notes[1].key - 2, 0.2));
      expect(score.notes[3].outcome, NoteOutcome.octave);
      expect(score.notes[5].outcome, NoteOutcome.missed);
      expect((score.correct, score.measured), (6, 9));
      expect(score.percent, 67);
    });

    test('silence is not a zero', () {
      final score = _score(Sung(start + 13), notes, backing);
      expect(score.status, ScoreStatus.noVoice);
      expect(score.percent, isNull);
      expect(
        score.notes.every((n) => n.outcome == NoteOutcome.unmeasured),
        isTrue,
      );
    });

    test('stopping early gives no percentage', () {
      final sung = Sung(start + 6)..line(notes, at: start);
      final score = _score(sung, notes, backing);
      expect(score.status, ScoreStatus.stoppedEarly);
      expect(score.percent, isNull);
    });

    test('headphones that reach the microphone never give a percentage', () {
      // From loud to under the noise, and nobody sings.
      for (final gain in [0.5, 0.1, 0.03, 0.01, 0.003, 0.001, 0.0003]) {
        for (final delay in [0.0, 0.18]) {
          final silent = Sung(start + 13)
            ..add(backing.samples, at: delay, gain: gain);
          expect(
            _score(silent, notes, backing).percent,
            isNull,
            reason: 'gain $gain, delay $delay',
          );
        }
      }
      // Heard clearly behind a singer: not scored either.
      final sung = Sung(start + 13)
        ..add(backing.samples, at: 0.05, gain: 0.1)
        ..line(notes, at: start);
      expect(_score(sung, notes, backing).status, ScoreStatus.bleed);
    });

    test('humming the first note through the count-in is not bleed', () {
      final sung = Sung(start + 13)
        ..note(notes.first.key.toDouble(), 0.3, start - 0.4)
        ..line(notes, at: start);
      expect(_score(sung, notes, backing).percent, 100);
    });

    test('a constant delay is taken out, and only from the entries', () {
      final late = Sung(start + 13)..line(notes, at: start + 0.2);
      final score = _score(late, notes, backing, delayUnknown: true);
      expect(score.percent, 100);
      expect(score.entryOffsetMs, closeTo(200, 40));

      // Same delay, every note wrong: the offset is the same.
      final wrong = Sung(start + 13)
        ..line(notes, at: start + 0.2, pitch: (_, n) => n.key + 3.0);
      final bad = _score(wrong, notes, backing, delayUnknown: true);
      expect(bad.entryOffsetMs, closeTo(score.entryOffsetMs!, 15));
      expect(bad.percent, 0);
    });

    test('with an unknown delay and no agreeing entries nothing is scored', () {
      final one = notes.take(3).toList();
      final sung = Sung(start + 13)..line(one, at: start);
      expect(
        _score(sung, one, backing, delayUnknown: true).status,
        ScoreStatus.noAlignment,
      );
      expect(_score(sung, one, backing).percent, 100);
    });

    test('the recorder starting before playback moves nothing', () {
      final sung = Sung(start + 14)..line(notes, at: start + 0.35);
      expect(_score(sung, notes, backing, lagMs: 350).percent, 100);
    });

    test('it survives being stored', () {
      final sung = Sung(start + 13)..line(notes, at: start);
      final score = _score(sung, notes, backing);
      final back = PartScore.fromJson(score.toJson());
      expect(back.percent, score.percent);
      expect(back.measures.length, score.measures.length);
      expect(back.provenance.source, MeasurementSource.synthetic);
    });
  });

  test('notes too short or divided leave the count, then the score', () {
    final quick = _file(
      midiOf({
        'Bass': [for (var i = 0; i < 6; i++) (48 + i, i < 2 ? 120 : 960)],
      }),
    );
    final notes = partNotes(
      file: quick,
      section: MidiSection.of(quick),
      trackParts: const {1: ChoirPart.bass},
      part: ChoirPart.bass,
    );
    final sung = Sung(6)..line(notes, at: 0);
    final voice = trackVoice(
      WavData(samples: sung.pcm, sampleRateHz: 44100),
      sectionStartSeconds: 0,
    );
    PartScore run(List<PartNote> n) => scorePart(
      notes: n,
      voice: voice,
      bleed: false,
      delayUnknown: false,
      provenance: _synthetic,
    );
    expect(run(notes).status, ScoreStatus.notScorable);
    expect(canBeScored(notes), isFalse);
    final one = run(notes.sublist(1));
    expect((one.correct, one.measured, one.expected), (4, 4, 5));
    expect(one.percent, 100);
  });

  test('two minutes are read in reasonable time (a Mac figure)', () {
    final sung = Sung(120);
    for (var t = 0.0; t < 119; t += 1) {
      sung.note(48 + t % 7, t, t + 0.9);
    }
    final wav = WavData(samples: sung.pcm, sampleRateHz: 44100);
    final clock = Stopwatch()..start();
    final track = trackVoice(wav, sectionStartSeconds: 0);
    // ignore: avoid_print
    print('2 min read in ${clock.elapsedMilliseconds} ms');
    expect(track.frames.length, greaterThan(5900));
    expect(clock.elapsed, lessThan(const Duration(seconds: 20)));
  });
}
