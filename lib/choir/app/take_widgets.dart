import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../audio/take_controller.dart';
import '../audio/take_engine.dart';
import 'choir_scope.dart';
import 'choir_text.dart';

/// What the audio route allows, before a take over an accompaniment.
/// Figma 66: the wired-headphones banner is soft green with green text.
class TakeRouteBanner extends StatelessWidget {
  const TakeRouteBanner(this.advice, {super.key});
  final RouteAdvice advice;

  static Color get _readyFill => TC.greenSoft;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final (icon, title, body, fill) = switch (advice) {
      RouteAdvice.ready => (
        Ic.headphones,
        text.wiredReady,
        text.readyToGo,
        _readyFill,
      ),
      RouteAdvice.bluetoothDelay => (
        Ic.bluetooth,
        text.btDelay,
        text.btHint,
        TC.warnSoft,
      ),
      RouteAdvice.speaker => (
        Ic.volume2,
        text.speakerLeak,
        text.plugHeadphones,
        TC.warnSoft,
      ),
      RouteAdvice.unknown => (
        Ic.headphones,
        text.unknownRoute,
        text.unknownHint,
        TC.primarySoft,
      ),
    };
    return Padding(
      key: Key('take_route_${advice.name}'),
      padding: const EdgeInsets.only(bottom: 20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 28,
              color: fill == TC.warnSoft
                  ? TC.warn
                  : fill == _readyFill
                  ? TC.green
                  : TC.ink,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TT.title.copyWith(
                        color: fill == _readyFill ? TC.green : TC.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      body,
                      style: TextStyle(
                        color: fill == _readyFill ? TC.green : TC.ink,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The one dark screen: nothing competes with singing. The wave is the real
/// microphone level, not a decorative loop.
class TakeRecordingView extends StatelessWidget {
  const TakeRecordingView({
    super.key,
    required this.title,
    required this.subtitle,
    required this.hint,
    required this.take,
    required this.elapsed,
  });
  final String title;
  final String subtitle;
  final String hint;
  final TakeController take;
  final Duration elapsed;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final count = take.countIn;
    final inCount = elapsed < count;
    final time = clockText(inCount ? Duration.zero : elapsed - count);
    final stage = inCount ? text.countIn : text.recording;
    final disc = inCount ? TC.navPill : TC.sun;
    final ink = TC.contrastOn(disc);
    final levels = take.recentLevels;
    return Scaffold(
      backgroundColor: TC.hero,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: TC.sun,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    text.caps(text.recordingNow),
                    style: TextStyle(
                      color: TC.sunInk,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: TT.display.copyWith(color: TC.onHero, fontSize: 43),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(color: TC.heroMuted, fontSize: 14),
              ),
              const Spacer(),
              Center(
                child: Container(
                  width: 242,
                  height: 242,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: disc,
                  ),
                  child: Semantics(
                    liveRegion: true,
                    label: '$stage $time',
                    excludeSemantics: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Ic.mic, color: ink, size: 26),
                        const SizedBox(height: 12),
                        Text(
                          time,
                          style: TT.h1.copyWith(
                            color: ink,
                            fontSize: 55,
                            letterSpacing: -3,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          stage,
                          style: TextStyle(
                            color: ink,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Spacer(),
              ChoirWave(
                peaks: [
                  ...List.filled(
                    TakeController.levelHistory - levels.length,
                    0.0,
                  ),
                  ...levels,
                ],
                progress: 1,
              ),
              const SizedBox(height: 14),
              Text(
                hint,
                textAlign: TextAlign.center,
                style: TextStyle(color: TC.heroMuted, fontSize: 13.5),
              ),
              const Spacer(),
              BigButton(
                key: const Key('take_stop'),
                label: text.stopRecording,
                icon: Ic.square,
                color: TC.sun,
                onPressed: take.finish,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
