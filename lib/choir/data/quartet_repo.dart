import 'dart:io';
import 'dart:typed_data';

import '../../infrastructure/storage/json_file_store.dart';
import '../domain/choir.dart';
import '../domain/quartet.dart';
import 'choir_store.dart';

/// Quartet sessions on this device, one per work. They sit in their own
/// folders under the choir's media, out of the choir document, the sync and
/// the choir package: nothing here is ever sent. "Delete my data" removes
/// the whole media folder, these with it.
class QuartetRepo {
  QuartetRepo(this._store);
  final ChoirStore _store;

  static final _folder = RegExp(r'^[a-f0-9]{16,64}$');

  Future<Directory> _root() async =>
      Directory('${(await _store.mediaRoot()).path}/choir_media/quartets');

  Future<Directory> folder(String id) async {
    if (!_folder.hasMatch(id)) throw ArgumentError('Bad quartet id');
    return Directory('${(await _root()).path}/$id');
  }

  Future<File> midiFile(QuartetSession s) async =>
      File('${(await folder(s.id)).path}/score.mid');

  Future<String> takePath(QuartetSession s, QuartetTake take) async =>
      '${(await folder(s.id)).path}/${take.file}';

  /// Every folder here, with null for one that cannot be read.
  Future<List<(Directory, QuartetSession?)>> _all() async {
    final root = await _root();
    if (!await root.exists()) return const [];
    final out = <(Directory, QuartetSession?)>[];
    for (final dir in await root.list(followLinks: false).toList()) {
      if (dir is! Directory) continue;
      QuartetSession? session;
      try {
        final doc = await JsonFileStore(() async => dir, 'session').read();
        if (doc != null) session = QuartetSession.fromJson(doc);
      } on FormatException {
        session = null;
      }
      out.add((dir, session));
    }
    return out;
  }

  Future<QuartetSession?> find(String choirId, String workId) async {
    for (final (_, s) in await _all()) {
      if (s?.choirId == choirId && s?.workId == workId) return s;
    }
    return null;
  }

  /// Starts a session, replacing an earlier one of the same work.
  Future<QuartetSession> create(QuartetSession session, Uint8List midi) async {
    await removeWork(session.choirId, session.workId);
    final dir = await folder(session.id);
    await dir.create(recursive: true);
    await (await midiFile(session)).writeAsBytes(midi, flush: true);
    await _write(session);
    return session;
  }

  Future<void> _write(QuartetSession s) async {
    final dir = await folder(s.id);
    await JsonFileStore(() async => dir, 'session').write(s.toJson());
  }

  /// Keeps the dry voice at [source] as [part]'s take. The earlier one is
  /// deleted only once the new one is written down.
  Future<QuartetSession> keep(
    QuartetSession session,
    ChoirPart part,
    String source,
    QuartetTake Function(String file) take,
  ) async {
    final file = '${part.name}-${_store.newHex().substring(0, 12)}.wav';
    final dir = await folder(session.id);
    final next = session.withTake(part, take(file));
    final destination = File('${dir.path}/$file');
    try {
      await File(source).copy(destination.path);
      await _write(next);
    } catch (_) {
      // No session references this copy yet. Do not leave a private voice
      // behind when the take cannot be saved. Preserve the previous take.
      if (await destination.exists()) await destination.delete();
      rethrow;
    }
    await _deleteFile(session, session.takes[part]);
    return next;
  }

  /// Stores a change that touches no recording (the alignment).
  Future<QuartetSession> update(QuartetSession next) async {
    await _write(next);
    return next;
  }

  Future<QuartetSession> removeTake(
    QuartetSession session,
    ChoirPart part,
  ) async {
    final next = session.withTake(part, null);
    await _write(next);
    await _deleteFile(session, session.takes[part]);
    return next;
  }

  Future<void> _deleteFile(QuartetSession s, QuartetTake? take) async {
    if (take == null) return;
    final file = File(await takePath(s, take));
    if (await file.exists()) await file.delete();
  }

  Future<void> remove(QuartetSession session) async {
    final dir = await folder(session.id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<void> removeWork(String choirId, String workId) =>
      _removeWhere((s) => s?.choirId == choirId && s?.workId == workId);

  Future<void> removeChoir(String choirId) =>
      _removeWhere((s) => s?.choirId == choirId);

  /// Deletes recordings no screen leads to any more: their choir or work is
  /// gone, or the session cannot be read. Voices must not stay behind.
  Future<void> sweep() async {
    if (!_store.loaded || _store.loadError != null) return;
    await _removeWhere(
      (s) =>
          s == null ||
          !_store.works.any((w) => w.id == s.workId && w.choirId == s.choirId),
    );
  }

  Future<void> _removeWhere(bool Function(QuartetSession? s) test) async {
    for (final (dir, s) in await _all()) {
      if (test(s) && await dir.exists()) await dir.delete(recursive: true);
    }
  }
}
