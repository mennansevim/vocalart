import 'dart:math' as math;
import 'dart:typed_data';

import 'jury_measure.dart';

// Which part of what was heard is the answer (SINAV-KALABALIK-01).
//
// People start over, give the answer twice, or say something first. Like a
// juror, the exam takes the last whole go: whoever begins again takes back
// what came before. Nothing here looks at what was asked but how many notes
// or claps it had, so a go is never chosen because it was the better one.
// All bounds are drafts, chosen on drawn voices and on spoken recordings.

/// A quiet moment this long can part two goes; a breath between two notes is
/// shorter.
const _part = .45;

/// The pause between two goes is clearly longer than any inside of one. When
/// the count is just what was asked, it need only not be shorter.
const _longer = 1.25;

/// The elements `from` up to (not with) `to` that are the answer, out of
/// `gaps.length + 1`. [gaps]: seconds between one element and the next.
/// [asked]: how many the question had.
///
/// It is the stretch between two pauses, or the ends, that has as many
/// elements as were asked, or comes closest; of equals the last one. All of
/// it unless something can clearly be left out: a pause in the middle of one
/// answer does not part it.
(int, int) answerWithin(List<double> gaps, int asked, {double part = _part}) {
  final n = gaps.length + 1;
  final cuts = [
    0,
    for (final (i, g) in gaps.indexed)
      if (g >= part) i + 1,
    n,
  ];
  if (cuts.length == 2) return (0, n);
  // Off by one still is the whole of a longer question: a note left out.
  final slack = asked >= 6 ? 1 : 0;
  var best = (0, n), least = (n - asked).abs();
  for (var a = 0; a < cuts.length - 1; a++) {
    for (var b = a + 1; b < cuts.length; b++) {
      final from = cuts[a], to = cuts[b], off = (to - from - asked).abs();
      final apart = from >= best.$2 && best.$2 - best.$1 < n;
      if (!(off < least || off == least || (apart && off <= slack))) continue;
      var inside = 0.0;
      for (var i = from; i < to - 1; i++) {
        inside = math.max(inside, gaps[i]);
      }
      final needed = off == 0 ? inside : _longer * inside;
      if (from > 0 && gaps[from - 1] < needed) continue;
      if (to < n && gaps[to - 1] < needed) continue;
      if (off == least && from <= best.$1) continue;
      best = (from, to);
      least = math.min(least, off);
    }
  }
  return best;
}

/// The one note of a single-note answer among [notes]: the last one that was
/// held. Words before or after it are not held.
SungNote? heldLast(List<SungNote> notes, {double least = .3}) {
  SungNote? found;
  for (final n in notes) {
    if (n.seconds < least) continue;
    // Two of them without a pause are one try that found its way.
    if (found != null &&
        n.from - found.to < _part &&
        n.seconds < found.seconds) {
      continue;
    }
    found = n;
  }
  return found;
}

/// The share of the voiced time in which the pitch stays where it is, 0–1.
/// Someone who sings holds each note; in speech the pitch hardly ever rests.
/// On 147 spoken recordings 19 of 20 stay under 0.2, drawn singing with and
/// without a wide vibrato lies above 0.75.
double steadyShare(List<PitchPoint> track) {
  const least = 20, width = 1.0, reach = 4;
  final runs = <List<double>>[];
  PitchPoint? before;
  for (final p in track) {
    if (p.key == null) continue;
    if (before == null || p.time - before.time > .055) runs.add([]);
    runs.last.add(p.key!);
    before = p;
  }
  var all = 0, steady = 0;
  for (final run in runs) {
    all += run.length;
    // Half a swing of a vibrato wide.
    final k = [
      for (var i = 0; i < run.length; i++)
        () {
          final a = math.max(0, i - reach);
          final b = math.min(run.length, i + reach + 1);
          var sum = 0.0;
          for (var j = a; j < b; j++) {
            sum += run[j];
          }
          return sum / (b - a);
        }(),
    ];
    var counted = 0;
    for (var a = 0; a < k.length; a++) {
      var low = k[a], high = k[a], e = a;
      for (; e < k.length; e++) {
        low = math.min(low, k[e]);
        high = math.max(high, k[e]);
        if (high - low > width) break;
      }
      if (e - a < least) continue;
      steady += e - math.max(a, counted);
      counted = e;
    }
  }
  return all == 0 ? 0 : steady / all;
}

/// Whether the voice in [track] was talking: a question to the jury, a word
/// to oneself. A draft bound; whoever asks must also look at what was right,
/// for an unsteady voice is still a voice that sings.
bool spoken(List<PitchPoint> track) => steadyShare(track) < .25;

/// Whether what passed for claps [at] these milliseconds were syllables: a
/// clap is gone within a tenth of a second, a vowel goes on and has a pitch.
/// Whoever counts aloud over their claps does clap.
bool syllables(List<int> at, Float64List x, int rate, List<PitchPoint> track) {
  if (at.isEmpty) return false;
  double power(int from, int to) {
    var sum = 0.0;
    final end = math.min(x.length, to);
    for (var i = math.max(0, from); i < end; i++) {
      sum += x[i] * x[i];
    }
    return sum / math.max(1, to - from);
  }

  int samples(num ms) => (ms * rate / 1000).round();
  final falls = <double>[];
  var voiced = 0;
  for (final ms in at) {
    var top = 1e-12;
    for (var k = 0; k < 40; k += 5) {
      top = math.max(top, power(samples(ms + k), samples(ms + k + 5)));
    }
    final after = power(samples(ms + 60), samples(ms + 120));
    falls.add(10 * math.log(top / (after + 1e-12)) / math.ln10);
    final pitch = track.where(
      (p) => p.key != null && p.time * 1000 >= ms && p.time * 1000 <= ms + 150,
    );
    if (pitch.length >= 4) voiced++;
  }
  falls.sort();
  return voiced * 2 >= at.length && falls[(falls.length - 1) ~/ 2] < 14;
}
