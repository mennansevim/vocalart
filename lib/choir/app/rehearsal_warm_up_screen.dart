import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/ui/stage_tone.dart';
import '../../domain/lang.dart';
import '../../trainer/app/scope.dart';
import '../../trainer/domain/music.dart';
import '../../trainer/prepare/pattern_guide.dart';
import '../../trainer/prepare/stair_scene.dart';
import '../../trainer/prepare/sung_pattern.dart';
import '../../trainer/prepare/voice_scene.dart';
import '../../trainer/ui/exercise_header.dart';
import '../../trainer/ui/exercise_page.dart';
import '../../trainer/ui/jelly_stage.dart';
import '../../trainer/ui/kit.dart';
import '../../trainer/ui/result_stage.dart';
import '../../trainer/ui/screen_awake.dart';
import '../domain/choir_warm_ups.dart';
import '../domain/guided_blocks.dart';
import 'picture_choice.dart';
import 'sung_pattern_view.dart';

/// The conductor's warm-up in rehearsal (KORO-REF-01 F1): the phone stands
/// on the piano, the starting note is readable from afar, and the conductor
/// moves the key. By default nothing goes on by itself. With the sound off
/// the conductor plays and only follows the order here. No microphone,
/// nothing measured or stored.
class RehearsalWarmUpScreen extends StatefulWidget {
  const RehearsalWarmUpScreen({super.key, this.interruptions});

  /// Test seam, as on the personal warm-up.
  final Stream<void>? interruptions;

  @override
  State<RehearsalWarmUpScreen> createState() => _RehearsalWarmUpScreenState();
}

class _RehearsalWarmUpScreenState extends State<RehearsalWarmUpScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin, PatternGuide {
  final _steps = rehearsalWarmUp.steps;
  var _index = 0;

  /// The starting note, in the women's octave.
  var _root = rehearsalRoots.$1;

  /// The highest starting note the keys walk to by themselves.
  var _top = rehearsalRoots.$2;
  var _men = false;
  var _sound = true;
  var _auto = false;
  var _short = false;
  int? _silent = silentNumber.silentStep;

  /// Keys gone through on this step: the focus line changes with each.
  var _rounds = 0;
  var _played = false;
  var _singing = false;

  /// A rest in the automatic walk: the beats left before the choir comes in,
  /// 0 for the breath after it has sung; null while it is no rest.
  int? _breath;

  /// An automatic walk is under way (its pauses included).
  var _walking = false;
  var _run = 0;

  bool get _finished => _index >= _steps.length;
  int get _sounding => _men ? _root - 12 : _root;

  @override
  Stream<void>? get guideInterruptions => widget.interruptions;

  @override
  void onGuideHalted() => _halt();

  SungPattern _patternOf(SungStep s) =>
      (s.pattern == fiveNotes && _short
              ? fiveNotesShort
              : s.pattern.silentStep == null
              ? s.pattern
              : s.pattern.withSilentStep(_silent!))
          .notFasterThan(choirNoteSeconds);

  void _halt() {
    _run++;
    stopGuide();
    if (mounted) {
      setState(() {
        _walking = false;
        _singing = false;
        _breath = null;
      });
    }
  }

  void _goTo(int index) {
    _halt();
    setState(() {
      _index = index;
      _root = rehearsalRoots.$1;
      _rounds = 0;
      _played = false;
      guideFailed = false;
    });
  }

  bool _fits(SungPattern p, int root) =>
      rootRecorded(p, root) && rootRecorded(p, root - 12);

  void _shift(SungPattern p, int by) {
    if (!_fits(p, _root + by)) return;
    _halt();
    setState(() {
      _root += by;
      _rounds++;
    });
    if (_sound) unawaited(_play(p));
  }

  /// Plays the key; with [_auto] counts the choir in, leaves time to sing it
  /// and to breathe, then goes up by semitones to [_top] and stops there.
  Future<void> _play(SungPattern p) async {
    final run = ++_run;
    bool gone() => !mounted || run != _run;
    setState(() => _walking = _auto);
    while (true) {
      final spec = sungKeySpec(p, _sounding);
      setState(() {
        _singing = false;
        _breath = null;
      });
      final end = await playGuide(spec, evenLevels: true, recordedPiano: true);
      if (gone()) return;
      if (end != GuideEnd.completed) return _halt();
      setState(() => _played = true);
      if (!_auto) return;
      for (var left = choirCountIn; left > 0; left--) {
        setState(() => _breath = left);
        await restGuide(choirBeat);
        if (gone()) return;
      }
      setState(() {
        _breath = null;
        _singing = true;
      });
      await singBack(spec);
      if (gone()) return;
      setState(() => _breath = 0);
      await restGuide(choirBreath);
      if (gone()) return;
      if (_root >= _top || !_fits(p, _root + 1)) return _halt();
      setState(() {
        _root++;
        _rounds++;
      });
    }
  }

  /// A setting that changes what is heard stops the sound; the conductor
  /// starts it again.
  void _set(VoidCallback change) {
    _halt();
    setState(change);
  }

  @override
  Widget build(BuildContext context) => ScreenAwake(
    on: !_finished,
    child: ExercisePage(
      tone: StageTone.voice,
      header: ExerciseHeader(
        category: _finished
            ? null
            : tr(
                'Isınma ${_index + 1} / ${_steps.length}',
                'Warm-up ${_index + 1} / ${_steps.length}',
              ),
        title: _finished
            ? tr('Prova ısınması', 'Rehearsal warm-up')
            : switch (_steps[_index]) {
                TalkStep(:final block) => tr(block.titleTr, block.titleEn),
                BreathStep() => tr('Nefes', 'Breath'),
                final SungStep s => _patternOf(s).title,
              },
        onBack: () => Navigator.of(context).pop(),
        progress: _index / _steps.length,
        chips: _index == 0
            ? [
                ExerciseChip(
                  tr(
                    'Taslak · eğitimci onayı bekliyor',
                    'Draft · awaiting educator review',
                  ),
                  key: const Key('rehearsal_warmup_draft'),
                  warn: true,
                ),
              ]
            : const [],
      ),
      body: _finished
          ? StagePage(
              stage: JellyStage(
                title: tr('Isınma bitti', 'Warm-up finished'),
                text: tr(
                  'Sıranın sonuna geldiniz. Ölçüm yapılmadı.',
                  'You reached the end of the order. Nothing was '
                      'measured.',
                ),
                textKey: const Key('rehearsal_warmup_finished'),
                scene: const VoiceScene(mood: VoiceMood.rest),
              ),
            )
          : switch (_steps[_index]) {
              TalkStep(:final block) => _talk(block),
              BreathStep() => const SizedBox.shrink(),
              final SungStep s => _sung(_patternOf(s)),
            },
      pinned: [
        StageActions([
          _finished
              ? BigButton(
                  key: const Key('rehearsal_warmup_close'),
                  label: tr('Kapat', 'Close'),
                  onPressed: () => Navigator.of(context).pop(),
                )
              : BigButton(
                  key: const Key('rehearsal_warmup_next'),
                  label: _index + 1 == _steps.length
                      ? tr('Bitir', 'Finish')
                      : tr('Sıradaki', 'Next'),
                  icon: Ic.skipForward,
                  onPressed: () => _goTo(_index + 1),
                ),
        ]),
      ],
    ),
  );

  Widget _talk(GuidedBlock block) => ResultBody(
    key: Key('rehearsal_talk_${block.id}'),
    stage: ResultStage(
      title: tr('Koroyla birlikte', 'Together with the choir'),
      text: [for (final s in block.steps) tr(s.titleTr, s.titleEn)].join(' · '),
      scene: const VoiceScene(mood: VoiceMood.rest),
    ),
    below: [
      const SizedBox(height: 14),
      for (final (i, s) in block.steps.indexed) ...[
        Text('${i + 1}. ${tr(s.titleTr, s.titleEn)}', style: TT.title),
        const SizedBox(height: 4),
        Text(tr(s.howTr, s.howEn), style: TT.body),
        const SizedBox(height: 14),
      ],
      if (block.steps.any((s) => s.skipIfPain))
        Text(
          tr(
            'Ağrısı ya da sakatlığı olan bu adımı atlasın.',
            'Anyone with pain or an injury should skip this step.',
          ),
          style: TT.small.copyWith(color: TC.warn),
        ),
    ],
  );

  static List<String> get _statuses => [
    tr('Ses durdu. Yeniden çal.', 'The sound stopped. Play it again.'),
    tr('Şimdi koro', 'Now the choir'),
    tr('Piyano çalıyor', 'The piano is playing'),
    tr(
      'Kadın ve erkek aynı kalıp, bir oktav arayla',
      'Women and men, same pattern, an octave apart',
    ),
    tr('Nefes alın', 'Breathe in'),
  ];

  Widget _sung(SungPattern p) {
    final notation = TrainerScope.of(context).store.notation;
    final busy = guidePlaying || _walking;
    final (focusTr, focusEn) = p.focus[_rounds % p.focus.length];
    final breath = _breath;
    final status = breath != null
        ? '${_statuses[4]}${breath > 0 ? ' · $breath' : ''}'
        : _statuses[guideFailed
              ? 0
              : _singing
              ? 1
              : guidePlaying
              ? 2
              : 3];
    Widget button(
      String id,
      _ButtonTone tone,
      String label,
      VoidCallback? onTap,
      IconData icon, {
      String? small,
    }) => Expanded(
      child: _StageButton(
        key: Key('rehearsal_$id'),
        tone: tone,
        label: label,
        small: small,
        icon: icon,
        onTap: onTap,
      ),
    );
    VoidCallback? shift(int by) =>
        _fits(p, _root + by) ? () => _shift(p, by) : null;
    return ResultBody(
      key: Key('rehearsal_sung_${p.id}'),
      stage: JellyStage(
        fill: false,
        title: status,
        titleKey: const Key('rehearsal_status'),
        titleSize: 17,
        titleRoom: heldWords(context, _statuses),
        // The starting note, readable from the piano across the room.
        details: SizedBox(
          height: 108,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              PitchClass.name(_root, notation),
              key: const Key('rehearsal_root'),
              style: TT.display.copyWith(
                color: Colors.white,
                fontSize: 104,
                height: 1,
              ),
            ),
          ),
        ),
        minScene: 170,
        scene: SungScene(
          pattern: p,
          mode: _singing || breath != null
              ? StairMode.sing
              : guidePlaying
              ? StairMode.listen
              : StairMode.idle,
          seconds: guideSeconds,
        ),
        // Three side by side: very large text would be cut inside them.
        band: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Row(
            children: [
              button(
                'down',
                _ButtonTone.low,
                tr('Pes', 'Lower'),
                small: tr('yarım ses', 'half step'),
                shift(-1),
                Ic.arrowDown,
              ),
              const SizedBox(width: 8),
              if (_sound) ...[
                button(
                  'play',
                  _ButtonTone.main,
                  busy
                      ? tr('Durdur', 'Stop')
                      : _played
                      ? tr('Tekrar', 'Again')
                      : tr('Çal', 'Play'),
                  busy ? _halt : () => _play(p),
                  busy ? Ic.pause : Ic.play,
                ),
                const SizedBox(width: 8),
              ],
              button(
                'up',
                _ButtonTone.high,
                tr('Tiz', 'Higher'),
                small: tr('yarım ses', 'half step'),
                shift(1),
                Ic.arrowUp,
              ),
            ],
          ),
        ),
      ),
      below: [
        const SizedBox(height: 14),
        _Settings([
          PictureChoice<bool>(
            label: tr('Ton', 'Key'),
            selected: _auto,
            onChanged: _sound ? (v) => _set(() => _auto = v) : null,
            options: [
              PictureOption(
                false,
                Ic.handClick,
                tr('Elle', 'By hand'),
                key: const Key('rehearsal_manual'),
              ),
              PictureOption(
                true,
                Ic.stairsUp,
                tr('Otomatik', 'By itself'),
                key: const Key('rehearsal_auto'),
              ),
            ],
          ),
          PictureChoice<bool>(
            label: tr('Kim çalar', 'Who plays'),
            selected: _sound,
            onChanged: (v) => _set(() => _sound = v),
            options: [
              PictureOption(
                true,
                Ic.volume2,
                tr('Telefon', 'Phone'),
                key: const Key('rehearsal_sound_on'),
              ),
              PictureOption(
                false,
                Ic.piano,
                tr('Ben', 'Me'),
                key: const Key('rehearsal_sound_off'),
              ),
            ],
          ),
          PictureChoice<bool>(
            label: tr('Oktav', 'Octave'),
            selected: _men,
            onChanged: _sound ? (v) => _set(() => _men = v) : null,
            options: [
              PictureOption(
                false,
                Ic.woman,
                tr('Kadın', 'Women'),
                key: const Key('rehearsal_women'),
              ),
              PictureOption(
                true,
                Ic.man,
                tr('Erkek', 'Men'),
                key: const Key('rehearsal_men'),
              ),
            ],
          ),
          if (p.id == fiveNotes.id || p.id == fiveNotesShort.id)
            PictureChoice<bool>(
              label: tr('Söyleyiş', 'Singing'),
              selected: _short,
              onChanged: (v) => _set(() => _short = v),
              options: [
                PictureOption(
                  false,
                  Ic.audioLines,
                  tr('Bağlı', 'Joined'),
                  key: const Key('rehearsal_long'),
                ),
                PictureOption(
                  true,
                  Ic.dots,
                  tr('Kesik', 'Short'),
                  key: const Key('rehearsal_short'),
                ),
              ],
            ),
        ]),
        const SizedBox(height: 10),
        Text(
          !_sound
              ? tr(
                  'Ses kapalı: piyanoyu sen çalarsın, ekran sırayı gösterir.',
                  'Sound off: you play the piano, the screen shows the order.',
                )
              : _auto
              ? tr(
                  'Piyano çalar, koro nefes alır ve söyler; ton yarım ses çıkar.',
                  'The piano plays, the choir breathes and sings; the key '
                      'goes up a half step.',
                )
              : tr(
                  'Her tonu sen başlatırsın: Çal, Pes ya da Tiz.',
                  'You start every key: Play, Lower or Higher.',
                ),
          key: const Key('rehearsal_mode_note'),
          style: TT.small,
        ),
        if (_sound && _auto) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(
                    'En tiz başlangıç: ${PitchClass.name(_top, notation)}',
                    'Highest start: ${PitchClass.name(_top, notation)}',
                  ),
                  key: const Key('rehearsal_top'),
                  style: TT.small,
                ),
              ),
              IconButton(
                key: const Key('rehearsal_top_down'),
                tooltip: tr('Sınırı indir', 'Lower the limit'),
                icon: const Icon(Ic.minus),
                onPressed: _top > rehearsalRoots.$1
                    ? () => _set(() => _top--)
                    : null,
              ),
              IconButton(
                key: const Key('rehearsal_top_up'),
                tooltip: tr('Sınırı yükselt', 'Raise the limit'),
                icon: const Icon(Ic.plus),
                onPressed: _fits(p, _top + 1) ? () => _set(() => _top++) : null,
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Text(
          tr('Odak: $focusTr', 'Focus: $focusEn'),
          key: const Key('rehearsal_focus'),
          style: TT.title,
        ),
        const SizedBox(height: 8),
        if (p.silentStep != null) ...[
          SilentNumberChoice(
            selected: p.silentStep,
            onChanged: (s) => _set(() => _silent = s),
          ),
          const SizedBox(height: 12),
        ],
        Text(p.how, style: TT.body),
        if (p.easier.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(p.easier, style: TT.small),
        ],
      ],
    );
  }
}

/// The settings two by two; one under the other when the text is large.
class _Settings extends StatelessWidget {
  const _Settings(this.choices);
  final List<Widget> choices;

  @override
  Widget build(BuildContext context) {
    final perRow = largeText(context) ? 1 : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < choices.length; i += perRow) ...[
          if (i > 0) const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var k = i; k < i + perRow; k++) ...[
                if (k > i) const SizedBox(width: 10),
                Expanded(
                  child: k < choices.length
                      ? choices[k]
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// What a button on the stage does, told by its colour: cool and low, warm
/// and high, and the white one that plays and stops. Neither green nor red,
/// which are verdicts, nor the exam's honey.
enum _ButtonTone {
  low(Color(0xFFD3E2FF), Color(0xFF1F3F7A)),
  main(Colors.white, null),
  high(Color(0xFFFFD9C7), Color(0xFF7A3418));

  const _ButtonTone(this.fill, this.ink);
  final Color fill;

  /// Null: the stage's own dark.
  final Color? ink;
}

class _StageButton extends StatelessWidget {
  const _StageButton({
    super.key,
    required this.tone,
    required this.label,
    required this.icon,
    required this.onTap,
    this.small,
  });
  final _ButtonTone tone;
  final String label;

  /// How far it goes, under the label.
  final String? small;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final ink = on
        ? tone.ink ?? StageTheme.of(context).deep
        : Colors.white.withValues(alpha: 0.75);
    return Semantics(
      button: true,
      enabled: on,
      label: small == null ? label : '$label, $small',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: on ? tone.fill : Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: on
              ? () {
                  tapHaptic(context);
                  onTap!();
                }
              : null,
          child: SizedBox(
            height: 64,
            // Large text shrinks to the button rather than touch its edge.
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 22, color: ink),
                    const SizedBox(width: 6),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          style: TextStyle(
                            color: ink,
                            fontSize: 16,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (small case final small?)
                          Text(
                            small,
                            maxLines: 1,
                            style: TextStyle(
                              color: ink,
                              fontSize: 11.5,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
