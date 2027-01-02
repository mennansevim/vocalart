import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../online/online_section.dart' show runOnline;
import 'choir_scope.dart';
import 'choir_text.dart';
import 'identity_text.dart';

/// Kept large enough for the card's big picture on a dense screen.
const facePixels = 480;

var _choosing = false;

/// Lets the conductor choose a picture of a singer and keeps it with their
/// notes.
Future<void> choosePhoto(
  BuildContext context, {
  required String choirId,
  required String singerId,
}) async {
  final roster = ChoirScope.read(context).store.roster;
  final cut = await pickFace(context, crumb: CT.of(context).boardTab);
  if (cut == null || !context.mounted) return;
  await runOnline(context, () => roster.setPhoto(choirId, singerId, cut));
}

/// Choose a picture and place the face in the circle; null when given up.
/// Only the cut-out comes back, as a new picture: the original, its place
/// and its date do not.
Future<Uint8List?> pickFace(
  BuildContext context, {
  required String crumb,
}) async {
  final scope = ChoirScope.read(context);
  final text = CT.of(context);
  final files = scope.files;
  if (files is! PhotoFiles) return null;
  final nav = Navigator.of(context);
  // A second tap while the chooser opens would fail the first choice.
  if (_choosing) return null;
  _choosing = true;
  ui.Image? image;
  try {
    final bytes = await (files as PhotoFiles).pickPhoto();
    if (bytes == null) return null;
    image = await readPicture(bytes);
  } catch (_) {
    // A picture that is only in iCloud and cannot be fetched, for one: said
    // below like one that cannot be read.
    image = null;
  } finally {
    _choosing = false;
  }
  final picture = image;
  if (!context.mounted) {
    picture?.dispose();
    return null;
  }
  if (picture == null) {
    toast(context, text.photoUnreadable);
    return null;
  }
  // A word about the picture before would lie over the button.
  ScaffoldMessenger.of(context).removeCurrentSnackBar();
  final cut = await nav.push<Uint8List>(
    MaterialPageRoute(
      builder: (_) => FaceCropScreen(image: picture, crumb: crumb),
    ),
  );
  picture.dispose();
  return cut;
}

/// The picture, no larger than is useful; null when it cannot be read.
Future<ui.Image?> readPicture(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (w, h) {
        const most = 1600;
        final long = math.max(w, h);
        return long <= most
            ? const ui.TargetImageSize()
            : w >= h
            ? const ui.TargetImageSize(width: most)
            : const ui.TargetImageSize(height: most);
      },
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  } catch (_) {
    // Whatever the decoder throws, the file is no picture to us.
    return null;
  }
}

/// [from] of [image] as a square PNG.
Future<Uint8List> cutFace(ui.Image image, Rect from) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(
    image,
    from,
    Rect.fromLTWH(0, 0, facePixels.toDouble(), facePixels.toDouble()),
    Paint()..filterQuality = FilterQuality.medium,
  );
  final picture = recorder.endRecording();
  final small = await picture.toImage(facePixels, facePixels);
  picture.dispose();
  final data = await small.toByteData(format: ui.ImageByteFormat.png);
  small.dispose();
  return data!.buffer.asUint8List();
}

/// Drag and pinch until the face fills the circle.
class FaceCropScreen extends StatefulWidget {
  const FaceCropScreen({super.key, required this.image, required this.crumb});
  final ui.Image image;
  final String crumb;
  @override
  State<FaceCropScreen> createState() => _FaceCropScreenState();
}

class _FaceCropScreenState extends State<FaceCropScreen> {
  final _view = TransformationController();

  /// Its own copy: the caller's may go while this page slides out.
  late final ui.Image _image = widget.image.clone();
  double? _side;
  var _busy = false;

  /// The picture at the size where its short side fills the circle.
  Size _cover(double side) {
    final w = _image.width.toDouble(), h = _image.height.toDouble();
    final scale = side / math.min(w, h);
    return Size(w * scale, h * scale);
  }

  void _place(double side) {
    if (_side == side) return;
    _side = side;
    final size = _cover(side);
    // A face is rarely in the exact middle of a tall picture.
    _view.value = Matrix4.translationValues(
      -(size.width - side) / 2,
      -(size.height - side) * 0.3,
      0,
    );
  }

  void _zoom(double by) {
    final side = _side!;
    final middle = _view.toScene(Offset(side / 2, side / 2));
    final scale = (_view.value.getMaxScaleOnAxis() * by).clamp(1.0, 5.0);
    final size = _cover(side);
    double at(double m, double whole) =>
        (side / 2 - m * scale).clamp(side - whole * scale, 0.0);
    _view.value = Matrix4.identity()
      ..translateByDouble(
        at(middle.dx, size.width),
        at(middle.dy, size.height),
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  Future<void> _use() async {
    final side = _side!;
    setState(() => _busy = true);
    final a = _view.toScene(Offset.zero);
    final b = _view.toScene(Offset(side, side));
    final back = math.min(_image.width, _image.height) / side;
    final cut = await cutFace(
      _image,
      Rect.fromPoints(a * back, b * back).intersect(
        Rect.fromLTWH(0, 0, _image.width.toDouble(), _image.height.toDouble()),
      ),
    );
    if (mounted) Navigator.of(context).pop(cut);
  }

  @override
  void dispose() {
    _view.dispose();
    _image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    return Scaffold(
      backgroundColor: TC.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CrumbBar(
              crumb: widget.crumb,
              backLabel: MaterialLocalizations.of(context).backButtonTooltip,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Semantics(
                header: true,
                child: Text(text.placeFace, style: TT.h1),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final side = math.min(box.maxWidth, box.maxHeight);
                    _place(side);
                    final size = _cover(side);
                    return Center(
                      child: SizedBox.square(
                        dimension: side,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              InteractiveViewer(
                                key: const Key('face_crop'),
                                transformationController: _view,
                                constrained: false,
                                minScale: 1,
                                maxScale: 5,
                                child: SizedBox(
                                  width: size.width,
                                  height: size.height,
                                  child: RawImage(
                                    image: _image,
                                    fit: BoxFit.fill,
                                  ),
                                ),
                              ),
                              IgnorePointer(
                                child: CustomPaint(
                                  painter: _Mask(
                                    TC.canvas.withValues(alpha: 0.72),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            // Pinching needs two fingers; the buttons need one.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextLink(
                  text.zoomOut,
                  key: const Key('face_smaller'),
                  onTap: () => _zoom(1 / 1.25),
                ),
                const SizedBox(width: 20),
                TextLink(
                  text.zoomIn,
                  key: const Key('face_larger'),
                  onTap: () => _zoom(1.25),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: BigButton(
                key: const Key('face_use'),
                label: text.usePhoto,
                onPressed: _busy ? null : _use,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Everything outside the circle steps back.
class _Mask extends CustomPainter {
  const _Mask(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(box),
        Path()..addOval(box),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Mask old) => old.color != color;
}
