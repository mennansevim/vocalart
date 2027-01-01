import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/resonia_theme.dart';
import '../../../domain/lang.dart';
import '../../app/scope.dart';
import '../../koro/clap_rhythm.dart';
import '../../koro/exercise_catalog.dart' show pushExercise;
import '../../koro/melody_echo.dart';
import '../../koro/melody_echo_levels.dart';
import '../../koro/range_ladder.dart' show RangeBounds;
import '../../prepare/warm_up_screen.dart';
import '../../sing/sing_note_station_screen.dart';
import '../../domain/music.dart' show NoteNotation;
import '../../ui/exercise_header.dart';
import '../../ui/exercise_page.dart';
import '../../ui/kit.dart';
import '../../ui/mascot_catalog.dart';
import '../../ui/result_stage.dart';
import '../../ui/screen_awake.dart';
import '../../ui/round_streak.dart' show ratioPercent;
import '../exam_history.dart';
import '../exam_progress.dart';
import '../exam_share.dart';
import '../mock_exam_screen.dart' show PieceStationScreen;
import 'jury_controller.dart';
import 'jury_ear.dart';
import 'jury_film.dart';
import 'jury_lines.dart';
import 'jury_listen.dart';
import 'jury_marks.dart';
import 'jury_music.dart';
import 'jury_notes.dart';
import 'jury_player.dart';
import 'jury_result_chart.dart';
import 'jury_result_view.dart';
import 'jury_scene.dart';
import 'jury_steps.dart';

/// A whole sitting in front of two jurors, from the door to the summary
/// (SINAV-JURI-01). The jury praises an answer that was right throughout and
/// says nothing about a slip; at the end the learner reads their notes, a
/// trial measurement, and can listen to the answers they speak of. No XP.
/// What is kept: which questions were asked, so that the next sitting asks
/// other ones, and the percentages of the last three exams.
class JuryExamScreen extends StatefulWidget {
  const JuryExamScreen({
    super.key,
    this.onFinished,
    this.ear,
    this.piano,
    this.film,
    this.music,
    this.random,
    this.measure = readJuryAnswerApart,
  });

  /// Called when a sitting reaches its summary, with the parts that were
  /// answered ([JuryController.answered]).
  final ValueChanged<Set<JurySection>>? onFinished;

  /// The phone's own when null.
  final JuryEar Function()? ear;
  final JuryPiano? piano;
  final JuryFilm Function()? film;
  final JuryMusic Function()? music;
  final math.Random? random;
  final JuryReader measure;

  @override
  State<JuryExamScreen> createState() => _JuryExamScreenState();
}

class _JuryExamScreenState extends State<JuryExamScreen>
    with WidgetsBindingObserver {
  JuryController? _controller;
  JuryController get _jury => _controller!;
  JuryPlayer? _player;
  JuryListening? _listening;
  JuryPhase _seen = JuryPhase.door;
  bool _restarting = false, _restartFailed = false;

  /// Whether this sitting's result has been looked at for keeping.
  bool _settled = false;

  /// What was kept of this sitting; null without an overall percentage. It
  /// is also what "Yayınla" shares, never an older exam.
  ExamRecord? _record;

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

  /// [octave]: where the piano found this voice in the sitting before.
  JuryController _newSitting({int octave = 0}) {
    final scope = TrainerScope.read(context);
    final store = scope.store;
    final (low, high) = echoRange(store.koroRange, store.part);
    final random = widget.random ?? math.Random();
    final reader = MediaQuery.accessibleNavigationOf(context);
    return JuryController(
      steps: buildJurySteps(
        (low + 12 * octave, high + 12 * octave),
        random,
        asked: store.examAsked,
      ),
      octave: octave,
      firstPraise: random.nextInt(JuryLine.praises.length),
      piano: widget.piano ?? TrainerJuryPiano(scope.audio),
      ear: widget.ear?.call() ?? MicJuryEar(),
      film:
          widget.film?.call() ??
          (_player = JuryPlayer(
            // An English reader hears the words from the screen reader.
            muted: Lang.en && reader,
            still: ResoniaMotion.reduced(context),
          )),
      music:
          widget.music?.call() ??
          // The same switch as the greeting at launch.
          (scope.liveAudio && store.welcomeSound && !reader
              ? DoorMusic()
              : const NoJuryMusic()),
      measure: widget.measure,
    )..addListener(_changed);
  }

  void _changed() {
    if (!mounted) return;
    final phase = _jury.phase;
    if (phase != _seen &&
        phase == JuryPhase.handover &&
        _jury.step.sound != null) {
      // Felt before the microphone opens, never while it is on.
      if (ResoniaHapticsScope.enabled(context)) HapticFeedback.heavyImpact();
      // The question has been heard: later sittings ask other ones first.
      if (_jury.step.questionId case final id?) {
        TrainerScope.read(context).store.noteExamAsked(id);
      }
    }
    if (phase != _seen && phase == JuryPhase.summary) {
      widget.onFinished?.call(_jury.answered);
    }
    _seen = phase;
    if (phase == JuryPhase.summary && !_jury.measuring && !_settled) {
      _settled = true;
      _keep();
    }
    setState(() {});
  }

  /// Adds this exam to the last ones. Without an overall percentage there is
  /// nothing to compare: it is left out, never counted as nought.
  void _keep() {
    final result = JuryResult(_jury.steps, _jury.readings);
    final overall = result.overall;
    if (overall == null) return;
    int part(JurySection s) => ratioPercent(result.sections[s]!.ratio!);
    final store = TrainerScope.read(context).store;
    final record = _record = ExamRecord(
      at: store.now,
      overall: ratioPercent(overall),
      singleTone: part(JurySection.singleTone),
      melody: part(JurySection.melody),
      rhythm: part(JurySection.rhythm),
    );
    store.addExamResult(record);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _controller?.lifecycle(state);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _listening?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _afterShutdown(VoidCallback action) async {
    if (_restarting || _restartFailed) return;
    _listening?.stop();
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
    _listening?.dispose();
    _listening = null;
    setState(() {
      _hard.clear();
      _settled = false;
      _record = null;
      _seen = JuryPhase.door;
      _controller = _newSitting(octave: old.octave)
        ..holdLines = MediaQuery.accessibleNavigationOf(context);
    });
    // After the frame that stops showing its level.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  });

  @override
  Widget build(BuildContext context) {
    final phase = _jury.phase;
    if (phase != JuryPhase.summary) {
      return ScreenAwake(
        on: phase != JuryPhase.door,
        child: JuryScene(
          jury: _jury,
          player: _player,
          onInfo: _info,
          notation: TrainerScope.of(context).store.notation,
        ),
      );
    }
    final name = tr('Jüri karşısında', 'In front of the jury');
    return ExercisePage(
      tone: StageTone.exam,
      header: ExerciseHeader(
        category: tr('Deneme sınavı', 'Mock exam'),
        title: name,
        chips: [
          ExerciseChip(
            tr('Taslak', 'Draft'),
            key: const Key('jury_draft_label'),
            warn: true,
          ),
        ],
        onInfo: _info,
      ),
      body: _summary(),
      pinned: [StageActions(_summaryActions())],
    );
  }

  void _info() => showExerciseInfoSheet(
    context,
    title: tr('Bu sınav hakkında', 'About this exam'),
    paragraphs: [
      tr(
        'Gerçek sınavın akışını prova edersin. Bir cevabın baştan sona doğruysa jüri bunu hemen söyler; yanlışta bir şey demez. Tek seslerin ardından ses genişliğine bakılır: piyano birer ses çalar, önce başlangıç notasından adım adım yukarı çıkar, sonra aynı yerden aşağı iner; söyleyemediğin seste sus ya da “Sınırım bu”ya bas. O sırada söylediğin nota ve hedefe yakınlığı ekranda canlı görünür; bu bir yol göstericidir, sonuca sesinin bütünü ayrıca ölçülerek yazılır. Ezgi ve ritim üç seviyede sorulur, giderek uzar. Eserin en sona kalır. Notlarını sınav bitince okursun.',
        'You rehearse how a real exam goes. When all of an answer is right the jury says so at once; about a slip they say nothing. After the single notes comes your vocal range: the piano plays one note at a time, first going up, then down; at a note you cannot sing, stay silent or tap “That is my limit”. Meanwhile the screen shows live which note you sing and how close it is; that is a guide, the result is measured apart from all of your answer. Melody and rhythm come in three levels, each longer than the last. Your piece comes last. You read their notes when the exam is over.',
      ),
      tr(
        'Mikrofon kapıdaki denemede ve sıra sendeyken açılır; jüri konuşurken, piyano çalarken ve kapıdaki müzikte kapalıdır. Adını ve eserinin adını söylerken yalnız ses düzeyine bakılır; söylediğin ölçülmez, sıran bitince silinir. Sesin telefonda ölçülür, hiçbir yere gönderilmez. Piyanoya verdiğin cevaplar, sonuçta dinleyebilmen için sonucu kapatana kadar telefonda tutulur, sonra silinir. Son üç sınavın yüzdeleri, gelişimini görebilmen için telefonda kalır. Sonucun ancak sen “Yayınla”dan paylaşırsan telefondan çıkar; ses kaydın paylaşılmaz.',
        'The microphone opens for the test at the door and on your turn; it is off while the jury speaks, the piano plays and the music at the door sounds. While you say your name and the name of the piece only the loudness is looked at; what you say is not measured and is deleted when your turn ends. Your voice is measured on the phone and not sent anywhere. Your answers to the piano stay on the phone until you close the result, so you can listen to them there; then they are deleted. The percentages of your last three exams stay on the phone so that you can follow your progress. Your result leaves the phone only if you share it with “Publish”; your recordings are never shared.',
      ),
      tr(
        'Sonuç bir denemedir: gerçek seslerle henüz doğrulanmadı. Sınav kararı yerine geçmez.',
        'The result is a trial: it has not been checked with real voices yet. It does not stand for an exam decision.',
      ),
      tr(
        'Jüri üyeleri kurgusaldır. Görüntüleri ve sesleri yapay zekâ ile üretildi; sınav sırasında yapay zekâ çalışmaz. Notları, ölçülen değerlerden kurallarla yazılır.',
        'The members of the jury are fictional. Their pictures and voices were made with AI; no AI runs during the exam. The notes are written by rules from what was measured.',
      ),
      tr(
        'Taslak içerik: sorular ve sıra eğitimci onayı bekliyor. Sınavlar okuldan okula değişir.',
        'Draft content: the questions and their order await educator approval. Exams differ from school to school.',
      ),
    ],
  );

  // ---- Afterwards ----

  Widget _summary() {
    final result = JuryResult(_jury.steps, _jury.readings);
    final waiting = _jury.measuring;
    final store = TrainerScope.of(context).store;
    final notation = store.notation;
    final notes = juryNotes(
      result,
      notation: notation,
      repeats: _jury.repeats,
      unheard: _jury.unheard,
      pieceCut: _jury.pieceCut,
      replays: _jury.replays,
      octave: _jury.octave,
    );
    return ResultBody(
      stage: !waiting && JuryResultStage.draws(notes)
          ? JuryResultStage(notes: notes, notation: notation)
          : ResultStage(
              title: tr('Sınavın bitti', 'Your exam is over'),
              titleKey: const Key('jury_summary'),
              measured: false,
              text: waiting
                  ? tr(
                      'Cevapların ölçülüyor…',
                      'Your answers are being measured…',
                    )
                  : notes.opening.join(' '),
              textKey: const Key('jury_result_text'),
              mascot: MascotState.progress,
            ),
      below: [
        if (!waiting) ...[
          if (_record case final record?)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SoftButton(
                key: const Key('jury_publish'),
                label: tr('Yayınla', 'Publish'),
                onPressed: _restarting || _restartFailed
                    ? null
                    : () => _publish(
                        record,
                        notes.cards[JurySection.range]?.range?.bounds,
                      ),
              ),
            ),
          if (store.examResults.isNotEmpty)
            ExamProgressCard(
              store.examResults,
              key: const Key('jury_progress'),
              missing: _record == null,
            ),
          for (final s in JurySection.asked)
            JuryNoteCard(
              key: Key('jury_note_${s.name}'),
              note: notes.cards[s] ?? JuryNote(s),
              gone: _jury.gone.contains(s),
              hard: _hard.contains(s),
              notation: notation,
              listen: _listen(s, notation),
              onHard: () => setState(
                () => _hard.contains(s) ? _hard.remove(s) : _hard.add(s),
              ),
            ),
          if (notes.conduct.isNotEmpty)
            JuryConductCard(notes.conduct, key: const Key('jury_conduct')),
        ],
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
        if (!waiting &&
            (result.measured > 0 ||
                result.piece != null ||
                result.range != null))
          ResultRule(
            tr(
              'Notlar otomatik ölçümden yazıldı; gerçek seslerle ve bir eğitimciyle henüz denetlenmedi. Nota, ±50 sent içinde ve kendi oktavında olunca doğru sayılır (sent, yarım sesin yüzde biri). Ses genişliğinde sınır, ses aralığı testindeki gibi ±40 senttir. Genel yüzde; tek ses, ezgi ve ritmin ortalamasıdır.',
              'The notes were written from automatic measurement and have not been checked with real voices or an educator yet. A note is right within ±50 cents and in its own octave (a cent is a hundredth of a semitone). For the vocal range the bound is ±40 cents, as in the range test. The overall percentage is the mean of single notes, melody and rhythm.',
            ),
            textKey: const Key('jury_percent_note'),
          ),
        ResultRule(
          tr(
            'Tını, diksiyon, yorum ve duruş ölçülmez; onları öğretmenin değerlendirir. Taslak: sorular eğitimci onayı bekliyor. Ses kayıtların, jürinin notları ve işaretlerin sen çıkınca silinir; yalnız son üç sınavın yüzdeleri telefonda kalır. “Yayınla”dan paylaştığın sonuç, paylaştığın yerde kalır.',
            'Tone, diction, interpretation and posture are not measured; your teacher judges those. Draft: the questions await educator approval. Your recordings, the jury’s notes and your ticks are deleted when you leave; only the percentages of the last three exams stay on the phone. A result you shared with “Publish” stays where you shared it.',
          ),
        ),
      ],
    );
  }

  void _publish(ExamRecord record, RangeBounds? range) {
    _listening?.stop();
    unawaited(
      showExamShareSheet(
        context,
        record: record,
        range: range,
        notation: TrainerScope.read(context).store.notation,
      ),
    );
  }

  /// The questions of [section] beside what was heard of their answers.
  Widget? _listen(JurySection section, NoteNotation notation) {
    final asked = [
      for (final (i, step) in _jury.steps.indexed)
        if (step.section == section && step.sound != null) (i, step),
    ];
    final answers = <JuryAnswer>[], titles = <String>[];
    for (final (n, (i, step)) in asked.indexed) {
      final heard = _jury.answers[i];
      if (heard == null) continue;
      final mark = _jury.readings[i];
      answers.add(JuryAnswer(i, step, heard, mark is JuryMark ? mark : null));
      titles.add(juryQuestion(section, n, asked.length));
    }
    if (answers.isEmpty) return null;
    return JuryListen(
      key: Key('jury_listen_${section.name}'),
      answers: answers,
      titles: titles,
      listening: _listening ??= JuryListening(TrainerScope.read(context).audio),
      notation: notation,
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
