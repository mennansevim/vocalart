import 'package:flutter/material.dart';

import '../../app/ui/stage_tone.dart';
import '../../domain/lang.dart';
import '../ui/kit.dart';
import 'exam_history.dart';
import 'jury/jury_steps.dart';

/// The last exams side by side, from the oldest to the newest, and whether
/// the newest went better or worse than the one before (SINAV-GECMIS-01).
/// Every column is as high as a hundred per cent; its number stands above.
class ExamProgressCard extends StatelessWidget {
  const ExamProgressCard(this.records, {super.key, this.missing = false});

  /// Oldest first, at most three, never empty.
  final List<ExamRecord> records;

  /// The exam that has just ended is not among them: it has no percentage.
  final bool missing;

  @override
  Widget build(BuildContext context) {
    final last = records.last;
    // Beside an exam that is not here, an older change would pass for its own.
    final before = records.length > 1 && !missing
        ? records[records.length - 2]
        : null;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: TC.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              records.length == 1
                  ? tr('Kayıtlı sınavın', 'Your saved exam')
                  : tr(
                      'Son ${records.length} sınavın',
                      'Your last ${records.length} exams',
                    ),
              style: TT.h3,
            ),
          ),
          const SizedBox(height: 4),
          if (missing)
            Text(
              tr(
                'Bu sınav listeye girmedi: genel yüzdesi yok. Aşağıdakiler daha önceki sınavların.',
                'This exam is not in the list: it has no overall percentage. Below are your earlier exams.',
              ),
              key: const Key('exam_progress_missing'),
              style: TT.small.copyWith(color: TC.ink),
            )
          else if (before != null)
            _Change(last.overall - before.overall)
          else
            Text(
              tr(
                'Bir sonraki sınavda artış ya da azalış burada görünür.',
                'After your next exam you will see here whether you went up or down.',
              ),
              style: TT.small,
            ),
          const SizedBox(height: 14),
          _columns(context),
          if (before != null) ...[
            const SizedBox(height: 14),
            for (final (section, was, now) in [
              (JurySection.singleTone, before.singleTone, last.singleTone),
              (JurySection.melody, before.melody, last.melody),
              (JurySection.rhythm, before.rhythm, last.rhythm),
            ])
              _part(section, was, now),
          ],
          const SizedBox(height: 8),
          Text(
            tr(
              'Sorular her sınavda değişir. Tek bir ses bile genel yüzdeyi yaklaşık 11 puan oynatır; küçük farklara takılma. En çok son üç sınav saklanır.',
              'The questions change every time. One single note alone moves the overall percentage by about 11 points, so do not read much into small differences. At most the last three exams are kept.',
            ),
            key: const Key('exam_progress_note'),
            style: TT.small,
          ),
        ],
      ),
    );
  }

  static const _tall = 96.0;

  Widget _columns(BuildContext context) {
    final colors = StageTheme.of(context);
    final dark = TC.isDark;
    // Two exams of one day are told apart by the hour.
    final days = {for (final r in records) _day(r.at)};
    final hours = days.length < records.length;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, r) in records.indexed)
          Expanded(
            child: Semantics(
              container: true,
              label: tr(
                '${_day(r.at)}${hours ? ' ${_hour(r.at)}' : ''}: yüzde ${r.overall}',
                '${_day(r.at)}${hours ? ' ${_hour(r.at)}' : ''}: ${r.overall} percent',
              ),
              excludeSemantics: true,
              child: Column(
                children: [
                  Text(
                    _percent(r.overall),
                    key: Key('exam_progress_$i'),
                    style: TT.h3.copyWith(
                      color: TC.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 40,
                    height: _tall,
                    clipBehavior: Clip.antiAlias,
                    alignment: Alignment.bottomCenter,
                    decoration: BoxDecoration(
                      color: colors.soft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Container(
                      height: _tall * r.overall / 100,
                      decoration: BoxDecoration(
                        // The newest one stands out.
                        color: missing || i < records.length - 1
                            ? colors.lift
                            : dark
                            ? colors.action
                            : colors.field,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hours ? '${_day(r.at)}\n${_hour(r.at)}' : _day(r.at),
                    textAlign: TextAlign.center,
                    style: TT.small,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static Widget _part(JurySection section, int was, int now) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              section.title,
              style: TT.small.copyWith(
                color: TC.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${_percent(was)} → ${_percent(now)}, ${_points(now - was)}',
              key: Key('exam_progress_${section.name}'),
              style: TT.small.copyWith(color: TC.ink),
            ),
          ],
        ),
      ),
    ),
  );

  static String _percent(int p) => tr('%$p', '$p%');
  static String _points(int by) => by == 0
      ? tr('aynı', 'the same')
      : tr(
          '${by.abs()} puan ${by > 0 ? 'arttı' : 'azaldı'}',
          '${by > 0 ? 'up' : 'down'} ${by.abs()} ${by.abs() == 1 ? 'point' : 'points'}',
        );
  static String _hour(DateTime d) =>
      '${'${d.hour}'.padLeft(2, '0')}:${'${d.minute}'.padLeft(2, '0')}';
  static String _day(DateTime d) {
    const trMonths = [
      'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', //
      'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara',
    ];
    const enMonths = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${d.day} ${tr(trMonths[d.month - 1], enMonths[d.month - 1])}';
  }
}

/// Up, down or the same, in a word and an arrow.
class _Change extends StatelessWidget {
  const _Change(this.by);
  final int by;

  @override
  Widget build(BuildContext context) {
    final ink = StageTheme.of(context).ink;
    return Row(
      children: [
        Icon(
          by == 0
              ? Ic.minus
              : by > 0
              ? Ic.trendingUp
              : Ic.trendingDown,
          color: ink,
          size: 22,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            by == 0
                ? tr(
                    'Başarın bir önceki sınavla aynı.',
                    'The same as in the exam before.',
                  )
                : tr(
                    'Bir önceki sınava göre ${ExamProgressCard._points(by)}.',
                    'It went ${ExamProgressCard._points(by)} from the exam before.',
                  ),
            key: const Key('exam_progress_change'),
            style: TT.body.copyWith(color: TC.ink, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
