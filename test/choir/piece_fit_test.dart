// KORO-KIMLIK-01: a piece against the choir, and the computed choir.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/domain/choir.dart';
import 'package:resonia/choir/domain/choir_identity.dart';
import 'package:resonia/choir/domain/singer_profile.dart';
import 'package:resonia/choir/midi/choir_voice.dart';
import 'package:resonia/choir/midi/midi_section.dart';
import 'package:resonia/choir/midi/piece_fit.dart';
import 'package:resonia/choir/midi/smf_reader.dart';

import 'support/midi_file.dart';

const s = ChoirPart.soprano, a = ChoirPart.alto;
const t = ChoirPart.tenor, b = ChoirPart.bass;

MidiFile read(Map<String, List<(int?, int)>> tracks) =>
    readSmf(Uint8List.fromList(midiOf(tracks)));

RosterSinger who(String id, ChoirPart part, [int? low, int? high]) =>
    RosterSinger(
      id: id,
      name: id,
      part: part,
      profile: low == null
          ? null
          : SingerProfile(
              id: id,
              heard: HeardRange(NoteSpan(low, high!), DateTime.utc(2026)),
            ),
    );

List<HardSign> signs(PieceFit fit, ChoirPart part, int bar) => [
  for (final p in fit.parts)
    if (p.part == part)
      for (final spot in p.spots)
        if (spot.from <= bar && spot.to >= bar) ...spot.signs,
];

Set<HardReason> reasons(PieceFit fit, ChoirPart part, int bar) => {
  for (final x in signs(fit, part, bar)) x.reason,
};

void main() {
  test('says who reaches what, by name and number', () {
    final fit = fitPiece(
      file: read({
        'S': [(72, 1920), (81, 1920), (72, 1920)],
      }),
      trackParts: const {1: s},
      singers: [
        who('tam', s, 60, 84),
        who('kisa', s, 60, 79),
        who('bilinmiyor', s),
        who('alto', a, 55, 81),
        // Reaches the line, but a man is not asked to help the sopranos.
        who('tenor', ChoirPart.tenor, 48, 84),
      ],
    );
    final p = fit.parts.single;
    expect((p.low, p.high, p.people, p.known), (72, 81, 3, 2));
    expect((p.reachLow, p.reachHigh, p.reachAll), (2, 1, 1));
    expect(p.short.single.id, 'kisa');
    expect(p.helpers.single.id, 'alto');
    expect(fit.tightest!.share, 0.5);
    final miss = signs(
      fit,
      s,
      2,
    ).singleWhere((x) => x.reason == HardReason.outOfReach);
    expect((miss.amount, miss.key), (1, 81));
    expect(reasons(fit, s, 1), isNot(contains(HardReason.outOfReach)));
  });

  test('without ranges it uses the usual notes and gives no share', () {
    final fit = fitPiece(
      file: read({
        'S': [(72, 1920), (86, 1920)],
      }),
      trackParts: const {1: s},
      singers: [who('x', s)],
    );
    expect(fit.tightest, isNull);
    expect(fit.key, isNull);
    expect(
      signs(fit, s, 2).firstWhere((x) => x.reason == HardReason.outOfReach),
      const HardSign(HardReason.outOfReach, key: 86),
    );
  });

  test('a note close to the limits of half the part is an edge', () {
    final fit = fitPiece(
      file: read({
        'S': [(72, 1920), (78, 1920)],
      }),
      trackParts: const {1: s},
      singers: [who('x', s, 60, 79), who('y', s, 60, 84)],
    );
    expect(reasons(fit, s, 2), contains(HardReason.edge));
    expect(reasons(fit, s, 1), isNot(contains(HardReason.edge)));
  });

  test('finds leaps, tritones, long phrases, fast bars and rubs', () {
    final fit = fitPiece(
      file: read({
        // Bar 1: a ninth up. Bar 2: a tritone. Bar 3: sixteenths.
        'S': [
          (62, 960), (76, 960), //
          (72, 960), (66, 960),
          for (var i = 0; i < 16; i++) (67 + i % 2, 120),
          (null, 1920),
          for (var i = 0; i < 7; i++) (72, 1920),
        ],
        // Bar 2 rubs against the soprano's 72.
        'A': [(60, 1920), (71, 1920), (60, 1920)],
      }),
      trackParts: const {1: s, 2: a},
      singers: const [],
    );
    expect(
      signs(fit, s, 1).singleWhere((x) => x.reason == HardReason.leap).amount,
      14,
    );
    expect(reasons(fit, s, 2), contains(HardReason.tritone));
    expect(
      signs(fit, s, 2).singleWhere((x) => x.reason == HardReason.rub).other,
      a,
    );
    expect(reasons(fit, s, 3), contains(HardReason.fast));
    expect(
      signs(
        fit,
        s,
        5,
      ).singleWhere((x) => x.reason == HardReason.longPhrase).amount,
      14,
    );
  });

  test('an entry nobody prepares is hard, a prepared one is not', () {
    final fit = fitPiece(
      file: read({
        'S': [(60, 1920), (64, 1920), (64, 1920)],
        'A': [(null, 1920), (61, 1920)],
        'T': [(null, 1920), (48, 1920)],
      }),
      trackParts: const {1: s, 2: a, 3: t},
      singers: const [],
    );
    expect(reasons(fit, a, 2), contains(HardReason.blindEntry));
    expect(reasons(fit, t, 2), isNot(contains(HardReason.blindEntry)));
    // Nobody can prepare the first note of a piece.
    expect(reasons(fit, s, 1), isNot(contains(HardReason.blindEntry)));
  });

  test('advises the nearest key that helps most, or the written one', () {
    final high = read({
      'S': [(79, 1920), (81, 1920)],
    });
    final fit = fitPiece(
      file: high,
      trackParts: const {1: s},
      singers: [who('x', s, 60, 79), who('y', s, 60, 84)],
    );
    expect(
      (fit.key!.shift, fit.key!.unableNow, fit.key!.unableThen),
      (-2, 1, 0),
    );
    final moved = fitPiece(
      file: high,
      trackParts: const {1: s},
      singers: [who('x', s, 60, 79)],
      shift: -2,
    );
    expect((moved.parts.single.high, moved.parts.single.reachAll), (79, 1));
    final easy = fitPiece(
      file: high,
      trackParts: const {1: s},
      singers: [who('y', s, 60, 84)],
    );
    expect(easy.key!.shift, 0);
  });

  test('asks about a tenor written an octave up, then counts it lower', () {
    final file = read({
      'T': [(72, 1920), (76, 1920), (79, 1920)],
    });
    final asked = fitPiece(
      file: file,
      trackParts: const {1: t},
      singers: [who('x', t, 48, 69)],
    );
    expect(asked.octaveQuestions, [t]);
    final told = fitPiece(
      file: file,
      trackParts: const {1: t},
      singers: [who('x', t, 48, 69)],
      octaves: const {t},
    );
    expect(told.octaveQuestions, isEmpty);
    expect((told.parts.single.low, told.parts.single.reachAll), (60, 1));
  });

  group('the computed choir', () {
    final file = read({
      'S': [(72, 1920), (84, 1920), (72, 1920)],
    });
    Int16List sing(List<ChoirVoice> voices) => renderChoir(
      file: file,
      section: MidiSection.of(file),
      trackParts: const {1: s},
      voices: voices,
    ).samples;

    double loud(Int16List x, double from, double to) {
      var sum = 0.0;
      final a = (from * choirVoiceRateHz).round();
      final b = (to * choirVoiceRateHz).round();
      for (var i = a; i < b; i++) {
        sum += x[i] * x[i];
      }
      return math.sqrt(sum / (b - a));
    }

    test('is the same every time and falls silent out of reach', () {
      final able = sing([ChoirVoice(s, span: NoteSpan(60, 84))]);
      expect(sing([ChoirVoice(s, span: NoteSpan(60, 84))]), able);
      final short = sing([ChoirVoice(s, span: NoteSpan(60, 79))]);
      expect(loud(able, 3, 3.8), greaterThan(1500));
      // Only the room's last echo is left in the second bar.
      expect(loud(short, 3, 3.8), lessThan(60));
      expect(loud(short, 0.5, 1.5), greaterThan(1500));
    });

    test('thins out when some of the part do not reach', () {
      final samples = sing([
        ChoirVoice(s, span: NoteSpan(60, 84)),
        for (var i = 0; i < 5; i++) ChoirVoice(s, span: NoteSpan(60, 79)),
      ]);
      expect(loud(samples, 3, 3.8), lessThan(0.7 * loud(samples, 1, 1.8)));
      expect(loud(samples, 3, 3.8), greaterThan(300));
    });

    test('is in tune', () {
      final x = sing([const ChoirVoice(s)]);
      // Energy at C5 against a semitone either side, away from the start.
      double at(double hz) {
        var re = 0.0, im = 0.0;
        for (var i = 11025; i < 33075; i++) {
          final w = 2 * math.pi * hz * i / choirVoiceRateHz;
          re += x[i] * math.cos(w);
          im += x[i] * math.sin(w);
        }
        return math.sqrt(re * re + im * im);
      }

      final c5 = [
        for (var d = -3; d <= 3; d++) at(523.25 + d),
      ].reduce(math.max);
      expect(c5, greaterThan(4 * at(554.37)));
      expect(c5, greaterThan(4 * at(493.88)));
    });

    test('splits a divided part between its desks', () {
      final divided = readSmf(
        Uint8List.fromList(
          midiOf({
            'S1': [(76, 1920)],
            'S2': [(64, 1920)],
          }),
        ),
      );
      Int16List of(List<ChoirVoice> v) => renderChoir(
        file: divided,
        section: MidiSection.of(divided),
        trackParts: const {1: s, 2: s},
        voices: v,
      ).samples;
      // The second voice alone never needs the upper note.
      final second = of([
        ChoirVoice(s, span: NoteSpan(60, 70), desk: PartDesk.second),
      ]);
      final first = of([
        ChoirVoice(s, span: NoteSpan(60, 70), desk: PartDesk.first),
      ]);
      expect(loud(second, 0.5, 1.5), greaterThan(1500));
      expect(loud(first, 0.5, 1.5), 0);
    });

    test('a whole piece is ready in seconds', () {
      final long = readSmf(
        Uint8List.fromList(breathingSatb(pairs: 45)),
      ); // three minutes
      final watch = Stopwatch()..start();
      final x = renderChoir(
        file: long,
        section: MidiSection.of(long),
        trackParts: const {1: s, 2: a, 3: t, 4: b},
        voices: [
          for (final p in ChoirPart.values)
            for (var i = 0; i < 8; i++) ChoirVoice(p),
        ],
      );
      expect(x.duration.inSeconds, greaterThan(170));
      expect(watch.elapsed, lessThan(const Duration(seconds: 30)));
      printOnFailure('${watch.elapsed}');
    });
  });
}
