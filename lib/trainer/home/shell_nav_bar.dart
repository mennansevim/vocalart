import 'package:flutter/material.dart';

import '../../choir/app/choir_mode.dart' show ShellTab;
import '../../domain/lang.dart';
import '../ui/kit.dart';

/// The bottom bar (NAV-B, after the Fundexa kit on Envato): a plain bar
/// across the screen, icon-over-label tabs and, in voice mode, the
/// "practise now" button raised in the middle of the bar, with a Profile
/// slot on the right (it opens Settings, as the avatar does) so the button
/// sits in the true centre. While the mode changes only what is on the bar
/// fades ([fade]); the bar itself stays, so the foot of the screen is still.
class ShellNavBar extends StatelessWidget {
  const ShellNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
    this.onPlay,
    this.fade = kAlwaysCompleteAnimation,
    this.keepBar = true,
  });
  final List<ShellTab> items;
  final int index;
  final ValueChanged<int> onTap;

  /// Opens today's next step (voice mode only); null hides the button and
  /// its centre slot.
  final VoidCallback? onPlay;

  /// How much of the mode on screen is showing.
  final Animation<double> fade;

  /// False when the other mode has no bar: then the bar fades too.
  final bool keepBar;

  static const _height = 62.0;
  static const _play = 56.0;

  /// How far the play button rises above the bar.
  static const _rise = 24.0;

  Widget _slot(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    required bool on,
    required VoidCallback onTap,
  }) {
    final color = on ? TC.primary : TC.muted;
    return Semantics(
      selected: on,
      button: true,
      label: label,
      excludeSemantics: true,
      // A screen reader activates the node itself: excludeSemantics drops
      // the inner tap (dogfood 2026-12-07).
      onTap: onTap,
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          tapHaptic(context);
          onTap();
        },
        child: SizedBox(
          height: _height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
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

  Widget _tab(BuildContext context, int i) => _slot(
    context,
    key: Key(items[i].key),
    icon: items[i].icon,
    label: items[i].label,
    on: i == index,
    onTap: () => onTap(i),
  );

  Widget _playButton(BuildContext context) => Semantics(
    button: true,
    label: tr('Hemen çalış', 'Practise now'),
    excludeSemantics: true,
    // A screen reader activates the node itself: excludeSemantics drops
    // the inner tap (dogfood 2026-12-07).
    onTap: onPlay,
    child: GestureDetector(
      key: const Key('nav_orb'),
      onTap: () {
        tapHaptic(context);
        onPlay!();
      },
      child: Container(
        width: _play + 10,
        height: _play + 10,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: TC.block,
          border: Border.all(color: TC.navBar, width: 5),
          boxShadow: [
            BoxShadow(
              color: TC.ink.withValues(alpha: 0.12),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Icon(Ic.circlePlay, size: 26, color: TC.onBlock),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final inset = bottom > 4 ? bottom : 4.0;
    final play = onPlay != null;
    // Side slots: the tabs (Profile is one of them in voice mode), split
    // evenly around a centre slot that the raised button stands over.
    final side = [for (var i = 0; i < items.length; i++) _tab(context, i)];
    final half = side.length ~/ 2;
    // The raised button needs its whole circle inside this box to take
    // taps, so the box is taller than the bar by [_rise] when it shows.
    final rise = play ? _rise : 0.0;
    return SizedBox(
      height: rise + _height + inset,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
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
                        for (final (i, w) in side.indexed) ...[
                          if (play && i == half) const Spacer(),
                          Expanded(child: w),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (play)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: FadeTransition(
                opacity: fade,
                child: Center(child: _playButton(context)),
              ),
            ),
        ],
      ),
    );
  }
}
