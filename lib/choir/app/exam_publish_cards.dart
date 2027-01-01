import 'package:flutter/material.dart';

import '../../trainer/exam/exam_history.dart';
import '../../trainer/ui/kit.dart';
import '../domain/choir.dart';
import '../online/online_section.dart' show runOnline;
import 'choir_scope.dart';
import 'choir_text.dart';
import 'exam_board_screen.dart';

/// The choirs a finished mock exam can be published to. Empty without the
/// choir module, outside online choirs, and while the server has no list.
List<Choir> examPublishChoirs(BuildContext context) =>
    ChoirScope.maybeOf(context)?.store.examChoirs() ?? const [];

/// One card for each of my choirs: the very row it will see, and the button
/// that publishes it (SINAV-YAYIN-01). Nothing is sent before the tap.
class ExamPublishCards extends StatefulWidget {
  const ExamPublishCards(this.record, {super.key});
  final ExamRecord record;

  @override
  State<ExamPublishCards> createState() => _ExamPublishCardsState();
}

class _ExamPublishCardsState extends State<ExamPublishCards> {
  /// The choir being written to, and the last problem with the choir it
  /// belongs to. A toast would be hidden behind the sheet.
  String? _busy;
  (String, String)? _problem;

  Future<void> _run(String choirId, Future<void> Function() call) async {
    if (_busy != null) return;
    setState(() {
      _busy = choirId;
      _problem = null;
    });
    await runOnline(
      context,
      call,
      say: (problem) => _problem = (choirId, problem),
    );
    if (mounted) setState(() => _busy = null);
  }

  @override
  Widget build(BuildContext context) {
    final choirs = examPublishChoirs(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final c in choirs) _card(context, c, single: choirs.length == 1),
      ],
    );
  }

  Widget _card(BuildContext context, Choir choir, {required bool single}) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final record = widget.record;
    final mine = store.myExam(choir.id);
    final current =
        mine != null &&
        mine.modelVersion == examScoreModelVersion &&
        mine.overall == record.overall &&
        mine.takenAt.difference(record.at.toUtc()).abs() <
            const Duration(seconds: 1);
    void publish() => _run(
      choir.id,
      () => store.shareExam(
        choir.id,
        overall: record.overall,
        modelVersion: examScoreModelVersion,
        takenAt: record.at,
      ),
    );
    final key = Key('exam_publish_${choir.id}');
    final onPublish = _busy == null ? publish : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        key: Key('exam_choir_${choir.id}'),
        hairline: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(choir.name, style: TT.h3),
            const SizedBox(height: 4),
            Text(
              current ? text.examPublished : text.examWillSee,
              style: TT.small.copyWith(color: TC.ink),
            ),
            const SizedBox(height: 8),
            ExamResultRow(
              member: store.meIn(choir.id)!,
              percent: record.overall,
              takenAt: record.at,
              me: true,
            ),
            Text(
              mine != null && !current
                  ? text.examReplaces(mine.overall, text.dayMonth(mine.takenAt))
                  : text.examWhoSees,
              style: TT.small,
            ),
            const SizedBox(height: 10),
            if (!current)
              single
                  ? BigButton(
                      key: key,
                      label: text.examPublish,
                      busy: _busy == choir.id,
                      onPressed: onPublish,
                    )
                  : SoftButton(
                      key: key,
                      label: text.examPublish,
                      onPressed: onPublish,
                    )
            else
              SoftButton(
                key: Key('exam_open_${choir.id}'),
                label: text.examOpenBoard,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ExamBoardScreen(choirId: choir.id),
                  ),
                ),
              ),
            if (mine != null)
              TextLink(
                text.examWithdraw,
                key: Key('exam_withdraw_${choir.id}'),
                onTap: () => _run(choir.id, () => store.unshareExam(choir.id)),
              ),
            if (_problem case (final id, final problem)? when id == choir.id)
              Semantics(
                liveRegion: true,
                child: Text(
                  problem,
                  key: const Key('exam_publish_problem'),
                  style: TT.small.copyWith(color: TC.red),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
