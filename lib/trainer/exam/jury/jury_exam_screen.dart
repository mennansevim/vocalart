import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/resonia_theme.dart';
import '../../../app/ui/stage_tone.dart';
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
import 'jury_report.dart';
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

  /// The part of the report on screen; null is the summary.
  JurySection? _part;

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
      _part = null;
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
    return _report();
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

  /// The report: a summary, and a page for every part (SINAV-RAPOR-01).
  /// Nothing to scroll through on the way to any of them.
  Widget _report() {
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
    final part = waiting ? null : _part;
    final record = _record;
    return PopScope(
      canPop: part == null,
      onPopInvokedWithResult: (gone, _) {
        if (!gone) _open(null);
      },
      child: ExercisePage(
        tone: StageTone.exam,
        header: ExerciseHeader(
          title: tr('Jüri raporu', 'Jury report'),
          backKey: Key(part == null ? 'jury_close' : 'jury_back'),
          backLabel: part == null
              ? tr('Kapat', 'Close')
              : tr('Özete dön', 'Back to the summary'),
          onBack: part == null
              ? () => Navigator.of(context).pop()
              : () => _open(null),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Leaves the title its room in large type.
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.15,
                child: ExerciseChip(
                  tr('Taslak', 'Draft'),
                  key: const Key('jury_draft_label'),
                  warn: true,
                ),
              ),
              if (part == null && record != null)
                IconButton(
                  key: const Key('jury_publish'),
                  tooltip: tr('Yayınla', 'Publish'),
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  onPressed: _restarting || _restartFailed
                      ? null
                      : () => _publish(
                          record,
                          notes.cards[JurySection.range]?.range?.bounds,
                        ),
                  icon: Icon(
                    Ic.share2,
                    size: 20,
                    color: StageTone.exam.of(dark: TC.isDark).ink,
                  ),
                ),
            ],
          ),
          onInfo: () => _measured(notes),
        ),
        body: part == null
            ? _summary(notes, waiting, store.examResults)
            : Column(
                children: [
                  JuryPartStrip(notes: notes, open: part, onOpen: _open),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(part),
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                      child: _partPage(notes, part, notation),
                    ),
                  ),
                ],
              ),
        pinned: [
          StageActions(
            part == null
                ? _summaryActions(waiting ? null : notes.weakest)
                : [_practice(part), ?_shutdownWords()],
          ),
        ],
      ),
    );
  }

  void _open(JurySection? part) {
    _listening?.stop();
    setState(() => _part = part);
  }

  Widget _summary(JuryNotes notes, bool waiting, List<ExamRecord> records) =>
      ResultBody(
        stage: !waiting && JuryResultStage.draws(notes)
            ? JuryResultStage(notes: notes)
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
            JuryPartList(
              notes: notes,
              notation: TrainerScope.of(context).store.notation,
              onOpen: _open,
            ),
            if (records.isNotEmpty)
              JuryHistoryRow(
                records,
                key: const Key('jury_history'),
                onTap: () => _sheet(
                  ExamProgressCard(
                    records,
                    key: const Key('jury_progress'),
                    missing: _record == null,
                  ),
                ),
              ),
          ],
        ],
      );

  Future<void> _sheet(Widget child) {
    final colors = StageTone.exam.of(dark: TC.isDark);
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.page,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => StageTheme(
        colors: colors,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: child,
          ),
        ),
      ),
    );
  }

  /// How the numbers came about, and how the learner was in the exam.
  void _measured(JuryNotes notes) {
    Widget words(String text, {Key? key}) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        text,
        key: key,
        style: TT.body.copyWith(color: TC.ink),
      ),
    );
    Widget title(String text) =>
        Semantics(header: true, child: Text(text, style: TT.h3));
    unawaited(
      _sheet(
        Column(
          key: const Key('jury_measured'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            JuryCard(
              children: [
                title(tr('Nasıl ölçüldü?', 'How was it measured?')),
                if (JuryResultStage.draws(notes))
                  words(
                    tr(
                      'Notlar otomatik ölçümden yazıldı; gerçek seslerle ve bir eğitimciyle henüz denetlenmedi. Nota, ±50 sent içinde ve kendi oktavında olunca doğru sayılır (sent, yarım sesin yüzde biri). Ses genişliğinde sınır, ses aralığı testindeki gibi ±40 senttir. Genel yüzde; tek ses, ezgi ve ritmin ortalamasıdır.',
                      'The notes were written from automatic measurement and have not been checked with real voices or an educator yet. A note is right within ±50 cents and in its own octave (a cent is a hundredth of a semitone). For the vocal range the bound is ±40 cents, as in the range test. The overall percentage is the mean of single notes, melody and rhythm.',
                    ),
                    key: const Key('jury_percent_note'),
                  ),
                words(
                  tr(
                    'Tını, diksiyon, yorum ve duruş ölçülmez; onları öğretmenin değerlendirir. İki, üç ve dört ses piyano kayıtlarını bekliyor, değerlendirilmedi. Taslak: sorular eğitimci onayı bekliyor.',
                    'Tone, diction, interpretation and posture are not measured; your teacher judges those. Two, three and four notes await their piano recordings and were not assessed. Draft: the questions await educator approval.',
                  ),
                ),
                words(
                  tr(
                    'Ses kayıtların ve jürinin notları sen çıkınca silinir; yalnız son üç sınavın yüzdeleri telefonda kalır. “Yayınla”dan paylaştığın sonuç, paylaştığın yerde kalır.',
                    'Your recordings and the jury’s notes are deleted when you leave; only the percentages of the last three exams stay on the phone. A result you shared with “Publish” stays where you shared it.',
                  ),
                ),
              ],
            ),
            if (notes.conduct.isNotEmpty)
              JuryCard(
                key: const Key('jury_conduct'),
                children: [
                  title(tr('Sınav içindeki halin', 'How you were in the exam')),
                  words(notes.conduct.join(' ')),
                ],
              ),
          ],
        ),
      ),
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

  /// The page of [section], with what was heard of its answers.
  Widget _partPage(
    JuryNotes notes,
    JurySection section,
    NoteNotation notation,
  ) {
    final asked = [
      for (final (i, step) in _jury.steps.indexed)
        if (step.section == section && step.sound != null) (i, step),
    ];
    final answers = <JuryAnswer>[], titles = <String>[];
    // The climb through the vocal range is no question of its own.
    if (JuryResult.measuredSections.contains(section)) {
      for (final (n, (i, step)) in asked.indexed) {
        final heard = _jury.answers[i];
        if (heard == null) continue;
        final mark = _jury.readings[i];
        answers.add(JuryAnswer(i, step, heard, mark is JuryMark ? mark : null));
        titles.add(juryQuestion(section, n, asked.length));
      }
    }
    return JuryPartPage(
      key: ValueKey(section),
      note: notes.cards[section] ?? JuryNote(section),
      gone: _jury.gone.contains(section),
      notation: notation,
      answers: answers,
      titles: titles,
      listening: answers.isEmpty
          ? null
          : _listening ??= JuryListening(TrainerScope.read(context).audio),
    );
  }

  Widget _practice(JurySection section) {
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
    return BigButton(
      key: key,
      label: label,
      icon: Ic.arrowRight,
      onPressed: onPressed,
    );
  }

  /// The weakest part first; with nothing to work on, another go.
  List<Widget> _summaryActions(JurySection? weakest) {
    final busy = _shutdownWords();
    final over = tr('Yeniden gir', 'Go in again');
    void again() => unawaited(_startOver());
    return [
      if (weakest != null) _practice(weakest),
      if (busy != null)
        busy
      else if (weakest == null)
        BigButton(key: const Key('jury_over'), label: over, onPressed: again)
      else
        TextLink(over, key: const Key('jury_over'), onTap: again),
    ];
  }

  Widget? _shutdownWords() => _restarting
      ? Text(tr('Ses kaynakları kapatılıyor…', 'Closing audio resources…'))
      : _restartFailed
      ? Text(
          tr(
            'Ses kaynakları kapatılamadı. Sınavdan çıkıp yeniden aç.',
            'Audio resources could not be closed. Exit and reopen the exam.',
          ),
        )
      : null;
}
