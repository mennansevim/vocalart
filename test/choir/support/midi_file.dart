import 'dart:convert';

List<int> _u32(int v) => [v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255];

List<int> _vlq(int v) {
  final out = [v & 0x7F];
  for (var r = v >> 7; r > 0; r >>= 7) {
    out.insert(0, r & 0x7F | 0x80);
  }
  return out;
}

List<int> _chunk(String tag, List<int> body) => [
  ...ascii.encode(tag),
  ..._u32(body.length),
  ...body,
];

/// A track of notes as (key, length in quarters), one after the other.
List<int> _track(String name, List<(int, int)> notes) => _chunk('MTrk', [
  0,
  0xFF,
  0x03,
  name.length,
  ...ascii.encode(name),
  for (final (key, quarters) in notes) ...[
    0,
    0x90,
    key,
    90,
    ..._vlq(quarters * 480),
    0x80,
    key,
    0,
  ],
  0,
  0xFF,
  0x2F,
  0,
]);

/// [bars] bars of 4/4 at 120 bpm. The soprano holds one note through bars
/// 2 and 3 and sings one note a bar elsewhere; the alto sings quarters.
List<int> fourBarSatb({int bars = 4}) => [
  ..._chunk('MThd', [0, 1, 0, 3, 480 >> 8, 480 & 255]),
  ..._chunk('MTrk', [0, 0xFF, 0x58, 4, 4, 2, 24, 8, 0, 0xFF, 0x2F, 0]),
  ..._track('Soprano', [
    (72, 4),
    (74, 8),
    for (var b = 3; b < bars; b++) (72 + b % 3, 4),
  ]),
  ..._track('Alto', [for (var q = 0; q < bars * 4; q++) (60 + q % 5, 1)]),
];

/// Any number of named tracks at 120 bpm in 4/4; a null key is a rest and
/// lengths are ticks (480 = one quarter = half a second).
List<int> midiOf(Map<String, List<(int?, int)>> tracks) => [
  ..._chunk('MThd', [0, 1, 0, tracks.length + 1, 480 >> 8, 480 & 255]),
  ..._chunk('MTrk', [0, 0xFF, 0x58, 4, 4, 2, 24, 8, 0, 0xFF, 0x2F, 0]),
  for (final MapEntry(key: name, value: notes) in tracks.entries)
    ..._chunk('MTrk', [
      0,
      0xFF,
      0x03,
      name.length,
      ...ascii.encode(name),
      ..._events(notes),
      0xFF,
      0x2F,
      0,
    ]),
];

/// Delta times carry a rest over to the next event; the last one is the
/// end-of-track event's.
List<int> _events(List<(int?, int)> notes) {
  final out = <int>[];
  var wait = 0;
  for (final (key, ticks) in notes) {
    if (key == null) {
      wait += ticks;
      continue;
    }
    out.addAll([..._vlq(wait), 0x90, key, 90, ..._vlq(ticks), 0x80, key, 0]);
    wait = 0;
  }
  return out..addAll(_vlq(wait));
}

/// Four voices over [bars] pairs of bars: two half notes, then a half note
/// and a half rest, so each voice breathes and enters again.
List<int> breathingSatb({int pairs = 3}) {
  List<(int?, int)> line(List<int> keys) => [
    for (var i = 0; i < pairs; i++) ...[
      (keys[i % 3], 960),
      (keys[(i + 1) % 3], 960),
      (keys[(i + 2) % 3], 960),
      (null, 960),
    ],
  ];
  return midiOf({
    'Soprano': line([72, 74, 76]),
    'Alto': line([67, 65, 67]),
    'Tenor': line([60, 59, 57]),
    'Bass': line([48, 50, 45]),
  });
}
