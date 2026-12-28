import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../trainer/ui/kit.dart';
import '../../trainer/ui/screen_awake.dart';
import '../audio/quartet_audio.dart';
import '../audio/quartet_player.dart';
import '../audio/stem_mixer.dart';
import '../audio/take_engine.dart';
import '../domain/assignment.dart';
import '../domain/choir.dart';
import '../domain/quartet.dart';
import '../domain/work.dart';
import '../midi/midi_check.dart';
import 'choir_refresh.dart';
import 'choir_scope.dart';
import 'choir_text.dart';
import 'quartet_result.dart';
import 'quartet_take_screen.dart';
import 'quartet_text.dart';
import 'works_text.dart';

/// Four voices on one phone (KORO-DORTSES-01 slice 1): sets the passage up
/// once, then holds its recordings and plays them together.
class QuartetScreen extends StatefulWidget {
  const QuartetScreen({super.key, required this.workId});
  final String workId;

  @override
  State<QuartetScreen> createState() => _QuartetScreenState();
}

class _QuartetScreenState extends State<QuartetScreen> with ChoirRefreshHold {
  QuartetSession? _session;
  Uint8List? _midi;
  var _loaded = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = ChoirScope.read(context).store;
    setState(() => _failed = false);
    try {
      final w = store.workRepo.work(widget.workId);
      final s = w == null ? null : await store.quartets.find(w.choirId, w.id);
      final midi = s == null
          ? null
          : await (await store.quartets.midiFile(s)).readAsBytes();
      if (!mounted) return;
      setState(() {
        _session = s;
        _midi = midi;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _delete() async {
    final text = CT.of(context);
    final store = ChoirScope.read(context).store;
    if (!await confirmDialog(
      context,
      title: text.deleteQuartet,
      message: text.deleteQuartetBody,
      cancel: text.cancel,
      confirm: text.delete,
    )) {
      return;
    }
    await store.quartets.remove(_session!);
    if (mounted) {
      setState(() {
        _session = null;
        _midi = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final store = ChoirScope.of(context).store;
    final w = store.workRepo.work(widget.workId);
    if (w == null) {
      return ChoirPage(
        title: text.quartet,
        children: [Text(text.workGone, style: TT.body)],
      );
    }
    if (!_loaded) {
      return ChoirPage(
        title: text.quartet,
        crumb: w.title,
        children: [
          if (_failed) ...[
            Text(text.quartetFailed, style: TT.body),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: Text(text.tryAgain)),
          ] else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 60),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      );
    }
    final s = _session;
    if (s == null) {
      return _Setup(
        work: w,
        onReady: (session, midi) => setState(() {
          _session = session;
          _midi = midi;
        }),
      );
    }
    return _FourVoices(
      key: ValueKey(s.id),
      session: s,
      midi: _midi!,
      onDelete: _delete,
    );
  }
}

/// Which bars, how fast, and whether the MIDI says what the parts sing.
class _Setup extends StatefulWidget {
  const _Setup({required this.work, required this.onReady});
  final Work work;
  final void Function(QuartetSession, Uint8List) onReady;

  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  late final ChoirPlayer _player;
  late final List<ReferenceAsset> _files;
  late ReferenceAsset _file;
  final _from = TextEditingController();
  final _to = TextEditingController();
  var _tempo = 100;
  final _down = <ChoirPart>{};
  Uint8List? _midi;
  MidiCheck? _check;
  var _badBars = false;
  var _failed = false;
  var _busy = false;
  var _generation = 0;
  var _notes = 0;
  Directory? _dir;

  @override
  void initState() {
    super.initState();
    final scope = ChoirScope.read(context);
    _player = scope.newPlayer();
    _files = [
      for (final r in scope.store.workRepo.midiOf(widget.work))
        if (r.trackParts.isNotEmpty) r,
    ];
    if (_files.isNotEmpty) {
      _file = _files.last;
      _open();
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _player.close();
    _dir?.delete(recursive: true).catchError((Object _) => Directory(''));
    super.dispose();
  }

  /// Reads the file and proposes its opening, no longer than advised.
  Future<void> _open() async {
    final store = ChoirScope.read(context).store;
    final generation = ++_generation;
    setState(() {
      _check = null;
      _midi = null;
      _failed = false;
    });
    try {
      final path = await store.ensureMedia(_file.id);
      final midi = await File(path).readAsBytes();
      final all = await checkQuartetMidi(
        midi,
        _file.trackParts,
        _down,
        tempoFactor: _tempo / 100,
      );
      if (!mounted || generation != _generation) return;
      final fits = all.long
          ? (all.lastMeasure * quartetAdvisedSeconds / all.seconds).floor()
          : all.lastMeasure;
      _midi = midi;
      _from.text = '1';
      _to.text = '${fits < 1 ? 1 : fits}';
      await _recheck();
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() => _failed = true);
      }
    }
  }

  Future<void> _recheck() async {
    final midi = _midi;
    if (midi == null) return;
    final generation = ++_generation;
    final from = int.tryParse(_from.text), to = int.tryParse(_to.text);
    if (from == null || to == null) {
      setState(() {
        _badBars = true;
        _check = null;
      });
      return;
    }
    try {
      final check = await checkQuartetMidi(
        midi,
        _file.trackParts,
        {..._down},
        from: from,
        to: to,
        tempoFactor: _tempo / 100,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        // Bars past the end would quietly shrink; say so instead.
        _badBars = to > check.lastMeasure;
        _check = check;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _badBars = true;
        _check = null;
      });
    }
  }

  QuartetMusic _music(MidiCheck check) => QuartetMusic(
    midi: _midi!,
    trackParts: _file.trackParts,
    octaveDown: {..._down},
    from: check.fromMeasure,
    to: check.toMeasure,
    tempoFactor: _tempo / 100,
  );

  Future<void> _playFirst(ChoirPart part) async {
    final scope = ChoirScope.read(context);
    final text = CT.of(context);
    try {
      final dir = _dir ??= await (await scope.workDirectory()).createTemp(
        'choir-practice-',
      );
      final out = '${dir.path}/mix-${++_notes}.wav';
      await writeFirstNote(_music(_check!), part, out);
      if (!mounted) return;
      await _player.open(out);
      await _player.play();
    } catch (_) {
      if (mounted) toast(context, text.renderFailed);
    }
  }

  bool get _ready {
    final c = _check;
    return c != null &&
        !_badBars &&
        !c.tooLong &&
        c.parts.values.any((p) => p.notes > 0);
  }

  Future<void> _create() async {
    final store = ChoirScope.read(context).store;
    final text = CT.of(context);
    final check = _check!, midi = _midi!;
    setState(() => _busy = true);
    try {
      await _player.pause();
      final session = await store.quartets.create(
        QuartetSession(
          id: store.newHex(),
          choirId: widget.work.choirId,
          workId: widget.work.id,
          title: widget.work.title,
          fromMeasure: check.fromMeasure,
          toMeasure: check.toMeasure,
          tempo: _tempo,
          createdAt: store.now.toUtc(),
          trackParts: _file.trackParts,
          octaveDown: {..._down},
        ),
        midi,
      );
      if (mounted) widget.onReady(session, midi);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      toast(context, text.quartetFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final check = _check;
    Widget bar(String key, String label, TextEditingController c) => Expanded(
      child: TextField(
        key: Key(key),
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(4),
        ],
        onChanged: (_) => _recheck(),
        decoration: choirField(label),
      ),
    );
    return ChoirPage(
      title: text.quartet,
      crumb: widget.work.title,
      bottom: BigButton(
        key: const Key('quartet_create'),
        label: text.startQuartet,
        icon: Ic.mic,
        busy: _busy,
        onPressed: _ready && !_busy ? _create : null,
      ),
      children: [
        Text(text.quartetIntro, style: TT.body),
        if (_failed) ...[
          const SizedBox(height: 16),
          Text(text.quartetFailed, style: TT.body),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _open, child: Text(text.tryAgain)),
        ],
        if (_files.length > 1) ...[
          Caption(text.caps(text.workMidi)),
          for (final f in _files)
            ChoiceTile(
              key: Key('quartet_midi_${f.id}'),
              label: f.fileName,
              selected: f == _file,
              multi: false,
              onTap: () {
                if (f == _file) return;
                _file = f;
                _down.clear();
                _open();
              },
            ),
        ],
        if (_midi != null) ...[
          Caption(text.caps(text.quartetPassage)),
          Row(
            children: [
              bar('quartet_from', text.firstBar, _from),
              const SizedBox(width: 10),
              bar('quartet_to', text.lastBar, _to),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              _badBars
                  ? text.quartetBadBars
                  : check == null
                  ? ''
                  : check.tooLong
                  ? text.quartetTooLong
                  : [
                      text.quartetLength(
                        clockText(Duration(seconds: check.seconds.round())),
                      ),
                      if (check.long) text.quartetLong,
                    ].join(' '),
              style: TT.small.copyWith(
                color: _badBars || (check?.tooLong ?? false)
                    ? TC.coralDeep
                    : null,
              ),
            ),
          ),
          Caption(text.caps(text.quartetTempo)),
          Wrap(
            spacing: 7,
            children: [
              for (final t in const [80, 90, 100])
                OptionChip(
                  key: Key('quartet_tempo_$t'),
                  label: text.percentOf(t),
                  selected: _tempo == t,
                  onTap: () {
                    setState(() => _tempo = t);
                    _recheck();
                  },
                ),
            ],
          ),
        ],
        if (check != null && !_badBars) ...[
          Caption(text.caps(text.quartetParts)),
          Text(text.quartetPartsHint, style: TT.small),
          const SizedBox(height: 10),
          for (final p in ChoirPart.values) _partRow(text, p, check.parts[p]),
        ],
      ],
    );
  }

  Widget _partRow(CT text, ChoirPart part, PartCheck? check) {
    final first = check?.firstKey;
    final down = _down.contains(part);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: AppCard(
        key: Key('quartet_check_${part.name}'),
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        radius: 18,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text.partName(part), style: TT.title),
                  const SizedBox(height: 3),
                  if (check == null)
                    Text(text.notInMidi, style: TT.small)
                  else if (first == null)
                    Text(text.noNotesHere, style: TT.small)
                  else ...[
                    Text(text.firstNote(first), style: TT.small),
                    if (check.shortNotes > 0)
                      Text(text.shortNotes(check.shortNotes), style: TT.small),
                    if (check.dividedMeasures.isNotEmpty)
                      Text(
                        text.dividedNotes(check.dividedMeasures),
                        style: TT.small,
                      ),
                    if (!check.scorable)
                      Text(
                        text.partNotScorable,
                        style: TT.small.copyWith(color: TC.warn),
                      ),
                    if (check.looksOctaveHigh)
                      Text(
                        text.looksHigh,
                        style: TT.small.copyWith(color: TC.warn),
                      ),
                    TextLink(
                      down ? text.undoOctave : text.lowerOctave,
                      key: Key('quartet_octave_${part.name}'),
                      onTap: () {
                        setState(
                          () => down ? _down.remove(part) : _down.add(part),
                        );
                        _recheck();
                      },
                    ),
                  ],
                ],
              ),
            ),
            if (first != null)
              IconButton(
                key: Key('quartet_first_${part.name}'),
                tooltip: '${text.partName(part)}: ${text.firstNote(first)}',
                onPressed: () => _playFirst(part),
                icon: Icon(Ic.play, color: TC.primary),
              ),
          ],
        ),
      ),
    );
  }
}

/// The player: every voice can be turned on and off while it sounds.
class _FourVoices extends StatefulWidget {
  const _FourVoices({
    super.key,
    required this.session,
    required this.midi,
    required this.onDelete,
  });
  final QuartetSession session;
  final Uint8List midi;
  final VoidCallback onDelete;

  @override
  State<_FourVoices> createState() => _FourVoicesState();
}

class _FourVoicesState extends State<_FourVoices> with WidgetsBindingObserver {
  late QuartetSession _session = widget.session;
  late final _music = QuartetMusic.of(widget.session, widget.midi);
  late final ChoirPlayer _audio;
  QuartetPlayer? _player;
  Directory? _dir;
  QuartetTimes? _times;
  Map<ChoirPart, String> _midiStems = const {};
  Map<ChoirPart, PartCheck> _checks = const {};
  final _on = {...ChoirPart.values};
  final _levels = <ChoirPart, double>{};
  final _takePaths = <ChoirPart, String>{};
  ChoirPart? _opened;
  double? _shifting;
  var _failed = false;

  /// Parts that sound at all: by a singer or by the MIDI.
  List<ChoirPart> get _parts => [
    for (final p in ChoirPart.values)
      if (_midiStems.containsKey(p)) p,
  ];

  bool _sings(ChoirPart p) => (_checks[p]?.notes ?? 0) > 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _audio = ChoirScope.read(context).newPlayer();
    _prepare();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _player?.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final player = _player;
    player == null ? _audio.close() : player.dispose();
    _dir?.delete(recursive: true).catchError((Object _) => Directory(''));
    super.dispose();
  }

  Future<void> _prepare() async {
    final scope = ChoirScope.read(context);
    setState(() => _failed = false);
    try {
      final dir = _dir ??= await (await scope.workDirectory()).createTemp(
        'choir-practice-',
      );
      final check = await checkQuartetMidi(
        widget.midi,
        _session.trackParts,
        _session.octaveDown,
        from: _session.fromMeasure,
        to: _session.toMeasure,
        tempoFactor: _music.tempoFactor,
      );
      final (stems, times) = await renderMidiStems(
        _music,
        check.parts.keys.toSet(),
        dir.path,
      );
      await _readPaths();
      if (!mounted) return;
      final player = QuartetPlayer(
        player: _audio,
        directory: dir,
        samples: times.samples,
        seconds: times.seconds,
        bars: ChoirWave.barCount,
      );
      setState(() {
        _checks = check.parts;
        _midiStems = stems;
        _times = times;
        _player = player;
      });
      await player.show(_stems());
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _readPaths() async {
    final repo = ChoirScope.read(context).store.quartets;
    final session = _session;
    final paths = {
      for (final e in session.takes.entries)
        e.key: await repo.takePath(session, e.value),
    };
    _takePaths
      ..clear()
      ..addAll(paths);
  }

  Stem _stem(ChoirPart p) {
    final take = _session.takes[p];
    final path = _takePaths[p];
    final level = _levels[p] ?? 1;
    if (take == null || path == null) {
      return Stem(path: _midiStems[p]!, level: level, on: _on.contains(p));
    }
    return Stem(
      path: path,
      leadSeconds: take.leadSeconds,
      shiftMs: take.shiftMs,
      level: level,
      on: _on.contains(p),
    );
  }

  List<Stem> _stems() => [for (final p in _parts) _stem(p)];

  void _remix(VoidCallback change) {
    setState(change);
    _player?.show(_stems());
  }

  void _solo(ChoirPart p) => _remix(
    () => _on
      ..clear()
      ..add(p),
  );

  Future<void> _record(ChoirPart part) async {
    await _player?.pause();
    if (!mounted) return;
    final next = await Navigator.of(context).push<QuartetSession>(
      MaterialPageRoute(
        builder: (_) => QuartetTakeScreen(
          session: _session,
          music: _music,
          part: part,
          check: _checks[part]!,
        ),
      ),
    );
    if (next == null || !mounted) return;
    await _changed(next);
    if (mounted) _remix(() => _on.add(part));
  }

  Future<void> _changed(QuartetSession next) async {
    _session = next;
    await _readPaths();
  }

  Future<void> _shift(ChoirPart part, int ms) async {
    final repo = ChoirScope.read(context).store.quartets;
    final next = await repo.update(
      _session.withTake(part, _session.takes[part]!.shifted(ms)),
    );
    if (!mounted) return;
    _session = next;
    _remix(() => _shifting = null);
  }

  Future<void> _deleteTake(ChoirPart part) async {
    final text = CT.of(context);
    final repo = ChoirScope.read(context).store.quartets;
    if (!await confirmDialog(
      context,
      title: text.deletePartTake,
      message: text.deletePartBody,
      cancel: text.cancel,
      confirm: text.delete,
    )) {
      return;
    }
    await _changed(await repo.removeTake(_session, part));
    if (mounted) _remix(() {});
  }

  void _seeResult(ChoirPart part) {
    _player?.pause();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuartetResultScreen(
          title: _session.title,
          score: _session.takes[part]!.score,
          music: _music,
          part: part,
          voice: _stem(part),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final player = _player;
    final next = _parts
        .where((p) => _sings(p) && !_session.takes.containsKey(p))
        .firstOrNull;
    return ChoirPage(
      title: _session.title,
      crumb: text.quartet,
      subtitle: text.quartetBars(
        _session.fromMeasure,
        _session.toMeasure,
        _session.tempo,
      ),
      bottom: next == null || player == null
          ? null
          : BigButton(
              key: const Key('quartet_next'),
              label: text.nextSinger(next),
              icon: Ic.mic,
              onPressed: () => _record(next),
            ),
      children: [
        if (_failed) ...[
          Text(text.renderFailed, style: TT.body),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _prepare, child: Text(text.tryAgain)),
        ] else if (player == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 60),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          ListenableBuilder(
            listenable: player,
            // The app pauses the music when the screen goes dark.
            builder: (context, _) =>
                ScreenAwake(on: player.playing, child: _deck(text, player)),
          ),
          const SizedBox(height: 8),
          for (final p in ChoirPart.values) _row(text, p),
          const SizedBox(height: 8),
          TextLink(
            text.deleteQuartet,
            key: const Key('quartet_delete'),
            onTap: () async {
              await player.pause();
              widget.onDelete();
            },
          ),
        ],
      ],
    );
  }

  Widget _deck(CT text, QuartetPlayer player) {
    final at = player.position;
    final small = TextStyle(color: TC.heroMuted, fontSize: 13);
    final silent = !_parts.any(_on.contains);
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(
                silent
                    ? text.allOff
                    : text.barNow(_times!.measureAt(at.inMilliseconds / 1000)),
                key: const Key('quartet_now'),
                style: TextStyle(
                  color: TC.onHero,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${clockText(at)} / ${clockText(player.length)}',
                style: small,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ChoirWave(
            peaks: player.peaks.isEmpty
                ? List.filled(ChoirWave.barCount, 0.0)
                : player.peaks,
            progress: at.inMilliseconds / player.length.inMilliseconds,
            onSeek: player.ready
                ? (f) => player.seek(player.length * f.clamp(0.0, 1.0))
                : null,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: const Key('quartet_all'),
                    onPressed: _on.length == ChoirPart.values.length
                        ? null
                        : () => _remix(() => _on.addAll(ChoirPart.values)),
                    style: TextButton.styleFrom(
                      foregroundColor: TC.onHero,
                      disabledForegroundColor: TC.heroMuted,
                    ),
                    child: Text(text.allVoices),
                  ),
                ),
              ),
              LimePlay(
                key: const Key('quartet_play'),
                playing: player.playing,
                busy: !player.ready && player.busy,
                label: player.playing ? text.pause : text.play,
                onTap: player.toggle,
              ),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: IconButton(
                    key: const Key('quartet_restart'),
                    tooltip: text.replayStart,
                    onPressed: player.ready
                        ? () => player.seek(Duration.zero)
                        : null,
                    color: TC.onHero,
                    icon: const Icon(Ic.skipBack),
                  ),
                ),
              ),
            ],
          ),
          if (player.failed)
            Semantics(
              liveRegion: true,
              child: Text(text.mixFailed, style: small),
            ),
        ],
      ),
    );
  }

  Widget _row(CT text, ChoirPart p) {
    final sounds = _midiStems.containsKey(p);
    final on = sounds && _on.contains(p);
    final take = _session.takes[p];
    final percent = take?.score?.percent;
    final opened = _opened == p;
    final name = text.partName(p);
    final status = !sounds
        ? text.notInMidi
        : take == null
        ? _sings(p)
              ? text.midiSound
              : text.noNotesHere
        : percent != null
        ? text.trialPercent(percent)
        : take.score == null
        ? text.guidedUnscored
        : text.notScored;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: AppCard(
        key: Key('quartet_row_${p.name}'),
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        radius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: sounds ? () => _solo(p) : null,
              // The same action is a button under the options.
              excludeFromSemantics: true,
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: on ? TC.primary : null,
                        border: Border.all(
                          color: sounds ? TC.primary : TC.line,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        name[0],
                        style: TT.title.copyWith(
                          color: on
                              ? TC.contrastOn(TC.primary)
                              : sounds
                              ? TC.primary
                              : TC.muted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: TT.title),
                        const SizedBox(height: 2),
                        Text(status, style: TT.small),
                      ],
                    ),
                  ),
                  if (sounds) ...[
                    Semantics(
                      label: text.voiceSwitch(p),
                      child: Switch(
                        key: Key('quartet_on_${p.name}'),
                        value: on,
                        onChanged: (v) =>
                            _remix(() => v ? _on.add(p) : _on.remove(p)),
                      ),
                    ),
                    IconButton(
                      key: Key('quartet_more_${p.name}'),
                      tooltip: '$name: ${text.moreFor}',
                      onPressed: () => setState(() {
                        _opened = opened ? null : p;
                        _shifting = null;
                      }),
                      icon: Icon(
                        opened ? Ic.chevronUp : Ic.chevronDown,
                        size: 18,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (opened) _options(text, p, take),
          ],
        ),
      ),
    );
  }

  Widget _options(CT text, ChoirPart p, QuartetTake? take) {
    final shift = _shifting ?? take?.shiftMs.toDouble() ?? 0;
    final offset = take?.score?.entryOffsetMs;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 10, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 4,
            children: [
              TextButton(
                key: Key('quartet_solo_${p.name}'),
                onPressed: () => _solo(p),
                child: Text(text.onlyThis),
              ),
              if (_sings(p))
                TextButton(
                  key: Key('quartet_record_${p.name}'),
                  onPressed: () => _record(p),
                  child: Text(
                    take == null ? text.recordPart : text.recordAgain,
                  ),
                ),
              if (take != null) ...[
                TextButton(
                  key: Key('quartet_result_${p.name}'),
                  onPressed: () => _seeResult(p),
                  child: Text(text.seeResult),
                ),
                TextButton(
                  key: Key('quartet_delete_${p.name}'),
                  onPressed: () => _deleteTake(p),
                  child: Text(text.deletePartTake),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(text.partLevel, style: TT.small),
          Slider(
            key: Key('quartet_level_${p.name}'),
            value: _levels[p] ?? 1,
            max: 1.5,
            divisions: 15,
            label: text.percentOf(((_levels[p] ?? 1) * 100).round()),
            semanticFormatterCallback: (v) =>
                '${text.partLevel} ${text.percentOf((v * 100).round())}',
            onChanged: (v) => setState(() => _levels[p] = v),
            onChangeEnd: (_) => _remix(() {}),
          ),
          if (take != null) ...[
            Row(
              children: [
                Expanded(child: Text(text.partShift, style: TT.small)),
                Text(text.alignValue(shift.round()), style: TT.small),
              ],
            ),
            Slider(
              key: Key('quartet_shift_${p.name}'),
              value: shift,
              min: -QuartetTake.shiftRangeMs.toDouble(),
              max: QuartetTake.shiftRangeMs.toDouble(),
              divisions: 40,
              semanticFormatterCallback: (v) => text.alignValue(v.round()),
              onChanged: (v) => setState(() => _shifting = v),
              onChangeEnd: (v) => _shift(p, v.round()),
            ),
            Text(text.shiftHint, style: TT.small),
            if (offset != null &&
                offset.abs() >= 60 &&
                (offset - take.shiftMs).abs() >= 20)
              TextLink(
                text.shiftProposal(offset),
                key: Key('quartet_propose_${p.name}'),
                onTap: () => _shift(p, offset),
              ),
          ],
        ],
      ),
    );
  }
}
