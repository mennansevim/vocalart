import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../domain/choir.dart';
import 'choir_mode.dart';
import 'choir_scope.dart';
import 'choir_text.dart';

/// The choir inside the app's one bottom bar (KORO-SEKME-01): its home page,
/// and the other pages one level under it. The bar stays; each page under
/// the home names the way back to it.
class ChoirPages extends StatelessWidget {
  const ChoirPages({
    super.key,
    required this.choir,
    required this.page,
    required this.opened,
    required this.onOpen,
    required this.onPickChoir,
  });
  final Choir choir;

  /// The key of the page on screen; an unknown one shows the home.
  final String page;

  /// Pages opened so far: the others are built when first asked for.
  final Set<String> opened;
  final ValueChanged<String> onOpen;
  final VoidCallback onPickChoir;

  static const home = 'choir_tab_home';

  @override
  Widget build(BuildContext context) {
    final pages = choirPages(
      context,
      choir,
      onPickChoir: onPickChoir,
      onOpenPage: onOpen,
    );
    final found = pages.indexWhere((p) => p.key == page);
    final at = found < 0 ? 0 : found;
    void back() => onOpen(home);
    // With several choirs each page names its choir itself.
    final name = ChoirScope.of(context).store.choirs.length > 1
        ? CT.of(context).tabLabel
        : choir.name;
    return Stack(
      children: [
        IndexedStack(
          index: at,
          children: [
            for (final p in pages)
              KeyedSubtree(
                key: ValueKey('page_${p.key}'),
                child: p.key != pages[at].key && !opened.contains(p.key)
                    ? const SizedBox.shrink()
                    : p.key == home
                    ? p.body
                    : Column(
                        children: [
                          ChoirBackBar(label: name, onBack: back),
                          Expanded(
                            child: MediaQuery.removePadding(
                              context: context,
                              removeTop: true,
                              child: p.body,
                            ),
                          ),
                        ],
                      ),
              ),
          ],
        ),
        // The page is not a route of its own, so the edge swipe is ours.
        if (at != 0)
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: 20,
            child: GestureDetector(
              key: const Key('choir_edge_back'),
              behavior: HitTestBehavior.translucent,
              excludeFromSemantics: true,
              onHorizontalDragEnd: (d) {
                if ((d.primaryVelocity ?? 0) > 200) back();
              },
            ),
          ),
      ],
    );
  }
}

/// The way back to the choir's home page, over each page under it.
class ChoirBackBar extends StatelessWidget {
  const ChoirBackBar({super.key, required this.label, required this.onBack});
  final String label;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 16, 0),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(
          button: true,
          label:
              '${MaterialLocalizations.of(context).backButtonTooltip}, '
              '$label',
          excludeSemantics: true,
          // A screen reader activates the node itself: excludeSemantics
          // drops the inner tap.
          onTap: onBack,
          child: InkWell(
            key: const Key('choir_back'),
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              tapHaptic(context);
              onBack();
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Ic.arrowLeft, size: 20, color: TC.primary),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TT.title.copyWith(color: TC.primary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
