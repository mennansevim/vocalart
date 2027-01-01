import 'package:flutter/material.dart';

import '../settings/settings_tab.dart' show ProfileButton;
import 'kit.dart';
import 'study_page_header.dart';

/// The frame of the home tabs (but Today, which has its own) and of the
/// pages behind them: the soft stage, a title with the profile (or the way
/// back) beside it, then the page's own parts.
class SoftPage extends StatelessWidget {
  const SoftPage({
    super.key,
    required this.title,
    this.subtitle = '',
    required this.children,
    this.asTab = false,
    this.action,
  });
  final String title, subtitle;
  final List<Widget> children;

  /// A button at the end of the header, before the profile.
  final Widget? action;

  /// A home tab: no back button, a profile button.
  final bool asTab;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: TC.canvas,
    body: SoftStage(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          if (asTab)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: TabHeader(
                title: title,
                line: subtitle,
                actions: [?action, const ProfileButton()],
              ),
            )
          else
            SoftPageHeader(
              title: title,
              subtitle: subtitle,
              leading: BackSquare(
                onTap: () => Navigator.of(context).maybePop(),
              ),
              action: action,
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    ),
  );
}
