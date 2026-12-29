import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/exam/jury/jury_music.dart';

/// The music at the exam door is Bach's C major prelude, BWV 846 (public
/// domain), on the owner's own piano recordings; see its README. No other
/// recording may take its place unnoticed.
void main() {
  test('the music at the door is the cleared piano recording', () {
    const path = DoorMusic.asset;
    expect(
      sha256.convert(File(path).readAsBytesSync()).toString(),
      '581feab98a158380996744d2a384d10aae19dc8dba473c57b90e751d225be535',
    );
    expect(File('pubspec.yaml').readAsStringSync(), contains('- $path'));
  });
}
