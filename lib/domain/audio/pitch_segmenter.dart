import 'dart:math' as math;

import '../models/measurement_provenance.dart';
import 'recording_pitch_analyzer.dart';
import 'yin_pitch_frame_analyzer.dart';

/// A diagnostic window, not a voice event. Private DSP types stay immutable.
class SegmentationPitchFrame {
  const SegmentationPitchFrame({
    required this.startSample,
    required this.sampleCount,
    required this.status,
    this.frequencyHz,
    this.levelDb,
    this.quietestDb,
  });
  final int startSample, sampleCount;
  final PitchFrameStatus status;
  final double? frequencyHz;

  /// Level of the window and of its quietest moment. Without them a window
  /// that is not pitched always ends the note.
  final double? levelDb, quietestDb;
}

enum PitchSegmentationStatus { invalidInput, noCandidates, candidatesObserved }

class DiagnosticPitchSegment {
  DiagnosticPitchSegment._({
    required this.startSample,
    required this.endSample,
    required this.frequencyHz,
    required List<int> frameIndices,
  }) : frameIndices = List.unmodifiable(frameIndices);
  final int startSample, endSample;
  final double frequencyHz;
  final List<int> frameIndices;
}

/// No VAD, note identity, duration accuracy, exercise result or memory score.
/// Boundaries are window-center estimates, not measured acoustic onsets.
class PitchSegmentationEvidence {
  PitchSegmentationEvidence._({
    required this.status,
    required this.sampleRateHz,
    required this.sampleCount,
    required this.provenance,
    required List<DiagnosticPitchSegment> segments,
    required List<int> discardedFrameIndices,
    required List<int> nonPitchedFrameIndices,
  }) : segments = List.unmodifiable(segments),
       discardedFrameIndices = List.unmodifiable(discardedFrameIndices),
       nonPitchedFrameIndices = List.unmodifiable(nonPitchedFrameIndices);
  final PitchSegmentationStatus status;
  final int sampleRateHz, sampleCount;
  final MeasurementProvenance provenance;
  final List<DiagnosticPitchSegment> segments;
  final List<int> discardedFrameIndices, nonPitchedFrameIndices;
}

/// CORE-03b experimental target-independent segmentation of periodic frames.
///
/// A note is a stretch in which the pitch keeps to one level: a vibrato swings
/// around it, a slide into it is short. The levels are those that explain the
/// whole stretch most simply, each new one having to pay for itself. A rest or
/// a dip in loudness ends a note even where the pitch stays.
///
/// No octave folding, no target fitting. A window without a pitch is passed
/// over only when the sound goes on through it; windows left out of a note are
/// explicitly retained as discarded-frame evidence.
class PitchSegmenter {
  const PitchSegmenter._();
  static const version = 'pitch-segment-diagnostic-2/defaults-2';
  static const minFrames = 3;
  static const minDurationMs = 200;

  /// A window further than this from its note's level is no part of it.
  static const outlierCents = 100.0;

  /// What one more note costs, in squared cents of misfit summed over windows.
  static const noteCost = 9000.0;

  /// A level that moves by more than this from end to end is a slide, and so
  /// is a shorter one that moves this fast.
  static const maxDriftCents = 100.0;
  static const maxDriftCentsPerSecond = 300.0;

  /// Two levels closer than this with no rest between them are one note. In a
  /// vibrato two swings may lie further apart: there it is as far as both of
  /// them swing, up to [swingingNoteCents]. So is a piece shorter than
  /// [scoopSeconds] within [scoopCents] of a note: the way into it. Neighbours
  /// in a melody lie 50 cents apart even when sung narrow.
  static const sameNoteCents = 35.0;
  static const swingingNoteCents = 50.0;
  static const scoopCents = 75.0;
  static const scoopSeconds = 0.3;

  /// How far the sound must fall, against both sides, to part two notes.
  /// In a room with noise it cannot fall as far, but the pitch goes with it:
  /// where a window has none, a smaller dip is a rest too.
  static const restDb = 12.0;
  static const unpitchedRestDb = 5.0;

  /// Windows without a pitch that one breath may hide.
  static const maxHiddenFrames = 2;

  static PitchSegmentationEvidence fromRecording(
    RecordingPitchEvidence evidence,
  ) {
    if (evidence.status == RecordingPitchStatus.invalidInput) {
      return _report(
        PitchSegmentationStatus.invalidInput,
        evidence.sampleRateHz,
        evidence.sampleCount,
        evidence.provenance,
        const [],
        const [],
        const [],
      );
    }
    return segment(
      frames: [
        for (final f in evidence.frames)
          SegmentationPitchFrame(
            startSample: f.startSample,
            sampleCount: f.sampleCount,
            status: f.estimate.status,
            frequencyHz: f.estimate.frequencyHz,
            levelDb: f.estimate.rmsDb,
            quietestDb: f.quietestDb,
          ),
      ],
      sampleRateHz: evidence.sampleRateHz,
      sampleCount: evidence.sampleCount,
      provenance: evidence.provenance,
    );
  }

  static PitchSegmentationEvidence segment({
    required List<SegmentationPitchFrame> frames,
    required int sampleRateHz,
    required int sampleCount,
    required MeasurementProvenance provenance,
  }) {
    PitchSegmentationEvidence invalid() => _report(
      PitchSegmentationStatus.invalidInput,
      sampleRateHz,
      sampleCount,
      provenance,
      const [],
      const [],
      const [],
    );
    if (sampleRateHz < 8000 ||
        sampleRateHz > 48000 ||
        sampleCount < 0 ||
        sampleCount > sampleRateHz * 10 ||
        frames.length > RecordingPitchAnalyzer.maxFrames) {
      return invalid();
    }
    final centers = <int>[];
    var previousStart = -1, previousCenter = -1;
    for (final f in frames) {
      final center = f.startSample + f.sampleCount ~/ 2;
      if (f.startSample < 0 ||
          f.startSample <= previousStart ||
          f.sampleCount < 2 ||
          f.sampleCount > YinPitchFrameAnalyzer.maxFrameSamples ||
          f.startSample + f.sampleCount > sampleCount ||
          center <= previousCenter ||
          (f.status == PitchFrameStatus.pitched &&
              (f.frequencyHz == null ||
                  !f.frequencyHz!.isFinite ||
                  f.frequencyHz! < 50 ||
                  f.frequencyHz! > 2000)) ||
          (f.status != PitchFrameStatus.pitched && f.frequencyHz != null) ||
          f.status == PitchFrameStatus.invalidInput) {
        return invalid();
      }
      centers.add(center);
      previousStart = f.startSample;
      previousCenter = center;
    }
    final segments = <DiagnosticPitchSegment>[];
    final discarded = <int>[], nonPitched = <int>[];
    bool gapBefore(int i) =>
        frames[i].startSample >
        frames[i - 1].startSample + frames[i - 1].sampleCount;
    int startOf(int i) => i == 0 || gapBefore(i)
        ? centers[i]
        : (centers[i - 1] + centers[i]) ~/ 2;
    // Conservative endpoints: never extend beyond the final observed center.
    int endOf(int i) => i + 1 == centers.length || gapBefore(i + 1)
        ? centers[i]
        : (centers[i] + centers[i + 1]) ~/ 2;

    void addNotes(List<int> stretch) {
      final cents = [
        for (final i in stretch)
          1200 * math.log(frames[i].frequencyHz!) / math.ln2,
      ];
      final used = <int>{};
      for (final (from, to) in _levels(
        cents,
        seconds: (a, b) =>
            (endOf(stretch[b - 1]) - startOf(stretch[a])) / sampleRateHz,
      )) {
        final level = _level(cents.sublist(from, to)..sort());
        final own = [
          for (var k = from; k < to; k++)
            if ((cents[k] - level).abs() <= outlierCents) k,
        ];
        if (own.length < minFrames ||
            _slides(
              [for (final k in own) cents[k]],
              seconds:
                  (centers[stretch[own.last]] - centers[stretch[own.first]]) /
                  sampleRateHz,
            )) {
          continue;
        }
        final indices = [for (final k in own) stretch[k]];
        used.addAll(indices);
        segments.add(
          DiagnosticPitchSegment._(
            startSample: startOf(indices.first),
            endSample: endOf(indices.last),
            frequencyHz:
                frames[indices.first].frequencyHz! *
                math.pow(2, _centre(own.map((k) => cents[k]).toList()) / 1200),
            frameIndices: indices,
          ),
        );
      }
      discarded.addAll(stretch.where((i) => !used.contains(i)));
    }

    var stretch = <int>[];
    void flush() {
      if (stretch.isNotEmpty) addNotes(stretch);
      stretch = [];
    }

    for (var i = 0; i < frames.length; i++) {
      // Missing window coverage is also a hard boundary, not inferred sustain.
      if (i > 0 && gapBefore(i)) flush();
      if (frames[i].status != PitchFrameStatus.pitched) {
        nonPitched.add(i);
        if (!_soundsOn(frames, i)) flush();
        continue;
      }
      if (_restsAt(frames, i) || _strayWithoutLevel(frames, i)) {
        flush();
        discarded.add(i);
        continue;
      }
      stretch.add(i);
    }
    flush();
    discarded.sort();
    return _report(
      segments.isEmpty
          ? PitchSegmentationStatus.noCandidates
          : PitchSegmentationStatus.candidatesObserved,
      sampleRateHz,
      sampleCount,
      provenance,
      segments,
      discarded,
      nonPitched,
    );
  }

  /// Whether the sound goes on through window [i], which has no pitch.
  static bool _soundsOn(List<SegmentationPitchFrame> frames, int i) {
    if (frames[i].status != PitchFrameStatus.unreliable) return false;
    var a = i, b = i;
    while (a > 0 && frames[a].status == PitchFrameStatus.unreliable) {
      a--;
    }
    while (b + 1 < frames.length &&
        frames[b].status == PitchFrameStatus.unreliable) {
      b++;
    }
    return b - a - 1 <= maxHiddenFrames &&
        frames[a].status == PitchFrameStatus.pitched &&
        frames[b].status == PitchFrameStatus.pitched &&
        frames[i].levelDb != null &&
        !_restsAt(frames, i);
  }

  /// Whether the loudness dips in window [i], against both sides of it.
  static bool _restsAt(List<SegmentationPitchFrame> frames, int i) {
    final quiet = frames[i].quietestDb;
    if (quiet == null) return false;
    double? loudest(int from, int to) {
      double? most;
      for (var k = math.max(0, from); k < math.min(frames.length, to); k++) {
        final level = frames[k].levelDb;
        if (level != null && (most == null || level > most)) most = level;
      }
      return most;
    }

    const reach = 4;
    final before = loudest(i - reach, i), after = loudest(i + 1, i + 1 + reach);
    return before != null &&
        after != null &&
        math.min(before, after) - quiet >=
            (frames[i].status == PitchFrameStatus.pitched
                ? restDb
                : unpitchedRestDb);
  }

  /// A lone window far from both neighbours, of which no level is known: it
  /// cannot be told whether the note goes on.
  static bool _strayWithoutLevel(List<SegmentationPitchFrame> frames, int i) {
    if (frames[i].levelDb != null || i == 0 || i + 1 == frames.length) {
      return false;
    }
    final a = frames[i - 1].frequencyHz, b = frames[i + 1].frequencyHz;
    if (a == null || b == null) return false;
    double away(double hz) =>
        (1200 * math.log(frames[i].frequencyHz! / hz) / math.ln2).abs();
    return away(a) > outlierCents && away(b) > outlierCents;
  }

  /// The stretches of [cents] that keep to a level, cheapest explanation
  /// first found by dynamic programming. Every window either belongs to a level
  /// (and costs the square of its distance from it, up to [outlierCents]) or to
  /// none.
  static List<(int, int)> _levels(
    List<double> cents, {
    required double Function(int from, int to) seconds,
  }) {
    final n = cents.length;
    final cost = List.filled(n + 1, double.infinity)..[0] = 0;
    final from = List.filled(n + 1, 0);
    final level = List.filled(n + 1, false);
    for (var a = 0; a < n; a++) {
      if (cost[a] + _outlierCost < cost[a + 1]) {
        cost[a + 1] = cost[a] + _outlierCost;
        from[a + 1] = a;
        level[a + 1] = false;
      }
      final sorted = <double>[];
      for (var b = a + 1; b <= n; b++) {
        final v = cents[b - 1];
        var at = sorted.length;
        while (at > 0 && sorted[at - 1] > v) {
          at--;
        }
        sorted.insert(at, v);
        if (b - a < minFrames || seconds(a, b) * 1000 < minDurationMs) {
          continue;
        }
        final mean = _level(sorted);
        var misfit = cost[a] + noteCost;
        for (final v in sorted) {
          misfit += math.min((v - mean) * (v - mean), _outlierCost);
        }
        if (misfit < cost[b]) {
          cost[b] = misfit;
          from[b] = a;
          level[b] = true;
        }
      }
    }
    final found = [
      for (var b = n; b > 0; b = from[b])
        if (level[b]) (from[b], b),
    ].reversed.toList();
    double of((int, int) part) => _centre(cents.sublist(part.$1, part.$2));
    double swingOf((int, int) part) {
      final middle = cents[part.$1] + of(part);
      var sum = 0.0;
      for (var k = part.$1; k < part.$2; k++) {
        sum += (cents[k] - middle) * (cents[k] - middle);
      }
      return 1.2 * math.sqrt(sum / (part.$2 - part.$1));
    }

    for (var i = 1; i < found.length;) {
      final (a, b) = (found[i - 1], found[i]);
      final apart = cents[b.$1] + of(b) - cents[a.$1] - of(a);
      final brief = math.min(seconds(a.$1, a.$2), seconds(b.$1, b.$2));
      final swing = math.min(swingOf(a), swingOf(b));
      final reach = brief < scoopSeconds
          ? scoopCents
          : swing.clamp(sameNoteCents, swingingNoteCents);
      if (apart.abs() > reach) {
        i++;
      } else {
        found.replaceRange(i - 1, i + 1, [(a.$1, b.$2)]);
        i = math.max(1, i - 1);
      }
    }
    return found;
  }

  static const _outlierCost = outlierCents * outlierCents;

  /// The level [sorted] values keep to: the mean of what lies around their
  /// median. A lone octave slip must not move it, and the median of a vibrato
  /// lies on one of its sides: the reach takes in the other side too.
  static double _level(List<double> sorted) {
    final middle = sorted[(sorted.length - 1) ~/ 2];
    var sum = 0.0, count = 0;
    for (final v in sorted) {
      if ((v - middle).abs() > 1.5 * outlierCents) continue;
      sum += v;
      count++;
    }
    return sum / count;
  }

  /// The pitch a note is heard at, in cents from its first window: the mean,
  /// weighted towards its middle. That evens out a vibrato, whose median jumps
  /// from swing to swing, and gives the way in and out of the note little say.
  static double _centre(List<double> v) {
    var sum = 0.0, weights = 0.0;
    for (var i = 0; i < v.length; i++) {
      final w = 1 - math.cos(2 * math.pi * (i + 1) / (v.length + 1));
      sum += w * (v[i] - v.first);
      weights += w;
    }
    return sum / weights;
  }

  /// Whether [v] never settles. A scoop into a note moves its start only; a
  /// slide is still on its way in the middle.
  static bool _slides(List<double> v, {required double seconds}) {
    final whole = _drift(v), edge = v.length ~/ 4;
    return (whole.abs() > maxDriftCents ||
            whole.abs() > maxDriftCentsPerSecond * seconds) &&
        _drift(v.sublist(edge, v.length - edge)) * whole.sign >
            .45 * whole.abs();
  }

  /// End minus start of the straight line that fits [v] best.
  static double _drift(List<double> v) {
    final n = v.length, middle = (n - 1) / 2;
    var up = 0.0, across = 0.0;
    for (var i = 0; i < n; i++) {
      up += (i - middle) * v[i];
      across += (i - middle) * (i - middle);
    }
    return up / across * (n - 1);
  }
}

PitchSegmentationEvidence _report(
  PitchSegmentationStatus status,
  int rate,
  int count,
  MeasurementProvenance provenance,
  List<DiagnosticPitchSegment> segments,
  List<int> discarded,
  List<int> nonPitched,
) => PitchSegmentationEvidence._(
  status: status,
  sampleRateHz: rate,
  sampleCount: count,
  provenance: MeasurementProvenance(
    source: provenance.source,
    analyzerVersion: '${provenance.analyzerVersion}/${PitchSegmenter.version}',
  ),
  segments: segments,
  discardedFrameIndices: discarded,
  nonPitchedFrameIndices: nonPitched,
);
