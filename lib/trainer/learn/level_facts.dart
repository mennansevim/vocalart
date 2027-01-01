import '../../domain/lang.dart';
import '../domain/learning_package.dart';
import '../state/trainer_store.dart';

/// What the Levels tab may say about one exercise (SEKME-DORT-01), read from
/// the learner's own ledger. The words are Today's: an exercise is finished
/// ("bitti") only when it was clean on two days, a level is passed
/// ("geçildi") by its check.

/// How far an exercise of an open level is, for the end of its row.
class StepProgress {
  const StepProgress(
    this.text, {
    String? spoken,
    this.done = false,
    this.locked = false,
  }) : spoken = spoken ?? text;
  final String text;

  /// The same for a screen reader ("1/2 gün" reads as a fraction).
  final String spoken;

  /// Finished, or the check passed.
  final bool done;

  /// The check, closed until enough exercises are finished (K9).
  final bool locked;
}

StepProgress stepProgress(
  PackageStep step,
  PackageLevel level,
  PackageLedger ledger,
) {
  if (step.isCheck) {
    if (ledger.checkPassed(step.id)) {
      return StepProgress(tr('geçildi', 'passed'), done: true);
    }
    // The level's own gate, never a cursor's: a review day's cursor stands
    // on another level.
    if (levelCheckOpen(level, ledger)) return StepProgress(tr('açık', 'open'));
    final n = level.required.length < checkNeedsMastered
        ? level.required.length
        : checkNeedsMastered;
    return StepProgress(
      tr(
        '$n çalışma bitince',
        n == 1 ? 'after 1 exercise' : 'after $n exercises',
      ),
      spoken: tr(
        'kilitli, $n çalışma bitince açılır',
        'locked, opens after $n finished ${n == 1 ? 'exercise' : 'exercises'}',
      ),
      locked: true,
    );
  }
  if (step.task?.kind == PackageTaskKind.sing) {
    return StepProgress(tr('isteğe bağlı', 'optional'));
  }
  if (ledger.mastered(step.id)) {
    return StepProgress(tr('bitti', 'finished'), done: true);
  }
  if (step.optional) return StepProgress(tr('isteğe bağlı', 'optional'));
  final days = ledger.cleanDays(step.id).length;
  return StepProgress(
    tr('$days/2 gün', '$days/2 days'),
    spoken: tr('2 günden $days tamam', '$days of 2 days done'),
  );
}

/// Why, or whether, to do an exercise the learner opened themselves (the
/// day's own next one has [packageReason]). Null when the level's rule above
/// the rows already says it all.
String? stepNote(TrainerStore store, PackageStep step, PackageLedger ledger) {
  if (step.isCheck) {
    return ledger.checkPassed(step.id)
        ? tr(
            'Kontrolü geçtin. İstersen yeniden yapabilirsin.',
            'You passed this check. You can take it again if you like.',
          )
        : tr(
            'Bu konuyu biliyorsan kontrole şimdi geçebilirsin.',
            'If you know this already, you can take the check now.',
          );
  }
  if (step.task?.kind == PackageTaskKind.sing) {
    return tr(
      'İsteğe bağlı ve puansız. Mikrofon gerekir.',
      'Optional and unscored. It needs the microphone.',
    );
  }
  if (ledger.mastered(step.id)) {
    return tr(
      'Bu çalışmayı bitirdin. İstersen yeniden yapabilirsin.',
      'You finished this one. You can do it again if you like.',
    );
  }
  if (step.optional) {
    return tr(
      'İsteğe bağlı, seviye onu beklemez.',
      'Optional; the level does not wait for it.',
    );
  }
  final clean = ledger.cleanDays(step.id);
  if (clean.isNotEmpty) {
    return clean.contains(dayKey(store.now))
        ? tr(
            'Bugün temiz yaptın. Başka bir gün de temizse biter.',
            'It was clean today. Clean on another day too, and it is finished.',
          )
        : tr(
            'Bir gün temiz yaptın. Bugün de temizse biter.',
            'It was clean on one day. Clean again today, and it is finished.',
          );
  }
  return ledger.practiced(step.id)
      ? tr(
          'Henüz temiz olmadı, bir kez daha dene.',
          'It has not been clean yet; try it once more.',
        )
      : null;
}
