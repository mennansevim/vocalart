import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/ui/pressable.dart';
import '../../app/ui/stage_tone.dart';
import '../../domain/lang.dart';
import '../app/scope.dart';
import '../domain/exam_plan.dart';
import '../domain/pro_plan.dart';
import '../koro/exercise_catalog.dart' show openMockExam;
import '../ui/answer_tiles.dart' show wordWidth;
import '../ui/kit.dart';
import 'exam_plan_view.dart' show examFocusFor, showExamPlanSheet;

/// The way into the mock exam, in the exam's own colours: how long is left,
/// one button, and the date. On top of "Sınava hazırlan"; Today has the
/// plainer [ExamTodayButton].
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
                  _daysLeft(days),
                  key: const Key('exam_days_left'),
                  style: TT.heroLabel.copyWith(color: colors.action),
                ),
                const SizedBox(height: 6),
              ],
              const _ExamTitle(),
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

/// The mock exam on top of Today, for everyone (the user's decision of
/// 2026-12-30): the whole card is one button with its name and one line.
/// That line counts down only for a learner whose goal is the exam; the date
/// itself is set on "Sınava hazırlan" and in the settings.
class ExamTodayButton extends StatelessWidget {
  const ExamTodayButton({super.key});

  @override
  Widget build(BuildContext context) {
    final store = TrainerScope.of(context).store;
    final colors = StageTone.exam.of(dark: TC.isDark);
    final action = colors.action ?? TC.sun;
    final days = examFocusFor(store) == null
        ? null
        : daysToExam(examDateFrom(store.answers), store.now);
    final locked = store.isFeatureLocked(ProFeature.mockExam);
    void open() => openMockExam(context);
    // Flat like the day's cards under it; one control to a screen reader.
    return MergeSemantics(
      child: Semantics(
        button: true,
        onTap: open,
        child: Pressable(
          key: const Key('exam_today'),
          onTap: open,
          excludeFromSemantics: true,
          builder: (context, _) => Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
            decoration: BoxDecoration(
              color: colors.field,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _ExamTitle(),
                      const SizedBox(height: 2),
                      Text(
                        days == null
                            ? tr(
                                'Jüri önünde, yaklaşık 5 dakika',
                                'In front of a jury, about 5 minutes',
                              )
                            : _daysLeft(days),
                        key: const Key('exam_today_line'),
                        style: TT.small.copyWith(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: action,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    locked ? Ic.lock : Ic.chevronRight,
                    semanticLabel: locked ? 'Premium' : null,
                    size: 20,
                    color: TC.contrastOn(action),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _daysLeft(int days) => days == 0
    ? tr('Sınav bugün', 'Exam today')
    : tr('Sınava $days gün', '$days days to the exam');

/// The exam's name in white, smaller only where its long word would break.
class _ExamTitle extends StatelessWidget {
  const _ExamTitle();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final title = tr('Konservatuvar denemesi', 'Conservatory mock exam');
      final style = DefaultTextStyle.of(
        context,
      ).style.merge(TT.h3).copyWith(color: Colors.white);
      final fit = box.maxWidth / (wordWidth(context, [title], style) + 1);
      return Text(
        title,
        key: const Key('exam_title'),
        style: fit >= 1
            ? style
            : style.apply(fontSizeFactor: fit, letterSpacingFactor: fit),
      );
    },
  );
}
