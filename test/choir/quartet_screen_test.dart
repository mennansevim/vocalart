// KORO-DORTSES-01 slice 1 on screen: set up, consent, sing (a made-up voice
// through a fake capture), the trial score, and the four switches.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/app/choir_scope.dart';
import 'package:resonia/choir/app/works_screen.dart';
import 'package:resonia/choir/audio/wav_io.dart';
import 'package:resonia/choir/data/choir_bundle.dart';
import 'package:resonia/choir/data/choir_store.dart';
import 'package:resonia/choir/domain/assignment.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/choir/domain/work.dart';
import 'package:resonia/choir/midi/midi_check.dart';
import 'package:resonia/choir/midi/midi_section.dart';
import 'package:resonia/choir/midi/smf_reader.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/ui/kit.dart';
import 'package:resonia/trainer/ui/screen_awake.dart';

import 'choir_screens_test.dart' show FakeCapture, FakeFiles, FakePlayer;
import 'support/choir_lab.dart';
import 'support/midi_file.dart';
import 'support/sung.dart';

const _map = {
  1: ChoirPart.soprano,
  2: ChoirPart.alto,
  3: ChoirPart.tenor,
  4: ChoirPart.bass,
};

/// Hears [sing] instead of a microphone.
class _Capture extends FakeCapture {
  _Capture(
    super.output,
    this.sing,
    this.onPermission,
    this.pendingRoute,
    this.pendingPermission,
  );
  final Int16List Function() sing;
  final VoidCallback onPermission;
  final Future<AudioRouteSnapshot>? Function() pendingRoute;
  final Future<bool>? Function() pendingPermission;
  late String _path;

  @override
  Future<AudioRouteSnapshot> route() => pendingRoute() ?? super.route();

  @override
  Future<bool> requestPermission() async {
    onPermission();
    return pendingPermission() ?? true;
  }

  @override
  Future<int> start({
    required String vocalPath,
    String? accompanimentPath,
  }) async {
    _path = vocalPath;
    return 0;
  }

  @override
  Future<void> stop() => File(_path).writeAsBytes(encodeWav(sing(), 44100));
}

void main() {
  late ChoirLab lab;
  late ChoirStore store;
  late Work work;
  var output = AudioRouteKind.wired;
  late Int16List Function() sing;
  VoidCallback? onPermission;
  Completer<AudioRouteSnapshot>? stalledRoute;
  Completer<bool>? stalledPermission;
  Completer<void>? stalledStorage;

  Int16List voice(
    ChoirPart part, {
    double lead = 3.8,
    Set<int> wrong = const {},
  }) {
    final file = readSmf(Uint8List.fromList(breathingSatb()));
    final notes = partNotes(
      file: file,
      section: MidiSection.of(file),
      trackParts: _map,
      part: part,
    );
    return (Sung(lead + 13)..line(
          notes,
          at: lead,
          pitch: (i, n) => wrong.contains(i) ? n.key - 2.0 : n.key.toDouble(),
        ))
        .pcm;
  }

  setUp(() async {
    output = AudioRouteKind.wired;
    onPermission = null;
    stalledRoute = null;
    stalledPermission = null;
    stalledStorage = null;
    lab = await ChoirLab.open();
    lab.work.migrated = true;
    store = await lab.phone(
      'sef',
      beforeMediaRoot: () async => stalledStorage?.future,
    );
    final f = File('${lab.tmp.path}/gloria.mid')
      ..writeAsBytesSync(breathingSatb());
    final midi = await store.addMidi(
      choir: store.choir(lab.choirId)!,
      sourcePath: f.path,
      fileName: 'gloria.mid',
      rights: RightsDeclaration.publicDomain,
      trackParts: _map,
    );
    work = await store.workRepo.create(
      choirId: lab.choirId,
      title: 'Gloria',
      midiIds: [midi.id],
    );
    sing = () => voice(ChoirPart.soprano);
  });
  tearDown(() async {
    // The screens delete their own folders as they close; two deletions of
    // one tree can trip over each other.
    for (var i = 0; ; i++) {
      try {
        return await lab.close();
      } on FileSystemException {
        if (i == 20 || !await lab.tmp.exists()) return;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Widget app({double textScale = 1}) => ChoirScope(
    store: store,
    bundles: ChoirBundles(store, () async => lab.tmp),
    files: FakeFiles(),
    newPlayer: FakePlayer.new,
    newCapture: () => _Capture(
      () => output,
      () => sing(),
      () => onPermission?.call(),
      () => stalledRoute?.future,
      () => stalledPermission?.future,
    ),
    workDirectory: () async => lab.tmp,
    child: MaterialApp(
      theme: trainerTheme(),
      locale: const Locale('tr'),
      supportedLocales: const [Locale('en'), Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: WorkScreen(workId: work.id),
    ),
  );

  /// Real files and isolates: waits for [until], or fails after a while.
  Future<void> wait(WidgetTester tester, Finder until) async {
    for (var i = 0; i < 400 && until.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(until, findsWidgets);
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Finder key(String k) => find.byKey(Key(k));

  testWidgets('quartet preview gate leaves ordinary MIDI available', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    expect(
      key('work_quartet'),
      quartetPreviewEnabled ? findsOneWidget : findsNothing,
    );
    expect(key('work_midi_${work.midiIds.single}'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  Future<void> tap(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(key(k));
    await tester.pump(const Duration(milliseconds: 400));
  }

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 4500);
    addTearDown(tester.view.reset);
  }

  Future<void> setUpQuartet(WidgetTester tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tap(tester, 'work_quartet');
    await wait(tester, key('quartet_check_bass'));
    await tap(tester, 'quartet_create');
    await wait(tester, key('quartet_row_bass'));
  }

  Future<void> record(WidgetTester tester, String open) async {
    await tap(tester, open);
    await wait(tester, key('quartet_consent'));
    await tap(tester, 'quartet_consent');
    await wait(tester, key('quartet_start'));
    await tap(tester, 'quartet_start');
    await wait(tester, key('take_stop'));
    await tap(tester, 'take_stop');
  }

  testWidgets('sing, see the score, keep it, and hear it in the four', (
    tester,
  ) async {
    tall(tester);
    await setUpQuartet(tester);
    expect(find.text('MIDI'), findsNWidgets(4));
    expect(find.text('Soprano kaydını al'), findsOneWidget);

    sing = () => voice(ChoirPart.soprano, wrong: {4});
    await record(tester, 'quartet_next');
    await wait(tester, key('quartet_percent'));
    expect(find.text('%89'), findsOneWidget);
    expect(find.text('8/9 nota doğru'), findsOneWidget);
    expect(find.text('Deneme'), findsOneWidget);
    expect(find.text('Mi yerine Re'), findsOneWidget);
    // A screen reader gets the parts one by one.
    expect(find.semantics.byLabel('Ölçü ölçü'), findsOne);
    expect(find.semantics.byLabel('Ölçü 3: 1/2 doğru'), findsOne);
    expect(find.semantics.byLabel('Kaydını dinle'), findsOne);

    final pending = stalledStorage = Completer<void>();
    await tap(tester, 'quartet_keep');
    expect(tester.widget<BigButton>(key('quartet_keep')).busy, isTrue);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    expect(await nav.maybePop(), isTrue, reason: 'back is consumed');
    await tester.pump();
    expect(key('quartet_keep'), findsOneWidget);
    stalledStorage = null;
    pending.complete();
    await wait(tester, find.text('%89 nota uyumu · deneme'));
    expect(find.text('MIDI'), findsNWidgets(3));
    expect(find.text('Alto kaydını al'), findsOneWidget);

    // The conductor's own document knows nothing of it.
    expect(store.submissions, isEmpty);
    expect(
      await tester.runAsync(() => store.quartets.find(lab.choirId, work.id)),
      isNotNull,
    );
  });

  testWidgets('every voice turns off and on; all off is said', (tester) async {
    tall(tester);
    await setUpQuartet(tester);
    bool isOn(String p) => tester.widget<Switch>(key('quartet_on_$p')).value;
    for (final p in ChoirPart.values) {
      expect(isOn(p.name), isTrue);
      await tap(tester, 'quartet_on_${p.name}');
      expect(isOn(p.name), isFalse);
    }
    expect(find.text('Bütün sesler kapalı'), findsOneWidget);
    await tap(tester, 'quartet_all');
    expect(ChoirPart.values.every((p) => isOn(p.name)), isTrue);

    await tester.longPress(find.text('Tenor'));
    await tester.pump();
    expect(ChoirPart.values.where((p) => isOn(p.name)), [ChoirPart.tenor]);
    await tap(tester, 'quartet_more_bass');
    await tap(tester, 'quartet_solo_bass');
    expect(ChoirPart.values.where((p) => isOn(p.name)), [ChoirPart.bass]);
    await wait(tester, key('quartet_play'));
  });

  testWidgets('a silent singer gets no number', (tester) async {
    tall(tester);
    await setUpQuartet(tester);
    sing = () => Sung(16).pcm;
    await record(tester, 'quartet_next');
    await wait(tester, key('quartet_no_score'));
    expect(find.text('Puan yok'), findsOneWidget);
    expect(find.textContaining('Sesini duyamadık'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('a guided take is kept without a score', (tester) async {
    tall(tester);
    await setUpQuartet(tester);
    sing = () => voice(ChoirPart.soprano, lead: 2);
    await tap(tester, 'quartet_next');
    await wait(tester, key('quartet_consent'));
    await tap(tester, 'quartet_consent');
    await wait(tester, key('quartet_guided'));
    await tap(tester, 'quartet_guided');
    await tap(tester, 'quartet_start');
    await wait(tester, key('take_stop'));
    await tap(tester, 'take_stop');
    await wait(tester, key('quartet_no_score'));
    await tap(tester, 'quartet_keep');
    await wait(tester, find.text('Rehberli · puansız'));
  });

  testWidgets(
    'route drift during permission or recording rejects a quartet take',
    (tester) async {
      tall(tester);
      await setUpQuartet(tester);
      await tap(tester, 'quartet_next');
      await wait(tester, key('quartet_consent'));
      await tap(tester, 'quartet_consent');
      await wait(tester, key('quartet_start'));
      onPermission = () => output = AudioRouteKind.builtIn;
      await tap(tester, 'quartet_start');
      final interrupted = find.textContaining('Kayıt kesildi');
      await wait(tester, interrupted);
      expect(key('take_stop'), findsNothing);
      output = AudioRouteKind.wired;
      onPermission = null;
      await tap(tester, 'quartet_start');
      await wait(tester, key('take_stop'));
      output = AudioRouteKind.bluetooth;
      await tap(tester, 'take_stop');
      await wait(tester, interrupted);
      expect(key('quartet_percent'), findsNothing);
      expect(key('quartet_keep'), findsNothing);
    },
  );

  testWidgets('backgrounding during permission requires a new start', (
    tester,
  ) async {
    tall(tester);
    await setUpQuartet(tester);
    await tap(tester, 'quartet_next');
    await wait(tester, key('quartet_consent'));
    await tap(tester, 'quartet_consent');
    await wait(tester, key('take_route_ready'));
    var requests = 0;
    onPermission = () => requests++;
    final pending = stalledPermission = Completer<bool>();
    await tap(tester, 'quartet_start');
    expect(requests, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    pending.complete(true);
    await wait(tester, find.textContaining('Kayıt kesildi'));
    expect(key('take_stop'), findsNothing);

    final retry = stalledPermission = Completer<bool>();
    await tap(tester, 'quartet_start');
    expect(requests, 2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    retry.complete(true);
    await wait(tester, key('take_stop'));
  });

  testWidgets('a stalled route blocks capture even with confirmed headphones', (
    tester,
  ) async {
    tall(tester);
    output = AudioRouteKind.unknown;
    await setUpQuartet(tester);
    await tap(tester, 'quartet_next');
    await wait(tester, key('quartet_consent'));
    await tap(tester, 'quartet_consent');
    await wait(tester, key('quartet_confirm_headphones'));
    await tap(tester, 'quartet_confirm_headphones');
    var permissions = 0;
    onPermission = () => permissions++;
    final oldCheck = stalledRoute = Completer<AudioRouteSnapshot>();
    await tap(tester, 'quartet_start');
    await tester.pump(const Duration(seconds: 2));
    await wait(tester, key('quartet_check_route'));
    expect(permissions, 0);
    expect(key('take_stop'), findsNothing);
    expect(tester.widget<BigButton>(key('quartet_start')).onPressed, isNull);

    oldCheck.complete(
      const AudioRouteSnapshot(
        input: AudioRouteKind.builtIn,
        output: AudioRouteKind.wired,
      ),
    );
    await tester.pump();
    expect(tester.widget<BigButton>(key('quartet_start')).onPressed, isNull);

    stalledRoute = null;
    output = AudioRouteKind.wired;
    await tap(tester, 'quartet_check_route');
    await wait(tester, key('take_route_ready'));
    expect(tester.widget<BigButton>(key('quartet_start')).onPressed, isNotNull);
    expect(permissions, 0);
  });

  testWidgets('no consent, no recording; the speaker blocks it too', (
    tester,
  ) async {
    tall(tester);
    await setUpQuartet(tester);
    await tap(tester, 'quartet_next');
    await wait(tester, find.text('Vazgeç'));
    await tester.tap(find.text('Vazgeç'));
    await wait(tester, key('quartet_row_bass'));

    output = AudioRouteKind.builtIn;
    await tap(tester, 'quartet_next');
    await wait(tester, key('quartet_consent'));
    await tap(tester, 'quartet_consent');
    await wait(tester, key('take_route_speaker'));
    expect(tester.widget<BigButton>(key('quartet_start')).onPressed, isNull);
  });

  testWidgets('what cannot be scored is said before the singing; the screen '
      'stays on during it', (tester) async {
    tall(tester);
    final awake = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      ScreenAwake.channel,
      (call) async => awake.add(call.arguments),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        ScreenAwake.channel,
        null,
      ),
    );
    // One bar: a single entry.
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tap(tester, 'work_quartet');
    await wait(tester, key('quartet_check_bass'));
    await tester.enterText(key('quartet_to'), '1');
    await wait(tester, find.text('Bölüm 00:02 sürüyor.'));
    await tap(tester, 'quartet_create');
    await wait(tester, key('quartet_row_bass'));

    await tap(tester, 'quartet_next');
    await wait(tester, key('quartet_consent'));
    await tap(tester, 'quartet_consent');
    await wait(tester, key('take_route_ready'));
    expect(key('quartet_no_score_ahead'), findsNothing);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await wait(tester, key('quartet_row_bass'));

    output = AudioRouteKind.bluetooth;
    await tap(tester, 'quartet_next');
    await wait(tester, key('quartet_consent'));
    await tap(tester, 'quartet_consent');
    await wait(tester, key('take_route_bluetoothDelay'));
    expect(find.textContaining('gecikme anlaşılamıyor'), findsOneWidget);

    expect(awake, isEmpty);
    await tap(tester, 'quartet_start');
    await wait(tester, key('take_stop'));
    expect(awake, [true]);
    await tap(tester, 'take_stop');
    await wait(tester, key('quartet_no_score'));
    expect(awake, [true, false]);
  });

  testWidgets('bars outside the file and a lowered octave', (tester) async {
    tall(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tap(tester, 'work_quartet');
    await wait(tester, key('quartet_check_tenor'));
    expect(find.text('İlk nota Do4'), findsOneWidget);
    await tap(tester, 'quartet_octave_tenor');
    await wait(tester, find.text('Oktavı geri al'));
    expect(find.text('İlk nota Do3'), findsNWidgets(2));

    await tester.enterText(key('quartet_to'), '60');
    await wait(tester, find.textContaining('Bu ölçüler dosyada yok'));
    expect(tester.widget<BigButton>(key('quartet_create')).onPressed, isNull);
    await tester.enterText(key('quartet_to'), '2');
    await wait(tester, find.text('Bölüm 00:04 sürüyor.'));
  });

  testWidgets('deleting asks first, then goes back to the set-up', (
    tester,
  ) async {
    tall(tester);
    await setUpQuartet(tester);
    await tap(tester, 'quartet_delete');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil'));
    await wait(tester, key('quartet_create'));
    expect(
      await tester.runAsync(() => store.quartets.find(lab.choirId, work.id)),
      isNull,
    );
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    addTearDown(tester.view.reset);
    // Rows below the fold are built on the way down.
    Future<void> reach(String k) async {
      for (var i = 0; i < 20 && key(k).evaluate().isEmpty; i++) {
        await tester.drag(
          find.byType(Scrollable).last,
          const Offset(0, -200),
          warnIfMissed: false,
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(key(k), findsOneWidget);
    }

    await tester.pumpWidget(app(textScale: 1.6));
    await tester.pumpAndSettle();
    await reach('work_quartet');
    await tap(tester, 'work_quartet');
    await reach('quartet_from');
    await reach('quartet_check_bass');
    await tap(tester, 'quartet_create');
    await wait(tester, key('quartet_play'));
    await reach('quartet_more_soprano');
    await tap(tester, 'quartet_more_soprano');
    await reach('quartet_record_soprano');
    await tap(tester, 'quartet_record_soprano');
    await wait(tester, key('quartet_consent'));
    await tap(tester, 'quartet_consent');
    await wait(tester, key('quartet_start'));
    expect(tester.takeException(), isNull);
  });
}
