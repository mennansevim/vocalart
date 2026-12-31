import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/lang.dart';
import '../app/scope.dart';
import '../koro/clap_rhythm.dart';
import '../koro/melody_echo.dart';
import '../prepare/voice_scene.dart';
import '../ui/exercise_header.dart';
import '../ui/exercise_page.dart';
import '../ui/jelly_stage.dart';
import '../ui/kit.dart';
import '../ui/mascot_catalog.dart';
import '../ui/result_stage.dart';
import '../sing/sing_note_station_screen.dart';
import 'exam_plan_view.dart';
import 'exam_progress.dart';
import 'jury/jury_exam_screen.dart';
import 'mock_exam.dart';

/// Conservatory aptitude mock exam: the stations a jury walks through, in
/// order, each opening the existing exercise. It reports which stations were
/// gone through, and shows the last results in front of the jury; it gives no
/// exam mark, because microphone measurement is still experimental and the
/// jury rubric is not decided.
class MockExamScreen extends StatefulWidget {
  const MockExamScreen({super.key});
  @override
  State<MockExamScreen> createState() => _MockExamScreenState();
}

class _MockExamScreenState extends State<MockExamScreen> {
  final _sitting = MockExamSitting();

  /// The melody station's melody, for "practise a hard step" afterwards.
  EchoPlacement? _melody;
  bool _finished = false;

  void _done(ExamStation s) {
    if (!mounted) return;
    setState(() => _sitting.markDone(s));
  }

  /// False, with a word about it, where there is no sound or microphone.
  bool _onDevice() {
    if (TrainerScope.read(context).liveAudio) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            'Bu istasyon yalnız cihazda açılır.',
            'This station opens on a device only.',
          ),
        ),
      ),
    );
    return false;
  }

  /// The whole exam in one go. What was answered there counts as done at the
  /// stations below; the rest stays open.
  void _openJury() {
    if (!_onDevice()) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JuryExamScreen(
          onFinished: (answered) => stationsOf(answered).forEach(_done),
        ),
      ),
    );
  }

  void _open(ExamStation s) {
    if (s.awaitsRecordings) return;
    final needsDevice = s == ExamStation.singleTone || s == ExamStation.melody;
    if (needsDevice && !_onDevice()) return;
    final Widget screen = switch (s) {
      ExamStation.singleTone => SingNoteStationScreen(
        examMode: true,
        onRoundFinished: () => _done(s),
      ),
      ExamStation.melody => MelodyEchoScreen(
        examMode: true,
        onRoundFinished: () => _done(s),
        onPlaced: (p) => _melody = p,
      ),
      ExamStation.rhythm => ClapRhythmScreen(
        examMode: true,
        onRoundFinished: () => _done(s),
      ),
      _ => PieceStationScreen(examMode: true, onFinished: () => _done(s)),
    };
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  StageMark _markOf(ExamStation s) => s.awaitsRecordings
      ? StageMark.closed
      : switch (_sitting.stateOf(s)) {
          ExamStationState.done => StageMark.right,
          ExamStationState.skipped => StageMark.skipped,
          ExamStationState.pending => StageMark.open,
        };

  @override
  Widget build(BuildContext context) {
    const stations = ExamStation.values;
    final results = TrainerScope.of(context).store.examResults;
    final next = _finished ? null : _sitting.next;
    final open = _sitting.open.length;
    final done = _sitting.doneCount;
    final finish = tr('Denemeyi bitir', 'Finish the mock exam');
    void end() => setState(() => _finished = true);
    return ExercisePage(
      tone: StageTone.exam,
      header: ExerciseHeader(
        category: tr('Deneme sınavı', 'Mock exam'),
        title: tr('Konservatuvar denemesi', 'Conservatory mock exam'),
        progress: done / open,
        counter: '$done / $open',
        chips: [ExerciseChip(tr('Taslak', 'Draft'), warn: true)],
      ),
      body: ResultBody(
        stage: ResultStage(
          title: _finished
              ? tr(
                  '$done / $open istasyon yapıldı',
                  '$done / $open stations done',
                )
              : next == null
              ? tr('İstasyonlar bitti', 'No station is left')
              : tr('Jüri karşısında', 'In front of the jury'),
          titleKey: _finished ? const Key('exam_summary') : null,
          text: _finished
              ? tr(
                  'İki, üç ve dört ses istasyonları piyano kayıtları '
                      'eklenince açılır.',
                  'The two, three and four-note stations open once the '
                      'piano recordings are added.',
                )
              : next == null
              ? tr(
                  '$done / $open istasyon yapıldı. Denemeyi bitirebilirsin.',
                  '$done / $open stations done. You can finish the mock exam.',
                )
              : tr(
                  'Kapıdan kapanışa bütün sınav, iki kişilik jüriyle. '
                      'Yaklaşık 5 dakika.',
                  'The whole exam, from the door to the end, with a jury '
                      'of two. About 5 minutes.',
                ),
          mascot: _finished ? MascotState.progress : MascotState.examStart,
          band: StageMarks(
            [for (final s in stations) _markOf(s)],
            current: next == null ? null : stations.indexOf(next),
            // The cards below say each station and its state.
            label: tr(
              '$open istasyondan $done yapıldı',
              '$done of $open stations done',
            ),
          ),
        ),
        below: [
          if (results.isNotEmpty)
            ExamProgressCard(results, key: const Key('exam_progress')),
          const SizedBox(height: 12),
          if (!_finished) ...[
            Text(
              tr('Tek tek istasyonlar', 'One station at a time'),
              style: TT.section,
            ),
            const SizedBox(height: 2),
            Text(
              tr(
                'İstasyonları sırayla yap. Her soruyu en çok bir '
                    'kez daha dinleyebilirsin.',
                'Take the stations in order. You can hear each '
                    'question once more at most.',
              ),
              style: TT.small,
            ),
            const SizedBox(height: 8),
          ],
          for (final (i, s) in stations.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _StationCard(
                number: i + 1,
                station: s,
                state: _sitting.stateOf(s),
                current: s == next,
                onTap: _finished ? null : () => _open(s),
                onSkip: s != next
                    ? null
                    : () => setState(() => _sitting.skip(s)),
              ),
            ),
          if (_finished) ...[
            const SizedBox(height: 6),
            MockExamAfterLinks(melody: _melody),
            const SizedBox(height: 6),
          ],
          ResultRule(
            tr(
              'Yüzdeler sınav notu değildir; mikrofon ölçümleri '
                  'deneyseldir. İstasyonlar yalnız yapıldı diye işaretlenir.',
              'The percentages are no exam mark; microphone measurements '
                  'are experimental. The stations are only ticked as done.',
            ),
          ),
        ],
      ),
      pinned: [
        StageActions([
          // Going in is what the page is for; ending it takes over once
          // every station has been to.
          if (_finished || next == null)
            BigButton(
              key: const Key('exam_finish'),
              label: _finished ? tr('Kapat', 'Close') : finish,
              onPressed: _finished ? () => Navigator.pop(context) : end,
            )
          else
            BigButton(
              key: const Key('exam_jury'),
              label: tr('Jüri karşısına çık', 'Face the jury'),
              icon: Ic.arrowRight,
              onPressed: _openJury,
            ),
          if (!_finished)
            next == null
                ? TextLink(
                    tr('Jüri karşısına çık', 'Face the jury'),
                    key: const Key('exam_jury'),
                    onTap: _openJury,
                  )
                : TextLink(finish, key: const Key('exam_finish'), onTap: end),
        ]),
      ],
    );
  }
}

class _StationCard extends StatelessWidget {
  const _StationCard({
    required this.number,
    required this.station,
    required this.state,
    required this.current,
    required this.onTap,
    required this.onSkip,
  });
  final int number;
  final ExamStation station;
  final ExamStationState state;
  final bool current;
  final VoidCallback? onTap;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final closed = station.awaitsRecordings;
    final (soft, ink) = familyTint(StageTone.exam);
    final (tag, color) = closed
        ? (tr('Kayıt bekleniyor', 'Awaiting recordings'), TC.muted)
        : switch (state) {
            ExamStationState.done => (
              tr('Yapıldı', 'Done'),
              StageTone.done(dark: TC.isDark),
            ),
            ExamStationState.skipped => (tr('Atlandı', 'Skipped'), TC.warn),
            ExamStationState.pending =>
              current
                  ? (tr('Sıradaki', 'Next'), ink)
                  : (tr('Bekliyor', 'Waiting'), TC.muted),
          };
    return AppCard(
      key: Key('exam_${station.name}'),
      border: current ? ink : TC.line,
      color: current ? soft : TC.card,
      onTap: closed ? null : onTap,
      child: Opacity(
        opacity: closed ? 0.6 : 1,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 26, child: Text('$number', style: TT.h2)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(station.title, style: TT.title),
                  const SizedBox(height: 2),
                  Text(station.detail, style: TT.small),
                  const SizedBox(height: 8),
                  // Large text drops "Atla" under the tag.
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Tag(tag, color: color),
                        if (onSkip != null)
                          TextButton(
                            key: Key('exam_skip_${station.name}'),
                            onPressed: onSkip,
                            style: TextButton.styleFrom(foregroundColor: ink),
                            child: Text(tr('Atla', 'Skip')),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Prepared-piece station: the student sings unaccompanied while a clock
/// runs, then ticks what they noticed. A self-report; nothing is recorded,
/// measured or scored.
class PieceStationScreen extends StatefulWidget {
  const PieceStationScreen({super.key, this.examMode = false, this.onFinished});

  /// At the exam's station, in its colours.
  final bool examMode;
  final VoidCallback? onFinished;
  @override
  State<PieceStationScreen> createState() => _PieceStationScreenState();
}

class _PieceStationScreenState extends State<PieceStationScreen> {
  final _clock = Stopwatch();
  Timer? _tick;
  bool _sung = false;
  final _checks = <int>{};

  StageTone get _tone => widget.examMode ? StageTone.exam : StageTone.voice;

  static List<String> get _items => [
    tr('Baştan sona durmadan söyledim', 'I sang it through without stopping'),
    tr('Tonum kaymadı, entonasyon temizdi', 'I stayed in key, in tune'),
    tr('Ritim ve tempo sabit kaldı', 'Rhythm and tempo stayed steady'),
    tr('Sözler anlaşılırdı', 'The words were clear'),
    tr('Nüans ve ifade kattım', 'I shaped dynamics and expression'),
  ];

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _start() {
    _clock.start();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    setState(() {});
  }

  void _stop() {
    _clock.stop();
    _tick?.cancel();
    setState(() => _sung = true);
  }

  String get _time {
    final s = _clock.elapsed.inSeconds;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Widget _stage() => JellyStage(
    fill: !_sung,
    title: _sung
        ? tr('Nasıl geçti?', 'How did it go?')
        : tr('Eserini söyle', 'Sing your piece'),
    text: _sung
        ? tr(
            'Kendi gözlemini işaretle. Bu bir puan değildir.',
            'Tick what you noticed. This is not a score.',
          )
        : tr(
            'Ayakta, eşliksiz ve baştan sona söyle. Yanlış '
                'yapsan da durma; jüri devam etmeni bekler.',
            'Stand, sing unaccompanied and all the way '
                'through. Keep going after a slip; the jury '
                'expects you to continue.',
          ),
    minScene: 160,
    // No microphone here: the jelly breathes along, it does not listen.
    scene: VoiceScene(
      floor: 14,
      mood: _clock.isRunning ? VoiceMood.ready : VoiceMood.rest,
    ),
    band: Text(
      _time,
      key: const Key('piece_time'),
      textAlign: TextAlign.center,
      style: TT.h1.copyWith(
        color: Colors.white,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ExercisePage(
    tone: _tone,
    header: ExerciseHeader(
      title: tr('Eser seslendirme', 'Prepared piece'),
      chips: [ExerciseChip(tr('Mikrofon kapalı', 'Microphone off'))],
    ),
    // Not a StagePage once the list is there: a checkbox row reports too
    // little height to it at large text.
    body: _sung
        ? ResultBody(
            stage: _stage(),
            below: [
              const SizedBox(height: 8),
              for (final (i, item) in _items.indexed)
                CheckboxListTile(
                  key: Key('piece_check_$i'),
                  value: _checks.contains(i),
                  activeColor: familyTint(_tone).$2,
                  onChanged: (v) => setState(
                    () => v == true ? _checks.add(i) : _checks.remove(i),
                  ),
                  title: Text(item, style: TT.body),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
            ],
          )
        : StagePage(stage: _stage()),
    pinned: [
      StageActions([
        BigButton(
          key: const Key('piece_action'),
          label: _sung
              ? tr('Tamam', 'Done')
              : _clock.isRunning
              ? tr('Bitirdim', 'I finished')
              : tr('Başla', 'Start'),
          onPressed: _sung
              ? () {
                  widget.onFinished?.call();
                  Navigator.pop(context);
                }
              : _clock.isRunning
              ? _stop
              : _start,
        ),
      ]),
    ],
  );
}
