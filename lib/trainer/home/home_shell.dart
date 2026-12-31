import 'daily_goal.dart';

import 'package:flutter/material.dart';

import '../../app/theme/resonia_theme.dart';
import '../../choir/app/choir_mode.dart';
import '../../choir/app/choir_refresh.dart';
import '../../choir/app/choir_scope.dart';
import '../../choir/domain/choir.dart';
import '../../choir/app/choir_tab.dart';
import '../../choir/app/choir_top_bar.dart';
import '../app/scope.dart';
import '../domain/curriculum.dart';
import '../domain/learning_package.dart';
import '../domain/step_review.dart';
import '../domain/placement.dart';
import '../domain/trainers.dart';
import '../domain/music.dart';
import '../exam/exam_card.dart';
import '../exam/exam_plan_view.dart';
import '../koro/clap_rhythm.dart';
import '../koro/koro_hub.dart';
import '../koro/melody_echo.dart';
import '../koro/range_test.dart';
import '../koro/voice_count.dart';
import '../learn/review_cards.dart';
import '../prepare/breath_screen.dart';
import '../prepare/warm_up_screen.dart';
import '../learn/lesson_flow.dart';
import '../learn/package_flow.dart';
import '../learn/placement_flow.dart';
import '../practice/practice_setup.dart';
import '../settings/settings_tab.dart';
import '../state/trainer_store.dart';
import '../stats/stats_tab.dart';
import '../ranking/daily_challenge_view.dart';
import '../stats/streak_screen.dart';
import '../ui/guide_corner.dart';
import '../ui/kit.dart';
import '../ui/study_page_header.dart';
import 'choir_today.dart';
import 'daily_route.dart';
import 'mode_fade.dart';
import 'shell_nav_bar.dart';
import 'today_facts.dart';
import 'today_rows.dart';
import 'today_steps.dart';
import 'today_tile.dart';
import 'week_plan_screen.dart';
import '../../domain/lang.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  String _tab = 'tab_0';
  String _choirTab = 'choir_tab_home';

  /// The choir tabs opened since the choir came on screen; the others are
  /// built when first asked for, so opening the choir stays light.
  final _openedTabs = <String>{};

  /// Voice training has been on screen: from then on it stays built under
  /// the choir, with its tab and scroll position.
  var _voiceBuilt = false;

  TrainerStore? _store;
  ModalRoute<void>? _route;
  var _mode = 'voice';

  /// The last change of mode came from a page over the shell (Settings).
  var _covered = false;

  /// The choir module is part of this build (it always is in the app; some
  /// tests run the trainer alone).
  bool get _choirBuilt => ChoirScope.maybeOf(context) != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    final store = TrainerScope.of(context).store;
    if (identical(store, _store)) return;
    _store?.removeListener(_followMode);
    _store = store..addListener(_followMode);
    _mode = store.appMode;
  }

  @override
  void dispose() {
    _store?.removeListener(_followMode);
    super.dispose();
  }

  void _followMode() {
    if (_store!.appMode == _mode) return;
    _mode = _store!.appMode;
    _covered = !(_route?.isCurrent ?? true);
  }

  /// The other mode is about to show: the choir opens on its own page, and
  /// voice training is found on Today when the choir was opened from the
  /// Profile tab.
  void _modeShown(bool choir) {
    if (!choir) return;
    _choirTab = 'choir_tab_home';
    _openedTabs.clear();
    if (_tab == 'tab_3') _tab = 'tab_0';
  }

  void _pickChoir(TrainerStore store, String id) {
    if (!mounted) return;
    setState(() {
      store.choirModeId = id;
      _choirTab = 'choir_tab_home';
      _openedTabs.clear();
    });
    store.save();
  }

  /// What the guide bird should say right now, read from the learner's own
  /// record: cards due today, or a streak that today's practice would keep.
  /// One id per fact per day, so each is announced once.
  GuideNotice? _guideNotice(TrainerStore store) {
    final day = dayKey(store.now);
    final due = store.dueReview.length;
    if (due > 0 && !store.reviewedToday) {
      return GuideNotice(
        'review-$day',
        tr(
          'Tekrar zamanı: $due kart seni bekliyor.',
          due == 1
              ? 'Review time: 1 card is waiting for you.'
              : 'Review time: $due cards are waiting for you.',
        ),
      );
    }
    final streak = store.streak;
    // A quiet day is rest on purpose: no nudge (DESIGN-29).
    if (streak > 0 && !store.practicedToday && !store.quietToday) {
      return GuideNotice(
        'streak-$day',
        tr(
          '$streak günlük serin sürüyor. Bugün kısa bir çalışma onu korur.',
          streak == 1
              ? 'You have a 1-day streak. A short practice today keeps it.'
              : 'You have a $streak-day streak. A short practice today '
                    'keeps it.',
        ),
      );
    }
    return null;
  }

  /// The orb (DESIGN-47): today's next step, as the Today card's button
  /// opens it; with the day done, the exercise catalogue.
  void _practiseNow(TrainerStore store) {
    final steps = todaySteps(
      store,
      liveAudio: TrainerScope.of(context).liveAudio,
    );
    final current = nextRequiredStep(steps, [
      for (final s in steps) s.isDone(),
    ]);
    if (current < 0) {
      setState(() => _tab = 'tab_1');
      return;
    }
    final reason = steps[current].unavailable;
    if (reason != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(reason)));
      return;
    }
    beginTodayRoute(store, Navigator.of(context), from: current);
  }

  List<ShellTab> _voiceTabs() => [
    ShellTab(
      'tab_0',
      Ic.house,
      tr('Bugün', 'Today'),
      PlayTab(onSeeAll: () => setState(() => _tab = 'tab_1')),
    ),
    ShellTab(
      'tab_1',
      Ic.layoutGrid,
      tr('Egzersizler', 'Exercises'),
      KoroHub(asTab: true),
    ),
    ShellTab(
      'tab_2',
      Ic.chartNoAxesColumn,
      tr('Gelişim', 'Progress'),
      StatsTab(onStart: () => setState(() => _tab = 'tab_1')),
    ),
    // A tab like the others (usability review 2026-12-06): the bar stays
    // and there is no back arrow to a place the learner never left.
    ShellTab('tab_3', Ic.user, tr('Profil', 'Profile'), const SettingsTab()),
  ];

  VoidCallback _choirPicker(TrainerStore store, Choir choir) =>
      () => showChoirPicker(
        context,
        selected: choir.id,
        onPick: (id) => _pickChoir(store, id),
        onManage: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ChoirTab(
              asTab: false,
              onOpen: (id) {
                _pickChoir(store, id);
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
            ),
          ),
        ),
      );

  /// The choir's page: the way back on top of every tab, then the open tab.
  Widget _choirPage(
    TrainerStore store,
    Choir? choir,
    List<ShellTab> tabs,
    int selected,
  ) => ChoirAutoRefresh(
    choirId: choir?.id,
    tab: tabs.isEmpty ? '' : tabs[selected].key,
    child: Column(
      children: [
        ChoirTopBar(onBack: () => store.openMode('voice')),
        Expanded(
          // The Scaffold's own context: above it the bottom inset the bar
          // already covers would come back as an empty strip.
          child: Builder(
            builder: (context) => MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: tabs.isEmpty
                  // No choir on this device yet: the way in.
                  ? ChoirTab(onOpen: (id) => _pickChoir(store, id))
                  : IndexedStack(
                      index: selected,
                      children: [
                        for (final d in tabs)
                          KeyedSubtree(
                            key: ValueKey('page_${d.key}'),
                            child: _openedTabs.contains(d.key)
                                ? d.body
                                : const SizedBox.shrink(),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _voicePage(TrainerStore store, List<ShellTab> tabs, int selected) =>
      Stack(
        children: [
          IndexedStack(
            index: selected,
            children: [
              for (final d in tabs)
                KeyedSubtree(key: ValueKey('page_${d.key}'), child: d.body),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GuideCorner(notice: _guideNotice(store)),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final choirStore = ChoirScope.maybeOf(context)?.store;
    return ListenableBuilder(
      listenable: Listenable.merge([store, ?choirStore]),
      builder: (context, _) {
        final wanted = _choirBuilt && store.appMode == 'choir';
        return PopScope(
          // Android's back leaves the choir before it leaves the app.
          canPop: !wanted,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) store.openMode('voice');
          },
          child: ModeFade(
            choir: wanted,
            instant: _covered,
            onShown: _modeShown,
            builder: (context, choirShown, fade) =>
                _shell(context, store, choirShown, fade),
          ),
        );
      },
    );
  }

  Widget _shell(
    BuildContext context,
    TrainerStore store,
    bool choirShown,
    Animation<double> fade,
  ) {
    final choir = _choirBuilt
        ? choirModeChoir(context, store.choirModeId)
        : null;
    final voiceTabs = _voiceTabs();
    final choirTabItems = !choirShown || choir == null
        ? const <ShellTab>[]
        : choirTabs(context, choir, onPickChoir: _choirPicker(store, choir));
    int at(List<ShellTab> tabs, String key) {
      final i = tabs.indexWhere((d) => d.key == key);
      return i < 0 ? 0 : i;
    }

    final voiceAt = at(voiceTabs, _tab);
    final choirAt = at(choirTabItems, _choirTab);
    if (choirTabItems.isNotEmpty) _openedTabs.add(choirTabItems[choirAt].key);
    if (!choirShown) _voiceBuilt = true;
    final items = choirShown ? choirTabItems : voiceTabs;
    return Scaffold(
      backgroundColor: TC.canvas,
      body: Stack(
        children: [
          if (_voiceBuilt)
            Offstage(
              key: const ValueKey('mode_page_voice'),
              offstage: choirShown,
              child: TickerMode(
                enabled: !choirShown,
                child: ModePage(
                  opacity: fade,
                  fromBelow: false,
                  child: _voicePage(store, voiceTabs, voiceAt),
                ),
              ),
            ),
          if (choirShown)
            ModePage(
              key: const ValueKey('mode_page_choir'),
              opacity: fade,
              fromBelow: true,
              child: _choirPage(store, choir, choirTabItems, choirAt),
            ),
        ],
      ),
      bottomNavigationBar: items.length < 2
          ? null
          : ShellNavBar(
              items: items,
              index: choirShown ? choirAt : voiceAt,
              onTap: (i) => setState(() {
                if (choirShown) {
                  _choirTab = items[i].key;
                } else {
                  _tab = items[i].key;
                }
              }),
              onPlay: choirShown ? null : () => _practiseNow(store),
              fade: fade,
              keepBar: choir != null,
            ),
    );
  }
}

/// Which trainer today's session focuses on. With a goal: the first
/// unfinished path on the track of the goal whose day it is (PLACE-01,
/// GOAL-MULTI-01). Without one (older
/// saves): the last trainer used, else the onboarding focus, else the first
/// trainer with an unfinished path.
/// Finished lessons of a skill's path as a whole percentage ("%7"):
/// counted from completed lessons, never estimated (DESIGN-22).
String lessonShare(TrainerStore store, TrainerKind kind) {
  final total = trainerPaths[kind]!.lessonCount;
  return percent(total == 0 ? 0 : store.completedCount(kind) / total);
}

TrainerKind focusTrainer(TrainerStore store) {
  // Today's goal first; when its track is finished (or it has none), the
  // other chosen goals in the learner's order.
  final route = store.route;
  for (final goal in [?route.goal, ...route.goals]) {
    for (final k in goal.track) {
      if (store.nextNode(k) != null) return k;
    }
  }
  final focus = store.answers['focus'];
  final candidates = <TrainerKind>[
    if (store.lastTrainer != null)
      ...TrainerKind.values.where((k) => k.id == store.lastTrainer),
    if (focus is List)
      for (final f in focus.whereType<String>())
        ...TrainerKind.values.where((k) => k.id == f),
    ...TrainerKind.values,
  ];
  for (final k in candidates) {
    if (store.nextNode(k) != null) return k;
  }
  return TrainerKind.pitch;
}

/// Today's session: the focus trainer's next node (intro first if needed).
Future<void> startTodaySession(TrainerStore store, NavigatorState nav) async {
  // PKG-01: a package day opens the package's one next step, not a lesson
  // of the old track (e.g. right after placement).
  final cursor = store.packageCursor;
  if (store.packageInToday && cursor != null) {
    final step = cursor.step;
    await nav.push<Object?>(
      MaterialPageRoute(
        builder: (_) => step == null
            ? const PackageCompleteScreen()
            : packageStepPage(cursor.package, step),
      ),
    );
    return;
  }
  final kind = focusTrainer(store);
  var node = store.nextNode(kind);
  if (node == null) return;
  if (node.kind == NodeKind.intro) {
    final ok = await nav.push<bool>(
      MaterialPageRoute(builder: (_) => LessonFlow(node: node!)),
    );
    if (ok != true) return;
    node = store.nextNode(kind);
    if (node == null) return;
  }
  await nav.push<bool>(
    MaterialPageRoute(builder: (_) => LessonFlow(node: node!)),
  );
}

class PlayTab extends StatefulWidget {
  const PlayTab({super.key, this.onSeeAll});

  /// "Egzersiz seç": switches to the Exercises tab.
  final VoidCallback? onSeeAll;
  @override
  State<PlayTab> createState() => _PlayTabState();
}

/// Walks today's route step by step (breath → review → lesson → echo →
/// voice, as the route has them), from the first step not done today or
/// from the step the learner tapped ([from]). Each step page carries a strip
/// to skip to the next one. Voice and echo pages open on their own start
/// screen; nothing here opens the microphone.
Future<void> beginTodayRoute(
  TrainerStore store,
  NavigatorState nav, {
  int? from,
}) {
  final steps = todaySteps(
    store,
    liveAudio: TrainerScope.read(nav.context).liveAudio,
  );
  final start =
      from ?? nextRequiredStep(steps, [for (final s in steps) s.isDone()]);
  if (start < 0) return Future.value();
  return walkToday(nav, steps, from: start);
}

/// Today's steps, in walking order, with what the home card shows for each.
enum _VoiceStep { range, sing, listen }

/// The choir goal's weekly listening day (Monday): the voice step is
/// "Kaç ses duyuyorsun?" instead of the singing step (2026-12-09 plan §5).
bool choirListeningDay(TrainerStore store) =>
    store.route.goal == PracticeGoal.choir &&
    store.now.weekday == DateTime.monday;

/// The singing step of the learner's current programme level (the last
/// level once the programme is finished), or null when that level has none.
({LearningPackage package, PackageStep step, int level})? currentSingStep(
  TrainerStore store,
) {
  final cursor = programmeCursor(store.ledgerOf);
  final step = cursor.level.singStep;
  return step == null
      ? null
      : (package: cursor.package, step: step, level: cursor.level.number);
}

List<TodayStep> todaySteps(TrainerStore store, {required bool liveAudio}) {
  final route = store.route;
  final trainer = focusTrainer(store);
  final lesson = store.nextNode(trainer);
  final hasRange = store.koroRange != null;
  final sing = route.voiceStep && liveAudio ? currentSingStep(store) : null;
  final optionalSing = route.optionalSingStep && liveAudio && hasRange
      ? currentSingStep(store)
      : null;
  final voice = !hasRange
      ? _VoiceStep.range
      : sing == null || choirListeningDay(store)
      ? _VoiceStep.listen
      : _VoiceStep.sing;
  // The range test that ended today's voice step makes way for the singing
  // step at once; the done list still names what was done.
  final rangedToday = store.lastRangeDay == dayKey(store.now)
      ? tr('Ses aralığı testi', 'Vocal range test')
      : null;
  final due = store.dueReview;
  final weak = route.weakStep ? store.weakPracticeTrainer(trainer) : null;
  // Listening goals open with the lesson, the music itself; the breathing
  // guide follows (UX benchmark 2026-12-02: a beginner waiting two minutes
  // for the first sound is a drop-off risk). Voice goals keep breath first.
  final lessonFirst =
      route.lesson &&
      route.breath &&
      (route.goal == PracticeGoal.beginner ||
          route.goal == PracticeGoal.ear ||
          store.packageInToday);
  // Known only once the day's order is settled at the end; the step pages
  // read it when they open.
  late final List<TodayStep> ordered;
  final steps = [
    if (route.breath)
      TodayStep(
        id: 'breath',
        short: tr('Nefes', 'Breath'),
        title: tr('Nefes', 'Breath'),
        startWith: tr('Nefesle başla', 'Start with breath'),
        // The guide runs exactly this long: the one step with a known time.
        duration: Duration(seconds: route.breathSeconds),
        subtitle: tr(
          '${stepDurationLabel(Duration(seconds: route.breathSeconds))} · '
              'adım adım, mikrofonsuz',
          '${stepDurationLabel(Duration(seconds: route.breathSeconds))} · '
              'guided, no microphone',
        ),
        icon: Ic.lungs,
        tone: StageTone.direction,
        art: 'breath',
        tag: stepDurationLabel(Duration(seconds: route.breathSeconds)),
        note: tr('Mikrofonsuz', 'No microphone'),
        what: tr(
          'Ekrana uyarak nefes al, tut ve ver.',
          'Breathe in, hold and breathe out with the screen.',
        ),
        isDone: () => store.breathedToday,
        page: () {
          final walk = [
            for (final s in ordered)
              if (!s.manualOnly) s,
          ];
          final at = walk.indexWhere((s) => s.id == 'breath');
          final count = walk.length;
          return BreathScreen(
            totalSeconds: route.breathSeconds,
            lessonNext: walk
                .skip(at + 1)
                .any((s) => s.id == 'lesson' && !s.isDone()),
            stepLabel: tr('Adım ${at + 1} / $count', 'Step ${at + 1} / $count'),
          );
        },
      ),
    // The draft warm-up (user decision 2026-12-07): optional, never holds
    // the plan open, and says it awaits educator approval.
    if (route.warmUpStep)
      TodayStep(
        id: 'warmup',
        short: tr('Isınma', 'Warm-up'),
        startWith: tr('Isınmayla başla', 'Start with the warm-up'),
        title: tr('Ses ısınması', 'Vocal warm-up'),
        subtitle: tr(
          'İsteğe bağlı · taslak, eğitimci onayı bekliyor',
          'Optional · draft, awaiting educator approval',
        ),
        icon: Ic.music2,
        optional: true,
        tone: StageTone.voice,
        art: 'warmup',
        tag: tr('İsteğe bağlı', 'Optional'),
        note: tr(
          'Taslak, eğitimci onayı bekliyor',
          'Draft, awaiting educator approval',
        ),
        what: tr(
          'Kısa kalıpları dinle, piyanoyla birlikte söyle.',
          'Listen to short patterns and sing along with the piano.',
        ),
        isDone: () => store.warmedUpToday,
        page: () => WarmUpScreen(onFinished: store.markWarmUpDone),
      ),
    // Spaced review: shown while cards are due, ticked once done today.
    if (due.isNotEmpty || store.reviewedToday)
      TodayStep(
        id: 'review',
        short: tr('Tekrar', 'Review'),
        startWith: tr('Tekrar kartlarıyla başla', 'Start with review cards'),
        title: tr('Tekrar kartları', 'Review cards'),
        subtitle: due.isEmpty
            ? tr('Bugünlük tamam', 'Done for today')
            : tr(
                '${due.length} kart · ~${(due.length * 15 / 60).ceil()} dk · karışık',
                '${due.length} cards · ~${(due.length * 15 / 60).ceil()} min · mixed',
              ),
        icon: Ic.cards,
        tag: due.isEmpty
            ? null
            : tr(
                '${due.length} kart, ~${(due.length * 15 / 60).ceil()} dk',
                '${due.length} cards, ~${(due.length * 15 / 60).ceil()} min',
              ),
        what: tr(
          'Kartlardaki soruları yanıtla.',
          'Answer the questions on the cards.',
        ),
        why: due.isEmpty
            ? null
            : tr(
                'Bu kartların tekrar günü geldi.',
                'These cards are due for review.',
              ),
        isDone: () => store.reviewedToday || store.dueReview.isEmpty,
        page: () => const ReviewSession(),
      ),
    // PKG-01: on a beginner day the lesson is the package's one next step
    // (same id, one entry), read from the shared cursor.
    if (route.lesson && store.packageInToday)
      _packageStep(store)
    else if (route.lesson)
      TodayStep(
        id: 'lesson',
        short: tr('Ders', 'Lesson'),
        startWith: lesson == null
            ? tr('Serbest çalışmayla başla', 'Start with free practice')
            : tr('Dersle başla', 'Start with the lesson'),
        title: lesson == null
            ? tr('${trainer.title} tamam', '${trainer.title} done')
            : '${trainer.shortTitle}: ${lesson.title}',
        subtitle: lesson == null
            ? tr('Serbest çalışmayla devam et', 'Keep going with free practice')
            : lesson.kind == NodeKind.intro
            ? tr(
                'Kısa tanıtım, sonra ilk ders',
                'Short intro, then the first lesson',
              )
            : tr('Dinle, söyle, ayırt et', 'Listen, sing, tell apart'),
        icon: trainerIcon(trainer),
        art: 'lesson',
        tag: tr('Ders', 'Lesson'),
        // Once a lesson is done, [title] already names the next one.
        doneTitle: tr('Ders', 'Lesson'),
        isDone: () => store.sessionToday,
        page: () {
          final node = store.nextNode(trainer);
          if (node == null) return PracticeSetupScreen(trainer: trainer);
          return LessonFlow(node: node);
        },
        // The intro is read first; the first real lesson follows it.
        afterFirst: lesson?.kind == NodeKind.intro
            ? () {
                final node = store.nextNode(trainer);
                return node == null ? null : LessonFlow(node: node);
              }
            : null,
      ),
    if (optionalSing != null)
      TodayStep(
        id: 'sing',
        short: tr('Söyle', 'Sing'),
        startWith: tr('Söyle adımını aç', 'Open singing practice'),
        title: optionalSing.step.title,
        subtitle: tr(
          'İsteğe bağlı · Seviye ${optionalSing.level} · puansız, mikrofon gerekir',
          'Optional · Level ${optionalSing.level} · unscored, needs the microphone',
        ),
        icon: Ic.micVocal,
        optional: true,
        manualOnly: true,
        tone: StageTone.voice,
        art: 'voice',
        tag: tr('İsteğe bağlı', 'Optional'),
        note: _singNote,
        what: _singWhat,
        isDone: () => store.voicedToday,
        page: () => packageStepPage(optionalSing.package, optionalSing.step),
      ),
    // Deep session: practice on the weakest measured listening skill other
    // than today's lesson (F3). Left out without such evidence.
    if (weak != null)
      TodayStep(
        id: 'weak',
        short: tr('Zayıf beceri', 'Weak skill'),
        startWith: tr(
          'Zayıf beceri pratiğiyle başla',
          'Start with weak-skill practice',
        ),
        title: tr(
          'Zayıf beceri · ${weak.shortTitle}',
          'Weak skill · ${weak.shortTitle}',
        ),
        subtitle: store.answersToday(weak) >= weakStepAnswers
            ? tr('Bugün yapıldı', 'Done today')
            : tr(
                '$weakStepAnswers soru serbest pratik · ilk denemesi en düşük',
                '$weakStepAnswers questions of free practice · lowest first try',
              ),
        icon: trainerIcon(weak),
        tag: tr('Serbest pratik', 'Free practice'),
        what: tr(
          '$weakStepAnswers soru yanıtla.',
          'Answer $weakStepAnswers questions.',
        ),
        why: tr(
          'İlk denemede en çok zorlandığın beceri bu.',
          'This is the skill you miss most on the first try.',
        ),
        isDone: () => store.answersToday(weak) >= weakStepAnswers,
        page: () => PracticeSetupScreen(trainer: weak),
      ),
    // Exam route: one repetition exercise, alternating melody / clap.
    // "Done", not "measured": a draft lab exercise that feeds no XP,
    // streak or mastery.
    if (route.echoStep case final echo?)
      TodayStep(
        id: 'echo',
        short: tr('Yankı', 'Echo'),
        startWith: tr(
          'Tekrar alıştırmasıyla başla',
          'Start with repeat practice',
        ),
        title: switch (echo) {
          EchoStep.melody => tr(
            'Tekrar alıştırması · melodi yankısı',
            'Repeat practice · melody echo',
          ),
          EchoStep.clap => tr(
            'Tekrar alıştırması · alkışla ritim',
            'Repeat practice · clap the rhythm',
          ),
        },
        subtitle: store.echoedToday
            ? tr('Bugün yapıldı', 'Done today')
            : tr(
                'Taslak ölçüm · mikrofon isteğe bağlı',
                'Draft measurement · microphone optional',
              ),
        icon: echo == EchoStep.melody ? Ic.repeatOnce : Ic.hand,
        tone: echo == EchoStep.melody ? StageTone.voice : StageTone.rhythm,
        tag: tr('Taslak ölçüm', 'Draft measurement'),
        note: tr('Mikrofon isteğe bağlı', 'Microphone optional'),
        what: switch (echo) {
          EchoStep.melody => tr(
            'Kısa ezgiyi dinle, sonra aynısını söyle.',
            'Listen to a short melody, then sing it back.',
          ),
          EchoStep.clap => tr(
            'Ritmi dinle, sonra aynısını alkışla.',
            'Listen to the rhythm, then clap it back.',
          ),
        },
        isDone: () => store.echoedToday,
        // Melody echo needs the real microphone pipeline, as in the lab.
        unavailable: echo == EchoStep.melody && !liveAudio
            ? tr(
                'Bu çalışma yalnız cihazda açılır.',
                'This exercise opens on a device only.',
              )
            : null,
        page: () => echo == EchoStep.melody && !liveAudio
            ? null
            : switch (echo) {
                EchoStep.melody => MelodyEchoScreen(
                  onRoundFinished: () => store.markEchoDone(echo),
                ),
                EchoStep.clap => ClapRhythmScreen(
                  onRoundFinished: () => store.markEchoDone(echo),
                ),
              },
      ),
    if (route.voiceStep)
      // 2026-12-09 revision: once the range is measured the voice step is
      // the programme level's own singing step (unscored). Without live
      // audio, and on the choir goal's weekly listening day, it stays the
      // "Kaç ses duyuyorsun?" listening task, which needs no microphone.
      switch (voice) {
        _VoiceStep.range => TodayStep(
          id: 'voice',
          short: tr('Ses', 'Voice'),
          startWith: tr('Ses adımıyla başla', 'Start with the voice step'),
          title: tr('Ses aralığı testi', 'Vocal range test'),
          subtitle: tr(
            'Ses · isteğe bağlı mikrofon, taslak ölçüm',
            'Voice · optional microphone, draft measurement',
          ),
          icon: Ic.micVocal,
          tone: StageTone.voice,
          art: 'voice',
          tag: tr('Taslak ölçüm', 'Draft measurement'),
          note: tr('Mikrofon isteğe bağlı', 'Microphone optional'),
          what: tr(
            'En pes ve en tiz sesini bul.',
            'Find your lowest and highest notes.',
          ),
          isDone: () => store.voicedToday,
          page: () => const RangeTestScreen(),
        ),
        _VoiceStep.sing => TodayStep(
          id: 'voice',
          short: tr('Ses', 'Voice'),
          startWith: tr('Ses adımıyla başla', 'Start with the voice step'),
          title: sing!.step.title,
          subtitle: tr(
            'Ses · Seviye ${sing.level} · puansız, mikrofon gerekir',
            'Voice · Level ${sing.level} · unscored, needs the microphone',
          ),
          icon: Ic.micVocal,
          tone: StageTone.voice,
          art: 'voice',
          tag: tr('Seviye ${sing.level}', 'Level ${sing.level}'),
          note: _singNote,
          what: _singWhat,
          doneTitle: rangedToday,
          isDone: () => store.voicedToday,
          page: () => packageStepPage(sing.package, sing.step),
        ),
        _VoiceStep.listen => TodayStep(
          id: 'voice',
          short: tr('Ses', 'Voice'),
          startWith: tr('Ses adımıyla başla', 'Start with the voice step'),
          title: tr('Kaç ses duyuyorsun?', 'How many voices do you hear?'),
          subtitle: tr(
            'Ses · 2/3/4 sesli dokuyu ayırt et',
            'Voice · tell 2, 3 and 4-part textures apart',
          ),
          icon: Ic.layers3,
          tag: tr('Mikrofonsuz', 'No microphone'),
          what: tr(
            '2, 3 ve 4 sesli dokuyu ayırt et.',
            'Tell 2, 3 and 4-part textures apart.',
          ),
          doneTitle: rangedToday,
          isDone: () => store.voicedToday,
          page: () => const VoiceCountScreen(),
        ),
      },
  ];
  if (lessonFirst) {
    final i = steps.indexWhere((s) => s.id == 'lesson');
    if (i > 0) steps.insert(0, steps.removeAt(i));
  }
  return ordered = withDeferredLast(steps, store.deferredToday);
}

String get _singNote =>
    tr('Puansız, mikrofon gerekir', 'Unscored, needs the microphone');

String get _singWhat =>
    tr('Dinle, sonra aynısını sen söyle.', 'Listen, then sing the same back.');

/// "Yarın: İki sesin yönünü bul, ikinci kez": the lesson the programme opens
/// tomorrow, once today's is done. Null when tomorrow has no lesson on the
/// plan or nothing can be named; never a guess.
String? tomorrowLessonLine(TrainerStore store) {
  if (store.activePackage == null || !store.packageDoneToday) return null;
  if (!WeekPlanScreen.daysOf(store)[1].route.lesson) return null;
  final cursor = store.tomorrowCursor;
  final step = cursor?.step;
  if (cursor == null || step == null) return null;
  final name = exerciseName(step, store.ledgerOf(cursor.package.id));
  if (cursor.dueReview) {
    return tr('Yarın: $name, ikinci kez', 'Tomorrow: $name, a second time');
  }
  return tr('Yarın: $name', 'Tomorrow: $name');
}

/// Today's lesson step from the active package's cursor. Done once a
/// package attempt finished today; the strip's skip only leaves it for this
/// walk, so the step is still there on return.
TodayStep _packageStep(TrainerStore store) {
  final cursor = store.packageCursor!;
  final step = cursor.step;
  final level = tr(
    'Seviye ${cursor.level.number} · ${cursor.level.title}',
    'Level ${cursor.level.number} · ${cursor.level.title}',
  );
  final coming = comingLevelTitle;
  // Done today: the row says a round was done (not that it passed) and
  // names the step that opens tomorrow, never as if it had been done.
  final doneToday = store.packageDoneToday;
  final over = cursor.finished || cursor.programmeDone;
  final ledger = store.ledgerOf(cursor.package.id);
  final name = step == null ? null : exerciseName(step, ledger);
  final tone = step?.task == null ? StageTone.distance : taskTone(step!.task!);
  return TodayStep(
    id: 'lesson',
    tone: tone,
    art: tone == StageTone.direction ? 'lesson' : 'warmup',
    what: step == null
        ? tr('Önceki çalışmalara dön.', 'Go back to earlier exercises.')
        : step.subtitle,
    why: packageReason(store, cursor),
    tag: step == null
        ? null
        : tr('Seviye ${cursor.level.number}', 'Level ${cursor.level.number}'),
    levelDays: levelCleanDays(cursor, ledger),
    played: packagePlayedToday(store),
    short: tr('Ders', 'Lesson'),
    // Read from the cursor: the same row can be a new step, a spaced review,
    // a failed check's review or a level's consolidation re-check.
    startWith: step == null
        ? tr('Önceki çalışmalarla başla', 'Start with earlier steps')
        : step.isConsolidation
        ? tr('Pekiştirmeyle başla', 'Start with consolidation')
        : cursor.spaced != null
        ? tr('Aralıklı tekrarla başla', 'Start with spaced review')
        : cursor.review != null
        ? tr('Kontrol tekrarıyla başla', 'Start with the check review')
        : step.isCheck
        ? tr('Seviye kontrolüyle başla', 'Start with the level check')
        : tr('Sıradaki dersinle başla', 'Start with your next lesson'),
    title: doneToday
        ? (over
              ? tr('Bugünkü tekrar tamam', "Today's review is done")
              : tr('Bugünkü tur yapıldı', "Today's round is done"))
        : step == null
        ? coming
        : cursor.spaced != null
        ? tr('Tekrar: $name', 'Review: $name')
        : name!,
    subtitle: doneToday
        ? (step == null
              ? (over
                    ? tr(
                        '$coming · yarın yeni tekrarlar',
                        '$coming · new reviews tomorrow',
                      )
                    : coming)
              : level)
        : step == null
        ? tr('Önceki çalışmalara dön', 'Back to earlier steps')
        : cursor.spaced != null
        ? (cursor.programmeDone
              ? tr(
                  '$level · günün tekrarı '
                      '${store.stepReviews.doneOn(dayKey(store.now)) + 1}/'
                      '$spacedPerDayAfterProgramme',
                  "$level · today's review "
                      '${store.stepReviews.doneOn(dayKey(store.now)) + 1}/'
                      '$spacedPerDayAfterProgramme',
                )
              : tr(
                  '$level · aralıklı tekrar, sonra yeni adım',
                  '$level · spaced review, then a new step',
                ))
        : cursor.review != null
        ? tr('$level · tekrar', '$level · review')
        : cursor.checkWaiting
        ? tr(
            '$level · kontrol başka bir gün açılır',
            '$level · the check opens on another day',
          )
        : level,
    icon: step?.isCheck == true
        ? Ic.flag
        : step?.task == null
        ? Ic.notes
        : skillIcon(step!.task!.skill),
    isDone: () => store.packageDoneToday,
    page: () {
      // Read again: the walk may open it after another step changed it.
      final now = store.packageCursor;
      if (now == null) return null;
      final next = now.step;
      // A finished package opens its end, where the next one starts.
      return next == null
          ? const PackageCompleteScreen()
          : packageStepPage(now.package, next);
    },
  );
}

/// Placement test on the goal's first path (PLACE-01), then today's lesson
/// if the learner asks for it. A beginner level asks for the "some" start.
Future<void> beginPlacement(
  TrainerStore store,
  NavigatorState nav, {
  TrainerKind? trainer,
}) async {
  final kind =
      trainer ??
      PracticeGoalInfo.fromId(store.answers['goal'])?.lesson ??
      focusTrainer(store);
  final stated = ExperienceLevelInfo.fromId(store.answers['level']);
  final level = stated != null && stated.offersPlacement
      ? stated
      : ExperienceLevel.some;
  final go = await nav.push<bool>(
    MaterialPageRoute(
      builder: (_) => PlacementFlow(trainer: kind, level: level),
    ),
  );
  if (go == true) await startTodaySession(store, nav);
}

class _PlayTabState extends State<PlayTab> {
  Future<void> _beginToday(int from) => beginTodayRoute(
    TrainerScope.of(context).store,
    Navigator.of(context),
    from: from,
  );

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    // BUGUN-SATIR-01: "Bugün" with the streak and profile buttons, then the
    // day's exercises as rows that open in place. The plan and its
    // preferences sit behind the "Yarın" row; XP lives on Progress.
    return DecoratedBox(
      decoration: BoxDecoration(gradient: softStageGradient()),
      child: ListView(
        // Without the mode bar (trainer-only builds) the page keeps clear
        // of the status bar itself.
        padding: EdgeInsets.fromLTRB(
          20,
          8 + MediaQuery.paddingOf(context).top,
          20,
          32,
        ),
        children: [
          _TodayBoard(
            store: store,
            onBegin: _beginToday,
            onFree: widget.onSeeAll,
          ),
        ],
      ),
    );
  }
}

/// What the plan page's button says for the open step.
String _todayAction(
  TrainerStore store,
  List<TodayStep> steps,
  List<bool> done,
) {
  final route = store.route;
  final doneCount = done.where((d) => d).length;
  final current = nextRequiredStep(steps, done);
  if (current < 0) return tr('Bugünlük plan tamam', 'Today\'s plan is done');
  if (!route.lesson && doneCount == 0) {
    return tr('Hazırlığa başla', 'Start preparing');
  }
  if (steps[current].id == 'lesson' && store.packageInToday) {
    return tr('Başla', 'Start');
  }
  if (steps[current].id == 'lesson') {
    return store.nextNode(focusTrainer(store)) == null
        ? tr('Pratik yap', 'Practise')
        : tr('Derse başla', 'Start the lesson');
  }
  if (doneCount == 0) return tr('Çalışmaya başla', 'Start practising');
  return tr(
    'Devam et · ${steps[current].short}',
    'Continue · ${steps[current].short}',
  );
}

/// The plan page's heading, with an optional exercise named apart: "Bugün 3
/// çalışma · 1 isteğe bağlı". The same word as Today's own line.
String todayStepsHeading(List<TodayStep> steps) {
  final optional = steps.where((s) => s.optional).length;
  final required = steps.length - optional;
  final noun = required == 1 ? 'exercise' : 'exercises';
  if (optional == 0) {
    return tr('Bugün $required çalışma', '$required $noun today');
  }
  return tr(
    'Bugün $required çalışma · $optional isteğe bağlı',
    '$required $noun today · $optional optional',
  );
}

/// The plan's size under "Bugün": the required exercises (an optional one
/// named apart) and the session the route was sized for (the learner's pick
/// today, else the daily setting). It is the plan's budget, never the next
/// step's time.
String todaySummaryLine(List<TodayStep> steps, int minutes) {
  final optional = steps.where((s) => s.optional).length;
  final required = steps.length - optional;
  final noun = required == 1 ? 'exercise' : 'exercises';
  final count = optional == 0
      ? tr('$required çalışma', '$required $noun')
      : tr(
          '$required çalışma + $optional isteğe bağlı',
          '$required $noun + $optional optional',
        );
  return tr('$count, yaklaşık $minutes dk', '$count, about $minutes min');
}

/// "3 çalışmadan 1 tanesi yapıldı" once something is done; null before, when
/// the plan's size says more. "Yapıldı", not "bitti": an exercise finishes
/// under the two-day rule only. Optional ones are not counted.
String? todayProgressLine(List<TodayStep> steps, List<bool> done) {
  var count = 0, ticked = 0;
  for (var i = 0; i < steps.length; i++) {
    if (steps[i].optional) continue;
    count++;
    if (done[i]) ticked++;
  }
  if (ticked == 0) return null;
  if (ticked == count) return tr('Bugünlük tamam', 'Done for today');
  return tr(
    '$count çalışmadan $ticked tanesi yapıldı',
    '$ticked of $count exercises done',
  );
}

/// BUGUN-SATIR-01 Today body (design canvas "Açılan satırlar", chosen by the
/// user on 2027-01-01): a short header (streak, profile), the way into the
/// mock exam, the day's exercises as rows that open in place, then the
/// optional things in one row of small tiles.
class _TodayBoard extends StatelessWidget {
  const _TodayBoard({
    required this.store,
    required this.onBegin,
    required this.onFree,
  });
  final TrainerStore store;
  final void Function(int from) onBegin;

  /// "Serbest çalış" on a finished day: the Exercises tab.
  final VoidCallback? onFree;

  @override
  Widget build(BuildContext context) {
    final route = store.route;
    final hasRange = store.koroRange != null;
    final steps = todaySteps(
      store,
      liveAudio: TrainerScope.of(context).liveAudio,
    );
    final done = [for (final s in steps) s.isDone()];
    final current = nextRequiredStep(steps, done);
    void open(int i) {
      final reason = steps[i].unavailable;
      if (reason != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(reason)));
        return;
      }
      onBegin(i);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TodayHeader(
          store: store,
          summary:
              todayProgressLine(steps, done) ??
              todaySummaryLine(steps, store.sessionMinutes),
        ),
        // The user's decision of 2026-12-30: the mock exam stands first, for
        // everyone, before the day's own steps.
        const SizedBox(height: 16),
        const ExamTodayButton(),
        const SizedBox(height: 16),
        TodayRows(
          steps: steps,
          done: done,
          tomorrow: tomorrowLessonLine(store),
          onStart: open,
          onDefer: store.deferStep,
          onPlan: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  _TodayDetails(tab: tomorrowLessonLine(store) == null ? 0 : 1),
            ),
          ),
          onFree: onFree,
        ),
        // The choir stands after the day's own steps, never before them.
        const ChoirToday(),
        const SizedBox(height: 18),
        TodayTileRow(
          tiles: [
            // Something new every day, the programme finished or not.
            const DailyChallengeTile(),
            // The route already offers the test when it has a voice step.
            if (store.part == null && !(route.voiceStep && !hasRange))
              // Measured, not asked (ADR-040).
              TodayTile(
                tapKey: const Key('part_chip'),
                icon: Ic.audioLines,
                label: tr('Ses aralığı', 'Vocal range'),
                detail: tr('Ölç', 'Measure'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const RangeTestScreen(),
                  ),
                ),
              ),
          ],
        ),
        // Only once there is a date or an area: the week's focus (P5).
        const ExamFocusCard(),
        if (store.rangeRetestDue) ...[
          const SizedBox(height: 14),
          _RetestCard(days: store.daysSinceRangeTest!),
        ],
        // Asked after the day's work, never in the middle of it.
        if (current < 0 && reminderNudgeDue(store)) const _ReminderNudge(),
      ],
    );
  }
}

/// "Bugün", the plan's size and the two header buttons. On a narrow
/// screen or with large text the buttons take their own row, so the title
/// never breaks words.
class _TodayHeader extends StatelessWidget {
  const _TodayHeader({required this.store, required this.summary});
  final TrainerStore store;
  final String summary;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            tr('Bugün', 'Today'),
            key: const Key('today_greeting'),
            style: TT.h1.copyWith(fontSize: 34, height: 1.1, letterSpacing: -1),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          summary,
          key: const Key('today_plan_total'),
          style: TT.body.copyWith(color: TC.heroMuted),
        ),
      ],
    );
    final buttons = [
      _StreakPill(store: store),
      const SizedBox(width: 6),
      const ProfileButton(),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        if (box.maxWidth >= 340 && scale <= 1.3) {
          return Row(
            children: [
              Expanded(child: text),
              const SizedBox(width: 8),
              ...buttons,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [const Spacer(), ...buttons]),
            const SizedBox(height: 8),
            text,
          ],
        );
      },
    );
  }
}

/// The streak as a flame and its day count; opens the streak calendar.
class _StreakPill extends StatelessWidget {
  const _StreakPill({required this.store});
  final TrainerStore store;

  @override
  Widget build(BuildContext context) {
    final days = store.streak;
    void open() => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const StreakScreen()));
    return Semantics(
      button: true,
      label: days > 0
          ? tr('Seri: $days gün', 'Streak: $days days')
          : tr('Seri: bugün başlat', 'Streak: start today'),
      excludeSemantics: true,
      onTap: open,
      child: Material(
        color: TC.streak,
        shape: const StadiumBorder(),
        child: InkWell(
          key: const Key('today_streak'),
          customBorder: const StadiumBorder(),
          onTap: () {
            tapHaptic(context);
            open();
          },
          child: Container(
            height: 48,
            constraints: const BoxConstraints(minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Ic.flame, size: 19, color: TC.onStreak),
                const SizedBox(width: 4),
                Text(
                  '$days',
                  style: TT.title.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: TC.onStreak,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ENVATO-ADAPT-02: the plan page as a quiet, card-less sheet after the
/// "Routine Tracker" reference: one soft circle, a large two-line title,
/// text tabs, a thin timeline of today's steps, one action and the routine
/// as a plain settings-like list.
class _TodayDetails extends StatefulWidget {
  const _TodayDetails({this.tab = 0});

  /// The tab it opens on: today, tomorrow or the week.
  final int tab;

  @override
  State<_TodayDetails> createState() => _TodayDetailsState();
}

class _TodayDetailsState extends State<_TodayDetails> {
  late int _tab = widget.tab;

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final scope = TrainerScope.of(context);
        final today = todaySteps(store, liveAudio: scope.liveAudio);
        final tomorrow = WeekPlanScreen.daysOf(store)[1];
        final tomorrowSteps = WeekPlanScreen.stepNames(
          tomorrow,
          lesson: WeekPlanScreen.programmeLesson(store, 1),
        );
        final title = switch (_tab) {
          0 => tr('Bugünkü planın', 'Your plan for today'),
          1 => tr('Yarınki planın', 'Your plan for tomorrow'),
          _ => tr('Bu haftanın planı', 'This week’s plan'),
        };
        return Scaffold(
          backgroundColor: TC.canvas,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: BackButton(color: TC.ink),
                ),
                const SizedBox(height: 8),
                Text(_dateLine(store.now), style: TT.small),
                const SizedBox(height: 4),
                // One line: large text shrinks to the width instead of
                // breaking a word.
                Semantics(
                  header: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      title,
                      key: const Key('plan_title'),
                      style: TT.h1.copyWith(
                        fontSize: 34,
                        height: 1.1,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                _PlanTabBar(
                  labels: [
                    tr('Bugün · ${today.length}', 'Today · ${today.length}'),
                    tr(
                      'Yarın · ${tomorrowSteps.length}',
                      'Tomorrow · ${tomorrowSteps.length}',
                    ),
                    tr('Bu hafta', 'This week'),
                  ],
                  selected: _tab,
                  onSelect: (i) => setState(() => _tab = i),
                ),
                const SizedBox(height: 18),
                switch (_tab) {
                  0 => _PlanToday(
                    store: store,
                    tomorrowSteps: tomorrowSteps.length,
                    onBegin: (from) => beginTodayRoute(
                      store,
                      Navigator.of(context),
                      from: from,
                    ),
                  ),
                  1 => _PlanTomorrow(
                    weekday: WeekPlanScreen.weekday(tomorrow.date),
                    goal: tomorrow.goal?.title,
                    steps: tomorrowSteps,
                  ),
                  _ => const KeyedSubtree(
                    key: Key('plan_week'),
                    child: WeekPlanList(),
                  ),
                },
                const SizedBox(height: 28),
                _RoutineList(store: store),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Three text tabs with a short underline under the selected one.
class _PlanTabBar extends StatelessWidget {
  const _PlanTabBar({
    required this.labels,
    required this.selected,
    required this.onSelect,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
    key: const Key('plan_tabs'),
    spacing: 18,
    runSpacing: 6,
    children: [
      for (var i = 0; i < labels.length; i++)
        Semantics(
          button: true,
          selected: i == selected,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              tapHaptic(context);
              onSelect(i);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: i == selected
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: i == selected ? TC.ink : TC.muted,
                    ),
                  ),
                  const SizedBox(height: 5),
                  AnimatedContainer(
                    duration: ResoniaMotion.quick,
                    width: i == selected ? 22 : 0,
                    height: 3,
                    decoration: BoxDecoration(
                      color: TC.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

/// Today: session length, the steps on a thin timeline (keys stay
/// `route_<id>`), tomorrow as a faded last row, one action.
class _PlanToday extends StatelessWidget {
  const _PlanToday({
    required this.store,
    required this.onBegin,
    required this.tomorrowSteps,
  });
  final TrainerStore store;
  final void Function(int from) onBegin;
  final int tomorrowSteps;

  @override
  Widget build(BuildContext context) {
    final steps = todaySteps(
      store,
      liveAudio: TrainerScope.of(context).liveAudio,
    );
    final done = [for (final s in steps) s.isDone()];
    final current = nextRequiredStep(steps, done);
    void open(int i) {
      final reason = steps[i].unavailable;
      if (reason != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(reason)));
        return;
      }
      onBegin(i);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SessionPicker(store: store),
        const SizedBox(height: 22),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(child: Text(todayStepsHeading(steps), style: TT.section)),
            Text(
              tr('~${store.sessionMinutes} dk', '~${store.sessionMinutes} min'),
              style: TT.small,
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < steps.length; i++)
          _TimelineRow(
            step: steps[i],
            number: i + 1,
            done: done[i],
            current: i == current,
            last: i == steps.length - 1 && tomorrowSteps == 0,
            onTap: done[i] ? null : () => open(i),
          ),
        if (tomorrowSteps > 0) _TimelineRow.tomorrow(count: tomorrowSteps),
        const SizedBox(height: 16),
        BigButton(
          key: const Key('today_begin'),
          label: _todayAction(store, steps, done),
          icon: Ic.play,
          onPressed: current < 0 ? null : () => open(current),
        ),
      ],
    );
  }
}

/// One row of the timeline: a dot on a thin rail, then the step. The open
/// step sits in a soft card with a "Şimdi" pill; the others are plain text.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.step,
    required this.number,
    required this.done,
    required this.current,
    required this.last,
    required this.onTap,
  }) : tomorrowCount = null;

  const _TimelineRow.tomorrow({required int count})
    : step = null,
      number = 0,
      done = false,
      current = false,
      last = true,
      onTap = null,
      tomorrowCount = count;

  final TodayStep? step;
  final int number;
  final bool done;
  final bool current;
  final bool last;
  final VoidCallback? onTap;
  final int? tomorrowCount;

  @override
  Widget build(BuildContext context) {
    final ghost = step == null;
    final title = ghost ? tr('Yarın', 'Tomorrow') : step!.title;
    final note = ghost
        ? tr(
            '$tomorrowCount çalışma · taslak plan',
            '$tomorrowCount exercises · draft plan',
          )
        : step!.subtitle;
    final dot = Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? TC.primary : TC.canvas,
        border: Border.all(
          color: done || current ? TC.primary : TC.pillLine,
          width: 2,
        ),
      ),
      child: done
          ? Icon(Ic.check, size: 13, color: TC.contrastOn(TC.primary))
          : current
          ? Center(
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: TC.primary,
                  shape: BoxShape.circle,
                ),
              ),
            )
          : null,
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: done ? TC.heroMuted : TC.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  height: 1.25,
                  decoration: done ? TextDecoration.lineThrough : null,
                  decorationColor: TC.heroMuted,
                ),
              ),
            ),
            if (current) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: ShapeDecoration(
                  color: TC.primary,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  tr('Şimdi', 'Now'),
                  style: TextStyle(
                    color: TC.contrastOn(TC.primary),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 3),
        Text(
          note,
          style: TextStyle(
            color: done ? TC.teal : TC.heroMuted,
            fontSize: 12.5,
            fontWeight: done ? FontWeight.w700 : FontWeight.w500,
            height: 1.3,
          ),
        ),
      ],
    );
    return Semantics(
      button: onTap != null,
      selected: current,
      label: '$title. $note',
      excludeSemantics: true,
      // A screen reader activates the node itself: excludeSemantics drops
      // the inner tap (dogfood 2026-12-07).
      onTap: onTap,
      child: Opacity(
        opacity: ghost ? 0.5 : 1,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 22,
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: current ? 14 : 2),
                      child: dot,
                    ),
                    if (!last)
                      Expanded(
                        child: Container(
                          width: 2,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          color: TC.line,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Material(
                    color: current ? TC.primarySoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      key: ghost
                          ? const Key('plan_road_tomorrow')
                          : Key('route_${step!.id}'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: onTap == null
                          ? null
                          : () {
                              tapHaptic(context);
                              onTap!();
                            },
                      child: Padding(
                        padding: current
                            ? const EdgeInsets.fromLTRB(14, 12, 12, 12)
                            : const EdgeInsets.fromLTRB(2, 0, 4, 0),
                        child: text,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tomorrow: the weekday, the goal of the day and its draft steps.
class _PlanTomorrow extends StatelessWidget {
  const _PlanTomorrow({
    required this.weekday,
    required this.goal,
    required this.steps,
  });
  final String weekday;
  final String? goal;
  final List<String> steps;

  @override
  Widget build(BuildContext context) => Padding(
    key: const Key('plan_tomorrow'),
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('Yarın · $weekday', 'Tomorrow · $weekday'), style: TT.crumb),
        if (goal != null) ...[
          const SizedBox(height: 6),
          Text(goal!, style: TT.h3),
        ],
        const SizedBox(height: 10),
        for (final name in steps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: TC.pillLine,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(name, style: TT.title)),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Text(
          tr(
            'Taslak plan: ders bitirdikçe değişir.',
            'Draft plan: it changes as you finish lessons.',
          ),
          style: TT.small,
        ),
      ],
    ),
  );
}

/// Days of this week (Monday on) with practice.
int _daysThisWeek(TrainerStore store) {
  final now = store.now;
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  var days = 0;
  for (var i = 0; i < now.weekday; i++) {
    if (store.activeOn(DateTime(monday.year, monday.month, monday.day + i))) {
      days++;
    }
  }
  return days;
}

/// "Çalışma düzenin" as a plain list: streak and this week (once there is
/// practice), the 7-day plan, then the daily goal.
class _RoutineList extends StatelessWidget {
  const _RoutineList({required this.store});
  final TrainerStore store;

  @override
  Widget build(BuildContext context) {
    final active = store.activeDayCount > 0;
    final week = _daysThisWeek(store);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(tr('Çalışma düzenin', 'Your routine'), style: TT.section),
        ),
        const SizedBox(height: 6),
        if (active) ...[
          _RoutineRow(
            key: const Key('streak_badge'),
            icon: Ic.flame,
            title: tr('Seri', 'Streak'),
            value: '${store.streak}',
            unit: tr('gün', store.streak == 1 ? 'day' : 'days'),
            semantics: tr(
              '${store.streak} günlük seri',
              '${store.streak}-day streak',
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const StreakScreen()),
            ),
          ),
          _RoutineRow(
            key: const Key('week_chip'),
            icon: Ic.calendarCheck,
            title: tr('Bu hafta', 'This week'),
            value: '$week',
            unit: tr('gün', week == 1 ? 'day' : 'days'),
            semantics: tr(
              'Bu hafta $week gün çalıştın',
              week == 1
                  ? 'You practised 1 day this week'
                  : 'You practised $week days this week',
            ),
          ),
        ],
        _RoutineRow(
          key: const Key('week_plan_link'),
          icon: Ic.calendarDays,
          title: tr('7 günlük plan', '7-day plan'),
          semantics: tr('7 günlük planı gör', 'See the 7-day plan'),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const WeekPlanScreen()),
          ),
        ),
        if (active) ...[
          const SizedBox(height: 16),
          DailyGoalCard(store: store),
        ],
      ],
    );
  }
}

/// One plain row of the routine list: icon, name, a value and a chevron
/// when it opens something.
class _RoutineRow extends StatelessWidget {
  const _RoutineRow({
    super.key,
    required this.icon,
    required this.title,
    required this.semantics,
    this.value,
    this.unit,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String semantics;
  final String? value;
  final String? unit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: semantics,
    excludeSemantics: true,
    // A screen reader activates the node itself: excludeSemantics drops
    // the inner tap (dogfood 2026-12-07).
    onTap: onTap,
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap == null
          ? null
          : () {
              tapHaptic(context);
              onTap!();
            },
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: TC.line)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: TC.ink),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: TT.title)),
            if (value != null) ...[
              Text(value!, style: TT.title.copyWith(color: TC.primary)),
              if (unit != null) ...[
                const SizedBox(width: 4),
                Text(unit!, style: TT.small),
              ],
            ],
            if (onTap != null) ...[
              const SizedBox(width: 6),
              Icon(Ic.chevronRight, size: 18, color: TC.muted),
            ],
          ],
        ),
      ),
    ),
  );
}

/// The daily reminder is offered once, after the learner's first real
/// session or breath guide (WIDE-01), never during onboarding. Saves from
/// before WIDE-01 have no pending flag and are not asked again.
bool reminderNudgeDue(TrainerStore store) =>
    store.answers['reminderAsked'] == false &&
    !store.notifications &&
    (store.activeDayCount > 0 || store.breathDay != null);

class _ReminderNudge extends StatefulWidget {
  const _ReminderNudge();
  @override
  State<_ReminderNudge> createState() => _ReminderNudgeState();
}

class _ReminderNudgeState extends State<_ReminderNudge> {
  bool _busy = false;

  void _close(TrainerStore store) => store
    ..answers['reminderAsked'] = true
    ..save();

  Future<void> _allow() async {
    final store = TrainerScope.of(context).store;
    setState(() => _busy = true);
    final error = await setReminder(context, true);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
    _close(store);
  }

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: AppCard(
        key: const Key('reminder_nudge'),
        hairline: false,
        radius: 20,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Ic.bellRing, color: TC.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr(
                      'Günlük hatırlatma ister misin?',
                      'Would you like a daily reminder?',
                    ),
                    style: TT.title,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              tr(
                'Günde tek bir bildirim. Ayarlar\'dan istediğin zaman '
                    'kapatabilirsin.',
                'One notification a day. You can turn it off in Settings '
                    'any time.',
              ),
              style: TT.small,
            ),
            const SizedBox(height: 12),
            // Secondary on purpose: the route above keeps the one primary
            // action on Today.
            SoftButton(
              key: const Key('reminder_allow'),
              label: tr('Hatırlat', 'Remind me'),
              onPressed: _busy ? null : _allow,
            ),
            TextLink(
              tr('Şimdilik hayır', 'Not now'),
              key: const Key('reminder_skip'),
              onTap: _busy ? () {} : () => _close(store),
            ),
          ],
        ),
      ),
    );
  }
}

/// "18 Kasım · Çarşamba": today's date over the greeting.
String _dateLine(DateTime d) {
  const trMonths = [
    'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', //
    'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
  ];
  const enMonths = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', //
    'August', 'September', 'October', 'November', 'December',
  ];
  const trDays = [
    'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', //
    'Pazar',
  ];
  const enDays = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
    'Sunday',
  ];
  return tr(
    '${d.day} ${trMonths[d.month - 1]} · ${trDays[d.weekday - 1]}',
    '${enDays[d.weekday - 1]} · ${enMonths[d.month - 1]} ${d.day}',
  );
}

/// Picker shared by home and settings. Changes playback only, never scores.
Future<void> showVoicePartSheet(BuildContext context) {
  final store = TrainerScope.of(context).store;
  return showTrainerSheet<void>(
    context,
    (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            'Sesin hangi aralığa yakın?',
            'Which range is your voice close to?',
          ),
          style: TT.h3,
        ),
        const SizedBox(height: 6),
        Text(
          tr(
            'Tenor ve bas seçilince dersler bir oktav pesten çalar. '
                'Emin değilsen Egzersizler sekmesindeki ses aralığı testi taslak bir öneri verir.',
            'With tenor or bass, lessons play an octave lower. '
                'If you are not sure, the range test in the Exercises tab gives a draft suggestion.',
          ),
          style: TT.small,
        ),
        const SizedBox(height: 14),
        for (final p in VoicePart.values)
          ChoiceTile(
            key: Key('part_${p.name}'),
            label: p.title,
            multi: false,
            selected: store.voicePart == p.name,
            onTap: () {
              store.voicePart = p.name;
              store.save();
              Navigator.pop(sheet);
            },
          ),
        TextLink(
          tr(
            'Seçme, varsayılan aralıkta çal',
            'Skip, play in the default range',
          ),
          onTap: () {
            store.voicePart = null;
            store.save();
            Navigator.pop(sheet);
          },
        ),
      ],
    ),
  );
}

/// Today's plan in one hero: what today holds (each step by its real name),
/// which one is next, how far along the day is, and one primary action.
/// Any open step can be tapped to start the walk from there.
/// Answers in the weak skill today that tick the deep-session step.
const weakStepAnswers = 10;

/// Today's session length: short, normal or deep (F3). Changes today's
/// route only; the daily setting and XP goal stay as they are.
class SessionPicker extends StatelessWidget {
  const SessionPicker({super.key, required this.store});
  final TrainerStore store;

  static String label(int m) => switch (m) {
    3 => tr('Kısa', 'Short'),
    8 => tr('Normal', 'Normal'),
    _ => tr('Derin', 'Deep'),
  };

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('Bugünkü seans süresi', 'Today\'s session length'),
    child: Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final m in sessionChoices)
          ChoiceChip(
            key: Key('session_$m'),
            label: Text(tr('${label(m)} · $m dk', '${label(m)} · $m min')),
            selected: store.sessionChoice == m,
            showCheckmark: false,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            labelStyle: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: store.sessionChoice == m ? TC.primary : TC.ink,
            ),
            selectedColor: TC.primarySoft,
            backgroundColor: TC.card,
            side: BorderSide(color: TC.line),
            onSelected: (_) => store.pickSession(m),
          ),
      ],
    ),
  );
}

/// F4 weekly re-test: a week after the last range test, ask once more.
/// The result stays an experimental indicator (ADR-045), so the card
/// promises no change, only a fresh look.
class _RetestCard extends StatelessWidget {
  const _RetestCard({required this.days});
  final int days;

  @override
  Widget build(BuildContext context) => AppCard(
    key: const Key('range_retest'),
    onTap: () => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const RangeTestScreen())),
    child: Row(
      children: [
        TintIcon(Ic.mic, tint: 2),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Sesin değişti mi?', 'Has your voice changed?'),
                style: TT.title,
              ),
              Text(
                tr(
                  'Son aralık testinden $days gün geçti; bir daha bak. '
                      'Deneysel gösterge, doğrulanmış ölçüm değil.',
                  '$days days since your last range test; take another '
                      'look. An experimental indicator, not a validated '
                      'measurement.',
                ),
                style: TT.small,
              ),
            ],
          ),
        ),
        Icon(Ic.chevronRight, size: 18, color: TC.muted),
      ],
    ),
  );
}
