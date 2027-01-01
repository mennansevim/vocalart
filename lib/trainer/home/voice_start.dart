import 'package:flutter/material.dart';

import '../../domain/lang.dart';
import '../app/scope.dart';
import '../onboarding/onboarding_flow.dart';
import '../settings/settings_tab.dart' show ProfileButton;
import '../state/trainer_store.dart';
import '../ui/kit.dart';
import '../ui/study_page_header.dart';
import 'home_shell.dart' show beginPlacement, beginTodayRoute;

/// What the learner chose at the end of the setup questions.
void startAfterSetup(TrainerStore store, NavigatorState nav, ObExit exit) {
  switch (exit) {
    case ObExit.placement:
      beginPlacement(store, nav);
    case ObExit.lesson:
      beginTodayRoute(store, nav);
    case ObExit.home || ObExit.choir:
      break;
  }
}

/// Today for someone who came in through a choir invite (KORO-SEKME-01):
/// nobody has asked them about their level or goal yet, so there is no plan
/// to show, only the way to one.
class VoiceStart extends StatelessWidget {
  const VoiceStart({super.key});

  Future<void> _ask(BuildContext context) {
    final scope = TrainerScope.read(context);
    final nav = Navigator.of(context);
    return nav.push(
      MaterialPageRoute<void>(
        builder: (_) => OnboardingFlow(
          afterChoir: true,
          onFinished: (exit) {
            scope.research?.onboardingFinished(scope.store);
            nav.pop();
            startAfterSetup(scope.store, nav, exit);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        TabHeader(
          title: tr('Bugün', 'Today'),
          line: tr('Ses eğitimi', 'Voice training'),
          actions: const [ProfileButton()],
        ),
        const SizedBox(height: 16),
        HeroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('Kendi çalışmanı kur', 'Build your own practice'),
                style: TT.display.copyWith(color: TC.onHero),
              ),
              const SizedBox(height: 4),
              Text(
                tr(
                  'Birkaç kısa soru sorarız. Sonra her gün sana göre bir '
                      'çalışma hazır olur.',
                  'A few short questions, then an exercise plan that fits you '
                      'every day.',
                ),
                style: TT.body.copyWith(color: TC.heroMuted),
              ),
              const SizedBox(height: 16),
              BigButton(
                key: const Key('voice_start'),
                label: tr('Başla', 'Start'),
                onPressed: () => _ask(context),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
