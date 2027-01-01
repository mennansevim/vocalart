import 'dart:math' as math;

import '../domain/choir.dart';
import '../domain/choir_identity.dart';
import '../domain/singer_profile.dart';
import 'midi_check.dart';
import 'midi_section.dart';
import 'smf_reader.dart';

/// How a piece sits with this choir (KORO-KIMLIK-01 §4): read from its MIDI
/// and the ranges the conductor knows. Fixed rules, no difficulty score; the
/// thresholds are drafts without an educator's approval. A range says which
/// notes a voice reaches, not which ones are comfortable.

enum HardReason {
  /// Someone in the part does not reach a note. amount: people, key: note.
  outOfReach,

  /// At least half of the part is within [edgeSemitones] of a limit.
  edge,

  /// amount: semitones, negative downwards.
  leap,

  /// Six semitones, the interval without a footing in the scale.
  tritone,

  /// amount: whole seconds without a rest.
  longPhrase,

  /// amount: notes a second.
  fast,

  /// A semitone against another part ([HardSign.other]).
  rub,

  /// Enters on a note no voice or instrument sounded just before.
  blindEntry,

  /// The part divides. amount: its singers.
  divided,
}

const edgeSemitones = 2;
const leapSemitones = 8;
const phraseSeconds = 12.0;
const fastNotes = 4, fastPerSecond = 5.0;
const rubSeconds = 0.25;
const earSeconds = 2.0;

/// A shorter gap is articulation, not a breath.
const restSeconds = 0.2;

/// A divided part with fewer singers than this is thin.
const dividedSingers = 4;

class HardSign {
  const HardSign(this.reason, {this.amount = 0, this.key, this.other});
  final HardReason reason;
  final int amount;
  final int? key;
  final ChoirPart? other;

  @override
  bool operator ==(Object other) =>
      other is HardSign &&
      other.reason == reason &&
      other.amount == amount &&
      other.key == key &&
      other.other == this.other;
  @override
  int get hashCode => Object.hash(reason, amount, key, other);
}

/// Neighbouring measures of one part with the same signs.
class HardSpot {
  const HardSpot(this.part, this.from, this.to, this.signs);
  final ChoirPart part;

  /// 1-based measures, both included.
  final int from, to;

  /// One per reason.
  final List<HardSign> signs;

  int get unable => signs
      .where((s) => s.reason == HardReason.outOfReach)
      .fold(0, (n, s) => math.max(n, s.amount));
}

class PartFit {
  const PartFit({
    required this.part,
    required this.low,
    required this.high,
    required this.people,
    required this.known,
    required this.reachLow,
    required this.reachHigh,
    required this.reachAll,
    required this.spots,
    required this.short,
    required this.helpers,
  });
  final ChoirPart part;

  /// The part's lowest and highest written note, as sung at the chosen key.
  final int low, high;

  /// Singers of the part, and how many of them have a known range.
  final int people, known;

  /// Of the known: who reaches [low], [high] and every note. Without any
  /// known range these are 0 and the part's usual notes were used instead.
  final int reachLow, reachHigh, reachAll;

  /// Hardest first: more people out of reach, then more signs.
  final List<HardSpot> spots;

  /// Singers of the part whose known range misses at least one note.
  final List<RosterSinger> short;

  /// Singers of the neighbouring part whose range holds the whole line: an
  /// alto for the sopranos, never for the tenors.
  final List<RosterSinger> helpers;

  /// Null without a known range.
  double? get share => known == 0 ? null : reachAll / known;

  /// The line stays inside the part's usual notes.
  bool get usual => low >= part.voice.low && high <= part.voice.high;
}

/// What singing the piece higher or lower would change.
class KeyAdvice {
  const KeyAdvice(this.shift, this.unableNow, this.unableThen);

  /// Semitones; 0 when the written key is the best one.
  final int shift;

  /// People who miss at least one note.
  final int unableNow, unableThen;
}

class PieceFit {
  const PieceFit({
    required this.parts,
    required this.key,
    required this.seconds,
    required this.measures,
    required this.octaveQuestions,
  });
  final List<PartFit> parts;

  /// Null when no range is known.
  final KeyAdvice? key;
  final double seconds;
  final int measures;

  /// Parts that look written an octave up and nobody has said yet.
  final List<ChoirPart> octaveQuestions;

  /// The part with the smallest share of singers who reach every note: what
  /// a choice between pieces turns on. Null when no range is known.
  PartFit? get tightest {
    PartFit? out;
    for (final p in parts) {
      if (p.share == null) continue;
      if (out == null || p.share! < out.share!) out = p;
    }
    return out;
  }
}

const keyShifts = [0, -1, 1, -2, 2, -3, 3, -4];

/// [octaves] are the parts the conductor said sound an octave lower; null
/// when they have not been asked. [shift] is the key to look at.
PieceFit fitPiece({
  required MidiFile file,
  required Map<int, ChoirPart> trackParts,
  required List<RosterSinger> singers,
  Set<ChoirPart>? octaves,
  int shift = 0,
}) {
  final check = checkMidi(file: file, trackParts: trackParts);
  final sung = octaveDown(file, trackParts, octaves ?? const {});
  final section = MidiSection.of(sung);
  final lines = {
    for (final part in check.parts.keys)
      part: partNotes(
        file: sung,
        section: section,
        trackParts: trackParts,
        part: part,
      ),
  }..removeWhere((_, notes) => notes.isEmpty);
  final sounding = _everything(sung);

  List<NoteSpan> spansOf(ChoirPart p) => [
    for (final s in singers)
      if (s.part == p) ?s.range,
  ];

  final parts = <PartFit>[];
  for (final MapEntry(key: part, value: notes) in lines.entries) {
    final spans = spansOf(part);
    final people = singers.where((s) => s.part == part).length;
    final keys = [for (final n in notes) n.key + shift];
    final low = keys.reduce(math.min), high = keys.reduce(math.max);
    bool all(NoteSpan s) => s.reaches(low) && s.reaches(high);
    parts.add(
      PartFit(
        part: part,
        low: low,
        high: high,
        people: people,
        known: spans.length,
        reachLow: spans.where((s) => s.reaches(low)).length,
        reachHigh: spans.where((s) => s.reaches(high)).length,
        reachAll: spans.where(all).length,
        spots: _spots(part, notes, shift, spans, people, lines, sounding),
        short: [
          for (final s in singers)
            if (s.part == part && s.range != null && !all(s.range!)) s,
        ],
        helpers: [
          for (final s in singers)
            if (s.part == part.neighbour && s.range != null && all(s.range!)) s,
        ],
      ),
    );
  }

  return PieceFit(
    parts: parts,
    key: _advice(lines, spansOf),
    seconds: check.seconds,
    measures: check.lastMeasure,
    octaveQuestions: octaves != null
        ? const []
        : [
            for (final p in check.parts.values)
              if (p.looksOctaveHigh) p.part,
          ],
  );
}

typedef _Sound = ({int key, double start, double end});

/// Every note of the file, accompaniment too: a singer takes the entry from
/// whatever sounds.
List<_Sound> _everything(MidiFile file) => [
  for (final t in file.tracks)
    for (final n in t.notes)
      (
        key: n.key,
        start: file.secondsAt(n.startTick),
        end: file.secondsAt(n.endTick),
      ),
]..sort((a, b) => a.start.compareTo(b.start));

List<HardSpot> _spots(
  ChoirPart part,
  List<PartNote> notes,
  int shift,
  List<NoteSpan> spans,
  int people,
  Map<ChoirPart, List<PartNote>> lines,
  List<_Sound> sounding,
) {
  final byBar = <int, Map<HardReason, HardSign>>{};
  void mark(int bar, HardSign sign) {
    final here = byBar[bar] ??= {};
    final old = here[sign.reason];
    // The worst of a kind speaks for the measure.
    if (old == null || sign.amount.abs() > old.amount.abs()) {
      here[sign.reason] = sign;
    }
  }

  // Reach.
  final known = spans.isNotEmpty;
  final judged = known ? spans : [NoteSpan(part.voice.low, part.voice.high)];
  for (final n in notes) {
    final key = n.key + shift;
    final unable = judged.where((s) => !s.reaches(key)).length;
    // A divided note is given to those who have it: only a note nobody
    // reaches is out of reach.
    if (unable > 0 && (!n.divided || unable == judged.length)) {
      mark(
        n.measure,
        HardSign(HardReason.outOfReach, amount: known ? unable : 0, key: key),
      );
    } else if (known && !n.divided) {
      final edge = judged
          .where(
            (s) =>
                s.reaches(key) &&
                (key - s.low < edgeSemitones || s.high - key < edgeSemitones),
          )
          .length;
      if (edge * 2 >= judged.length) {
        mark(n.measure, HardSign(HardReason.edge, amount: edge, key: key));
      }
    }
    if (n.divided && people > 0 && people < dividedSingers) {
      mark(n.measure, HardSign(HardReason.divided, amount: people));
    }
  }

  // Steps, phrases and entries. A divided stretch has no single line.
  var phraseStart = 0;
  for (var i = 0; i < notes.length; i++) {
    final n = notes[i];
    final prev = i == 0 ? null : notes[i - 1];
    final enters = prev == null || n.start - prev.end >= restSeconds;
    if (enters) {
      phraseStart = i;
      if (n.start >= 0.5 && !_heard(n, sounding)) {
        mark(n.measure, HardSign(HardReason.blindEntry, key: n.key + shift));
      }
    } else if (!n.divided && !prev.divided) {
      final step = n.key - prev.key;
      if (step.abs() >= leapSemitones) {
        mark(n.measure, HardSign(HardReason.leap, amount: step));
      } else if (step.abs() == 6) {
        mark(n.measure, HardSign(HardReason.tritone, amount: step));
      }
    }
    final ends =
        i == notes.length - 1 || notes[i + 1].start - n.end >= restSeconds;
    final length = n.end - notes[phraseStart].start;
    if (ends && length >= phraseSeconds) {
      mark(
        notes[phraseStart].measure,
        HardSign(HardReason.longPhrase, amount: length.floor()),
      );
    }
  }

  // Fast bars.
  final bars = <int, List<PartNote>>{};
  for (final n in notes) {
    if (!n.divided) (bars[n.measure] ??= []).add(n);
  }
  for (final MapEntry(key: bar, value: inBar) in bars.entries) {
    if (inBar.length < fastNotes) continue;
    final time = inBar.fold(0.0, (t, n) => t + n.length);
    if (time > 0 && inBar.length / time >= fastPerSecond) {
      mark(
        bar,
        HardSign(HardReason.fast, amount: (inBar.length / time).round()),
      );
    }
  }

  // Semitones against the other parts.
  for (final MapEntry(key: other, value: theirs) in lines.entries) {
    if (other == part) continue;
    var from = 0;
    for (final n in notes) {
      while (from < theirs.length && theirs[from].end <= n.start) {
        from++;
      }
      for (var j = from; j < theirs.length && theirs[j].start < n.end; j++) {
        final o = theirs[j];
        if ((o.key - n.key).abs() != 1) continue;
        final both = math.min(o.end, n.end) - math.max(o.start, n.start);
        if (both >= rubSeconds) {
          mark(n.measure, HardSign(HardReason.rub, amount: 1, other: other));
        }
      }
    }
  }

  final spots = <HardSpot>[];
  for (final bar in byBar.keys.toList()..sort()) {
    final signs = [for (final r in HardReason.values) ?byBar[bar]![r]];
    final last = spots.lastOrNull;
    if (last != null && last.to == bar - 1 && _same(last.signs, signs)) {
      spots[spots.length - 1] = HardSpot(part, last.from, bar, signs);
    } else {
      spots.add(HardSpot(part, bar, bar, signs));
    }
  }
  return spots..sort((a, b) {
    final byPeople = b.unable.compareTo(a.unable);
    if (byPeople != 0) return byPeople;
    final bySigns = b.signs.length.compareTo(a.signs.length);
    return bySigns != 0 ? bySigns : a.from.compareTo(b.from);
  });
}

bool _same(List<HardSign> a, List<HardSign> b) =>
    a.length == b.length &&
    [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((same) => same);

/// The note's name sounded in the [earSeconds] before it, in any octave.
bool _heard(PartNote n, List<_Sound> sounding) {
  for (final s in sounding) {
    if (s.start >= n.start - 0.03) break;
    if (s.end > n.start - earSeconds && (s.key - n.key) % 12 == 0) return true;
  }
  return false;
}

/// The shift with the least singing out of reach (people × seconds); of
/// equals the one nearest the written key.
KeyAdvice? _advice(
  Map<ChoirPart, List<PartNote>> lines,
  List<NoteSpan> Function(ChoirPart) spansOf,
) {
  final spans = {for (final p in lines.keys) p: spansOf(p)};
  if (spans.values.every((s) => s.isEmpty)) return null;
  double cost(int shift) {
    var sum = 0.0;
    for (final MapEntry(key: part, value: notes) in lines.entries) {
      for (final n in notes) {
        if (n.divided) continue;
        final miss = spans[part]!.where((s) => !s.reaches(n.key + shift));
        sum += miss.length * n.length;
      }
    }
    return sum;
  }

  int unable(int shift) => [
    for (final MapEntry(key: part, value: notes) in lines.entries)
      spans[part]!
          .where(
            (s) => notes.any((n) => !n.divided && !s.reaches(n.key + shift)),
          )
          .length,
  ].fold(0, (a, b) => a + b);

  var best = 0;
  var least = cost(0);
  for (final shift in keyShifts.skip(1)) {
    final c = cost(shift);
    if (c < least - 1e-6) {
      best = shift;
      least = c;
    }
  }
  return KeyAdvice(best, unable(0), unable(best));
}
