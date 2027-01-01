// KORO-KIMLIK-01 on screen: the conductor's dashboard, a singer's card, the
// birthday list and a work against the choir.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/app/events_screen.dart';
import 'package:resonia/choir/app/assignment_screen.dart';
import 'package:resonia/choir/app/birthdays_screen.dart';
import 'package:resonia/choir/app/choir_faces.dart';
import 'package:resonia/choir/app/choir_mode.dart';
import 'package:resonia/choir/app/choir_scope.dart';
import 'package:resonia/choir/app/face_photo.dart';
import 'package:resonia/choir/app/singer_face.dart';
import 'package:resonia/choir/app/singer_screen.dart';
import 'package:resonia/choir/app/roster_screen.dart';
import 'package:resonia/choir/data/birthday_reminders.dart';
import 'package:resonia/choir/data/choir_bundle.dart';
import 'package:resonia/choir/data/choir_store.dart';
import 'package:resonia/choir/domain/assignment.dart';
import 'package:resonia/choir/domain/birthday_plan.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/choir/domain/choir_board.dart';
import 'package:resonia/choir/domain/choir_identity.dart';
import 'package:resonia/choir/domain/singer_profile.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/trainer/ui/kit.dart';

import 'choir_screens_test.dart' show FakeCapture, FakeFiles, FakePlayer;
import 'support/choir_lab.dart';
import 'support/sample_choir.dart';

class _Notifier implements BirthdayNotifier {
  var allowed = false;
  List<BirthdayNote> last = const [];
  @override
  Future<bool> askPermission() async => allowed;
  @override
  Future<void> plan(List<BirthdayNote> notes) async => last = notes;
}

class _PhotoPhone extends FakeFiles implements PhotoFiles {
  Uint8List? next;
  var fails = false;
  @override
  Future<Uint8List?> pickPhoto() async =>
      fails ? throw PlatformException(code: 'load_failed') : next;
}

class _Player extends FakePlayer {
  static final opened = <int>[];
  @override
  Future<Duration?> open(String path, {bool loop = false}) {
    opened.add(File(path).lengthSync());
    return super.open(path, loop: loop);
  }
}

void main() {
  late ChoirLab lab;
  late ChoirStore sef;
  late _Notifier phone;
  late BirthdayReminders reminders;
  String cid() => lab.choirId;

  setUp(() async {
    lab = await ChoirLab.open();
    lab.server.now = DateTime(2027, 1, 1, 12);
    lab.work.migrated = true;
    sef = await lab.phone('sef');
    phone = _Notifier();
    reminders = BirthdayReminders(sef, phone)..start();
    _Player.opened.clear();
  });
  tearDown(() async {
    reminders.dispose();
    await lab.close();
  });

  Future<void> settle(WidgetTester tester, [int turns = 12]) async {
    for (var i = 0; i < turns; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump();
    }
    // A save or a picture is real work: on a busy machine it takes longer,
    // and its button turns until it is done. So real time passes as well.
    for (var i = 0; i < 1500 && tester.binding.hasScheduledFrame; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 4)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.binding.hasScheduledFrame, isFalse);
  }

  Future<void> open(
    WidgetTester tester, {
    Locale locale = const Locale('tr'),
    double scale = 1,
    String? section = 'Koristler',
    ChoirFiles? files,
  }) async {
    await tester.pumpWidget(const SizedBox());
    tester.view.physicalSize = const Size(1170, 10800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChoirScope(
        store: sef,
        birthdays: reminders,
        bundles: ChoirBundles(sef, () async => lab.tmp),
        files: files ?? FakeFiles(),
        newPlayer: _Player.new,
        newCapture: () => FakeCapture(() => AudioRouteKind.wired),
        workDirectory: () async => lab.tmp,
        child: MaterialApp(
          theme: trainerTheme(),
          locale: locale,
          supportedLocales: const [Locale('en'), Locale('tr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: RosterScreen(choirId: cid()),
        ),
      ),
    );
    await settle(tester);
    // The board comes first; the section's name is also a heading on it.
    if (section != null) {
      await tester.tap(find.text(section).first);
      await settle(tester);
    }
  }

  Finder key(String k) => find.byKey(Key(k));
  Future<void> tap(WidgetTester tester, Finder f, [int turns = 12]) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await settle(tester, turns);
  }

  Finder inside(String k, String words) =>
      find.descendant(of: key(k), matching: find.textContaining(words));
  Future<void> back(WidgetTester tester, Type page) async {
    Navigator.of(tester.element(find.byType(page))).pop();
    await settle(tester);
  }

  /// The MIDI is read and the sound made in another isolate: wait for what
  /// they bring, not for a time.
  Future<void> until(WidgetTester tester, bool Function() there) async {
    for (var i = 0; i < 400 && !there(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(there(), isTrue);
    await tester.pumpAndSettle();
  }

  String words(WidgetTester tester, String k) =>
      tester.widget<Text>(key(k)).data!;

  /// Before [fillChoir]: a change of works reads the members again.
  Future<void> addWork(WidgetTester tester, {bool tenorHigh = false}) => tester
      .runAsync(() async {
        final f = File('${lab.tmp.path}/ave.mid')
          ..writeAsBytesSync(sampleMidi(tenorHigh: tenorHigh));
        final midi = await sef.addMidi(
          choir: sef.choir(cid())!,
          sourcePath: f.path,
          fileName: 'ave.mid',
          rights: RightsDeclaration.publicDomain,
          trackParts: sampleParts,
        );
        final w = await sef.workRepo.create(
          choirId: cid(),
          title: 'Ave verum',
          composer: '',
          voicing: 'SATB',
        );
        await sef.workRepo.update(w, (n) => n.revised(midiIds: [midi.id]));
        await sef.workRepo.create(
          choirId: cid(),
          title: 'Notasız eser',
          composer: '',
          voicing: 'SATB',
        );
      })
      .then((_) {});

  test('no word of the dashboard is hidden by the choir\'s own text', () {
    // A class member wins over an extension's without a warning: "range"
    // and "listenTitle" once showed the wrong words.
    Set<String> names(String path) => {
      for (final m in RegExp(
        r'^  \S.*?\bget (\w+)|^  (?:String|\(String, String\)) (\w+)\(',
        multiLine: true,
      ).allMatches(File(path).readAsStringSync()))
        m[1] ?? m[2]!,
    };
    final mine = names('lib/choir/app/identity_text.dart');
    expect(mine, hasLength(greaterThan(80)));
    expect(
      mine.intersection(names('lib/choir/app/choir_text.dart')).difference({
        '_',
      }),
      isEmpty,
    );
  });

  testWidgets('the list shows age, range and the next birthdays', (
    tester,
  ) async {
    await tester.runAsync(() => fillChoir(sef, cid()));
    await open(tester);
    expect(
      find.descendant(
        of: key('members_k0'),
        matching: find.text('28 yaşında · La3–Do6'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: key('birthday_k0'),
        matching: find.textContaining('29 yaşına giriyor'),
      ),
      findsOneWidget,
    );
    // Nothing is known of Hande: no zero, no guess.
    expect(
      find.descendant(
        of: key('members_off1'),
        matching: find.textContaining('uygulamada değil'),
      ),
      findsOneWidget,
    );
    expect(find.text('2 koristinki eksik'), findsOneWidget);
  });

  testWidgets('birthdays are typed on one page and come back as ages', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('roster_birthdays'));
    Finder field(String id) => find.descendant(
      of: key('birthday_field_$id'),
      matching: find.byType(TextField),
    );
    await tester.enterText(field('ece'), '31021998');
    await tester.enterText(field('aylin'), '0305');
    await tap(tester, key('birthdays_save'));
    expect(find.text('Böyle bir gün yok'), findsOneWidget);
    expect(sef.roster.profiles(cid()), isEmpty);
    await tester.enterText(field('ece'), '14031998');
    await tap(tester, key('birthdays_save'));
    expect(
      sef.roster.profile(cid(), 'ece')!.birthday,
      Birthday(day: 14, month: 3, year: 1998),
    );
    expect(sef.roster.profile(cid(), 'aylin')!.birthday!.year, isNull);
    // The first birthdays bring the reminder up; nothing is on by itself.
    expect(key('reminder_0'), findsOneWidget);
    expect(sef.roster.leads(cid()), isEmpty);
    await tap(tester, find.text('Tamam'));
    expect(find.text('28 yaşında'), findsOneWidget);
    // Emptying a field takes the birthday back.
    await tap(tester, key('roster_birthdays'));
    await tester.enterText(field('ece'), '');
    await tap(tester, key('birthdays_save'));
    expect(sef.roster.profile(cid(), 'ece'), isNull);
    expect(key('reminder_0'), findsNothing, reason: 'offered once');
  });

  testWidgets('a reminder is asked for and refused or planned', (tester) async {
    await tester.runAsync(() => fillChoir(sef, cid()));
    await open(tester);
    await tap(tester, key('roster_reminder'));
    await tap(tester, key('reminder_0'));
    expect(key('reminder_denied'), findsOneWidget);
    expect(sef.roster.leads(cid()), isEmpty);
    phone.allowed = true;
    await tap(tester, key('reminder_0'));
    expect(key('reminder_denied'), findsNothing);
    expect(sef.roster.leads(cid()), {0});
    expect(phone.last.first.title, 'Bugün doğum günü: Ayşe Kaya');
  });

  testWidgets('the card keeps what the conductor writes', (tester) async {
    await open(tester);
    await tap(tester, key('members_ece'));
    // Words of the choir's own text class would hide the same name here.
    expect(find.text('Ses aralığı'), findsOneWidget);
    expect(find.textContaining('Bilinmiyor.'), findsOneWidget);
    await tap(tester, key('singer_edit'));
    await tap(tester, key('singer_desk_second'));
    await tap(tester, key('singer_heard_add'));
    // Starts at the part's usual notes, Do4–La5; one semitone higher.
    await tap(
      tester,
      find.descendant(of: key('singer_high'), matching: find.byIcon(Ic.plus)),
    );
    await tap(tester, key('skill_tuning_strong'));
    await tap(tester, key('skill_rhythm_steady'));
    await tap(tester, key('skill_rhythm_steady')); // taken back
    await tester.enterText(key('singer_note_field'), 'Solo ister');
    await tap(tester, key('singer_save'));
    final p = sef.roster.profile(cid(), 'ece')!;
    expect(p.skills, {SingerSkill.tuning: SkillLevel.strong});
    expect(p.heard!.span, NoteSpan(60, 82));
    expect(p.desk, PartDesk.second);
    expect(words(tester, 'singer_range'), 'Do4–Si♭5');
    expect(words(tester, 'singer_note'), 'Solo ister');
    // Saving again does not make an old range new.
    final heardOn = p.heard!.heardOn;
    lab.pass(const Duration(days: 3));
    await tap(tester, key('singer_edit'));
    await tap(tester, key('singer_save'));
    expect(sef.roster.profile(cid(), 'ece')!.heard!.heardOn, heardOn);
  });

  testWidgets('a singer outside the app is added, matched and removed', (
    tester,
  ) async {
    await open(tester);
    Future<void> add(String name) async {
      await tap(tester, key('roster_add'));
      await tester.enterText(key('singer_name'), name);
      await tester.pump();
      await tap(tester, key('part_chip_bass'));
      await tester.enterText(
        find.descendant(
          of: key('singer_birthday_field'),
          matching: find.byType(TextField),
        ),
        '01021980',
      );
      await tap(tester, key('singer_save'));
    }

    await add('Murat');
    await tap(tester, find.text('Tamam')); // the reminder, offered once
    await tap(tester, find.text('Murat'));
    await tap(tester, key('singer_match'));
    await tap(tester, key('match_ece'));
    expect(find.text('Murat'), findsNothing);
    expect(sef.roster.profile(cid(), 'ece')!.birthday!.year, 1980);

    await add('Veli');
    await tap(tester, find.text('Veli'));
    await tap(tester, key('singer_remove'));
    await tap(tester, find.text('Sil'));
    expect(find.text('Veli'), findsNothing);
    expect(sef.roster.profiles(cid()).keys, ['ece']);
  });

  testWidgets('the choir page says how many it counts', (tester) async {
    await tester.runAsync(() => fillChoir(sef, cid()));
    await open(tester, section: null);
    expect(
      find.descendant(of: key('fact_singers'), matching: find.text('12')),
      findsOneWidget,
    );
    expect(inside('pick_soprano', '5'), findsOneWidget);
    expect(inside('tile_age', '9 / 12 kişiden'), findsOneWidget);
    await tap(tester, key('tile_range'));
    expect(key('two_k9'), findsOneWidget);
  });

  testWidgets('the board holds the choir and opens what it names', (
    tester,
  ) async {
    await addWork(tester);
    await tester.runAsync(() => fillChoir(sef, cid()));
    fillLive(sef, cid());
    await open(tester, section: null);
    // What is next, with the answers as they stand.
    for (final answer in [
      '7 geliyor',
      '1 belki',
      '1 gelemiyor',
      '2 yanıt yok',
    ]) {
      expect(inside('tile_turnout', answer), findsOneWidget);
    }
    expect(inside('board_event_e2', '90 gün sonra'), findsOneWidget);
    expect(inside('board_birthday_k0', '29 yaşına giriyor'), findsOneWidget);
    // What deserves a look: the choir now, before the choir in general.
    expect(
      inside('concern_0', 'Salı provası: Tenor partisinde bir kişi kalıyor'),
      findsOneWidget,
    );
    expect(inside('concern_1', 'Derya Şen'), findsOneWidget);
    await tap(tester, key('concerns_all'));
    expect(key('concerns_all'), findsNothing);
    expect(find.textContaining('partisinde güçlü dayanak yok'), findsOneWidget);
    expect(inside('tile_homework', '6 / 11'), findsOneWidget);
    expect(inside('tile_homework', '5 gün kaldı'), findsOneWidget);
    // The singers and the works have sections of their own: not said twice.
    expect(find.text('Bora Can'), findsNothing);
    expect(find.text('Notasız eser'), findsNothing);
    // A line goes to the page it is about.
    await tap(tester, key('board_event_e1'));
    expect(find.byType(EventScreen), findsOneWidget);
    await back(tester, EventScreen);
    await tap(tester, key('board_queue'));
    expect(find.byType(ChoirListenTab), findsOneWidget);
    expect(tester.takeException(), isNull);
    await back(tester, ChoirListenTab);
    await tap(tester, key('tile_homework'));
    expect(find.byType(AssignmentScreen), findsOneWidget);
    await back(tester, AssignmentScreen);
  });

  testWidgets('a part is picked and the figures answer for it in place', (
    tester,
  ) async {
    await tester.runAsync(() => fillChoir(sef, cid()));
    fillLive(sef, cid());
    await open(tester, section: null);
    final homework = HomeworkState(
      sef.assignments.firstWhere((a) => a.id == 'a1'),
      sef.singersOf(cid()),
      sef.submissions,
    );
    final (done, asked) = homework.part(ChoirPart.soprano)!;
    await tap(tester, key('pick_soprano'));
    expect(inside('fact_singers', '5'), findsOneWidget);
    expect(inside('fact_singers', 'Soprano'), findsOneWidget);
    expect(inside('tile_homework', '$done / $asked'), findsOneWidget);
    // 28, 25, 41 and 47; Selin gave no birthday.
    expect(words(tester, 'fact_age'), '35,3');
    expect(inside('tile_age', '4 / 5 kişiden'), findsOneWidget);
    expect(inside('tile_range', 'La3–Do6'), findsOneWidget);
    // No page was opened, and a second tap shows the whole choir again.
    expect(find.byType(RosterScreen), findsOneWidget);
    await tap(tester, key('pick_soprano'));
    expect(inside('fact_singers', '12'), findsOneWidget);
    expect(inside('tile_homework', '6 / 11'), findsOneWidget);
  });

  testWidgets('the list is narrowed to roles and to what is missing', (
    tester,
  ) async {
    await tester.runAsync(() => fillChoir(sef, cid()));
    fillLive(sef, cid());
    await open(tester);
    expect(inside('members_k10', '67 yaşında · Mi2–Re4'), findsOneWidget);
    expect(inside('members_off1', 'Murat Öz'), findsOneWidget);
    await tap(tester, key('singers_leads'));
    expect(inside('members_k6', 'Nur Yıldız'), findsOneWidget);
    expect(key('members_k10'), findsNothing);
    await tap(tester, key('singers_players'));
    expect(inside('members_k0', 'Keman'), findsOneWidget);
    await tap(tester, key('singers_missing'));
    expect(inside('members_k4', 'Ses aralığı bilinmiyor'), findsOneWidget);
    expect(key('members_k0'), findsNothing);
    // Where birthdays are typed is at hand while they are missing.
    await tap(tester, key('roster_birthdays'));
    expect(find.byType(BirthdaysScreen), findsOneWidget);
    await back(tester, BirthdaysScreen);
    await tap(tester, key('singers_all'));
    expect(key('members_k10'), findsOneWidget);
  });

  testWidgets('a swipe goes to the section beside', (tester) async {
    await tester.runAsync(() => fillChoir(sef, cid()));
    await open(tester, section: null);
    Future<void> swipe(double dx) async {
      await tester.flingFrom(const Offset(195, 700), Offset(dx, 0), 1200);
      await settle(tester);
    }

    await swipe(200);
    expect(key('tile_age'), findsOneWidget, reason: 'nothing before the first');
    await swipe(-200);
    expect(key('members_k0'), findsOneWidget);
    await swipe(-200);
    expect(key('two_k9'), findsOneWidget);
    await swipe(200);
    expect(key('members_k0'), findsOneWidget);
  });

  testWidgets('a face in the half circle opens its singer', (tester) async {
    await tester.runAsync(() => fillChoir(sef, cid()));
    await open(tester, section: null);
    final faces = find.descendant(
      of: find.byType(ChoirFaces),
      matching: find.byType(SingerFace),
    );
    expect(faces, findsNWidgets(12));
    final third = tester.widget<SingerFace>(faces.at(2)).singer;
    await tap(tester, faces.at(2));
    expect(
      tester.widget<SingerScreen>(find.byType(SingerScreen)).singerId,
      third.id,
    );
  });

  testWidgets('a crowd still fits, on the board and its pages', (tester) async {
    await tester.runAsync(() => fillLarge(sef, cid()));
    await open(tester, section: null);
    expect(tester.takeException(), isNull);
    await tap(tester, key('pick_soprano'));
    expect(tester.takeException(), isNull);
    for (final tab in ['Koristler', 'Sesler']) {
      await tap(tester, find.text(tab).first);
      expect(tester.takeException(), isNull, reason: tab);
    }
  });

  for (final count in [1, 2, 3, 7, 90]) {
    testWidgets('a half circle of $count stays inside its card', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChoirScope(
          store: sef,
          bundles: ChoirBundles(sef, () async => lab.tmp),
          files: FakeFiles(),
          newPlayer: FakePlayer.new,
          newCapture: () => FakeCapture(() => AudioRouteKind.wired),
          workDirectory: () async => lab.tmp,
          child: MaterialApp(
            theme: trainerTheme(),
            locale: const Locale('tr'),
            supportedLocales: const [Locale('tr')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Center(
              child: SizedBox(
                width: 314,
                child: ChoirFaces(
                  choirId: cid(),
                  onSinger: (_) {},
                  singers: [
                    for (var i = 0; i < count; i++)
                      RosterSinger(
                        id: '$i',
                        name: 'Ad $i',
                        part: ChoirPart.values[i * 4 ~/ count],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final all = tester.getRect(find.byType(ChoirFaces)).inflate(0.5);
      final faces = [
        for (final e in find.byType(SingerFace).evaluate())
          tester.getRect(find.byWidget(e.widget)),
      ];
      final words = tester.getRect(find.text('$count'));
      for (final (i, f) in faces.indexed) {
        expect(all.contains(f.topLeft) && all.contains(f.bottomRight), isTrue);
        expect((f.center - words.center).distance, greaterThan(f.width / 2));
        for (final g in faces.skip(i + 1)) {
          expect((f.center - g.center).distance, greaterThan(f.width - 0.5));
        }
      }
    });
  }

  testWidgets('a picture is chosen, placed, kept and removed', (tester) async {
    await tester.runAsync(() => fillChoir(sef, cid()));
    await open(tester);
    // Without a picture chooser nothing is offered.
    await tap(tester, key('members_k0'));
    expect(key('photo_choose'), findsNothing);

    final phone = _PhotoPhone();
    await open(tester, files: phone);
    await tap(tester, key('members_k0'));
    expect(key('photo_remove'), findsNothing);
    // Nothing chosen, nothing changed.
    await tap(tester, key('photo_choose'));
    expect(sef.roster.photoPath(cid(), 'k0'), isNull);
    // Not a picture: said, and nothing kept.
    phone.next = Uint8List.fromList([1, 2, 3]);
    await tap(tester, key('photo_choose'));
    expect(find.textContaining('Bu resim açılamadı'), findsOneWidget);
    expect(sef.roster.photoPath(cid(), 'k0'), isNull);

    // Only in iCloud, and no line: said as well.
    ScaffoldMessenger.of(
      tester.element(key('photo_choose')),
    ).removeCurrentSnackBar();
    await settle(tester);
    expect(find.textContaining('Bu resim açılamadı'), findsNothing);
    phone.fails = true;
    await tap(tester, key('photo_choose'));
    expect(find.textContaining('Bu resim açılamadı'), findsOneWidget);
    phone.fails = false;

    phone.next = (await tester.runAsync(() => samplePicture(1)))!;
    await tap(tester, key('photo_choose'));
    expect(key('face_crop'), findsOneWidget);
    await tap(tester, key('face_larger'));
    await tap(tester, key('face_larger'));
    await tap(tester, key('face_smaller'));
    await tester.drag(key('face_crop'), const Offset(-30, 20));
    await tap(tester, key('face_use'));
    await until(tester, () => sef.roster.photoPath(cid(), 'k0') != null);
    final path = sef.roster.photoPath(cid(), 'k0')!;
    final kept = (await tester.runAsync(
      () async => readPicture(await File(path).readAsBytes()),
    ))!;
    expect((kept.width, kept.height), (facePixels, facePixels));
    kept.dispose();

    // Saving the notes does not lose it, and the list shows it.
    await settle(tester);
    await tap(tester, key('singer_edit'));
    await tap(tester, key('singer_save'));
    expect(sef.roster.photoPath(cid(), 'k0'), path);
    expect(find.text('Resmi değiştir'), findsOneWidget);

    await tap(tester, key('photo_remove'));
    await tap(tester, find.text('Vazgeç'));
    expect(sef.roster.photoPath(cid(), 'k0'), path);
    await tap(tester, key('photo_remove'));
    await tap(tester, find.text('Sil'));
    await until(tester, () => sef.roster.photoPath(cid(), 'k0') == null);
    expect(File(path).existsSync(), isFalse);
    expect(sef.roster.profile(cid(), 'k0')!.birthday, isNotNull);
  });

  testWidgets('a board with nothing written yet claims nothing', (
    tester,
  ) async {
    await open(tester, section: null);
    expect(key('board_no_event'), findsOneWidget);
    expect(key('tile_homework'), findsNothing);
    expect(key('tile_turnout'), findsNothing);
    expect(words(tester, 'fact_age'), '–');
    expect(inside('tile_age', 'Doğum yılı girilmedi.'), findsOneWidget);
    await tap(tester, find.text('Koristler').first);
    expect(key('singers_leads'), findsNothing);
    await tap(tester, find.text('Sesler').first);
    expect(find.textContaining('Aralığı bilinen korist yok'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('a work shows who does not reach it, the key and the sound', (
    tester,
  ) async {
    await addWork(tester);
    await tester.runAsync(() => fillChoir(sef, cid()));
    await open(tester, section: 'Eserler');
    expect(find.text('MIDI bağlı değil'), findsOneWidget);
    final hardest = find.textContaining('En zorlanan Soprano: 1 / 4 kişi');
    await until(tester, () => hardest.evaluate().isNotEmpty);
    final w = sef.workRepo.of(cid()).firstWhere((w) => w.title == 'Ave verum');
    await tap(tester, key('fit_${w.id}'));
    await until(tester, () => key('fit_reach_soprano').evaluate().isNotEmpty);
    expect(words(tester, 'fit_reach_soprano'), contains('1 / 4 kişi'));
    expect(words(tester, 'fit_short_soprano'), contains('Ece Demir'));
    expect(words(tester, 'fit_key'), 'Yazıldığı gibi');
    expect(find.text('Yapay sesle dinle'), findsOneWidget);
    await tap(tester, key('fit_key_down'));
    expect(words(tester, 'fit_key'), '1 yarım ses pes');

    // The wheel on the button turns until the sound is made.
    await tester.tap(key('listen_play'));
    await until(tester, () => _Player.opened.length == 1);
    // A hard spot plays alone, from the bar before it.
    await tester.tap(find.byIcon(Ic.play).first);
    await until(tester, () => _Player.opened.length == 2);
    expect(_Player.opened.last, lessThan(_Player.opened.first));
    expect(words(tester, 'listen_what'), startsWith('Ölçü '));
    expect(key('listen_error'), findsNothing);
    // On a phone the spots are far from the bottom; the player is not.
    tester.view.physicalSize = const Size(1170, 2532);
    await settle(tester);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 9000));
    await settle(tester);
    final spot = key('spot_soprano_3').evaluate().isEmpty
        ? find.byIcon(Ic.play).first
        : key('spot_soprano_3');
    await tester.ensureVisible(spot);
    await settle(tester);
    await tester.tap(spot);
    await until(tester, () => _Player.opened.length == 3);
    await tap(tester, key('listen_more'));
    await tap(tester, key('listen_bass'));
    await tester.tap(key('listen_play'));
    await until(tester, () => _Player.opened.length == 4);
  });

  testWidgets('a tenor written high is asked about once', (tester) async {
    await addWork(tester, tenorHigh: true);
    await tester.runAsync(() => fillChoir(sef, cid()));
    await open(tester, section: 'Eserler');
    final ask = find.text('Önce oktav sorusunu yanıtla');
    await until(tester, () => ask.evaluate().isNotEmpty);
    await tap(tester, ask);
    final yes = key('fit_octave_yes');
    await until(tester, () => yes.evaluate().isNotEmpty);
    await tap(tester, yes);
    final reach = key('fit_reach_tenor');
    await until(tester, () => reach.evaluate().isNotEmpty);
    expect(words(tester, 'fit_reach_tenor'), contains('La4'));
    final midi = sef.midiOf(cid()).single;
    expect(sef.roster.octaves(cid(), midi.id), {ChoirPart.tenor});

    // A wrong tap is not for ever, whichever answer it was.
    await tap(tester, key('fit_octave_change'));
    await until(tester, () => yes.evaluate().isNotEmpty);
    expect(sef.roster.octaves(cid(), midi.id), isNull);
    await tap(tester, key('fit_octave_no'));
    await until(tester, () => reach.evaluate().isNotEmpty);
    expect(sef.roster.octaves(cid(), midi.id), isEmpty);
    await tap(tester, key('fit_octave_change'));
    await until(tester, () => yes.evaluate().isNotEmpty);
  });

  for (final locale in const [Locale('tr'), Locale('en')]) {
    testWidgets('every section fits at large text, ${locale.languageCode}', (
      tester,
    ) async {
      await addWork(tester);
      await tester.runAsync(() => fillChoir(sef, cid()));
      fillLive(sef, cid());
      await open(tester, locale: locale, scale: 1.6, section: null);
      expect(tester.takeException(), isNull);
      await tap(tester, key('pick_tenor'));
      expect(tester.takeException(), isNull);
      for (final tab
          in locale.languageCode == 'tr'
              ? ['Koristler', 'Sesler', 'Eserler']
              : ['Singers', 'Voices', 'Works']) {
        await tap(tester, find.text(tab).first);
        expect(tester.takeException(), isNull);
      }
      final w = sef.workRepo
          .of(cid())
          .firstWhere((w) => w.title == 'Ave verum');
      await tap(tester, key('fit_${w.id}'));
      await until(tester, () => key('listen_play').evaluate().isNotEmpty);
      await tap(tester, key('listen_more'));
      expect(tester.takeException(), isNull);
    });
  }
}
