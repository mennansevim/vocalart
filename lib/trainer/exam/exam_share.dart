import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/ui/stage_tone.dart';
import '../../choir/app/choir_scope.dart' show shareOrigin;
import '../../choir/app/choir_text.dart' show CT;
import '../../choir/app/exam_publish_cards.dart';
import '../../domain/lang.dart';
import '../domain/music.dart' show NoteNotation;
import '../koro/range_ladder.dart' show RangeBounds;
import '../ui/kit.dart';
import 'exam_history.dart';
import 'jury/jury_result_chart.dart';
import 'jury/jury_result_view.dart' show juryWidth;
import 'jury/jury_steps.dart';

/// "Yayınla" on the exam's result (SINAV-YAYIN-01): what will be shown, and
/// to whom, before anything leaves the phone. A choir member can put the
/// percentage on their choir's list; everyone can hand a picture of the
/// result to the phone's own share menu.
Future<void> showExamShareSheet(
  BuildContext context, {
  required ExamRecord record,
  required RangeBounds? range,
  required NoteNotation notation,
}) {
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
          child: ExamShareView(
            record: record,
            range: range,
            notation: notation,
          ),
        ),
      ),
    ),
  );
}

/// Hands the picture to the phone; [origin] is where the menu hangs on iPad.
typedef ExamPictureSharer = Future<void> Function(Uint8List png, Rect? origin);

@visibleForTesting
ExamPictureSharer? debugExamPictureSharer;

Future<void> _sharePicture(Uint8List png, Rect? origin) async {
  if (debugExamPictureSharer case final share?) return share(png, origin);
  final directory = await getTemporaryDirectory();
  // One file, written over each time.
  final file = File('${directory.path}/vocalart-deneme-sinavi.png');
  await file.writeAsBytes(png, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'image/png')],
      sharePositionOrigin: origin,
    ),
  );
}

class ExamShareView extends StatefulWidget {
  const ExamShareView({
    super.key,
    required this.record,
    required this.range,
    required this.notation,
  });
  final ExamRecord record;

  /// Null when it was not measured: the picture then leaves it out.
  final RangeBounds? range;
  final NoteNotation notation;

  @override
  State<ExamShareView> createState() => _ExamShareViewState();
}

class _ExamShareViewState extends State<ExamShareView> {
  final _picture = GlobalKey(), _button = GlobalKey();
  bool _busy = false, _failed = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final origin = switch (_button.currentContext) {
        final BuildContext at => shareOrigin(at),
        null => null,
      };
      final boundary =
          _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: ExamPicture.pixelRatio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await _sharePicture(data!.buffer.asUint8List(), origin);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'exam picture',
        ),
      );
      _failed = true;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final choirs = examPublishChoirs(context);
    final label = tr('Resmi paylaş', 'Share the picture');
    final onPressed = _busy ? null : _share;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            choirs.isEmpty
                ? tr('Sonucunu paylaş', 'Share your result')
                : tr('Sonucunu yayınla', 'Publish your result'),
            style: TT.h2,
          ),
        ),
        const SizedBox(height: 12),
        if (choirs.isNotEmpty) ExamPublishCards(widget.record),
        AppCard(
          hairline: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 90,
                      height: 160,
                      child: FittedBox(
                        child: RepaintBoundary(
                          key: _picture,
                          child: ExamPicture(
                            record: widget.record,
                            range: widget.range,
                            notation: widget.notation,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('Resim olarak', 'As a picture'), style: TT.h3),
                        const SizedBox(height: 4),
                        Text(
                          tr(
                            'WhatsApp, Instagram ya da başka bir uygulamayı telefonun paylaşım menüsünden sen seçersin.',
                            'You choose WhatsApp, Instagram or another app in the phone’s share menu.',
                          ),
                          style: TT.small.copyWith(color: TC.ink),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.range == null
                              ? tr(
                                  'Resimde genel yüzden ve bölüm yüzdelerin var; adın yok.',
                                  'It shows your overall and section percentages, not your name.',
                                )
                              : tr(
                                  'Resimde genel yüzden, bölüm yüzdelerin ve ses genişliğin var; adın yok.',
                                  'It shows your overall and section percentages and your vocal range, not your name.',
                                ),
                          key: const Key('exam_picture_holds'),
                          style: TT.small.copyWith(color: TC.ink),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              KeyedSubtree(
                key: _button,
                // One main button: publishing, where there is a choir.
                child: choirs.isEmpty
                    ? BigButton(
                        key: const Key('exam_picture_share'),
                        label: label,
                        busy: _busy,
                        onPressed: onPressed,
                      )
                    : SoftButton(
                        key: const Key('exam_picture_share'),
                        label: label,
                        onPressed: onPressed,
                      ),
              ),
              if (_failed)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      tr(
                        'Resim paylaşılamadı. Yeniden dene.',
                        'The picture could not be shared. Try again.',
                      ),
                      key: const Key('exam_picture_problem'),
                      style: TT.small.copyWith(color: TC.red),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The picture itself, 1080 × 1920: a story on Instagram, and still easy to
/// read in WhatsApp. It always looks the same, whatever the phone's theme
/// and type size. No name, choir, piece or juror, and it says that this is
/// the app's own measurement.
class ExamPicture extends StatelessWidget {
  const ExamPicture({
    super.key,
    required this.record,
    required this.range,
    required this.notation,
  });
  final ExamRecord record;
  final RangeBounds? range;
  final NoteNotation notation;

  static const size = Size(360, 640);
  static const pixelRatio = 3.0;

  /// Instagram lays its own controls over the top and bottom of a story.
  static const _clear = EdgeInsets.fromLTRB(26, 84, 26, 114);

  @override
  Widget build(BuildContext context) {
    final colors = StageTone.exam.light;
    final day =
        '${CT.of(context).dayMonth(record.at)} ${record.at.toLocal().year}';
    TextStyle white(TextStyle style, double size) =>
        style.copyWith(color: Colors.white, fontSize: size);
    return Semantics(
      image: true,
      label:
          tr(
            'Paylaşılacak resim: deneme sınavı sonucu yüzde ${record.overall}. Tek ses yüzde ${record.singleTone}, ezgi yüzde ${record.melody}, ritim yüzde ${record.rhythm}.',
            'The picture to share: mock exam result ${record.overall} percent. Single notes ${record.singleTone} percent, melody ${record.melody} percent, rhythm ${record.rhythm} percent.',
          ) +
          (range == null
              ? ''
              : tr(
                  ' Ses genişliği ${juryWidth(range!)}.',
                  ' Vocal range ${juryWidth(range!)}.',
                )),
      excludeSemantics: true,
      child: MediaQuery.withNoTextScaling(
        child: StageTheme(
          colors: colors,
          child: Container(
            width: size.width,
            height: size.height,
            color: colors.field,
            padding: _clear,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: size.width - _clear.horizontal,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Vocalart',
                      textAlign: TextAlign.center,
                      style: white(TT.h2, 26),
                    ),
                    Text(
                      tr('Deneme sınavı sonucum', 'My mock exam result'),
                      textAlign: TextAlign.center,
                      style: white(TT.body, 17),
                    ),
                    const SizedBox(height: 14),
                    JuryArc(record.overall / 100, 1),
                    const SizedBox(height: 8),
                    JuryBar(JurySection.singleTone, record.singleTone / 100, 1),
                    JuryBar(JurySection.melody, record.melody / 100, 1),
                    JuryBar(JurySection.rhythm, record.rhythm / 100, 1),
                    if (range case final bounds?) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                        decoration: BoxDecoration(
                          color: colors.deep,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: JuryKeys(bounds, notation),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      day,
                      textAlign: TextAlign.center,
                      style: white(TT.small, 15),
                    ),
                    Text(
                      tr(
                        'Uygulamadaki otomatik ölçüm. Gerçek bir jüri ya da okul notu değildir.',
                        'Measured automatically in the app. Not a mark from a real jury or school.',
                      ),
                      textAlign: TextAlign.center,
                      style: white(TT.small, 15),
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
