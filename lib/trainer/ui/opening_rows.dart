import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../app/theme/resonia_theme.dart';
import '../../app/ui/pressable.dart';
import '../../domain/lang.dart';
import 'kit.dart';

/// The parts of a list whose rows open in place ("Açılan satırlar"): Today
/// (BUGUN-SATIR-01), the levels (SEKME-DORT-01), free practice and its topics
/// (SERBEST-02) are all built from them, so a row opens, scrolls into view
/// and reads the same way on each.

/// Text sizes from which the cards drop their picture and put what stood
/// side by side one under the other.
bool bigText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 21;

/// A row's name and the line under it.
TextStyle get rowTitle =>
    TT.title.copyWith(fontSize: 17, height: 1.25, fontWeight: FontWeight.w600);

TextStyle get rowLine => TT.small.copyWith(fontSize: 14, height: 1.3);

/// Scrolls the page just enough to show the whole card once this frame is
/// laid out. A card taller than the screen shows its top: its name comes
/// first, the buttons are one scroll away.
void revealCard(BuildContext? Function() card) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final context = card();
    if (context == null || !context.mounted) return;
    final box = context.findRenderObject();
    final viewport = RenderAbstractViewport.maybeOf(box);
    final position = Scrollable.maybeOf(context)?.position;
    if (box == null || viewport == null || position == null) return;
    final top = viewport.getOffsetToReveal(box, 0).offset - 8;
    final bottom = viewport.getOffsetToReveal(box, 1).offset + 8;
    final target = math
        .min(math.max(position.pixels, bottom), top)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() < 1) return;
    final time = ResoniaMotion.of(context, ResoniaMotion.medium);
    if (time == Duration.zero) {
      position.jumpTo(target);
    } else {
      position.animateTo(target, duration: time, curve: Curves.easeOutCubic);
    }
  });
}

/// The box of one row: it grows and changes colour as the row opens, then
/// scrolls itself into view. The caller hands in the closed or the open
/// [child].
class OpeningBox extends StatefulWidget {
  const OpeningBox({
    super.key,
    required this.open,
    required this.color,
    required this.border,
    this.borderWidth = 1,
    required this.radius,
    this.margin = EdgeInsets.zero,
    required this.child,
  });
  final bool open;
  final Color color;
  final Color border;
  final double borderWidth;
  final double radius;
  final EdgeInsets margin;
  final Widget child;

  @override
  State<OpeningBox> createState() => _OpeningBoxState();
}

class _OpeningBoxState extends State<OpeningBox> {
  /// Opened, and not shown yet: a box inside this one may move it later, and
  /// that must not scroll the page back to its top.
  var _toShow = false;

  void _show() {
    if (!_toShow || !widget.open) return;
    _toShow = false;
    revealCard(() => mounted ? context : null);
  }

  @override
  void didUpdateWidget(OpeningBox old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    _toShow = widget.open;
    // With reduced motion nothing animates, so nothing "ends" either.
    if (ResoniaMotion.reduced(context)) _show();
  }

  @override
  Widget build(BuildContext context) {
    final time = ResoniaMotion.of(context, ResoniaMotion.medium);
    return AnimatedContainer(
      duration: time,
      curve: Curves.easeOutCubic,
      margin: widget.margin,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(color: widget.border, width: widget.borderWidth),
      ),
      child: time == Duration.zero
          ? widget.child
          : AnimatedSize(
              duration: time,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              // The card above closes as this one opens: only now is it
              // known where the row ended up.
              onEnd: _show,
              child: widget.child,
            ),
    );
  }
}

/// Where an opened section's text starts: under the title, or at the edge
/// when large text needs the whole width.
double sectionIndent(BuildContext context) => bigText(context) ? 12 : 60;

/// One section of the page: a header that opens and closes it, then [body].
class OpeningSection extends StatelessWidget {
  const OpeningSection({
    super.key,
    required this.leading,
    required this.title,
    required this.line,
    this.semantics,
    required this.open,
    required this.onToggle,
    required this.body,
    this.outline,
    this.headerKey,
  });
  final Widget leading;
  final String title, line;

  /// The title for a screen reader, with what the badge shows.
  final String? semantics;
  final bool open;
  final VoidCallback onToggle;
  final Widget body;

  /// The section being worked on: its outline in this colour.
  final Color? outline;

  /// On the part that opens and closes the section.
  final Key? headerKey;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TT.h3.copyWith(height: 1.25, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(line, style: rowLine),
      ],
    );
    final arrow = Icon(
      open ? Ic.chevronUp : Ic.chevronDown,
      size: 21,
      color: TC.muted,
    );
    return OpeningBox(
      open: open,
      color: TC.card,
      border: outline ?? TC.line,
      borderWidth: outline == null ? 1 : 2,
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            label: '${semantics ?? title}. $line',
            excludeSemantics: true,
            onTap: onToggle,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: headerKey,
                onTap: () {
                  tapHaptic(context);
                  onToggle();
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 66),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
                    // Large text needs the whole width, or a long word breaks.
                    child: bigText(context)
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(children: [leading, const Spacer(), arrow]),
                              const SizedBox(height: 8),
                              text,
                            ],
                          )
                        : Row(
                            children: [
                              leading,
                              const SizedBox(width: 12),
                              Expanded(child: text),
                              const SizedBox(width: 8),
                              arrow,
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
          if (open) body,
        ],
      ),
    );
  }
}

/// The round mark in front of a section: a tick, its number, or
/// [icon] (a lock).
class SectionBadge extends StatelessWidget {
  const SectionBadge({
    super.key,
    this.number,
    this.passed = false,
    this.current = false,
    this.icon = Ic.lock,
  });
  final int? number;
  final bool passed, current;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final fill = passed
        ? TC.green
        : current
        ? TC.primary
        : TC.primarySoft;
    final ink = passed || current ? TC.contrastOn(fill) : TC.muted;
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: passed
          ? Icon(Ic.check, size: 22, color: ink)
          : number == null
          ? Icon(icon, size: 19, color: ink)
          : Text(
              '$number',
              textScaler: TextScaler.noScaling,
              style: TT.h3.copyWith(height: 1, color: ink),
            ),
    );
  }
}

/// An icon and one sentence.
class FactLine extends StatelessWidget {
  const FactLine({
    super.key,
    required this.icon,
    required this.text,
    required this.ink,
  });
  final IconData icon;
  final String text;
  final Color ink;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: ink),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TT.body.copyWith(color: TC.ink, height: 1.4),
          ),
        ),
      ],
    ),
  );
}

/// A level's exercises as short bars, each in two halves: one half for each
/// clean day the exercise needs. Optional exercises are not in it.
class LevelDaysBar extends StatelessWidget {
  const LevelDaysBar({
    super.key,
    required this.days,
    required this.fill,
    required this.track,
    this.full = false,
  });
  final List<int> days;
  final Color fill;

  /// A day still to come.
  final Color track;

  /// Takes the whole width instead of a short bar beside a picture.
  final bool full;

  @override
  Widget build(BuildContext context) {
    final total = days.fold(0, (a, b) => a + b);
    Widget half(bool on, {required bool first}) => Expanded(
      child: Container(
        height: 8,
        decoration: BoxDecoration(
          color: on ? fill : track,
          borderRadius: BorderRadius.horizontal(
            left: Radius.circular(first ? 4 : 1),
            right: Radius.circular(first ? 1 : 4),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      label: tr(
        '${days.length} çalışmanın her biri iki günde biter, '
            '${days.length * 2} günden $total tamam',
        'Each of the ${days.length} exercises takes two days, '
            '$total of ${days.length * 2} done',
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: full ? double.infinity : days.length * 38,
        ),
        child: Row(
          children: [
            for (final (i, d) in days.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Row(
                  children: [
                    half(d > 0, first: true),
                    const SizedBox(width: 2),
                    half(d > 1, first: false),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A flat 56 pt button of a card.
class CardButton extends StatelessWidget {
  const CardButton({
    super.key,
    required this.label,
    this.hint,
    this.icon,
    required this.fill,
    required this.ink,
    this.small = false,
    required this.onTap,
  });
  final String label;

  /// What the button acts on, for a screen reader.
  final String? hint;
  final IconData? icon;
  final Color fill;
  final Color ink;
  final bool small;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: hint == null ? label : '$label: $hint',
    excludeSemantics: true,
    onTap: onTap,
    child: Pressable(
      onTap: onTap,
      excludeFromSemantics: true,
      builder: (context, _) => Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: EdgeInsets.symmetric(horizontal: small ? 8 : 16, vertical: 8),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 22, color: ink),
              const SizedBox(width: 9),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: small
                    ? TT.title.copyWith(fontSize: 15, height: 1.2, color: ink)
                    : TT.h3.copyWith(fontSize: 19, height: 1.2, color: ink),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The rounded picture of a row or a section, in the colours of the family
/// it leads to.
class FamilyIcon extends StatelessWidget {
  const FamilyIcon({
    super.key,
    required this.icon,
    required this.colors,
    this.size = 34,
  });
  final IconData icon;

  /// Fill and ink, as [familyTint] gives them.
  final (Color, Color) colors;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: colors.$1,
      borderRadius: BorderRadius.circular(size / 3),
    ),
    child: Icon(icon, size: size * .55, color: colors.$2),
  );
}
