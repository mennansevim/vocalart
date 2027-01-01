import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/listen_choice_controller.dart';
import '../../application/result_history.dart';
import '../../domain/audio/audio_capture.dart';
import '../../domain/lang.dart';
import '../../domain/learning/rhythm_next_step.dart';
import '../../domain/models/exercise_result.dart' show ExerciseResult;
import '../../domain/perception/melodic_contour.dart';
import '../../domain/perception/meter_choice.dart';
import '../../domain/perception/mixed_round.dart';
import '../../domain/perception/pitch_comparison.dart';
import '../../domain/perception/scale_choice.dart';
import '../../domain/perception/scale_degree.dart';
import '../../domain/perception/step_size.dart';
import '../../features/rhythm_imitation/rhythm_imitation_screen.dart';
import '../../infrastructure/audio/just_audio_clip_player.dart';
import '../../infrastructure/audio/tone_clip.dart';
import '../app/scope.dart';
import '../audio/lesson_piano.dart';
import '../domain/learning_package.dart';
import '../domain/step_review.dart';
import '../domain/music.dart' show Scales;
import '../domain/trainers.dart' show degreeLabel;
import '../koro/koro_hub.dart';
import '../koro/melody_echo.dart';
import '../koro/range_test.dart';
import '../sing/sing_note_station_screen.dart';
import '../state/trainer_store.dart';
import '../ui/exercise_header.dart';
import '../ui/exercise_page.dart';
import '../ui/kit.dart';
import '../ui/maestro_hat.dart';
import '../ui/mascot_catalog.dart';
import '../ui/result_stage.dart';
import 'dictation_pages.dart';
import 'levels_screen.dart';
import 'listen_choice_screen.dart';
import 'listen_stage.dart';
import 'listen_result.dart';

/// Test hook: the player package exercises use. Null = the device player.
@visibleForTesting
ReferenceClipPlayer Function()? packagePlayerOverride;

ReferenceClipPlayer _player({bool naturalCompletion = false}) =>
    packagePlayerOverride?.call() ??
    JustAudioClipPlayer(
      fadeOnInterrupt: true,
      requireNaturalCompletion: naturalCompletion,
    );

/// Test hook: the instrument of the questions. Null = the piano; with a test
/// player and no hook, the plain sine (no recordings to load).
@visibleForTesting
ToneRenderer? packageTonesOverride;

ToneRenderer? get _tones =>
    packageTonesOverride ??
    (packagePlayerOverride == null ? lessonPiano.render : null);

/// Test hook: the random source of listening rounds. Null = unseeded.
@visibleForTesting
Random Function()? packageRandomOverride;

/// Passes every call to [inner]; tells [onRecorded] about an attempt the
/// history accepted (recorded, or the same attempt again). The package
/// ledger is written from here, so only the package's own pages advance it.
class PackageHistoryTap implements ResultHistoryRepository {
  PackageHistoryTap(this.inner, this.onRecorded);
  final ResultHistoryRepository inner;
  final void Function(ResultHistoryEntry entry) onRecorded;

  @override
  Future<RecordOutcome> record(ResultHistoryEntry entry) async {
    final outcome = await inner.record(entry);
    if (outcome == RecordOutcome.recorded ||
        outcome == RecordOutcome.duplicate) {
      onRecorded(entry);
    }
    return outcome;
  }

  @override
  Future<List<ResultHistoryEntry>> load() => inner.load();
  @override
  Future<BatchRecordReport> recordAll(Iterable<ResultHistoryEntry> entries) =>
      inner.recordAll(entries);
  @override
  Future<bool> delete(String attemptId) => inner.delete(attemptId);
  @override
  Future<void> clear() => inner.clear();
}

/// Where results go when the app runs without a history (some tests).
final fallbackPackageHistory = InMemoryResultHistory();

ResultHistoryRepository _historyOf(BuildContext context) =>
    TrainerScope.read(context).history ?? fallbackPackageHistory;

/// The page that runs [task]: the exercise itself, no menu in between.
Widget packageExercise(
  PackageTask task, {
  required String title,
  required ResultHistoryRepository history,
  String? stepLabel,
  String? category,
  bool inCheck = false,
}) {
  final criterion34 = _criterion(4);
  switch (task.kind) {
    case PackageTaskKind.pitchPair:
      final level = draftPitchLevels.firstWhere(
        (l) => l.exerciseId == task.exerciseId,
      );
      final firstExamples = task.exerciseId == 'draft-perc-highlow-200';
      return ListenChoiceScreen(
        title: title,
        category: category,
        stepLabel: stepLabel,
        // Two half steps fill the scene, so the closer pairs look closer.
        stage: const ListenStage.direction(span: 2),
        // The music words "tiz / pes" (user decision 2026-12-06), not
        // "yükseldi / alçaldı": in everyday Turkish a sound that "rises" is
        // louder, the classic beginner mix-up. The examples teach the words.
        prompt: tr(
          'İkinci nota daha tiz mi, daha pes mi?',
          'Is the second note higher or lower?',
        ),
        options: [
          (label: tr('Daha tiz', 'Higher'), icon: Ic.trendingUp, shape: null),
          (label: tr('Daha pes', 'Lower'), icon: Ic.trendingDown, shape: null),
        ],
        examples: inCheck
            ? const []
            : [
                for (final up in [true, false])
                  (
                    // 2026-12-09 revision: tiz/pes everywhere; the very
                    // first examples (Seviye 1, step 1) gloss them once.
                    label: up
                        ? (firstExamples
                              ? tr('Örnek: daha tiz (ince)', 'Example: higher')
                              : tr('Örnek: daha tiz', 'Example: higher'))
                        : (firstExamples
                              ? tr('Örnek: daha pes (kalın)', 'Example: lower')
                              : tr('Örnek: daha pes', 'Example: lower')),
                    icon: up ? Ic.trendingUp : Ic.trendingDown,
                    shape: null,
                    wav: () {
                      final a = 261.63;
                      final b = a * pow(2, level.centsStep / 1200);
                      return soundOf(
                        up ? tonePairClip(a, b) : tonePairClip(b, a),
                        _tones,
                      );
                    },
                  ),
              ],
        random: packageRandomOverride?.call(),
        newRound: (rng) => PitchPairRound(level, rng),
        tones: _tones,
        player: _player(naturalCompletion: true),
        ownsPlayer: true,
        history: history,
        isClean: task.isClean,
        criterion: _criterion(PitchPairRound.items),
        allowRestart: !inCheck,
      );
    case PackageTaskKind.contour:
      final level = contourLevel(task.exerciseId);
      return ListenChoiceScreen(
        title: title,
        category: category,
        stepLabel: stepLabel,
        stage: ListenStage.direction(notes: level.noteCount),
        prompt: level.noteCount == 3
            ? tr(
                'Ezgi tizleşiyor mu, pesleşiyor mu?',
                'Does the tune go up or down?',
              )
            : tr('Ezginin şekli hangisi?', 'Which shape is the tune?'),
        options: [
          for (final s in level.shapes)
            (label: _shapeLabel(s), icon: _shapeIcon(s), shape: s),
        ],
        examples: inCheck
            ? const []
            : [
                for (final s in level.shapes)
                  (
                    label: tr('Örnek: ', 'Example: ') + _shapeLabel(s),
                    icon: _shapeIcon(s),
                    shape: s,
                    wav: () =>
                        soundOf(contourClip(contourExample(level, s)), _tones),
                  ),
              ],
        random: packageRandomOverride?.call(),
        newRound: (rng) => ContourChoiceRound(level, rng),
        tones: _tones,
        player: _player(naturalCompletion: true),
        ownsPlayer: true,
        history: history,
        isClean: task.isClean,
        criterion: _criterion(contourRoundItems(level)),
        allowRestart: !inCheck,
      );
    case PackageTaskKind.stepSize:
      final level = task.stepSizeLevel;
      return ListenChoiceScreen(
        title: title,
        category: category,
        stepLabel: stepLabel,
        stage: _wholeOrHalf(level)
            ? ListenStage.direction(
                span: 2,
                halfSteps: true,
                line: level.tonicContext ? _keyThenPair : null,
              )
            : ListenStage.interval(
                span: _widest(level),
                line: level.tonicContext ? _keyThenPair : null,
              ),
        prompt: level.steps.length == 2
            ? tr(
                'İkinci ses tam ses mi, yarım ses mi yukarıda?',
                'Is the second tone a whole step or a half step higher?',
              )
            : switch (level.direction) {
                StepDirection.up => tr(
                  'İkinci ses ne kadar yukarıda?',
                  'How far up is the second tone?',
                ),
                StepDirection.down => tr(
                  'İkinci ses ne kadar aşağıda?',
                  'How far down is the second tone?',
                ),
                StepDirection.mixed => tr(
                  'İki ses arasındaki aralık hangisi? Yön değişebilir.',
                  'Which interval lies between the tones? Either way.',
                ),
              },
        options: [
          for (final st in level.steps)
            (label: _stepLabel(st), icon: _stepIcon(st), shape: null),
        ],
        // Unscored, both from Do: the one place the start note stays put.
        examples: inCheck
            ? const []
            : [
                for (final st in level.exampleSteps)
                  (
                    label: _stepExample(
                      st,
                      down: level.direction == StepDirection.down,
                    ),
                    icon: _stepIcon(st),
                    shape: null,
                    wav: () {
                      final hz = stepSizeExample(
                        st,
                        down: level.direction == StepDirection.down,
                      );
                      return soundOf(
                        level.tonicContext
                            ? tonicThenPairClip(hz[0], hz[1])
                            : tonePairClip(hz[0], hz[1]),
                        _tones,
                      );
                    },
                  ),
              ],
        random: packageRandomOverride?.call(),
        newRound: (rng) => StepSizeChoiceRound(level, rng),
        tones: _tones,
        player: _player(naturalCompletion: true),
        ownsPlayer: true,
        history: history,
        isClean: task.isClean,
        criterion: level.items == 4 ? criterion34 : _criterion(level.items),
        allowRestart: !inCheck,
      );
    case PackageTaskKind.scaleDegree:
      final level = task.scaleDegreeLevel;
      return ListenChoiceScreen(
        title: title,
        category: category,
        stepLabel: stepLabel,
        stage: ListenStage.degree(line: _keyThenNote),
        prompt: _degreePrompt,
        options: [
          for (final d in level.degrees)
            (label: degreeLabel(d), icon: Ic.music2, shape: null),
        ],
        // Unscored, in Do: the context, then the degree.
        examples: inCheck
            ? const []
            : [
                for (final d in level.exampleDegrees)
                  (
                    label: tr('Örnek: ', 'Example: ') + degreeLabel(d),
                    icon: Ic.music2,
                    shape: null,
                    wav: () => soundOf(
                      degreeClip(
                        ScaleDegreeItem(
                          tonicHz: stepSizeExampleRoot,
                          degree: d,
                          contextEnd: 0,
                        ),
                      ),
                      _tones,
                    ),
                  ),
              ],
        random: packageRandomOverride?.call(),
        newRound: (rng) => ScaleDegreeChoiceRound(level, rng),
        tones: _tones,
        player: _player(naturalCompletion: true),
        ownsPlayer: true,
        history: history,
        isClean: task.isClean,
        criterion: _timedCriterion(level.items, level.secondsPerItem),
        allowRestart: !inCheck,
      );
    case PackageTaskKind.scaleChoice:
      final level = task.scaleChoiceLevel;
      return ListenChoiceScreen(
        title: title,
        category: category,
        stepLabel: stepLabel,
        stage: const ListenStage.scale(),
        prompt: _scalePrompt,
        options: [
          for (final k in level.scales)
            (label: Scales.byId(k.id).name, icon: Ic.listMusic, shape: null),
        ],
        examples: inCheck
            ? const []
            : [
                for (final k in level.exampleScales)
                  (
                    label: tr('Örnek: ', 'Example: ') + Scales.byId(k.id).name,
                    icon: Ic.listMusic,
                    shape: null,
                    wav: () => soundOf(
                      scaleClip(
                        ScaleChoiceItem(
                          rootHz: stepSizeExampleRoot,
                          scale: k,
                        ).hz,
                      ),
                      _tones,
                    ),
                  ),
              ],
        random: packageRandomOverride?.call(),
        newRound: (rng) => ScaleChoiceChoiceRound(level, rng),
        tones: _tones,
        player: _player(naturalCompletion: true),
        ownsPlayer: true,
        history: history,
        isClean: task.isClean,
        criterion: _timedCriterion(level.items, level.secondsPerItem),
        allowRestart: !inCheck,
      );
    case PackageTaskKind.mixed:
      final level = task.mixedLevel;
      return mixedChoiceScreen(
        level: level,
        title: title,
        category: category,
        stepLabel: stepLabel,
        history: history,
        isClean: task.isClean,
        criterion: _timedCriterion(level.items, level.secondsPerItem),
        allowRestart: !inCheck,
      );
    case PackageTaskKind.melodicDictation:
      return MelodicDictationPage(
        level: task.melodicDictationLevel,
        tones: _tones,
        title: title,
        player: _player(),
        ownsPlayer: true,
        history: history,
        isClean: task.isClean,
        random: packageRandomOverride?.call(),
      );
    case PackageTaskKind.rhythmDictation:
      return RhythmDictationPage(
        level: task.rhythmDictationLevel,
        title: title,
        player: _player(),
        ownsPlayer: true,
        history: history,
        isClean: task.isClean,
        random: packageRandomOverride?.call(),
      );
    case PackageTaskKind.sing:
      // The singing line: unscored, never through the package ledger. A
      // finished round still counts as Today's voice step.
      return Builder(
        builder: (context) {
          final store = TrainerScope.read(context).store;
          return task.exerciseId == singLineHoldId
              ? SingNoteStationScreen(
                  category: category,
                  onRoundFinished: store.markVoiceDone,
                )
              : MelodyEchoScreen(
                  lessonMelodyId: task.exerciseId,
                  category: category,
                  feedsSkillAxis: false,
                  onRoundFinished: store.markVoiceDone,
                );
        },
      );
    case PackageTaskKind.meterChoice:
      return ListenChoiceScreen(
        title: title,
        category: category,
        stage: const ListenStage.metre(),
        prompt: tr(
          'Tiz tıklar kaç vuruşta bir geliyor?',
          'How many beats between the higher clicks?',
        ),
        options: [
          for (final meter in SimpleMeter.values)
            (label: '${meter.beats}/4', icon: Ic.listMusic, shape: null),
        ],
        examples: [
          for (final meter in SimpleMeter.values)
            (
              label: '${meter.beats}/4',
              icon: Ic.listMusic,
              shape: null,
              wav: () => MeterListenChoiceRound.reference(meter, 600),
            ),
        ],
        newRound: MeterListenChoiceRound.new,
        tones: _tones,
        player: _player(naturalCompletion: true),
        ownsPlayer: true,
        history: history,
        random: packageRandomOverride?.call(),
        isClean: task.isClean,
        criterion: tr(
          'Taslak ölçüt: 8 soruda 7 doğru.',
          'Draft criterion: 7 of 8 correct.',
        ),
      );
    case PackageTaskKind.rhythm:
      // Not ladder mode: the rhythm echo's own clean rule decides
      // (RhythmNextStepPolicy.isClean), not the adjustable pass percent;
      // the ladder level is left untouched.
      return RhythmImitationScreen(
        title: title,
        patterns: [task.rhythmPattern],
        history: history,
        player: packagePlayerOverride?.call(),
        packageStep: true,
        inCheck: inCheck,
      );
  }
}

/// The mixed round's page (Seviye 17 steps and the daily challenge): each
/// item asks with its own kind's prompt and options. [rngFor] replaces the
/// round's random source (the daily challenge: the same items for all).
Widget mixedChoiceScreen({
  required MixedLevel level,
  required String title,
  String? category,
  String? stepLabel,
  required ResultHistoryRepository history,
  required bool Function(ExerciseResult) isClean,
  required String criterion,
  bool allowRestart = true,
  Random Function(Random rng)? rngFor,
}) {
  // Set by each new round (a restart draws a fresh one).
  MixedChoiceRound? current;
  final intervalOptions = [
    for (final st in level.intervals.steps)
      (label: _stepLabel(st), icon: _stepIcon(st), shape: null),
  ];
  final degreeOptions = [
    for (final d in level.degrees.degrees)
      (label: degreeLabel(d), icon: Ic.music2, shape: null),
  ];
  final scaleOptions = [
    for (final k in level.scales.scales)
      (label: Scales.byId(k.id).name, icon: Ic.listMusic, shape: null),
  ];
  return ListenChoiceScreen(
    title: title,
    category: category,
    stepLabel: stepLabel,
    stageFor: (i) => switch (current!.kindOf(i)) {
      MixedKind.interval => ListenStage.interval(
        span: _widest(level.intervals),
        caps: tr('Aralık', 'Interval'),
      ),
      MixedKind.degree => ListenStage.degree(
        caps: tr('Derece', 'Degree'),
        line: _keyThenNote,
      ),
      MixedKind.scale => ListenStage.scale(caps: tr('Dizi', 'Scale')),
    },
    prompt: tr('Ne duydun?', 'What did you hear?'),
    promptFor: (i) => switch (current!.kindOf(i)) {
      MixedKind.interval => tr(
        'İki ses arasındaki aralık hangisi?',
        'Which interval lies between the tones?',
      ),
      MixedKind.degree => _degreePrompt,
      MixedKind.scale => _scalePrompt,
    },
    options: intervalOptions,
    optionsFor: (i) => switch (current!.kindOf(i)) {
      MixedKind.interval => intervalOptions,
      MixedKind.degree => degreeOptions,
      MixedKind.scale => scaleOptions,
    },
    random: packageRandomOverride?.call(),
    newRound: (rng) =>
        current = MixedChoiceRound(level, rngFor?.call(rng) ?? rng),
    tones: _tones,
    player: _player(naturalCompletion: true),
    ownsPlayer: true,
    history: history,
    isClean: isClean,
    criterion: criterion,
    allowRestart: allowRestart,
    challengeId: level.challengeId,
  );
}

String get _degreePrompt => tr(
  'Son nota tonun kaçıncı derecesi?',
  'Which degree of the key is the last note?',
);
String get _scalePrompt => tr('Hangi dizi çaldı?', 'Which scale was played?');

/// How the sound is built, under the question.
String get _keyThenNote => tr(
  'Önce ton kurulur, kısa bir sessizlikten sonra tek nota çalar.',
  'The key is set first; after a short silence one note sounds.',
);
String get _keyThenPair => tr(
  'Önce ton kurulur, sonra iki nota çalar.',
  'The key is set first, then the two notes sound.',
);

/// The widest interval [level] offers, in half steps.
double _widest(StepSizeLevel level) =>
    level.steps.map((s) => s.semitones).reduce(max).toDouble();

/// The shared one-mistake rule in words.
String _criterion(int items) => tr(
  'Ölçüt (taslak): $items sorudan en az ${items - 1} doğru.',
  'Criterion (draft): at least ${items - 1} of $items correct.',
);

/// The rule, plus the time limit of a timed round.
String _timedCriterion(int items, int? seconds) =>
    _criterion(items) +
    (seconds == null
        ? ''
        : tr(
            ' Her soruda ses bittikten sonra $seconds sn; süre dolarsa '
                'yanlış sayılır.',
            ' $seconds s per item after the sound ends; time running out '
                'counts as wrong.',
          ));

String _stepLabel(StepSize s) => switch (s) {
  StepSize.semitone => tr('Yarım ses', 'Half step'),
  StepSize.wholeTone => tr('Tam ses', 'Whole step'),
  StepSize.minorThird => tr("Küçük 3'lü", 'Minor third'),
  StepSize.majorThird => tr("Büyük 3'lü", 'Major third'),
  StepSize.perfectFourth => tr("Tam 4'lü", 'Perfect fourth'),
  StepSize.tritone => tr('Triton', 'Tritone'),
  StepSize.perfectFifth => tr("Tam 5'li", 'Perfect fifth'),
  StepSize.minorSixth => tr("Küçük 6'lı", 'Minor sixth'),
  StepSize.majorSixth => tr("Büyük 6'lı", 'Major sixth'),
  StepSize.minorSeventh => tr("Küçük 7'li", 'Minor seventh'),
  StepSize.majorSeventh => tr("Büyük 7'li", 'Major seventh'),
  StepSize.octave => tr('Oktav', 'Octave'),
};

/// The note [s] above Do, in the app's Do Re Mi names.
String _upperNote(StepSize s) => switch (s) {
  StepSize.semitone => 'Re♭',
  StepSize.wholeTone => 'Re',
  StepSize.minorThird => 'Mi♭',
  StepSize.majorThird => 'Mi',
  StepSize.perfectFourth => 'Fa',
  StepSize.tritone => 'Fa♯',
  StepSize.perfectFifth => 'Sol',
  StepSize.minorSixth => 'La♭',
  StepSize.majorSixth => 'La',
  StepSize.minorSeventh => 'Si♭',
  StepSize.majorSeventh => 'Si',
  StepSize.octave => "Do'",
};

/// The unscored example from Do (stepSizeExampleRoot): "Örnek: Do–Mi
/// (büyük 3'lü)"; going down the same pair the other way.
String _stepExample(StepSize s, {bool down = false}) {
  final pair = down ? '${_upperNote(s)}–Do' : 'Do–${_upperNote(s)}';
  final name = _stepLabel(s);
  return tr(
    'Örnek: $pair (${name[0].toLowerCase()}${name.substring(1)})',
    'Example: $pair (${name.toLowerCase()})',
  );
}

/// Small steps lean, thirds climb, the wider intervals leap.
IconData _stepIcon(StepSize s) => switch (s) {
  StepSize.semitone => Ic.arrowUpRight,
  StepSize.wholeTone => Ic.trendingUp,
  StepSize.minorThird || StepSize.majorThird => Ic.trendingUp,
  _ => Ic.arrowUpRight,
};

/// The exercise family a task belongs to: the colour its own page has.
StageTone taskTone(PackageTask t) => switch (t.kind) {
  PackageTaskKind.pitchPair || PackageTaskKind.contour => StageTone.direction,
  PackageTaskKind.stepSize =>
    _wholeOrHalf(t.stepSizeLevel) ? StageTone.direction : StageTone.distance,
  PackageTaskKind.rhythm ||
  PackageTaskKind.rhythmDictation ||
  PackageTaskKind.meterChoice => StageTone.rhythm,
  PackageTaskKind.melodicDictation => StageTone.writing,
  PackageTaskKind.sing => StageTone.voice,
  _ => StageTone.distance,
};

/// Whole or half step still asks by direction's look (balloons); from the
/// thirds on the question is a distance (lanterns).
bool _wholeOrHalf(StepSizeLevel level) => level.steps.length == 2;

/// The icon of a skill the programme trains.
IconData skillIcon(PackageSkill s) => switch (s) {
  PackageSkill.beat => Ic.hand,
  PackageSkill.interval => Ic.arrowUpDown,
  PackageSkill.direction => Ic.trendingUp,
  PackageSkill.degree => Ic.music2,
  PackageSkill.scale => Ic.listMusic,
  PackageSkill.dictation => Ic.notes,
  PackageSkill.mixed => Ic.listMusic,
  PackageSkill.voice => Ic.micVocal,
};

String _shapeLabel(ContourShape s) => switch (s) {
  ContourShape.up => tr('Tizleşiyor (çıkıyor)', 'Goes up'),
  ContourShape.down => tr('Pesleşiyor (iniyor)', 'Goes down'),
  ContourShape.arch => tr('Çıkıp iniyor (tepe)', 'Up, then down (peak)'),
  ContourShape.valley => tr('İnip çıkıyor (çukur)', 'Down, then up (dip)'),
};

IconData _shapeIcon(ContourShape s) => switch (s) {
  ContourShape.up => Ic.trendingUp,
  ContourShape.down => Ic.trendingDown,
  ContourShape.arch => Ic.arrowUpRight,
  ContourShape.valley => Ic.arrowDownRight,
};

/// The page for [step]: the exercise for practice, the check flow for a
/// level check.
Widget packageStepPage(LearningPackage package, PackageStep step) =>
    step.isCheck
    ? PackageCheckFlow(package: package, check: step)
    : PackagePracticePage(package: package, step: step);

/// Opens [step] and returns once the learner leaves it. A singing step
/// needs a device and a measured range: without live audio it says so,
/// without a range it opens the range test first.
Future<void> openPackageStep(
  BuildContext context,
  LearningPackage package,
  PackageStep step,
) {
  if (step.task?.kind == PackageTaskKind.sing) {
    final scope = TrainerScope.read(context);
    if (!scope.liveAudio) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Bu çalışma yalnız cihazda açılır.',
              'This exercise opens on a device only.',
            ),
          ),
        ),
      );
      return Future.value();
    }
    if (scope.store.koroRange == null) {
      return Navigator.of(context).push<Object?>(
        MaterialPageRoute(builder: (_) => const RangeTestScreen()),
      );
    }
  }
  return Navigator.of(context).push<Object?>(
    MaterialPageRoute(builder: (_) => packageStepPage(package, step)),
  );
}

/// A practice step: its exercise, with every valid result of exactly that
/// exercise written to the package ledger.
class PackagePracticePage extends StatefulWidget {
  const PackagePracticePage({
    super.key,
    required this.package,
    required this.step,
  });
  final LearningPackage package;
  final PackageStep step;

  @override
  State<PackagePracticePage> createState() => _PackagePracticePageState();
}

class _PackagePracticePageState extends State<PackagePracticePage> {
  late final Widget _page;

  @override
  void initState() {
    super.initState();
    final scope = TrainerScope.read(context);
    final store = scope.store;
    final level = widget.package.levelOf(widget.step.id).number;
    _page = packageExercise(
      widget.step.task!,
      title: widget.step.title,
      category: widget.step.task!.kind == PackageTaskKind.sing
          ? tr('Seviye $level · Söyle', 'Level $level · Sing')
          : tr('Seviye $level · Dinle', 'Level $level · Listen'),
      history: PackageHistoryTap(
        _historyOf(context),
        (e) => store.recordPackagePractice(widget.package, widget.step, e),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => StepDays(
    cleanDays: () => TrainerScope.read(
      context,
    ).store.ledgerOf(widget.package.id).cleanDays(widget.step.id).length,
    child: _page,
  );
}

/// Level check: what it measures, then each part once, then the verdict.
/// Each part counts its first valid round; a part left without one ends
/// the check with nothing recorded (no pass, no fail).
class PackageCheckFlow extends StatefulWidget {
  const PackageCheckFlow({
    super.key,
    required this.package,
    required this.check,
  });
  final LearningPackage package;
  final PackageStep check;

  @override
  State<PackageCheckFlow> createState() => _PackageCheckFlowState();
}

/// What a passed check says comes next. "Opened" only when this pass moved
/// the ladder: the level right below the current one, passed for the first
/// time. Passing a level [again] opens nothing.
String afterCheckLine(
  PackageLevel passed,
  PackageLevel current, {
  required bool again,
}) => !again && current.number == passed.number + 1
    ? tr(
        'Seviye ${current.number} açıldı: ${current.title}.',
        'Level ${current.number} is open: ${current.title}.',
      )
    : tr(
        'Sıradaki: Seviye ${current.number} · ${current.title}.',
        'Next: Level ${current.number} · ${current.title}.',
      );

enum _CheckStage { intro, running, aborted, verdict }

class _PackageCheckFlowState extends State<PackageCheckFlow> {
  _CheckStage _stage = _CheckStage.intro;
  CheckMark? _mark;

  /// This check had been passed before the round just finished.
  bool _again = false;

  Future<void> _run() async {
    final store = TrainerScope.read(context).store;
    final history = _historyOf(context);
    final parts = widget.check.parts;
    final entries = List<ResultHistoryEntry?>.filled(parts.length, null);
    setState(() => _stage = _CheckStage.running);
    for (var i = 0; i < parts.length; i++) {
      final part = parts[i];
      final tap = PackageHistoryTap(history, (e) {
        if (entries[i] == null &&
            e.result.isValid &&
            part.task.matches(e.result)) {
          entries[i] = e;
        }
      });
      await Navigator.of(context).push<Object?>(
        MaterialPageRoute(
          builder: (_) => packageExercise(
            part.task,
            title: widget.check.title,
            history: tap,
            stepLabel: tr(
              'Kontrol ${i + 1}/${parts.length} · ${part.task.skill.title}',
              'Check ${i + 1}/${parts.length} · ${part.task.skill.title}',
            ),
            inCheck: true,
          ),
        ),
      );
      if (!mounted) return;
      if (entries[i] == null) {
        setState(() => _stage = _CheckStage.aborted);
        return;
      }
    }
    final again = store
        .ledgerOf(widget.package.id)
        .checkPassed(widget.check.id);
    final mark = store.recordPackageCheck(widget.package, widget.check, [
      for (final e in entries) e!,
    ]);
    setState(() {
      _mark = mark;
      _again = again;
      _stage = mark == null ? _CheckStage.aborted : _CheckStage.verdict;
    });
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.package.levelOf(widget.check.id);
    final (stage, below, actions) = switch (_stage) {
      _CheckStage.intro || _CheckStage.running => _intro(),
      _CheckStage.aborted => _aborted(),
      _CheckStage.verdict => _verdict(level, _mark!),
    };
    return ExercisePage(
      // Several families in one check: the mixed round's colour.
      tone: StageTone.distance,
      header: ExerciseHeader(
        title: widget.check.title,
        category: tr(
          'Seviye ${level.number} · ${level.title}',
          'Level ${level.number} · ${level.title}',
        ),
      ),
      body: ResultBody(
        key: ValueKey(
          _stage == _CheckStage.running ? _CheckStage.intro : _stage,
        ),
        stage: stage,
        below: below,
      ),
      pinned: [StageActions(actions)],
    );
  }

  (Widget, List<Widget>, List<Widget>) _intro() {
    final parts = widget.check.parts;
    return (
      ResultStage(
        title: tr(
          '${parts.length} bölüm, sırayla',
          '${parts.length} parts, in order',
        ),
        text: tr(
          'Bu kontrol yalnız şu becerileri ölçer; her bölümün ilk geçerli '
              'turu sayılır. Yarıda bırakırsan hiçbir sonuç yazılmaz.',
          'This check measures only these skills; the first valid round of '
              'each part counts. If you leave half way, nothing is recorded.',
        ),
        mascot: MascotState.examStart,
      ),
      [
        const SizedBox(height: 12),
        for (final (i, part) in parts.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          AppCard(
            child: Row(
              children: [
                TintIcon(skillIcon(part.task.skill), tone: taskTone(part.task)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${i + 1}. ${part.task.skill.title}',
                        style: TT.title,
                      ),
                      const SizedBox(height: 2),
                      Text(_partRule(part), style: TT.small),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
      [
        BigButton(
          key: const Key('check_start'),
          label: tr('Kontrole başla', 'Start the check'),
          icon: Ic.play,
          busy: _stage == _CheckStage.running,
          onPressed: _stage == _CheckStage.running ? null : _run,
        ),
      ],
    );
  }

  String _partRule(CheckPart part) => part.task.kind == PackageTaskKind.rhythm
      ? tr(
          'Ritim tekrarı: eksik ve fazla vuruş yok, ortalama kayma en çok '
              '${RhythmNextStepPolicy.maxMeanAbsOffsetMs.round()} ms (taslak ölçüt).',
          'Rhythm echo: no missed or extra taps, mean offset at most '
              '${RhythmNextStepPolicy.maxMeanAbsOffsetMs.round()} ms (draft criterion).',
        )
      : tr(
          'Dinleme: ${_itemsOf(part.task)} sorudan en az '
              '${_itemsOf(part.task) - 1} doğru (taslak ölçüt).',
          'Listening: at least ${_itemsOf(part.task) - 1} of '
              '${_itemsOf(part.task)} correct (draft criterion).',
        );

  /// Questions in one round of a listening check part.
  static int _itemsOf(PackageTask task) => switch (task.kind) {
    PackageTaskKind.pitchPair => PitchPairRound.items,
    PackageTaskKind.contour => contourRoundItems(contourLevel(task.exerciseId)),
    PackageTaskKind.stepSize => task.stepSizeLevel.items,
    PackageTaskKind.scaleDegree => task.scaleDegreeLevel.items,
    PackageTaskKind.scaleChoice => task.scaleChoiceLevel.items,
    PackageTaskKind.mixed => task.mixedLevel.items,
    _ => ListenChoiceRound.items,
  };

  (Widget, List<Widget>, List<Widget>) _aborted() => (
    ResultStage(
      title: tr('Kontrol tamamlanmadı', 'The check was not finished'),
      titleKey: const Key('check_aborted'),
      text: tr(
        'Bir bölüm geçerli bir turla bitmedi. Bu yüzden ne başarı ne başarısızlık '
            'yazıldı. İstediğin zaman yeniden deneyebilirsin.',
        'A part did not end with a valid round, so neither a pass nor a fail '
            'was recorded. You can try again any time.',
      ),
      measured: false,
    ),
    const [],
    [
      BigButton(
        key: const Key('check_retry'),
        label: tr('Yeniden dene', 'Try again'),
        onPressed: () => setState(() => _stage = _CheckStage.intro),
      ),
      const SizedBox(height: 4),
      TextLink(
        tr('Şimdilik bırak', 'Leave it for now'),
        onTap: () => Navigator.of(context).pop(false),
      ),
    ],
  );

  (Widget, List<Widget>, List<Widget>) _verdict(
    PackageLevel level,
    CheckMark mark,
  ) {
    final store = TrainerScope.read(context).store;
    // The ladder says what opened; the package's own cursor says what to
    // review after a miss (a passed level may be checked again).
    final ladder = programmeCursor(store.ledgerOf);
    final firm = widget.check.isConsolidation;
    final cursor = PackageCursor.of(
      widget.package,
      store.ledgerOf(widget.package.id),
      // A consolidation re-check's review only shows with today's view.
      today: firm ? dayKey(store.now) : null,
    );
    final parts = widget.check.parts;
    // A passed level's own cursor stands further on: its review is another
    // level's.
    final review = _again ? null : cursor.review;
    final (next, nextKey) = !mark.passed
        ? (
            _again
                ? tr(
                    'Bu seviyeyi daha önce geçtin, bu sonuç onu değiştirmez.',
                    'You passed this level before; this result does not '
                        'change that.',
                  )
                : review == null
                ? null
                : tr(
                    'Önerilen tekrar: ${review.title}. Sonra kontrolü '
                        'yeniden dene.',
                    'Suggested review: ${review.title}. Then try the check '
                        'again.',
                  ),
            null,
          )
        : firm
        ? (
            tr(
              'Geçtiğin seviye yerinde. Kaldığın yerden devam edebilirsin.',
              'The level you passed holds. Carry on where you left off.',
            ),
            const Key('check_consolidated'),
          )
        : ladder.finished
        ? (comingLevelParagraph, const Key('check_coming'))
        : (
            afterCheckLine(level, ladder.level, again: _again),
            const Key('check_unlocked'),
          );
    return (
      MaestroReveal(
        verdictKey: const Key('check_verdict'),
        verdict: mark.passed
            ? (firm
                  ? tr(
                      'Seviye ${level.number} pekişti',
                      'Level ${level.number} consolidated',
                    )
                  : tr(
                      'Seviye ${level.number} geçildi',
                      'Level ${level.number} passed',
                    ))
            : tr(
                'Seviye ${level.number} · Biraz daha çalışalım',
                'Level ${level.number} · Let’s practise a little more',
              ),
      ),
      [
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, part) in parts.indexed) ...[
                if (i > 0) const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      mark.partsPassed[i] ? Ic.circleCheck : Ic.repeat,
                      color: mark.partsPassed[i] ? TC.green : TC.warn,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${part.task.skill.title}: '
                        '${mark.partsPassed[i] ? tr('geçti', 'passed') : tr('tekrar gerekli', 'needs review')}',
                        style: TT.body,
                      ),
                    ),
                  ],
                ),
              ],
              if (next != null) ...[
                const SizedBox(height: 12),
                Text(next, key: nextKey, style: TT.body),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        MaestroProfile(store: store),
      ],
      mark.passed
          ? [
              BigButton(
                key: const Key('check_continue'),
                label: tr('Devam et', 'Continue'),
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ]
          : [
              if (review != null) ...[
                BigButton(
                  key: const Key('check_review'),
                  label: tr('Tekrara başla', 'Start the review'),
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<Object?>(
                      builder: (_) => packageStepPage(widget.package, review),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              SoftButton(
                key: const Key('check_again'),
                label: tr('Kontrolü yeniden dene', 'Try the check again'),
                onPressed: () => setState(() => _stage = _CheckStage.intro),
              ),
              const SizedBox(height: 4),
              TextLink(
                tr('Şimdilik bırak', 'Leave it for now'),
                onTap: () => Navigator.of(context).pop(true),
              ),
            ],
    );
  }
}

/// "Yıldızlar 23/51 · ..." with what each star means.
String starsLine(({int earned, int total}) s) => tr(
  'Yıldızlar ${s.earned}/${s.total} · geçtin, pekiştirdin, '
      '$starLateDays gün sonra da temiz.',
  'Stars ${s.earned}/${s.total} · passed, consolidated, '
      'still clean after $starLateDays days.',
);

/// A level's three stars ([levelStars]): passed, consolidated, still clean
/// in a review a month later.
class LevelStars extends StatelessWidget {
  const LevelStars({super.key, required this.stars});
  final int stars;

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('3 yıldızdan $stars', '$stars of 3 stars'),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Icon(
            i < stars ? Ic.starFilled : Ic.star,
            size: 16,
            color: i < stars ? TC.primary : TC.muted,
          ),
      ],
    ),
  );
}

/// The end of the built ladder: every open level passed, the next one
/// still being made. Honest: never "complete" while levels are planned.
class PackageCompleteScreen extends StatelessWidget {
  const PackageCompleteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final levels = programmeLevels;
    final store = TrainerScope.of(context).store;
    // Ticked only when the level's own check was passed.
    bool passed(PackageLevel l) =>
        store.ledgerOf(packageOfLevel(l).id).checkPassed(l.check.id);
    return ExercisePage(
      tone: StageTone.distance,
      header: ExerciseHeader(title: tr('Seviyeler', 'Levels')),
      body: ResultBody(
        stage: ResultStage(
          title: tr(
            'Seviye ${levels.length} geçildi',
            'Level ${levels.length} passed',
          ),
          titleKey: const Key('pkg_complete'),
          text: comingLevelParagraph,
          mascot: MascotState.celebrate,
        ),
        below: [
          ResultRule(
            starsLine(programmeStars(store.ledgerOf, store.stepReviews)),
            textKey: const Key('pkg_stars_total'),
          ),
          const SizedBox(height: 12),
          for (final l in levels)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  passed(l)
                      ? Icon(Ic.circleCheck, color: TC.green)
                      : Icon(Ic.circle, color: TC.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      passed(l)
                          ? tr(
                              'Seviye ${l.number} · ${l.title}',
                              'Level ${l.number} · ${l.title}',
                            )
                          : tr(
                              'Seviye ${l.number} · ${l.title} · açık',
                              'Level ${l.number} · ${l.title} · open',
                            ),
                      style: TT.body,
                    ),
                  ),
                  if (passed(l))
                    LevelStars(
                      stars: levelStars(
                        l,
                        store.ledgerOf(packageOfLevel(l).id),
                        store.stepReviews,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
      pinned: [
        StageActions([
          BigButton(
            key: const Key('pkg_complete_review'),
            label: tr('Önceki çalışmalara dön', 'Back to earlier steps'),
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(builder: (_) => const LevelsScreen()),
            ),
          ),
          const SizedBox(height: 4),
          TextLink(
            freePracticeTitle,
            onTap: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(builder: (_) => const KoroHub()),
            ),
          ),
        ]),
      ],
    );
  }
}
