import '../domain/choir.dart';
import 'midi_section.dart';
import 'smf_reader.dart';

/// One note a part should sing, on the section's own clock at the tempo it
/// is played (KORO-DORTSES-01 §4).
class PartNote {
  const PartNote({
    required this.key,
    required this.start,
    required this.end,
    required this.measure,
    this.divided = false,
  });

  final int key;

  /// Seconds from the start of the section.
  final double start;
  final double end;

  /// 1-based measure of the file.
  final int measure;

  /// Sounds together with another note of the same part (Soprano 1/2): one
  /// singer cannot be compared with both, so it is never measured.
  final bool divided;

  double get length => end - start;
}

/// The longest stretch a four-voice recording may cover. Over the advised
/// length it still works, but takes and analysis grow with it.
const quartetAdvisedSeconds = 120.0;
const quartetMaxSeconds = 240.0;

/// Shorter notes leave no steady middle to read a pitch from.
const minNoteSeconds = 0.18;

/// Below this share of readable notes there is no percentage.
const minMeasuredShare = 0.8;

/// Where the part starts again after a rest, and its first note: the only
/// places a constant delay can be read from.
List<double> phraseEntries(List<PartNote> notes) {
  final entries = <double>[];
  double? last;
  for (final n in notes) {
    if (last == null || n.start - last >= 0.25) entries.add(n.start);
    if (last == null || n.end > last) last = n.end;
  }
  return entries;
}

/// How many entries have to agree on the delay.
const minEntries = 2;

/// Whether the music itself leaves enough notes to read, however well it
/// is sung.
bool canBeScored(List<PartNote> notes) =>
    notes.isNotEmpty &&
    notes.where((n) => !n.divided && n.length >= minNoteSeconds).length >=
        minMeasuredShare * notes.length;

/// The notes [part] sings in [section]. The same notes and times that
/// `renderPart` plays: a note already sounding at the start is left out.
List<PartNote> partNotes({
  required MidiFile file,
  required MidiSection section,
  required Map<int, ChoirPart> trackParts,
  required ChoirPart part,
  double tempoFactor = 1,
}) {
  final origin = file.secondsAt(section.startTick);
  double at(int tick) => (file.secondsAt(tick) - origin) / tempoFactor;
  final raw =
      <MidiNote>[
        for (final track in file.tracks)
          if (trackParts[track.index] == part)
            for (final n in track.notes)
              if (n.startTick >= section.startTick &&
                  n.startTick < section.endTick &&
                  n.endTick > n.startTick)
                n,
      ]..sort(
        (a, b) => a.startTick != b.startTick
            ? a.startTick.compareTo(b.startTick)
            : a.key.compareTo(b.key),
      );
  final starts = file.measureStarts();
  final notes = <PartNote>[];
  var bar = 0;
  for (final n in raw) {
    while (bar + 1 < starts.length && starts[bar + 1] <= n.startTick) {
      bar++;
    }
    final end = n.endTick < section.endTick ? n.endTick : section.endTick;
    final note = PartNote(
      key: n.key,
      start: at(n.startTick),
      end: at(end),
      measure: bar + 1,
    );
    // Two tracks of one part in unison are one note to sing.
    final twin = notes.lastIndexWhere(
      (o) => o.key == note.key && (o.start - note.start).abs() < 0.03,
    );
    if (twin >= 0) {
      if (note.end > notes[twin].end) notes[twin] = note;
    } else {
      notes.add(note);
    }
  }
  return _markDivided(notes);
}

/// Notation programs let a legato note run a little into the next; only a
/// real overlap is two voices.
List<PartNote> _markDivided(List<PartNote> notes) {
  final divided = List.filled(notes.length, false);
  final ends = [for (final n in notes) n.end];
  for (var i = 0; i < notes.length; i++) {
    for (var j = i + 1; j < notes.length; j++) {
      final over = ends[i] - notes[j].start;
      if (over <= 0) {
        // An earlier long note may still reach further notes; starts are
        // sorted, so nothing after this one overlaps note i either.
        break;
      }
      final shared = over < notes[j].length ? over : notes[j].length;
      final shorter = notes[i].length < notes[j].length
          ? notes[i].length
          : notes[j].length;
      if (shared > 0.06 && shared > 0.2 * shorter) {
        divided[i] = divided[j] = true;
      } else if (notes[j].start > notes[i].start && notes[j].end > ends[i]) {
        ends[i] = notes[j].start;
      }
    }
  }
  return [
    for (var i = 0; i < notes.length; i++)
      PartNote(
        key: notes[i].key,
        start: notes[i].start,
        end: divided[i] ? notes[i].end : ends[i],
        measure: notes[i].measure,
        divided: divided[i],
      ),
  ];
}

/// [file] with every track of [parts] one octave lower. The cue, the MIDI
/// sound and the expected notes all read the same corrected file.
MidiFile octaveDown(
  MidiFile file,
  Map<int, ChoirPart> trackParts,
  Set<ChoirPart> parts,
) {
  if (parts.isEmpty) return file;
  return MidiFile(
    format: file.format,
    ticksPerQuarter: file.ticksPerQuarter,
    tempos: file.tempos,
    timeSignatures: file.timeSignatures,
    tracks: [
      for (final t in file.tracks)
        if (!parts.contains(trackParts[t.index]))
          t
        else
          MidiTrack(
            index: t.index,
            name: t.name,
            endTick: t.endTick,
            unterminatedNotes: t.unterminatedNotes,
            notes: [
              for (final n in t.notes)
                MidiNote(
                  channel: n.channel,
                  key: n.key >= 12 ? n.key - 12 : n.key,
                  velocity: n.velocity,
                  startTick: n.startTick,
                  endTick: n.endTick,
                ),
            ],
          ),
    ],
  );
}

/// What the file offers one part in the chosen measures.
class PartCheck {
  const PartCheck({
    required this.part,
    required this.notes,
    required this.shortNotes,
    required this.dividedMeasures,
    required this.dividedNotes,
    required this.firstKey,
    required this.looksOctaveHigh,
    required this.scorable,
    required this.entries,
  });

  final ChoirPart part;
  final int notes;
  final int shortNotes;
  final int dividedNotes;
  final List<int> dividedMeasures;
  final int? firstKey;

  /// Lies nearer an octave above the part's usual span than in it, as tenor
  /// lines written in treble clef often do. A question, never a correction.
  final bool looksOctaveHigh;

  /// Known before anyone sings: false when too many notes are too short or
  /// divided for any take to get a percentage.
  final bool scorable;
  final int entries;

  /// Headphones with an unknown delay need entries to work it out from.
  bool get delayReadable => entries >= minEntries;
}

class MidiCheck {
  const MidiCheck({
    required this.parts,
    required this.seconds,
    required this.fromMeasure,
    required this.toMeasure,
    required this.lastMeasure,
  });

  /// Only the parts that have a track; a part without notes in this section
  /// is here with zero notes.
  final Map<ChoirPart, PartCheck> parts;
  final double seconds;
  final int fromMeasure;
  final int toMeasure;
  final int lastMeasure;

  bool get tooLong => seconds > quartetMaxSeconds;
  bool get long => seconds > quartetAdvisedSeconds;
}

MidiCheck checkMidi({
  required MidiFile file,
  required Map<int, ChoirPart> trackParts,
  int? from,
  int? to,
  double tempoFactor = 1,
}) {
  final section = MidiSection.of(file, from: from, to: to);
  final parts = <ChoirPart, PartCheck>{};
  final mapped = {for (final t in file.tracks) ?trackParts[t.index]};
  for (final part in ChoirPart.values) {
    if (!mapped.contains(part)) continue;
    final notes = partNotes(
      file: file,
      section: section,
      trackParts: trackParts,
      part: part,
      tempoFactor: tempoFactor,
    );
    final keys = [for (final n in notes) n.key]..sort();
    final middle = (part.voice.low + part.voice.high) / 2;
    parts[part] = PartCheck(
      part: part,
      notes: notes.length,
      shortNotes: notes
          .where((n) => !n.divided && n.length < minNoteSeconds)
          .length,
      dividedNotes: notes.where((n) => n.divided).length,
      dividedMeasures: {
        for (final n in notes)
          if (n.divided) n.measure,
      }.toList(),
      firstKey: notes.isEmpty ? null : notes.first.key,
      scorable: canBeScored(notes),
      entries: phraseEntries(notes).length,
      looksOctaveHigh: keys.isNotEmpty && keys[keys.length ~/ 2] > middle + 6,
    );
  }
  return MidiCheck(
    parts: parts,
    seconds:
        (file.secondsAt(section.endTick) - file.secondsAt(section.startTick)) /
        tempoFactor,
    fromMeasure: section.fromMeasure,
    toMeasure: section.toMeasure,
    lastMeasure: file.measureStarts().length,
  );
}
