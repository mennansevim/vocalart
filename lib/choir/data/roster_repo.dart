import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../../infrastructure/storage/json_file_store.dart';
import '../domain/birthday_plan.dart';
import '../domain/choir.dart';
import '../domain/choir_identity.dart';
import '../domain/choir_json.dart';
import '../domain/singer_profile.dart';
import 'choir_store.dart';

/// The conductor's notes on their singers, one document per choir
/// (KORO-KIMLIK-01). Like [QuartetRepo] they sit beside the choir's media,
/// out of the choir document, the sync and the choir package: what the
/// conductor writes about people is never sent anywhere. "Delete my data" removes
/// the whole media folder, these with it.
class RosterRepo {
  RosterRepo(this._store);
  final ChoirStore _store;

  final _books = <String, _Book>{};
  final _loading = <String, Future<void>>{};
  final _broken = <String>{};

  /// Where each loaded choir's pictures are.
  final _photoDirs = <String, String>{};
  Future<void> _last = Future.value();

  Future<Directory> _root() async =>
      Directory('${(await _store.mediaRoot()).path}/choir_media/roster');

  /// The pictures of [choirId]'s singers, one file each.
  Future<Directory> _photos(String choirId) async =>
      Directory('${(await _root()).path}/photos/${choirId.toLowerCase()}');

  JsonFileStore _file(String choirId) =>
      JsonFileStore(_root, choirId.toLowerCase());

  /// Only the choir's conductor has notes, and only their own.
  bool _mine(String choirId) {
    final choir = _store.choir(choirId);
    return choir != null && _store.isConductor(choir);
  }

  bool ready(String choirId) => _books.containsKey(choirId);

  /// The stored notes could not be read. They are left as they are and
  /// nothing is written over them.
  bool broken(String choirId) => _broken.contains(choirId);

  /// Reads [choirId]'s notes once; quiet for a singer.
  Future<void> load(String choirId) {
    if (!_mine(choirId) || ready(choirId) || broken(choirId)) {
      return Future.value();
    }
    return _loading[choirId] ??= _read(choirId).whenComplete(() {
      // Not returned: the removed future is this one.
      _loading.remove(choirId);
    });
  }

  Future<void> _read(String choirId) async {
    try {
      final doc = await _file(choirId).read();
      final book = doc == null ? null : _Book.fromJson(doc);
      _photoDirs[choirId] = (await _photos(choirId)).path;
      if (!_mine(choirId)) return;
      // Another account's notes on a shared phone are not this one's.
      _books[choirId] = book != null && book.owner == _store.meId(choirId)
          ? book
          : _Book(_store.meId(choirId));
    } on FormatException {
      _broken.add(choirId);
    } on FileSystemException {
      _broken.add(choirId);
    }
    _store.touch();
  }

  Map<String, SingerProfile> profiles(String choirId) =>
      _mine(choirId) ? _books[choirId]?.profiles ?? const {} : const {};

  SingerProfile? profile(String choirId, String id) => profiles(choirId)[id];

  /// The file of [id]'s picture, their own before the conductor's; null
  /// without one. It may be missing on the disk, and a screen then shows the
  /// initials.
  String? photoPath(String choirId, String id) {
    if (!_mine(choirId)) return null;
    final own = _store.cards.photoPath(_store.cards.of(choirId)[id]);
    if (own != null) return own;
    final name = profile(choirId, id)?.photo;
    final dir = _photoDirs[choirId];
    return name == null || dir == null ? null : '$dir/$name';
  }

  /// Days before a birthday to remind the conductor; empty is off.
  Set<int> leads(String choirId) =>
      _mine(choirId) ? _books[choirId]?.leads ?? const {} : const {};

  /// Every singer with what is known of them; empty for anyone but the
  /// conductor.
  List<RosterSinger> singers(String choirId) => !_mine(choirId)
      ? const []
      : rosterOf(
          singers: _store.singersOf(choirId),
          ranges: _store.ranges.where((r) => r.choirId == choirId),
          profiles: profiles(choirId),
          cards: _store.cards.of(choirId),
        );

  /// Notes on people who are no longer in the choir.
  List<SingerProfile> left(String choirId) {
    final here = {for (final s in _store.singersOf(choirId)) s.userId};
    return [
      for (final p in profiles(choirId).values)
        if (!p.offApp && !here.contains(p.id)) p,
    ];
  }

  Future<void> put(String choirId, SingerProfile profile) =>
      putAll(choirId, [profile]);

  /// Replaces these singers' notes in one write; an empty one is removed.
  Future<void> putAll(String choirId, Iterable<SingerProfile> changed) =>
      _change(choirId, (b) {
        final next = {...b.profiles};
        for (final p in changed) {
          next.remove(p.id);
          if (!p.isEmpty) next[p.id] = p;
        }
        return b.revised(profiles: next);
      });

  /// Keeps [png] as [id]'s picture in place of the one before; null takes it
  /// away. Each has its own name, so a screen never shows the old one.
  Future<void> setPhoto(String choirId, String id, Uint8List? png) =>
      _change(choirId, (b) async {
        String? name;
        if (png != null) {
          name = '${_store.newHex()}.png';
          final dir = await _photos(choirId);
          await dir.create(recursive: true);
          await File('${dir.path}/$name').writeAsBytes(png, flush: true);
        }
        final next = (b.profiles[id] ?? SingerProfile(id: id)).withPhoto(name);
        final all = {...b.profiles}..remove(id);
        if (!next.isEmpty) all[id] = next;
        return b.revised(profiles: all);
      });

  /// Deletes the pictures no singer of [book] has any more. The notes are
  /// already safe: a picture that cannot be deleted now goes next time.
  Future<void> _sweep(String choirId, _Book book) async {
    try {
      final dir = await _photos(choirId);
      if (!await dir.exists()) return;
      final used = {for (final p in book.profiles.values) ?p.photo};
      await for (final f in dir.list(followLinks: false)) {
        if (!used.contains(f.uri.pathSegments.last)) await f.delete();
      }
    } on FileSystemException {
      return;
    }
  }

  Future<void> remove(String choirId, Iterable<String> ids) =>
      _change(choirId, (b) {
        final gone = ids.toSet();
        return b.revised(
          profiles: {
            for (final e in b.profiles.entries)
              if (!gone.contains(e.key)) e.key: e.value,
          },
        );
      });

  /// [offAppId] has joined as [memberId]: their notes move over. A picture
  /// the member already has stays.
  Future<void> join(String choirId, String offAppId, String memberId) =>
      _change(choirId, (b) {
        final from = b.profiles[offAppId];
        if (from == null || !from.offApp) return b;
        final moved = from
            .joinedAs(memberId)
            .withPhoto(b.profiles[memberId]?.photo ?? from.photo);
        final next = {...b.profiles}..remove(offAppId);
        if (!moved.isEmpty) next[memberId] = moved;
        return b.revised(profiles: next);
      });

  Future<void> setLeads(String choirId, Set<int> leads) =>
      _change(choirId, (b) => b.revised(leads: leads));

  /// The parts of a MIDI file the conductor said sound an octave lower than
  /// written; null when they have not been asked.
  Set<ChoirPart>? octaves(String choirId, String midiId) =>
      _mine(choirId) ? _books[choirId]?.octaves[midiId] : null;

  /// Null takes the answer back: the question is asked again.
  Future<void> setOctaves(
    String choirId,
    String midiId,
    Set<ChoirPart>? parts,
  ) => _change(choirId, (b) {
    final next = {...b.octaves}..remove(midiId);
    if (parts != null) next[midiId] = Set.unmodifiable(parts);
    return b.revised(octaves: next);
  });

  Future<void> _change(String choirId, FutureOr<_Book> Function(_Book) change) {
    final done = _last.then((_) async {
      await load(choirId);
      final book = _books[choirId];
      if (book == null || !_mine(choirId)) {
        throw StateError('Only the conductor keeps notes');
      }
      final next = await change(book);
      await (await _root()).create(recursive: true);
      await _file(choirId).write(next.toJson());
      _books[choirId] = next;
      _store.touch();
      await _sweep(choirId, next);
    });
    _last = done.then((_) {}, onError: (Object _) {});
    return done;
  }

  /// What the reminders are planned from: my choirs with reminders on.
  List<BirthdayBook> birthdayBooks() => [
    for (final c in _store.choirs)
      if (leads(c.id) case final on when on.isNotEmpty)
        (
          choir: c.name,
          leads: on,
          people: [
            for (final s in singers(c.id))
              if (s.birthday case final b?) (s.name, b),
          ],
        ),
  ];

  /// Signed out: nothing stays in memory, the files wait for the account.
  void forget(String choirId) {
    _books.remove(choirId);
    _broken.remove(choirId);
  }

  void forgetAll() {
    _books.clear();
    _broken.clear();
  }

  Future<void> removeChoir(String choirId) async {
    forget(choirId);
    final root = await _root();
    if (!await root.exists()) return;
    await _file(choirId).delete();
    await _dropPhotos(choirId);
  }

  Future<void> _dropPhotos(String choirId) async {
    final dir = await _photos(choirId);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// Deletes [owner]'s notes except for the choirs in [keep]: a choir that
  /// was deleted while signed out, or the whole account.
  Future<void> keepOnly(String owner, Set<String> keep) async {
    final root = await _root();
    if (!await root.exists()) return;
    final kept = {for (final id in keep) id.toLowerCase()};
    for (final file in await root.list(followLinks: false).toList()) {
      final name = file.uri.pathSegments.last;
      if (file is! File || !name.endsWith('.json') || name.contains('.un')) {
        continue;
      }
      final id = name.substring(0, name.length - 5);
      if (kept.contains(id)) continue;
      try {
        final doc = await JsonFileStore(_root, id).read();
        if (doc?['owner'] != owner) continue;
      } on FormatException {
        continue;
      }
      _books.removeWhere((k, _) => k.toLowerCase() == id);
      await JsonFileStore(_root, id).delete();
      await _dropPhotos(id);
    }
  }
}

class _Book {
  _Book(
    this.owner, {
    Map<String, SingerProfile> profiles = const {},
    Set<int> leads = const {},
    Map<String, Set<ChoirPart>> octaves = const {},
  }) : profiles = Map.unmodifiable(profiles),
       leads = Set.unmodifiable(leads),
       octaves = Map.unmodifiable(octaves);

  static const schema = 1;

  final String owner;
  final Map<String, SingerProfile> profiles;
  final Set<int> leads;
  final Map<String, Set<ChoirPart>> octaves;

  _Book revised({
    Map<String, SingerProfile>? profiles,
    Set<int>? leads,
    Map<String, Set<ChoirPart>>? octaves,
  }) => _Book(
    owner,
    profiles: profiles ?? this.profiles,
    leads: leads ?? this.leads,
    octaves: octaves ?? this.octaves,
  );

  Map<String, Object?> toJson() => {
    'schema': schema,
    'owner': owner,
    'profiles': [for (final p in profiles.values) p.toJson()],
    'leads': leads.toList()..sort(),
    'octaves': {
      for (final e in octaves.entries) e.key: [for (final p in e.value) p.name],
    },
  };

  factory _Book.fromJson(Map<String, Object?> json) {
    if (json['schema'] != schema) {
      throw const FormatException('Unknown roster schema');
    }
    final profiles = [
      for (final p in req<List<Object?>>(json, 'profiles'))
        SingerProfile.fromJson(
          p is Map<String, Object?>
              ? p
              : throw const FormatException('choir: profile'),
        ),
    ];
    final octaves = opt<Map<String, Object?>>(json, 'octaves') ?? const {};
    return _Book(
      reqId(json, 'owner'),
      profiles: {for (final p in profiles) p.id: p},
      leads: {
        for (final l in req<List<Object?>>(json, 'leads'))
          if (l is int && birthdayLeads.contains(l)) l,
      },
      octaves: {
        for (final e in octaves.entries)
          e.key: {
            for (final p in e.value is List ? e.value! as List : const [])
              ?ChoirPart.values.asNameMap()[p],
          },
      },
    );
  }
}
