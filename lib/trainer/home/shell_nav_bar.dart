import 'package:flutter/material.dart';

import '../../choir/app/choir_mode.dart' show ShellTab;
import '../ui/kit.dart';

/// The bottom bar: a plain bar across the screen with icon-over-label tabs,
/// split evenly. While the mode changes only what is on the bar fades
/// ([fade]); the bar itself stays, so the foot of the screen is still.
class ShellNavBar extends StatelessWidget {
  const ShellNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
    this.fade = kAlwaysCompleteAnimation,
    this.keepBar = true,
  });
  final List<ShellTab> items;
  final int index;
  final ValueChanged<int> onTap;

  /// How much of the mode on screen is showing.
  final Animation<double> fade;

  /// False when the other mode has no bar: then the bar fades too.
  final bool keepBar;

  static const _height = 62.0;

  Widget _tab(BuildContext context, int i) {
    final item = items[i];
    final on = i == index;
    final color = on ? TC.primary : TC.muted;
    return Semantics(
      selected: on,
      button: true,
      label: item.label,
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
              Icon(item.icon, color: color, size: 24),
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
      child: FadeTransition(
        opacity: keepBar ? kAlwaysCompleteAnimation : fade,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: TC.navBar,
            border: Border(top: BorderSide(color: TC.line)),
          ),
          child: Padding(
            padding: EdgeInsets.only(bottom: inset),
            child: FadeTransition(
              opacity: fade,
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(child: _tab(context, i)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
