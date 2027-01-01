import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/test_cache.dart';

void main() {
  const repo = {
    'lib/a.dart': "import 'b.dart';\nfinal p = 'assets/piano/\$note.mp3';",
    'lib/b.dart': "export 'package:resonia/c.dart';",
    'lib/c.dart': "part 'd.dart';",
    'lib/d.dart': "part of 'c.dart';",
    'lib/other.dart': '// site/drive.html',
    'assets/piano/c4.mp3': '',
    'assets/piano/d4.mp3': '',
    'assets/jury/a.webp': '',
    'site/drive.html': '',
    'pubspec.yaml': '',
  };
  Set<String>? inputs(String source) => TestInputs(
    {...repo.keys, 'test/x/a_test.dart'},
    (path) => path == 'test/x/a_test.dart' ? source : repo[path] ?? '',
  ).of('test/x/a_test.dart');

  test('a test depends on all it imports and the assets named there', () {
    expect(inputs("import 'package:resonia/a.dart';"), {
      'test/x/a_test.dart',
      'lib/a.dart',
      'lib/b.dart',
      'lib/c.dart',
      'lib/d.dart',
      'assets/piano/c4.mp3',
      'assets/piano/d4.mp3',
    });
  });

  test('repository files and folders it names count too', () {
    expect(
      inputs("final a = File('site/drive.html');"),
      contains('site/drive.html'),
    );
    expect(inputs("Directory('lib').listSync();"), contains('lib/other.dart'));
    expect(
      inputs("File('\${root.path}/pubspec.yaml');"),
      contains('pubspec.yaml'),
    );
    expect(inputs("File('\${tmp.path}/take.wav');"), {'test/x/a_test.dart'});
    expect(inputs("Lesson(id: 'lib');"), {'test/x/a_test.dart'});
  });

  test('what cannot be told runs every time', () {
    expect(inputs("import 'gone.dart';"), isNull);
    expect(inputs("Process.run('ls', []);"), isNull);
    expect(inputs("Platform.environment['X'];"), isNull);
  });

  const files = {'test/a_test.dart', 'test/b_test.dart', 'test/c_test.dart'};
  Map<String, Object?> group(int id, int suite, String name, int count) => {
    'type': 'group',
    'group': {
      'id': id,
      'suiteID': suite,
      'parentID': name.isEmpty ? null : 0,
      'name': name,
      'testCount': count,
    },
  };
  List<Map<String, Object?>> run(
    int id,
    List<int> groups, {
    String result = 'success',
    bool hidden = false,
  }) => [
    {
      'type': 'testStart',
      'test': {'id': id, 'groupIDs': groups},
    },
    {'type': 'testDone', 'testID': id, 'result': result, 'hidden': hidden},
  ];
  Set<String> passed(List<Map<String, Object?>> events) =>
      passedFiles([...events.map(jsonEncode), '{"type":"testSt'], files);

  final bundle = [
    {
      'type': 'suite',
      'suite': {
        'id': 1,
        'path': '/r/.dart_tool/test_bundles/plain_1_test.dart',
      },
    },
    group(2, 1, '', 3),
    group(3, 1, 'test/a_test.dart', 2),
    group(4, 1, 'test/b_test.dart', 1),
  ];

  test('a file passes alone in a bundle where another fails', () {
    expect(
      passed([
        ...bundle,
        ...run(10, [2, 3]),
        ...run(11, [2, 3]),
        ...run(12, [2, 4], result: 'failure'),
      ]),
      {'test/a_test.dart'},
    );
  });

  test('a file that did not finish or failed in set-up has not passed', () {
    expect(
      passed([
        ...bundle,
        ...run(10, [2, 3]),
      ]),
      isEmpty,
    );
    expect(
      passed([
        ...bundle,
        ...run(9, [2, 4], result: 'error', hidden: true),
        ...run(12, [2, 4]),
      ]),
      isEmpty,
    );
  });

  test('an error after a test was done takes its pass back', () {
    expect(
      passed([
        ...bundle,
        ...run(12, [2, 4]),
        {'type': 'error', 'testID': 12},
      ]),
      isEmpty,
    );
  });

  test('a file on its own is known by its path', () {
    expect(
      passed([
        {
          'type': 'suite',
          'suite': {'id': 5, 'path': '/r/test/c_test.dart'},
        },
        group(6, 5, '', 1),
        ...run(20, [6]),
      ]),
      {'test/c_test.dart'},
    );
  });

  test('a pass is believed for a week', () {
    final dir = Directory.systemTemp.createTempSync('passes');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = PassStore(Directory('${dir.path}/deep/store'));
    expect(store.has('k'), isFalse);
    store.add(['k', 'old']);
    expect(store.has('k'), isTrue);
    final later = DateTime.now().add(passLifetime);
    expect(store.has('k', now: later), isFalse);
    File(
      '${store.dir.path}/old',
    ).setLastModifiedSync(DateTime.now().subtract(passLifetime));
    store.dropOld();
    expect(store.dir.listSync().length, 1);
  });
}
