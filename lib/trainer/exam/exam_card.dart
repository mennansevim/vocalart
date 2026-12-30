import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/ui/stage_tone.dart';
import '../../domain/lang.dart';
import '../app/scope.dart';
import '../domain/exam_plan.dart';
import '../domain/pro_plan.dart';
import '../koro/exercise_catalog.dart' show openMockExam;
import '../ui/kit.dart';
import 'exam_plan_view.dart' show showExamPlanSheet;

/// The way into the mock exam, in the exam's own colours: how long is left,
/// one button, and the date. On Today for a learner preparing for an exam,
/// and on top of "Sınava hazırlan".
class ExamCard extends StatelessWidget {
  const ExamCard({
    super.key,
    this.onStart,
    this.startKey = const Key('exam_card_start'),
  });

  /// Instead of just opening the mock exam.
  final VoidCallback? onStart;
  final Key startKey;

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final colors = StageTone.exam.of(dark: TC.isDark);
    final date = examDateFrom(store.answers);
    final days = daysToExam(date, store.now);
    return StageTheme(
      colors: colors,
      child: Semantics(
        container: true,
        child: Container(
          key: const Key('exam_card'),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
          decoration: BoxDecoration(
            color: colors.field,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (days != null) ...[
                Text(
                  days == 0
                      ? tr('Sınav bugün', 'Exam today')
                      : tr('Sınava $days gün', '$days days to the exam'),
                  key: const Key('exam_days_left'),
                  style: TT.heroLabel.copyWith(color: colors.action),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                tr('Konservatuvar denemesi', 'Conservatory mock exam'),
                style: TT.h3.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                tr(
                  'İki kişilik jüri önünde, yaklaşık 5 dakika. Sonunda soru '
                      'soru yüzdeni görürsün; sınav notu değildir.',
                  'In front of a jury of two, about 5 minutes. You see a '
                      'percentage per question at the end; it is no exam mark.',
                ),
                style: TT.small.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 14),
              BigButton(
                key: startKey,
                label: tr('Denemeye gir', 'Enter the mock exam'),
                icon: store.isFeatureLocked(ProFeature.mockExam)
                    ? Ic.lock
                    : Ic.arrowRight,
                onPressed: onStart ?? () => openMockExam(context),
              ),
              TextButton(
                key: const Key('exam_plan_edit'),
                onPressed: () => unawaited(showExamPlanSheet(context)),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 48),
                ),
                child: Text(
                  days == null
                      ? tr('Sınav tarihini seç', 'Pick the exam date')
                      : tr('Sınav planını değiştir', 'Change the exam plan'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
