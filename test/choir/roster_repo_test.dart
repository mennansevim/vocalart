// KORO-KIMLIK-01: the conductor's notes stay theirs, on their phone.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/app/choir_scope.dart' show dropPickedCopy;
import 'package:resonia/choir/data/birthday_reminders.dart';
import 'package:resonia/choir/data/choir_bundle.dart';
import 'package:resonia/choir/data/choir_store.dart';
import 'package:resonia/choir/domain/birthday_plan.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/choir/domain/singer_profile.dart';
import 'package:resonia/choir/online/choir_backend.dart';
import 'package:resonia/choir/online/online_choir_controller.dart';
import 'package:resonia/infrastructure/notifications/flutter_birthday_notifier.dart';

import 'support/choir_lab.dart';
import 'support/fake_choir_backend.dart';

class _Notifier implements BirthdayNotifier {
  var allowed = true;
  var asked = 0;
  final plans = <List<BirthdayNote>>[];
  @override
  Future<bool> askPermission() async {
    asked++;
    return allowed;
  }

  @override
  Future<void> plan(List<BirthdayNote> notes) async => plans.add(notes);
}

/// The conductor's account with a list that can be slow or fail.
class _Line extends FakeChoirBackend {
  _Line(super.server) : super(signedInAs: 'sef');
  String? me = 'sef';
  Future<void>? hold;
  Object? fail;
  @override
  String? get userId => me;
  @override
  Future<List<OnlineChoir>> myChoirs() async {
    final asked = me;
    await hold;
    if (fail case final f?) throw f;
    return asked == 'sef' ? super.myChoirs() : const [];
  }
}

const secret = 'Salı provalarına gelemiyor';

SingerProfile profile(String id, {String note = secret}) => SingerProfile(
  id: id,
  birthday: Birthday(day: 14, month: 3, year: 1998),
  note: note,
);

void main() {
  late ChoirLab lab;
  late ChoirStore sef;
  String cid() => lab.choirId;
  File file([String who = 'sef']) =>
      File('${lab.tmp.path}/$who/choir_media/roster/${cid()}.json');

  setUp(() async {
    lab = await ChoirLab.open();
    sef = await lab.phone('sef');
    await sef.roster.load(cid());
  });
  tearDown(() => lab.close());

  test('notes are there after a restart', () async {
    await sef.roster.put(cid(), profile('ece'));
    await sef.roster.setLeads(cid(), {0, 7});
    await sef.roster.setOctaves(cid(), 'm1', {ChoirPart.tenor});
    final again = await lab.phone('sef');
    expect(again.roster.ready(cid()), isFalse);
    await again.roster.load(cid());
    expect(again.roster.profile(cid(), 'ece')!.note, secret);
    expect(again.roster.leads(cid()), {0, 7});
    expect(again.roster.octaves(cid(), 'm1'), {ChoirPart.tenor});
    expect(again.roster.octaves(cid(), 'm2'), isNull);
    final ece = again.roster.singers(cid()).singleWhere((s) => s.id == 'ece');
    expect((ece.part, ece.profile!.birthday!.year), (ChoirPart.soprano, 1998));
    // An emptied profile is not kept as an empty one.
    await again.roster.put(cid(), SingerProfile(id: 'ece'));
    expect(again.roster.profiles(cid()), isEmpty);
  });

  test('a singer has none and cannot write any', () async {
    final ece = await lab.phone('ece');
    await ece.roster.load(cid());
    expect(ece.roster.ready(cid()), isFalse);
    expect(ece.roster.singers(cid()), isEmpty);
    await expectLater(
      ece.roster.put(cid(), profile('aylin')),
      throwsStateError,
    );
    expect(file('ece').existsSync(), isFalse);
  });

  test('nothing of them leaves the phone', () async {
    await sef.roster.put(cid(), profile('ece'));
    await sef.roster.put(
      cid(),
      SingerProfile(id: 'off', name: 'Gizli Korist', part: ChoirPart.bass),
    );
    final face = utf8.encode('YUZ-RESMI-9431');
    await sef.roster.setPhoto(cid(), 'ece', face);
    final photo = sef.roster.profile(cid(), 'ece')!.photo!;
    await sef.syncOnline(cid());
    // The stored choir document, the package and the singer's own mirror.
    final stored = jsonEncode(await lab.roots['sef']!.read());
    expect(stored, isNot(contains(secret)));
    expect(stored, isNot(contains('Gizli')));
    expect(stored, isNot(contains(photo)));
    final bundles = ChoirBundles(sef, () async => lab.tmp);
    final path = await bundles.exportChoir(sef.choir(cid())!);
    final raw = latin1.decode(File(path).readAsBytesSync());
    expect(raw, isNot(contains('birthday')));
    expect(raw, isNot(contains('provalar')));
    expect(raw, isNot(contains('Gizli')));
    expect(raw, isNot(contains(photo)));
    expect(raw, isNot(contains('YUZ-RESMI')));
    final ece = await lab.phone('ece');
    expect(
      ece.members.map((m) => m.displayName),
      isNot(contains('Gizli Korist')),
    );
  });

  group('only the server\'s own answer deletes them:', () {
    late _Line line;
    late OnlineChoirController online;
    setUp(() async {
      await sef.roster.put(cid(), profile('ece'));
      line = _Line(lab.server);
      online = OnlineChoirController(line);
      final mirror = OnlineMirrorSync(sef, online);
      addTearDown(() {
        mirror.dispose();
        online.dispose();
      });
    });

    /// The mirror works on its own after a change: real files, so real time.
    Future<void> refresh() async {
      await online.refresh();
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }

    Future<void> signOut() async {
      line.me = null;
      await refresh();
      expect(sef.choir(cid()), isNull);
      expect(sef.roster.profiles(cid()), isEmpty);
      expect(file().existsSync(), isTrue);
    }

    test('signing out and in again keeps them', () async {
      await refresh();
      await signOut();
      line.me = 'sef';
      await refresh();
      await sef.syncOnline(cid());
      await sef.roster.load(cid());
      expect(sef.roster.profile(cid(), 'ece')!.note, secret);
    });

    test('a list that is slow or fails after signing in keeps them', () async {
      await refresh();
      await signOut();
      line.me = 'sef';
      final gate = Completer<void>();
      line.hold = gate.future;
      // Not one of the errors the backend translates.
      line.fail = StateError('Connection closed while receiving data');
      final slow = expectLater(online.refresh(), throwsStateError);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(file().existsSync(), isTrue);
      gate.complete();
      await slow;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(file().existsSync(), isTrue);

      line.fail = const ChoirBackendException(BackendProblem.offline);
      await refresh();
      expect(file().existsSync(), isTrue);
    });

    test('the list of the account before me keeps them', () async {
      await signOut();
      line.me = 'baska';
      final gate = Completer<void>();
      line.hold = gate.future;
      final late = online.refresh();
      line.me = 'sef';
      gate.complete();
      await late;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(file().existsSync(), isTrue);
    });

    test('a choir the server no longer has takes them along', () async {
      await refresh();
      expect(file().existsSync(), isTrue);
      lab.server.members.removeWhere((m) => m.choirId == cid());
      await refresh();
      expect(sef.choir(cid()), isNull);
      expect(file().existsSync(), isFalse);
    });
  });

  test('a choir deleted elsewhere takes its notes along', () async {
    await sef.roster.put(cid(), profile('ece'));
    await sef.roster.keepOnly('baskasi', const {});
    expect(file().existsSync(), isTrue);
    await sef.roster.keepOnly('sef', {cid()});
    expect(file().existsSync(), isTrue);
    await sef.roster.keepOnly('sef', const {});
    expect(file().existsSync(), isFalse);
    expect(sef.roster.profiles(cid()), isEmpty);
  });

  test('"Delete my data" removes them', () async {
    await sef.roster.put(cid(), profile('ece'));
    await sef.clearAll();
    expect(file().existsSync(), isFalse);
  });

  test('another account on the phone does not see them', () async {
    await sef.roster.put(cid(), profile('ece'));
    final doc = jsonDecode(file().readAsStringSync()) as Map<String, Object?>;
    file().writeAsStringSync(jsonEncode({...doc, 'owner': 'eski-sef'}));
    final again = await lab.phone('sef');
    await again.roster.load(cid());
    expect(again.roster.profiles(cid()), isEmpty);
  });

  test('an unreadable file is left alone', () async {
    await sef.roster.put(cid(), profile('ece'));
    file().writeAsStringSync('{"schema": 9');
    // The safe copies of the last write go too, or they would be read.
    for (final f in file().parent.listSync().whereType<File>()) {
      if (f.path != file().path) f.deleteSync();
    }
    final again = await lab.phone('sef');
    await again.roster.load(cid());
    expect(again.roster.broken(cid()), isTrue);
    await expectLater(
      again.roster.put(cid(), profile('aylin')),
      throwsStateError,
    );
    expect(file().readAsStringSync(), '{"schema": 9');
  });

  test('a singer from outside the app is matched with a member', () async {
    await sef.roster.put(
      cid(),
      SingerProfile(
        id: 'off',
        name: 'Ece H.',
        part: ChoirPart.soprano,
        heard: HeardRange(NoteSpan(60, 79), DateTime.utc(2026)),
      ),
    );
    expect(sef.roster.singers(cid()).map((s) => s.name), contains('Ece H.'));
    await sef.roster.join(cid(), 'off', 'ece');
    final singers = sef.roster.singers(cid());
    expect(singers.map((s) => s.id).toSet(), {'ece', 'aylin'});
    expect(singers.singleWhere((s) => s.id == 'ece').range, NoteSpan(60, 79));
  });

  test('notes on someone who left can be found and removed', () async {
    await sef.roster.put(cid(), profile('ece'));
    await sef.roster.put(cid(), profile('giden'));
    expect(sef.roster.left(cid()).map((p) => p.id), ['giden']);
    expect(
      sef.roster.singers(cid()).map((s) => s.id),
      isNot(contains('giden')),
    );
    await sef.roster.remove(cid(), ['giden']);
    expect(sef.roster.left(cid()), isEmpty);
  });

  group('a picture', () {
    Directory folder() =>
        Directory('${file().parent.path}/photos/${cid().toLowerCase()}');
    List<String> kept() => !folder().existsSync()
        ? const []
        : [for (final f in folder().listSync()) f.uri.pathSegments.last];
    Uint8List png(int n) => Uint8List.fromList([n, n, n]);

    test('is kept with the notes, changed and taken away', () async {
      await sef.roster.put(cid(), profile('ece'));
      await sef.roster.setPhoto(cid(), 'ece', png(1));
      final first = sef.roster.photoPath(cid(), 'ece')!;
      expect(File(first).readAsBytesSync(), png(1));
      expect(sef.roster.profile(cid(), 'ece')!.note, secret);

      // After a restart too.
      final again = await lab.phone('sef');
      await again.roster.load(cid());
      expect(again.roster.photoPath(cid(), 'ece'), first);
      expect(File(first).readAsBytesSync(), png(1));

      // Another name, or a screen would go on showing the old one.
      await sef.roster.setPhoto(cid(), 'ece', png(2));
      expect(sef.roster.photoPath(cid(), 'ece'), isNot(first));
      expect(kept(), hasLength(1));

      await sef.roster.setPhoto(cid(), 'ece', null);
      expect(sef.roster.photoPath(cid(), 'ece'), isNull);
      expect(sef.roster.profile(cid(), 'ece')!.note, secret);
      expect(kept(), isEmpty);
    });

    test('is a note of its own, and goes with the singer\'s notes', () async {
      await sef.roster.setPhoto(cid(), 'ece', png(1));
      await sef.roster.setPhoto(cid(), 'aylin', png(2));
      expect(kept(), hasLength(2));
      await sef.roster.remove(cid(), ['ece']);
      expect(kept(), [sef.roster.profile(cid(), 'aylin')!.photo]);
    });

    test('moves to the member a singer is matched with', () async {
      await sef.roster.put(
        cid(),
        SingerProfile(id: 'off', name: 'Ece H.', part: ChoirPart.soprano),
      );
      await sef.roster.setPhoto(cid(), 'off', png(3));
      await sef.roster.join(cid(), 'off', 'ece');
      final path = sef.roster.photoPath(cid(), 'ece')!;
      expect(File(path).readAsBytesSync(), png(3));
      expect(kept(), hasLength(1));
    });

    test('of the member stays when a singer is matched with them', () async {
      await sef.roster.setPhoto(cid(), 'ece', png(4));
      await sef.roster.put(
        cid(),
        SingerProfile(
          id: 'off',
          name: 'Ece H.',
          part: ChoirPart.soprano,
          note: secret,
        ),
      );
      await sef.roster.join(cid(), 'off', 'ece');
      expect(sef.roster.profile(cid(), 'ece')!.note, secret);
      final path = sef.roster.photoPath(cid(), 'ece')!;
      expect(File(path).readAsBytesSync(), png(4));
    });

    test('chosen leaves no copy behind, and takes nothing else', () async {
      final temp = await Directory('${lab.tmp.path}/gecici').create();
      final other = File('${temp.path}/kayit.wav')..writeAsBytesSync([1]);
      final copy = File('${temp.path}/A1/foto.jpg')
        ..createSync(recursive: true);
      final outside = File('${lab.tmp.path}/asil.jpg')..writeAsBytesSync([2]);
      await dropPickedCopy(copy.path, [temp]);
      await dropPickedCopy(outside.path, [temp]);
      await dropPickedCopy('${temp.path}/yok.jpg', [temp]);
      expect(copy.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
      expect(outside.existsSync(), isTrue);
    });

    test('goes with the choir and with "Delete my data"', () async {
      await sef.roster.setPhoto(cid(), 'ece', png(1));
      await sef.roster.keepOnly('sef', {cid()});
      expect(kept(), hasLength(1));
      await sef.roster.keepOnly('sef', const {});
      expect(folder().existsSync(), isFalse);

      await sef.roster.setPhoto(cid(), 'ece', png(1));
      await sef.clearAll();
      expect(folder().existsSync(), isFalse);
    });

    test('is not shown to another account on the phone', () async {
      await sef.roster.setPhoto(cid(), 'ece', png(1));
      final doc = jsonDecode(file().readAsStringSync()) as Map<String, Object?>;
      file().writeAsStringSync(jsonEncode({...doc, 'owner': 'eski-sef'}));
      final again = await lab.phone('sef');
      await again.roster.load(cid());
      expect(again.roster.photoPath(cid(), 'ece'), isNull);
    });
  });

  group('the reminders', () {
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }

    test('follow the notes, and only a real change is planned', () async {
      final phone = _Notifier();
      final reminders = BirthdayReminders(sef, phone)..start();
      addTearDown(reminders.dispose);
      await settle();
      await sef.roster.put(cid(), profile('ece'));
      await settle();
      expect(phone.plans.expand((p) => p), isEmpty, reason: 'still off');
      expect(await reminders.choose(cid(), {0}), isTrue);
      expect(phone.plans.last.single.title, contains('ece'));
      final n = phone.plans.length;
      sef.touch();
      await settle();
      expect(phone.plans, hasLength(n));
      await sef.roster.put(
        cid(),
        profile('ece').withBirthday(Birthday(day: 15, month: 3)),
      );
      await settle();
      expect(phone.plans.last.single.at.day, 15);
      await reminders.choose(cid(), const {});
      expect(phone.plans.last, isEmpty);
    });

    test('stay off when the phone does not allow them', () async {
      final phone = _Notifier()..allowed = false;
      final reminders = BirthdayReminders(sef, phone)..start();
      addTearDown(reminders.dispose);
      expect(await reminders.choose(cid(), {0}), isFalse);
      expect(sef.roster.leads(cid()), isEmpty);
    });

    test('leave a singer\'s phone alone', () async {
      final ece = await lab.phone('ece');
      final phone = _Notifier();
      final reminders = BirthdayReminders(ece, phone)..start();
      addTearDown(reminders.dispose);
      await settle();
      expect(phone.asked, 0);
      expect(phone.plans, isEmpty);
    });

    test('use ids apart from the practice reminders', () {
      expect(FlutterBirthdayNotifier.firstId, greaterThan(1716));
    });
  });
}
