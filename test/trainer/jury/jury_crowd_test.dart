import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';

import 'jury_crowd.dart';

/// How many of each age, and from which seed on. The tuning looked at seeds
/// 100 to 199, 5000 to 5024, 8000 to 8019 and 9000 to 9019; take others for
/// the next look: `flutter test --dart-define=CROWD=20 --dart-define=CROWD_SEED=20000 …`.
const _each = int.fromEnvironment('CROWD');
const _seed = int.fromEnvironment('CROWD_SEED', defaultValue: 100);
const _habit = String.fromEnvironment('CROWD_HABIT');
const _show = bool.fromEnvironment('CROWD_SHOW');

void main() {
  // Two of each age, always the same: what was reached may not be lost. The
  // people are drawn, so this says nothing about real voices.
  test(
    'nobody of a small crowd is wronged or left waiting',
    () {
      final sittings = [
        for (final (i, who) in crowd.indexed)
          for (var n = 0; n < 2; n++) sit(who, 7000 + 10000 * i + n),
      ];
      final all = [for (final s in sittings) ...s.questions];
      int count(bool Function(Verdict) wrong) => all.where(wrong).length;
      expect(count((q) => q.falsePraise), 0);
      expect(count((q) => q.lostOctave), 0);
      expect(count((q) => q.tooHigh), lessThanOrEqualTo(1));
      expect(count((q) => q.stuck), 0);
      expect(count((q) => q.tooLow), lessThanOrEqualTo(all.length * .04));
      expect(count((q) => q.invented), lessThanOrEqualTo(all.length * .03));
      expect(count((q) => q.cut), lessThanOrEqualTo(all.length * .04));
      // A late note of the vocal range is only asked for once more.
      expect(
        sittings
            .expand((s) => s.others)
            .where((a) => a.step.turn != JuryTurn.singRange && a.cut),
        isEmpty,
      );
      // Two silences on one note are its end, also when they were a dream.
      expect(
        sittings.where((s) => (s.range.missing ?? 99) > 1).length,
        lessThanOrEqualTo(1),
      );
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'the whole crowd',
    () {
      final always = Habit.values.asNameMap()[_habit];
      final report = CrowdReport([
        for (final (i, who) in crowd.indexed)
          for (var n = 0; n < _each; n++)
            sit(who, _seed + 10000 * i + n, always: always),
      ]);
      // ignore: avoid_print
      print(report);
      if (_show) {
        for (final q in report.all) {
          if (q.tooLow ||
              q.tooHigh ||
              q.lost ||
              q.invented ||
              q.cut ||
              q.stuck ||
              q.needless ||
              q.falsePraise ||
              q.lostOctave) {
            // ignore: avoid_print
            print(q);
          }
        }
      }
    },
    skip: _each == 0,
    timeout: Timeout.none,
  );
}
