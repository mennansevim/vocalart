import 'package:flutter/material.dart';

import '../../choir/app/choir_mode.dart' show ShellTab;
import '../../domain/lang.dart';
import '../ui/kit.dart';

/// The bottom bar: a plain bar across the screen with icon-over-label tabs,
/// split evenly. It is the same bar on every page of the app.
class ShellNavBar extends StatelessWidget {
  const ShellNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
  });
  final List<ShellTab> items;
  final int index;
  final ValueChanged<int> onTap;

  static const _height = 62.0;

  Widget _tab(BuildContext context, int i) {
    final item = items[i];
    final on = i == index;
    final color = on ? TC.primary : TC.muted;
    return Semantics(
      selected: on,
      button: true,
      label: item.badge == 0
          ? item.label
          : tr(
              '${item.label}, ${item.badge} bekleyen',
              '${item.label}, ${item.badge} waiting',
            ),
      excludeSemantics: true,
      // A screen reader activates the node itself: excludeSemantics drops
      // the inner tap (dogfood 2026-12-07).
      onTap: () => onTap(i),
      child: InkWell(
        key: Key(item.key),
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          tapHaptic(context);
          onTap(i);
        },
        child: SizedBox(
          height: _height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(item.icon, color: color, size: 24),
                  if (item.badge > 0)
                    PositionedDirectional(
                      start: 17,
                      top: -5,
                      child: _Mark(item.badge),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final inset = bottom > 4 ? bottom : 4.0;
    return SizedBox(
      height: _height + inset,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: TC.navBar,
          border: Border(top: BorderSide(color: TC.line)),
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: inset),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(child: _tab(context, i)),
            ],
          ),
        ),
      ),
    );
  }
}

/// How many things wait behind a tab.
class _Mark extends StatelessWidget {
  const _Mark(this.count);
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('tab_mark'),
    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
    padding: const EdgeInsets.symmetric(horizontal: 5),
    alignment: Alignment.center,
    decoration: ShapeDecoration(color: TC.red, shape: const StadiumBorder()),
    child: Text(
      count > 99 ? '99+' : '$count',
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: 11,
        height: 1,
        fontWeight: FontWeight.w700,
        color: TC.contrastOn(TC.red),
      ),
    ),
  );
}
