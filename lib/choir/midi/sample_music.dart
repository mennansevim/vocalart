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

/// Chords, quarters a minute, and sharps in the key signature (all major).
(List<_Chord>, int, int) _written(SamplePiece piece) => switch (piece) {
  SamplePiece.chorale => (_chorale, 84, 0),
  SamplePiece.concert => (_concert, 116, 2),
  SamplePiece.lullaby => (_lullaby, 72, 1),
};

/// What [part] (0 soprano … 3 bass) sings: each key with its length in
/// eighths.
List<(int key, int eighths)> _line(SamplePiece piece, int part) => [
  for (final (bar, (keys, quarters)) in _written(piece).$1.indexed)
    if (piece == SamplePiece.concert && part == 1 && _runs[bar] != null)
      for (final key in _runs[bar]!) (key, 1)
    else
      (keys[part], quarters * 2),
];

/// [piece] as a MIDI file with one named track for each part.
Uint8List sampleSmf(SamplePiece piece) {
  final tempo = 60000000 ~/ _written(piece).$2;
  List<(int, int)> line(int part) => [
    for (final (key, eighths) in _line(piece, part))
      (key, eighths * _quarter ~/ 2),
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

/// [piece] as a four-stave score in MusicXML, from the same notes as
/// [sampleSmf]. The printed pages in assets/sample_choir are made from it
/// (assets/sample_choir/README.md).
String sampleMusicXml(SamplePiece piece, String title) {
  final (_, bpm, sharps) = _written(piece);
  const names = ['Soprano', 'Alto', 'Tenor', 'Bas'];
  const steps = [
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B',
  ];
  final out = StringBuffer(
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<score-partwise version="4.0">\n'
    '<work><work-title>$title</work-title></work>\n'
    '<identification><creator type="composer">Vocalart</creator>'
    '</identification>\n<part-list>\n'
    '<part-group type="start" number="1"><group-symbol>bracket'
    '</group-symbol></part-group>\n',
  );
  for (final (i, name) in names.indexed) {
    out.writeln(
      '<score-part id="P${i + 1}"><part-name>$name</part-name>'
      '<part-abbreviation>${name[0]}.</part-abbreviation></score-part>',
    );
  }
  out.writeln('<part-group type="stop" number="1"/>\n</part-list>');
  for (var part = 0; part < names.length; part++) {
    out.writeln('<part id="P${part + 1}">');
    var at = 0;
    final line = _line(piece, part);
    final length = line.fold(0, (sum, n) => sum + n.$2);
    for (final (key, eighths) in line) {
      if (at % 8 == 0) {
        out.writeln('<measure number="${at ~/ 8 + 1}">');
        if (at == 0) {
          final (sign, on, down) = switch (part) {
            2 => ('G', 2, '<clef-octave-change>-1</clef-octave-change>'),
            3 => ('F', 4, ''),
            _ => ('G', 2, ''),
          };
          out.writeln(
            '<attributes><divisions>2</divisions><key><fifths>$sharps'
            '</fifths></key><time><beats>4</beats><beat-type>4</beat-type>'
            '</time><clef><sign>$sign</sign><line>$on</line>$down</clef>'
            '</attributes>',
          );
          if (part == 0) {
            out.writeln(
              '<direction placement="above"><direction-type><metronome>'
              '<beat-unit>quarter</beat-unit><per-minute>$bpm</per-minute>'
              '</metronome></direction-type><sound tempo="$bpm"/></direction>',
            );
          }
        }
      }
      final step = steps[key % 12];
      final type = switch (eighths) {
        1 => 'eighth',
        4 => 'half',
        _ => 'whole',
      };
      out.writeln(
        '<note><pitch><step>${step[0]}</step>'
        '${step.length > 1 ? '<alter>1</alter>' : ''}'
        '<octave>${key ~/ 12 - 1}</octave></pitch><duration>$eighths'
        '</duration><type>$type</type>'
        '${at == 0 ? '<lyric><syllabic>single</syllabic><text>a</text></lyric>' : ''}'
        '</note>',
      );
      at += eighths;
      if (at % 8 == 0) {
        if (at == length) {
          out.writeln(
            '<barline location="right"><bar-style>light-heavy</bar-style>'
            '</barline>',
          );
        }
        out.writeln('</measure>');
      }
    }
    out.writeln('</part>');
  }
  out.writeln('</score-partwise>');
  return out.toString();
}
