import 'dart:convert';
import 'dart:typed_data';

import '../domain/choir.dart';

/// Three short four-part pieces written for the sample choir
/// (KORO-ORNEK-01). Nobody else's music: simple chords, one of them high and
/// fast on purpose so that the board has something to show.
enum SamplePiece {
  /// Calm, in the middle of every part.
  chorale,

  /// High for the sopranos and tenors, low for the basses, with fast bars.
  concert,

  /// Low and narrow.
  lullaby,
}

/// The track of each part in [sampleSmf].
const samplePieceParts = {
  1: ChoirPart.soprano,
  2: ChoirPart.alto,
  3: ChoirPart.tenor,
  4: ChoirPart.bass,
};

/// Soprano, alto, tenor and bass keys; the third number is the length in
/// quarters.
typedef _Chord = (List<int>, int);

const _chorale = <_Chord>[
  ([72, 67, 64, 48], 2),
  ([74, 67, 59, 55], 2),
  ([72, 64, 60, 45], 2),
  ([72, 65, 60, 53], 2),
  ([72, 67, 60, 52], 2),
  ([74, 65, 57, 50], 2),
  ([71, 67, 62, 55], 4),
  ([72, 64, 57, 45], 2),
  ([71, 64, 55, 52], 2),
  ([69, 65, 60, 53], 2),
  ([67, 64, 60, 48], 2),
  ([69, 65, 57, 50], 2),
  ([71, 62, 55, 43], 2),
  ([72, 64, 55, 48], 4),
];

const _concert = <_Chord>[
  ([74, 69, 66, 50], 4),
  ([76, 69, 61, 45], 4),
  ([78, 71, 66, 47], 4),
  ([79, 71, 67, 43], 4),
  ([81, 69, 69, 50], 4),
  ([81, 73, 69, 45], 4),
  ([83, 74, 66, 47], 4),
  ([83, 71, 67, 40], 4),
  ([81, 69, 69, 45], 4),
  ([78, 69, 66, 50], 4),
  ([76, 69, 61, 45], 4),
  ([74, 66, 57, 50], 4),
];

/// Bars of [_concert] where the altos run in eighths, and their notes.
const _runs = {
  4: [69, 71, 69, 66, 69, 71, 73, 71],
  8: [69, 71, 73, 74, 73, 71, 69, 73],
};

const _lullaby = <_Chord>[
  ([71, 62, 59, 55], 4),
  ([72, 64, 60, 48], 4),
  ([71, 62, 59, 55], 4),
  ([69, 62, 57, 50], 4),
  ([67, 64, 59, 52], 4),
  ([67, 64, 60, 48], 4),
  ([66, 62, 57, 50], 4),
  ([67, 62, 59, 43], 4),
];

/// [piece] as a MIDI file with one named track for each part.
Uint8List sampleSmf(SamplePiece piece) {
  final (chords, bpm) = switch (piece) {
    SamplePiece.chorale => (_chorale, 84),
    SamplePiece.concert => (_concert, 116),
    SamplePiece.lullaby => (_lullaby, 72),
  };
  final tempo = 60000000 ~/ bpm;
  List<(int, int)> line(int part) => [
    for (final (bar, (keys, quarters)) in chords.indexed)
      if (piece == SamplePiece.concert && part == 1 && _runs[bar] != null)
        for (final key in _runs[bar]!) (key, _quarter ~/ 2)
      else
        (keys[part], quarters * _quarter),
  ];
  return Uint8List.fromList([
    ..._chunk('MThd', [0, 1, 0, 5, _quarter >> 8, _quarter & 255]),
    ..._chunk('MTrk', [
      ...[0, 0xFF, 0x58, 4, 4, 2, 24, 8],
      ...[0, 0xFF, 0x51, 3, tempo >> 16 & 255, tempo >> 8 & 255, tempo & 255],
      ...[0, 0xFF, 0x2F, 0],
    ]),
    for (final (i, name) in const ['Soprano', 'Alto', 'Tenor', 'Bass'].indexed)
      ..._chunk('MTrk', [
        ...[0, 0xFF, 0x03, name.length, ...ascii.encode(name)],
        for (final (key, ticks) in line(i)) ...[
          ...[0, 0x90, key, 90],
          ..._length(ticks),
          ...[0x80, key, 0],
        ],
        ...[0, 0xFF, 0x2F, 0],
      ]),
  ]);
}

const _quarter = 480;

List<int> _chunk(String tag, List<int> body) => [
  ...ascii.encode(tag),
  for (final shift in const [24, 16, 8, 0]) body.length >> shift & 255,
  ...body,
];

List<int> _length(int ticks) => [
  if (ticks > 0x3FFF) ticks >> 14 & 0x7F | 0x80,
  if (ticks > 0x7F) ticks >> 7 & 0x7F | 0x80,
  ticks & 0x7F,
];
