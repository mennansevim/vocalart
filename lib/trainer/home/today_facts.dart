import '../../domain/lang.dart';
import '../domain/learning_package.dart';
import '../domain/step_review.dart';
import '../state/trainer_store.dart';

/// What Today may say about the programme (BUGUN-SATIR-01). Every line here
/// is read from the learner's own ledger; with nothing to go by it is null
/// and the card stays silent.
///
/// One rule keeps the words apart: an exercise is *finished* ("bitti") only
/// under the two-day rule, a round played today is *done* ("yapıldı"),
/// whatever its result.

/// An exercise's name once it is no longer new: "Yeni: derece 2, 4, 6"
/// becomes "Derece 2, 4, 6" after its first round.
String exerciseName(PackageStep step, PackageLedger ledger) {
  final prefix = tr('Yeni: ', 'New: ');
  if (!step.title.startsWith(prefix) || !ledger.practiced(step.id)) {
    return step.title;
  }
  final rest = step.title.substring(prefix.length);
  if (rest.isEmpty) return step.title;
  final first = !Lang.en && rest[0] == 'i' ? 'İ' : rest[0].toUpperCase();
  return '$first${rest.substring(1)}';
}

/// The clean days (0, 1 or 2) of each exercise the level waits for, in
/// order; null where a bar would mislead: a review or re-check of work that
/// is already behind the learner.
List<int>? levelCleanDays(PackageCursor cursor, PackageLedger ledger) {
  if (cursor.spaced != null ||
      cursor.finished ||
      cursor.programmeDone ||
      ledger.checkPassed(cursor.level.check.id)) {
    return null;
  }
  return [
    for (final s in cursor.level.required)
      ledger.cleanDays(s.id).length.clamp(0, 2),
  ];
}

/// Why this exercise is on today: the second day, a failed check, a review
/// that came due. Null when the cursor holds no reason of its own. With
/// [ruleSaid] the two-day rule stands above the card already, so a plain new
/// exercise has nothing to add.
String? packageReason(
  TrainerStore store,
  PackageCursor cursor, {
  bool ruleSaid = false,
}) {
  final step = cursor.step;
  if (step == null) return null;
  final ledger = store.ledgerOf(cursor.package.id);
  final today = dayKey(store.now);
  final checkId = cursor.level.check.id;
  if (cursor.spaced case final kind?) {
    if (kind == SpacedKind.weakest) {
      return tr(
        'Bitirdiklerin içinde en çok zorlandığın çalışma bu.',
        'Of the exercises you finished, this one was the hardest for you.',
      );
    }
    return cursor.programmeDone
        ? tr(
            'Bitirdiğin bu çalışmanın tekrar günü geldi.',
            'You finished this one; its review day has come.',
          )
        : tr(
            'Bitirdiğin bu çalışmanın tekrar günü geldi. Ardından yeni '
                'çalışma var.',
            'You finished this one; its review day has come. New work '
                'follows it.',
          );
  }
  if (cursor.review != null) {
    return ledger.checkPassed(checkId)
        ? tr(
            'Pekiştirmede bu bölüm eksik kaldı.',
            'This part was missed in the consolidation.',
          )
        : tr(
            'Seviye kontrolünde bu bölüm eksik kaldı.',
            'This part was missed in the level check.',
          );
  }
  if (step.isConsolidation) {
    final passed = ledger.passedOn(checkId);
    if (passed == null) return null;
    final days = daysBetween(passed, today);
    return tr(
      'Bu seviyeyi geçeli $days gün oldu.',
      'You passed this level $days days ago.',
    );
  }
  if (step.isCheck) {
    final last = ledger.lastCheck(checkId);
    return last != null && !last.passed
        ? tr(
            'Eksik kalan bölümü çalıştın, kontrol yeniden açık.',
            'You practised the missed part; the check is open again.',
          )
        : tr(
            'Bu seviyenin çalışmalarını yaptın, sıra kontrolde.',
            'You did this level’s exercises; the check is next.',
          );
  }
  if (cursor.dueReview) {
    final clean = ledger.cleanDays(step.id).single;
    return daysBetween(clean, today) == 1
        ? tr(
            'Dün temiz yaptın. Bugün de temizse biter.',
            'It was clean yesterday. Clean again today, and it is finished.',
          )
        : tr(
            'Bir gün temiz yaptın. Bugün de temizse biter.',
            'It was clean on one day. Clean again today, and it is finished.',
          );
  }
  if (cursor.checkWaiting) {
    return tr(
      'Seviye kontrolü başka bir gün açılır.',
      'The level check opens on another day.',
    );
  }
  if (ledger.practiced(step.id)) {
    return tr(
      'Geçen sefer temiz olmadı, bir kez daha dene.',
      'It was not clean last time; try it once more.',
    );
  }
  return store.stepReviews.doneOn(today) > 0
      ? tr(
          'Tekrarı yaptın, sıra yeni çalışmada.',
          'The review is done; now something new.',
        )
      : ruleSaid
      ? null
      : tr(
          'Yeni çalışma: iki ayrı günde temiz yapınca biter.',
          'New: it is finished once it is clean on two days.',
        );
}

/// One exercise of the programme played today and how it went.
class PlayedToday {
  const PlayedToday(
    this.title,
    this.status, {
    required this.clean,
    this.milestone,
  });
  final String title;
  final String status;

  /// It met its own clean criterion, or the check was passed.
  final bool clean;

  /// What the day's last card says about it: only for an exercise finished
  /// or a check passed today.
  final String? milestone;
}

/// The programme exercises played today, in the order they were first
/// played. Read from the ledger's marks, never from the cursor: after a
/// clean round the cursor already names the next exercise.
List<PlayedToday> packagePlayedToday(TrainerStore store) {
  final today = dayKey(store.now);
  final played = <({int seq, PlayedToday entry})>[];
  for (final package in learningPackages) {
    final ledger = store.ledgerOf(package.id);
    for (final e in ledger.practice.entries) {
      final marks = e.value.where((m) => !m.imported && m.day == today);
      final step = package.stepById(e.key);
      if (marks.isEmpty || step == null) continue;
      final clean = marks.any((m) => m.clean);
      final days = ledger.cleanDays(step.id);
      final name = exerciseName(step, ledger);
      played.add((
        seq: marks.first.seq,
        entry: PlayedToday(
          name,
          clean: clean,
          milestone: clean && days.length > 1 && days[1] == today
              ? tr('"$name" bitti.', '"$name" is finished.')
              : null,
          !clean
              ? tr('Yapıldı, temiz olmadı', 'Done, not clean')
              : days.length < 2
              ? tr(
                  'Temiz, bir gün daha temiz yapınca biter',
                  'Clean; one more clean day and it is finished',
                )
              : days[1] == today
              ? tr('Bitti, iki ayrı günde temiz', 'Finished, clean on two days')
              : tr('Tekrar edildi, temiz', 'Reviewed, clean'),
        ),
      ));
    }
    for (final e in ledger.checks.entries) {
      final marks = e.value.where((m) => m.day == today);
      final level = package.levels
          .where((l) => l.check.id == e.key)
          .firstOrNull;
      final firm = package.levels
          .where((l) => consolidationOf(l).id == e.key)
          .firstOrNull;
      final step =
          level?.check ?? (firm == null ? null : consolidationOf(firm));
      if (marks.isEmpty || step == null) continue;
      final passed = marks.any((m) => m.passed);
      played.add((
        seq: marks.first.seq,
        entry: PlayedToday(
          step.title,
          clean: passed,
          milestone: passed
              ? tr('${step.title} geçildi.', '${step.title} is passed.')
              : null,
          passed
              ? tr('Geçildi', 'Passed')
              : tr('Yapıldı, bu kez geçilmedi', 'Done, not passed this time'),
        ),
      ));
    }
  }
  played.sort((a, b) => a.seq.compareTo(b.seq));
  return [for (final p in played) p.entry];
}
