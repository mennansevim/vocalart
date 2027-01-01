import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../domain/choir.dart';
import 'choir_scope.dart';
import 'choir_text.dart';
import 'identity_text.dart';
import 'works_screen.dart';
import 'works_text.dart';

/// The pages under the choir's home, as tiles: always in the same place and
/// the same order. Nothing where the choir has a bar of its own (the sample
/// choir) or was opened as a page.
class ChoirDoors extends StatelessWidget {
  const ChoirDoors({super.key, required this.choir});
  final Choir choir;

  /// True when this home page shows the tiles.
  static bool shown(BuildContext context) =>
      ChoirTabFrame.openerOf(context) != null;

  @override
  Widget build(BuildContext context) {
    final open = ChoirTabFrame.openerOf(context);
    if (open == null) return const SizedBox.shrink();
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final conductor = store.isConductor(choir);
    final doors = [
      ('work', Ic.clipboardList, text.tabWork),
      ('calendar', Ic.calendarDays, text.tabCalendar),
      if (conductor)
        ('members', Ic.users, text.boardTab)
      else
        ('exercises', Ic.layoutGrid, text.tabExercises),
      if (hasWorksPage(store, choir)) ('works', Ic.music2, text.works),
    ];
    // Large text gets two to a row, so no word is cut.
    final big = MediaQuery.textScalerOf(context).scale(13) > 17;
    final across = big ? 2 : doors.length;
    Widget tile((String, IconData, String) d) => Semantics(
      button: true,
      label: d.$3,
      excludeSemantics: true,
      onTap: () => open('choir_tab_${d.$1}'),
      child: Material(
        color: TC.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: TC.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('choir_tab_${d.$1}'),
          onTap: () {
            tapHaptic(context);
            open('choir_tab_${d.$1}');
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 76),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(d.$2, size: 23, color: TC.primary),
                  const SizedBox(height: 7),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      d.$3,
                      maxLines: 1,
                      style: TT.small.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: TC.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Column(
      key: const Key('choir_doors'),
      children: [
        for (var i = 0; i < doors.length; i += across) ...[
          if (i > 0) const SizedBox(height: 8),
          Row(
            children: [
              for (var j = i; j < i + across; j++) ...[
                if (j > i) const SizedBox(width: 8),
                Expanded(
                  child: j < doors.length ? tile(doors[j]) : const SizedBox(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
