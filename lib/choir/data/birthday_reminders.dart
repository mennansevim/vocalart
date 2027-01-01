import 'dart:async';

import '../domain/birthday_plan.dart';
import 'choir_store.dart';

/// The phone's own notifications, behind a seam so the rules stay testable.
abstract interface class BirthdayNotifier {
  /// Asks the person; only after they tapped to turn reminders on.
  Future<bool> askPermission();

  /// Replaces every birthday reminder with [notes]; empty clears them.
  Future<void> plan(List<BirthdayNote> notes);
}

/// Keeps the phone's birthday reminders in step with the conductor's notes:
/// planned again at start, when the app comes back and after any change.
class BirthdayReminders {
  BirthdayReminders(this._store, this._notifier);
  final ChoirStore _store;
  final BirthdayNotifier _notifier;

  String? _planned;
  Future<void> _last = Future.value();
  var _started = false;

  void start() {
    if (_started) return;
    _started = true;
    _store.addListener(refresh);
    refresh();
  }

  /// Turns reminders for [choirId] on (or off with no [leads]). False when
  /// the phone does not allow notifications; then nothing is changed.
  Future<bool> choose(String choirId, Set<int> leads) async {
    if (leads.isNotEmpty && !await _notifier.askPermission()) return false;
    await _store.roster.setLeads(choirId, leads);
    refresh();
    await _last;
    return true;
  }

  /// Cheap when nothing changed: the phone is told only about a new plan.
  void refresh() {
    if (!_store.loaded || _store.loadError != null) return;
    final mine = [
      for (final c in _store.choirs)
        if (_store.isConductor(c)) c.id,
    ];
    final unread = [
      for (final id in mine)
        if (!_store.roster.ready(id) && !_store.roster.broken(id)) id,
    ];
    if (unread.isNotEmpty) {
      // Each read tells the store, which comes back here.
      for (final id in unread) {
        unawaited(_store.roster.load(id));
      }
      return;
    }
    // Nobody here conducts and nothing was planned: leave the phone alone.
    if (mine.isEmpty && _planned == null) return;
    final notes = planBirthdays(_store.roster.birthdayBooks(), _store.now);
    final key = notes.join('\n');
    if (key == _planned) return;
    _planned = key;
    _last = _last.then((_) => _notifier.plan(notes)).catchError((Object _) {
      // Tried again at the next change or start.
      if (_planned == key) _planned = null;
    });
  }

  void dispose() => _store.removeListener(refresh);
}
