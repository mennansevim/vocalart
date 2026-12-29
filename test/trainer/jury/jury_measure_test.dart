import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/domain/models/measurement_provenance.dart';
import 'package:resonia/trainer/exam/jury/jury_marks.dart';
import 'package:resonia/trainer/exam/jury/jury_measure.dart';
import 'package:resonia/trainer/exam/jury/jury_steps.dart';

import 'jury_voice.dart';

/// The app measures as the approved prototype does: the same drawn sounds
/// give the same numbers. Written by
/// `design-exports/juri-sinavi-2026-12-25/olcum-beklenen.js`.
void main() {
  final file =
      jsonDecode(
            File('test/trainer/jury/olcum_beklenen.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
  double num_(Object? v, [double or = 0]) => (v as num?)?.toDouble() ?? or;

  const statuses = {
    'olculdu': JuryMarkStatus.measured,
    'duyulmadi': JuryMarkStatus.unheard,
    'gurultu': JuryMarkStatus.noisy,
    'bozuk': JuryMarkStatus.distorted,
    'belirsiz': JuryMarkStatus.unclear,
    'kisa': JuryMarkStatus.tooShort,
    'uzun': JuryMarkStatus.tooLong,
  };
  const hits = {
    'dogru': JuryHit.right,
    'oktav': JuryHit.octave,
    'yanlis': JuryHit.wrong,
    'eksik': JuryHit.missed,
    'fazla': JuryHit.extra,
  };

  for (final e in (file['ornek'] as List).cast<Map<String, dynamic>>()) {
    test('measured as in the prototype: ${e['ad']}', () async {
      final asked = e['g'] as Map<String, dynamic>;
      final want = e['y'] as Map<String, dynamic>;
      final goal = [for (final v in asked['hedef'] as List? ?? []) num_(v)];
      final kind = asked['tur'] as String;
      final got = await readJuryAnswer(
        JuryTask(
          switch (kind) {
            'nota' => JuryTurn.singNote,
            'dizi' => JuryTurn.singMelody,
            'ritim' => JuryTurn.clap,
            _ => JuryTurn.singPiece,
          },
          notes: [
            if (kind == 'nota' || kind == 'dizi')
              for (final v in goal) v.round(),
          ],
          onsetsMs: [
            if (kind == 'ritim')
              for (final v in goal) v.round(),
          ],
        ),
        JuryHeard(
          drawSound(e['ses'] as Map<String, dynamic>),
          ((e['ses'] as Map)['s'] as Map)['hz'] as int,
          MeasurementSource.synthetic,
        ),
      );
      Matcher near(Object? v, double by) =>
          v == null ? isNull : closeTo(num_(v), by);
      final status = statuses[want['durum']]!;
      if (status != JuryMarkStatus.measured) {
        expect((got as JuryMark).status, status);
        return;
      }
      expect(got.roomDb, near(want['oda'], .1));
      expect(got.startedAt, near(want['basladi'], .011));
      if (got is PieceReading) {
        expect(got.seconds, near(want['sure'], .03));
        expect(got.longestPhrase, near(want['uzunCumle'], .03));
        expect(got.pauses, hasLength((want['esler'] as List).length));
        expect(got.longestPause, near(want['uzunEs'], .03));
        final opening = want['bas'] as List;
        expect(got.opening, [for (final k in opening) near(k, .02)]);
        expect((got.low, got.high), (want['kalin'], want['ince']));
        expect(got.heldNotes, want['uzunSay']);
        expect(got.wobbleCents, near(want['dalga'], .6));
        expect(got.driftCents, near(want['kayma'], 2));
        final swing = want['vibrato'] as Map?;
        expect(got.vibrato?.hz, near(swing?['hz'], .11));
        expect(got.vibrato?.cents, near(swing?['sent'], .6));
        expect(got.dynamicsDb, near(want['nuans'], .2));
        expect(got.tuningCents, near(want['akort'], 2));
        return;
      }
      got as JuryMark;
      expect(got.status, JuryMarkStatus.measured);
      expect(
        (got.right, got.expected, got.wrong, got.octave, got.missed, got.extra),
        (
          want['dogru'],
          want['istenen'],
          want['yanlis'],
          want['oktav'],
          want['eksik'],
          want['fazla'],
        ),
      );
      final claps = kind == 'ritim';
      final steps = (want['adimlar'] as List).cast<Map<String, dynamic>>();
      // The app puts missed beats and extra claps in the order of time.
      for (final s in steps) {
        final same = got.tallies.singleWhere(
          (t) => (t.hit, t.asked, t.given) == (hits[s['t']], s['i'], s['j']),
        );
        expect(same.off, near(s['sent'] ?? s['ms'] ?? 0, claps ? 3 : 1.5));
      }
      expect(got.tallies, hasLength(steps.length));
      expect(got.given, [
        for (final v in want['soylenen'] as List) near(v, claps ? 3 : .015),
      ]);
      if (claps) {
        expect(got.unrelated, want['alakasiz']);
        // With a clap too few or too many the prototype gave no speed.
        if (got.given.length == got.expected) {
          expect(got.tempo, near(want['oran'], .005));
        }
        final long = want['boy'] as Map?;
        expect(got.lengths?.asked, near(long?['olmali'], .01));
        expect(got.lengths?.given, near(long?['oldu'], .01));
        return;
      }
      final shift = want['ton'] as Map?;
      expect(got.shift, near(shift?['ses'], .02));
      if (kind == 'dizi') {
        expect((got.turnsRight, got.turns), (want['yon'], want['yonSay']));
        expect(got.stride, near(want['arayla'], .021));
      }
      final held = (want['tutus'] ?? want['son']) as Map<String, dynamic>?;
      expect(got.held == null, held == null);
      if (held == null) return;
      final entry = held['giris'] as Map;
      expect(got.held!.entryCents, near(entry['sent'], 6));
      expect(got.held!.entrySeconds, near(entry['sn'], .021));
      expect(got.held!.driftCents, near(held['kayma'], 2));
      expect(got.held!.wobbleCents, near(held['dalga'], .8));
      expect(got.held!.fadeDb, near(held['guc'], .3));
      final swing = held['vibrato'] as Map?;
      expect(got.held!.vibrato?.hz, near(swing?['hz'], .11));
      expect(got.held!.vibrato?.cents, near(swing?['sent'], .8));
    });
  }

  test('where the second start of a piece lies', () {
    for (final e in (file['bas'] as List).cast<Map<String, dynamic>>()) {
      List<double> keys(String k) => [for (final v in e[k] as List) num_(v)];
      final got = startShift(keys('a'), keys('b'));
      expect(
        got,
        e['fark'] == null ? isNull : closeTo(num_(e['fark']), .02),
        reason: '${e['ad']}',
      );
    }
  });

  group('whether anything was heard', () {
    const rate = 48000;
    test('a voice and claps are, a room and a knock are not', () {
      expect(soundHeard(drawVoice(const [Sung(57, 1)]), rate), isTrue);
      expect(soundHeard(drawClaps(const [0, .7, 1.4]), rate), isTrue);
      expect(soundHeard(drawClaps(const [.4], loud: 0), rate), isFalse);
      expect(soundHeard(drawClaps(const [.4]), rate), isFalse);
    });
    test('too short to know', () {
      expect(soundHeard(Int16List(4), rate), isNull);
      expect(soundHeard(Int16List(0), rate), isNull);
    });
    test('a phone that gives nothing at all is silent, not unknown', () {
      expect(soundHeard(Int16List(rate), rate), isFalse);
    });
  });
}
