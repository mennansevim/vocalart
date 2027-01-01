import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/quality_check.dart';
import '../../tool/test_bundles.dart';

void main() {
  final sources = readTestFiles(Directory.current);
  final plan = planTests(sources);
  final shared = [for (final b in plan.bundles) ...b];

  test('every test file runs exactly once', () {
    final planned = [...shared, ...plan.alone]..sort();
    expect(planned, sources.keys.toList()..sort());
    expect(planned.toSet().length, planned.length);
    expect(plan.screens.length, screenBundleCount);
    expect(plan.plain.length, plainBundleCount);
  });

  test('files that draw screens have bundles of their own', () {
    for (final path in plan.plain.expand((b) => b)) {
      expect(sources[path], isNot(contains('testWidgets(')), reason: path);
    }
    expect(
      plan.screens.expand((b) => b),
      contains('test/trainer/levels_screen_test.dart'),
    );
  });

  test('files that load real fonts come last in their bundle', () {
    for (final bundle in plan.screens) {
      final loads = [
        for (final path in bundle) sources[path]!.contains('loadTourFonts'),
      ];
      expect(loads, containsAllInOrder([false, true]));
      expect(loads.lastIndexOf(false), lessThan(loads.indexOf(true)));
    }
  });

  test('what a bundle would lose or disturb stays on its own', () {
    const plain = 'void main() {\n  test("a", () {});\n}\n';
    expect(canShareProcess(plain), isTrue);
    for (final source in [
      "@Timeout(Duration(minutes: 2))\nlibrary;\n$plain",
      "@Skip('later')\nlibrary;\n$plain",
      "@Tags(['slow'])\nlibrary;\n$plain",
      'Future<void> main() async {\n}\n',
      '$plain\nfinal p = Process.run("ls", const []);',
      '$plain\nclass N extends HttpOverrides {}',
    ]) {
      expect(canShareProcess(source), isFalse, reason: source);
    }
  });

  test('the files kept on their own exist', () {
    for (final path in aloneTestFiles) {
      expect(sources, contains(path));
      expect(plan.alone, contains(path));
    }
  });

  test('the same files give the same plan', () {
    final again = planTests({
      for (final path in sources.keys.toList().reversed) path: sources[path]!,
    });
    expect(again.bundles, plan.bundles);
    expect(again.alone, plan.alone);
  });

  test('a bundle keeps the test config, resets and names each file', () {
    final source = bundleSource(['test/a/b_test.dart', 'test/c_test.dart']);
    expect(source, contains('config.testExecutable('));
    expect(source, contains("import '../../test/a/b_test.dart' as t0;"));
    expect(source, contains("group('test/c_test.dart', () {"));
    expect(source, contains('t1.main();'));
    expect('setUpAll(freshAppState)'.allMatches(source).length, 2);
  });

  test('the paths reach the test step alone', () {
    final steps = qualityPlan(testPaths: ['x_test.dart']);
    expect(steps.last.arguments.last, 'x_test.dart');
    expect(steps.first.arguments, isNot(contains('x_test.dart')));
  });

  test('a few files share one bundle', () {
    final few = planTests({
      for (var i = 0; i < 5; i++)
        'test/f${i}_test.dart': 'void main() {\n  testWidgets("a", (t) {});\n}',
    });
    expect(few.screens.single, hasLength(5));
    expect(few.plain, isEmpty);
  });
}
