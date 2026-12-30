import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/ui/stage_tone.dart';
import '../../../domain/lang.dart';
import '../../audio/trainer_audio.dart';
import '../../domain/music.dart' show NoteNotation, PitchClass;
import '../../ui/kit.dart';
import 'jury_marks.dart';
import 'jury_result_view.dart' show JuryFold;
import 'jury_steps.dart';

/// Plays the piano's questions and the learner's own answers in the summary,
/// one at a time. The answers come from memory; the file the phone's player
/// needs goes with [dispose].
class JuryListening extends ChangeNotifier {
  JuryListening(this.audio) {
    audio.playing.addListener(_ended);
  }
  final TrainerAudio audio;

  /// The question that sounds, and whether it is the learner's own answer.
  (int, bool)? get now => _now;
  (int, bool)? _now;
  bool _ownPlayed = false;

  void _ended() {
    if (audio.playing.value || _now == null) return;
    _now = null;
    notifyListeners();
  }

  /// Plays [what]; the same once more stops it.
  void toggle((int, bool) what, JuryAnswer answer) {
    if (_now == what) return stop();
    if (what.$2) {
      _ownPlayed = true;
      final from = answer.mark?.answeredAt ?? answer.mark?.startedAt;
      unawaited(audio.playRecording(juryPlayback(answer.heard, from: from)));
    } else {
      unawaited(
        audio.play(answer.step.sound!, recordedPiano: true, evenLevels: true),
      );
    }
    _now = what;
    notifyListeners();
  }

  void stop() {
    if (_now == null) return;
    _now = null;
    unawaited(audio.stop());
    notifyListeners();
  }

  @override
  void dispose() {
    audio.playing.removeListener(_ended);
    if (_ownPlayed) {
      unawaited(audio.forgetRecording());
    } else if (_now != null) {
      unawaited(audio.stop());
    }
    super.dispose();
  }
}

/// One question to the piano with what was heard of its answer.
class JuryAnswer {
  const JuryAnswer(this.index, this.step, this.heard, this.mark);

  /// The step's place in the exam.
  final int index;
  final JuryStep step;
  final JuryHeard heard;

  /// Null, or without notes, when the answer could not be measured.
  final JuryMark? mark;
}

/// The way to check a mark by ear: what the piano asked and what the learner
/// gave, one after the other, with the notes that were read from it.
class JuryListen extends StatelessWidget {
  const JuryListen({
    super.key,
    required this.answers,
    required this.titles,
    required this.listening,
    required this.notation,
  });

  /// Of one part, in the exam's order, with a name for each.
  final List<JuryAnswer> answers;
  final List<String> titles;
  final JuryListening listening;
  final NoteNotation notation;

  /// More notes than this say nothing any more.
  static const _most = 12;

  String _names(Iterable<double> keys) {
    final names = [
      for (final k in keys.take(_most))
        PitchClass.midiName(k.round(), notation),
    ];
    return '${names.join(' ')}${keys.length > _most ? ' …' : ''}';
  }

  @override
  Widget build(BuildContext context) => JuryFold(
    tr('Dinle ve karşılaştır', 'Listen and compare'),
    children: [
      ListenableBuilder(
        listenable: listening,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, a) in answers.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              Text(
                titles[i],
                style: TT.small.copyWith(
                  color: TC.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: _button(context, a, titles[i], own: false)),
                  const SizedBox(width: 8),
                  Expanded(child: _button(context, a, titles[i], own: true)),
                ],
              ),
              if (_read(a) case final words?) ...[
                const SizedBox(height: 4),
                Text(words, style: TT.small),
              ],
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    ],
  );

  /// The names of the notes; claps have none.
  String? _read(JuryAnswer a) {
    final mark = a.mark;
    if (a.step.turn!.claps || mark == null || mark.given.isEmpty) return null;
    final (piano, you) = (_names(mark.asked), _names(mark.given));
    return tr('Piyano: $piano\nSen: $you', 'Piano: $piano\nYou: $you');
  }

  Widget _button(
    BuildContext context,
    JuryAnswer a,
    String title, {
    required bool own,
  }) {
    final colors = StageTheme.of(context);
    final id = (a.index, own), on = listening.now == id;
    final name = own ? tr('Sen', 'You') : tr('Piyano', 'Piano');
    void tap() => listening.toggle(id, a);
    return Semantics(
      container: true,
      button: true,
      // Without it a toggle reads as switched off for good on iOS.
      enabled: true,
      toggled: on,
      label: tr('$title, $name, dinle', '$title, $name, listen'),
      onTap: tap,
      excludeSemantics: true,
      child: TextButton.icon(
        key: Key('jury_listen_${a.index}_${own ? 'own' : 'piano'}'),
        onPressed: () {
          tapHaptic(context);
          tap();
        },
        style: TextButton.styleFrom(
          minimumSize: const Size(double.infinity, 48),
          backgroundColor: on ? colors.field : colors.soft,
          foregroundColor: on ? Colors.white : colors.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: Icon(on ? Ic.circleStop : Ic.play, size: 16),
        label: Text(name),
      ),
    );
  }
}
