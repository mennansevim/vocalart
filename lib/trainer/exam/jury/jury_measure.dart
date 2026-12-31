import 'dart:math' as math;
import 'dart:typed_data';

import '../../../domain/audio/pitch_sequence_alignment.dart';
import '../../../domain/audio/capture_quality.dart';

/// Reads pitch, notes and how they were held out of one answer.
///
/// It is the same arithmetic as
/// `design-exports/juri-sinavi-2026-12-25/olcum.js`, whose known-answer tests
/// (`olcum-sina.js`) fixed the numbers below; `jury_measure_test` holds the
/// two together. Deterministic: no model, no randomness, nothing kept. What
/// counts as right is not decided by new bounds: ±50 cents, the exact octave
/// and order, as in the exercises.

const _step = 0.01, _window = 0.035, _clarity = 0.2;
const _lowestHz = 60.0, _highestHz = 1200.0;

double _mean(Iterable<double> v) {
  var sum = 0.0, n = 0;
  for (final x in v) {
    sum += x;
    n++;
  }
  return sum / n;
}

/// The lower one of the two middle values.
double _median(Iterable<double> v) {
  final s = v.toList()..sort();
  return s[(s.length - 1) >> 1];
}

int _round(double x) => (x + 0.5).floor();
double _db(double power) =>
    power <= 1e-12 ? -120 : 10 * math.log(power) / math.ln10;
double _keyOf(double hz) => 69 + 12 * math.log(hz / 440) / math.ln2;
List<T> _cut<T>(List<T> v, int from, int to) =>
    v.sublist(math.max(0, from), math.min(v.length, to));

/// One look at the pitch, every 10 ms.
class PitchPoint {
  PitchPoint(this.time, this.db, [this.key]);
  final double time, db;

  /// MIDI number with its fraction; null where no clear pitch was found.
  double? key;
}

/// How loud the turn was, and whether it can be read.
enum AnswerLevel { heard, unheard, noisy, distorted }

typedef AnswerSpan = ({AnswerLevel level, double? roomDb, double gateDb});

/// The room is the quietest twentieth. [knownRoomDb] is the room of earlier
/// answers: who sings from the first moment to the last must not make the
/// room look loud.
AnswerSpan answerLevel(Float64List x, int rate, {double? knownRoomDb}) {
  final block = (rate * 0.05).round();
  final levels = <double>[];
  for (var at = 0; at + block <= x.length; at += block) {
    var sum = 0.0;
    for (var i = at; i < at + block; i++) {
      sum += x[i] * x[i];
    }
    if (sum > 0) levels.add(_db(sum / block));
  }
  if (levels.length < 5) {
    return (level: AnswerLevel.unheard, roomDb: null, gateDb: 0);
  }
  var room = ([...levels]..sort())[levels.length ~/ 20];
  if (knownRoomDb != null && room > knownRoomDb + 12) room = knownRoomDb;
  if (room > NoiseFloorCalibrator.maxUsableFloorDb) {
    return (level: AnswerLevel.noisy, roomDb: room, gateDb: 0);
  }
  var clipped = 0;
  for (final s in x) {
    if (s.abs() >= 0.999) clipped++;
  }
  final gate = math.max(room + 12, -58.0);
  return (
    level: !levels.any((l) => l >= gate)
        ? AnswerLevel.unheard
        : clipped > x.length * 0.001
        ? AnswerLevel.distorted
        : AnswerLevel.heard,
    roomDb: room,
    gateDb: gate,
  );
}

/// Down to about 16 kHz: enough for the pitch of a voice, and quicker.
(Float64List, double) _thinned(Float64List x, int rate) {
  final k = math.max(1, _round(rate / 16000));
  if (k == 1) return (x, rate.toDouble());
  final n = 8 * k, cutoff = 0.45 / k;
  final h = Float64List(2 * n + 1);
  var total = 0.0;
  for (var i = -n; i <= n; i++) {
    final sinc = i == 0
        ? 2 * cutoff
        : math.sin(2 * math.pi * cutoff * i) / (math.pi * i);
    total += h[i + n] = sinc * (0.54 + 0.46 * math.cos(math.pi * i / n));
  }
  final y = Float64List(x.length ~/ k);
  for (var j = 0; j < y.length; j++) {
    final m = j * k;
    var s = 0.0;
    final to = math.min(n, x.length - 1 - m);
    for (var i = math.max(-n, -m); i <= to; i++) {
      s += h[i + n] * x[m + i];
    }
    y[j] = s / total;
  }
  return (y, rate / k);
}

/// YIN, one look every 10 ms; quieter than [gateDb] is no pitch.
List<PitchPoint> pitchTrack(Float64List raw, int rawRate, double gateDb) {
  final (x, rate) = _thinned(raw, rawRate);
  final w = _round(rate * _window), last = (rate / _lowestHz).ceil() + 1;
  final least = math.max(2, (rate / _highestHz).floor());
  final span = w + last + 1;
  final d = Float64List(last + 2), n = Float64List(last + 2);
  final track = <PitchPoint>[];
  double dip(int l) {
    final p = d[l - 1] - 2 * d[l] + d[l + 1];
    return l +
        (p > 0 ? ((d[l - 1] - d[l + 1]) / (2 * p)).clamp(-0.5, 0.5) : 0.0);
  }

  for (var j = 0; ; j++) {
    final a = _round(j * _step * rate);
    if (a + span > x.length) break;
    var middle = 0.0, energy = 0.0;
    for (var i = a; i < a + span; i++) {
      middle += x[i];
    }
    middle /= span;
    for (var i = a; i < a + span; i++) {
      energy += (x[i] - middle) * (x[i] - middle);
    }
    final point = PitchPoint((a + span / 2) / rate, _db(energy / span));
    track.add(point);
    if (point.db < gateDb) continue;
    var sum = 0.0;
    n[0] = 1;
    for (var l = 1; l <= last; l++) {
      var s = 0.0;
      for (var i = a; i < a + w; i++) {
        final f = x[i] - x[i + l];
        s += f * f;
      }
      d[l] = s;
      sum += s;
      n[l] = sum > 0 ? s * l / sum : 1;
    }
    var l = least;
    while (l < last && n[l] >= _clarity) {
      l++;
    }
    if (l >= last) continue;
    while (l < last - 1 && n[l + 1] < n[l]) {
      l++;
    }
    var period = dip(l);
    // The same dip a few periods on shows the period more finely.
    final times = math.min(4, ((last - 2) / period).floor());
    if (times > 1) {
      var m = _round(times * period);
      for (final y in [m - 2, m - 1, m + 1, m + 2]) {
        if (y > 1 && y < last && d[y] < d[m]) m = y;
      }
      if (n[m] < _clarity && m > 1 && m < last) {
        final y = dip(m) / times;
        if ((y - period).abs() < 0.6) period = y;
      }
    }
    point.key = _keyOf(rate / period);
  }
  // A stray jump (an octave slip, a click) falls back to its neighbours.
  final keys = [for (final p in track) p.key];
  for (var i = 0; i < track.length; i++) {
    final key = keys[i];
    if (key == null) continue;
    final near = [for (final k in _cut(keys, i - 2, i + 3)) ?k];
    if (near.length < 3) continue;
    final middle = _median(near);
    if ((key - middle).abs() > 0.5) track[i].key = middle;
  }
  return track;
}

/// One sung note.
class SungNote {
  SungNote._(this._points, this.key)
    : from = _points.first.time,
      to = _points.last.time + _step;

  /// Its pitch as the ear takes it: with a vibrato, the middle of the swing.
  factory SungNote._of(List<PitchPoint> points) {
    var keys = [for (final p in points) p.key!];
    final edge = (points.length * 0.2).floor();
    if (keys.length >= 40) keys = _smoothed(keys);
    return SungNote._(points, _median(keys.sublist(edge, keys.length - edge)));
  }
  final List<PitchPoint> _points;
  final double from, to, key;
  double get seconds => to - from;
}

/// About one swing of a vibrato wide.
List<double> _smoothed(List<double> keys) => [
  for (var i = 0; i < keys.length; i++) _mean(_cut(keys, i - 9, i + 10)),
];

/// The track cut into level pieces so that the squared distance from their
/// means is smallest. A vibrato stays one note and a semitone parts. The
/// notes that were asked for are not known here.
List<(int, int)> _levelPieces(List<double> k) {
  const penalty = 3.5, shortest = 5;
  final n = k.length;
  final s = Float64List(n + 1), q = Float64List(n + 1);
  for (var i = 0; i < n; i++) {
    s[i + 1] = s[i] + k[i];
    q[i + 1] = q[i] + k[i] * k[i];
  }
  final cost = Float64List(n + 1)..fillRange(1, n + 1, double.infinity);
  final from = Int32List(n + 1);
  for (var j = shortest; j <= n; j++) {
    for (var i = 0; i <= j - shortest; i++) {
      if (cost[i] == double.infinity) continue;
      final m = s[j] - s[i];
      final c = cost[i] + penalty + q[j] - q[i] - m * m / (j - i);
      if (c < cost[j]) {
        cost[j] = c;
        from[j] = i;
      }
    }
  }
  return [
    if (cost[n] < double.infinity)
      for (var j = n; j > 0; j = from[j]) (from[j], j),
  ].reversed.toList();
}

/// A semitone sung narrow is one piece at first. It parts only at a sudden
/// step or at the dip of a syllable; a slow slide and a vibrato do not.
List<List<PitchPoint>> _narrowSteps(List<PitchPoint> f) {
  final keys = [for (final p in f) p.key!];
  var at = _stepAt(f, keys, 4);
  if (at == 0 && f.length >= 50) at = _stepAt(f, _smoothed(keys), 9);
  return at == 0
      ? [f]
      : [..._narrowSteps(f.sublist(0, at)), ..._narrowSteps(f.sublist(at))];
}

int _stepAt(List<PitchPoint> f, List<double> k, int edge) {
  const least = 12;
  final n = f.length;
  if (n < 2 * least) return 0;
  final s = Float64List(n + 1), q = Float64List(n + 1);
  for (var i = 0; i < n; i++) {
    s[i + 1] = s[i] + k[i];
    q[i + 1] = q[i] + k[i] * k[i];
  }
  double spread(int i, int j) =>
      q[j] - q[i] - (s[j] - s[i]) * (s[j] - s[i]) / (j - i);
  var at = least, cost = double.infinity;
  for (var i = least; i <= n - least; i++) {
    final c = spread(0, i) + spread(i, n);
    if (c < cost) {
      cost = c;
      at = i;
    }
  }
  List<double> inside(List<double> v) =>
      v.length > 2 * edge + 8 ? v.sublist(edge, v.length - edge) : v;
  final a = inside(k.sublist(0, at)), b = inside(k.sublist(at));
  final d = _median(b) - _median(a), wide = d.abs();
  if (wide < 0.2) return 0;
  double scatter(List<double> v) {
    final m = _mean(v);
    return math.sqrt(_mean([for (final x in v) (x - m) * (x - m)]));
  }

  double drift(List<double> v) {
    final p = math.max(3, v.length >> 2);
    return d.sign *
        (_median(_cut(v, v.length - p, v.length)) - _median(_cut(v, 0, p)));
  }

  double loud(int i, int j) =>
      _median(inside([for (final p in f.sublist(i, j)) p.db]));
  final step =
      spread(0, n) - cost > 0.8 &&
      math.max(scatter(a), scatter(b)) < wide / 3 &&
      drift(a) < wide / 2 &&
      drift(b) < wide / 2;
  if (step) return at;
  final dip = [for (final p in _cut(f, at - 7, at + 7)) p.db].reduce(math.min);
  return math.min(loud(0, at), loud(at, n)) - dip >= 2.5 &&
          drift(a) < wide &&
          drift(b) < wide
      ? at
      : 0;
}

/// The notes in a track. [narrow] false: no search for narrow semitones, for
/// an answer that is one held note.
List<SungNote> sungNotes(List<PitchPoint> track, {bool narrow = true}) {
  final runs = <List<PitchPoint>>[];
  PitchPoint? before;
  for (final p in track) {
    if (p.key == null) continue;
    if (before == null || p.time - before.time > 0.055) runs.add([]);
    runs.last.add(p);
    before = p;
  }
  var notes = [
    for (final run in runs)
      for (final (a, b) in _levelPieces([for (final p in run) p.key!]))
        SungNote._of(run.sublist(a, b)),
  ];
  void join() {
    for (var i = 1; i < notes.length;) {
      final a = notes[i - 1], b = notes[i];
      if (b.from - a.to < 0.12 && (b.key - a.key).abs() <= 0.5) {
        notes.replaceRange(i - 1, i + 1, [
          SungNote._of([...a._points, ...b._points]),
        ]);
        i = 1;
      } else {
        i++;
      }
    }
  }

  join();
  if (notes.isEmpty) return notes;
  // A slide between notes, a scoop into one and its release are no notes:
  // short pieces that stick to a neighbour.
  final lasting = [
    for (final s in notes)
      if (s.seconds >= 0.1) s.seconds,
  ];
  final bound = math.min(
    0.16,
    0.5 *
        _median(lasting.isEmpty ? [for (final s in notes) s.seconds] : lasting),
  );
  notes = [
    for (final (i, s) in notes.indexed)
      if (s.seconds >= 0.1 &&
          !(s.seconds < bound &&
              ((i > 0 && s.from - notes[i - 1].to < 0.05) ||
                  (i + 1 < notes.length && notes[i + 1].from - s.to < 0.05))))
        s,
  ];
  join();
  return !narrow
      ? notes
      : _withoutSlides([
          for (final s in notes)
            for (final part in _narrowSteps(s._points)) SungNote._of(part),
        ]);
}

/// Without the ways into and out of notes: whoever slides slowly from one
/// note to the next, comes into a note from below or swings widely has not
/// sung a note more. Such a piece is short, hangs on a longer one and never
/// rests; a short note does rest, however quickly it goes by.
List<SungNote> _withoutSlides(List<SungNote> notes) {
  const longest = 0.25, touching = 0.05;
  final out = [...notes];
  for (var i = 0; i < out.length;) {
    final s = out[i];
    final before = i > 0 && s.from - out[i - 1].to < touching
        ? out[i - 1]
        : null;
    final after = i + 1 < out.length && out[i + 1].from - s.to < touching
        ? out[i + 1]
        : null;
    final beside = math.max(before?.seconds ?? 0, after?.seconds ?? 0);
    if (s.seconds >= longest || beside < 1.5 * s.seconds || _rests(s)) {
      i++;
      continue;
    }
    if (before != null &&
        after != null &&
        (before.key - after.key).abs() <= 0.5) {
      // It lay in the middle of one held note.
      out.replaceRange(i - 1, i + 2, [
        SungNote._of([...before._points, ...s._points, ...after._points]),
      ]);
    } else {
      out.removeAt(i);
    }
    i = math.max(0, i - 1);
  }
  return out;
}

/// Whether the pitch stays where it is for a tenth of a second.
bool _rests(SungNote s) {
  const least = 10, width = 0.3;
  final k = [for (final p in s._points) p.key!];
  for (var a = 0; a + least <= k.length; a++) {
    final part = k.sublist(a, a + least);
    if (part.reduce(math.max) - part.reduce(math.min) <= width) return true;
  }
  return false;
}

/// How a note was begun and held.
class HeldNote {
  const HeldNote({
    required this.seconds,
    required this.entryCents,
    required this.entrySeconds,
    this.driftCents,
    this.wanderCents,
    this.unrestCents,
    this.vibrato,
  });
  final double seconds;

  /// Where the voice came in, against the note it settled on, and how long
  /// that took.
  final int entryCents;
  final double entrySeconds;

  /// Null for a note too short to say anything about holding it.
  /// [driftCents]: how far it slid from start to end. [wanderCents]: how
  /// unsteady it was besides, in movements slower than any vibrato: a vibrato
  /// that is no even one must not pass for an unsteady voice. [unrestCents]:
  /// all of its movement, the vibrato included.
  final int? driftCents;
  final double? wanderCents, unrestCents;
  final ({double hz, double cents})? vibrato;
}

/// What is true of the held notes as a rule, not of one of them.
class HeldHabit {
  const HeldHabit._({
    this.driftCents,
    this.wanderCents,
    this.vibrato,
    this.even = false,
  });

  /// Each null unless three quarters of the long notes in [all] show it, and
  /// nothing at all is said of fewer than [least].
  static HeldHabit of(Iterable<HeldNote> all, {required int least}) {
    final long = [
      for (final h in all)
        if (h.wanderCents != null) h,
    ];
    if (long.length < least) return const HeldHabit._();
    bool most(bool Function(HeldNote) shows) =>
        4 * long.where(shows).length >= 3 * long.length;
    final drift = _median([for (final h in long) h.driftCents!.toDouble()]);
    final swings = [for (final h in long) ?h.vibrato];
    return HeldHabit._(
      driftCents: most((h) => h.driftCents! * drift.sign >= _slides)
          ? _round(drift)
          : null,
      wanderCents: most((h) => h.wanderCents! >= _wanders)
          ? _median([for (final h in long) h.wanderCents!])
          : null,
      vibrato: most((h) => h.vibrato != null)
          ? (
              hz: _median([for (final v in swings) v.hz]),
              cents: _median([for (final v in swings) v.cents]),
            )
          : null,
      even: most(
        (h) =>
            h.driftCents!.abs() < _slides &&
            h.wanderCents! <= _still &&
            (h.vibrato != null || h.unrestCents! <= 1.5 * _still),
      ),
    );
  }

  /// Cents. Drafts awaiting an educator.
  static const _slides = 20, _wanders = 22.0, _still = 10.0;

  final int? driftCents;
  final double? wanderCents;
  final ({double hz, double cents})? vibrato;

  /// They stay where they are, apart from a vibrato.
  final bool even;
}

HeldNote heldNote(SungNote s, List<PitchPoint> track) {
  // The scoop belongs to the note though the pitch was not there yet.
  final lead = [
    for (final p in track)
      if (p.key != null && p.time < s.from && s.from - p.time < 0.4) p,
  ];
  final all = [
    for (final (i, p) in lead.indexed)
      if (i == lead.length - 1 || lead[i + 1].time - p.time < 0.055) p,
    ...s._points,
  ];
  var o = 0;
  while (o < all.length &&
      !_cut(all, o, o + 8).every((p) => (p.key! - s.key).abs() <= 0.5)) {
    o++;
  }
  final entryCents = _round(
    100 * (_median([for (final p in _cut(all, 0, 5)) p.key!]) - s.key),
  );
  final inside = [
    for (final p in all.skip(o))
      if (p.time < s.to - 0.1) p,
  ];
  final seconds = inside.length * _step;
  if (seconds < 0.8) {
    return HeldNote(
      seconds: s.seconds,
      entryCents: entryCents,
      entrySeconds: o * _step,
    );
  }
  final t0 = _mean([for (final p in inside) p.time]);
  final m = _mean([for (final p in inside) p.key!]);
  var up = 0.0, down = 0.0;
  for (final p in inside) {
    up += (p.time - t0) * (p.key! - m);
    down += (p.time - t0) * (p.time - t0);
  }
  final slope = up / down;
  final rest = [
    for (final p in inside) 100 * (p.key! - m - slope * (p.time - t0)),
  ];
  // The strongest swing about as fast as a vibrato. One at the very edge is
  // the end of something slower or faster.
  var swing = 0.0, swingHz = 0.0;
  for (var f = 3.5; f <= 8.5; f += 0.1) {
    var c = 0.0, z = 0.0;
    for (final (i, p) in inside.indexed) {
      final w = 2 * math.pi * f * p.time;
      c += rest[i] * math.cos(w);
      z += rest[i] * math.sin(w);
    }
    final g = 2 * math.sqrt(c * c + z * z) / inside.length;
    if (g > swing) {
      swing = g;
      swingHz = f;
    }
  }
  // Averaged twice over a fifth of a second nothing is left of a vibrato; at
  // the ends there is less to average.
  List<double> calm(List<double> v) => [
    for (var i = 0; i < v.length; i++) _mean(_cut(v, i - 10, i + 11)),
  ];
  final slow = _cut(calm(calm(rest)), 20, inside.length - 20);
  final power = _mean([for (final r in rest) r * r]);
  final share = power > 0 ? swing * swing / 2 / power : 0.0;
  final swings = swingHz > 3.9 && swingHz < 8.1 && swing >= 15 && share >= 0.5;
  double sinc(double q) => math.sin(math.pi * q) / (math.pi * q);
  return HeldNote(
    seconds: s.seconds,
    entryCents: entryCents,
    entrySeconds: o * _step,
    driftCents: _round(100 * slope * seconds),
    vibrato: swings
        // The window the pitch is read in flattens the swing a little.
        ? (hz: swingHz, cents: swing / sinc(swingHz * _window))
        : null,
    wanderCents: math.sqrt(_mean([for (final r in slow) r * r])),
    unrestCents: math.sqrt(power),
  );
}

// ---- Against what was asked ----

/// What became of one asked note or beat, or of one too many.
enum JuryHit { right, octave, wrong, missed, extra }

class JuryTally {
  const JuryTally(this.hit, {this.asked, this.given, this.off = 0});
  final JuryHit hit;

  /// Places in the question and in the answer.
  final int? asked, given;

  /// Cents for a note, milliseconds for a clap.
  final double off;
}

JuryHit hitOf(double cents) {
  const tolerance = PitchSequenceAligner.defaultToleranceCents;
  if (cents.abs() <= tolerance) return JuryHit.right;
  final octaves = _round(cents / 1200);
  return octaves != 0 && (cents - 1200 * octaves).abs() <= tolerance
      ? JuryHit.octave
      : JuryHit.wrong;
}

class _Path {
  const _Path(this.cost, this.right, this.off, this.hit);
  final int cost, right;
  final double off;
  final JuryHit? hit;
  bool beats(_Path o) =>
      cost < o.cost ||
      (cost == o.cost &&
          (right > o.right || (right == o.right && off < o.off)));
}

/// The rule of [PitchSequenceAligner]: fewest slips in the exact order.
List<JuryTally> alignNotes(List<double> asked, List<double> given) {
  final n = asked.length, m = given.length;
  final c = [for (var i = 0; i <= n; i++) List<_Path?>.filled(m + 1, null)];
  c[0][0] = const _Path(0, 0, 0, null);
  for (var i = 1; i <= n; i++) {
    c[i][0] = _Path(i, 0, 0, JuryHit.missed);
  }
  for (var j = 1; j <= m; j++) {
    c[0][j] = _Path(j, 0, 0, JuryHit.extra);
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final cents = 100 * (given[j - 1] - asked[i - 1]);
      final hit = hitOf(cents), before = c[i - 1][j - 1]!;
      final right = hit == JuryHit.right ? 1 : 0;
      var best = _Path(
        before.cost + 1 - right,
        before.right + right,
        before.off + cents.abs(),
        hit,
      );
      final up = c[i - 1][j]!, left = c[i][j - 1]!;
      final missed = _Path(up.cost + 1, up.right, up.off, JuryHit.missed);
      if (missed.beats(best)) best = missed;
      final extra = _Path(left.cost + 1, left.right, left.off, JuryHit.extra);
      if (extra.beats(best)) best = extra;
      c[i][j] = best;
    }
  }
  final out = <JuryTally>[];
  for (var i = n, j = m; i > 0 || j > 0;) {
    final hit = c[i][j]!.hit!;
    switch (hit) {
      case JuryHit.missed:
        out.add(JuryTally(hit, asked: --i));
      case JuryHit.extra:
        out.add(JuryTally(hit, given: --j));
      case _:
        i--;
        j--;
        out.add(
          JuryTally(hit, asked: i, given: j, off: 100 * (given[j] - asked[i])),
        );
    }
  }
  return out.reversed.toList();
}

/// How far the whole answer lies from the question when its shape is right
/// and only its place is not; null when that is not what happened.
double? shiftOf(List<double> asked, List<double> given) {
  var most = 0, shift = 0.0;
  for (final a in given) {
    for (final b in asked) {
      final s = a - b;
      final right = [
        for (final t in alignNotes([for (final q in asked) q + s], given))
          if (t.hit == JuryHit.right) t,
      ];
      if (right.length > most ||
          (right.length == most && s.abs() < shift.abs())) {
        most = right.length;
        shift = right.isEmpty
            ? 0
            : _median([
                for (final t in right) given[t.given!] - asked[t.asked!],
              ]);
      }
    }
  }
  return shift.abs() > 0.5 && most >= math.max(3, (asked.length * 0.8).ceil())
      ? shift
      : null;
}

/// Whether the claps have so little to do with the rhythm that the jury asks
/// for it again. It never touches the mark. Looks at how many claps fall on
/// a beat at the best speed and start: a missed or an extra clap, or another
/// speed, does not make them unrelated. Draft bounds, chosen on drawn claps.
bool unrelatedClaps(List<int> beats, List<double> claps) {
  const enough = 0.75;
  final n = beats.length, m = claps.length;
  if ((m - n).abs() * 2 > n) return true;
  return 2 * (fitClaps(beats, claps)?.fits ?? 0) / (n + m) <= enough;
}

/// The speed and start at which most [claps] fall on a beat, and how many
/// do: a clap lies at `speed * clap + start` on the rhythm's own clock. Of
/// equals the one that lies closest. Null when nothing can be laid over it.
({int fits, double speed, double start})? fitClaps(
  List<int> beats,
  List<double> claps,
) {
  const window = 90, slowest = 0.45, fastest = 2.2;
  final n = beats.length, m = claps.length;
  ({int fits, double speed, double start})? best;
  var least = double.infinity;
  for (var i = 0; i < n; i++) {
    for (var k = i + 1; k < n; k++) {
      for (var j = 0; j < m; j++) {
        for (var l = j + 1; l < m; l++) {
          final speed = (beats[k] - beats[i]) / (claps[l] - claps[j]);
          if (!(speed >= slowest && speed <= fastest)) continue;
          final start = beats[i] - speed * claps[j];
          var fits = 0, off = 0.0;
          for (var q = 0, p = 0; q < n && p < m;) {
            final d = speed * claps[p] + start - beats[q];
            if (d.abs() <= window) {
              fits++;
              off += d.abs();
              q++;
              p++;
            } else if (d < 0) {
              p++;
            } else {
              q++;
            }
          }
          if (fits > (best?.fits ?? 0) || (fits == best?.fits && off < least)) {
            best = (fits: fits, speed: speed, start: start);
            least = off;
          }
        }
      }
    }
  }
  return best;
}

/// Whether the tuning of a piece nobody accompanied slid, in cents.
typedef TuningDrift = ({int cents, bool moved});

/// Compares notes with themselves: how the same degrees of the scale lie in
/// the first and in the last third of the piece. What a singer does to one
/// degree, or a makam asks of it, is the same in both and falls away. Null
/// unless it is certain beyond the scatter of the notes that the tuning moved
/// (by 30 cents or more), or that it did not (by 20 at most).
TuningDrift? tuningDrift(List<SungNote> notes) {
  const group = 8, moved = 30.0, kept = 20.0;
  if (notes.length < 2 * group) return null;
  // Where the semitones lie around each note, followed through the piece.
  final places = <double>[];
  for (var i = 0; i + group <= notes.length; i++) {
    var c = 0.0, s = 0.0, t = 0.0;
    for (final q in notes.skip(i).take(group)) {
      final w = math.min(1.0, q.seconds);
      c += w * math.cos(2 * math.pi * q.key);
      s += w * math.sin(2 * math.pi * q.key);
      t += w;
    }
    // They share no tuning: half-spoken singing, quarter tones.
    if (math.sqrt(c * c + s * s) / t < 0.7) return null;
    var place = math.atan2(s, c) / (2 * math.pi);
    if (places.isNotEmpty) {
      place += _round(places.last - place);
      if ((place - places.last).abs() > 0.3) return null;
    }
    places.add(place);
  }
  final third = notes.length ~/ 3;
  final early = <int, List<double>>{}, late = <int, List<double>>{};
  for (final (i, q) in notes.indexed) {
    final into = i < third
        ? early
        : i >= notes.length - third
        ? late
        : null;
    if (into == null) continue;
    final place = places[(i - group ~/ 2).clamp(0, places.length - 1)];
    into.putIfAbsent(_round(q.key - place), () => []).add(q.key);
  }
  final off = [
    for (final MapEntry(:key, :value) in early.entries)
      if (late[key] case final after?) 100 * (_mean(after) - _mean(value)),
  ];
  if (off.length < 3) return null;
  final mean = _mean(off);
  final spread = math.sqrt(
    off.fold(0.0, (a, x) => a + (x - mean) * (x - mean)) / (off.length - 1),
  );
  // Few degrees may agree by chance: never surer than this.
  final error = 2.5 * math.max(8, spread) / math.sqrt(off.length);
  if (mean.abs() >= moved && mean.abs() - error >= moved / 2) {
    return (cents: _round(mean), moved: true);
  }
  return mean.abs() + error <= kept
      ? (cents: _round(mean), moved: false)
      : null;
}

/// Whether anything was heard at all in a turn: clearly louder than the room
/// for almost half a second. It does not say that it was an answer. Null
/// when that is not known.
bool? soundHeard(Int16List samples, int rate) {
  const block = 1024, above = 10.0, quietest = -62.0;
  var floor = -60.0, time = 0.0, last = -1.0, heard = 0.0;
  for (var at = 0; at + block <= samples.length; at += block) {
    var energy = 0.0;
    for (var i = at; i < at + block; i++) {
      energy += samples[i] * samples[i];
    }
    final dt = block / rate;
    final db =
        10 * math.log(energy / block / (32768.0 * 32768) + 1e-12) / math.ln10;
    time += dt;
    if (db > -100) {
      // Falls quickly to a quiet room and rises slowly under a long note.
      floor = math.min(
        -42,
        db < floor
            ? floor + (db - floor) * math.min(1, dt * 6)
            : floor + dt * 0.8,
      );
    }
    if (db > floor + above && db > quietest) last = time;
    if (last >= 0 && time - last < 0.3) heard += dt;
  }
  return time < 0.4 ? null : heard >= 0.45;
}
