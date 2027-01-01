// SINAV-YAYIN-01: a mock exam result published to the choir.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/app/choir_scope.dart';
import 'package:resonia/choir/app/choir_screen.dart';
import 'package:resonia/choir/app/exam_board_screen.dart';
import 'package:resonia/choir/app/exam_publish_cards.dart';
import 'package:resonia/choir/data/choir_bundle.dart';
import 'package:resonia/choir/data/choir_remote.dart';
import 'package:resonia/choir/data/choir_store.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/choir/domain/exam_result.dart';
import 'package:resonia/choir/online/choir_backend.dart';
import 'package:resonia/trainer/exam/exam_history.dart';
import 'package:resonia/trainer/ui/kit.dart';

import 'support/fake_choir_backend.dart';
import 'support/fake_choir_remote.dart';

final _t0 = DateTime.utc(2026, 12, 29, 12);

ChoirMember _member(String id, {ChoirRole role = ChoirRole.singer}) =>
    ChoirMember(
      userId: id,
      choirId: 'c1',
      displayName: id,
      role: role,
      part: role == ChoirRole.singer ? ChoirPart.alto : null,
      joinedAt: _t0,
    );

SharedExam _exam(String id, int overall, {String? model}) => SharedExam(
  choirId: 'c1',
  memberId: id,
  overall: overall,
  modelVersion: model ?? examScoreModelVersion,
  takenAt: _t0,
);

ExamRecord _record(int overall, DateTime at) => ExamRecord(
  at: at,
  overall: overall,
  singleTone: 100,
  melody: 67,
  rhythm: 67,
);

class _Files implements ChoirFiles {
  @override
  Future<PickedFile?> pick() async => null;
  @override
  Future<bool> share(String path, {Rect? origin}) async => true;
  @override
  Future<bool> open(String path) async => true;
}

/// The server as it is, until [refuse] is set.
class _Remote extends FakeChoirRemote {
  _Remote(super.work, super.backend);
  BackendProblem? refuse;
  var cutOff = false;
  @override
  Future<OnlineSnapshot> pull(String choirId) => cutOff
      ? throw const ChoirBackendException(BackendProblem.unknown)
      : super.pull(choirId);
  @override
  Future<void> shareExam(SharedExam result) async {
    if (refuse case final problem?) throw ChoirBackendException(problem);
    return super.shareExam(result);
  }
}

void main() {
  test('highest first; equal percentages share the place', () {
    final board = examBoard(
      results: [
        _exam('deniz', 71),
        _exam('ece', 78),
        _exam('aylin', 78),
        // Counted another way, and someone who left.
        _exam('bora', 99, model: 'jury-0'),
        _exam('gone', 100),
      ],
      members: [
        for (final id in ['ece', 'deniz', 'aylin', 'bora']) _member(id),
      ],
      modelVersion: examScoreModelVersion,
    );
    expect(
      [for (final s in board) (s.rank, s.member.userId)],
      [(1, 'aylin'), (1, 'ece'), (3, 'deniz')],
    );
  });

  test('only a real percentage is accepted, and it survives saving', () {
    expect(() => _exam('a', 101), throwsArgumentError);
    expect(() => _exam('a', -1), throwsArgumentError);
    final back = SharedExam.fromJson(_exam('a', 78).toJson());
    expect((back.overall, back.takenAt), (78, _t0));
    expect(
      () => SharedExam.fromJson({..._exam('a', 78).toJson(), 'overall': null}),
      throwsFormatException,
    );
    // Nothing else of the exam goes along.
    expect(_exam('a', 78).toJson().keys, {
      'choirId',
      'memberId',
      'overall',
      'modelVersion',
      'takenAt',
    });
  });

  late Directory tmp;
  late FakeChoirServer server;
  late FakeWorkServer work;
  late String choirId;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('exam_board');
    server = FakeChoirServer();
    work = FakeWorkServer(
      server,
      await Directory('${tmp.path}/drive').create(),
    );
    final sef = FakeChoirBackend(server, signedInAs: 'sef');
    choirId = await sef.createChoir('Nota Korosu', 'Şef');
    final code = await sef.createInvite(choirId);
    for (final (who, part) in [
      ('ece', ChoirPart.soprano),
      ('aylin', ChoirPart.alto),
    ]) {
      final b = FakeChoirBackend(server, signedInAs: who);
      await sef.decideJoin(await b.requestJoin(code, who, part), approve: true);
    }
  });
  tearDown(() => tmp.delete(recursive: true));

  Future<ChoirStore> storeFor(String user, {bool on = true}) async {
    final root = await Directory('${tmp.path}/$user').create(recursive: true);
    final store =
        ChoirStore(
            persistence: MemoryChoirPersistence(),
            mediaRoot: () async => root,
            clock: () => server.now,
          )
          ..examBoardOn = on
          ..remote = _Remote(work, FakeChoirBackend(server, signedInAs: user));
    await store.load();
    await store.syncOnline(choirId);
    return store;
  }

  Future<void> publish(ChoirStore s, int overall) => s.shareExam(
    choirId,
    overall: overall,
    modelVersion: examScoreModelVersion,
    takenAt: server.now,
  );
  List<String> seenBy(ChoirStore s) => [
    for (final r in s.examBoardOf(choirId, modelVersion: examScoreModelVersion))
      r.member.userId,
  ];

  test('others are seen after publishing; the conductor sees all', () async {
    final ece = await storeFor('ece'), aylin = await storeFor('aylin');
    await publish(ece, 78);
    await aylin.syncOnline(choirId);
    expect(seenBy(aylin), isEmpty);
    await publish(aylin, 86);
    expect(seenBy(aylin), ['aylin', 'ece']);
    final sef = await storeFor('sef');
    expect(seenBy(sef), ['aylin', 'ece']);
    // The conductor is a member too.
    await publish(sef, 50);
    expect(seenBy(sef), ['aylin', 'ece', 'sef']);
  });

  test('the newest publication counts, also a lower one', () async {
    final ece = await storeFor('ece');
    await publish(ece, 78);
    await publish(ece, 60);
    expect(work.exams.single.overall, 60);
    expect(ece.myExam(choirId)!.overall, 60);
    await ece.unshareExam(choirId);
    expect(work.exams, isEmpty);
    expect(ece.myExam(choirId), isNull);
  });

  test('once the server has it, a failed read is no failure', () async {
    final ece = await storeFor('ece');
    (ece.remote! as _Remote).cutOff = true;
    await publish(ece, 78);
    expect(work.exams, hasLength(1));
    expect(ece.myExam(choirId)!.overall, 78);
    await ece.unshareExam(choirId);
    expect(work.exams, isEmpty);
    expect(ece.myExam(choirId), isNull);
  });

  test('nothing is offered or sent while the server has no list', () async {
    final ece = await storeFor('ece', on: false);
    expect(examBoardServerEnabled, isFalse, reason: 'until it is deployed');
    expect(ece.examChoirs(), isEmpty);
    await publish(ece, 78);
    expect(work.exams, isEmpty);
  });

  test('a choir on this device only is not offered', () async {
    final store = ChoirStore(
      persistence: MemoryChoirPersistence(),
      mediaRoot: () async => tmp,
      clock: () => _t0,
    )..examBoardOn = true;
    await store.load();
    store.choirs.add(
      Choir(id: 'c1', name: 'Oda', conductorId: 'x', createdAt: _t0),
    );
    store.members.add(_member(store.myId));
    expect(store.examChoirs(), isEmpty);
  });

  Widget app(ChoirStore store, Widget home) => ChoirScope(
    store: store,
    bundles: ChoirBundles(store, () async => tmp),
    files: _Files(),
    newPlayer: () => throw UnimplementedError(),
    newCapture: () => throw UnimplementedError(),
    workDirectory: () async => tmp,
    child: MaterialApp(
      theme: trainerTheme(),
      locale: const Locale('tr'),
      supportedLocales: const [Locale('en'), Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
  Finder key(String k) => find.byKey(Key(k));

  /// The fake server works with real files.
  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.tap(what);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the row is shown first, sent on the tap, and taken back', (
    tester,
  ) async {
    final ece = (await tester.runAsync(() => storeFor('ece')))!;
    final record = _record(78, server.now);
    Widget cards(ExamRecord r) =>
        app(ece, Scaffold(body: ListView(children: [ExamPublishCards(r)])));
    await tester.pumpWidget(cards(record));
    expect(find.text('Korodakiler şunu görür:'), findsOneWidget);
    expect(find.text('%78'), findsOneWidget);
    expect(find.textContaining('Soprano'), findsOneWidget);
    expect(find.textContaining('67'), findsNothing, reason: 'no sections');
    expect(work.exams, isEmpty);

    await tap(tester, key('exam_publish_$choirId'));
    expect(work.exams.single.overall, 78);
    expect(find.text('Bu sonucun yayında.'), findsOneWidget);
    expect(key('exam_publish_$choirId'), findsNothing);

    // A later exam says what it would replace, and replaces nothing itself.
    await tester.pumpWidget(
      cards(_record(60, server.now.add(const Duration(days: 1)))),
    );
    await tester.pump();
    expect(find.textContaining('tarihli %78 yayında'), findsOneWidget);
    expect(key('exam_publish_$choirId'), findsOneWidget);
    expect(work.exams.single.overall, 78);

    await tap(tester, key('exam_withdraw_$choirId'));
    expect(work.exams, isEmpty);
    expect(key('exam_withdraw_$choirId'), findsNothing);
  });

  testWidgets('a refusal is told on the sheet, and it can be tried again', (
    tester,
  ) async {
    final ece = (await tester.runAsync(() => storeFor('ece')))!;
    final remote = ece.remote! as _Remote
      ..refuse = BackendProblem.consentRequired;
    await tester.pumpWidget(
      app(
        ece,
        Scaffold(
          body: ListView(children: [ExamPublishCards(_record(78, _t0))]),
        ),
      ),
    );
    await tap(tester, key('exam_publish_$choirId'));
    expect(key('exam_publish_problem'), findsOneWidget);
    expect(work.exams, isEmpty);
    remote.refuse = null;
    await tap(tester, key('exam_publish_$choirId'));
    expect(key('exam_publish_problem'), findsNothing);
    expect(work.exams, hasLength(1));
  });

  testWidgets('the list asks for my result first, then shows it in place', (
    tester,
  ) async {
    final aylin = (await tester.runAsync(() async {
      await publish(await storeFor('ece'), 78);
      return storeFor('aylin');
    }))!;
    await tester.pumpWidget(app(aylin, ChoirMoreScreen(choirId: choirId)));
    await tap(tester, key('choir_exam_board'));
    expect(find.byType(ExamBoardScreen), findsOneWidget);
    expect(find.textContaining('okulun notu değildir'), findsOneWidget);
    expect(key('exam_publish_first'), findsOneWidget);
    expect(key('exam_row_ece'), findsNothing);
    expect(key('exam_withdraw'), findsNothing);

    await tester.runAsync(() => publish(aylin, 86));
    await tester.pumpAndSettle();
    expect(find.text('aylin (sen)'), findsOneWidget);
    expect(
      tester.getTopLeft(key('exam_row_aylin')).dy,
      lessThan(tester.getTopLeft(key('exam_row_ece')).dy),
    );
    await tap(tester, key('exam_withdraw'));
    expect([for (final e in work.exams) e.memberId], ['ece']);
    expect(key('exam_publish_first'), findsOneWidget);
  });

  testWidgets('the list has no way in while it is off', (tester) async {
    final ece = (await tester.runAsync(() => storeFor('ece', on: false)))!;
    await tester.pumpWidget(app(ece, ChoirMoreScreen(choirId: choirId)));
    expect(key('choir_range_board'), findsOneWidget);
    expect(key('choir_exam_board'), findsNothing);
  });
}
