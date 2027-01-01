import 'dart:io';

/// TEST-HIZ-01: `flutter test` compiles and starts every test file on its own,
/// which was most of the full run. Test files are therefore run in a few
/// bundles, one file after another in one process, and each file starts with
/// the app's shared state put back ([bundleSource]). Files that cannot share
/// a process keep their own; `--isolated` gives every file its own again.
class TestPlan {
  const TestPlan({
    required this.screens,
    required this.plain,
    required this.alone,
  });

  /// Bundles of files that draw screens; paths from the repository root.
  final List<List<String>> screens;

  /// Bundles of files that draw none.
  final List<List<String>> plain;

  /// Files run on their own.
  final List<String> alone;

  List<List<String>> get bundles => [...screens, ...plain];
}

const screenBundleCount = 4;
const plainBundleCount = 3;

/// A bundle is worth a process of its own from about this many files on.
const filesPerBundle = 12;

/// Generated and never committed; `.dart_tool` is ignored.
const testBundleDir = '.dart_tool/test_bundles';

/// Files that always run on their own, in this order.
const aloneTestFiles = [
  // Long, and partly timed by a real clock.
  'test/trainer/jury/jury_exam_screen_test.dart',
  'test/trainer/jury/jury_crowd_test.dart',
  'test/trainer/answer_layout_test.dart',
  // Waits for pictures that the clip cache of an earlier file never finishes.
  'test/trainer/mascot_clip_test.dart',
  // Loads real fonts in one test and expects the test font in the others.
  'test/trainer/welcome_sign_in_test.dart',
];

final _drawsScreens = RegExp(r'\btestWidgets\b|TestWidgetsFlutterBinding');

/// Real fonts stay loaded until the process ends and move every layout, so
/// files that load them come last in their bundle.
final _loadsFonts = RegExp(r'\bloadTourFonts\b|\bFontLoader\b');
final _needsOwnProcess = RegExp(
  // Real processes and the real network.
  r'\bProcess\.|HttpOverrides|'
  // Annotations of a whole file, lost when another file imports it.
  r'^@(Timeout|Skip|Tags|TestOn|Retry|OnPlatform)\b',
  multiLine: true,
);
final _plainMain = RegExp(r'^void main\(\) \{', multiLine: true);

/// Whether a test file with this [source] may share a process.
bool canShareProcess(String source) =>
    _plainMain.hasMatch(source) && !_needsOwnProcess.hasMatch(source);

/// Splits [sources] (path to content) into bundles and files of their own.
/// Every file lands in exactly one place; the same input gives the same plan.
TestPlan planTests(Map<String, String> sources) {
  final screens = <String>[], plain = <String>[], alone = <String>[];
  for (final path in sources.keys.toList()..sort()) {
    if (aloneTestFiles.contains(path)) continue;
    final source = sources[path]!;
    (!canShareProcess(source)
            ? alone
            : _drawsScreens.hasMatch(source)
            ? screens
            : plain)
        .add(path);
  }
  return TestPlan(
    screens: _spread(screens, sources, screenBundleCount),
    plain: _spread(plain, sources, plainBundleCount),
    alone: [
      for (final path in aloneTestFiles)
        if (sources.containsKey(path)) path,
      ...alone,
    ],
  );
}

/// Shares [files] out, the longest file first to the lightest bundle.
List<List<String>> _spread(
  List<String> files,
  Map<String, String> sources,
  int most,
) {
  final count = (files.length / filesPerBundle).ceil().clamp(1, most);
  files.sort((a, b) {
    final bySize = sources[b]!.length.compareTo(sources[a]!.length);
    return bySize != 0 ? bySize : a.compareTo(b);
  });
  final bundles = List.generate(count, (_) => <String>[]);
  final weight = List.filled(count, 0);
  for (final path in files) {
    var lightest = 0;
    for (var i = 1; i < count; i++) {
      if (weight[i] < weight[lightest]) lightest = i;
    }
    bundles[lightest].add(path);
    weight[lightest] += sources[path]!.length;
  }
  bool fonts(String path) => _loadsFonts.hasMatch(sources[path]!);
  return [
    for (final b in bundles)
      if (b.isNotEmpty)
        [
          ...b.where((f) => !fonts(f)).toList()..sort(),
          ...b.where(fonts).toList()..sort(),
        ],
  ];
}

/// The code of one bundle: each file in a group that carries its path, under
/// the same `flutter_test_config.dart` as every other test. Before a file
/// starts, what the app keeps between screens goes back to how a new process
/// has it.
String bundleSource(List<String> files) {
  final out = StringBuffer()
    ..writeln("import 'package:flutter_test/flutter_test.dart';")
    ..writeln("import '../../test/flutter_test_config.dart' as config;")
    ..writeln("import '../../test/support/fresh_app_state.dart';");
  for (final (i, path) in files.indexed) {
    out.writeln("import '../../$path' as t$i;");
  }
  out.writeln('Future<void> main() => config.testExecutable(() {');
  for (final (i, path) in files.indexed) {
    out.writeln("  group('$path', () {");
    out.writeln('    setUpAll(freshAppState);');
    out.writeln('    t$i.main();');
    out.writeln('  });');
  }
  out.writeln('});');
  return out.toString();
}

/// Every test file under [root], with its content.
Map<String, String> readTestFiles(Directory root) => {
  for (final file in Directory(
    '${root.path}/test',
  ).listSync(recursive: true).whereType<File>())
    if (file.path.endsWith('_test.dart'))
      file.path.substring(root.path.length + 1): file.readAsStringSync(),
};

/// Writes the bundles of [sources] under [root] and returns what `flutter test`
/// should run. The longest come first, so that none is left running at the end.
List<String> writeTestBundles(Directory root, Map<String, String> sources) {
  final plan = planTests(sources);
  final dir = Directory('${root.path}/$testBundleDir')
    ..createSync(recursive: true);
  for (final old in dir.listSync().whereType<File>()) {
    if (old.path.endsWith('_test.dart')) old.deleteSync();
  }
  List<String> write(String name, List<List<String>> bundles) => [
    for (final (i, files) in bundles.indexed)
      () {
        final path = '$testBundleDir/${name}_${i + 1}_test.dart';
        File('${root.path}/$path').writeAsStringSync(bundleSource(files));
        return path;
      }(),
  ];
  return [
    ...write('screens', plan.screens),
    ...plan.alone,
    ...write('plain', plan.plain),
  ];
}
