import 'dart:convert';

import 'package:flutter/services.dart';

/// Pre-recorded single piano notes (Salamander Grand Piano, CC BY 3.0; see
/// `piano_licence.dart`).
///
/// `assets/audio/piano/notes/catalog.json` lists WAVs by the note they
/// sound (`"F#4": "assets/audio/piano/notes/Fs4.wav"`), a minor third apart;
/// `PianoSampler` moves them to the notes between. The whole catalog is ignored
/// until `rightsReference` names who recorded the notes and on what terms:
/// files of unclear origin are never played (AGENTS). A missing or unlisted
/// note falls back to the additive piano synth; [isRecorded] tells which.
class PianoNoteBank {
  PianoNoteBank({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const catalogPath = 'assets/audio/piano/notes/catalog.json';
  static const _names = [
    ...['C', 'C#', 'D', 'D#', 'E', 'F'],
    ...['F#', 'G', 'G#', 'A', 'A#', 'B'],
  ];

  final AssetBundle _bundle;
  Future<Map<String, String>>? _catalog;
  final _cache = <int, Uint8List?>{};

  /// `C4`- or `F#4`-style name of a note.
  static String noteName(int midi) => '${_names[midi % 12]}${midi ~/ 12 - 1}';

  Future<Map<String, String>> _load() => _catalog ??= _read();

  Future<Map<String, String>> _read() async {
    try {
      final doc = jsonDecode(await _bundle.loadString(catalogPath));
      if (doc is! Map || doc['kind'] != 'prerecorded_piano_notes') return {};
      final rights = doc['rightsReference'];
      if (rights is! String || rights.trim().isEmpty) return {};
      final notes = doc['notes'];
      if (notes is! Map) return {};
      return {
        for (final e in notes.entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String,
      };
    } catch (_) {
      return {};
    }
  }

  /// True when a cleared recording exists for [midi].
  Future<bool> isRecorded(int midi) async => await wav(midi) != null;

  /// The recorded WAV bytes, or null to use the synth.
  Future<Uint8List?> wav(int midi) async {
    if (_cache.containsKey(midi)) return _cache[midi];
    final path = (await _load())[noteName(midi)];
    Uint8List? bytes;
    if (path != null) {
      try {
        bytes = (await _bundle.load(path)).buffer.asUint8List();
      } catch (_) {
        bytes = null;
      }
    }
    return _cache[midi] = bytes;
  }
}
