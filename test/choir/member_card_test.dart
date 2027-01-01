// KORO-KIMLIK-01: a singer's own birthday and picture.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/app/birthdays_screen.dart';
import 'package:resonia/choir/app/choir_scope.dart';
import 'package:resonia/choir/app/choir_screen.dart';
import 'package:resonia/choir/app/my_card_screen.dart';
import 'package:resonia/choir/app/singer_screen.dart';
import 'package:resonia/choir/data/choir_bundle.dart';
import 'package:resonia/choir/data/choir_store.dart';
import 'package:resonia/choir/domain/member_card.dart';
import 'package:resonia/choir/domain/singer_profile.dart';
import 'package:resonia/choir/online/choir_backend.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/ui/kit.dart';

import 'choir_screens_test.dart' show FakeCapture, FakePlayer;
import 'support/choir_lab.dart';

final _png = Uint8List.fromList([1, 2, 3]);
final _born = Birthday(day: 14, month: 3, year: 1998);

class _Files implements ChoirFiles, PhotoFiles {
  @override
  Future<PickedFile?> pick() async => null;
  @override
  Future<bool> share(String path, {Rect? origin}) async => true;
  @override
  Future<bool> open(String path) async => true;
  @override
  Future<Uint8List?> pickPhoto() async => null;
}

void main() {
  test('a card needs something on it, and survives saving', () {
    expect(() => MemberCard(choirId: 'c', memberId: 'm'), throwsArgumentError);
    // It becomes part of a file name.
    expect(
      () => MemberCard(choirId: 'c', memberId: 'm', photoId: '../x'),
      throwsArgumentError,
    );
    final card = MemberCard(
      choirId: 'c',
      memberId: 'm',
      birthday: _born,
      photoId: 'a' * 32,
    );
    final back = MemberCard.fromJson(card.toJson());
    expect((back.birthday, back.photoId), (_born, 'a' * 32));
  });

  test('off until the server has it', () {
    expect(memberCardServerEnabled, isFalse);
  });

  group('between phones', () {
    late ChoirLab lab;
    late ChoirStore sef, ece, aylin;

    setUp(() async {
      lab = await ChoirLab.open();
      sef = await lab.phone('sef')
        ..cards.on = true;
      ece = await lab.phone('ece')
        ..cards.on = true;
      aylin = await lab.phone('aylin')
        ..cards.on = true;
      await sef.roster.load(lab.choirId);
    });
    tearDown(() => lab.close());

    Future<void> read(ChoirStore store) async {
      await store.syncOnline(lab.choirId);
      await store.cards.fetch(lab.choirId);
    }

    test('the conductor gets it, another singer does not', () async {
      final id = lab.choirId;
      await ece.cards.save(id, birthday: _born, photo: _png);
      await read(sef);
      await read(aylin);
      final onBoard = sef.roster.singers(id).firstWhere((s) => s.id == 'ece');
      expect(onBoard.birthday, _born);
      expect(onBoard.ageOn(DateTime(2027, 1, 1)), 28);
      final path = sef.roster.photoPath(id, 'ece')!;
      expect(await File(path).readAsBytes(), _png);
      expect(aylin.memberCards, isEmpty);
      expect(aylin.cards.mine(id), isNull);
      expect(
        await lab.remotes['aylin']!.cardPhoto(id, ece.cards.mine(id)!.photoId!),
        isNull,
      );
    });

    test('the conductor has no card of their own to fill in', () async {
      expect(sef.cards.canShare(lab.choirId), isFalse);
      await expectLater(
        sef.cards.save(lab.choirId, birthday: _born),
        throwsA(isA<ChoirBackendException>()),
      );
    });

    test('it comes before what the conductor wrote, and that stays', () async {
      final id = lab.choirId;
      final guess = Birthday(day: 1, month: 1);
      await sef.roster.put(id, SingerProfile(id: 'ece', birthday: guess));
      await sef.roster.setPhoto(id, 'ece', Uint8List.fromList([9]));
      await ece.cards.save(id, birthday: _born, photo: _png);
      await read(sef);
      Birthday? shown() =>
          sef.roster.singers(id).firstWhere((s) => s.id == 'ece').birthday;
      expect(shown(), _born);
      expect(sef.roster.photoPath(id, 'ece'), contains('/cards/'));

      await ece.cards.remove(id);
      await read(sef);
      expect(shown(), guess);
      expect(sef.roster.photoPath(id, 'ece'), contains('/roster/'));
    });

    test('a picture is read once, and goes when it is taken back', () async {
      final id = lab.choirId;
      await ece.cards.save(id, birthday: _born, photo: _png);
      await read(sef);
      await read(sef);
      expect(lab.remotes['sef']!.photoReads, 1);
      final old = sef.roster.photoPath(id, 'ece')!;

      // The birthday changes, the picture stays.
      await ece.cards.save(
        id,
        birthday: Birthday(day: 15, month: 3),
        keepPhoto: true,
      );
      await read(sef);
      expect(sef.roster.photoPath(id, 'ece'), old);

      await ece.cards.save(id, birthday: _born);
      await read(sef);
      expect(sef.roster.photoPath(id, 'ece'), isNull);
      expect(File(old).existsSync(), isFalse);
    });

    test('a restart keeps both without asking again', () async {
      final id = lab.choirId;
      await ece.cards.save(id, birthday: _born, photo: _png);
      await read(sef);
      final again = await lab.phone('sef', synced: false)
        ..cards.on = true;
      await again.cards.fetch(id);
      await again.roster.load(id);
      expect(again.roster.photoPath(id, 'ece'), isNotNull);
      expect(lab.remotes['sef']!.photoReads, 0);
    });

    test('signed out: nothing of it stays on the phone', () async {
      final id = lab.choirId;
      await ece.cards.save(id, birthday: _born, photo: _png);
      await read(sef);
      final path = sef.roster.photoPath(id, 'ece')!;
      await sef.forgetOnline(id);
      expect(sef.memberCards, isEmpty);
      expect(File(path).existsSync(), isFalse);
    });

    test('the birthday reminder uses it', () async {
      final id = lab.choirId;
      await sef.roster.setLeads(id, {0});
      await ece.cards.save(id, birthday: _born);
      await read(sef);
      expect(sef.roster.birthdayBooks().single.people.single, ('ece', _born));
    });
  });

  group('on screen', () {
    Future<ChoirLab> open(WidgetTester tester) async =>
        (await tester.runAsync(ChoirLab.open))!;

    Future<void> show(
      WidgetTester tester,
      ChoirStore store,
      Widget screen,
    ) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChoirScope(
          store: store,
          bundles: ChoirBundles(store, () async => Directory.systemTemp),
          newPlayer: FakePlayer.new,
          newCapture: () => FakeCapture(() => AudioRouteKind.wired),
          workDirectory: () async => Directory.systemTemp,
          files: _Files(),
          child: MaterialApp(
            theme: trainerTheme(),
            locale: const Locale('tr'),
            supportedLocales: const [Locale('tr'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: screen,
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('the row is there only for a singer and only when on', (
      tester,
    ) async {
      final lab = await open(tester);
      addTearDown(() => tester.runAsync(lab.close));
      final ece = (await tester.runAsync(() => lab.phone('ece')))!;
      await show(tester, ece, ChoirScreen(choirId: lab.choirId));
      expect(find.byKey(const Key('choir_my_card')), findsNothing);
      ece.cards.on = true;
      ece.touch();
      await tester.pump();
      expect(find.byKey(const Key('choir_my_card')), findsOneWidget);
      final sef = (await tester.runAsync(() => lab.phone('sef')))!
        ..cards.on = true;
      await show(tester, sef, ChoirScreen(choirId: lab.choirId));
      expect(find.byKey(const Key('choir_my_card')), findsNothing);
    });

    testWidgets('who sees it is said before it is sent', (tester) async {
      final lab = await open(tester);
      addTearDown(() => tester.runAsync(lab.close));
      final ece = (await tester.runAsync(() => lab.phone('ece')))!
        ..cards.on = true;
      await show(tester, ece, MyCardScreen(choirId: lab.choirId));
      expect(find.text('Koroda kullanılacak'), findsOneWidget);
      expect(find.textContaining('Diğer koristler görmez'), findsOneWidget);
      BigButton save() => tester.widget(find.byKey(const Key('my_card_save')));
      expect(save().onPressed, isNull);

      await tester.enterText(find.byType(TextField), '31021998');
      await tester.pump();
      await tester.tap(find.byKey(const Key('my_card_save')));
      await tester.pump();
      expect(find.text('Böyle bir gün yok'), findsOneWidget);
      expect(lab.work.cards, isEmpty);

      await tester.enterText(find.byType(TextField), '14031998');
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('my_card_save')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(lab.work.cards.single.birthday, _born);
    });

    testWidgets('the conductor does not write over it', (tester) async {
      final lab = await open(tester);
      addTearDown(() => tester.runAsync(lab.close));
      final id = lab.choirId;
      final sef = (await tester.runAsync(() async {
        final ece = await lab.phone('ece')
          ..cards.on = true;
        await ece.cards.save(id, birthday: _born, photo: _png);
        final store = await lab.phone('sef')
          ..cards.on = true;
        await store.cards.fetch(id);
        await store.roster.load(id);
        return store;
      }))!;
      await show(tester, sef, SingerScreen(choirId: id, singerId: 'ece'));
      expect(find.text('Korist kendisi girdi'), findsOneWidget);
      expect(find.byKey(const Key('photo_choose')), findsNothing);
      await show(tester, sef, SingerEditor(choirId: id, singerId: 'ece'));
      expect(find.byKey(const Key('singer_birthday_field')), findsNothing);
      await show(tester, sef, BirthdaysScreen(choirId: id));
      expect(find.byKey(const Key('birthday_field_ece')), findsNothing);
      expect(find.byKey(const Key('birthday_field_aylin')), findsOneWidget);
      expect(find.byKey(const Key('birthdays_own')), findsOneWidget);
    });
  });
}
