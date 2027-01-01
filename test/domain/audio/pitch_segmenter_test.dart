import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/audio/pitch_segmenter.dart';
import 'package:resonia/domain/audio/pitch_deviation.dart';
import 'package:resonia/domain/audio/pitch_sequence_alignment.dart';
import 'package:resonia/domain/audio/recording_pitch_analyzer.dart';
import 'package:resonia/domain/audio/yin_pitch_frame_analyzer.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';

const provenance = MeasurementProvenance(
  source: MeasurementSource.synthetic,
  analyzerVersion: 'synthetic-trace',
);
SegmentationPitchFrame frame(
  int i,
  double? hz, {
  int? start,
  PitchFrameStatus? status,
}) => SegmentationPitchFrame(
  startSample: start ?? i * 400,
  sampleCount: 800,
  status:
      status ??
      (hz == null ? PitchFrameStatus.silence : PitchFrameStatus.pitched),
  frequencyHz: hz,
);
PitchSegmentationEvidence segment(
  List<SegmentationPitchFrame> frames, {
  int count = 8000,
}) => PitchSegmenter.segment(
  frames: frames,
  sampleRateHz: 8000,
  sampleCount: count,
  provenance: provenance,
);
void main() {
  test(
    'synthetic two-tone PCM reaches segments and symbolic alignment without scoring',
    () {
      List<double> tone(double hz) => List.generate(
        5600,
        (i) => 0.25 * math.sin(2 * math.pi * hz * i / 8000),
      );
      final recording = RecordingPitchAnalyzer().analyze(
        samples: [...tone(440), ...List<double>.filled(1600, 0), ...tone(660)],
        sampleRateHz: 8000,
        source: MeasurementSource.synthetic,
      );
      final segmented = PitchSegmenter.fromRecording(recording);
      expect(segmented.segments.length, 2);
      expect(segmented.segments.first.frequencyHz, closeTo(440, 2));
      // Use the existing frame regression's 15-cent bound, not a fixed Hz
      // distance whose musical meaning changes with register.
      expect(
        PitchDeviation(
          detectedHz: segmented.segments.last.frequencyHz,
          targetHz: 660,
        ).absoluteCents.abs(),
        lessThan(15),
      );
      final response = [
        for (final s in segmented.segments)
          SequencePitchEvent(
            frequencyHz: s.frequencyHz,
            onsetMs: (s.startSample * 1000 / 8000).round(),
            durationMs: ((s.endSample - s.startSample) * 1000 / 8000).floor(),
          ),
      ];
      final aligned = PitchSequenceAligner.align(
        reference: const [
          SequencePitchEvent(frequencyHz: 440, onsetMs: 0, durationMs: 700),
          SequencePitchEvent(frequencyHz: 660, onsetMs: 900, durationMs: 700),
        ],
        response: response,
        source: segmented.provenance.source,
      );
      expect(aligned.wholeSequenceCorrect, isTrue);
      expect(aligned.source, MeasurementSource.synthetic);
    },
  );
  test('stable periodic run uses raw median and explicit source', () {
    final r = segment([for (var i = 0; i < 6; i++) frame(i, 440)]);
    expect(r.status, PitchSegmentationStatus.candidatesObserved);
    expect(r.segments.single.frequencyHz, 440);
    expect(r.segments.single.startSample, 400);
    expect(r.segments.single.endSample, 2400);
    expect(r.provenance.source, MeasurementSource.synthetic);
    expect(r.provenance.analyzerVersion, contains(PitchSegmenter.version));
  });
  test('pitch changes preserve order and octave rather than fold', () {
    final r = segment([
      for (var i = 0; i < 18; i++)
        frame(
          i,
          i < 6
              ? 440
              : i < 12
              ? 880
              : 440,
        ),
    ]);
    expect(r.segments.map((s) => s.frequencyHz), [440, 880, 440]);
    for (var i = 1; i < r.segments.length; i++) {
      expect(
        r.segments[i].startSample,
        greaterThanOrEqualTo(r.segments[i - 1].endSample),
      );
    }
  });
  test('silence separates repeated notes', () {
    final r = segment([
      for (var i = 0; i < 13; i++) frame(i, i == 6 ? null : 440),
    ]);
    expect(r.segments.length, 2);
    expect(r.nonPitchedFrameIndices, [6]);
  });
  test('unreliable and clipped windows are never bridged', () {
    for (final status in [
      PitchFrameStatus.unreliable,
      PitchFrameStatus.clipped,
    ]) {
      final r = segment([
        for (var i = 0; i < 13; i++)
          frame(i, i == 6 ? null : 440, status: i == 6 ? status : null),
      ]);
      expect(r.segments.length, 2);
      expect(r.nonPitchedFrameIndices, [6]);
    }
  });
  test(
    'short octave spike is audited not silently treated as correct note',
    () {
      final r = segment([
        for (var i = 0; i < 13; i++) frame(i, i == 6 ? 880 : 440),
      ]);
      expect(r.discardedFrameIndices, [6]);
      expect(r.segments.length, 2);
    },
  );
  test('short run is unmeasured candidate, not zero student score', () {
    final r = segment([for (var i = 0; i < 3; i++) frame(i, 440)]);
    expect(r.status, PitchSegmentationStatus.noCandidates);
    expect(r.discardedFrameIndices, [0, 1, 2]);
  });
  test('window overlap does not multiply observed duration', () {
    final r = segment([for (var i = 0; i < 4; i++) frame(i, 440)]);
    expect(r.segments, isEmpty); // 150ms center span, not 4 * 100ms.
  });
  test('uncovered gap is not represented as sustained pitch', () {
    final r = segment([
      for (var i = 0; i < 6; i++) frame(i, 440),
      for (var i = 0; i < 6; i++) frame(i, 440, start: 5000 + i * 400),
    ], count: 9000);
    expect(r.segments.length, 2);
    expect(r.segments.first.endSample, 2400);
    expect(r.segments.last.startSample, 5400);
  });
  test('invalid late frame rejects clean prefix', () {
    for (final bad in [
      frame(6, double.nan),
      frame(6, 0),
      frame(6, 2200),
      frame(6, null, status: PitchFrameStatus.invalidInput),
      frame(6, 440, status: PitchFrameStatus.silence),
    ]) {
      final r = segment([for (var i = 0; i < 6; i++) frame(i, 440), bad]);
      expect(r.status, PitchSegmentationStatus.invalidInput);
      expect(r.segments, isEmpty);
    }
  });
  test('bounds and chronology reject malformed timeline', () {
    expect(
      segment([frame(0, 440), frame(0, 440)]).status,
      PitchSegmentationStatus.invalidInput,
    );
    expect(
      segment([frame(0, 440, start: -1)]).status,
      PitchSegmentationStatus.invalidInput,
    );
    expect(
      segment([frame(0, 440)], count: 799).status,
      PitchSegmentationStatus.invalidInput,
    );
    expect(
      segment([for (var i = 0; i < 513; i++) frame(i, 440)]).status,
      PitchSegmentationStatus.invalidInput,
    );
    expect(segment([]).status, PitchSegmentationStatus.noCandidates);
  });
  test('slow pitch drift cannot chain through adjacent tolerance', () {
    final r = segment([
      for (var i = 0; i < 12; i++)
        frame(i, 440 * math.pow(2, i * 20 / 1200).toDouble()),
    ]);
    expect(r.segments, isEmpty);
    expect(r.discardedFrameIndices.length, 12);
  });
  test(
    'recording DSP adapter works with synthetic PCM and immutable evidence',
    () {
      final samples = List.generate(
        8000,
        (i) => 0.25 * math.sin(2 * math.pi * 440 * i / 8000),
      );
      final recording = RecordingPitchAnalyzer().analyze(
        samples: samples,
        sampleRateHz: 8000,
        source: MeasurementSource.synthetic,
      );
      final r = PitchSegmenter.fromRecording(recording);
      expect(r.status, PitchSegmentationStatus.candidatesObserved);
      expect(r.segments.single.frequencyHz, closeTo(440, 2));
      expect(() => r.segments.clear(), throwsUnsupportedError);
      expect(
        () => r.segments.single.frameIndices.clear(),
        throwsUnsupportedError,
      );
      expect(() => r.discardedFrameIndices.add(1), throwsUnsupportedError);
      final silence = RecordingPitchAnalyzer().analyze(
        samples: List.filled(8000, 0),
        sampleRateHz: 8000,
      );
      expect(
        PitchSegmenter.fromRecording(silence).status,
        PitchSegmentationStatus.noCandidates,
      );
      final invalid = RecordingPitchAnalyzer().analyze(
        samples: [double.nan],
        sampleRateHz: 8000,
      );
      expect(
        PitchSegmenter.fromRecording(invalid).status,
        PitchSegmentationStatus.invalidInput,
      );
    },
  );

  group('a sung note', () {
    double hz(double midi) => 440 * math.pow(2, (midi - 69) / 12).toDouble();
    double midi(DiagnosticPitchSegment s) =>
        69 + 12 * math.log(s.frequencyHz / 440) / math.ln2;
    // Windows as the recorder cuts them: half overlapping, with their level.
    SegmentationPitchFrame sung(int i, double? note, {double quietest = -20}) =>
        SegmentationPitchFrame(
          startSample: i * 400,
          sampleCount: 800,
          status: note == null
              ? PitchFrameStatus.unreliable
              : PitchFrameStatus.pitched,
          frequencyHz: note == null ? null : hz(note),
          levelDb: -20,
          quietestDb: quietest,
        );

    test('with a wide vibrato is one note at its centre', () {
      final result = segment([
        for (var i = 0; i < 14; i++)
          sung(i, 60 + .8 * math.sin(2 * math.pi * i / 4 + .4)),
      ]);
      expect(result.segments, hasLength(1));
      expect(midi(result.segments.single), closeTo(60, .1));
    });

    test('keeps its pitch when the voice scoops up into it', () {
      final result = segment([
        for (final (i, v) in [
          58.4, 59.1, 59.7, 60.0, 60.0, 60.1, 60.0, 59.9, 60.0, 60.0, //
        ].indexed)
          sung(i, v),
      ]);
      expect(result.segments, hasLength(1));
      expect(midi(result.segments.single), closeTo(60, .1));
    });

    test('a semitone away from the last stays a note of its own', () {
      // Sung narrow: 60 cents apart, without a rest between them.
      final result = segment([
        for (var i = 0; i < 16; i++) sung(i, i < 8 ? 60.2 : 60.8),
      ]);
      expect(result.segments.map(midi), [closeTo(60.2, .1), closeTo(60.8, .1)]);
    });

    test('sung very narrow is still two notes when both are steady', () {
      List<SegmentationPitchFrame> take(double swing) => [
        for (var i = 0; i < 28; i++)
          sung(
            i,
            (i < 14 ? 60.25 : 60.73) +
                swing * math.sin(2 * math.pi * i / 4 + .4),
          ),
      ];
      expect(segment(take(0), count: 16000).segments, hasLength(2));
      // The same distance inside a wide vibrato is no second note.
      expect(segment(take(.7), count: 16000).segments, hasLength(1));
    });

    test('sung again after a short rest is two notes', () {
      List<SegmentationPitchFrame> take(double quietest) => [
        for (var i = 0; i < 15; i++)
          sung(i, 60, quietest: i == 7 ? quietest : -20),
      ];
      expect(segment(take(-45)).segments, hasLength(2));
      expect(segment(take(-24)).segments, hasLength(1));
    });

    test('sung again in a noisy room is two notes', () {
      // Noise fills the rest: it falls by 8 dB only, but the pitch is gone.
      List<SegmentationPitchFrame> take(double? inRest) => [
        for (var i = 0; i < 15; i++)
          i == 7 ? sung(i, inRest, quietest: -28) : sung(i, 60),
      ];
      expect(segment(take(null)).segments, hasLength(2));
      expect(segment(take(60)).segments, hasLength(1));
    });

    test('goes on through a breath only when the sound is seen to go on', () {
      final heard = segment([
        for (var i = 0; i < 15; i++) sung(i, i == 7 ? null : 60),
      ]);
      expect(heard.segments, hasLength(1));
      expect(heard.nonPitchedFrameIndices, [7]);
      // The same windows without a level: nothing says it is one note.
      final unknown = segment([
        for (var i = 0; i < 15; i++)
          frame(
            i,
            i == 7 ? null : hz(60),
            status: i == 7 ? PitchFrameStatus.unreliable : null,
          ),
      ]);
      expect(unknown.segments, hasLength(2));
    });
  });
}
