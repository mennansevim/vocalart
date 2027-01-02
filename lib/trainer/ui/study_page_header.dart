import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

/// Shared compact header for the daily route and the exercise catalogue.
/// Actions occupy their own row, leaving long titles and large text room.
class StudyPageHeader extends StatelessWidget {
  const StudyPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.leading,
    this.actions = const [],
  });

  final String title;
  final String subtitle;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final foreground = TC.onBlock;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: foreground.computeLuminance() > 0.5
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: TC.block,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final titleWidget = Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: TT.h1.copyWith(color: foreground),
                      ),
                    );
                    if (constraints.maxWidth >= 320 &&
                        MediaQuery.textScalerOf(context).scale(16) <= 22) {
                      return Row(
                        children: [
                          ?leading,
                          Expanded(child: titleWidget),
                          ...actions,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (leading != null || actions.isNotEmpty)
                          Row(children: [?leading, const Spacer(), ...actions]),
                        titleWidget,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 6),
                Text(subtitle, style: TT.body.copyWith(color: foreground)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Secondary navigation uses a wrapping label rather than a fixed-width chip.
class StudyDetailLink extends StatelessWidget {
  const StudyDetailLink({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    ),
    child: Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(label, style: TT.title.copyWith(color: TC.primary)),
        ),
        const SizedBox(width: 8),
        const Icon(Ic.chevronRight, size: 18),
      ],
    ),
  );
}

/// ENVATO-ADAPT-01: the light stage behind Today and Exercises, a soft
/// primary tint that fades into the canvas under the header.
LinearGradient softStageGradient() => LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [TC.primarySoft, TC.canvas],
  stops: const [0, 0.42],
);

/// [softStageGradient] behind a scrolling page. The page is cut below the
/// status bar, so nothing scrolls under the clock.
class SoftStage extends StatelessWidget {
  const SoftStage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: TC.primarySoft.computeLuminance() > 0.5
        ? SystemUiOverlayStyle.dark
        : SystemUiOverlayStyle.light,
    child: DecoratedBox(
      decoration: BoxDecoration(gradient: softStageGradient()),
      child: SafeArea(bottom: false, child: child),
    ),
  );
}

/// The compact light header of the pages behind the tabs (ENVATO-ADAPT-01):
/// ink title and subtitle on the soft stage, the way back before them.
class SoftPageHeader extends StatelessWidget {
  const SoftPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.leading,
    this.action,
  });

  final String title;
  final String subtitle;
  final Widget leading;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
    child: LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        // The avatar stays beside the title down to small phones.
        final roomy = box.maxWidth >= 240 && scale <= 1.4;
        // A one-word title shrinks to its line instead of breaking
        // mid-word with large text.
        final titleText = Semantics(
          container: true,
          header: true,
          child: roomy
              ? Text(title, style: TT.h1)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(title, style: TT.h1),
                ),
        );
        final text = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            titleText,
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(subtitle, style: TT.body.copyWith(color: TC.body)),
            ],
          ],
        );
        if (roomy) {
          return Row(
            crossAxisAlignment: subtitle.isEmpty
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              leading,
              const SizedBox(width: 10),
              Expanded(child: text),
              ?action,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [leading, const Spacer(), ?action]),
            text,
          ],
        );
      },
    ),
  );
}

/// The head of the four home tabs: the title, one muted line under it when
/// there is something to say, and the profile at the right. Every tab uses
/// it, so neither the title nor the profile moves from tab to tab.
class TabHeader extends StatelessWidget {
  const TabHeader({
    super.key,
    required this.title,
    this.titleKey,
    this.line = '',
    this.lineKey,
    this.lineBelow = false,
    required this.actions,
  });
  final String title;
  final Key? titleKey;
  final String line;
  final Key? lineKey;

  /// Runs the line under the buttons too: with three of them no room is
  /// left for it beside them.
  final bool lineBelow;

  /// The profile last, at the edge of the page.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final under = Text(
      line,
      key: lineKey,
      style: TT.body.copyWith(color: TC.heroMuted),
    );
    Widget text({bool withLine = true}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // One line, shrunk to fit: a title never breaks inside a word.
        Semantics(
          container: true,
          header: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              title,
              key: titleKey,
              style: TT.h1.copyWith(
                fontSize: 34,
                height: 1.1,
                letterSpacing: -1,
              ),
            ),
          ),
        ),
        if (withLine && line.isNotEmpty) ...[const SizedBox(height: 2), under],
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        // On a narrow screen or with large text the buttons take a row of
        // their own.
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final wide = actions.length > 1 && line.isNotEmpty && !lineBelow;
        if (box.maxWidth >= (wide ? 340 : 240) && scale <= 1.3) {
          final row = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: text(withLine: !lineBelow),
                ),
              ),
              const SizedBox(width: 8),
              ...actions,
            ],
          );
          if (!lineBelow || line.isEmpty) return row;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [row, under],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [const Spacer(), ...actions]),
            const SizedBox(height: 8),
            text(),
          ],
        );
      },
    );
  }
}

/// A round button of a page header, the size of the profile beside it.
class HeaderButton extends StatelessWidget {
  const HeaderButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: () {
        tapHaptic(context);
        onTap();
      },
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: TC.card,
              shape: BoxShape.circle,
              border: Border.all(color: TC.line),
            ),
            child: Icon(icon, size: 21, color: TC.primary),
          ),
        ),
      ),
    ),
  );
}
