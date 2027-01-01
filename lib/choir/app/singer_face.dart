import 'dart:io';

import 'package:flutter/material.dart';

import '../../app/ui/part_tone.dart';
import '../../trainer/ui/kit.dart';
import '../domain/choir.dart';
import '../domain/choir_identity.dart';
import 'choir_scope.dart';

/// The colours of [part]; someone without a part is neutral.
PartColors partColors(ChoirPart? part) => part == null
    ? PartColors(fill: TC.faint, soft: TC.line, ink: TC.body)
    : PartTone.values[part.index].of(dark: TC.isDark);

/// "Ayşe Kaya" → "AK"; one name gives one letter.
String initialsOf(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  final ends = words.length > 1 ? [words.first, words.last] : words;
  return trCaps([for (final w in ends) w.characters.take(1)].join());
}

/// A singer as a round picture, or their initials on their part's colour.
/// The name is always written beside it, so a screen reader skips the face.
class SingerFace extends StatelessWidget {
  const SingerFace(
    this.singer, {
    super.key,
    required this.choirId,
    this.size = 36,
    this.ring = false,
  });
  final RosterSinger singer;
  final String choirId;
  final double size;

  /// A ring in the part's colour: where the part is not written beside it.
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final path = ChoirScope.of(
      context,
    ).store.roster.photoPath(choirId, singer.id);
    return FaceCircle(
      image: path == null ? null : FileImage(File(path)),
      name: singer.name,
      part: singer.part,
      size: size,
      ring: ring,
    );
  }
}

/// [image] in a circle; the initials of [name] without one.
class FaceCircle extends StatelessWidget {
  const FaceCircle({
    super.key,
    required this.image,
    required this.name,
    required this.part,
    this.size = 36,
    this.ring = false,
  });
  final ImageProvider? image;
  final String name;
  final ChoirPart? part;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final c = partColors(part);
    final letters = Container(
      color: size < 20 ? c.fill : c.soft,
      alignment: Alignment.center,
      // Nobody reads letters in a dot.
      child: size < 20
          ? null
          : Text(
              initialsOf(name),
              textScaler: TextScaler.noScaling,
              style: TT.title.copyWith(
                color: c.ink,
                fontSize: size * 0.36,
                height: 1,
              ),
            ),
    );
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(ring ? 2 : 0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: ring ? c.fill : null,
        ),
        child: ClipOval(
          child: switch (image) {
            null => letters,
            final picture => Image(
              image: ResizeImage.resizeIfNeeded(
                (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
                null,
                picture,
              ),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => letters,
            ),
          },
        ),
      ),
    );
  }
}

/// A few faces over one another, for a line about several singers.
class FaceStack extends StatelessWidget {
  const FaceStack(
    this.singers, {
    super.key,
    required this.choirId,
    this.most = 3,
    this.size = 30,
  });
  final List<RosterSinger> singers;
  final String choirId;
  final int most;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shown = singers.take(most).toList();
    final step = size * 0.68;
    return SizedBox(
      width: size + 4 + step * (shown.length - 1),
      height: size + 4,
      child: Stack(
        children: [
          for (final (i, s) in shown.indexed)
            PositionedDirectional(
              start: i * step,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: TC.card,
                  shape: BoxShape.circle,
                ),
                child: SingerFace(s, choirId: choirId, size: size),
              ),
            ),
        ],
      ),
    );
  }
}

/// A part's letter on its own colour, before a line about that part.
class PartMark extends StatelessWidget {
  const PartMark(this.part, {super.key, this.size = 36});
  final ChoirPart part;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = partColors(part);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.soft,
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Text(
          'SATB'[part.index],
          textScaler: TextScaler.noScaling,
          style: TT.title.copyWith(color: c.ink, height: 1),
        ),
      ),
    );
  }
}
