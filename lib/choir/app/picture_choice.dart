import 'package:flutter/material.dart';

import '../../app/ui/stage_tone.dart';
import '../../trainer/ui/kit.dart';

/// One way of a [PictureChoice]: a picture and the word under it.
class PictureOption<T> {
  const PictureOption(this.value, this.icon, this.label, {this.key});
  final T value;
  final IconData icon;
  final String label;
  final Key? key;
}

/// A setting with two or three ways, all of them in sight: the chosen one is
/// filled, so a glance says what is on and what else there is. A lone chip
/// says neither.
class PictureChoice<T> extends StatelessWidget {
  const PictureChoice({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  /// Over the options; also read by a screen reader with each of them.
  final String label;
  final List<PictureOption<T>> options;
  final T selected;

  /// Null where the setting means nothing now: it keeps its place, dimmed.
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final on = onChanged != null;
    return Opacity(
      opacity: on ? 1 : 0.45,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(label, style: TT.label),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: TC.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: TC.line),
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final o in options)
                      Expanded(
                        child: _Segment(
                          key: o.key,
                          group: label,
                          icon: o.icon,
                          label: o.label,
                          selected: o.value == selected,
                          onTap: on ? () => onChanged!(o.value) : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    super.key,
    required this.group,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String group, label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fill = StageTheme.maybeOf(context)?.field ?? TC.primaryFill;
    final ink = selected ? TC.contrastOn(fill) : TC.body;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      enabled: onTap != null,
      selected: selected,
      label: '$group: $label',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? fill : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  tapHaptic(context);
                  onTap!();
                },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 21, color: ink),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ink,
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
