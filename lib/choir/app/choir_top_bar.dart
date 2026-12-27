import 'package:flutter/material.dart';

import '../../trainer/settings/settings_tab.dart' show ProfileButton;
import '../../trainer/ui/kit.dart';
import 'choir_text.dart';
import 'home_text.dart';

/// The top of every choir tab: the way back to voice training and the
/// profile, always in the same place. The choir's name belongs to the page
/// under it.
class ChoirTopBar extends StatelessWidget {
  const ChoirTopBar({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 16, 0),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Semantics(
                  button: true,
                  label: text.backToVoice,
                  excludeSemantics: true,
                  // A screen reader activates the node itself:
                  // excludeSemantics drops the inner tap.
                  onTap: onBack,
                  child: InkWell(
                    key: const Key('mode_voice'),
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
                                text.modeVoice,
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
            const SizedBox(width: 8),
            const ProfileButton(),
          ],
        ),
      ),
    );
  }
}
