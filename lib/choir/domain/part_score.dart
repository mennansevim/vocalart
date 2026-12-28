import 'dart:math' as math;

import '../../domain/models/measurement_provenance.dart';
import '../midi/midi_check.dart';
import 'choir_json.dart';

/// Compares a sung part with the notes of its MIDI, note by note
/// (KORO-DORTSES-01 §4, ADR-050). Pure and deterministic. A trial number:
/// it was never checked against real choir voices.
const partScoreVersion = 'part-score-1';

/// The app's existing note tolerance; not widened for choirs.
const noteToleranceCents = 50.0;

/// Below this share of voiced time nobody was heard singing.
const minVoicedShare = 0.25;

class VoiceFrame {
  const VoiceFrame(this.time, {required this.loud, this.key});

  /// Middle of the frame, in seconds from the start of the section.
  final double time;

  /// Over the noise gate, pitched or not.
  final bool loud;

  /// MIDI number with cents as its fraction; null without a clear pitch.
  final double? key;
}

class VoiceTrack {
  const VoiceTrack({required this.frames, required this.endSeconds});
  final List<VoiceFrame> frames;

  /// Where the recording ends on the section's clock.
  final double endSeconds;
}

enum NoteOutcome {
  correct,

  /// Another note; [NoteResult.heard] tells which side it lies on.
  wrong,

  /// The right note name in another octave. Never a success (ADR-006).
  octave,

  /// Silence where the note should be, in a take that has singing.
  missed,

  /// Too short, divided, unclear or not recorded: left out of the count.
  unmeasured,
}

class NoteResult {
  const NoteResult({
    required this.key,
    required this.measure,
    required this.outcome,
    this.heard,
  });
  final int key;
  final int measure;
  final NoteOutcome outcome;

  /// The median pitch sung, as a MIDI number with cents.
  final double? heard;

  Map<String, Object?> toJson() => {
    'key': key,
    'measure': measure,
    'outcome': outcome.name,
    'heard': heard,
  };

  factory NoteResult.fromJson(Map<String, Object?> json) => NoteResult(
    key: req<int>(json, 'key'),
    measure: req<int>(json, 'measure'),
    outcome: reqEnum(json, 'outcome', NoteOutcome.values),
    heard: opt<num>(json, 'heard')?.toDouble(),
  );
}

enum ScoreStatus {
  scored,

  /// Hardly any singing: not a zero.
  noVoice,

  /// The music has too many short or divided notes to score any take.
  notScorable,

  /// Too few notes could be read.
  tooFewNotes,

  /// The recording ended before enough of the section was sung.
  stoppedEarly,

  /// The headphones were heard by the microphone.
  bleed,

  /// The delay of the headphones could not be worked out.
  noAlignment,
}

class MeasureResult {
  const MeasureResult(this.measure, this.correct, this.measured);
  final int measure;
  final int correct;
  final int measured;
}

class PartScore {
  PartScore({
    required this.status,
    required List<NoteResult> notes,
    required this.provenance,
    this.driftCents,
    this.entryOffsetMs,
  }) : notes = List.unmodifiable(notes);

  final ScoreStatus status;
  final List<NoteResult> notes;
  final MeasurementProvenance provenance;

  /// How far long notes moved around their own middle, on average. Shown as
  /// a number only; vibrato counts too, so it says nothing good or bad.
  final double? driftCents;

  /// The one offset the phrase starts agreed on; null when they did not.
  final int? entryOffsetMs;

  int get expected => notes.length;
  int get measured =>
      notes.where((n) => n.outcome != NoteOutcome.unmeasured).length;
  int get correct =>
      notes.where((n) => n.outcome == NoteOutcome.correct).length;

  /// Null unless the take could be scored: never a zero in its place.
  int? get percent =>
      status == ScoreStatus.scored ? (100 * correct / measured).round() : null;

  List<MeasureResult> get measures {
    final byMeasure = <int, List<NoteResult>>{};
    for (final n in notes) {
      (byMeasure[n.measure] ??= []).add(n);
    }
    return [
      for (final e in byMeasure.entries)
        MeasureResult(
          e.key,
          e.value.where((n) => n.outcome == NoteOutcome.correct).length,
          e.value.where((n) => n.outcome != NoteOutcome.unmeasured).length,
        ),
    ];
  }

  Map<String, Object?> toJson() => {
    'status': status.name,
    'notes': [for (final n in notes) n.toJson()],
    'provenance': provenance.toJson(),
    'driftCents': driftCents,
    'entryOffsetMs': entryOffsetMs,
  };

  factory PartScore.fromJson(Map<String, Object?> json) => PartScore(
    status: reqEnum(json, 'status', ScoreStatus.values),
    notes: [
      for (final n in req<List<Object?>>(json, 'notes'))
        NoteResult.fromJson((n as Map).cast()),
    ],
    provenance: MeasurementProvenance.fromJson(
      req<Map<String, Object?>>(json, 'provenance'),
    ),
    driftCents: opt<num>(json, 'driftCents')?.toDouble(),
    entryOffsetMs: opt<int>(json, 'entryOffsetMs'),
  );
}

/// [bleed] comes from the count-in check. With [delayUnknown] (Bluetooth, or
/// a route nobody reported) the entries must agree on the delay; on a cable
/// it is small, and a short passage with one entry is still scored.
PartScore scorePart({
  required List<PartNote> notes,
  required VoiceTrack voice,
  required bool bleed,
  required bool delayUnknown,
  required MeasurementProvenance provenance,
}) {
  final offset = entryOffset(notes, voice);
  final shift = offset ?? 0;

  var total = 0, pitched = 0, unrecorded = 0;
  final results = <NoteResult>[];
  final drifts = <double>[];
  for (final n in notes) {
    NoteResult result(NoteOutcome o, [double? heard]) =>
        NoteResult(key: n.key, measure: n.measure, outcome: o, heard: heard);
    if (n.divided || n.length < minNoteSeconds) {
      results.add(result(NoteOutcome.unmeasured));
      continue;
    }
    // The steady middle: consonant and slide at the front stay out.
    final from = n.start + shift + (0.2 * n.length).clamp(0.06, 0.25);
    final to = n.end + shift - (0.1 * n.length).clamp(0.04, 0.15);
    if (to > voice.endSeconds) {
      unrecorded++;
      results.add(result(NoteOutcome.unmeasured));
      continue;
    }
    final frames = _between(voice.frames, from, to);
    final keys = [for (final f in frames) ?f.key]..sort();
    final loud = frames.where((f) => f.loud).length;
    total += frames.length;
    pitched += keys.length;
    if (frames.length < 3) {
      results.add(result(NoteOutcome.unmeasured));
      continue;
    }
    if (keys.length < 3 || keys.length < 0.4 * frames.length) {
      results.add(
        result(
          loud < 0.3 * frames.length
              ? NoteOutcome.missed
              : NoteOutcome.unmeasured,
        ),
      );
      continue;
    }
    final heard = keys[keys.length ~/ 2];
    final spread = [for (final k in keys) (k - heard).abs() * 100]..sort();
    if (spread[spread.length ~/ 2] > 100) {
      // No one pitch was held.
      results.add(result(NoteOutcome.unmeasured));
      continue;
    }
    if (n.length >= 1) {
      drifts.add(spread.reduce((a, b) => a + b) / spread.length);
    }
    final cents = (heard - n.key) * 100;
    final octaves = (cents / 1200).round();
    results.add(
      result(
        cents.abs() <= noteToleranceCents
            ? NoteOutcome.correct
            : octaves != 0 &&
                  (cents - octaves * 1200).abs() <= noteToleranceCents
            ? NoteOutcome.octave
            : NoteOutcome.wrong,
        heard,
      ),
    );
  }

  final measured = results
      .where((r) => r.outcome != NoteOutcome.unmeasured)
      .length;
  final enough =
      notes.isNotEmpty && measured >= minMeasuredShare * notes.length;
  final status = !canBeScored(notes)
      ? ScoreStatus.notScorable
      : bleed
      ? ScoreStatus.bleed
      : total == 0 && unrecorded > 0
      ? ScoreStatus.stoppedEarly
      : total > 0 && pitched < minVoicedShare * total
      ? ScoreStatus.noVoice
      : !enough
      ? unrecorded > (1 - minMeasuredShare) * notes.length
            ? ScoreStatus.stoppedEarly
            : ScoreStatus.tooFewNotes
      : delayUnknown && offset == null
      ? ScoreStatus.noAlignment
      : ScoreStatus.scored;
  final readable = status == ScoreStatus.scored;
  return PartScore(
    status: status,
    // Without a score the notes are not verdicts either.
    notes: readable
        ? results
        : [
            for (final r in results)
              NoteResult(
                key: r.key,
                measure: r.measure,
                outcome: NoteOutcome.unmeasured,
              ),
          ],
    driftCents: !readable || drifts.isEmpty
        ? null
        : drifts.reduce((a, b) => a + b) / drifts.length,
    entryOffsetMs: offset == null ? null : (offset * 1000).round(),
    provenance: provenance,
  );
}

List<VoiceFrame> _between(List<VoiceFrame> frames, double from, double to) {
  var lo = 0, hi = frames.length;
  while (lo < hi) {
    final mid = (lo + hi) ~/ 2;
    frames[mid].time < from ? lo = mid + 1 : hi = mid;
  }
  final out = <VoiceFrame>[];
  for (var i = lo; i < frames.length && frames[i].time <= to; i++) {
    out.add(frames[i]);
  }
  return out;
}

const _entryFrom = -0.15, _entryTo = 0.35, _entrySpread = 0.08;

/// One constant offset for the whole take, in seconds: how late the voice
/// starts after rests, against the written entries. Looks only at when
/// sound begins, never at whether the note was right, so it cannot be
/// steered towards a better score. Null when the entries are too few or do
/// not agree.
double? entryOffset(List<PartNote> notes, VoiceTrack voice) {
  final entries = phraseEntries(notes);
  final onsets = <double>[];
  double? sounded;
  for (final f in voice.frames) {
    if (f.key == null) continue;
    if (sounded == null || f.time - sounded >= 0.2) onsets.add(f.time);
    sounded = f.time;
  }
  final late = <double>[];
  for (final e in entries) {
    double? best;
    for (final o in onsets) {
      final d = o - e;
      if (d < _entryFrom || d > _entryTo) continue;
      if (best == null || d.abs() < best.abs()) best = d;
    }
    if (best != null) late.add(best);
  }
  if (late.length < minEntries || late.length < 0.6 * entries.length) {
    return null;
  }
  late.sort();
  final middle = late.length.isOdd
      ? late[late.length ~/ 2]
      : (late[late.length ~/ 2 - 1] + late[late.length ~/ 2]) / 2;
  final near = late.where((d) => (d - middle).abs() <= _entrySpread).length;
  return near >= math.max(minEntries, 0.6 * late.length) ? middle : null;
}
