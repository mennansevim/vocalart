import 'dart:io';

import 'test_bundles.dart';
import 'test_cache.dart';

/// Local code checks only. No build, upload, deployment or device acceptance.
class QualityStep {
  QualityStep(this.name, this.executable, List<String> arguments)
    : arguments = List.unmodifiable(arguments);
  final String name, executable;
  final List<String> arguments;
}

/// [testPaths] is what the test step runs: null means every file on its own,
/// empty means that no test is due. [resultsPath] gets the test events.
List<QualityStep> qualityPlan({
  bool fetchDependencies = false,
  bool codeDue = true,
  List<String>? testPaths,
  String? resultsPath,
}) => List.unmodifiable([
  if (fetchDependencies)
    QualityStep('Locked dependencies', 'flutter', [
      'pub',
      'get',
      '--enforce-lockfile',
    ]),
  if (codeDue) ...[
    QualityStep('Format (read-only)', 'dart', [
      'format',
      '--output=none',
      '--set-exit-if-changed',
      'lib',
      'test',
      'tool',
      'integration_test',
    ]),
    QualityStep('Static analysis', 'flutter', ['analyze', '--no-pub']),
  ],
  if (testPaths == null || testPaths.isNotEmpty)
    QualityStep('Code tests (not device QA)', 'flutter', [
      'test',
      '--no-pub',
      '--concurrency',
      '4',
      '--reporter',
      'expanded',
      if (resultsPath != null) ...['--file-reporter', 'json:$resultsPath'],
      ...?testPaths,
    ]),
]);

typedef StepExecutor = Future<int> Function(QualityStep step);

/// Fail fast: preserve the first tool exit code. A spawn error is unavailable,
/// never a successful check or an invitation to install/update the SDK.
Future<int> executeQualityPlan(
  List<QualityStep> steps,
  StepExecutor execute, {
  void Function(String)? report,
}) async {
  for (final step in steps) {
    report?.call(step.name);
    final int code;
    try {
      code = await execute(step);
    } on ProcessException {
      report?.call('Required tool unavailable; no automatic installation.');
      return 127;
    }
    if (code != 0) return code;
  }
  return 0;
}

bool isResoniaPubspec(String contents) =>
    RegExp(r'^name:\s*resonia\s*$', multiLine: true).hasMatch(contents);

Future<void> main(List<String> args) async {
  if (args.contains('--help')) {
    stdout.writeln(
      'dart tool/quality_check.dart [--plan] [--fetch] [--all] [--isolated]\n'
      'Default: format + analyze + tests; no implicit pub/network fetch.\n'
      'What passed in the last ${passLifetime.inDays} days and has not changed since is skipped.\n'
      '--plan: show commands without executing.\n'
      '--fetch: explicit locked pub get (may access network/cache).\n'
      '--all: run everything, also what has not changed (before a release).\n'
      '--isolated: as --all, with every test file in a process of its own (slower).',
    );
    return;
  }
  if (args.any(
    (arg) => !const {'--plan', '--fetch', '--all', '--isolated'}.contains(arg),
  )) {
    stderr.writeln('Unknown option. Use --help.');
    exitCode = 64;
    return;
  }
  // Anchored to the script, never the invoking cwd (which may be Agora).
  final root = File.fromUri(Platform.script).parent.parent;
  final pubspec = File('${root.path}/pubspec.yaml');
  if (!await pubspec.exists() ||
      !isResoniaPubspec(await pubspec.readAsString())) {
    stderr.writeln('Expected Resonia repository; no checks executed.');
    exitCode = 64;
    return;
  }
  final isolated = args.contains('--isolated');
  final planOnly = args.contains('--plan');
  final sources = readTestFiles(root);
  final store = await sharedPassStore(root);
  final keys = store == null
      ? const <String, String>{}
      : await checkKeys(root, sources.keys);
  final everything = isolated || args.contains('--all');
  bool due(String name) =>
      everything || !keys.containsKey(name) || !store!.has(keys[name]!);
  final dueTests = {
    for (final MapEntry(key: path, value: source) in sources.entries)
      if (due(path)) path: source,
  };
  final results = File('${root.path}/.dart_tool/test_results.json');
  final steps = qualityPlan(
    fetchDependencies: args.contains('--fetch'),
    codeDue: due(codeChecks),
    testPaths: isolated
        ? null
        : planOnly
        ? (dueTests.keys.toList()..sort())
        : writeTestBundles(root, dueTests),
    resultsPath: results.path,
  );
  final summary = [
    if (!due(codeChecks)) 'Format and analysis skipped: no code changed.',
    '${dueTests.length} of ${sources.length} test files to run; '
        '${sources.length - dueTests.length} skipped, unchanged since they '
        'last passed.',
  ].join('\n');
  if (planOnly) {
    for (final step in steps) {
      stdout.writeln('${step.executable} ${step.arguments.join(' ')}');
    }
    stdout.writeln(summary);
    return;
  }
  stdout.writeln(summary);
  if (results.existsSync()) results.deleteSync();

  // Passes are kept file by file, also when another test fails or the run is
  // stopped, and only if the file's inputs are still what they were.
  final passed = <String>{};
  Future<void> keepPasses() async {
    if (store == null) return;
    if (results.existsSync()) {
      passed.addAll(
        passedFiles(results.readAsLinesSync(), sources.keys.toSet()),
      );
    }
    final now = await checkKeys(root, passed.where(sources.containsKey));
    store
      ..add([
        for (final name in passed)
          if (keys[name] case final key? when now[name] == key) key,
      ])
      ..dropOld();
  }

  Process? running;
  final stops = [
    for (final signal in [ProcessSignal.sigint, ProcessSignal.sigterm])
      signal.watch().listen((_) async {
        running?.kill();
        await running?.exitCode;
        await keepPasses();
        stdout.writeln('Stopped. What had already passed will not run again.');
        exit(130);
      }),
  ];
  exitCode = await executeQualityPlan(steps, (step) async {
    final process = running = await Process.start(
      step.executable,
      step.arguments,
      workingDirectory: root.path,
      mode: ProcessStartMode.inheritStdio,
    );
    final code = await process.exitCode;
    // Format ran first, and a failure there would have ended the plan.
    if (code == 0 && step.arguments.first == 'analyze') passed.add(codeChecks);
    return code;
  }, report: stdout.writeln);
  await keepPasses();
  for (final stop in stops) {
    await stop.cancel();
  }
  stdout.writeln(summary);
  stdout.writeln(
    exitCode == 0
        ? 'Code checks passed. Device/voice/teaching/release gates remain separate.'
        : 'Code checks failed; release acceptance is not granted.',
  );
  if (exitCode != 0 && !isolated) {
    stdout.writeln(
      'If a test failed: run its file alone (flutter test <path>). If it '
      'passes there, the bundle is the cause: use --isolated, or see '
      'aloneTestFiles in tool/test_bundles.dart. The next check runs only '
      'what has not passed yet.',
    );
  }
}
