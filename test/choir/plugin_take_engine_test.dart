import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';
import 'package:resonia/choir/audio/plugin_take_engine.dart';

class _FailingPlayer implements AudioPlayer {
  final failure = StateError('accompaniment cleanup failed');

  @override
  Future<void> stop() async => throw failure;

  @override
  Future<void> dispose() async => throw failure;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Recorder implements AudioRecorder {
  final calls = <String>[];

  @override
  Future<String?> stop() async {
    calls.add('stop');
    return null;
  }

  @override
  Future<void> cancel() async => calls.add('cancel');

  @override
  Future<void> dispose() async => calls.add('dispose');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final action in ['stop', 'cancel', 'close']) {
    test('$action releases the recorder even if the player fails', () async {
      final player = _FailingPlayer();
      final recorder = _Recorder();
      final capture = PluginTakeCapture(player: player, recorder: recorder);
      final done = capture.interruptions.drain<void>();
      final operation = switch (action) {
        'stop' => capture.stop(),
        'cancel' => capture.cancel(),
        _ => capture.close(),
      };
      await expectLater(operation, throwsA(same(player.failure)));
      expect(recorder.calls, [action == 'close' ? 'dispose' : action]);
      if (action != 'close') {
        await expectLater(capture.close(), throwsA(same(player.failure)));
      }
      await done;
    });
  }
}
