import 'dart:convert';
import 'dart:io';

/// TEST-HIZ-02: a test file whose inputs are the same as when it last passed is
/// not run again. Its key is the content of everything it can read: the code it
/// imports (and what that imports), the assets and repository files named in
/// that code, the packages and the Flutter version. Nothing depends on git
/// history, so a pass counts in every worktree, before and after a merge.
///
/// What a key cannot see is the clock and plain bad luck, so a pass is believed
/// for [passLifetime] only, and `--all` believes none.
const passLifetime = Duration(days: 7);

/// Raise when the way tests are run changes what a pass means.
const _format = 'v1';

const _config = 'test/flutter_test_config.dart';
const _sharedByAll = [
  // Content only: the app code they import is not under test through them.
  'test/support/fresh_app_state.dart',
  'tool/test_bundles.dart',
];

/// Read the machine, not the repository: always run.
final _readsMachine = RegExp(
  r'\bProcess\.(run|start)|\bPlatform\.environment\b|\bHttpOverrides\b',
);
final _directive = RegExp(
  r'^\s*(?:import|export|part(?!\s+of\b))\s+([^;]*);',
  multiLine: true,
);
final _dartUri = RegExp(r'''['"]([^'"\n]+\.dart)['"]''');
final _literal = RegExp(r"""'([^'\n]*)'|"([^"\n]*)["]""");
final _interpolation = RegExp(r'\$(\{[^}]*\}|\w+)');

/// What each test file depends on, from the files of one checkout.
class TestInputs {
  /// [files] are the repository's files; [read] gives a file's text.
  TestInputs(Iterable<String> files, this.read) : files = files.toSet() {
    for (final path in this.files) {
      for (var at = path.indexOf('/'); at > 0; at = path.indexOf('/', at + 1)) {
        (_folders[path.substring(0, at)] ??= []).add(path);
      }
    }
  }

  final Set<String> files;
  final String Function(String path) read;
  final _folders = <String, List<String>>{};
  final _imports = <String, Set<String>?>{};
  final _named = <String, Set<String>>{};

  /// Every file that [test] depends on, or null when that cannot be told and
  /// the test has to run each time.
  Set<String>? of(String test) {
    if (_readsMachine.hasMatch(read(test))) return null;
    final code = {test, if (files.contains(_config)) _config};
    final open = [...code];
    while (open.isNotEmpty) {
      final next = _importsOf(open.removeLast());
      if (next == null) return null;
      open.addAll(next.where(code.add));
    }
    return {
      ...code,
      for (final path in code) ..._namedIn(path),
      ..._sharedByAll.where(files.contains),
    };
  }

  Set<String>? _importsOf(String path) => _imports.putIfAbsent(path, () {
    final found = <String>{};
    for (final directive in _directive.allMatches(read(path))) {
      for (final match in _dartUri.allMatches(directive[1]!)) {
        final uri = match[1]!;
        final String target;
        if (uri.startsWith('package:resonia/')) {
          target = 'lib/${uri.substring('package:resonia/'.length)}';
        } else if (uri.contains(':')) {
          continue;
        } else {
          target = Uri.parse(path).resolve(uri).path;
        }
        if (!files.contains(target)) return null;
        found.add(target);
      }
    }
    return found;
  });

  /// Files and whole folders named by the strings in [path]. A name that is
  /// only known at run time counts as its folder.
  Set<String> _namedIn(String path) => _named.putIfAbsent(path, () {
    final app = path.startsWith('lib/');
    final opensFolders = app || read(path).contains('Directory');
    final found = <String>{};
    for (final match in _literal.allMatches(read(path))) {
      var name = match[1] ?? match[2]!;
      // '${root.path}/test' names test.
      final start = _interpolation.matchAsPrefix(name);
      if (start != null) name = name.substring(start.end);
      if (name.startsWith('/')) name = name.substring(1);
      final cut = name.indexOf(r'$');
      if (cut >= 0) name = name.substring(0, cut);
      // The app can only reach the repository through its assets.
      if (app && name != 'assets' && !name.startsWith('assets/')) continue;
      // An id such as 'test' is no folder where none is ever opened.
      if (!opensFolders && _folders.containsKey(name) && !name.contains('/')) {
        continue;
      }
      while (name.isNotEmpty) {
        if (files.contains(name)) {
          found.add(name);
          break;
        }
        if (_folders[name] case final inside?) {
          found.addAll(inside);
          break;
        }
        final slash = name.lastIndexOf('/');
        name = slash < 0 ? '' : name.substring(0, slash);
      }
    }
    return found;
  });
}

/// The test files that passed completely, from the events `flutter test` wrote
/// with its json reporter. Anything that did not finish, did not load or had an
/// error anywhere is left out.
Set<String> passedFiles(Iterable<String> events, Set<String> testFiles) {
  final suites = <int, String>{};
  // A file is a whole suite, or a group that bears its path in a bundle.
  final groups = <int, String>{}, expected = <String, int>{};
  final tests = <int, List<String>>{};
  final finished = <String, int>{}, failed = <String>{};
  for (final line in events) {
    final Object? event;
    try {
      event = jsonDecode(line);
    } on FormatException {
      continue; // The last line of a run that was stopped.
    }
    if (event is! Map) continue;
    switch (event['type']) {
      case 'suite':
        final suite = event['suite'] as Map;
        final path = suite['path'] as String? ?? '';
        for (final file in testFiles) {
          if (path == file || path.endsWith('/$file')) {
            suites[suite['id'] as int] = file;
          }
        }
      case 'group':
        final group = event['group'] as Map;
        final file = group['parentID'] == null
            ? suites[group['suiteID']]
            : testFiles.contains(group['name'])
            ? group['name'] as String
            : null;
        if (file != null) {
          groups[group['id'] as int] = file;
          expected[file] = group['testCount'] as int;
        }
      case 'testStart':
        final test = event['test'] as Map;
        tests[test['id'] as int] = [
          for (final id in test['groupIDs'] as List) ?groups[id],
        ];
      case 'error':
        failed.addAll(tests[event['testID']] ?? const []);
      case 'testDone':
        for (final file in tests[event['testID']] ?? const <String>[]) {
          if (event['result'] != 'success') failed.add(file);
          if (event['hidden'] != true) {
            finished[file] = (finished[file] ?? 0) + 1;
          }
        }
    }
  }
  return {
    for (final MapEntry(key: file, value: count) in expected.entries)
      if (count > 0 && finished[file] == count && !failed.contains(file)) file,
  };
}

/// The passes remembered on this machine: one empty file per key, in the git
/// folder that all worktrees share. Nothing is committed.
class PassStore {
  PassStore(this.dir);
  final Directory dir;

  bool has(String key, {DateTime? now}) {
    final stat = File('${dir.path}/$key').statSync();
    return stat.type == FileSystemEntityType.file &&
        (now ?? DateTime.now()).difference(stat.modified) < passLifetime;
  }

  void add(Iterable<String> keys) {
    dir.createSync(recursive: true);
    for (final key in keys) {
      File('${dir.path}/$key').writeAsStringSync('');
    }
  }

  void dropOld() {
    if (!dir.existsSync()) return;
    for (final file in dir.listSync().whereType<File>()) {
      if (has(file.uri.pathSegments.last)) continue;
      try {
        file.deleteSync();
      } on FileSystemException {
        // Another worktree's check dropped it first.
      }
    }
  }
}

/// Name of the key that stands for format and analysis.
const codeChecks = 'format + analysis';

/// The key of every test file in [tests] and of [codeChecks]. A name without a
/// key always runs. Empty when git or the package setup cannot be read.
Future<Map<String, String>> checkKeys(
  Directory root,
  Iterable<String> tests,
) async {
  final config = File('${root.path}/.dart_tool/package_config.json');
  if (!config.existsSync()) return const {};
  final flutter =
      (jsonDecode(config.readAsStringSync()) as Map)['flutterVersion'];
  final listed = await Process.run(
    'git',
    ['ls-files', '-z', '--cached', '--others', '--exclude-standard'],
    workingDirectory: root.path,
    stdoutEncoding: utf8,
  );
  if (flutter == null || listed.exitCode != 0) return const {};
  final files = {
    for (final path in (listed.stdout as String).split('\u0000'))
      if (path.isNotEmpty && File('${root.path}/$path').existsSync()) path,
  };
  final texts = <String, String>{};
  String read(String path) =>
      texts[path] ??= File('${root.path}/$path').readAsStringSync();

  // A new build number alone changes no test that does not read it.
  final setup = [
    _format,
    flutter,
    for (final path in ['pubspec.yaml', 'pubspec_overrides.yaml'])
      if (files.contains(path))
        read(path).replaceAll(RegExp(r'^version:.*$', multiLine: true), ''),
    if (files.contains('pubspec.lock')) read('pubspec.lock'),
  ].join('\n');
  final inputs = TestInputs(files, read);
  final needed = <String, Set<String>>{
    codeChecks: {
      for (final path in files)
        if (path.endsWith('.dart') || path.endsWith('analysis_options.yaml'))
          path,
    },
  };
  for (final test in tests) {
    if (inputs.of(test) case final all?) needed[test] = all;
  }
  final paths = {for (final all in needed.values) ...all}.toList();
  final hashes = await _hash(root, paths);
  if (hashes == null) return const {};
  final hashOf = Map.fromIterables(paths, hashes);

  final temp = Directory.systemTemp.createTempSync('vocalart_checks');
  try {
    final manifests = <String>[];
    for (final MapEntry(key: name, value: all) in needed.entries) {
      final file = File('${temp.path}/${manifests.length}')
        ..writeAsStringSync(
          [
            name,
            setup,
            for (final path in all.toList()..sort()) '$path ${hashOf[path]}',
          ].join('\n'),
        );
      manifests.add(file.path);
    }
    final keys = await _hash(root, manifests);
    return keys == null ? const {} : Map.fromIterables(needed.keys, keys);
  } finally {
    temp.deleteSync(recursive: true);
  }
}

/// Content hashes of [paths], in order. Git is the one hasher at hand: this
/// runs as a plain script, without packages.
Future<List<String>?> _hash(Directory root, List<String> paths) async {
  final git = await Process.start('git', [
    'hash-object',
    '--no-filters',
    '--stdin-paths',
  ], workingDirectory: root.path);
  final out = git.stdout.transform(utf8.decoder).join();
  final ignored = git.stderr.drain<void>();
  git.stdin.write(paths.map((path) => '$path\n').join());
  await git.stdin.close();
  final lines = const LineSplitter().convert(await out);
  await ignored;
  return await git.exitCode == 0 && lines.length == paths.length ? lines : null;
}

/// Where this repository's worktrees keep their passes, or null without git.
Future<PassStore?> sharedPassStore(Directory root) async {
  final result = await Process.run('git', [
    'rev-parse',
    '--path-format=absolute',
    '--git-common-dir',
  ], workingDirectory: root.path);
  if (result.exitCode != 0) return null;
  return PassStore(
    Directory('${(result.stdout as String).trim()}/vocalart-passed-checks'),
  );
}
