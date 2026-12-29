import 'jury_lines.dart';

/// The moving jury, as the exam needs it. It shows and speaks what the exam
/// decides and never decides anything itself: a film that is missing, late
/// or stuck does not hold the exam up, [JuryController] bounds every wait.
///
/// What returns null has no film; the exam then goes on as with drawings.
abstract interface class JuryFilm {
  /// The door opens. Completes once the learner stands in the room.
  Future<void>? openDoor();

  /// What comes next, so it starts without a gap: the first words to be
  /// said, and how long the piano will play.
  void prepare({List<JuryLine> lines, Duration? piano});

  /// Speaks [line]; true once it was said to its end, false when the film
  /// could not be played.
  Future<bool>? say(JuryLine line);

  /// Silent at once, and the picture stays: more words or the piano follow.
  void hold();

  /// The pianist looks down at the keys; completes when he does. He then
  /// stays there for a sound of [length], counted from [sounding].
  Future<void>? toTheKeys(Duration length);
  void sounding();

  /// Completes once he looks up again.
  Future<void>? fromTheKeys();

  /// Whoever has a film for it nods, once.
  Future<void>? nod();

  /// Both listen, silently, for as long as nothing else is asked.
  void listen();

  /// Everything stands still and silent: the exam is paused.
  void hush();

  /// Over: nothing is shown any more.
  void end();

  void dispose();
}

/// No films: the exam runs on drawings and written words.
class NoJuryFilm implements JuryFilm {
  const NoJuryFilm();
  @override
  Future<void>? openDoor() => null;
  @override
  void prepare({List<JuryLine> lines = const [], Duration? piano}) {}
  @override
  Future<bool>? say(JuryLine line) => null;
  @override
  void hold() {}
  @override
  Future<void>? toTheKeys(Duration length) => null;
  @override
  void sounding() {}
  @override
  Future<void>? fromTheKeys() => null;
  @override
  Future<void>? nod() => null;
  @override
  void listen() {}
  @override
  void hush() {}
  @override
  void end() {}
  @override
  void dispose() {}
}
