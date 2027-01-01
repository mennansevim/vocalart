import 'package:flutter/widgets.dart';

/// The colour of a choir part where the four stand side by side: the
/// conductor's board, its faces, ranges and tables (KORO-KIMLIK-01). It says
/// which part, never how well: no green, amber or red. A part is always
/// named as well, so nobody has to tell it by colour. To change one, change
/// it here; `part_tone_test.dart` checks that they can be told apart and
/// read.
enum PartTone {
  /// Soprano: plum.
  high(
    PartColors(
      fill: Color(0xFF9A4285),
      soft: Color(0xFFF7E4F2),
      ink: Color(0xFF7A2F69),
    ),
    PartColors(
      fill: Color(0xFFB558A0),
      soft: Color(0xFF472843),
      ink: Color(0xFFF0BFE3),
    ),
  ),

  /// Alto: clay.
  middle(
    PartColors(
      fill: Color(0xFFC8713A),
      soft: Color(0xFFFBEBE0),
      ink: Color(0xFF86430F),
    ),
    PartColors(
      fill: Color(0xFFD07F49),
      soft: Color(0xFF473226),
      ink: Color(0xFFF3C7A8),
    ),
  ),

  /// Tenor: petrol.
  low(
    PartColors(
      fill: Color(0xFF006F98),
      soft: Color(0xFFDBEEF6),
      ink: Color(0xFF005877),
    ),
    PartColors(
      fill: Color(0xFF007CA4),
      soft: Color(0xFF123D50),
      ink: Color(0xFF9AD7EC),
    ),
  ),

  /// Bass: light blue.
  lowest(
    PartColors(
      fill: Color(0xFF6592E6),
      soft: Color(0xFFE2EBFC),
      ink: Color(0xFF2C56A8),
    ),
    PartColors(
      fill: Color(0xFF7399E6),
      soft: Color(0xFF223C6E),
      ink: Color(0xFFB9D0FB),
    ),
  );

  const PartTone(this.light, this.dark);
  final PartColors light, dark;

  PartColors of({required bool dark}) => dark ? this.dark : light;
}

@immutable
class PartColors {
  const PartColors({required this.fill, required this.soft, required this.ink});

  /// Bars, dots and the ring of a picture; never under small text.
  final Color fill;

  /// Behind initials and letters, and what is written on it.
  final Color soft, ink;
}
