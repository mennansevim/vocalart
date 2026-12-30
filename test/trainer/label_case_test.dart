import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// TASARIM-SADE-01: labels are written in sentence case. A hand-typed
/// capital label in the app's text comes back easily, so the text is read.
void main() {
  // Names that are written in capitals anywhere.
  const names = {
    ...{'MIDI', 'JSON', 'SATB', 'SSAA', 'TTBB', 'KVKK', 'HTTPS', 'EULA'},
    ...{'PSÇPCCP', 'MTWTFSS'}, // The weekdays' first letters.
  };
  final capitals = RegExp(r'[A-ZÇĞİÖŞÜ]{4,}');
  // `tr('…', '…')` and the choir's `_('…', '…')`: both languages, also when
  // a text goes on over several lines.
  const quoted =
      r"(?:'(?:[^'\\]|\\.)*'\s*|"
      r'"(?:[^"\\]|\\.)*"\s*)+';
  final text = RegExp('\\b(?:tr|_)\\(\\s*($quoted,\\s*$quoted)');

  test('no label is typed in capitals', () {
    final found = <String>[];
    for (final dir in ['lib/trainer', 'lib/choir']) {
      for (final f in Directory(dir).listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        // Developer galleries, never on a learner's screen.
        if (f.path.contains('exercise_designs') ||
            f.path.contains('particle_flow_demo')) {
          continue;
        }
        for (final m in text.allMatches(f.readAsStringSync())) {
          final words = capitals
              .allMatches(m.group(1)!)
              .map((w) => w.group(0)!)
              .where((w) => !names.contains(w));
          if (words.isNotEmpty) found.add('${f.path}: $words');
        }
      }
    }
    expect(found, isEmpty);
  });
}
