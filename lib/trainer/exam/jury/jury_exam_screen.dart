import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/resonia_theme.dart';
import '../../../app/ui/stage_tone.dart' show StageTheme;
import '../../../domain/lang.dart';
import '../../app/scope.dart';
import '../../koro/clap_rhythm.dart';
import '../../koro/exercise_catalog.dart' show pushExercise;
import '../../koro/melody_echo.dart';
import '../../koro/melody_echo_levels.dart';
import '../../prepare/warm_up_screen.dart';
import '../../sing/dot_sphere.dart' show SingerNight;
import '../../sing/sing_note_station_screen.dart';
import '../../ui/exercise_header.dart';
import '../../ui/exercise_page.dart';
import '../../ui/jelly_stage.dart';
import '../../ui/kit.dart';
import '../../ui/mascot_catalog.dart';
import '../../ui/result_stage.dart';
import '../../ui/screen_awake.dart';
import '../mock_exam_screen.dart' show PieceStationScreen;
import 'jury_controller.dart';
import 'jury_ear.dart';
import 'jury_lines.dart';
import 'jury_room.dart';
import 'jury_steps.dart';

/// A whole sitting in front of two jurors, from the door to the summary
/// (SINAV-JURI-01). A rehearsal of the situation, not a measurement: there
/// is no mark, no right or wrong, no XP and nothing is kept.
class JuryExamScreen extends StatefulWidget {
  const JuryExamScreen({
    super.key,
    this.onFinished,
    this.ear,
    this.piano,
    this.random,
  });

  /// Called when a sitting reaches its summary, with the parts that were
  /// answered ([JuryController.answered]).
  final ValueChanged<Set<JurySection>>? onFinished;

  /// The phone's own when null.
  final JuryEar Function()? ear;
  final JuryPiano? piano;
  final math.Random? random;

  @override
  State<JuryExamScreen> createState() => _JuryExamScreenState();
}

class _JuryExamScreenState extends State<JuryExamScreen>
    with WidgetsBindingObserver {
  JuryController? _controller;
  JuryController get _jury => _controller!;
  JuryPhase _seen = JuryPhase.door;
  bool _restarting = false, _restartFailed = false;

  /// What the learner says was hard. Their own note, gone with the screen.
  final _hard = <JurySection>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= _newSitting();
    _jury.holdLines = MediaQuery.accessibleNavigationOf(context);
  }

  JuryController _newSitting({Set<String> askedBefore = const {}}) {
    final scope = TrainerScope.read(context);
    final store = scope.store;
    return JuryController(
      steps: buildJurySteps(
        echoRange(store.koroRange, store.part),
        widget.random ?? math.Random(),
        askedBefore: askedBefore,
      ),
      piano: widget.piano ?? TrainerJuryPiano(scope.audio),
      ear: widget.ear?.call() ?? MicJuryEar(),
    )..addListener(_changed);
  }

  void _changed() {
    if (!mounted) return;
    final phase = _jury.phase;
    // Felt before the microphone opens, never while it is on.
    if (phase != _seen &&
        phase == JuryPhase.handover &&
        _jury.step.sound != null &&
        ResoniaHapticsScope.enabled(context)) {
      HapticFeedback.heavyImpact();
    }
    if (phase != _seen && phase == JuryPhase.summary) {
      widget.onFinished?.call(_jury.answered);
    }
    _seen = phase;
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _controller?.lifecycle(state);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _afterShutdown(VoidCallback action) async {
    if (_restarting || _restartFailed) return;
    final old = _jury;
    setState(() => _restarting = true);
    try {
      await old.shutdown();
    } catch (_) {
      if (mounted) {
        setState(() {
          _restarting = false;
          _restartFailed = true;
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _restarting = false);
    if (ModalRoute.of(context)?.isCurrent == false) return;
    action();
  }

  Future<void> _startOver() => _afterShutdown(() {
    final old = _jury;
    setState(() {
      _hard.clear();
      _seen = JuryPhase.door;
      _controller = _newSitting(
        askedBefore: {for (final s in old.steps) ?s.rhythmId},
      )..holdLines = MediaQuery.accessibleNavigationOf(context);
    });
    // After the frame that stops showing its level.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  });

  @override
  Widget build(BuildContext context) {
    final phase = _jury.phase;
    final (body, actions) = switch (phase) {
      JuryPhase.door => (_door(), _doorActions()),
      JuryPhase.summary => (_summary(), _summaryActions()),
      _ => (_room(), _roomActions()),
    };
    return ScreenAwake(
      on: phase != JuryPhase.door && phase != JuryPhase.summary,
      child: ExercisePage(
        tone: StageTone.exam,
        header: _header(),
        body: body,
        pinned: [StageActions(actions)],
      ),
    );
  }

  Widget _header() {
    final phase = _jury.phase;
    final inside = phase != JuryPhase.door && phase != JuryPhase.summary;
    final count = _jury.step.count;
    final place = _jury.step.section.title;
    final name = tr('Jüri karşısında', 'In front of the jury');
    return ExerciseHeader(
      category: inside
          ? name
          : tr('Deneme sınavı · puansız', 'Mock exam · unscored'),
      title: !inside
          ? name
          : count == null
          ? place
          : '$place · ${count.$1}/${count.$2}',
      progress: inside ? _jury.progress : null,
      backLabel: inside ? tr('Sınavdan çık', 'Leave the exam') : null,
      chips: [
        ExerciseChip(
          tr('Taslak', 'Draft'),
          key: const Key('jury_draft_label'),
          warn: true,
        ),
      ],
      onInfo: inside ? null : _info,
    );
  }

  void _info() => showExerciseInfoSheet(
    context,
    title: tr('Bu sınav hakkında', 'About this exam'),
    paragraphs: [
      tr(
        'Gerçek sınavın akışını prova edersin. Puan yok; jüri doğru ya da yanlış demez.',
        'You rehearse how a real exam goes. There is no mark; the jury does not say right or wrong.',
      ),
      tr(
        'Mikrofon yalnız piyanodan sonraki sıranda açılır. Ses düzeyi ışığı yakar, cevap verdiğini ve bitirdiğini anlamaya yarar. Sesin saklanmaz. Adın ve eserin söylenirken mikrofon kapalıdır.',
        'The microphone opens only on your turn after the piano. The sound level drives the light and helps notice that you have answered and finished. Your voice is not kept. While you say your name and sing your piece the microphone is off.',
      ),
      tr(
        'Jüri üyeleri kurgusaldır; görüntüleri şimdilik çizim.',
        'The members of the jury are fictional; for now they are drawings.',
      ),
      tr(
        'Taslak içerik: sorular ve sıra eğitimci onayı bekliyor. Sınavlar okuldan okula değişir.',
        'Draft content: the questions and their order await educator approval. Exams differ from school to school.',
      ),
    ],
  );

  // ---- In front of the door ----

  Widget _door() => StagePage(
    stage: JellyStage(
      title: tr('Sıradaki aday sensin', 'You are the next candidate'),
      titleKey: const Key('jury_title'),
      titleSize: stageTitleSize(context, [
        tr('Sıradaki aday sensin', 'You are the next candidate'),
      ]),
      text: tr(
        'Sessiz bir yerde ayakta dur. İçeride jüriden iki kişi var, ikisi de kurgusal.',
        'Stand somewhere quiet. Two members of the jury are inside, both fictional.',
      ),
      minScene: compactStage(context) ? 150 : 200,
      scene: const JuryDoor(),
    ),
    below: [
      ResultRule(
        tr(
          'Puan yok, sesin saklanmaz. Mikrofon yalnız piyanoya cevap verirken açılır.',
          'No mark, and your voice is not kept. The microphone opens only while you answer the piano.',
        ),
      ),
      ResultRule(
        tr(
          'İki, üç ve dört ses bu sınavda yok: piyano kayıtları bekleniyor.',
          'Two, three and four notes are not in this exam yet: the piano recordings are awaited.',
        ),
        textKey: const Key('jury_chords_wait'),
      ),
    ],
  );

  List<Widget> _doorActions() => [
    BigButton(
      key: const Key('jury_enter'),
      label: tr('İçeri gir', 'Go in'),
      icon: Ic.arrowRight,
      onPressed: _jury.entering ? null : () => unawaited(_jury.enter()),
    ),
  ];

  // ---- In the room ----

  static String get _go => tr('Sıra sende', 'Your turn');
  static String get _micOff => tr('Mikrofon kapalı', 'Microphone off');

  /// Headline and the line under it on the learner's turn.
  (String, String) _turnWords(JuryTurn turn) => switch (turn) {
    JuryTurn.sayName => (tr('Adını söyle', 'Say your name'), ''),
    JuryTurn.getReady => (
      tr('Hazır olunca başla', 'Start when you are ready'),
      tr('Acele etme, bir nefes al.', 'Take your time, take a breath.'),
    ),
    JuryTurn.singNote => (
      _go,
      tr('“Na” ile aynı sesi söyle', 'Sing the same note on “na”'),
    ),
    JuryTurn.singMelody => (
      _go,
      tr('Aynı ezgiyi söyle', 'Sing the same melody'),
    ),
    JuryTurn.clap => (_go, tr('Aynı ritmi alkışla', 'Clap the same rhythm')),
    JuryTurn.sayPiece => (tr('Eserinin adını söyle', 'Name your piece'), ''),
    JuryTurn.singPiece => (
      tr('Eserini söyle', 'Sing your piece'),
      tr('Yanlış yapsan da durma', 'Keep going even after a slip'),
    ),
    JuryTurn.singScale => (
      _go,
      tr('Duyduğun gibi, “na” ile', 'As you heard it, on “na”'),
    ),
    JuryTurn.singLower => (
      tr('Daha pesten söyle', 'Sing it lower'),
      tr('Rahat ettiğin yerden başla', 'Begin where it is comfortable'),
    ),
  };

  /// Who has the word, the headline, and the line under it.
  (String, String, String) _roomWords() {
    final step = _jury.step;
    switch (_jury.phase) {
      case JuryPhase.speaking:
        final line = _jury.line;
        return line == null
            ? (_micOff, '', '')
            : (line.speaker.title, line.words, '');
      case JuryPhase.playing:
        return (_micOff, tr('Dinle', 'Listen'), '');
      case JuryPhase.handover when step.sound != null:
        return (_micOff, tr('Hazırlan', 'Get ready'), '');
      case JuryPhase.soundFailed:
        return (
          _micOff,
          tr('Piyano duyulamadı', 'The piano could not be heard'),
          tr(
            'Yeniden çalalım; tekrar hakkın eksilmez.',
            'Let us play it again; it does not use your repeat.',
          ),
        );
      case JuryPhase.paused:
        return (
          _micOff,
          tr('Sınav durdu', 'The exam is paused'),
          _jury.micCleanupFailed
              ? tr(
                  'Mikrofonun kapandığı doğrulanamadı. Sınavdan çıkıp yeniden aç.',
                  'The microphone could not be closed. Exit and reopen the exam.',
                )
              : _jury.pianoCleanupFailed
              ? tr(
                  'Piyanonun durduğu doğrulanamadı. Sınavdan çıkıp yeniden aç.',
                  'The piano could not be stopped. Exit and reopen the exam.',
                )
              : tr(
                  'Devam edince aynı yerden sürer; soru baştan sorulur.',
                  'It goes on from the same place; the question is asked afresh.',
                ),
        );
      case _:
        final (title, text) = _turnWords(step.turn!);
        return (
          _jury.micOpen ? tr('Mikrofon açık', 'Microphone on') : _micOff,
          title,
          text,
        );
    }
  }

  // The piano is only heard: nobody is seen playing it.
  (JurorPose, JurorPose) _poses() => switch (_jury.phase) {
    JuryPhase.speaking => switch (_jury.line?.speaker) {
      Juror.greeter => (JurorPose.speaking, JurorPose.listening),
      Juror.pianist => (JurorPose.listening, JurorPose.speaking),
      null => (JurorPose.listening, JurorPose.listening),
    },
    // They write on every answer alike: it is no sign of a slip.
    JuryPhase.turn when _jury.step.turn != JuryTurn.getReady => (
      JurorPose.writing,
      JurorPose.listening,
    ),
    _ => (JurorPose.listening, JurorPose.listening),
  };

  Widget _room() {
    final (caps, title, text) = _roomWords();
    final (greeter, pianist) = _poses();
    final size = stageTitleSize(context, [
      title,
      for (final l in JuryLine.values) l.words,
    ], most: 21);
    return StagePage(
      stage: SingerNight(
        on: _jury.micOpen,
        child: JellyStage(
          caps: caps,
          capsKey: const Key('jury_caps'),
          capsColor: _jury.micOpen
              ? StageTone.exam.of(dark: TC.isDark).action!
              : Colors.white,
          title: title,
          titleKey: const Key('jury_title'),
          titleSize: size,
          // The jurors stay where they are whatever is said over them.
          wordsHeight: largeText(context) ? 0 : _wordsHeight(size),
          text: text,
          textKey: const Key('jury_text'),
          minScene: compactStage(context) ? 130 : 230,
          scene: JuryRoom(
            line: _jury.line,
            greeter: greeter,
            pianist: pianist,
            moving: _jury.phase != JuryPhase.paused,
          ),
          band: MicBand(open: _jury.micOpen, level: _jury.level),
        ),
      ),
    );
  }

  /// Room for whoever speaks and the longest thing the jury says.
  double _wordsHeight(double titleSize) {
    final base = DefaultTextStyle.of(context).style;
    final width = MediaQuery.sizeOf(context).width - 2 * 16 - 2 * 18;
    double heightOf(String words, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: words, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: width);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final title = TT.h2.copyWith(fontSize: titleSize);
    return heightOf(Juror.greeter.title, TT.small) +
        [
          for (final l in JuryLine.values) heightOf(l.words, title),
        ].reduce(math.max);
  }

  List<Widget> _roomActions() {
    final turn = _jury.step.turn;
    final (Widget main, Widget? second) = switch (_jury.phase) {
      JuryPhase.speaking => (
        BigButton(
          key: const Key('jury_skip'),
          label: tr('Geç', 'Skip'),
          color: TC.card,
          onPressed: _jury.next,
        ),
        null,
      ),
      JuryPhase.playing || JuryPhase.handover => (
        BigButton(
          key: const Key('jury_wait'),
          label: _jury.phase == JuryPhase.playing
              ? tr('Çalıyor…', 'Playing…')
              : tr('Hazırlan…', 'Get ready…'),
          onPressed: null,
        ),
        null,
      ),
      JuryPhase.soundFailed => (
        BigButton(
          key: const Key('jury_play_again'),
          label: tr('Yeniden çal', 'Play it again'),
          icon: Ic.rotateCcw,
          onPressed: _jury.again,
        ),
        TextLink(
          tr('Bu soruyu geç', 'Skip this question'),
          key: const Key('jury_skip_question'),
          onTap: _jury.next,
        ),
      ),
      JuryPhase.paused
          when _jury.micCleanupFailed || _jury.pianoCleanupFailed =>
        (
          BigButton(label: tr('Sınav durdu', 'Exam stopped'), onPressed: null),
          null,
        ),
      JuryPhase.paused => (
        BigButton(
          key: const Key('jury_resume'),
          label: tr('Devam et', 'Go on'),
          onPressed: () => unawaited(_jury.resume()),
        ),
        _jury.micAllowed
            ? TextLink(
                tr('Mikrofonsuz devam et', 'Go on without the microphone'),
                key: const Key('jury_resume_no_mic'),
                onTap: () => unawaited(_jury.resume(withMic: false)),
              )
            : null,
      ),
      _ => (
        BigButton(
          key: const Key('jury_done'),
          label: switch (turn) {
            JuryTurn.getReady => tr('Hazırım', 'I am ready'),
            JuryTurn.sayName ||
            JuryTurn.sayPiece => tr('Söyledim', 'I said it'),
            _ => tr('Bitirdim', 'I am done'),
          },
          onPressed: _jury.next,
        ),
        _jury.canRepeat
            ? TextLink(
                tr(
                  'Tekrar rica edebilir miyim?',
                  'May I hear it again, please?',
                ),
                key: const Key('jury_again'),
                onTap: _jury.again,
              )
            : null,
      ),
    };
    return [
      main,
      // Holds its room, so the stage keeps its size.
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: second,
      ),
    ];
  }

  // ---- Afterwards ----

  Widget _summary() {
    final n = _jury.repeats;
    return ResultBody(
      stage: ResultStage(
        title: tr('Sınavın bitti', 'Your exam is over'),
        titleKey: const Key('jury_summary'),
        text: [
          if (n > 0)
            tr(
              '$n kez tekrar istedin.',
              n == 1
                  ? 'You asked to hear it again once.'
                  : 'You asked to hear it again $n times.',
            ),
          tr('Bu bir puan değildir.', 'This is not a mark.'),
        ].join(' '),
        mascot: MascotState.progress,
      ),
      below: [
        const SizedBox(height: 14),
        Text(
          tr('Zorlandığın bölümü işaretle', 'Tick what was hard'),
          style: TT.section,
        ),
        const SizedBox(height: 8),
        RowGroup(
          children: [
            for (final s in JurySection.asked)
              _SectionRow(
                section: s,
                gone: _jury.gone.contains(s),
                answered: _jury.answered.contains(s),
                hard: _hard.contains(s),
                onHard: () => setState(
                  () => _hard.contains(s) ? _hard.remove(s) : _hard.add(s),
                ),
              ),
          ],
        ),
        if (_jury.gone.any(
          (s) => JurySection.asked.contains(s) && !_jury.answered.contains(s),
        ))
          ResultRule(
            tr(
              '“Soruldu”: cevabın olup olmadığı anlaşılamadı. Mikrofon kapalıydı, ses seçilemedi ya da eser çok kısa sürdü.',
              '“Asked”: it is not known whether you answered. The microphone was off, no answer could be made out, or the piece was very short.',
            ),
            textKey: const Key('jury_asked_note'),
          ),
        // The first one is the page's main button.
        if (_ticked.length > 1) ...[
          const SizedBox(height: 14),
          Text(
            tr('Sonra bunları çalış', 'Then practise these'),
            style: TT.section,
          ),
          for (final s in _ticked.skip(1)) ...[
            const SizedBox(height: 8),
            _practice(s),
          ],
        ],
        ResultRule(
          tr(
            'Taslak: sorular eğitimci onayı bekliyor. İşaretlerin saklanmaz.',
            'Draft: the questions await educator approval. Your ticks are not kept.',
          ),
        ),
      ],
    );
  }

  /// What was hard, in the exam's order.
  List<JurySection> get _ticked => [
    for (final s in JurySection.asked)
      if (_hard.contains(s)) s,
  ];

  Widget _practice(JurySection section, {bool main = false}) {
    final (String label, Widget screen, bool device) = switch (section) {
      JurySection.melody => (
        tr('Ezgi tekrarını çalış', 'Practise melody echo'),
        const MelodyEchoScreen(),
        true,
      ),
      JurySection.rhythm => (
        tr('Ritmi çalış', 'Practise rhythm'),
        const ClapRhythmScreen(),
        false,
      ),
      JurySection.piece => (
        tr('Eserini baştan söyle', 'Sing your piece again'),
        const PieceStationScreen(),
        false,
      ),
      JurySection.range => (
        tr('Sesini ısındır', 'Warm up your voice'),
        const WarmUpScreen(),
        false,
      ),
      _ => (
        tr('Tek sesi çalış', 'Practise single notes'),
        SingNoteStationScreen(category: tr('Çalışma', 'Practice')),
        true,
      ),
    };
    final key = Key('jury_practise_${section.name}');
    final onPressed = _restarting || _restartFailed
        ? null
        : () => unawaited(
            _afterShutdown(
              () => pushExercise(context, screen, deviceOnly: device),
            ),
          );
    return main
        ? BigButton(
            key: key,
            label: label,
            icon: Ic.arrowRight,
            onPressed: onPressed,
          )
        : SoftButton(key: key, label: label, onPressed: onPressed);
  }

  List<Widget> _summaryActions() => [
    if (_ticked.firstOrNull case final first?) ...[
      _practice(first, main: true),
      TextLink(
        tr('Kapat', 'Close'),
        key: const Key('jury_close'),
        onTap: () => Navigator.of(context).pop(),
      ),
    ] else
      BigButton(
        key: const Key('jury_close'),
        label: tr('Kapat', 'Close'),
        onPressed: () => Navigator.of(context).pop(),
      ),
    if (_restarting)
      Text(tr('Ses kaynakları kapatılıyor…', 'Closing audio resources…'))
    else if (_restartFailed)
      Text(
        tr(
          'Ses kaynakları kapatılamadı. Sınavdan çıkıp yeniden aç.',
          'Audio resources could not be closed. Exit and reopen the exam.',
        ),
      )
    else
      TextLink(
        tr('Yeniden gir', 'Go in again'),
        key: const Key('jury_over'),
        onTap: () => unawaited(_startOver()),
      ),
  ];
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({
    required this.section,
    required this.gone,
    required this.answered,
    required this.hard,
    required this.onHard,
  });
  final JurySection section;
  final bool gone, answered, hard;
  final VoidCallback onHard;

  @override
  Widget build(BuildContext context) {
    final colors = StageTheme.of(context);
    final label = tr('Zorlandım', 'It was hard');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
      child: SizedBox(
        width: double.infinity,
        // Large text drops the button under the words.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(section.title, style: TT.title),
                Text(
                  section == JurySection.chords
                      ? tr(
                          'Piyano kayıtları bekleniyor',
                          'Awaiting piano recordings',
                        )
                      : answered
                      ? tr('Yapıldı', 'Done')
                      : gone
                      ? tr('Soruldu', 'Asked')
                      : tr('Atlandı', 'Skipped'),
                  style: answered
                      ? TT.small.copyWith(
                          color: StageTone.done(dark: TC.isDark),
                          fontWeight: FontWeight.w700,
                        )
                      : TT.small,
                ),
              ],
            ),
            if (gone)
              Semantics(
                container: true,
                button: true,
                enabled: true,
                toggled: hard,
                label: '${section.title}: $label',
                onTap: onHard,
                excludeSemantics: true,
                child: TextButton.icon(
                  key: Key('jury_hard_${section.name}'),
                  onPressed: () {
                    tapHaptic(context);
                    onHard();
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: hard ? colors.field : colors.soft,
                    foregroundColor: hard ? Colors.white : colors.ink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: hard ? const Icon(Ic.check, size: 16) : null,
                  label: Text(label),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
