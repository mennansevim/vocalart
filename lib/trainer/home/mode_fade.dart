import 'package:flutter/material.dart';

import '../../app/theme/resonia_theme.dart';

/// Builds the mode on screen; [opacity] is how much of it shows.
typedef ModeBuilder =
    Widget Function(
      BuildContext context,
      bool choirShown,
      Animation<double> opacity,
    );

/// Changes between voice training and the choir as a short fade-through: the
/// mode on screen fades out, the other takes its place while nothing shows
/// (so a bar of another height is never seen to jump), then fades in. A
/// change of mind half-way turns back from where it is.
class ModeFade extends StatefulWidget {
  const ModeFade({
    super.key,
    required this.choir,
    required this.builder,
    this.instant = false,
    this.onShown,
  });

  /// The mode wanted.
  final bool choir;

  /// No fade: something covers the shell (Settings, on its way out).
  final bool instant;

  /// Called just before the other mode is first built.
  final ValueChanged<bool>? onShown;
  final ModeBuilder builder;

  @override
  State<ModeFade> createState() => _ModeFadeState();
}

class _ModeFadeState extends State<ModeFade>
    with SingleTickerProviderStateMixin {
  late final _show = AnimationController(
    vsync: this,
    duration: ResoniaMotion.enter,
    reverseDuration: ResoniaMotion.press,
    value: 1,
  )..addStatusListener(_arrived);
  late final _opacity = CurvedAnimation(
    parent: _show,
    curve: ResoniaMotion.curve,
    reverseCurve: Curves.linear,
  );
  late var _choirShown = widget.choir;

  @override
  void didUpdateWidget(ModeFade old) {
    super.didUpdateWidget(old);
    if (old.choir == widget.choir) return;
    if (widget.choir == _choirShown) {
      _show.forward();
    } else if (widget.instant || ResoniaMotion.reduced(context)) {
      _swap();
      _show.value = 1;
    } else {
      _show.reverse();
    }
  }

  void _swap() {
    _choirShown = widget.choir;
    widget.onShown?.call(_choirShown);
  }

  void _arrived(AnimationStatus status) {
    if (status != AnimationStatus.dismissed) return;
    if (_choirShown != widget.choir) setState(_swap);
    _show.forward();
  }

  @override
  void dispose() {
    _opacity.dispose();
    _show.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    // A tap on what is leaving goes nowhere.
    ignoring: _choirShown != widget.choir,
    child: widget.builder(context, _choirShown, _opacity),
  );
}

/// One mode's page inside [ModeFade]: it fades and, unless motion is
/// reduced, settles a few points into place. The choir comes from below,
/// voice training from above, as if it had stayed under the choir.
class ModePage extends StatelessWidget {
  const ModePage({
    super.key,
    required this.opacity,
    required this.fromBelow,
    required this.child,
  });
  final Animation<double> opacity;
  final bool fromBelow;
  final Widget child;

  static const _travel = 14.0;

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: opacity,
    child: AnimatedBuilder(
      animation: opacity,
      builder: (context, child) => Transform.translate(
        offset: Offset(
          0,
          (1 - opacity.value) * (fromBelow ? _travel : -_travel),
        ),
        child: child,
      ),
      // Its own ink: a press on what leaves fades with it, instead of
      // staying behind as a grey box on the page under both modes.
      child: Material(type: MaterialType.transparency, child: child),
    ),
  );
}
