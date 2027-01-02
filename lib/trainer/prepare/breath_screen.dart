import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/scope.dart';
import '../home/today_steps.dart';
import '../ui/breath_flow.dart';
import '../ui/exercise_header.dart';
import '../ui/kit.dart';
import '../../domain/lang.dart';
import '../ui/mascot_catalog.dart';
import 'voice_coach_figure.dart';
import 'voice_coach_guide_screen.dart';

/// One phase of the guided breathing loop.
class BreathPhase {
  const BreathPhase(
    this._label,
    this._verb,
    this.seconds,
    this._labelEn,
    this._verbEn,
    this.kind,
  );
  final String _label;
  final String _verb;
  final String _labelEn;
  final String _verbEn;
  final int seconds;
  final BreathKind kind;
  String get label => tr(_label, _labelEn);
  String get verb => tr(_verb, _verbEn);
}

/// Draft layout pattern (in 4 · hold 2 · out 6). Not an educator-approved
/// prescription; replace when EDU-01 content arrives.
const breathPattern = [
  BreathPhase('Al', 'Nefes al', 4, 'In', 'Breathe in', BreathKind.inhale),
  BreathPhase('Tut', 'Tut', 2, 'Hold', 'Hold', BreathKind.hold),
  BreathPhase(
    'Ver',
    'Yavaşça ver',
    6,
    'Out',
    'Breathe out slowly',
    BreathKind.exhale,
  ),
];

final _flowSteps = [
  for (final p in breathPattern) (kind: p.kind, seconds: p.seconds.toDouble()),
];

int get _cycleSeconds => breathPattern.fold(0, (s, p) => s + p.seconds);

/// Daily route "Hazırla" step: a visual + haptic breathing guide. The
/// microphone stays off and nothing is measured or scored; finishing only
/// ticks today's route step. The guide waits for "Başla"; nothing moves
/// before the learner starts it. Pops `true` to continue the route, `null` on
/// back.
class BreathScreen extends StatefulWidget {
  const BreathScreen({
    super.key,
    this.totalSeconds = 120,
    this.stepLabel,
    this.lessonNext = true,
    this.countsForToday = true,
  });

  /// False inside a phrase lesson: the guide is a lesson step there and
  /// does not tick today's breath step.
  final bool countsForToday;

  /// Whether an ear lesson follows in today's route; false when the route
  /// has no ready lesson (speech/stage goal), so the exits say "finish".
  final bool lessonNext;

  final int totalSeconds;
  final String? stepLabel;

  @override
  State<BreathScreen> createState() => _BreathScreenState();
}

class _BreathScreenState extends State<BreathScreen>
    with WidgetsBindingObserver {
  static const _tick = Duration(milliseconds: 100);

  Timer? _timer;
  int _elapsedMs = 0;
  bool _started = false;
  bool _paused = false;
  int _lastPhase = 0;

  /// Stopped with "Erken bitir": the clock and cycles keep what was really
  /// done, and the guide does not count as today's (or a lesson's) step
  /// (dogfood 2026-12-07).
  bool _endedEarly = false;

  /// Breathing out through the Vocalization voice coach. Chosen before the
  /// start, and the same until the end.
  bool _withCoach = false;
  int _mostButtons = 3;

  int get _closedButtons => closedButtonsAt(
    _elapsedMs ~/ (_cycleSeconds * 1000),
    (widget.totalSeconds / _cycleSeconds).ceil(),
    _mostButtons,
  );

  int get _totalMs => widget.totalSeconds * 1000;
  bool get _done => _endedEarly || _elapsedMs >= _totalMs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _start() {
    if (_started) return;
    final store = TrainerScope.read(context).store;
    setState(() {
      _started = true;
      _withCoach = store.breathWithVoiceCoach;
      _mostButtons = store.voiceCoachButtons;
    });
    _timer = Timer.periodic(_tick, (_) => _advance());
    HapticFeedback.lightImpact();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  /// Leaving the app pauses the guide; it never resumes on its own.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _started && !_done && !_paused) {
      setState(() => _paused = true);
    }
  }

  /// What the device is, and how it is used. Coming back with "practise
  /// with it" also picks it.
  Future<void> _showCoachGuide() async {
    final store = TrainerScope.read(context).store;
    final use = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const VoiceCoachGuideScreen()),
    );
    if (use == true) store.setBreathWithVoiceCoach(true);
  }

  void _advance() {
    if (!_started || _paused || _done) return;
    final closed = _closedButtons;
    setState(() => _elapsedMs += _tick.inMilliseconds);
    // The eyes may be off the screen: a firmer tap asks for the next button.
    if (_withCoach && !_done && _closedButtons != closed) {
      HapticFeedback.heavyImpact();
    }
    final phase = _phaseAt(_elapsedMs).$1;
    if (phase != _lastPhase) {
      _lastPhase = phase;
      HapticFeedback.lightImpact();
    }
    if (_done) _finish();
  }

  void _finish() {
    _timer?.cancel();
    if (widget.countsForToday && !_endedEarly) {
      TrainerScope.read(context).store.markBreathDone();
    }
    HapticFeedback.mediumImpact();
  }

  /// Ends the guide now. The time and cycles stay as they were, today's
  /// step is not ticked, and the finished state (with its continue button)
  /// shows.
  void _finishEarly() {
    if (_done) return;
    setState(() => _endedEarly = true);
    _finish();
  }

  /// (phase index, ms into that phase) at [ms] from the start.
  (int, int) _phaseAt(int ms) {
    var inCycle = ms % (_cycleSeconds * 1000);
    for (var i = 0; i < breathPattern.length; i++) {
      final len = breathPattern[i].seconds * 1000;
      if (inCycle < len) return (i, inCycle);
      inCycle -= len;
    }
    return (0, 0);
  }

  String _clock(int ms) {
    final s = (ms / 1000).ceil().clamp(0, 5999);
    return '${(s ~/ 60).toString().padLeft(2, '0')}:'
        '${(s % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _showInfo() async {
    final wasPaused = _paused;
    if (_started && !_done && !_paused) setState(() => _paused = true);
    await showExerciseInfoSheet(
      context,
      title: tr('Bu nefes çalışması hakkında', 'About this breathing'),
      paragraphs: [
        tr(
          'Taslak yönlendirme: al 4 · tut 2 · ver 6 düzeni eğitimci onayı bekliyor.',
          'Draft guide: the in 4 · hold 2 · out 6 pattern awaits educator approval.',
        ),
        tr(
          'Omuzlarını serbest bırak. Zorlanır ya da başın dönerse dur.',
          'Let your shoulders go. Stop if it strains you or you feel dizzy.',
        ),
        tr(
          'Mikrofon kapalı; hiçbir şey ölçülmez ya da puanlanmaz. Bu bir ölçüm ya da tıbbi değerlendirme değildir.',
          'The microphone is off; nothing is measured or scored. This is not a measurement or a medical assessment.',
        ),
      ],
    );
    if (!mounted || !_started || _done || wasPaused) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle == null || lifecycle == AppLifecycleState.resumed) {
      setState(() => _paused = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (index, intoPhase) = _phaseAt(_done ? 0 : _elapsedMs);
    final phase = breathPattern[index];
    final phaseMs = phase.seconds * 1000;
    final left = ((phaseMs - intoPhase) / 1000).ceil();
    final cycles = _elapsedMs ~/ (_cycleSeconds * 1000);
    // Before the start the choice can still change.
    final store = TrainerScope.of(context).store;
    final coach = _started ? _withCoach : store.breathWithVoiceCoach;
    final closed = _started ? _closedButtons : 0;
    final verb = coach && phase.kind == BreathKind.exhale
        ? tr('“U” ile ver', 'Out on “oo”')
        : phase.verb;
    final screen = MediaQuery.sizeOf(context);
    // The guide is the screen: as large as the width allows, smaller on
    // short phones so the controls stay in view.
    // The choice before the start and the device need room of their own.
    final share = !_started
        ? 0.26
        : coach
        ? 0.32
        : 0.42;
    final orb = math
        .min(screen.width - 56, screen.height * share)
        .clamp(share < 0.42 ? 168.0 : 200.0, 320.0);
    // The count is large already: it grows a little, not out of the ring.
    final digits = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    return Scaffold(
      backgroundColor: TC.canvas,
      body: SafeArea(
        child: Column(
          children: [
            ExerciseHeader(
              category: switch (widget.stepLabel) {
                null => tr('Hazırlık · Adım 1 / 3', 'Prepare · Step 1 / 3'),
                // On its own (a choir assignment): no step to count.
                '' => tr('Hazırlık', 'Prepare'),
                final label => tr('Hazırlık · $label', 'Prepare · $label'),
              },
              title: tr('Nefesi hazırla', 'Prepare your breath'),
              onBack: () => Navigator.of(context).pop(),
              progress: (_elapsedMs / _totalMs).clamp(0.0, 1.0),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Large text or a narrow phone needs the room for the title.
                  if (mascotEnabled(context) &&
                      screen.width >= 360 &&
                      MediaQuery.textScalerOf(context).scale(1) <= 1.4)
                    MascotView(
                      _done ? MascotState.breathDone : MascotState.breath,
                      size: 40,
                    ),
                  const SizedBox(width: 6),
                  Semantics(
                    label: _endedEarly
                        ? tr(
                            'Çalışılan süre ${_clock(_elapsedMs)}',
                            'Time practised ${_clock(_elapsedMs)}',
                          )
                        : tr(
                            'Kalan süre ${_clock(_totalMs - _elapsedMs)}',
                            'Time left ${_clock(_totalMs - _elapsedMs)}',
                          ),
                    excludeSemantics: true,
                    child: Text(
                      // Ended early: the time really practised, not the
                      // time that was left.
                      _clock(_endedEarly ? _elapsedMs : _totalMs - _elapsedMs),
                      key: const Key('breath_clock'),
                      style: TextStyle(
                        color: TC.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
              onInfo: _showInfo,
              chips: [
                ExerciseChip(
                  tr('Taslak, ölçüm yok', 'Draft, not measured'),
                  key: const Key('breath_draft_label'),
                  warn: true,
                ),
                ExerciseChip(tr('Mikrofon kapalı', 'Microphone off')),
                ExerciseChip(
                  tr(
                    '$cycles döngü',
                    cycles == 1 ? '1 cycle' : '$cycles cycles',
                  ),
                  key: const Key('breath_cycles'),
                ),
              ],
            ),
            Expanded(
              child: FitOrScroll(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // First on the page: on a short phone the rest may need a
                      // scroll.
                      if (!_started) ...[
                        Segmented<bool>(
                          key: const Key('breath_tool'),
                          values: const [false, true],
                          selected: coach,
                          label: (on) => on
                              ? tr('Ses Koçu ile', 'With voice coach')
                              : tr('Aparatsız', 'No device'),
                          joined: true,
                          onChanged: store.setBreathWithVoiceCoach,
                        ),
                        TextLink(
                          tr(
                            'Ses Koçu nedir, nasıl kullanılır?',
                            'What is the voice coach?',
                          ),
                          key: const Key('breath_tool_guide'),
                          onTap: _showCoachGuide,
                        ),
                      ],
                      Semantics(
                        liveRegion: true,
                        label: _endedEarly
                            ? tr(
                                'Erken bitirildi, $cycles döngü',
                                cycles == 1
                                    ? 'Finished early, 1 cycle'
                                    : 'Finished early, $cycles cycles',
                              )
                            : _done
                            ? tr(
                                'Nefes yönlendirmesi tamamlandı',
                                'Breathing guide complete',
                              )
                            : !_started
                            ? tr('Hazır olunca başla', 'Start when ready')
                            : _paused
                            ? tr('Duraklatıldı', 'Paused')
                            : tr('$verb, $left saniye', '$verb, $left seconds'),
                        excludeSemantics: true,
                        child: ParticleBreathFlow(
                          steps: _flowSteps,
                          elapsedMs: _elapsedMs,
                          running: _started && !_paused && !_done,
                          done: _done,
                          size: orb,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _done
                                  ? Icon(Ic.check, size: 60, color: TC.green)
                                  : !_started
                                  ? Text(
                                      '${breathPattern.first.seconds}',
                                      textScaler: digits,
                                      style: TextStyle(
                                        fontSize: 64,
                                        fontWeight: FontWeight.w800,
                                        color: TC.muted,
                                        height: 1,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    )
                                  : Text(
                                      '$left',
                                      textScaler: digits,
                                      style: TextStyle(
                                        fontSize: 64,
                                        fontWeight: FontWeight.w800,
                                        color: TC.ink,
                                        height: 1,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                              const SizedBox(height: 6),
                              // Inside the ring at every text size.
                              SizedBox(
                                width: orb * (_started ? 0.42 : 0.34),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    _endedEarly
                                        ? tr(
                                            'Erken bitirildi',
                                            'Finished early',
                                          )
                                        : _done
                                        ? tr('Tamamlandı', 'Complete')
                                        // Never the phase's own word: nothing is
                                        // running yet, so nobody should breathe
                                        // to it. A longer line crossed the ring.
                                        : !_started
                                        ? tr('Hazır mısın?', 'Ready?')
                                        : _paused
                                        ? tr('Duraklatıldı', 'Paused')
                                        : verb,
                                    style: _started
                                        ? TT.h3
                                        : TT.h3.copyWith(color: TC.muted),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (coach && !_done) ...[
                        const SizedBox(height: 16),
                        _CoachLine(
                          closed: closed,
                          // Asked for while breathing in, done by the time
                          // the sound begins.
                          change:
                              _started &&
                              closed > 0 &&
                              phase.kind != BreathKind.exhale &&
                              closedButtonsAt(
                                    cycles - 1,
                                    (widget.totalSeconds / _cycleSeconds)
                                        .ceil(),
                                    _mostButtons,
                                  ) !=
                                  closed,
                        ),
                      ],
                      SizedBox(height: coach ? 16 : 24),
                      _PhaseTrack(
                        current: _done || !_started ? null : index,
                        progress: _done || !_started ? 0 : intoPhase / phaseMs,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Outside the scroll: always in view, however much is above it.
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
              child: Text(
                tr(
                  'Zorlanırsan ya da başın dönerse dur.',
                  'Stop if it strains you or you feel dizzy.',
                ),
                key: const Key('breath_safety'),
                textAlign: TextAlign.center,
                style: TT.small,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: _done
                  ? BigButton(
                      key: const Key('breath_continue'),
                      label: widget.lessonNext
                          ? tr('Derse geç', 'On to the lesson')
                          : tr('Bitir', 'Finish'),
                      icon: Ic.arrowRight,
                      // Inside a phrase lesson `true` means the step is
                      // done; an early stop is not. Today's route reads
                      // `true` as "go on" and checks the step itself.
                      onPressed: () => Navigator.of(
                        context,
                      ).pop(!(_endedEarly && !widget.countsForToday)),
                    )
                  : !_started
                  // Before the start: one main action and one way past it.
                  ? Column(
                      children: [
                        BigButton(
                          key: const Key('breath_start'),
                          label: tr('Başla', 'Start'),
                          icon: Ic.play,
                          onPressed: _start,
                        ),
                        TextLink(
                          widget.lessonNext
                              ? tr(
                                  'Nefesi atla, derse geç',
                                  'Skip breathing, go to the lesson',
                                )
                              : tr('Şimdilik bitir', 'Stop for now'),
                          key: const Key('breath_skip'),
                          // In a phrase lesson a skipped guide is not a done
                          // step; today's route keeps its own exits.
                          onTap: () => !widget.countsForToday
                              ? Navigator.of(context).pop(false)
                              : widget.lessonNext
                              ? Navigator.of(context).pop(true)
                              : stopForNow(context),
                        ),
                      ],
                    )
                  // Running: pause and finish; the step strip and back
                  // stay the ways out.
                  : Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 56),
                            child: SoftButton(
                              key: const Key('breath_finish_early'),
                              label: tr('Erken bitir', 'Finish early'),
                              onPressed: _finishEarly,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: BigButton(
                            key: const Key('breath_pause'),
                            label: _paused
                                ? tr('Devam et', 'Resume')
                                : tr('Duraklat', 'Pause'),
                            icon: _paused ? Ic.play : Ic.pause,
                            onPressed: () => setState(() => _paused = !_paused),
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

/// The voice coach under the guide: its buttons as they should be now, and
/// what to do with them.
class _CoachLine extends StatelessWidget {
  const _CoachLine({required this.closed, required this.change});
  final int closed;

  /// The learner has to press button [closed] now.
  final bool change;

  @override
  Widget build(BuildContext context) {
    final text = change
        ? tr('Şimdi $closed. düğmeyi kapat', 'Now close button $closed')
        : switch (closed) {
            0 => tr('Düğmelerin hepsi açık', 'All buttons open'),
            voiceCoachButtonCount => tr(
              '4 düğme kapalı, ses burnundan gider',
              '4 buttons closed, the sound goes through your nose',
            ),
            _ => tr(
              '$closed düğme kapalı',
              closed == 1 ? '1 button closed' : '$closed buttons closed',
            ),
          };
    return Column(
      children: [
        VoiceCoachStrip(closed: closed),
        const SizedBox(height: 4),
        Semantics(
          liveRegion: true,
          child: Text(
            text,
            key: const Key('breath_coach_line'),
            textAlign: TextAlign.center,
            style: TT.title.copyWith(
              fontWeight: change ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// The breath pattern under the guide: each phase's name and length over a
/// thin bar. The current phase fills with time and the ones before it in
/// this cycle stay full; [current] null (finished) leaves every bar quiet.
class _PhaseTrack extends StatelessWidget {
  const _PhaseTrack({required this.current, required this.progress});
  final int? current;
  final double progress;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      key: const Key('breath_phases'),
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < breathPattern.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            flex: breathPattern[i].seconds,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The short phase has little room: large text shrinks there.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${breathPattern[i].label} ${breathPattern[i].seconds}',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: i == current
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: i == current ? TC.ink : TC.muted,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                ProgressBar(
                  value: current == null
                      ? 0
                      : i < current!
                      ? 1
                      : i == current
                      ? progress.clamp(0.0, 1.0)
                      : 0,
                  color: TC.primary,
                  height: 6,
                  track: TC.line,
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}
