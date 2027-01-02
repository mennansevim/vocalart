import 'package:flutter/material.dart';

import '../../app/ui/pressable.dart';
import '../../domain/lang.dart';
import '../app/scope.dart';
import '../domain/exam_plan.dart';
import '../domain/pro_plan.dart';
import '../koro/exercise_catalog.dart' show openMockExam;
import '../ui/answer_tiles.dart' show wordWidth;
import '../ui/kit.dart';
import 'exam_plan_view.dart' show examFocusFor;

/// The mock exam on top of Today, for everyone (the user's decision of
/// 2026-12-30): the whole card is one button with its name and one line.
/// That line counts down only for a learner whose goal is the exam; the date
/// itself is set in "Serbest" under "Sınav" and in the settings.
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
              borderRadius: BorderRadius.circular(18),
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
