// KORO-DORTSES-01 slice 1: mixing the four voices, swapping them while they
// play, and keeping the session on this device only.
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/audio/quartet_audio.dart';
import 'package:resonia/choir/audio/quartet_player.dart';
import 'package:resonia/choir/audio/stem_mixer.dart';
import 'package:resonia/choir/audio/take_engine.dart';
import 'package:resonia/choir/audio/wav_io.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/choir/domain/part_score.dart';
import 'package:resonia/choir/domain/quartet.dart';
import 'package:resonia/choir/domain/work.dart';
import 'package:resonia/choir/midi/midi_check.dart';
import 'package:resonia/choir/midi/midi_section.dart';
import 'package:resonia/choir/midi/smf_reader.dart';
import 'package:resonia/domain/audio/capture_quality.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';

import 'support/choir_lab.dart';
import 'support/midi_file.dart';
import 'support/sung.dart';

const _map = {
  1: ChoirPart.soprano,
  2: ChoirPart.alto,
  3: ChoirPart.tenor,
  4: ChoirPart.bass,
};

class _Player implements ChoirPlayer {
  final at = StreamController<Duration>.broadcast(sync: true);
  final on = StreamController<bool>.broadcast(sync: true);
  final log = <String>[];
  Completer<void>? holdOpen;
  @override
  Stream<Duration> get positions => at.stream;
  @override
  Stream<bool> get playingChanges => on.stream;
  @override
  Future<Duration?> open(String path, {bool loop = false}) async {
    log.add('open ${path.split('/').last}');
    // Like the real player: stopping and starting over at zero.
    on.add(false);
    at.add(Duration.zero);
    await holdOpen?.future;
    return const Duration(seconds: 10);
  }

  @override
  Future<void> play() async {
    log.add('play');
    on.add(true);
  }

  @override
  Future<void> pause() async {
    log.add('pause');
    on.add(false);
  }

  @override
  Future<void> seek(Duration to) async => log.add('seek ${to.inMilliseconds}');
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> close() async {}
}

/// A clock that stands still.
class _Still extends Stopwatch {
  @override
  Duration get elapsed => Duration.zero;
}

void main() {
  late Directory tmp;
  setUp(() async => tmp = await Directory.systemTemp.createTemp('quartet-'));
  tearDown(() => tmp.delete(recursive: true));

  String tone(String name, double hz, {double gain = 0.2, double lead = 0}) {
    final s = Int16List(((2 + lead) * 44100).round());
    for (var i = 0; i < s.length; i++) {
      s[i] = (gain * 32767 * sin(2 * pi * hz * i / 44100)).round();
    }
    final path = '${tmp.path}/$name.wav';
    File(path).writeAsBytesSync(encodeWav(s, 44100));
    return path;
  }

  double rms(Int16List s) => sqrt(s.fold(0.0, (a, v) => a + v * v) / s.length);

  test('turning a voice off leaves the others sample for sample', () {
    final paths = [
      for (final (i, hz) in [523.0, 392.0, 262.0, 131.0].indexed)
        tone('v$i', hz, gain: 0.05 + i * 0.25),
    ];
    Int16List mix(Set<int> on) => mixStems(
      [for (final (i, p) in paths.indexed) Stem(path: p, on: on.contains(i))],
      length: 88200,
      sampleRateHz: 44100,
    );
    final single = [
      for (var i = 0; i < 4; i++) mix({i}),
    ];
    // Near one loudness, although one was recorded far quieter.
    for (final s in single) {
      expect(rms(s) / rms(single.first), closeTo(1, 0.05));
    }
    for (final on in [
      {0, 1, 2, 3},
      {0, 2},
      {1, 2, 3},
    ]) {
      final out = mix(on);
      expect(out.length, 88200);
      for (var i = 0; i < out.length; i += 101) {
        expect(out[i], closeTo(on.fold(0, (a, n) => a + single[n][i]), 3));
      }
    }
    final none = mix({});
    expect(none.length, 88200);
    expect(none.every((v) => v == 0), isTrue);
  });

  test('a nearly silent recording is not blown up into noise', () {
    final out = mixStems(
      [Stem(path: tone('q', 220, gain: 0.0005))],
      length: 44100,
      sampleRateHz: 44100,
    );
    expect(rms(out), lessThan(100));
  });

  test('the lead and the shift place a recording; nothing before is lost', () {
    final s = Int16List(44100)..[20000] = 12000;
    final path = '${tmp.path}/click.wav';
    File(path).writeAsBytesSync(encodeWav(s, 44100));
    int where(int shiftMs) {
      final out = mixStems(
        [Stem(path: path, leadSeconds: 15000 / 44100, shiftMs: shiftMs)],
        length: 30000,
        sampleRateHz: 44100,
      );
      return out.indexWhere((v) => v.abs() > 1000);
    }

    expect(where(0), closeTo(5000, 1));
    expect(where(100), closeTo(5000 - 4410, 1));
    expect(where(-100), closeTo(5000 + 4410, 1));
  });

  test('two minutes of four voices (a Mac figure)', () async {
    final random = Random(3);
    final s = Int16List(120 * 44100);
    for (var i = 0; i < s.length; i++) {
      s[i] = random.nextInt(8000) - 4000;
    }
    final path = '${tmp.path}/long.wav';
    File(path).writeAsBytesSync(encodeWav(s, 44100));
    final clock = Stopwatch()..start();
    final peaks = await writeMix(
      List.filled(4, Stem(path: path)),
      s.length,
      '${tmp.path}/mix-1.wav',
      46,
    );
    // ignore: avoid_print
    print('4 × 2 min mixed in ${clock.elapsedMilliseconds} ms');
    expect(peaks.length, 46);
    expect(clock.elapsed, lessThan(const Duration(seconds: 20)));
  });

  test('a sung part lands where its MIDI sounds', () async {
    final music = QuartetMusic(
      midi: Uint8List.fromList(breathingSatb()),
      trackParts: _map,
      octaveDown: const {},
      from: 3,
      to: 6,
      tempoFactor: 0.8,
    );
    final file = readSmf(music.midi);
    final notes = partNotes(
      file: file,
      section: MidiSection.of(file, from: 3, to: 6),
      trackParts: _map,
      part: ChoirPart.tenor,
      tempoFactor: 0.8,
    );
    final backing = await renderBacking(music, ChoirPart.tenor, guided: false);
    const lag = 240;
    final lead = sectionLead(backing, lag);
    final voice = Sung(lead + 11)..line(notes, at: lead);
    final path = '${tmp.path}/vocal.wav';
    File(path).writeAsBytesSync(encodeWav(voice.pcm, 44100));
    final score = await scoreTake(
      music: music,
      part: ChoirPart.tenor,
      vocalPath: path,
      backing: backing,
      lagMs: lag,
      delayUnknown: false,
      source: MeasurementSource.synthetic,
    );
    expect(score.percent, 100);
    expect(score.measures.map((m) => m.measure), [3, 4, 5, 6]);

    final (stems, times) = await renderMidiStems(music, {
      ChoirPart.tenor,
    }, tmp.path);
    expect(times.measures.first, (3, 0.0));
    expect(times.measureAt(2.6), 4);
    int firstSound(Stem s) => mixStems(
      [s],
      length: times.samples,
      sampleRateHz: 44100,
    ).indexWhere((v) => v.abs() > 700);
    final midi = firstSound(Stem(path: stems[ChoirPart.tenor]!));
    final sung = firstSound(Stem(path: path, leadSeconds: lead));
    expect((midi - sung).abs() / 44.1, lessThan(20), reason: 'milliseconds');
  });

  group('player', () {
    late _Player audio;
    late List<Completer<void>> mixes;
    late QuartetPlayer player;
    setUp(() {
      audio = _Player();
      mixes = [];
      player = QuartetPlayer(
        player: audio,
        directory: tmp,
        samples: 441000,
        seconds: 10,
        clock: _Still.new,
        mix: (stems, samples, out, bars) async {
          final gate = Completer<void>();
          mixes.add(gate);
          await gate.future;
          return const [1];
        },
      );
    });
    tearDown(() => player.dispose());

    Future<void> first() async {
      final shown = player.show(const []);
      await pumpEventQueue();
      mixes.last.complete();
      await shown;
    }

    test('a voice comes in where the music has got to by then', () async {
      await first();
      await player.toggle();
      expect(player.playing, isTrue);
      audio.at.add(const Duration(seconds: 2));
      final swap = player.show(const []);
      await pumpEventQueue();
      expect(player.playing, isTrue, reason: 'the old mix goes on');
      audio.at.add(const Duration(milliseconds: 2600));
      audio.log.clear();
      mixes.last.complete();
      await swap;
      expect(audio.log, ['open mix-2.wav', 'seek 2600', 'play']);
      expect(player.position, const Duration(milliseconds: 2600));
      expect(player.playing, isTrue);
    });

    test('of quick taps only the last one is heard', () async {
      await first();
      audio.log.clear();
      final a = player.show(const []);
      final b = player.show(const []);
      await pumpEventQueue();
      mixes[2].complete();
      await b;
      mixes[1].complete();
      await a;
      expect(audio.log, ['open mix-3.wav']);
      expect(player.busy, isFalse);
    });

    test('pausing during a swap stays paused', () async {
      await first();
      await player.toggle();
      final hold = audio.holdOpen = Completer<void>();
      final swap = player.show(const []);
      await pumpEventQueue();
      mixes.last.complete();
      await pumpEventQueue();
      await player.pause();
      audio.log.clear();
      hold.complete();
      await swap;
      expect(audio.log, isNot(contains('play')));
      expect(player.playing, isFalse);
    });

    test('two swaps never open into each other', () async {
      await first();
      await player.toggle();
      audio.log.clear();
      final hold = audio.holdOpen = Completer<void>();
      final a = player.show(const []);
      await pumpEventQueue();
      mixes.last.complete();
      await pumpEventQueue();
      final b = player.show(const []);
      await pumpEventQueue();
      mixes.last.complete();
      await pumpEventQueue();
      expect(audio.log, ['open mix-2.wav']);
      hold.complete();
      await Future.wait([a, b]);
      expect(audio.log, ['open mix-2.wav', 'play', 'open mix-3.wav', 'play']);
      expect(player.playing, isTrue);
      expect(player.busy, isFalse);
    });
  });

  group('session', () {
    late ChoirLab lab;
    setUp(() async => lab = await ChoirLab.open());
    tearDown(() => lab.close());

    test('stays on the phone, and goes with its work and choir', () async {
      lab.work.migrated = true;
      final sef = await lab.phone('sef');
      final work = await sef.workRepo.create(
        choirId: lab.choirId,
        title: 'Gloria',
      );
      final root = Directory('${lab.tmp.path}/sef/choir_media/quartets');
      Future<QuartetSession> start(Work w) => sef.quartets.create(
        QuartetSession(
          id: sef.newHex(),
          choirId: lab.choirId,
          workId: w.id,
          title: w.title,
          fromMeasure: 1,
          toMeasure: 6,
          tempo: 90,
          createdAt: sef.now.toUtc(),
          trackParts: _map,
          octaveDown: const {ChoirPart.tenor},
        ),
        Uint8List.fromList(breathingSatb()),
      );
      Future<QuartetSession> record(QuartetSession s, ChoirPart p) =>
          sef.quartets.keep(
            s,
            p,
            tone('take', 200),
            (file) => QuartetTake(
              file: file,
              leadSeconds: 3.8,
              route: AudioRouteKind.wired,
              recordedAt: sef.now.toUtc(),
              score: PartScore(
                status: ScoreStatus.noVoice,
                notes: const [],
                provenance: const MeasurementProvenance(),
              ),
            ),
          );

      final before = sef.revision;
      var s = await record(await start(work), ChoirPart.bass);
      final old = File(
        await sef.quartets.takePath(s, s.takes[ChoirPart.bass]!),
      );
      // Block the atomic metadata write after the new WAV has been copied.
      // The previous take must remain the only retained voice.
      final blocker = await Directory(
        '${old.parent.path}/session.json.tmp',
      ).create();
      await expectLater(
        record(s, ChoirPart.bass),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        (await sef.quartets.find(lab.choirId, work.id))!.toJson(),
        s.toJson(),
      );
      expect(
        await old.parent
            .list()
            .where((entry) => entry.path.endsWith('.wav'))
            .map((entry) => entry.path)
            .toList(),
        [old.path],
      );
      await blocker.delete();
      s = await record(s, ChoirPart.bass);
      expect(await old.exists(), isFalse, reason: 'the earlier take is gone');
      expect(sef.revision, before, reason: 'the choir document is untouched');

      final again = (await sef.quartets.find(lab.choirId, work.id))!;
      expect(again.toJson(), s.toJson());
      final kept = File(
        await sef.quartets.takePath(again, again.takes[ChoirPart.bass]!),
      );
      expect(await kept.exists(), isTrue);

      s = await sef.quartets.removeTake(again, ChoirPart.bass);
      expect(await kept.exists(), isFalse);

      await sef.quartets.sweep();
      expect(await sef.quartets.find(lab.choirId, work.id), isNotNull);
      final broken = Directory('${root.path}/${sef.newHex()}');
      await broken.create();
      await File('${broken.path}/session.json').writeAsString('{');
      await sef.quartets.sweep();
      expect(await broken.exists(), isFalse);

      await sef.workRepo.remove(work);
      expect(await root.list().isEmpty, isTrue);

      final next = await sef.workRepo.create(
        choirId: lab.choirId,
        title: 'Kyrie',
      );
      await record(await start(next), ChoirPart.alto);
      await sef.forgetChoir(sef.choir(lab.choirId)!);
      expect(await root.list().isEmpty, isTrue);
    });

    test('"delete my data" takes the recordings with it', () async {
      lab.work.migrated = true;
      final sef = await lab.phone('sef');
      final dir = Directory('${lab.tmp.path}/sef/choir_media/quartets/x');
      await dir.create(recursive: true);
      await sef.clearAll();
      expect(await dir.exists(), isFalse);
    });

    test('a take name cannot leave its folder', () {
      expect(
        () => QuartetTake.fromJson({
          'file': '../../secret.wav',
          'leadSeconds': 1,
          'route': 'wired',
          'recordedAt': '2026-12-29T10:00:00.000Z',
          'score': null,
          'shiftMs': 0,
        }),
        throwsFormatException,
      );
    });
  });
}
