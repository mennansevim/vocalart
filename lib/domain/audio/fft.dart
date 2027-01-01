import 'dart:math' as math;
import 'dart:typed_data';

int ceilPow2(int v) {
  var size = 1;
  while (size < v) {
    size <<= 1;
  }
  return size;
}

/// In-place iterative radix-2 complex FFT; the inverse is unscaled.
void fft(Float64List re, Float64List im, {required bool inverse}) {
  final n = re.length;
  for (var i = 1, j = 0; i < n; i++) {
    var bit = n >> 1;
    for (; j & bit != 0; bit >>= 1) {
      j ^= bit;
    }
    j ^= bit;
    if (i < j) {
      final tr = re[i];
      re[i] = re[j];
      re[j] = tr;
      final ti = im[i];
      im[i] = im[j];
      im[j] = ti;
    }
  }
  for (var len = 2; len <= n; len <<= 1) {
    final angle = (inverse ? 2 : -2) * math.pi / len;
    final wRe = math.cos(angle);
    final wIm = math.sin(angle);
    final half = len >> 1;
    for (var start = 0; start < n; start += len) {
      var curRe = 1.0;
      var curIm = 0.0;
      for (var k = 0; k < half; k++) {
        final a = start + k;
        final b = a + half;
        final tRe = re[b] * curRe - im[b] * curIm;
        final tIm = re[b] * curIm + im[b] * curRe;
        re[b] = re[a] - tRe;
        im[b] = im[a] - tIm;
        re[a] += tRe;
        im[a] += tIm;
        final nextRe = curRe * wRe - curIm * wIm;
        curIm = curRe * wIm + curIm * wRe;
        curRe = nextRe;
      }
    }
  }
}
