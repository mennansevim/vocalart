import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/resonia_theme.dart';
import '../../../app/ui/stage_tone.dart';
import '../../../domain/lang.dart';
import '../../../infrastructure/permissions/permission_handler_microphone_recovery.dart';
import '../../domain/music.dart' show NoteNotation;
import '../../koro/range_ladder.dart';
import '../../ui/exercise_header.dart';
import '../../ui/jelly_stage.dart' show largeText, stageTitleSize;
import '../../ui/kit.dart';
import 'jury_controller.dart';
import 'jury_lines.dart';
import 'jury_player.dart';
import 'jury_range_climb.dart';
import 'jury_room.dart';
import 'jury_steps.dart';

/// The exam from the door to the last word: the jury fills the screen, the
/// words and buttons stand at its foot. On the learner's turn the picture
/// stays as it is: only the words, the wave and the buttons change.
class JuryScene extends StatefulWidget {
  const JuryScene({
    super.key,
    required this.jury,
    required this.onInfo,
    required this.notation,
    this.player,
    this.openSettings,
  });
  final JuryController jury;

  /// Opens the phone's settings for this app; the phone's own when null.
  final Future<bool> Function()? openSettings;
  final JuryPlayer? player;
  final VoidCallback onInfo;

  /// How the notes of the vocal range are called.
  final NoteNotation notation;

  @override
  State<JuryScene> createState() => _JurySceneState();
}

class _JurySceneState extends State<JuryScene> {
  JuryController get _jury => widget.jury;
  final _heard = ValueNotifier(false);
  bool _settingsFailed = false;

  /// Who fills the picture: the last one to speak or play goes on listening.
  Juror _focus = Juror.greeter;

  @override
  void dispose() {
    _heard.dispose();
    super.dispose();
  }

  void _look() => _focus = switch (_jury.phase) {
    JuryPhase.speaking => _jury.line?.seen ?? _focus,
    JuryPhase.playing => Juror.pianist,
    _ => _focus,
  };

  static String get _listen => tr('Dinle', 'Listen');
  static String get _go => tr('Sıra sende', 'Your turn');
  static String get _micOn => tr('Mikrofon açık', 'Microphone on');

  /// The microphone on the learner's turn. Nothing where none is needed:
  /// "off" next to "say your name" only sounds like a fault.
  String _micWords(JuryTurn turn) => _jury.micOpen
      ? _micOn
      : !turn.opensMic
      ? ''
      : !_jury.micAllowed
      ? tr('Mikrofonsuz devam ediyorsun', 'Going on without the microphone')
      : _jury.phase == JuryPhase.handover
      ? tr('Mikrofon açılıyor', 'Opening the microphone')
      : _jury.micFailed
      ? tr('Mikrofona ulaşılamadı', 'The microphone could not be reached')
      : tr('Mikrofon kapandı', 'The microphone has closed');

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
    JuryTurn.singRange => (
      _go,
      tr('“Na” ile aynı sesi söyle', 'Sing the same note on “na”'),
    ),
  };

  static String _hintWords(JuryHint hint) => switch (hint) {
    JuryHint.closer => tr(
      'Sesin duyulmadı, mikrofona biraz yaklaş',
      'You were not heard; come a little closer to the microphone',
    ),
    JuryHint.clapClearly => tr(
      'Alkışın anlaşılmadı, net alkışla',
      'Your claps could not be made out; clap clearly',
    ),
    JuryHint.listenFirst => tr(
      'Önce sonuna kadar dinle, sonra alkışla',
      'Listen to the end first, then clap',
    ),
    JuryHint.singIt => tr(
      'Duyduğunu “na” hecesiyle söyle',
      'Sing what you hear on “na”',
    ),
    JuryHint.waitForIt => tr(
      'Piyano bitince, sıra sana geçince başla',
      'Begin when the piano has ended and it is your turn',
    ),
  };

  /// Where the notes of the vocal range are going.
  static String _wayWords(RangeLadder? ladder) => ladder == null
      ? tr('Adım adım yukarı çıkıyoruz', 'Going up, step by step')
      : ladder.attempt > 1
      ? tr('Aynı ses, bir daha', 'The same note once more')
      : ladder.direction == RangeDirection.up
      ? tr('Adım adım yukarı çıkıyoruz', 'Going up, step by step')
      : tr('Şimdi adım adım aşağı', 'Now down, step by step');

  /// Who has the word, the headline, and the line under it.
  (String, String, String) _words() {
    final step = _jury.step;
    switch (_jury.phase) {
      case JuryPhase.door || JuryPhase.opening || JuryPhase.summary:
        return ('', '', '');
      case JuryPhase.speaking:
        final line = _jury.line;
        return line == null
            ? ('', '', '')
            : (line.speaker.title, line.words, '');
      case JuryPhase.playing:
        return (
          tr('Piyano çalıyor', 'The piano plays'),
          _listen,
          step.turn == JuryTurn.singRange
              ? _wayWords(_jury.ladder)
              : _jury.newOctave
              ? tr('Aynısı, senin oktavından', 'The same, in your octave')
              : '',
        );
      // The headline changes once, when the microphone is open.
      case JuryPhase.handover when step.sound != null:
        return (_micWords(step.turn!), _listen, '');
      case JuryPhase.reaction:
        return ('', '', '');
      case JuryPhase.soundFailed:
        return (
          '',
          tr('Piyano duyulamadı', 'The piano could not be heard'),
          tr(
            'Yeniden çalalım; tekrar hakkın eksilmez.',
            'Let us play it again; it does not use your repeat.',
          ),
        );
      case JuryPhase.paused:
        return (
          '',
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
              : _jury.deviceChanged
              ? tr(
                  'Kulaklık ya da hoparlör değişti. Devam edince soru baştan sorulur.',
                  'Headphones or a speaker came or went. The question is asked afresh when you go on.',
                )
              : tr(
                  'Devam edince aynı yerden sürer; soru baştan sorulur.',
                  'It goes on from the same place; the question is asked afresh.',
                ),
        );
      case JuryPhase.turn || JuryPhase.handover:
        final (title, text) = _turnWords(step.turn!);
        return (
          _micWords(step.turn!),
          title,
          _jury.hint == null ? text : _hintWords(_jury.hint!),
        );
    }
  }

  static const _titleStyle = TextStyle(color: Colors.white, height: 1.28);

  TextStyle _titleOf(double size) =>
      TT.h2.merge(_titleStyle).copyWith(fontSize: size);
  static final _textStyle = TT.body.copyWith(
    color: Colors.white.withValues(alpha: 0.86),
    height: 1.35,
  );
  static final _smallStyle = TT.small.copyWith(
    color: Colors.white.withValues(alpha: 0.82),
  );

  /// Room for the longest thing the jury says, so nothing moves while the
  /// words change.
  double _footHeight(BuildContext context, double titleSize, double side) {
    final media = MediaQuery.of(context);
    final base = DefaultTextStyle.of(context).style;
    final width = media.size.width - 2 * side;
    double heightOf(String words, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: words, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: media.textScaler,
      )..layout(maxWidth: width);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final longest = [
      for (final l in JuryLine.values) heightOf(l.words, _titleOf(titleSize)),
    ].reduce(math.max);
    final turn = [
      for (final t in JuryTurn.values)
        if (_turnWords(t) case (final title, final text))
          heightOf(title, _titleOf(titleSize)) + heightOf(text, _textStyle),
    ].reduce(math.max);
    final caps = heightOf(_micOn, _smallStyle);
    final needed =
        _footTop +
        caps +
        math.max(longest, turn + _waveHeight) +
        _gap +
        _actionsHeight(context) +
        math.max(media.padding.bottom, _footBottom);
    // Large text scrolls instead; the jury stays on the screen.
    return math.min(needed, media.size.height * 0.68);
  }

  static const _footTop = 14.0, _footBottom = 16.0, _gap = 10.0;
  static const _waveHeight = 60.0, _buttonHeight = 56.0;
  double _actionsHeight(BuildContext context) =>
      largeText(context) ? 2 * _buttonHeight + 8 : _buttonHeight;

  @override
  Widget build(BuildContext context) {
    _look();
    final phase = _jury.phase;
    final atDoor = phase == JuryPhase.door;
    final colors = StageTone.exam.of(dark: TC.isDark);
    final light = SingerLight.of(colors, dark: TC.isDark);
    final side = MediaQuery.sizeOf(context).width < 360 ? 16.0 : 24.0;
    final size = stageTitleSize(context, [
      for (final l in JuryLine.values) l.words,
      for (final t in JuryTurn.values) _turnWords(t).$1,
    ], most: 21);
    final foot = _footHeight(context, size, side);
    final shade = light.night;
    return StageTheme(
      colors: colors,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: colors.field,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (!atDoor)
                JuryRoom(
                  key: const ValueKey('room'),
                  player: widget.player,
                  focus: _focus,
                ),
              if (atDoor || phase == JuryPhase.opening)
                JuryDoor(key: const ValueKey('door'), player: widget.player),
              _Shade(
                key: const ValueKey('top shade'),
                height: 150,
                top: true,
                colors: [
                  shade.withValues(alpha: 0.72),
                  shade.withValues(alpha: 0),
                ],
              ),
              _Shade(
                key: const ValueKey('foot shade'),
                height:
                    (atDoor ? MediaQuery.sizeOf(context).height * 0.62 : foot) +
                    110,
                colors: [
                  shade.withValues(alpha: 0),
                  shade.withValues(alpha: 0.84),
                  shade.withValues(alpha: 0.94),
                ],
                stops: const [0, 0.4, 1],
              ),
              ..._climb(context, foot, side),
              Align(
                alignment: Alignment.topCenter,
                child: _topStrip(context, colors, side),
              ),
              if (atDoor)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: _doorFoot(context, side, light),
                )
              else if (phase != JuryPhase.opening)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: foot,
                  child: _foot(context, side, size, light),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The climb through the vocal range: a thin line on its own paper above
  /// the words, under the face of the juror. It stays for the whole part, so
  /// nothing flashes between two notes.
  List<Widget> _climb(BuildContext context, double foot, double side) {
    final step = _jury.step;
    final shown =
        step.turn == JuryTurn.singRange &&
        step.sound != null &&
        !const {
          JuryPhase.door,
          JuryPhase.opening,
          JuryPhase.paused,
          JuryPhase.summary,
        }.contains(_jury.phase);
    // Under the bar at the top, also on a small phone in very large type.
    final media = MediaQuery.of(context);
    final room =
        media.size.height -
        foot -
        media.padding.top -
        31 -
        media.textScaler.scale(36);
    // Lower where the chin is near: its paper hides what is behind it.
    final free =
        media.size.height - foot - JuryPhoto.on(media.size, JuryPhoto.chin);
    final height = math
        .min(room, free)
        .clamp(JuryRangeClimb.least, JuryRangeClimb.height);
    Widget fade(Widget Function() child) => IgnorePointer(
      child: AnimatedSwitcher(
        duration: ResoniaMotion.of(context, const Duration(milliseconds: 520)),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: shown ? child() : const SizedBox.shrink(),
      ),
    );
    return [
      Positioned.fill(
        child: fade(
          () => JuryClimbPaper(
            key: const ValueKey('climb paper'),
            foot: foot,
            strip: height,
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: foot,
        height: height,
        child: fade(
          () => JuryRangeClimb(
            key: const ValueKey('climb'),
            target: step.sound!.events.single.midiNotes.single,
            reached: _jury.ladder?.reached ?? const {},
            open: _jury.phase == JuryPhase.turn && _jury.micOpen,
            pitch: _jury.pitch,
            level: _jury.level,
            notation: widget.notation,
            side: side,
          ),
        ),
      ),
    ];
  }

  Widget _topStrip(BuildContext context, StageColors colors, double side) {
    final inside =
        _jury.phase != JuryPhase.door && _jury.phase != JuryPhase.opening;
    final count = _jury.step.count, level = _jury.step.level;
    final place = _jury.step.section.title;
    final name = tr('Jüri karşısında', 'In front of the jury');
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                BackSquare(
                  icon: Ic.x,
                  label: inside ? tr('Sınavdan çık', 'Leave the exam') : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        inside ? name : tr('Deneme sınavı', 'Mock exam'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _smallStyle.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        !inside
                            ? name
                            : level != null
                            ? tr(
                                '$place · Seviye $level/${JuryStep.levels}',
                                '$place · Level $level/${JuryStep.levels}',
                              )
                            : count == null
                            ? place
                            : '$place · ${count.$1}/${count.$2}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TT.h3.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ExerciseChip(
                  tr('Taslak', 'Draft'),
                  key: const Key('jury_draft_label'),
                  warn: true,
                ),
                if (!inside) ...[
                  const SizedBox(width: 4),
                  InfoButton(onTap: widget.onInfo),
                ],
              ],
            ),
            if (inside) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ProgressBar(
                  value: _jury.progress,
                  color: colors.action,
                  height: 4,
                  track: Colors.white.withValues(alpha: 0.32),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---- In front of the door ----

  /// What the microphone test says: headline and the line under it.
  static (String, String) _testWords(JuryMicTest test) => switch (test) {
    JuryMicTest.waiting => (
      tr('Sıradaki aday sensin', 'You are the next candidate'),
      '',
    ),
    JuryMicTest.asking || JuryMicTest.listening => (
      tr('Mikrofonu deneyelim', 'Let us try the microphone'),
      tr('“Merhaba” de ya da bir “na” söyle.', 'Say “hello” or sing a “na”.'),
    ),
    JuryMicTest.heard => (
      tr('Sesin geliyor', 'You can be heard'),
      tr('Hazırsan içeri gir.', 'Go in when you are ready.'),
    ),
    JuryMicTest.quiet => (
      tr('Sesin duyulmadı', 'You were not heard'),
      tr(
        'Telefona biraz yaklaş ve daha yüksek sesle dene. Ortam gürültülüyse daha sessiz bir yere geç.',
        'Come a little closer to the phone and try louder. If it is noisy, find a quieter place.',
      ),
    ),
    JuryMicTest.failed => (
      tr('Mikrofona ulaşılamadı', 'The microphone could not be reached'),
      tr(
        'Başka bir uygulama mikrofonu kullanıyor ya da kulaklık değişmiş olabilir. Bir daha dene.',
        'Another app may be using it, or the headphones may have changed. Try once more.',
      ),
    ),
    JuryMicTest.refused => (
      tr('Mikrofona izin yok', 'The microphone is not allowed'),
      tr(
        'Ayarlar’da Vocalart için mikrofonu aç, sonra buraya dön. İzin olmadan sesin ölçülemez.',
        'Allow the microphone for Vocalart in Settings, then come back. Without it your voice cannot be measured.',
      ),
    ),
  };

  Future<void> _openSettings() async {
    var opened = false;
    try {
      opened =
          await (widget.openSettings ??
              const PermissionHandlerMicrophoneRecovery().openAppSettings)();
    } catch (_) {
      // Said below.
    }
    if (mounted) setState(() => _settingsFailed = !opened);
  }

  Widget _doorFoot(BuildContext context, double side, SingerLight light) {
    final test = _jury.micTest;
    final (title, text) = _testWords(test);
    final open = _jury.micOpen;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.68,
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: _footBottom),
        child: Padding(
          padding: EdgeInsets.fromLTRB(side, 0, side, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (test.running) _caps(open ? _micOn : '', open, light),
                      Semantics(
                        container: true,
                        liveRegion: test != JuryMicTest.waiting,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              key: const Key('jury_title'),
                              style: _titleOf(
                                stageTitleSize(context, [
                                  for (final t in JuryMicTest.values)
                                    _testWords(t).$1,
                                ]),
                              ),
                            ),
                            if (text.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                text,
                                key: const Key('jury_mic_text'),
                                style: _textStyle,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (test == JuryMicTest.refused && _settingsFailed) ...[
                        const SizedBox(height: 6),
                        Text(
                          tr(
                            'Ayarlar açılamadı. Elle: Ayarlar > Vocalart > Mikrofon.',
                            'Settings could not open. By hand: Settings > Vocalart > Microphone.',
                          ),
                          style: _smallStyle,
                        ),
                      ],
                      if (test.running)
                        SizedBox(
                          height: 72,
                          width: double.infinity,
                          child: JuryWave(
                            open: open,
                            level: _jury.level,
                            onHeard: (heard) => _heard.value = heard,
                          ),
                        ),
                      if (test == JuryMicTest.waiting) ..._doorNotes(),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ..._doorButtons(test),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _doorNotes() => [
    const SizedBox(height: 4),
    Text(
      tr(
        'Sessiz bir yerde ayakta dur. Jüri üyeleri kurgusal; görüntüleri ve sesleri yapay zekâ ile üretildi.',
        'Stand somewhere quiet. The members of the jury are fictional; their pictures and voices were made with AI.',
      ),
      style: _textStyle,
    ),
    const SizedBox(height: 10),
    Text(
      tr(
        'Önce mikrofonu deneyelim. Sınavda yalnız sıra sendeyken açılır; sesin telefonda ölçülür, sonucu kapatınca silinir.',
        'Let us try the microphone first. In the exam it opens only on your turn; your voice is measured on the phone and deleted when you close the result.',
      ),
      style: _smallStyle,
    ),
    const SizedBox(height: 6),
    Text(
      tr(
        'İki, üç ve dört ses bu sınavda yok: piyano kayıtları bekleniyor.',
        'Two, three and four notes are not in this exam yet: the piano recordings are awaited.',
      ),
      key: const Key('jury_chords_wait'),
      style: _smallStyle,
    ),
  ];

  List<Widget> _doorButtons(JuryMicTest test) {
    Widget goIn(String label, {bool withMic = true}) => _QuietButton(
      label,
      key: const Key('jury_enter_anyway'),
      onTap: () => unawaited(_jury.enter(withMic: withMic)),
    );
    final anyway = tr('Yine de gir', 'Go in anyway');
    void tryMic() => unawaited(_jury.testMic());
    return switch (test) {
      JuryMicTest.heard => [
        BigButton(
          key: const Key('jury_enter'),
          label: tr('İçeri gir', 'Go in'),
          icon: Ic.arrowRight,
          onPressed: _jury.entering ? null : () => unawaited(_jury.enter()),
        ),
      ],
      JuryMicTest.refused => [
        BigButton(
          key: const Key('jury_settings'),
          label: tr('Ayarları aç', 'Open Settings'),
          onPressed: () => unawaited(_openSettings()),
        ),
        goIn(
          tr('Mikrofonsuz gir', 'Go in without the microphone'),
          withMic: false,
        ),
      ],
      _ => [
        BigButton(
          key: const Key('jury_mic_test'),
          label: test.running
              ? tr('Dinliyorum…', 'Listening…')
              : test == JuryMicTest.waiting
              ? tr('Mikrofonu dene', 'Try the microphone')
              : tr('Yeniden dene', 'Try again'),
          onPressed: test.running || _jury.entering ? null : tryMic,
        ),
        if (test == JuryMicTest.quiet || test == JuryMicTest.failed)
          goIn(anyway),
      ],
    };
  }

  // ---- In the room ----

  Widget _foot(
    BuildContext context,
    double side,
    double titleSize,
    SingerLight light,
  ) {
    final (caps, title, text) = _words();
    final open = _jury.micOpen;
    // In Turkish the film says the words itself.
    final spoken =
        _jury.phase == JuryPhase.speaking && widget.player != null && !Lang.en;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: _footBottom),
      child: Padding(
        padding: EdgeInsets.fromLTRB(side, _footTop, side, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _caps(caps, open, light),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            container: true,
                            liveRegion: !spoken,
                            child: Text(
                              title,
                              key: const Key('jury_title'),
                              style: _titleOf(titleSize),
                            ),
                          ),
                          if (text.isNotEmpty)
                            Text(
                              text,
                              key: const Key('jury_text'),
                              style: _textStyle,
                            ),
                          Expanded(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: open ? 44 : 0,
                              ),
                              child: JuryWave(
                                open: open,
                                level: _jury.level,
                                onHeard: (heard) => _heard.value = heard,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: _gap),
            SizedBox(height: _actionsHeight(context), child: _actions(context)),
          ],
        ),
      ),
    );
  }

  Widget _caps(String caps, bool open, SingerLight light) =>
      ValueListenableBuilder(
        valueListenable: _heard,
        builder: (context, heard, _) {
          final hears = open && heard;
          return Row(
            children: [
              if (open)
                AnimatedContainer(
                  duration: ResoniaMotion.of(context, ResoniaMotion.quick),
                  margin: const EdgeInsets.only(right: 8),
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: light.glow,
                    boxShadow: [
                      BoxShadow(
                        color: light.glow.withValues(alpha: 0.7),
                        blurRadius: hears ? 16 : 10,
                        spreadRadius: hears ? 6 : 2,
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: Text(
                  hears ? tr('Seni duyuyorum', 'I can hear you') : caps,
                  key: const Key('jury_caps'),
                  style: _smallStyle.copyWith(
                    color: hears
                        ? Colors.white
                        : open
                        ? light.dot
                        : null,
                    fontWeight: hears ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      );

  Widget _actions(BuildContext context) {
    final turn = _jury.step.turn;
    final (Widget? main, Widget? second) = switch (_jury.phase) {
      JuryPhase.speaking => (
        _QuietButton(
          tr('Geç', 'Skip'),
          key: const Key('jury_skip'),
          onTap: _jury.next,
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
        _QuietButton(
          tr('Bu soruyu geç', 'Skip this question'),
          key: const Key('jury_skip_question'),
          framed: true,
          onTap: _jury.next,
        ),
      ),
      JuryPhase.paused
          when _jury.micCleanupFailed || _jury.pianoCleanupFailed =>
        (null, null),
      JuryPhase.paused => (
        BigButton(
          key: const Key('jury_resume'),
          label: tr('Devam et', 'Go on'),
          onPressed: () => unawaited(_jury.resume()),
        ),
        _jury.micAllowed
            ? _QuietButton(
                tr('Mikrofonsuz devam et', 'Go on without the microphone'),
                key: const Key('jury_resume_no_mic'),
                framed: true,
                onTap: () => unawaited(_jury.resume(withMic: false)),
              )
            : null,
      ),
      JuryPhase.turn => (
        // The microphone is still open while the finger comes down.
        Listener(
          onPointerDown: (_) => _jury.touch(),
          child: BigButton(
            key: const Key('jury_done'),
            label: switch (turn) {
              JuryTurn.getReady => tr('Hazırım', 'I am ready'),
              JuryTurn.sayName ||
              JuryTurn.sayPiece => tr('Söyledim', 'I said it'),
              // Ends this way up or down, whatever was sung.
              JuryTurn.singRange => tr('Sınırım bu', 'That is my limit'),
              _ => tr('Bitirdim', 'I am done'),
            },
            onPressed: _jury.next,
          ),
        ),
        _jury.canRepeat
            ? _QuietButton(
                tr(
                  'Tekrar rica edebilir miyim?',
                  'May I hear it again, please?',
                ),
                key: const Key('jury_again'),
                framed: true,
                onTap: _jury.again,
              )
            : null,
      ),
      _ => (null, null),
    };
    if (main == null) return const SizedBox.shrink();
    if (second == null) return Align(child: main);
    return largeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              main,
              const SizedBox(height: 8),
              Expanded(child: second),
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: second),
              const SizedBox(width: 10),
              Expanded(child: main),
            ],
          );
  }
}

/// A darker edge the words stand on.
class _Shade extends StatelessWidget {
  const _Shade({
    super.key,
    required this.height,
    required this.colors,
    this.stops,
    this.top = false,
  });
  final double height;
  final bool top;
  final List<Color> colors;
  final List<double>? stops;

  @override
  Widget build(BuildContext context) => Align(
    alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
    child: IgnorePointer(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
            stops: stops,
          ),
        ),
      ),
    ),
  );
}

/// The second choice on the dark foot.
class _QuietButton extends StatelessWidget {
  const _QuietButton(
    this.label, {
    super.key,
    required this.onTap,
    this.framed = false,
  });
  final String label;
  final VoidCallback onTap;
  final bool framed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () {
      tapHaptic(context);
      onTap();
    },
    style: TextButton.styleFrom(
      foregroundColor: Colors.white,
      minimumSize: const Size(double.infinity, 56),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: framed
            ? BorderSide(color: Colors.white.withValues(alpha: 0.6), width: 1.5)
            : BorderSide.none,
      ),
    ),
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 15,
        height: 1.2,
      ),
    ),
  );
}
