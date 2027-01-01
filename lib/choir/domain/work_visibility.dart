import 'assignment.dart';
import 'resource.dart';
import 'work.dart';

/// Marks the files of [work], just saved, as its visibility asks. The server
/// does the same (20270101140000_hidden_works.sql).
///
/// An open work opens its files. A hidden one hides them, except a file an
/// open work lists or an assignment uses. A file that left a hidden work is
/// not touched: it stays hidden.
void markFilesOf(
  Work work, {
  required Iterable<Work> works,
  required Iterable<Assignment> assignments,
  required List<ReferenceAsset> references,
  required List<ChoirResource> resources,
}) {
  final open = works.where((w) => w.choirId == work.choirId && !w.hidden);
  for (final (i, r) in references.indexed) {
    if (r.choirId != work.choirId || !work.midiIds.contains(r.id)) continue;
    final shown =
        open.any((w) => w.midiIds.contains(r.id)) ||
        assignments.any((a) => a.referenceIds.contains(r.id));
    references[i] = r.withHidden(work.hidden && (r.hidden || !shown));
  }
  for (final (i, r) in resources.indexed) {
    if (r.choirId != work.choirId || !work.resourceIds.contains(r.id)) continue;
    final shown = open.any((w) => w.resourceIds.contains(r.id));
    resources[i] = r.copyWith(hidden: work.hidden && (r.hidden || !shown));
  }
}

/// Opens what [assignment] names: its works with their files, and its MIDI.
void openFor(
  Assignment assignment, {
  required List<Work> works,
  required Iterable<Assignment> assignments,
  required List<ReferenceAsset> references,
  required List<ChoirResource> resources,
}) {
  final named = {for (final p in assignment.pieces) p.workId};
  for (final (i, w) in works.indexed) {
    if (!w.hidden || !named.contains(w.id)) continue;
    markFilesOf(
      works[i] = w.revised(hidden: false),
      works: works,
      assignments: assignments,
      references: references,
      resources: resources,
    );
  }
  for (final (i, r) in references.indexed) {
    if (r.hidden && assignment.referenceIds.contains(r.id)) {
      references[i] = r.withHidden(false);
    }
  }
}
