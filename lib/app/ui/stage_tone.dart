import 'package:flutter/widgets.dart';

/// The colours one exercise family paints its page with: the stage, the main
/// button, the progress bar and the chips. Every family keeps the same
/// lightness and calm and only turns the hue, so no single colour rules the
/// app. To change a family's colour, change it here and nowhere else.
///
/// White text reads on [field] and [deep] (4.5:1), [ink] reads on [soft] and
/// on the page; `stage_tone_test.dart` checks each of them.
@immutable
class StageColors {
  const StageColors({
    required this.field,
    required this.deep,
    required this.lift,
    required this.soft,
    required this.ink,
    this.action,
    this.page,
    this.singer,
  });

  /// The stage, and the main button where there is no [action].
  final Color field;

  /// The dark band the objects stand on.
  final Color deep;

  /// The pale half circle behind them, and a missed jelly.
  final Color lift;

  /// A chip's fill, and the text, icon or thin line in the family's colour.
  final Color soft, ink;

  /// The main button's own fill, also the word that the microphone is open.
  /// Too light for text or a thin bar on a light page: those take [ink].
  final Color? action;

  /// The page behind it all; null keeps the app's own.
  final Color? page;

  /// The empty part of a progress bar on [page].
  Color get rail => Color.lerp(soft, ink, 0.14)!;

  /// The light of an open microphone; null is the voice family's.
  final SingerLight? singer;

  /// The stage's own colours mixed towards [other]; chips and text keep
  /// theirs.
  StageColors towards(Color other, double t) => StageColors(
    field: Color.lerp(field, other, t)!,
    deep: Color.lerp(deep, other, t)!,
    lift: Color.lerp(lift, other, t)!,
    soft: soft,
    ink: ink,
    action: action,
    page: page,
    singer: singer,
  );
}

/// The light on the stage while the microphone is open for the singer. It shows that and the input level, never a verdict.
@immutable
class SingerLight {
  const SingerLight({
    required this.dot,
    required this.glow,
    this.night = const Color(0xFF1C0424),
  });

  static const _light = SingerLight(
    dot: Color(0xFFFFE9F8),
    glow: Color(0xFFF27FD2),
  );
  static const _dark = SingerLight(
    dot: Color(0xFFFAD0EE),
    glow: Color(0xFFDB6CBC),
  );

  /// The light that belongs to a stage painted with [colors].
  static SingerLight of(StageColors colors, {required bool dark}) =>
      colors.singer ?? (dark ? _dark : _light);

  /// The stage turns towards this while the singer sings.
  final Color night;

  /// The dots, and the glow behind them.
  final Color dot, glow;
}

enum StageTone {
  /// Rhythm: tapping, clapping, rhythm dictation. The app's own blue.
  rhythm(
    StageColors(
      field: Color(0xFF3A6CC4),
      deep: Color(0xFF2C59A8),
      lift: Color(0xFF7CA0E2),
      soft: Color(0xFFDCE9FF),
      ink: Color(0xFF2A5BB2),
    ),
    StageColors(
      field: Color(0xFF2F5AA6),
      deep: Color(0xFF234784),
      lift: Color(0xFF6488CB),
      soft: Color(0xFF1D3E73),
      ink: Color(0xFF9CC2FF),
    ),
  ),

  /// Which way: two notes, a tune's shape, whole or half step. Petrol.
  direction(
    StageColors(
      field: Color(0xFF227486),
      deep: Color(0xFF1A5E6E),
      lift: Color(0xFF68B0BE),
      soft: Color(0xFFDAF0F4),
      ink: Color(0xFF1A5E6E),
    ),
    StageColors(
      field: Color(0xFF1F6373),
      deep: Color(0xFF174E5B),
      lift: Color(0xFF4E93A1),
      soft: Color(0xFF173F4A),
      ink: Color(0xFF8FD0DD),
    ),
  ),

  /// How far: intervals, scales, degrees and the mixed round. Violet.
  distance(
    StageColors(
      field: Color(0xFF6D60B8),
      deep: Color(0xFF594D9E),
      lift: Color(0xFFA198DC),
      soft: Color(0xFFE9E5FA),
      ink: Color(0xFF594D9E),
    ),
    StageColors(
      field: Color(0xFF574C9A),
      deep: Color(0xFF453C7E),
      lift: Color(0xFF877DC4),
      soft: Color(0xFF332D63),
      ink: Color(0xFFC3BBF5),
    ),
  ),

  /// Writing a tune down and finding its wrong note. Clay.
  writing(
    StageColors(
      field: Color(0xFF92614A),
      deep: Color(0xFF784D39),
      lift: Color(0xFFC79C87),
      soft: Color(0xFFF6E9E2),
      ink: Color(0xFF784D39),
    ),
    StageColors(
      field: Color(0xFF7A4F3B),
      deep: Color(0xFF613D2D),
      lift: Color(0xFFA98270),
      soft: Color(0xFF46302A),
      ink: Color(0xFFEBC4B1),
    ),
  ),

  /// Singing: the choir's warm-up and part lessons.
  voice(
    StageColors(
      field: Color(0xFF925483),
      deep: Color(0xFF7A436D),
      lift: Color(0xFFC48DB8),
      soft: Color(0xFFF6E4F1),
      ink: Color(0xFF7A436D),
    ),
    StageColors(
      field: Color(0xFF77446B),
      deep: Color(0xFF5F3556),
      lift: Color(0xFFA8739C),
      soft: Color(0xFF472A41),
      ink: Color(0xFFEDB9E0),
    ),
  ),

  /// The exam, not practice for it: night blue on a cream page, honey for
  /// the one thing to press (approved 2026-12-28).
  exam(
    StageColors(
      field: Color(0xFF22304F),
      deep: Color(0xFF172340),
      lift: Color(0xFF6E7FA8),
      soft: Color(0xFFF1E7D3),
      ink: Color(0xFF7A4E08),
      action: Color(0xFFF0B54A),
      page: Color(0xFFFBF6EC),
      singer: SingerLight(
        dot: Color(0xFFFFE7B8),
        glow: Color(0xFFF0B54A),
        night: Color(0xFF0B1226),
      ),
    ),
    StageColors(
      field: Color(0xFF2A3A5F),
      deep: Color(0xFF1C2742),
      lift: Color(0xFF7A8BB4),
      soft: Color(0xFF3D3420),
      ink: Color(0xFFF3C063),
      action: Color(0xFFF3C063),
      page: Color(0xFF111A30),
      singer: SingerLight(
        dot: Color(0xFFFADDA6),
        glow: Color(0xFFD9A03C),
        night: Color(0xFF080D1B),
      ),
    ),
  );

  /// "Done" in an exam, and nothing else there.
  static Color done({required bool dark}) =>
      dark ? const Color(0xFF7FD6B0) : const Color(0xFF1F7050);

  const StageTone(this.light, this.dark);
  final StageColors light, dark;

  StageColors of({required bool dark}) => dark ? this.dark : light;
}

/// Hands the page's [colors] to everything on it.
class StageTheme extends InheritedWidget {
  const StageTheme({super.key, required this.colors, required super.child});
  final StageColors colors;

  /// Null outside an exercise page: the caller keeps the app's own colour.
  static StageColors? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StageTheme>()?.colors;

  static StageColors of(BuildContext context) =>
      maybeOf(context) ?? StageTone.rhythm.light;

  @override
  bool updateShouldNotify(StageTheme old) => old.colors != colors;
}
