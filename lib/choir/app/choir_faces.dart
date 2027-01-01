import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/resonia_theme.dart';
import '../../trainer/ui/kit.dart';
import '../domain/choir.dart';
import '../domain/choir_identity.dart';
import 'choir_arc.dart';
import 'choir_text.dart';
import 'identity_text.dart';
import 'singer_face.dart';

/// The choir as it stands, every singer by face: sections side by side
/// around the conductor's place, where the number of singers is written. The
/// same half circle as on the choir's home page ([arcSeats]).
class ChoirFaces extends StatelessWidget {
  const ChoirFaces({
    super.key,
    required this.singers,
    required this.choirId,
    required this.onSinger,
    this.lit,
  });

  /// The part to point at: the others step back. Null shows all alike.
  final ChoirPart? lit;

  /// Section by section.
  final List<RosterSinger> singers;
  final String choirId;
  final ValueChanged<RosterSinger> onSinger;

  static const _largest = 50.0, _widest = 440.0;

  /// How far a tap may be from the middle of a face: small faces stand
  /// close, so the nearest one is meant.
  static const _reach = 26.0;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final at = arcSeats(singers.length);
    var gap = double.infinity;
    for (var i = 0; i < at.length; i++) {
      for (var j = i + 1; j < at.length; j++) {
        gap = math.min(gap, (at[i] - at[j]).distance);
      }
    }
    final top = at.map((o) => o.dy).reduce(math.max);
    return LayoutBuilder(
      builder: (context, box) {
        final width = math.min(box.maxWidth, _widest);
        // Faces as large as the closest two allow, with a little air.
        final face = gap.isInfinite
            ? _largest
            : math.min(_largest, gap * 0.92 * width / 2 / (1 + gap * 0.46));
        final radius = (width - face) / 2;
        final height = top * radius + face;
        Offset middle(int i) =>
            Offset(width / 2, height - face / 2) +
            Offset(at[i].dx, -at[i].dy) * radius;
        return Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // A screen reader finds every singer by name in the
            // singers' section.
            excludeFromSemantics: true,
            onTapUp: (tap) {
              var best = 0;
              for (var i = 1; i < at.length; i++) {
                if ((middle(i) - tap.localPosition).distance <
                    (middle(best) - tap.localPosition).distance) {
                  best = i;
                }
              }
              if ((middle(best) - tap.localPosition).distance > _reach) return;
              tapHaptic(context);
              onSinger(singers[best]);
            },
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(
                children: [
                  for (final (i, s) in singers.indexed)
                    Positioned(
                      left: middle(i).dx - face / 2,
                      top: middle(i).dy - face / 2,
                      child: AnimatedOpacity(
                        duration: ResoniaMotion.quick,
                        opacity: lit == null || s.part == lit ? 1 : 0.22,
                        child: SingerFace(
                          s,
                          choirId: choirId,
                          size: face,
                          ring: face >= 30,
                        ),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: MergeSemantics(
                      key: const Key('fact_singers'),
                      child: Column(
                        children: [
                          Text(
                            '${lit == null ? singers.length : singers.where((s) => s.part == lit).length}',
                            style: TT.h1.copyWith(height: 1),
                            textScaler: TextScaler.noScaling,
                          ),
                          Text(
                            lit == null
                                ? text.singerCount
                                : text.partName(lit!),
                            style: TT.small,
                            textScaler: TextScaler.noScaling,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
