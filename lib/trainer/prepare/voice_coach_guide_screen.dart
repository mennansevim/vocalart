import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme/resonia_theme.dart';
import '../../app/ui/stage_tone.dart';
import '../../domain/lang.dart';
import '../app/scope.dart';
import '../ui/exercise_header.dart';
import '../ui/kit.dart';
import 'breath_screen.dart';
import 'voice_coach_figure.dart';

/// The maker's introduction this page retells in short
/// (docs/product/SES_KOCU_2027-01-02.md).
const voiceCoachVideoUrl = 'https://www.youtube.com/watch?v=D0HX88GedFA&t=3s';
const voiceCoachProductUrl =
    'https://www.trendyol.com/vocalization/ses-kocu-p-988504316'
    '?boutiqueId=61&merchantId=120868';

/// What happens with [closed] buttons pressed, in a title and a line.
({String title, String text}) voiceCoachStage(int closed) => switch (closed) {
  0 => (
    title: tr('Düğmelerin hepsi açık', 'All buttons open'),
    text: tr(
      'Bir pipete üfler gibi: nefes ağzından aparata girer, açık düğmelerden çıkar. “U” sesiyle düz bir ses tut.',
      'Like blowing through a straw: the breath enters the device from your mouth and leaves through the open buttons. Hold one steady note on “oo”.',
    ),
  ),
  1 => (
    title: tr('1. düğme kapalı', 'Button 1 closed'),
    text: tr(
      'Dudağına en uzak düğmeyle başla. Çıkış biraz daraldı; aynı “u” sesini aynı rahatlıkla sürdür.',
      'Start with the button farthest from your lips. The way out is a little narrower; keep the same “oo” just as relaxed.',
    ),
  ),
  2 => (
    title: tr('2 düğme kapalı', '2 buttons closed'),
    text: tr(
      'Sıradaki düğmeye bas. Daha çok üfleme, boğazını sıkma.',
      'Press the next button. Do not blow harder or squeeze your throat.',
    ),
  ),
  3 => (
    title: tr('3 düğme kapalı', '3 buttons closed'),
    text: tr(
      'Tek çıkış kaldı. Çoğu kişi buraya kadar rahat ses çıkarır.',
      'One way out is left. Most people can still make a sound easily here.',
    ),
  ),
  _ => (
    title: tr('4 düğme kapalı', 'All 4 buttons closed'),
    text: tr(
      'Ağız yolu kapandı, nefes ve ses burnundan gider. İlk denemede ses çıkmayabilir, bu olağan. Zorlama, 3 düğmeye dön.',
      'The mouth is closed off, so breath and sound go through your nose. No sound at first is normal. Do not force it, go back to 3 buttons.',
    ),
  ),
};

/// The voice coach's own round button, for a page header: its guide, and from
/// there the breathing exercise with the device.
class VoiceCoachButton extends StatelessWidget {
  const VoiceCoachButton({super.key});

  Future<void> _open(BuildContext context) async {
    final store = TrainerScope.read(context).store;
    final navigator = Navigator.of(context);
    final use = await navigator.push<bool>(
      MaterialPageRoute(builder: (_) => const VoiceCoachGuideScreen()),
    );
    if (use != true || !navigator.mounted) return;
    store.setBreathWithVoiceCoach(true);
    await navigator.push<Object?>(
      MaterialPageRoute(
        builder: (_) => const BreathScreen(stepLabel: '', lessonNext: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = familyTint(StageTone.direction);
    return Semantics(
      container: true,
      button: true,
      label: tr('Vocalization Ses Koçu', 'Vocalization voice coach'),
      excludeSemantics: true,
      onTap: () => _open(context),
      child: InkWell(
        key: const Key('open_voice_coach'),
        customBorder: const CircleBorder(),
        onTap: () {
          tapHaptic(context);
          _open(context);
        },
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: Border.all(color: ink, width: 1.5),
              ),
              child: VoiceCoachGlyph(color: ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Introduces the Vocalization voice coach, a small device some singers
/// breathe and sing through, and shows how it is used: a moving picture of
/// the buttons and the way of the breath, then the steps. Pops `true` when
/// the learner wants to practise with it.
class VoiceCoachGuideScreen extends StatefulWidget {
  const VoiceCoachGuideScreen({super.key, this.openLink});

  /// Opens a web page; replaced in tests.
  final Future<bool> Function(Uri)? openLink;

  @override
  State<VoiceCoachGuideScreen> createState() => _VoiceCoachGuideScreenState();
}

class _VoiceCoachGuideScreenState extends State<VoiceCoachGuideScreen> {
  int _closed = 0;

  /// One breath per step until the learner picks a step.
  bool _auto = true;
  bool _playing = true;

  void _nextStep() {
    if (!_auto || !mounted) return;
    setState(() => _closed = (_closed + 1) % (voiceCoachButtonCount + 1));
  }

  Future<void> _open(String url) async {
    final open =
        widget.openLink ??
        (Uri u) => launchUrl(u, mode: LaunchMode.externalApplication);
    var opened = false;
    try {
      opened = await open(Uri.parse(url));
    } catch (_) {
      // Told below, like a refusal.
    }
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            'Sayfa açılamadı. Tekrar dene.',
            'The page did not open. Try again.',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final colors = StageTone.direction.of(dark: TC.isDark);
    final still = ResoniaMotion.reduced(context);
    return StageTheme(
      colors: colors,
      child: Scaffold(
        backgroundColor: TC.canvas,
        body: SafeArea(
          child: Column(
            children: [
              ExerciseHeader(
                category: tr('Nefes aparatı', 'Breathing device'),
                title: tr('Vocalization Ses Koçu', 'Vocalization voice coach'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView(
                  key: const Key('voice_coach_guide'),
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    Text(
                      tr(
                        'İçine “u” diyerek üflediğin, dört düğmeli küçük bir boru.',
                        'A small tube with four buttons that you sing “oo” into.',
                      ),
                      style: TT.body,
                    ),
                    const SizedBox(height: 16),
                    Stack(
                      children: [
                        Semantics(
                          image: true,
                          label: _closed == voiceCoachButtonCount
                              ? tr(
                                  'Yandan bir şarkıcı, dudağında Ses Koçu; altında aparatın kesiti. Nefes burundan girer, burundan çıkar.',
                                  'A singer from the side with the device at their lips, and the device cut open below. Breath comes in and goes out through the nose.',
                                )
                              : tr(
                                  'Yandan bir şarkıcı, dudağında Ses Koçu; altında aparatın kesiti. Nefes burundan girer, açık düğmelerden çıkar.',
                                  'A singer from the side with the device at their lips, and the device cut open below. Breath comes in through the nose and leaves through the open buttons.',
                                ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: ColoredBox(
                              color: colors.field,
                              child: VoiceCoachScene(
                                closed: _closed,
                                playing: _playing,
                                onBreath: _nextStep,
                              ),
                            ),
                          ),
                        ),
                        // Nothing moves with reduced motion: nothing to stop.
                        if (!still)
                          Positioned(
                            right: 4,
                            top: 4,
                            child: IconButton(
                              key: const Key('voice_coach_play'),
                              tooltip: _playing
                                  ? tr(
                                      'Animasyonu durdur',
                                      'Stop the animation',
                                    )
                                  : tr(
                                      'Animasyonu oynat',
                                      'Play the animation',
                                    ),
                              constraints: const BoxConstraints.tightFor(
                                width: 48,
                                height: 48,
                              ),
                              onPressed: () => setState(() {
                                _playing = !_playing;
                                if (_playing) _auto = true;
                              }),
                              icon: Icon(
                                _playing ? Ic.pause : Ic.play,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr('Kapalı düğme sayısı', 'Buttons closed'),
                      style: TT.label,
                    ),
                    const SizedBox(height: 6),
                    VoiceCoachKeys(
                      key: const Key('voice_coach_steps'),
                      closed: _closed,
                      onChanged: (n) => setState(() {
                        _closed = n;
                        _auto = false;
                      }),
                    ),
                    const SizedBox(height: 12),
                    // All five texts hold the place, so the page below does
                    // not jump at each step.
                    Stack(
                      children: [
                        for (var n = 0; n <= voiceCoachButtonCount; n++)
                          Visibility(
                            visible: n == _closed,
                            maintainSize: true,
                            maintainState: true,
                            maintainAnimation: true,
                            child: _StageText(voiceCoachStage(n)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    SectionHead(title: tr('Aparatı tanı', 'Know the device')),
                    _DevicePhoto(colors: colors),
                    const SizedBox(height: 24),
                    SectionHead(
                      title: tr('Nasıl kullanılır?', 'How to use it'),
                    ),
                    for (final (i, step) in _steps.indexed)
                      _Step(number: i + 1, text: step),
                    const SizedBox(height: 14),
                    SectionHead(
                      title: tr(
                        'Ne işe yarar, ne zaman?',
                        'What it is for, and when',
                      ),
                    ),
                    Text(
                      tr(
                        'Düğmeler kapandıkça nefesin çıkışı daralır; sesi boğazdan sıkmadan, nefesle taşımayı çalışırsın. Ses ısınmasında ve uzun konuşma ya da prova aralarında. Arada bir dakika, “u” sesiyle siren gibi yukarı aşağı kaymayı dene. Alıştıkça etütlerini ve şarkılarını da aparatın içine “u” diye söyleyebilirsin.',
                        'Each closed button narrows the way out, so you practise carrying the sound on the breath, not from a tight throat. Use it while warming up, and in breaks of long talking or rehearsing. In a break, try sliding up and down like a siren on “oo” for a minute. Once used to it, you can sing your studies and songs into the device on “oo”.',
                      ),
                      style: TT.body,
                    ),
                    const SizedBox(height: 16),
                    TipRow(
                      tr(
                        'Zorlanırsan, başın dönerse ya da boğazın acırsa dur. Ağzına değdiği için aparatını kimseyle paylaşma, kullandıktan sonra temizle.',
                        'Stop if it strains you, you feel dizzy or your throat hurts. It touches your mouth: do not share it, and clean it after use.',
                      ),
                    ),
                    const SizedBox(height: 24),
                    SectionHead(
                      title: tr(
                        'Çalışırken en çok kaç düğme?',
                        'How many buttons at most?',
                      ),
                    ),
                    Text(
                      tr(
                        'Nefes çalışması hepsi açık başlar, düğmeleri sırayla bu sayıya kadar kapattırır. Herkesin rahat ettiği sayı farklıdır.',
                        'The breathing exercise starts with all open and has you close them one by one up to this number. The comfortable number differs from person to person.',
                      ),
                      style: TT.body,
                    ),
                    const SizedBox(height: 10),
                    VoiceCoachKeys(
                      key: const Key('voice_coach_most'),
                      closed: store.voiceCoachButtons,
                      withNone: false,
                      onChanged: store.setVoiceCoachButtons,
                    ),
                    const SizedBox(height: 24),
                    RowGroup(
                      children: [
                        GroupRow(
                          key: const Key('voice_coach_video'),
                          leading: const TintIcon(
                            Ic.play,
                            tone: StageTone.direction,
                          ),
                          title: tr('Tanıtım videosu', 'Introduction video'),
                          subtitle: tr(
                            'YouTube · Türkçe, 30 dk',
                            'YouTube · in Turkish, 30 min',
                          ),
                          onTap: () => _open(voiceCoachVideoUrl),
                        ),
                        GroupRow(
                          key: const Key('voice_coach_product'),
                          leading: const TintIcon(
                            Ic.info,
                            tone: StageTone.direction,
                          ),
                          title: tr('Ürün sayfası', 'Product page'),
                          subtitle: tr(
                            'Trendyol · ayrı satılır',
                            'Trendyol · sold separately',
                          ),
                          onTap: () => _open(voiceCoachProductUrl),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      tr(
                        'Taslak anlatım: ürünün tanıtım videosundan özetlendi, eğitimci onayı bekliyor. Nefes çalışması aparatsız da yapılır. Uygulama aparatı ya da sesini ölçmez; bu bir tedavi değildir.',
                        'Draft guide: a summary of the product’s introduction video, awaiting educator approval. The breathing exercise works without the device too. The app measures neither the device nor your voice; this is not a treatment.',
                      ),
                      style: TT.small,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: BigButton(
                  key: const Key('voice_coach_use'),
                  label: tr('Ses Koçu ile çalış', 'Practise with it'),
                  icon: Ic.lungs,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static List<String> get _steps => [
    tr(
      'Logo ve düğmeler yukarı baksın. Hilal biçimli ucu dudaklarının arasına al.',
      'Hold it with the logo and buttons facing up. Put the crescent-shaped end between your lips.',
    ),
    tr(
      'Omuzlarını kaldırmadan, karnına doğru nefes al.',
      'Breathe in low, without lifting your shoulders.',
    ),
    tr(
      'Düğmeler açıkken “u” sesiyle düz ve rahat bir ses tut.',
      'With the buttons open, hold one steady, easy note on “oo”.',
    ),
    tr(
      'Her birkaç nefeste bir düğme daha kapat: önce dudağına en uzak olan, sonra sıradaki. Basınca düğme alttan çıkar; açmak için alttan geri it.',
      'Every few breaths, close one more button: the farthest from your lips first, then the next. A pressed button comes out underneath; push it back up to open it.',
    ),
    tr(
      'Sesin rahat çıktığı sayıda kal. Hepsini kapatman gerekmez.',
      'Stay at the number where the sound comes easily. You need not close them all.',
    ),
  ];
}

/// The real device, cut out of a photograph, with its parts named.
class _DevicePhoto extends StatelessWidget {
  const _DevicePhoto({required this.colors});
  final StageColors colors;

  @override
  Widget build(BuildContext context) {
    Widget part(int flex, String name, TextAlign align) => Expanded(
      flex: flex,
      child: Text(
        name,
        textAlign: align,
        style: TT.label.copyWith(color: Colors.white),
      ),
    );
    return Container(
      key: const Key('voice_coach_photo'),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      decoration: BoxDecoration(
        color: colors.field,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Image.asset(
            'assets/voice_coach/device.webp',
            filterQuality: FilterQuality.medium,
            semanticLabel: tr(
              'Ses Koçu’nun üstten fotoğrafı: solda hilal biçimli ağız ucu, ortada dört yuvarlak düğme, sağda ip deliği.',
              'The device photographed from above: a crescent-shaped mouth end on the left, four round buttons in the middle, a loop for the cord on the right.',
            ),
          ),
          const SizedBox(height: 10),
          // Each name stands under its part.
          ExcludeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                part(3, tr('Ağız ucu', 'Mouth end'), TextAlign.left),
                part(5, tr('Dört düğme', 'Four buttons'), TextAlign.center),
                part(2, tr('İp deliği', 'Cord loop'), TextAlign.right),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StageText extends StatelessWidget {
  const _StageText(this.stage);
  final ({String title, String text}) stage;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(stage.title, style: TT.h3),
      const SizedBox(height: 4),
      Text(stage.text, style: TT.body),
    ],
  );
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});
  final int number;
  final String text;
  @override
  Widget build(BuildContext context) {
    final (fill, ink) = familyTint(StageTone.direction);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
            child: Text(
              '$number',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(text, style: TT.body.copyWith(color: TC.ink)),
            ),
          ),
        ],
      ),
    );
  }
}
