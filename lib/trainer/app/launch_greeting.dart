import 'dart:async';

import 'package:flutter/material.dart';

import '../../infrastructure/audio/welcome_sound.dart';
import '../state/trainer_store.dart';
import '../ui/launch_scene.dart';

/// What covers the app at launch: empty while the save and the art are read.
class LaunchView {
  const LaunchView({this.art, this.cut, this.still = false});
  final LaunchArt? art;
  final LaunchCut? cut;
  final bool still;
}

/// Opens the app with the logo in daylight and the piano (ACILIS-02,
/// KARSILAMA-03): in full at the day's first launch, only the opening notes
/// after that. A launch without sound gets the short scene. Onboarding has
/// its own opening, and a save that could not be read is left alone.
class LaunchGreeting {
  LaunchGreeting({
    required this.store,
    required this.sound,
    required Future<LaunchArt?> Function()? loadArt,
  }) : _loadArt = loadArt,
       view = ValueNotifier(loadArt == null ? null : const LaunchView());

  final TrainerStore store;
  final WelcomeSound? sound;
  final Future<LaunchArt?> Function()? _loadArt;

  /// Null once the app is through.
  final ValueNotifier<LaunchView?> view;

  /// Ends the greeting when a page opens.
  late final NavigatorObserver observer = _PageWatch(end);

  LaunchArt? _art;
  bool _disposed = false;

  /// Neither a slow player nor a slow decode holds the app back.
  static const _patience = Duration(milliseconds: 700);

  /// Reads sound and art ahead, then greets once [storeReady] completes.
  void start(Future<void> storeReady) {
    sound?.prepare();
    final art = _loadArt?.call();
    storeReady.then((_) => _greet(art), onError: (_) => _drop(art));
  }

  Future<void> _greet(Future<LaunchArt?>? art) async {
    if (_disposed ||
        !store.loaded ||
        store.loadFailed ||
        !store.onboardingDone) {
      return _drop(art);
    }
    final ready = art?.timeout(_patience, onTimeout: () => null);
    final today = dayKey(store.now), first = store.welcomeDay != today;
    final sounds = await _play(first: first, today: today);
    final loaded = await ready;
    final features =
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures;
    if (_disposed ||
        loaded == null ||
        view.value == null ||
        features.accessibleNavigation) {
      return _drop(art);
    }
    _art = loaded;
    view.value = LaunchView(
      art: loaded,
      cut: first && sounds ? LaunchCut.long : LaunchCut.short,
      still: features.disableAnimations || features.reduceMotion,
    );
  }

  /// True when the greeting sounds. The day counts as greeted only then.
  Future<bool> _play({required bool first, required String today}) {
    final sound = store.welcomeSound ? this.sound : null;
    if (sound == null) return Future.value(false);
    return sound
        .play(short: !first)
        .then((sounds) {
          if (sounds && first && !_disposed) {
            store
              ..welcomeDay = today
              ..save();
          }
          return sounds;
        })
        // A player still getting ready will sound: the scene goes ahead.
        .timeout(_patience, onTimeout: () => sound.available);
  }

  void _drop(Future<LaunchArt?>? art) {
    if (!_disposed) view.value = null;
    art?.then((art) => art?.dispose());
  }

  /// The scene is over: the app is through.
  void done() {
    if (_disposed || view.value == null) return;
    view.value = null;
    final art = _art;
    _art = null;
    // The scene leaves the tree in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => art?.dispose());
  }

  /// Only the sound: a tap on the scene, or a lesson sound that must not
  /// compete with it.
  void hush() => sound?.stop();

  /// A page opened or the app was left.
  void end() {
    hush();
    done();
  }

  void dispose() {
    _disposed = true;
    hush();
    view.dispose();
    _art?.dispose();
  }
}

/// Opening any page ends the greeting, before that page can play a
/// reference or open the microphone. Sheets and dialogs leave it.
class _PageWatch extends NavigatorObserver {
  _PageWatch(this.onPage);
  final VoidCallback onPage;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null && route is PageRoute) onPage();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute is PageRoute) onPage();
  }
}
