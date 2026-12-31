import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../domain/audio/capture_quality.dart';
import '../../trainer/ui/kit.dart';
import '../../trainer/ui/screen_awake.dart';
import '../audio/quartet_audio.dart';
import '../audio/stem_mixer.dart';
import '../audio/take_controller.dart';
import '../audio/take_engine.dart';
import '../domain/choir.dart';
import '../domain/part_score.dart';
import '../domain/quartet.dart';
import '../midi/midi_check.dart';
import 'choir_refresh.dart';
import 'choir_scope.dart';
import 'choir_text.dart';
import 'quartet_result.dart';
import 'quartet_text.dart';
import 'take_widgets.dart';

/// One singer records one part of a [QuartetSession]. Pops the session with
/// the new take in it, or nothing.
class QuartetTakeScreen extends StatefulWidget {
  const QuartetTakeScreen({
    super.key,
    required this.session,
    required this.music,
    required this.part,
    required this.check,
  });
  final QuartetSession session;
  final QuartetMusic music;
  final ChoirPart part;
  final PartCheck check;

  @override
  State<QuartetTakeScreen> createState() => _QuartetTakeScreenState();
}

class _QuartetTakeScreenState extends State<QuartetTakeScreen>
    with WidgetsBindingObserver, ChoirRefreshHold {
  late final TakeCapture _capture;
  TakeController? _take;
  Directory? _dir;
  RouteAdvice? _route;
  var _routeCheckFailed = false;
  var _checkingRoute = false;
  var _headphonesConfirmed = false;
  var _denied = false;
  var _guided = false;
  var _starting = false;
  var _startEpoch = 0;
  var _startInterrupted = false;
  var _keeping = false;
  var _elapsed = Duration.zero;
  Timer? _ticker;

  /// The reviewed take was compared, or cannot be.
  var _judged = false;
  PartScore? _score;
  var _scoreBroke = false;
  var _attempt = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _capture = ChoirScope.read(context).newCapture();
    _checkRoute();
    WidgetsBinding.instance.addPostFrameCallback((_) => _askConsent());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The permission dialog can make the app inactive without hiding it.
    if (state != AppLifecycleState.hidden &&
        state != AppLifecycleState.paused &&
        state != AppLifecycleState.detached) {
      return;
    }
    _startEpoch++;
    _take?.interrupt();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _take?.dispose();
    _capture.close().catchError((Object _) {});
    _dir?.delete(recursive: true).catchError((Object _) => Directory(''));
    super.dispose();
  }

  /// Asked for every singer: the phone goes from hand to hand, so one
  /// person's yes says nothing about the next.
  Future<void> _askConsent() async {
    if (!mounted) return;
    final text = CT.of(context);
    final ok = await showTrainerSheet<bool>(
      context,
      (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text.singerConsentTitle, style: TT.h3),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheet).height * 0.45,
            ),
            child: SingleChildScrollView(
              child: Text(text.singerConsentBody, style: TT.body),
            ),
          ),
          const SizedBox(height: 16),
          BigButton(
            key: const Key('quartet_consent'),
            label: text.agree,
            onPressed: () => Navigator.pop(sheet, true),
          ),
          TextLink(text.cancel, onTap: () => Navigator.pop(sheet, false)),
        ],
      ),
      dismissible: false,
    );
    if (ok != true && mounted) Navigator.of(context).pop();
  }

  Future<AudioRouteSnapshot?> _checkRoute() async {
    if (_checkingRoute) return null;
    setState(() => _checkingRoute = true);
    AudioRouteSnapshot? route;
    try {
      route = await _capture.route().timeout(const Duration(seconds: 2));
    } catch (_) {
      // A failed check is not an unknown route the singer can confirm.
    }
    if (mounted) {
      setState(() {
        _checkingRoute = false;
        _routeCheckFailed = route == null;
        _route = route == null ? null : adviseRoute(route);
      });
    }
    return route;
  }

  bool get _cleanupFailed => _take?.cleanupFailed ?? false;
  bool get _canRecord =>
      !_cleanupFailed && !_checkingRoute && _allowsRecord(_route);

  bool _allowsRecord(RouteAdvice? advice) => switch (advice) {
    RouteAdvice.ready || RouteAdvice.bluetoothDelay => true,
    RouteAdvice.unknown => _headphonesConfirmed,
    RouteAdvice.speaker || null => false,
  };

  Future<void> _start() async {
    if (_starting || _cleanupFailed) return;
    final epoch = ++_startEpoch;
    bool isCurrent() => mounted && epoch == _startEpoch;
    setState(() {
      _starting = true;
      _startInterrupted = false;
    });
    try {
      // The last singer may have taken their headphones with them.
      final expectedRoute = await _checkRoute();
      if (!isCurrent() ||
          expectedRoute == null ||
          !_allowsRecord(adviseRoute(expectedRoute))) {
        return;
      }
      final authorized = await _capture.requestPermission();
      if (!mounted || epoch != _startEpoch) return;
      if (!authorized) {
        setState(() => _denied = true);
        return;
      }
      if (_dir == null) {
        final root = await ChoirScope.read(context).workDirectory();
        if (!isCurrent()) return;
        final dir = await root.createTemp('choir-take-');
        if (!isCurrent()) {
          await dir.delete(recursive: true).catchError((Object _) => dir);
          return;
        }
        _dir = dir;
      }
      _take?.removeListener(_onTake);
      _take?.dispose();
      // A new controller each time: it keeps the backing it rendered, and
      // guided and scored takes have different ones.
      final guided = _guided;
      final take = _take = TakeController(
        capture: _capture,
        workDirectory: _dir!,
        maxSeconds: 600,
        expectedRoute: expectedRoute,
        render: () => renderBacking(widget.music, widget.part, guided: guided),
      );
      take.addListener(_onTake);
      setState(() {
        _denied = false;
        _judged = false;
        _score = null;
        _scoreBroke = false;
        _elapsed = Duration.zero;
      });
      await take.begin();
      if (isCurrent() && take.phase == TakePhase.recording) {
        final clock = Stopwatch()..start();
        _ticker?.cancel();
        _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
          if (mounted) setState(() => _elapsed = clock.elapsed);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _starting = false;
          _startInterrupted = epoch != _startEpoch;
        });
      }
    }
  }

  void _onTake() {
    if (!mounted) return;
    final phase = _take?.phase;
    if (phase != TakePhase.recording) _ticker?.cancel();
    if (phase == TakePhase.review) _judge();
    setState(() {});
  }

  Future<void> _judge() async {
    final attempt = ++_attempt;
    final take = _take!;
    final dry = take.dryVoice!;
    PartScore? score;
    var broke = false;
    if (!_guided) {
      try {
        score = await scoreTake(
          music: widget.music,
          part: widget.part,
          vocalPath: dry.path,
          backing: dry.part,
          lagMs: dry.lagMs,
          delayUnknown: adviseRoute(take.expectedRoute!) != RouteAdvice.ready,
        );
      } catch (_) {
        broke = true;
      }
    }
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _score = score;
      _scoreBroke = broke;
      _judged = true;
    });
  }

  Future<void> _keep() async {
    if (_keeping) return;
    final scope = ChoirScope.read(context);
    final text = CT.of(context);
    final nav = Navigator.of(context);
    final route = ModalRoute.of(context);
    final take = _take!;
    final dry = take.dryVoice!;
    setState(() => _keeping = true);
    try {
      final next = await scope.store.quartets.keep(
        widget.session,
        widget.part,
        dry.path,
        (file) => QuartetTake(
          file: file,
          leadSeconds: sectionLead(dry.part, dry.lagMs),
          route: take.expectedRoute!.output,
          recordedAt: scope.store.now.toUtc(),
          score: _score,
        ),
      );
      if (!mounted) return;
      if (route?.isCurrent == true) {
        nav.pop(next);
      } else {
        setState(() => _keeping = false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _keeping = false);
      toast(context, text.takeFailed);
    }
  }

  String get _where => widget.session.title;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final take = _take;
    final phase = take?.phase ?? TakePhase.idle;
    // Nobody touches the phone while singing, and a dark screen would end
    // the take.
    return PopScope<QuartetSession>(
      canPop: !_keeping,
      child: ScreenAwake(
        on: phase == TakePhase.preparing || phase == TakePhase.recording,
        child: _page(text, take, phase),
      ),
    );
  }

  Widget _page(CT text, TakeController? take, TakePhase phase) {
    final part = text.partName(widget.part);
    return switch (phase) {
      TakePhase.recording => TakeRecordingView(
        title: _where,
        subtitle:
            '$part · ${text.quartetBars(widget.session.fromMeasure, widget.session.toMeasure, widget.session.tempo)}',
        hint: _guided ? text.singAlong : text.scoredSing,
        take: take!,
        elapsed: _elapsed,
      ),
      TakePhase.preparing => _waiting(text.preparing),
      TakePhase.mixing => _waiting(text.mixing),
      TakePhase.review when !_judged => _waiting(text.listening),
      TakePhase.review => _result(text, take!),
      _ => _setup(text, phase),
    };
  }

  Widget _waiting(String label) => ChoirPage(
    title: CT.of(context).partName(widget.part),
    crumb: _where,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 14),
            Text(label, style: TT.body, textAlign: TextAlign.center),
          ],
        ),
      ),
    ],
  );

  Widget _result(CT text, TakeController take) {
    final dry = take.dryVoice!;
    return ChoirPage(
      title: text.partName(widget.part),
      crumb: '$_where / ${text.resultTitle}',
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BigButton(
            key: const Key('quartet_keep'),
            label: text.keepTake,
            icon: Ic.check,
            busy: _keeping,
            onPressed: _keep,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('quartet_again'),
            // Back to the setup: headphones may have changed since.
            onPressed: _keeping
                ? null
                : () {
                    take.removeListener(_onTake);
                    take.dispose();
                    setState(() => _take = null);
                    _checkRoute();
                  },
            icon: const Icon(Ic.rotateCcw, size: 18),
            label: Text(text.recordAgain),
          ),
        ],
      ),
      children: [
        QuartetScoreView(
          key: ValueKey(_attempt),
          score: _score,
          problem: _scoreBroke ? text.scoreBroke : null,
          music: widget.music,
          part: widget.part,
          voice: Stem(
            path: dry.path,
            leadSeconds: sectionLead(dry.part, dry.lagMs),
          ),
        ),
      ],
    );
  }

  Widget _warning(String message) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text(
      message,
      key: const Key('quartet_no_score_ahead'),
      style: TT.body.copyWith(color: TC.warn),
    ),
  );

  Widget _setup(CT text, TakePhase phase) {
    final advice = _route;
    final notices = [
      if (_routeCheckFailed) text.quartetRouteCheckFailed,
      if (_startInterrupted || phase == TakePhase.interrupted) text.interrupted,
      if (phase == TakePhase.failed)
        _cleanupFailed ? text.quartetCleanupFailed : text.takeFailed,
      if (_denied) text.micDenied,
    ];
    return ChoirPage(
      title: text.partName(widget.part),
      crumb: _where,
      subtitle: text.quartetBars(
        widget.session.fromMeasure,
        widget.session.toMeasure,
        widget.session.tempo,
      ),
      bottom: BigButton(
        key: const Key('quartet_start'),
        label: text.startTake,
        icon: Ic.mic,
        busy: _starting,
        onPressed: _canRecord ? _start : null,
      ),
      children: [
        for (final n in notices)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              border: TC.coral,
              child: Semantics(
                liveRegion: true,
                child: Text(n, style: TT.body),
              ),
            ),
          ),
        if (advice != null) TakeRouteBanner(advice),
        if (advice == RouteAdvice.unknown && !_headphonesConfirmed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton(
              key: const Key('quartet_confirm_headphones'),
              onPressed: () => setState(() => _headphonesConfirmed = true),
              child: Text(text.headphonesOn),
            ),
          ),
        if (advice == RouteAdvice.speaker || _routeCheckFailed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton.icon(
              key: const Key('quartet_check_route'),
              onPressed: _checkingRoute ? null : _checkRoute,
              icon: const Icon(Ic.refreshCw, size: 18),
              label: Text(text.checkAgain),
            ),
          ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(18, 10, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MergeSemantics(
                child: Row(
                  children: [
                    Expanded(child: Text(text.guidedSwitch, style: TT.title)),
                    Switch(
                      key: const Key('quartet_guided'),
                      value: _guided,
                      onChanged: _starting
                          ? null
                          : (v) => setState(() => _guided = v),
                    ),
                  ],
                ),
              ),
              Text(_guided ? text.guidedHow : text.scoredHow, style: TT.body),
              // Said before the singing, not after it.
              if (!_guided && !widget.check.scorable)
                _warning(text.partNotScorable)
              else if (!_guided &&
                  !widget.check.delayReadable &&
                  (advice == RouteAdvice.bluetoothDelay ||
                      advice == RouteAdvice.unknown))
                _warning(text.delayNotReadable),
            ],
          ),
        ),
      ],
    );
  }
}
