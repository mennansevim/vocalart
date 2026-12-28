import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../audio/quartet_audio.dart';
import '../audio/stem_mixer.dart';
import '../audio/take_engine.dart';
import '../domain/choir.dart';
import '../domain/part_score.dart';
import 'choir_refresh.dart';
import 'choir_scope.dart';
import 'choir_text.dart';
import 'quartet_text.dart';

/// What came out of one take: the trial percentage with what it rests on,
/// bar by bar, and each slipped bar to hear as written and as sung.
class QuartetScoreView extends StatefulWidget {
  const QuartetScoreView({
    super.key,
    required this.score,
    required this.music,
    required this.part,
    required this.voice,
    this.problem,
  });

  /// Null for a guided take, or when scoring failed ([problem]).
  final PartScore? score;
  final String? problem;
  final QuartetMusic music;
  final ChoirPart part;

  /// The dry voice.
  final Stem voice;

  @override
  State<QuartetScoreView> createState() => _QuartetScoreViewState();
}

class _QuartetScoreViewState extends State<QuartetScoreView>
    with WidgetsBindingObserver {
  late final ChoirPlayer _player;
  StreamSubscription<bool>? _sub;
  Directory? _dir;
  Map<ChoirPart, String>? _midi;
  QuartetTimes? _times;

  /// The clip that is open: which bar (null = all of it), and whose.
  (int?, bool)? _open;
  var _playing = false;
  var _busy = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _player = ChoirScope.read(context).newPlayer();
    _sub = _player.playingChanges.listen((p) {
      if (mounted) setState(() => _playing = p);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _playing) _player.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _player.close();
    _dir?.delete(recursive: true).catchError((Object _) => Directory(''));
    super.dispose();
  }

  Future<void> _hear(int? bar, {required bool mine}) async {
    if (_busy) return;
    final key = (bar, mine);
    if (_playing && _open == key) return _player.pause();
    setState(() {
      _busy = true;
      _failed = false;
    });
    final scope = ChoirScope.read(context);
    try {
      await _player.pause();
      final dir = _dir ??= await (await scope.workDirectory()).createTemp(
        'choir-practice-',
      );
      if (_midi == null) {
        final (paths, times) = await renderMidiStems(widget.music, {
          widget.part,
        }, dir.path);
        _midi = paths;
        _times = times;
      }
      final times = _times!;
      final at = times.measures.indexWhere((m) => m.$1 == bar);
      final from = at < 0 ? 0.0 : times.measures[at].$2;
      final to = at < 0 || at + 1 == times.measures.length
          ? times.seconds
          : times.measures[at + 1].$2;
      final clip = '${dir.path}/clip.wav';
      await writeClip(
        mine ? widget.voice : Stem(path: _midi![widget.part]!),
        from,
        to,
        clip,
      );
      if (!mounted) return;
      await _player.open(clip);
      if (!mounted) return;
      setState(() => _open = key);
      await _player.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final score = widget.score;
    final percent = score?.percent;
    final troubled = <int, List<NoteResult>>{};
    for (final n in score?.notes ?? const <NoteResult>[]) {
      if (n.outcome == NoteOutcome.correct ||
          n.outcome == NoteOutcome.unmeasured) {
        continue;
      }
      (troubled[n.measure] ??= []).add(n);
    }
    final white = TextStyle(color: TC.onHero, fontSize: 14, height: 1.5);
    final playingAll = _playing && _open == (null, true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Its own containers, or a screen reader reads the page as one thing.
        Semantics(
          container: true,
          child: HeroCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (percent != null) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          text.noteMatch,
                          style: TextStyle(color: TC.heroMuted, fontSize: 14),
                        ),
                      ),
                      TiltTag(text.trial),
                    ],
                  ),
                  Text(
                    text.percentOf(percent),
                    key: const Key('quartet_percent'),
                    style: TT.display.copyWith(color: TC.onHero, fontSize: 56),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    text.notesRight(score!.correct, score.measured),
                    style: white,
                  ),
                  if (score.expected > score.measured)
                    Text(
                      text.notesUnread(score.expected - score.measured),
                      style: white,
                    ),
                  if (score.driftCents case final drift?)
                    Text(text.longNoteDrift(drift.round()), style: white),
                ] else ...[
                  Text(
                    score == null && widget.problem == null
                        ? text.guidedUnscored
                        : text.notScored,
                    key: const Key('quartet_no_score'),
                    style: TT.h1.copyWith(color: TC.onHero),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.problem ??
                        (score == null
                            ? text.guidedHow
                            : text.scoreProblem(score.status)),
                    style: white,
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Semantics(
                      container: true,
                      child: LimePlay(
                        key: const Key('quartet_hear_take'),
                        playing: playingAll,
                        busy: _busy,
                        label: playingAll ? text.pause : text.listenBack,
                        onTap: () => _hear(null, mine: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ExcludeSemantics(
                        child: Text(text.listenBack, style: white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_failed)
          Semantics(
            liveRegion: true,
            child: Text(text.mixFailed, style: TT.body),
          ),
        if (percent != null) ...[
          Semantics(container: true, child: Caption(text.caps(text.byBar))),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final m in score!.measures) _Bar(m)],
          ),
          const SizedBox(height: 16),
          for (final e in troubled.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: AppCard(
                key: Key('quartet_bar_${e.key}'),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                radius: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text.barNow(e.key), style: TT.title),
                    const SizedBox(height: 3),
                    Text(
                      e.value.map(text.noteTrouble).join(', '),
                      style: TT.body,
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final mine in const [false, true])
                          TextButton.icon(
                            key: Key(
                              'quartet_${mine ? 'mine' : 'right'}_${e.key}',
                            ),
                            onPressed: _busy
                                ? null
                                : () => _hear(e.key, mine: mine),
                            icon: Icon(
                              _playing && _open == (e.key, mine)
                                  ? Ic.pause
                                  : Ic.play,
                              size: 16,
                            ),
                            label: Text(mine ? text.hearMine : text.hearRight),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          Text(text.trialNote, style: TT.small),
        ],
      ],
    );
  }
}

/// One bar: full when every measured note was right, half when some were,
/// empty when none was, a dash when nothing could be measured.
class _Bar extends StatelessWidget {
  const _Bar(this.m);
  final MeasureResult m;

  @override
  Widget build(BuildContext context) {
    final share = m.measured == 0 ? null : m.correct / m.measured;
    return Semantics(
      container: true,
      label: CT.of(context).barSummary(m),
      excludeSemantics: true,
      child: Container(
        width: 38,
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: TC.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: TC.line),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${m.measure}', style: TT.small),
            ),
            const SizedBox(height: 5),
            if (share == null)
              Container(width: 12, height: 2, color: TC.muted)
            else
              Container(
                width: 12,
                height: 12,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: TC.primary, width: 1.5),
                ),
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  heightFactor: share == 1 ? 1 : (share == 0 ? 0 : 0.5),
                  widthFactor: 1,
                  child: ColoredBox(color: TC.primary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A kept take's result, opened again from the four voices.
class QuartetResultScreen extends StatefulWidget {
  const QuartetResultScreen({
    super.key,
    required this.title,
    required this.score,
    required this.music,
    required this.part,
    required this.voice,
  });
  final String title;
  final PartScore? score;
  final QuartetMusic music;
  final ChoirPart part;
  final Stem voice;

  @override
  State<QuartetResultScreen> createState() => _QuartetResultScreenState();
}

class _QuartetResultScreenState extends State<QuartetResultScreen>
    with ChoirRefreshHold {
  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    return ChoirPage(
      title: text.partName(widget.part),
      crumb: '${widget.title} / ${text.resultTitle}',
      children: [
        QuartetScoreView(
          score: widget.score,
          music: widget.music,
          part: widget.part,
          voice: widget.voice,
        ),
      ],
    );
  }
}
