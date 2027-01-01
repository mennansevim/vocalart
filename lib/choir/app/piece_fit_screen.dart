import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../audio/take_engine.dart';
import '../domain/assignment.dart';
import '../domain/choir.dart';
import '../domain/choir_identity.dart';
import '../domain/work.dart';
import '../midi/choir_voice.dart';
import '../midi/part_renderer.dart';
import '../midi/piece_fit.dart';
import '../online/online_section.dart' show runOnline;
import 'choir_refresh.dart';
import 'choir_scope.dart';
import 'choir_text.dart';
import 'identity_text.dart';
import 'piece_fit_audio.dart';
import 'range_lines.dart';

/// The MIDI of [w] whose parts are known: the newest one.
ReferenceAsset? _midiOf(BuildContext context, Work w) {
  for (final r in ChoirScope.of(context).store.workRepo.midiOf(w)) {
    if (r.trackParts.isNotEmpty) return r;
  }
  return null;
}

/// What the answer depends on: reading again is needed only when it changes.
String _stamp(List<RosterSinger> singers, Set<ChoirPart>? octaves) => [
  for (final s in singers)
    '${s.id} ${s.part?.name} ${s.range?.low} ${s.range?.high} '
        '${s.profile?.desk?.name}',
  octaves?.map((p) => p.name).toList()?..sort(),
].join('|');

/// The choir's works side by side, the tightest for it first: what a choice
/// of repertoire starts from.
class PieceFitList extends StatefulWidget {
  const PieceFitList({super.key, required this.choirId, this.most});
  final String choirId;

  /// Only the first so many, for the board; null shows every work.
  final int? most;
  @override
  State<PieceFitList> createState() => _PieceFitListState();
}

class _PieceFitListState extends State<PieceFitList> {
  final _fits = <String, PieceFit?>{};
  final _stamps = <String, String>{};

  /// One file after another: a large repertoire must not start an isolate
  /// for each work at once.
  Future<void> _last = Future.value();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = ChoirScope.of(context).store;
    final singers = store.roster.singers(widget.choirId);
    for (final w in store.workRepo.of(widget.choirId)) {
      final midi = _midiOf(context, w);
      if (midi == null) continue;
      final octaves = store.roster.octaves(widget.choirId, midi.id);
      final stamp = '${midi.id} ${_stamp(singers, octaves)}';
      if (_stamps[w.id] == stamp) continue;
      _stamps[w.id] = stamp;
      _fits.remove(w.id);
      _last = _last.then((_) => _read(w.id, stamp, midi, singers, octaves));
    }
  }

  Future<void> _read(
    String workId,
    String stamp,
    ReferenceAsset midi,
    List<RosterSinger> singers,
    Set<ChoirPart>? octaves,
  ) async {
    if (!mounted || _stamps[workId] != stamp) return;
    PieceFit? fit;
    try {
      fit = await readFit(
        store: ChoirScope.read(context).store,
        midi: midi,
        singers: singers,
        octaves: octaves,
      );
    } catch (_) {
      // Shown as a file that could not be read.
    }
    if (mounted && _stamps[workId] == stamp) {
      setState(() => _fits[workId] = fit);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final works = store.workRepo.of(widget.choirId);
    double order(Work w) => _fits[w.id]?.tightest?.share ?? 2;
    final sorted = [...works]
      ..sort((a, b) {
        final by = order(a).compareTo(order(b));
        return by != 0 ? by : a.title.compareTo(b.title);
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (works.isEmpty)
          Text(text.fitNoWorks, style: TT.body)
        else if (widget.most == null) ...[
          Text(text.fitHelp, style: TT.body),
          const SizedBox(height: 16),
        ],
        if (works.isNotEmpty)
          RowGroup(
            children: [
              for (final w in sorted.take(widget.most ?? sorted.length))
                GroupRow(
                  key: Key('fit_${w.id}'),
                  title: w.title,
                  subtitle: _line(context, w),
                  subtitleMaxLines: null,
                  onTap: _midiOf(context, w) == null
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PieceFitScreen(workId: w.id),
                          ),
                        ),
                ),
            ],
          ),
        if (works.isNotEmpty && widget.most != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(text.fitHelp, style: TT.small),
          ),
      ],
    );
  }

  String _line(BuildContext context, Work w) {
    final text = CT.of(context);
    if (_midiOf(context, w) == null) {
      return ChoirScope.of(context).store.workRepo.midiOf(w).isEmpty
          ? text.fitNoMidi
          : text.fitNoParts;
    }
    if (!_fits.containsKey(w.id)) return text.fitReading;
    final fit = _fits[w.id];
    if (fit == null) return text.fitFailed;
    if (fit.octaveQuestions.isNotEmpty) return text.fitAskOctave;
    final t = fit.tightest;
    if (t == null) return text.fitNoRanges;
    return t.reachAll == t.known
        ? text.fitComfortable(
            fit.parts.fold(0, (n, p) => n + p.known),
            fit.parts.fold(0, (n, p) => n + p.people),
          )
        : text.fitAll(t.part, t.reachAll, t.known);
  }
}

/// One work against the choir: who reaches what, where it gets hard, in
/// which key it would sit better, and how it might sound (experimental).
class PieceFitScreen extends StatefulWidget {
  const PieceFitScreen({super.key, required this.workId});
  final String workId;
  @override
  State<PieceFitScreen> createState() => _PieceFitScreenState();
}

class _PieceFitScreenState extends State<PieceFitScreen> with ChoirRefreshHold {
  final _listen = GlobalKey<_MadeUpChoirState>();
  PieceFit? _fit;
  var _failed = false;
  var _shift = 0;
  String? _read;
  final _open = <ChoirPart>{};

  static const _shown = 4;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refresh();
  }

  void _refresh() {
    final store = ChoirScope.of(context).store;
    final w = store.workRepo.work(widget.workId);
    final midi = w == null ? null : _midiOf(context, w);
    if (w == null || midi == null) return;
    final singers = store.roster.singers(w.choirId);
    final octaves = store.roster.octaves(w.choirId, midi.id);
    final stamp = '${midi.id} $_shift ${_stamp(singers, octaves)}';
    if (stamp == _read) return;
    _read = stamp;
    unawaited(() async {
      PieceFit? fit;
      try {
        fit = await readFit(
          store: store,
          midi: midi,
          singers: singers,
          octaves: octaves,
          shift: _shift,
        );
      } catch (_) {
        // Shown as a file that could not be read.
      }
      if (!mounted || stamp != _read) return;
      setState(() {
        _fit = fit;
        _failed = fit == null;
      });
    }());
  }

  void _setShift(int to) {
    setState(() => _shift = to.clamp(-12, 12));
    _refresh();
  }

  Future<void> _answer(
    String choirId,
    ReferenceAsset midi,
    Set<ChoirPart>? parts,
  ) => runOnline(
    context,
    () => ChoirScope.read(
      context,
    ).store.roster.setOctaves(choirId, midi.id, parts),
  );

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final w = store.workRepo.work(widget.workId);
    final midi = w == null ? null : _midiOf(context, w);
    if (w == null || midi == null) {
      return ChoirPage(
        title: w?.title ?? text.choirFit,
        children: [Text(text.fitNoMidi, style: TT.body)],
      );
    }
    final fit = _fit;
    final octaves = store.roster.octaves(w.choirId, midi.id);
    final singers = store.roster.singers(w.choirId);
    return ChoirPage(
      title: w.title,
      crumb: text.choirFit,
      // Held at the bottom: a hard spot far up the page plays here too.
      bottom: fit == null || fit.octaveQuestions.isNotEmpty
          ? null
          : _MadeUpChoir(
              key: _listen,
              midi: midi,
              singers: singers,
              octaves: octaves ?? const {},
              shift: _shift,
              parts: [for (final p in fit.parts) p.part],
            ),
      children: [
        if (fit == null)
          Text(_failed ? text.fitFailed : text.fitReading, style: TT.body)
        else if (fit.octaveQuestions.isNotEmpty)
          _OctaveQuestion(
            parts: fit.octaveQuestions,
            onDone: (parts) => _answer(w.choirId, midi, parts),
          )
        else ...[
          Text(text.fitHelp, style: TT.body),
          if (octaves != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    octaves.isEmpty
                        ? text.octaveAsWritten
                        : text.octaveKnown(
                            octaves.map(text.partName).join(', '),
                          ),
                    style: TT.small,
                  ),
                ),
                TextLink(
                  text.change,
                  key: const Key('fit_octave_change'),
                  onTap: () => _answer(w.choirId, midi, null),
                ),
              ],
            ),
          const SizedBox(height: 20),
          _KeyCard(advice: fit.key, shift: _shift, onShift: _setShift),
          for (final p in fit.parts) ...[
            const SizedBox(height: 26),
            _part(context, p),
          ],
          const SizedBox(height: 26),
          Text(text.fitLimits, style: TT.small),
        ],
      ],
    );
  }

  Widget _part(BuildContext context, PartFit p) {
    final text = CT.of(context);
    final all = _open.contains(p.part);
    final spots = all ? p.spots : p.spots.take(_shown).toList();
    String names(List<RosterSinger> who, {bool withPart = false}) => [
      for (final s in who.take(6))
        withPart && s.part != null
            ? '${s.name} (${text.partName(s.part!)})'
            : s.name,
      if (who.length > 6) '+${who.length - 6}',
    ].join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(title: text.partName(p.part), count: text.people(p.people)),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(text.partSpan(p.low, p.high), style: TT.title),
              const SizedBox(height: 6),
              RangeLine(
                band: (p.part.voice.low, p.part.voice.high),
                solid: (p.low, p.high),
              ),
              const SizedBox(height: 8),
              if (p.people == 0)
                Text(text.noSingersInPart, style: TT.body)
              else if (p.known == 0)
                Text(text.usualUsed, style: TT.small)
              else
                Text(
                  [
                    text.reachLine(p.high, true, p.reachHigh, p.known),
                    text.reachLine(p.low, false, p.reachLow, p.known),
                  ].join('\n'),
                  key: Key('fit_reach_${p.part.name}'),
                  style: TT.body,
                ),
              if (p.known > 0 && p.known < p.people) ...[
                const SizedBox(height: 6),
                Text(text.unknownRanges(p.people - p.known), style: TT.small),
              ],
              if (p.short.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  text.notReaching(names(p.short)),
                  key: Key('fit_short_${p.part.name}'),
                  style: TT.small,
                ),
              ],
              if (p.helpers.isNotEmpty &&
                  (p.short.isNotEmpty || p.people <= smallPart)) ...[
                const SizedBox(height: 6),
                Text(
                  text.couldHelp(names(p.helpers, withPart: true)),
                  key: Key('fit_help_${p.part.name}'),
                  style: TT.small,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (p.spots.isEmpty)
          Text(text.noHardSpots, style: TT.small)
        else ...[
          Text(text.hardSpots, style: TT.label),
          const SizedBox(height: 8),
          RowGroup(
            children: [
              for (final s in spots)
                GroupRow(
                  key: Key('spot_${p.part.name}_${s.from}'),
                  title: text.bars(s.from, s.to),
                  subtitle: s.signs.map(text.sign).join(', '),
                  subtitleMaxLines: null,
                  trailing: Icon(Ic.play, size: 18, color: TC.primary),
                  onTap: () => _listen.currentState?.playBars(s.from, s.to),
                ),
            ],
          ),
          if (!all && p.spots.length > _shown)
            TextLink(
              text.showAll(p.spots.length),
              key: Key('fit_all_${p.part.name}'),
              onTap: () => setState(() => _open.add(p.part)),
            ),
        ],
      ],
    );
  }
}

/// Tenor lines are often written an octave up. The file cannot say which, so
/// the conductor is asked once.
class _OctaveQuestion extends StatefulWidget {
  const _OctaveQuestion({required this.parts, required this.onDone});
  final List<ChoirPart> parts;
  final ValueChanged<Set<ChoirPart>> onDone;
  @override
  State<_OctaveQuestion> createState() => _OctaveQuestionState();
}

class _OctaveQuestionState extends State<_OctaveQuestion> {
  final _lower = <ChoirPart>{};
  var _at = 0;

  void _answer(bool lower) {
    if (lower) _lower.add(widget.parts[_at]);
    if (_at + 1 == widget.parts.length) {
      widget.onDone(_lower);
    } else {
      setState(() => _at++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text.octaveAsk(widget.parts[_at]), style: TT.body),
        const SizedBox(height: 16),
        BigButton(
          key: const Key('fit_octave_yes'),
          label: text.octaveYes,
          onPressed: () => _answer(true),
        ),
        const SizedBox(height: 10),
        SoftButton(
          key: const Key('fit_octave_no'),
          label: text.octaveNo,
          onPressed: () => _answer(false),
        ),
      ],
    );
  }
}

class _KeyCard extends StatelessWidget {
  const _KeyCard({
    required this.advice,
    required this.shift,
    required this.onShift,
  });
  final KeyAdvice? advice;
  final int shift;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final advice = this.advice;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text.keyTitle, style: TT.label),
                    const SizedBox(height: 2),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        text.keyShift(shift),
                        key: const Key('fit_key'),
                        style: TT.title,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('fit_key_down'),
                tooltip: text.lower,
                onPressed: shift > -12 ? () => onShift(shift - 1) : null,
                icon: const Icon(Ic.minus),
              ),
              IconButton(
                key: const Key('fit_key_up'),
                tooltip: text.higher,
                onPressed: shift < 12 ? () => onShift(shift + 1) : null,
                icon: const Icon(Ic.plus),
              ),
            ],
          ),
          if (advice != null) ...[
            const SizedBox(height: 8),
            Text(
              text.keyAdvice(advice),
              key: const Key('fit_key_advice'),
              style: TT.body,
            ),
            if (advice.shift != shift && advice.shift != 0)
              TextLink(
                text.keyTry,
                key: const Key('fit_key_try'),
                onTap: () => onShift(advice.shift),
              ),
          ],
        ],
      ),
    );
  }
}

/// Plays the computed choir: as many voices as there are singers, each
/// silent where it does not reach.
class _MadeUpChoir extends StatefulWidget {
  const _MadeUpChoir({
    super.key,
    required this.midi,
    required this.singers,
    required this.octaves,
    required this.shift,
    required this.parts,
  });
  final ReferenceAsset midi;
  final List<RosterSinger> singers;
  final Set<ChoirPart> octaves;
  final int shift;
  final List<ChoirPart> parts;
  @override
  State<_MadeUpChoir> createState() => _MadeUpChoirState();
}

class _MadeUpChoirState extends State<_MadeUpChoir>
    with WidgetsBindingObserver {
  late final ChoirPlayer _player;
  late final _on = {...widget.parts};
  final _subs = <StreamSubscription<Object?>>[];
  Directory? _dir;
  (int, int)? _bars;
  var _playing = false;
  var _busy = false;
  var _stale = true;
  var _open = false;
  var _generation = 0;
  var _position = Duration.zero;
  var _length = Duration.zero;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _player = ChoirScope.read(context).newPlayer();
    _subs
      ..add(
        _player.positions.listen((p) {
          if (mounted) setState(() => _position = p);
        }),
      )
      ..add(
        _player.playingChanges.listen((p) {
          if (mounted) setState(() => _playing = p);
        }),
      );
  }

  @override
  void didUpdateWidget(_MadeUpChoir old) {
    super.didUpdateWidget(old);
    if (old.shift != widget.shift ||
        old.midi.id != widget.midi.id ||
        _stamp(old.singers, old.octaves) !=
            _stamp(widget.singers, widget.octaves)) {
      _drop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _playing) _player.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final s in _subs) {
      s.cancel();
    }
    _player.close();
    _dir?.delete(recursive: true).catchError((Object _) => Directory(''));
    super.dispose();
  }

  /// What plays is for other settings: stop it and make a new one on play.
  void _drop() {
    if (_playing) _player.pause();
    _generation++;
    _stale = true;
    _busy = false;
  }

  /// The hard spot with the bar before it, where the singers come from.
  Future<void> playBars(int from, int to) async {
    setState(() {
      _drop();
      _bars = (from > 1 ? from - 1 : 1, to);
    });
    await _toggle();
  }

  List<ChoirVoice> get _voices {
    final real = [
      for (final s in widget.singers)
        if (s.part != null)
          ChoirVoice(s.part!, span: s.range, desk: s.profile?.desk),
    ];
    // An empty choir is heard with four to a part.
    final all = real.isNotEmpty
        ? real
        : [
            for (final p in widget.parts)
              for (var i = 0; i < 4; i++) ChoirVoice(p),
          ];
    return [
      for (final v in all)
        if (_on.contains(v.part)) v,
    ];
  }

  Future<void> _toggle() async {
    if (_busy) return;
    if (_playing) return _player.pause();
    if (!_stale) return _player.play();
    final scope = ChoirScope.read(context);
    final text = CT.of(context);
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final (bytes, length) = await renderFit(
        store: scope.store,
        midi: widget.midi,
        voices: _voices,
        octaves: widget.octaves,
        shift: widget.shift,
        bars: _bars,
      );
      if (!mounted || generation != _generation) return;
      final dir = _dir ??= await (await scope.workDirectory()).createTemp(
        'choir-fit-',
      );
      final file = File('${dir.path}/choir-$generation.wav');
      await file.writeAsBytes(bytes, flush: true);
      final opened = await _player.open(file.path);
      if (!mounted || generation != _generation) return;
      setState(() {
        _length = opened ?? length;
        _position = Duration.zero;
        _stale = false;
        _busy = false;
      });
      await _player.play();
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _busy = false;
        _error = e is RenderTooLong ? text.listenTooLong : text.listenFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final ms = _length.inMilliseconds;
    final bars = _bars;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              LimePlay(
                key: const Key('listen_play'),
                playing: _playing,
                busy: _busy,
                label: _playing ? text.listenPause : text.listenPlay,
                onTap: _toggle,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(text.madeUpChoir, style: TT.title),
                    Text(
                      bars == null
                          ? text.wholePiece
                          : text.bars(bars.$1, bars.$2),
                      key: const Key('listen_what'),
                      style: TT.small,
                    ),
                    const SizedBox(height: 5),
                    ProgressBar(
                      height: 5,
                      value: _stale || ms == 0
                          ? 0
                          : (_position.inMilliseconds / ms).clamp(0, 1),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('listen_more'),
                tooltip: text.listenMore,
                isSelected: _open,
                onPressed: () => setState(() => _open = !_open),
                icon: Icon(
                  _open ? Ic.chevronDown : Ic.chevronUp,
                  color: TC.muted,
                ),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                key: const Key('listen_error'),
                style: TT.small,
              ),
            ),
          if (_open) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final p in widget.parts)
                  OptionChip(
                    key: Key('listen_${p.name}'),
                    label: text.partName(p),
                    selected: _on.contains(p),
                    onTap: () => _togglePart(p),
                  ),
              ],
            ),
            if (bars != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextLink(
                  text.wholePiece,
                  key: const Key('listen_whole'),
                  onTap: () => setState(() {
                    _drop();
                    _bars = null;
                  }),
                ),
              ),
            const SizedBox(height: 8),
            Text(text.listenHelp, style: TT.small),
          ],
        ],
      ),
    );
  }

  void _togglePart(ChoirPart p) {
    // The last one stays: silence is nothing to play.
    if (_on.length == 1 && _on.contains(p)) return;
    setState(() {
      if (!_on.remove(p)) _on.add(p);
      _drop();
    });
  }
}
