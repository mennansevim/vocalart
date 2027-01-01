import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/domain/learning_package.dart';
import 'package:resonia/trainer/domain/step_review.dart';
import 'package:resonia/trainer/koro/koro_hub.dart';
import 'package:resonia/trainer/learn/levels_screen.dart';
import 'package:resonia/trainer/learn/package_flow.dart' show afterCheckLine;
import 'package:resonia/trainer/state/trainer_store.dart';
import 'package:resonia/trainer/ui/opening_rows.dart';
import 'package:resonia/trainer/ui/study_page_header.dart';

import '../support/tour_fonts.dart';
import 'trainer_app_test.dart' show app, settle, tapKey;

/// The four tabs and the Seviyeler page (SEKME-DORT-01). Two cursors must
/// stay apart: the ladder says which level the learner is on, the store's
/// own says what comes next today, which on a review day is an exercise of
/// an earlier level.
///
/// `--dart-define=OUT=dir` writes each state as a picture.
const _output = String.fromEnvironment('OUT');

const _today = '2026-10-29';

Future<TrainerStore> _open([Map<String, Object?> more = const {}]) async {
  final s = TrainerStore(
    MemoryTrainerPersistence({
      'onboardingDone': true,
      'setupDone': true,
      'dailyMinutes': 10,
      'answers': {
        'goals': ['beginner'],
        'goal': 'beginner',
        'goalsDay': _today,
      },
      ...more,
    }),
    clock: () => DateTime(2026, 10, 29, 9),
  );
  await s.load();
  return s;
}

/// [step] clean on each of [days].
void _clean(TrainerStore s, PackageStep step, List<String> days) {
  final level = programmeLevels.firstWhere((l) => l.steps.contains(step));
  final ledger = s.ledgerOf(packageOfLevel(level).id);
  for (final day in days) {
    ledger.addPractice(
      step.id,
      attemptId: '${step.id}-$day',
      day: day,
      clean: true,
    );
  }
}

/// [level]'s check passed on [day]; [firm] = consolidated a week later.
void _pass(
  TrainerStore s,
  PackageLevel level, {
  String day = '2026-10-27',
  bool firm = false,
}) {
  final ledger = s.ledgerOf(packageOfLevel(level).id);
  for (final (id, on) in [
    (level.check.id, day),
    if (firm) (consolidationOf(level).id, addDays(day, consolidationDays)),
  ]) {
    ledger.addCheck(
      id,
      attemptIds: [for (final p in level.check.parts) '$id-${p.reviewStepId}'],
      day: on,
      partsPassed: [for (final _ in level.check.parts) true],
    );
  }
}

/// Every level before [number] learned, passed and too fresh for a re-check.
void _before(TrainerStore s, int number) {
  for (final l in programmeLevels.take(number - 1)) {
    for (final step in l.required) {
      _clean(s, step, ['2026-10-25', '2026-10-26']);
    }
    _pass(s, l);
  }
}

PackageLevel _level(int n) => programmeLevels[n - 1];

Finder _k(String key) => find.byKey(Key(key));

/// The texts under [key].
List<String> _texts(WidgetTester tester, String key) => [
  for (final t in tester.widgetList<Text>(
    find.descendant(of: _k(key), matching: find.byType(Text)),
  ))
    t.data ?? '',
];

Future<void> _show(WidgetTester tester, TrainerStore store) async {
  await tester.pumpWidget(app(store));
  await settle(tester);
  await tapKey(tester, 'tab_levels');
  await settle(tester);
}

/// Taps the header of a section, which may be taller than the screen once
/// it is open.
Future<void> _toggle(WidgetTester tester, String key) async {
  await tester.ensureVisible(_k(key));
  await settle(tester);
  await tester.tapAt(tester.getTopLeft(_k(key)) + const Offset(80, 30));
  await settle(tester);
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

/// The states the page has, by name.
final _states = <String, Future<TrainerStore> Function()>{
  'first-day': _open,
  'level-7': () async {
    final s = await _open();
    _before(s, 7);
    _clean(s, _level(7).required.first, ['2026-10-28']);
    return s;
  },
  'check-open': () async {
    final s = await _open();
    _before(s, 7);
    for (final step in _level(7).required.take(2)) {
      _clean(s, step, ['2026-10-27', '2026-10-28']);
    }
    return s;
  },
  // Level 7 was passed with one exercise still a day short: its second day
  // comes before Level 8's new work.
  'review-from-7': () async {
    final s = await _open();
    _before(s, 8);
    final p = packageOfLevel(_level(7));
    s.ledgerOf(p.id).practice[_level(7).required.last.id]!.removeLast();
    return s;
  },
  're-check': () async {
    final s = await _open();
    _before(s, 5);
    _pass(s, _level(5), day: '2026-10-20');
    return s;
  },
  'skipped': () async {
    final s = await _open();
    _pass(s, _level(3));
    return s;
  },
  'reviews-after': () async {
    final s = await _open();
    _before(s, programmeLevels.length + 1);
    return s;
  },
  // Both parts of the check missed: their exercises come back first.
  'check-failed': () async {
    final s = await _open();
    _before(s, 7);
    final level = _level(7), ledger = s.ledgerOf(packageOfLevel(_level(7)).id);
    for (final step in level.required) {
      _clean(s, step, ['2026-10-26', '2026-10-27']);
    }
    ledger.addCheck(
      level.check.id,
      attemptIds: [for (final p in level.check.parts) 'miss-${p.reviewStepId}'],
      day: '2026-10-28',
      partsPassed: [for (final _ in level.check.parts) false],
    );
    return s;
  },
  'finished': () async {
    final s = await _open();
    _before(s, programmeLevels.length + 1);
    for (var i = 0; i < spacedPerDayAfterProgramme; i++) {
      final c = s.packageCursor!;
      s.stepReviews.record(
        c.step!.id,
        entryDay: null,
        programmeDone: true,
        today: _today,
        clean: true,
      );
    }
    return s;
  },
  'left': () async {
    final s = await _open({'package': TrainerStore.noPackage});
    _before(s, 4);
    return s;
  },
  'left-new': () => _open({'package': TrainerStore.noPackage}),
};

void main() {
  for (final (size, scale, dark, lang) in const [
    (Size(402, 874), 1.0, false, 'tr'),
    (Size(402, 874), 1.0, true, 'en'),
    (Size(320, 640), 2.0, false, 'tr'),
    (Size(320, 568), 1.0, false, 'en'),
    (Size(320, 640), 1.3, false, 'tr'),
  ]) {
    final name = '${size.width.toInt()} ${scale}x $lang${dark ? ' dark' : ''}';
    testWidgets('every state fits: $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 54, bottom: 30);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(loadTourFonts);
      for (final MapEntry(key: state, value: make) in _states.entries) {
        final store = await make();
        store.language = lang;
        store.darkMode = dark;
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(key: boundary, child: app(store)),
        );
        await settle(tester);
        Future<void> shot(String what) async {
          expect(tester.takeException(), isNull, reason: '$state $what');
          if (_output.isEmpty) return;
          await tester.runAsync(() async {
            final render =
                boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await render.toImage(pixelRatio: 2);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            File(
              '$_output/${size.width.toInt()}-$scale-$lang-$state-$what.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        for (final tab in [
          'levels',
          if (state == 'level-7') ...['free', 'progress', 'today'],
        ]) {
          await tapKey(tester, 'tab_$tab');
          await settle(tester);
          await shot(tab);
        }
        // Every closed section opens without breaking the page.
        await tapKey(tester, 'tab_levels');
        for (final section in ['pkg_behind', 'pkg_level_8', 'pkg_now']) {
          if (_k(section).evaluate().isEmpty) continue;
          await _toggle(tester, section);
          await shot(section);
        }
        if (state == 'level-7') {
          await _toggle(tester, 'pkg_behind');
          await tapKey(tester, 'pkg_level_3');
          await shot('page');
          await tapKey(tester, 'pkg_ex_${_level(3).check.id}');
          await shot('page_check');
        }
        await _close(tester);
      }
    });
  }

  testWidgets('the current level is open, its next exercise ready; the rest '
      'is closed', (tester) async {
    await _show(tester, await _states['level-7']!());
    expect(_texts(tester, 'pkg_behind'), [
      'İlk 6 seviyeyi geçtin',
      '18 yıldızdan 6 tanesi',
    ]);
    expect(_texts(tester, 'pkg_hero'), contains('Derece 2, 4, 6'));
    expect(_k('pkg_continue'), findsOneWidget);
    // One of eight days: half of the first exercise.
    expect(tester.widget<LevelDaysBar>(_k('pkg_level_bar')).days, [1, 0, 0, 0]);
    final check = _level(7).check.id;
    expect(_texts(tester, 'pkg_ex_$check'), ['Kontrol', '2 çalışma bitince']);
    expect(_texts(tester, 'pkg_level_8'), [
      '8',
      'Yeden ses ve oktav',
      'Seviye 7 kontrolüyle açılır',
    ]);
    await _close(tester);
  });

  testWidgets('one exercise and one section are open at a time', (
    tester,
  ) async {
    await _show(tester, await _states['level-7']!());
    final second = _level(7).required[1];
    await tapKey(tester, 'pkg_ex_${second.id}');
    expect(_k('pkg_begin'), findsOneWidget);
    expect(_k('pkg_continue'), findsNothing);
    // The one that was open is a row again and opens back.
    await tapKey(tester, 'pkg_ex_${_level(7).required.first.id}');
    expect(_k('pkg_continue'), findsOneWidget);
    expect(_k('pkg_begin'), findsNothing);

    await _toggle(tester, 'pkg_behind');
    expect(_k('pkg_level_1'), findsOneWidget);
    expect(_k('pkg_continue'), findsNothing);
    await _toggle(tester, 'pkg_behind');
    expect(_k('pkg_level_1'), findsNothing);
    await _toggle(tester, 'pkg_now');
    expect(_k('pkg_continue'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a second day owed to an earlier level stands above the '
      'current one, and opens no check', (tester) async {
    final store = await _states['review-from-7']!();
    final cursor = store.packageCursor!;
    expect((cursor.level.number, cursor.step), (7, _level(7).required.last));
    await _show(tester, store);
    expect(_texts(tester, 'pkg_hero').first, 'Önce bir tekrar, seviye 7');
    expect(
      tester.getTopLeft(_k('pkg_hero')).dy,
      lessThan(tester.getTopLeft(_k('pkg_now')).dy),
    );
    // Level 8 is the one being worked on, with none of its days filled.
    expect(_texts(tester, 'pkg_now'), contains('Yeden ses ve oktav'));
    expect(tester.widget<LevelDaysBar>(_k('pkg_level_bar')).days, [0, 0, 0]);
    expect(_texts(tester, 'pkg_ex_${_level(8).check.id}'), [
      'Kontrol',
      '2 çalışma bitince',
    ]);
    // Nothing of Level 8 opens by itself: the day's own card is above.
    expect(find.text('Başla'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a re-check keeps the level the learner is on open', (
    tester,
  ) async {
    final store = await _states['re-check']!();
    expect(store.packageCursor!.consolidation, isTrue);
    await _show(tester, store);
    expect(_texts(tester, 'pkg_hero').first, 'Önce bir tekrar, seviye 5');
    expect(_texts(tester, 'pkg_now'), contains(_level(6).title));
    expect(
      _texts(tester, 'pkg_ex_${_level(6).check.id}'),
      contains('2 çalışma bitince'),
    );
    await _close(tester);
  });

  testWidgets('after a failed check the missed exercise leads, and says why', (
    tester,
  ) async {
    final store = await _states['check-failed']!();
    final review = store.packageCursor!.review!;
    await _show(tester, store);
    expect(
      _texts(tester, 'pkg_ex_${review.id}'),
      contains('Seviye kontrolünde bu bölüm eksik kaldı.'),
    );
    expect(_k('pkg_continue'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('the programme finished and today reviewed: no level is open', (
    tester,
  ) async {
    final store = await _states['finished']!();
    expect(store.packageCursor!.finished, isTrue);
    await _show(tester, store);
    expect(_k('pkg_daily_challenge'), findsOneWidget);
    expect(_k('pkg_now'), findsNothing);
    expect(find.text('Başla'), findsNothing);
    await _close(tester);
  });

  test(
    'a passed check taken again takes nothing back and opens nothing',
    () async {
      final store = await _states['re-check']!();
      final level = _level(5),
          ledger = store.ledgerOf(packageOfLevel(level).id);
      final stars = levelStars(level, ledger, store.stepReviews);
      final due = store.packageCursor!.step!.id;
      for (final (id, clean) in const [
        ('again-bad', false),
        ('again-ok', true),
      ]) {
        expect(
          ledger.addCheck(
            level.check.id,
            attemptIds: [
              for (var i = 0; i < level.check.parts.length; i++) '$id-$i',
            ],
            day: _today,
            partsPassed: [for (final _ in level.check.parts) clean],
          ),
          isTrue,
        );
        expect(ledger.checkPassed(level.check.id), isTrue, reason: id);
        expect(ledger.passedOn(level.check.id), '2026-10-20', reason: id);
        expect(levelStars(level, ledger, store.stepReviews), stars, reason: id);
        expect(store.packageCursor!.step!.id, due, reason: id);
        expect(programmeCursor(store.ledgerOf).level.number, 6, reason: id);
      }
      expect(
        afterCheckLine(level, _level(6), again: false),
        startsWith('Seviye 6 açıldı'),
      );
      expect(
        afterCheckLine(level, _level(6), again: true),
        startsWith('Sıradaki: Seviye 6'),
      );
    },
  );

  testWidgets('an empty Progress page leads to Today', (tester) async {
    final store = await _open({'dailyMinutes': 3});
    await tester.pumpWidget(app(store));
    await settle(tester);
    await tapKey(tester, 'tab_progress');
    await tapKey(tester, 'stats_empty_start');
    expect(_k('today_begin').hitTestable(), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a level skipped over is never called passed', (tester) async {
    await _show(tester, await _states['skipped']!());
    expect(_texts(tester, 'pkg_behind'), [
      'Önceki 3 seviye',
      '1 tanesini geçtin, 9 yıldızdan 1 tanesi',
    ]);
    await _toggle(tester, 'pkg_behind');
    expect(_k('pkg_stars_1'), findsNothing);
    expect(_k('pkg_stars_3'), findsOneWidget);
    expect(_texts(tester, 'pkg_level_1'), ['1. ${_level(1).title}', 'açık']);
    await _close(tester);
  });

  testWidgets('an earlier level opens on its own page and can be repeated', (
    tester,
  ) async {
    await _show(tester, await _states['level-7']!());
    await _toggle(tester, 'pkg_behind');
    await tapKey(tester, 'pkg_level_3');
    expect(find.byType(LevelPage), findsOneWidget);
    // Nothing there is today's, so nothing opens by itself.
    expect(find.text('Başla'), findsNothing);
    final step = _level(3).required.first;
    expect(_texts(tester, 'pkg_ex_${step.id}').last, 'bitti');
    expect(_texts(tester, 'pkg_ex_${_level(3).check.id}').last, 'geçildi');
    await tapKey(tester, 'pkg_ex_${step.id}');
    expect(
      find.text('Bu çalışmayı bitirdin. İstersen yeniden yapabilirsin.'),
      findsOneWidget,
    );
    expect(_k('pkg_begin'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a level passed while the tab waits opens the next one', (
    tester,
  ) async {
    final store = await _states['check-open']!();
    await _show(tester, store);
    expect(_texts(tester, 'pkg_ex_${_level(7).check.id}').last, 'açık');
    // The learner had closed the level by hand.
    await _toggle(tester, 'pkg_now');
    expect(_k('pkg_level_bar'), findsNothing);
    await tapKey(tester, 'tab_today');
    for (final step in _level(7).required) {
      _clean(store, step, ['2026-10-27', '2026-10-28']);
    }
    _pass(store, _level(7), day: _today);
    store.deferStep('breath'); // any change: the page listens to the store
    await settle(tester);
    await tapKey(tester, 'tab_levels');
    expect(_texts(tester, 'pkg_behind').first, 'İlk 7 seviyeyi geçtin');
    expect(_texts(tester, 'pkg_now'), contains(_level(8).title));
    expect(_k('pkg_level_bar'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('without the programme: a way in, and no level called current', (
    tester,
  ) async {
    final store = await _states['left']!();
    await _show(tester, store);
    expect(
      find.text('Seviye 4 seni bekliyor. İlerlemen duruyor.'),
      findsOneWidget,
    );
    expect(_k('pkg_now'), findsNothing);
    expect(_k('pkg_leave'), findsNothing);
    expect(_texts(tester, 'pkg_behind').first, 'İlk 3 seviyeyi geçtin');
    await tapKey(tester, 'pkg_start');
    await tapKey(tester, 'pkg_start_confirm');
    expect(_texts(tester, 'pkg_now'), contains(_level(4).title));

    // And out again, with one question first.
    await tapKey(tester, 'pkg_leave');
    await tapKey(tester, 'pkg_leave_confirm');
    expect(store.activePackage, isNull);
    expect(_k('pkg_start_card'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('sections and rows say what they are and what they do', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _show(tester, await _states['level-7']!());
    // The title and the profile are two things, not one button.
    for (final label in ['Seviyeler', 'Profil ve ayarlar']) {
      expect(find.semantics.byLabel(label), findsWidgets, reason: label);
    }
    // The bar's words belong to the bar, not to the whole page.
    expect(
      tester.getSemantics(_k('pkg_level_bar')).rect.height,
      lessThanOrEqualTo(48),
    );
    final now = tester.getSemantics(
      find.bySemanticsLabel(RegExp('^Seviye 7, şu an: Dizinin basamakları')),
    );
    expect(now.flagsCollection.isButton, isTrue);
    expect(now.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    // The bar's fraction and the row's are words, not "0/2".
    expect(
      find.bySemanticsLabel(RegExp(r'2 günden 0 tamam$')),
      findsNWidgets(3),
    );
    final check = tester.getSemantics(
      find.bySemanticsLabel('Kontrol. kilitli, 2 çalışma bitince açılır'),
    );
    expect(check.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
    await _close(tester);
  });

  testWidgets('four tabs, one place for the title and the profile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 54, bottom: 30);
    addTearDown(tester.view.reset);
    final store = await _open();
    await tester.pumpWidget(app(store));
    await settle(tester);
    Offset? title, profile;
    for (final (tab, name) in const [
      ('today', 'Bugün'),
      ('levels', 'Seviyeler'),
      ('free', 'Serbest çalışma'),
      ('progress', 'Gelişim'),
    ]) {
      await tapKey(tester, 'tab_$tab');
      await settle(tester);
      final head = find
          .descendant(of: find.byType(TabHeader), matching: find.text(name))
          .hitTestable();
      final at = tester.getTopLeft(head);
      final me = tester.getTopLeft(_k('open_settings').hitTestable());
      expect(at, title ??= at, reason: tab);
      expect(me, profile ??= me, reason: tab);
    }
    await tapKey(tester, 'tab_free');
    expect(find.byType(KoroHub), findsOneWidget);
    // Nothing scrolls under the clock.
    for (final tab in ['today', 'levels', 'free', 'progress']) {
      await tapKey(tester, 'tab_$tab');
      final list = tester.getRect(find.byType(ListView).hitTestable().first);
      expect(list.top, 54, reason: tab);
    }
    await _close(tester);
  });
}
