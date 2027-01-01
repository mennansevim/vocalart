// Writes the sample choir's scores as MusicXML, next to this file. MuseScore
// prints them to assets/sample_choir/*.pdf (see the README there).
import 'dart:io';

import 'package:resonia/choir/midi/sample_music.dart';

void main() {
  const titles = {
    SamplePiece.chorale: 'Örnek Koral',
    SamplePiece.concert: 'Örnek Konser Parçası',
    SamplePiece.lullaby: 'Örnek Ninni',
  };
  for (final MapEntry(key: piece, value: title) in titles.entries) {
    File.fromUri(
      Platform.script.resolve('${piece.name}.musicxml'),
    ).writeAsStringSync(sampleMusicXml(piece, title));
  }
}
