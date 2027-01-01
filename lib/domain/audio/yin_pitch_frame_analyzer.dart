import 'dart:math' as math;
import 'dart:typed_data';

import 'fft.dart';

enum PitchFrameStatus {
  pitched,
  silence,
  insufficientData,
  invalidInput,
  clipped,
  unreliable,
}

/// Diagnostic evidence only: a periodic signal is not necessarily a singer.
/// This frame is neither a voiced-ratio measurement nor an exercise score.
class PitchFrameEstimate {
  const PitchFrameEstimate._({
    required this.status,
    this.frequencyHz,
    this.rmsDb,
    this.periodicity = 0,
  });

  final PitchFrameStatus status;
  final double? frequencyHz;
  final double? rmsDb;

  /// 1 - CMNDF at the selected integer lag; NOT probability of correct pitch,
  /// human voice, or passing an exercise. Zero when no candidate is accepted.
  final double periodicity;
}

/// Experimental, target-independent YIN-style difference/CMNDF frame core.
/// Uses threshold + the lowest point of that dip + parabolic interpolation;
/// omits YIN's best-local-estimate search. No fallback guesses: a looser
/// threshold is used only next to a pitch the caller already has.
///
/// Synchronous bounded computation; the caller must schedule off the UI isolate
/// before integrating capture. No resampling, VAD, source inference or scoring.
class YinPitchFrameAnalyzer {
  YinPitchFrameAnalyzer({
    this.minFrequencyHz = 50,
    this.maxFrequencyHz = 2000,
    this.silenceDb = -50,
    this.differenceThreshold = 0.15,
    this.maxClippedRatio = 0.01,
  }) {
    if (!minFrequencyHz.isFinite ||
        !maxFrequencyHz.isFinite ||
        minFrequencyHz < 40 ||
        maxFrequencyHz > 2000 ||
        minFrequencyHz >= maxFrequencyHz ||
        !silenceDb.isFinite ||
        silenceDb < -120 ||
        silenceDb > -10 ||
        !differenceThreshold.isFinite ||
        differenceThreshold <= 0 ||
        differenceThreshold > 0.3 ||
        !maxClippedRatio.isFinite ||
        maxClippedRatio < 0 ||
        maxClippedRatio > 0.05) {
      throw ArgumentError('Invalid experimental frame configuration');
    }
  }

  static const version = 'yin-frame-experimental-2';
  static const maxFrameSamples = 8192;
  final double minFrequencyHz;
  final double maxFrequencyHz;
  final double silenceDb;
  final double differenceThreshold;
  final double maxClippedRatio;

  /// Three periods at the lowest configured frequency, plus interpolation room.
  int minimumFrameSamples(int sampleRateHz) {
    _validateRate(sampleRateHz);
    return (3 * sampleRateHz / minFrequencyHz).ceil() + 2;
  }

  int recommendedFrameSamples(int sampleRateHz) {
    final minimum = minimumFrameSamples(sampleRateHz);
    var size = 1;
    while (size < minimum) {
      size *= 2;
    }
    return size;
  }

  void _validateRate(int sampleRateHz) {
    if (sampleRateHz < 8000 || sampleRateHz > 48000) {
      throw ArgumentError.value(sampleRateHz, 'sampleRateHz', '8–48 kHz only');
    }
  }

  /// How far from [analyze]'s `nearHz` a dip may lie, and how shallow it may
  /// be there: a breathy frame inside a held note, never a new pitch.
  static const nearCents = 150.0;
  static const nearDifferenceThreshold = 0.35;

  /// A period up to [maxNearPart] times shorter than the dip found may be
  /// this much shallower; beyond it only a dip nearly as deep counts.
  static const periodPartMargin = 0.1;
  static const maxNearPart = 4;
  static const maxPeriodPart = 8;

  PitchFrameEstimate analyze(
    List<double> samples, {
    required int sampleRateHz,
    double? nearHz,
  }) {
    // Validate bounds before reading or allocating for an untrusted buffer.
    if (sampleRateHz < 8000 ||
        sampleRateHz > 48000 ||
        samples.length > maxFrameSamples) {
      return const PitchFrameEstimate._(status: PitchFrameStatus.invalidInput);
    }
    var sum = 0.0;
    var clipped = 0;
    for (final sample in samples) {
      if (!sample.isFinite || sample.abs() > 1) {
        return const PitchFrameEstimate._(
          status: PitchFrameStatus.invalidInput,
        );
      }
      sum += sample;
      if (sample.abs() >= 0.999) clipped++;
    }
    if (samples.length < minimumFrameSamples(sampleRateHz)) {
      return const PitchFrameEstimate._(
        status: PitchFrameStatus.insufficientData,
      );
    }
    final mean = sum / samples.length;
    final centered = List<double>.generate(
      samples.length,
      (i) => samples[i] - mean,
      growable: false,
    );
    var energy = 0.0;
    for (final sample in centered) {
      energy += sample * sample;
    }
    // Finite dB floor: zero/DC never becomes -Infinity in serialized evidence.
    final rms = math.sqrt(energy / samples.length);
    final rmsDb = rms <= 1e-6
        ? -120.0
        : math.max(-120.0, 20 * math.log(rms) / math.ln10);
    if (clipped / samples.length > maxClippedRatio) {
      return PitchFrameEstimate._(
        status: PitchFrameStatus.clipped,
        rmsDb: rmsDb,
      );
    }
    if (rmsDb <= silenceDb) {
      return PitchFrameEstimate._(
        status: PitchFrameStatus.silence,
        rmsDb: rmsDb,
      );
    }

    // One guard bin on either side permits interpolation at band boundaries.
    final lowest = math.max(2, (sampleRateHz / maxFrequencyHz).floor());
    final highest = (sampleRateHz / minFrequencyHz).ceil();
    final normalized = _normalizedDifference(
      _withoutBreath(centered, sampleRateHz),
      highest,
    );
    final around = math.pow(2, nearCents / 1200);
    final minLag = nearHz == null
        ? lowest
        : math.max(lowest, (sampleRateHz / nearHz / around).floor());
    final maxLag = nearHz == null
        ? highest
        : math.min(highest, (sampleRateHz / nearHz * around).ceil());
    final threshold = nearHz == null
        ? differenceThreshold
        : math.max(differenceThreshold, nearDifferenceThreshold);
    var deepest = minLag;
    for (var l = minLag; l <= maxLag; l++) {
      if (normalized[l] < normalized[deepest]) deepest = l;
    }
    if (normalized[deepest] < threshold) {
      final lag = _period(normalized, deepest, minLag, threshold);
      final left = normalized[lag - 1];
      final middle = normalized[lag];
      final right = normalized[lag + 1];
      final denominator = left - 2 * middle + right;
      final adjustment = denominator > 0
          ? ((left - right) / (2 * denominator)).clamp(-0.5, 0.5)
          : 0.0;
      final frequency = sampleRateHz / (lag + adjustment);
      // Do not search a later octave to force an out-of-band candidate in-band.
      if (frequency >= minFrequencyHz && frequency <= maxFrequencyHz) {
        return PitchFrameEstimate._(
          status: PitchFrameStatus.pitched,
          frequencyHz: frequency,
          rmsDb: rmsDb,
          periodicity: (1 - middle).clamp(0.0, 1.0),
        );
      }
    }
    return PitchFrameEstimate._(
      status: PitchFrameStatus.unreliable,
      rmsDb: rmsDb,
    );
  }

  /// The shortest lag that repeats nearly as well as [deepest].
  ///
  /// Every multiple of a period repeats as well as the period itself, so the
  /// deepest dip may lie an octave or more too low. A resonance of the voice
  /// makes a dip too, far too high, but a much shallower one than the period.
  static int _period(
    Float64List normalized,
    int deepest,
    int minLag,
    double threshold,
  ) {
    final limit = _nearlyAsDeep(_depth(normalized, deepest));
    var period = deepest;
    for (var lag = minLag; lag < deepest; lag++) {
      if (normalized[lag] >= threshold) continue;
      // The bottom of the whole dip. Its first local minimum is, in a breathy
      // voice, a ripple on the way down, which reads every note too high.
      var bottom = lag;
      for (; lag <= deepest && normalized[lag] < threshold; lag++) {
        if (normalized[lag] < normalized[bottom]) bottom = lag;
      }
      if (_depth(normalized, bottom) < limit) {
        period = bottom;
        break;
      }
    }
    period = _wholePart(normalized, deepest, period, minLag);
    return _wholePart(normalized, period, period, minLag);
  }

  /// A dip at a whole part of [multiple], shorter than [period], or [period].
  ///
  /// In noise, and while one note still rings in the next, the dip of the
  /// period itself is shallower than its multiples and may even end just over
  /// the threshold. It is then known by where it lies.
  static int _wholePart(
    Float64List normalized,
    int multiple,
    int period,
    int minLag,
  ) {
    final depth = _depth(normalized, multiple);
    for (var part = maxPeriodPart; part > 1; part--) {
      final reach = math.max(2, multiple ~/ (part * 25));
      final centre = (multiple / part).round();
      if (centre - reach <= minLag) continue;
      if (centre + reach >= period) break;
      var best = centre;
      for (var l = centre - reach; l <= centre + reach; l++) {
        if (normalized[l] < normalized[best]) best = l;
      }
      // At the edge it is the slope of another dip, not the bottom of one.
      if ((best - centre).abs() < reach &&
          _depth(normalized, best) <
              (part > maxNearPart
                  ? _nearlyAsDeep(depth)
                  : depth + periodPartMargin)) {
        return best;
      }
    }
    return period;
  }

  static double _nearlyAsDeep(double depth) => 1.6 * depth + 0.01;

  /// How deep the dip at [lag] is between the samples: a short period falls
  /// between two of them and would look shallower than its multiples.
  static double _depth(Float64List normalized, int lag) {
    final left = normalized[lag - 1], right = normalized[lag + 1];
    final middle = normalized[lag];
    final bend = left - 2 * middle + right;
    if (bend <= 0) return middle;
    return math.max(0, middle - (left - right) * (left - right) / (8 * bend));
  }

  /// Three running means, each silent at 4 kHz: breath lies mostly above the
  /// highest pitch looked for and would bury the period of a soft note. The
  /// level is still that of the unfiltered window.
  static List<double> _withoutBreath(List<double> x, int sampleRateHz) {
    final width = sampleRateHz ~/ 4000;
    var out = x;
    for (var pass = 0; pass < 3; pass++) {
      var sum = 0.0;
      for (var i = 0; i < width - 1; i++) {
        sum += out[i];
      }
      final next = Float64List(out.length - width + 1);
      for (var i = 0; i < next.length; i++) {
        sum += out[i + width - 1];
        next[i] = sum / width;
        sum -= out[i];
      }
      out = next;
    }
    return out;
  }

  /// YIN's difference function over a fixed window, divided by its running
  /// mean. The products come from one FFT: d(lag) = E(0) + E(lag) - 2 r(lag).
  static Float64List _normalizedDifference(List<double> x, int maxLag) {
    final window = x.length - maxLag - 1;
    final size = ceilPow2(x.length);
    // Two real signals in one transform: the window and the whole frame.
    final re = Float64List(size), im = Float64List(size);
    for (var i = 0; i < x.length; i++) {
      if (i < window) re[i] = x[i];
      im[i] = x[i];
    }
    fft(re, im, inverse: false);
    final cRe = Float64List(size), cIm = Float64List(size);
    for (var k = 0; k < size; k++) {
      final m = (size - k) % size;
      final aRe = (re[k] + re[m]) / 2, aIm = (im[k] - im[m]) / 2;
      final bRe = (im[k] + im[m]) / 2, bIm = (re[m] - re[k]) / 2;
      cRe[k] = aRe * bRe + aIm * bIm;
      cIm[k] = aRe * bIm - aIm * bRe;
    }
    fft(cRe, cIm, inverse: true);
    var first = 0.0;
    for (var i = 0; i < window; i++) {
      first += x[i] * x[i];
    }
    final normalized = Float64List(maxLag + 2)..[0] = 1;
    var moved = first, cumulative = 0.0;
    for (var lag = 1; lag <= maxLag + 1; lag++) {
      final out = x[lag - 1], into = x[lag - 1 + window];
      moved += into * into - out * out;
      final difference = math.max(0.0, first + moved - 2 * cRe[lag] / size);
      cumulative += difference;
      normalized[lag] = cumulative > 0 ? difference * lag / cumulative : 1;
    }
    return normalized;
  }
}
