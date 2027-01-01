import 'package:flutter/material.dart';

import '../../trainer/exam/exam_history.dart' show examScoreModelVersion;
import '../../trainer/ui/kit.dart';
import '../domain/choir.dart';
import '../online/online_section.dart' show runOnline;
import 'choir_scope.dart';
import 'choir_text.dart';

/// The choir's list of mock exam results (SINAV-YAYIN-01): what members
/// chose to publish, the highest percentage first. A list, not a contest:
/// no podium and no medals. An automatic trial measurement, never a mark.
class ExamBoardScreen extends StatefulWidget {
  const ExamBoardScreen({super.key, required this.choirId});
  final String choirId;
  @override
  State<ExamBoardScreen> createState() => _ExamBoardScreenState();
}

class _ExamBoardScreenState extends State<ExamBoardScreen> {
  var _busy = false;

  Future<void> _withdraw() async {
    if (_busy) return;
    setState(() => _busy = true);
    final store = ChoirScope.read(context).store;
    await runOnline(context, () => store.unshareExam(widget.choirId));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final choir = store.choir(widget.choirId);
    if (choir == null) return const ChoirPage(title: '', children: []);
    final mine = store.myExam(choir.id);
    final board = store.examBoardOf(
      choir.id,
      modelVersion: examScoreModelVersion,
    );
    return ChoirPage(
      title: text.examBoard,
      crumb: choir.name,
      children: [
        AppCard(
          color: TC.primarySoft,
          child: Text(text.examBoardNote, style: TT.small),
        ),
        const SizedBox(height: 12),
        for (final s in board)
          ExamResultRow(
            key: Key('exam_row_${s.member.userId}'),
            member: s.member,
            percent: s.result.overall,
            takenAt: s.result.takenAt,
            rank: s.rank,
            me: s.member.userId == mine?.memberId,
          ),
        if (mine == null && !store.isConductor(choir))
          AppCard(
            key: const Key('exam_publish_first'),
            child: Text(text.examPublishFirst, style: TT.body),
          )
        else if (board.isEmpty)
          Text(text.examBoardEmpty, style: TT.small),
        if (mine != null)
          TextLink(
            text.examWithdraw,
            key: const Key('exam_withdraw'),
            onTap: _withdraw,
          ),
      ],
    );
  }
}

/// What the choir sees of one result; also the preview before publishing.
class ExamResultRow extends StatelessWidget {
  const ExamResultRow({
    super.key,
    required this.member,
    required this.percent,
    required this.takenAt,
    this.rank,
    this.me = false,
  });
  final ChoirMember member;
  final int percent;
  final DateTime takenAt;

  /// Null before it is published.
  final int? rank;
  final bool me;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final rank = this.rank;
    return MergeSemantics(
      child: ChoirRow(
        icon: Ic.userRound,
        tint: me ? TC.primarySoft : null,
        leading: rank == null
            ? const SizedBox.shrink()
            : SizedBox(
                width: 32,
                child: Text(
                  '$rank',
                  textAlign: TextAlign.center,
                  style: TT.h3.copyWith(color: TC.ink),
                ),
              ),
        title: me && rank != null
            ? text.you(member.displayName)
            : member.displayName,
        subtitle: [
          if (member.part case final part?) text.partName(part),
          text.dayMonth(takenAt),
        ].join(' · '),
        trailing: Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Text(
            text.percent(percent),
            style: TT.h3.copyWith(
              color: TC.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
