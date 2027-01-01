import 'dart:io';
import 'dart:typed_data';

import '../domain/member_card.dart';
import '../domain/singer_profile.dart';
import '../online/choir_backend.dart';
import 'choir_store.dart';

/// Singers' own birthdays and pictures (KORO-KIMLIK-01). The cards come with
/// the sync; this keeps their pictures beside the choir's media and sends
/// mine. Apart from [RosterRepo]: that is what the conductor wrote.
class CardRepo {
  CardRepo(this._store);
  final ChoirStore _store;

  /// Whether the server keeps cards ([memberCardServerEnabled]).
  bool on = memberCardServerEnabled;

  /// Pictures that are on this phone: id → file.
  final _files = <String, String>{};
  final _running = <String, Future<void>>{};
  final _again = <String>{};

  /// I sing in this choir, and it can take a card from me.
  bool canShare(String choirId) =>
      on && _store.isOnline(choirId) && canHaveCard(_store.meIn(choirId));

  Map<String, MemberCard> of(String choirId) => {
    for (final c in _store.memberCards)
      if (c.choirId == choirId) c.memberId: c,
  };

  MemberCard? mine(String choirId) => of(choirId)[_store.meId(choirId)];

  /// The file of [card]'s picture; null without one or until it is fetched.
  String? photoPath(MemberCard? card) => _files[card?.photoId];

  /// Replaces my card. Without [photo] the old picture stays if [keepPhoto];
  /// with nothing left the card is gone.
  Future<void> save(
    String choirId, {
    Birthday? birthday,
    Uint8List? photo,
    bool keepPhoto = false,
  }) async {
    if (!canShare(choirId)) {
      throw const ChoirBackendException(BackendProblem.notAllowed);
    }
    await _store.remote!.saveCard(
      choirId,
      birthday: birthday,
      photo: photo,
      keepPhoto: keepPhoto,
    );
    await _store.syncOnline(choirId);
    await fetch(choirId);
  }

  Future<void> remove(String choirId) async {
    await _store.remote!.deleteCard(choirId);
    await _store.syncOnline(choirId);
    await fetch(choirId);
  }

  Future<Directory> _dir(String choirId) async => Directory(
    '${(await _store.mediaRoot()).path}/choir_media/cards/'
    '${choirId.toLowerCase()}',
  );

  /// Brings the pictures on this phone in line with the cards: missing ones
  /// are read, those no card has any more are deleted. Quiet: a picture that
  /// does not come now is asked for at the next sync, and the initials stand
  /// in for it.
  Future<void> fetch(String choirId) {
    if (!on || !_store.isOnline(choirId)) return Future.value();
    if (_running[choirId] case final run?) {
      // The cards may have changed since it looked at them.
      _again.add(choirId);
      return run;
    }
    return _running[choirId] = _fetch(choirId).whenComplete(() {
      // Not returned: the removed future is this one.
      _running.remove(choirId);
    });
  }

  Future<void> _fetch(String choirId) async {
    do {
      _again.remove(choirId);
      await _once(choirId);
    } while (_again.contains(choirId) && _store.isOnline(choirId));
  }

  Future<void> _once(String choirId) async {
    var changed = false;
    try {
      final dir = await _dir(choirId);
      final wanted = {for (final c in of(choirId).values) ?c.photoId};
      if (await dir.exists()) {
        await for (final f in dir.list(followLinks: false)) {
          final id = f.uri.pathSegments.last.split('.').first;
          if (wanted.contains(id) && f.path.endsWith('.png')) {
            changed |= _files[id] != f.path;
            _files[id] = f.path;
          } else {
            await f.delete();
            changed |= _files.remove(id) != null;
          }
        }
      }
      for (final id in wanted) {
        if (_files.containsKey(id)) continue;
        final png = await _store.remote?.cardPhoto(choirId, id);
        // Left, signed out or taken back while it was on its way.
        if (!_store.isOnline(choirId)) return;
        if (png == null || !of(choirId).values.any((c) => c.photoId == id)) {
          continue;
        }
        await dir.create(recursive: true);
        final part = File('${dir.path}/$id.part');
        await part.writeAsBytes(png, flush: true);
        final file = await part.rename('${dir.path}/$id.png');
        _files[id] = file.path;
        changed = true;
      }
    } on ChoirBackendException {
      // Asked for again at the next sync.
    } on FileSystemException {
      // The same; the card itself is not lost.
    } finally {
      if (changed) _store.touch();
    }
  }

  /// The choir is gone from this phone, and the server has its own copy.
  Future<void> removeChoir(String choirId) async {
    final dir = await _dir(choirId);
    _files.removeWhere((_, path) => path.startsWith('${dir.path}/'));
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  void forgetAll() => _files.clear();
}
