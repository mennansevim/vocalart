import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/infrastructure/audio/welcome_sound.dart';

/// KARSILAMA-03: the launch greeting is Pachelbel's Canon (public domain) on
/// the owner's own piano recordings. The choir recording of KARSILAMA-01 has no
/// written permission and must not come back.
void main() {
  const melody = {
    AssetWelcomeSound.asset:
        '3b5c6849bbf9c4661baaa874d13b45f1af2cf1f775ceaeb0eeb1ace36a3bbcdc',
    AssetWelcomeSound.shortAsset:
        '8591263c371ac3bf5307403867b7a8d816f134ac2f401c668698a0651cab4321',
  };

  for (final MapEntry(key: path, value: hash) in melody.entries) {
    test('$path is the cleared piano melody', () {
      expect(sha256.convert(File(path).readAsBytesSync()).toString(), hash);
      expect(File('pubspec.yaml').readAsStringSync(), contains('- $path'));
    });
  }
}
