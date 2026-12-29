import 'dart:math' as math;

import '../../../domain/lang.dart';
import '../../../domain/models/measurement_provenance.dart';
import '../../domain/music.dart' show NoteNotation, PitchClass;
import '../../domain/trainers.dart' show SoundSpec;
import '../../ui/round_streak.dart' show ratioPercent, roundRatio;
import 'jury_marks.dart';
import 'jury_measure.dart';
import 'jury_steps.dart';

/// The jury's notes at the end, written by rules from what was measured
/// (approved prototype: `design-exports/juri-sinavi-2026-12-25/yorum.js`).
///
/// Behind every sentence stands a number of [readJuryAnswer]; what was not
/// measured gets no sentence. Nothing is said about character, talent,
/// timbre, diction or interpretation.

/// Only choose which sentence is said, never what counts as right. Drafts
/// awaiting an educator.
abstract final class _Bound {
  static const tuning = 12.0, tuningOfPiece = 30, steadyTuning = 20;
  static const scoop = 60, scoopSeconds = .1;
  static const drift = 20, steady = 10.0, wobble = 22.0, fade = 8.0;
  static const tempo = .15, melodyTempo = .25, beatMs = 60.0;
  static const longPause = 2.5, lateStart = 2.5;
  static const flatDynamics = 7.0, richDynamics = 14.0;
  static const top = 15.0;
}

/// What the jury has to say about one part.
class JuryNote {
  const JuryNote(
    this.section, {
    this.percent,
    this.summary = '',
    this.remarks = const [],
    this.practice,
    this.caution,
    this.marks = const [],
    this.titles = const [],
    this.piece,
  });
  final JurySection section;

  /// 0–1; null for the piece and for what was not measured.
  final double? percent;

  /// What was counted, in a few words.
  final String summary;
  final List<String> remarks;

  /// One thing to work on.
  final String? practice;
  final String? caution;

  /// What the drawings show: every measured answer of the part, with its
  /// title where one needs telling apart.
  final List<JuryMark> marks;
  final List<String> titles;
  final PieceReading? piece;

  bool get measured => marks.isNotEmpty || piece != null;
}

class JuryNotes {
  const JuryNotes({
    required this.overall,
    required this.opening,
    required this.cards,
    required this.conduct,
  });

  /// 0–1, or null, by the rule of [JuryResult.overall].
  final double? overall;

  /// The first words, over all parts.
  final List<String> opening;

  /// Only the parts that were asked.
  final Map<JurySection, JuryNote> cards;

  /// What the learner did in the exam itself: how soon they began, how often
  /// they asked. Empty when nothing is known.
  final List<String> conduct;
}

/// [replays]: how often the jury asked again after claps that had nothing to
/// do with the rhythm, by the step's place. [unheard]: how often it asked
/// again because it heard nothing. [pieceCut]: whether the jury ended the
/// piece; null when there was none. [octave]: how many octaves the piano
/// moved to where the learner sang.
JuryNotes juryNotes(
  JuryResult result, {
  required NoteNotation notation,
  int repeats = 0,
  int unheard = 0,
  bool? pieceCut,
  Map<int, int> replays = const {},
  int octave = 0,
}) => _Writer(
  notation,
  result,
  repeats,
  unheard,
  pieceCut,
  replays,
  octave,
).write();

double _mean(Iterable<double> v) => v.reduce((a, b) => a + b) / v.length;
double _middle(Iterable<double> v) {
  final s = v.toList()..sort();
  return s[(s.length - 1) >> 1];
}

/// What the result calls the question at [i] of the [count] in [section].
String juryQuestion(JurySection section, int i, int count) => switch (section) {
  JurySection.melody => tr('${i + 1}. ezgi', 'Melody ${i + 1}'),
  JurySection.rhythm =>
    i > 0 && i == count - 1
        ? tr('Aksak ritim', 'Uneven rhythm')
        : count < 3
        ? tr('Düz ritim', 'Even rhythm')
        : i == 0
        ? tr('Kısa düz ritim', 'Short even rhythm')
        : tr('Uzun düz ritim', 'Long even rhythm'),
  JurySection.range => tr('${_nth(i)} alıştırma', '${_nth(i)} exercise'),
  _ => tr('${i + 1}. ses', 'Note ${i + 1}'),
};

String _tenths(double v) =>
    tr(v.toStringAsFixed(1).replaceAll('.', ','), v.toStringAsFixed(1));
String _percent(double ratio) =>
    tr('%${ratioPercent(ratio)}', '${ratioPercent(ratio)}%');

const _numbersTr = [
  'sıfır',
  'bir',
  'iki',
  'üç',
  'dört',
  'beş',
  'altı',
  'yedi',
  'sekiz',
  'dokuz',
];
const _numbersEn = [
  'none',
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
];
String _number(int n) =>
    n < _numbersTr.length ? tr(_numbersTr[n], _numbersEn[n]) : '$n';

/// First letter in capitals, Turkish i included.
String _capital(String s) => s.isEmpty
    ? s
    : (!Lang.en && s[0] == 'i' ? 'İ' : s[0].toUpperCase()) + s.substring(1);
String _nth(int i) => switch (i) {
  0 => tr('Birinci', 'First'),
  1 => tr('İkinci', 'Second'),
  2 => tr('Üçüncü', 'Third'),
  _ => tr('${i + 1}.', 'No. ${i + 1}'),
};
int _cents(num c) => c.abs().round();

/// One remark about how notes were held, and the exercise that belongs.
class _Trait {
  const _Trait(this.words, this.practice, {this.good = false});
  final String words;
  final String? practice;
  final bool good;
}

abstract final class _Practice {
  static String get find => tr(
    'Piyanoda tek bir ses çal, önce mırıldanarak bul, sonra “na” ile söyle.',
    'Play one note on the piano, find it by humming, then sing it on “na”.',
  );
  static String get octave => tr(
    'Aynı notayı piyanoda iki oktavda çal ve hangisinin senin söylediğin yer olduğunu ayırt et. Sorular ses aralığına göre seçilir; uymuyorsa ses aralığını yeniden ölç.',
    'Play the same note in two octaves on the piano and tell which one you sang. The questions follow your vocal range; if they do not fit, measure your range again.',
  );
  static String get flat => tr(
    'Uzun bir sesi tutarken nefesini sonuna kadar canlı tut; notanın hafifçe üstünü düşün.',
    'Keep your breath alive to the end of a long note, and think slightly above it.',
  );
  static String get sharp => tr(
    'Aynı sesleri daha hafif söyle; iten ses tizleşir.',
    'Sing the same notes more softly; a pushed voice goes sharp.',
  );
  static String byEar(double cents) => cents < 0 ? flat : sharp;
  static String get scoop => tr(
    'Sesi söylemeden önce içinden duy, sonra doğrudan üstüne gir.',
    'Hear the note inside before you sing it, then land straight on it.',
  );
  static String get sinking => tr(
    'Sesi dört vuruş tut ve son vuruşta gevşeme; nefesin sese sonuna kadar eşlik etsin.',
    'Hold the note for four beats without letting go on the last one; let the breath carry it to the end.',
  );
  static String get rising => tr(
    'Uzun sesi yarı güçte tut; ses uzadıkça itme.',
    'Hold the long note at half strength; do not push as it goes on.',
  );
  static String get wobble => tr(
    'Rahat bir seste düz ve kısık bir “na”yı altı vuruş tut; önce düzgünlük, sonra güç.',
    'Hold a plain, quiet “na” for six beats on a comfortable note; evenness first, strength later.',
  );
  static String get fade => tr(
    'Uzun sesi hafif başlat, sonuna doğru azaltmadan tut.',
    'Begin the long note softly and hold it without fading.',
  );
  static String get key => tr(
    'Başlamadan ilk sesi içinden duy. Piyanodan yalnız ilk notayı al, gerisini oradan söyle.',
    'Hear the first note inside before you begin. Take only that note from the piano and sing the rest from there.',
  );
  static String get uneven => tr(
    '“Bir-ki, bir-ki-üç” diye sayarken alkışla; üçlü grubu acele etmeden doldur.',
    'Clap while you count “one-two, one-two-three”; fill the group of three without hurry.',
  );
  static String get beat => tr(
    'Ayağınla düzenli vuruş tut, alkışı onun üstüne koy.',
    'Keep a steady beat with your foot and put the claps on it.',
  );
  static String get short => tr(
    'Kısa vuruşları “ti-ti”, uzunları “taa” diye söyleyerek alkışla.',
    'Say “ti-ti” for the short beats and “taa” for the long ones as you clap.',
  );
}

class _Writer {
  _Writer(
    this.notation,
    this.result,
    this.repeats,
    this.unheard,
    this.pieceCut,
    this.replays,
    this.octave,
  );
  final NoteNotation notation;
  final JuryResult result;
  final int repeats, unheard, octave;
  final bool? pieceCut;
  final Map<int, int> replays;

  String _name(double key) => PitchClass.name(key.round() % 12, notation);
  String _full(num key) => PitchClass.midiName(key.round(), notation);
  String _side(num cents) => cents < 0 ? tr('pes', 'flat') : tr('tiz', 'sharp');

  /// The places in the exam that belong to [section], and what was read of
  /// each; null where nothing came from the microphone.
  List<(int, JuryMark?)> _asked(JurySection section) => [
    for (final (i, s) in result.steps.indexed)
      if (s.section == section && s.sound != null)
        (
          i,
          switch (result.readings[i]) {
            final JuryMark m when m.source == MeasurementSource.microphone => m,
            _ => null,
          },
        ),
  ];

  static bool _ok(JuryMark? m) => m?.status == JuryMarkStatus.measured;

  JuryNotes write() {
    final cards = {
      JurySection.singleTone: _singles(),
      JurySection.melody: _melody(),
      JurySection.rhythm: _rhythm(),
      JurySection.piece: _piece(),
      JurySection.range: _range(),
    };
    return JuryNotes(
      overall: result.overall,
      opening: _opening(cards),
      cards: cards,
      conduct: _conduct(),
    );
  }

  // ---- Shared sentences ----

  static String _whyNot(JuryMarkStatus? s) => switch (s) {
    // Off, refused, or open without giving anything.
    null => tr(
      'Mikrofondan ses alınmadı, bu bölüm değerlendirilmedi.',
      'Nothing came from the microphone; this part was not assessed.',
    ),
    JuryMarkStatus.noisy => tr(
      'Oda çok gürültülüydü; sesin güvenle ölçülemedi.',
      'The room was too noisy to measure your voice safely.',
    ),
    JuryMarkStatus.distorted => tr(
      'Ses mikrofonda bozuldu, ölçülemedi. Biraz uzaktan söyle.',
      'The sound broke up in the microphone. Sing from a little further away.',
    ),
    JuryMarkStatus.unclear => tr(
      'Ses geldi ama perdesi seçilemedi.',
      'There was sound, but no clear pitch in it.',
    ),
    JuryMarkStatus.tooShort => tr(
      'Eserden beş saniyeden az duyuldu; değerlendirmeye yetmedi.',
      'Less than five seconds of the piece were heard; too little to assess.',
    ),
    JuryMarkStatus.tooLong => tr(
      'Cevap ölçülemeyecek kadar uzundu.',
      'The answer was too long to measure.',
    ),
    JuryMarkStatus.failed => tr(
      'Ölçüm tamamlanamadı.',
      'The measurement could not be finished.',
    ),
    JuryMarkStatus.unheard || JuryMarkStatus.measured => tr(
      'Sesin duyulmadı, bu bölüm değerlendirilmedi.',
      'You were not heard; this part was not assessed.',
    ),
  };

  /// The most telling reason comes first; "not heard" only when it is all.
  JuryNote _nothing(JurySection section, Iterable<JuryMark?> marks) {
    const telling = [
      null,
      JuryMarkStatus.noisy,
      JuryMarkStatus.distorted,
      JuryMarkStatus.unclear,
      JuryMarkStatus.tooShort,
      JuryMarkStatus.tooLong,
      JuryMarkStatus.failed,
    ];
    final got = {for (final m in marks) m?.status};
    return JuryNote(
      section,
      remarks: [
        _whyNot(
          got.isEmpty
              ? null
              : telling.firstWhere(
                  got.contains,
                  orElse: () => JuryMarkStatus.unheard,
                ),
        ),
      ],
    );
  }

  static double? _ratio(List<JuryMark> marks) => roundRatio(
    right: marks.fold(0, (s, m) => s + m.right),
    expected: marks.fold(0, (s, m) => s + m.expected),
    extra: marks.fold(0, (s, m) => s + m.extra),
  );

  /// The percentage only comes from what was measured: say so first.
  static List<String> _partly(int asked, int measured) => [
    if (measured < asked)
      tr(
        '$asked sorudan $measured tanesi ölçülebildi.',
        '$measured of $asked questions could be measured.',
      ),
  ];

  static String _allOf(int right, int all, String whatTr, String whatEn) {
    final n = _capital(_number(all));
    if (right == all) {
      return tr('$n $whatTr hepsi yerindeydi.', 'All $all $whatEn were right.');
    }
    if (right == 0) {
      return tr(
        '$n $whatTr hiçbiri yerine oturmadı.',
        'None of the $all $whatEn was in its place.',
      );
    }
    return tr(
      '$n $whatTr ${_number(right)} tanesi yerindeydi.',
      '${_capital(_number(right))} of the $all $whatEn were right.',
    );
  }

  static String _extraTr(int n) => n == 0 ? '' : ', $n fazla';
  static String _extraEn(int n) => n == 0 ? '' : ', $n extra';

  /// Whether the right notes lean to one side, or sit in the middle.
  (String, double?)? _tuning(List<double> cents) {
    if (cents.length < 2) return null;
    final mean = _mean(cents), size = _mean([for (final c in cents) c.abs()]);
    final leaning = cents.where((c) => c.sign == mean.sign).length;
    if (mean.abs() >= _Bound.tuning && leaning >= cents.length * .75) {
      return (
        tr(
          'Doğru seslerin de hafifçe ${_side(mean)}: ortalama ${_cents(mean)} sent.',
          'Your right notes also lean ${_side(mean)}: ${_cents(mean)} cents on average.',
        ),
        mean,
      );
    }
    if (size > _Bound.tuning) return null;
    return (
      tr(
        'Akordun temiz; doğru seslerde ortalama sapma ${size.round()} sent.',
        'Your tuning is clean: the right notes are ${size.round()} cents off on average.',
      ),
      null,
    );
  }

  static String _swing(({double hz, double cents}) v) => tr(
    'saniyede ${_tenths(v.hz)} salınım, ±${v.cents.round()} sent',
    '${_tenths(v.hz)} swings a second, ±${v.cents.round()} cents',
  );

  /// How notes were begun and held.
  List<_Trait> _traits(List<HeldNote> all) {
    if (all.isEmpty) return const [];
    final scooped = all
        .where(
          (h) =>
              h.entrySeconds >= _Bound.scoopSeconds &&
              h.entryCents <= -_Bound.scoop,
        )
        .length;
    final out = [
      if (scooped > 0 && scooped >= all.length / 2)
        _Trait(
          tr(
            'Sese alttan girip sonra yerine oturuyorsun.',
            'You slide up into the note before it settles.',
          ),
          _Practice.scoop,
        ),
    ];
    final long = [
      for (final h in all)
        if (h.wobbleCents != null) h,
    ];
    if (long.isEmpty) return out;
    final drift = _middle([for (final h in long) h.driftCents!.toDouble()]);
    final wobble = _middle([for (final h in long) h.wobbleCents!]);
    final fade = _middle([for (final h in long) h.fadeDb!]);
    final swings = [for (final h in long) ?h.vibrato];
    if (drift.abs() >= _Bound.drift) {
      out.add(
        drift < 0
            ? _Trait(
                tr(
                  'Uzun tutunca ses pesleşiyor: yaklaşık ${_cents(drift)} sent.',
                  'A long note sinks: about ${_cents(drift)} cents.',
                ),
                _Practice.sinking,
              )
            : _Trait(
                tr(
                  'Uzun tutunca ses tizleşiyor: yaklaşık ${_cents(drift)} sent.',
                  'A long note rises: about ${_cents(drift)} cents.',
                ),
                _Practice.rising,
              ),
      );
    }
    if (wobble >= _Bound.wobble) {
      out.add(
        _Trait(
          tr(
            'Tutarken perde dalgalanıyor (${wobble.round()} sent).',
            'The pitch wavers while you hold it (${wobble.round()} cents).',
          ),
          _Practice.wobble,
        ),
      );
    }
    if (fade <= -_Bound.fade) {
      out.add(
        _Trait(
          tr(
            'Sesin sonuna doğru gücün belirgin düşüyor.',
            'Your voice clearly fades towards the end of the note.',
          ),
          _Practice.fade,
        ),
      );
    }
    if (swings.isNotEmpty && swings.length >= long.length / 2) {
      final v = (
        hz: _middle([for (final s in swings) s.hz]),
        cents: _middle([for (final s in swings) s.cents]),
      );
      out.add(
        _Trait(
          tr(
            'Vibraton düzenli: ${_swing(v)}.',
            'Your vibrato is regular: ${_swing(v)}.',
          ),
          null,
          good: true,
        ),
      );
    } else if (wobble <= _Bound.steady && drift.abs() < _Bound.drift) {
      out.add(
        _Trait(
          tr('Uzun sesi düzgün tutuyorsun.', 'You hold a long note evenly.'),
          null,
          good: true,
        ),
      );
    }
    return out;
  }

  /// One slip, named. [place]: "Third note".
  String _slip(JuryTally t, JuryMark m, String place) {
    final asked = _name(m.asked[t.asked!]);
    if (t.hit == JuryHit.missed) {
      return tr(
        '$place ($asked) ayrı bir ses olarak duyulmadı: ya atladın ya da yanındaki seste kaldın.',
        '$place ($asked) was not heard as a note of its own: you skipped it or stayed on the one beside it.',
      );
    }
    if (t.hit == JuryHit.octave) {
      return t.off < 0
          ? tr(
              '$place ($asked) aşağıdaki oktavdan geldi; adı doğru, yeri değil.',
              '$place ($asked) came from the octave below: the right name in the wrong place.',
            )
          : tr(
              '$place ($asked) yukarıdaki oktavdan geldi; adı doğru, yeri değil.',
              '$place ($asked) came from the octave above: the right name in the wrong place.',
            );
    }
    if (t.off.abs() <= 100) {
      return tr(
        '$place ($asked) ${_cents(t.off)} sent ${_side(t.off)} kaldı.',
        '$place ($asked) was ${_cents(t.off)} cents ${_side(t.off)}.',
      );
    }
    final sung = _name(m.given[t.given!]);
    // Two octaves and a bit can carry the same name.
    return sung == asked
        ? tr(
            '$place $asked olacaktı, çok uzağından söyledin.',
            '$place should have been $asked; you were far from it.',
          )
        : tr(
            '$place $asked olacaktı, $sung söyledin.',
            '$place should have been $asked; you sang $sung.',
          );
  }

  static bool _isOctave(double shift) => (shift.abs() - 12).abs() < .5;
  static String _semitones(double shift) {
    final n = math.max(1, shift.abs().round());
    return n < 2
        ? tr('yarım ses', 'a semitone')
        : tr('$n yarım ses', '$n semitones');
  }

  /// The shape was right, the place was not.
  static String _shifted(double shift, String whatTr, String whatEn) =>
      _isOctave(shift)
      ? tr(
          '$whatTr biçimi doğru, ama bir oktav ${shift < 0 ? 'aşağıdan' : 'yukarıdan'} söyledin.',
          'The shape of $whatEn was right, but an octave ${shift < 0 ? 'lower' : 'higher'}.',
        )
      : tr(
          '$whatTr biçimini tuttun, ama bütününü yaklaşık ${_semitones(shift)} ${shift < 0 ? 'pesten' : 'tizden'} söyledin.',
          'You kept the shape of $whatEn, but sang all of it about ${_semitones(shift)} ${shift < 0 ? 'lower' : 'higher'}.',
        );
  static String _shiftPractice(double shift) =>
      _isOctave(shift) ? _Practice.octave : _Practice.key;

  // ---- The parts ----

  JuryNote _singles() {
    final all = [for (final (_, m) in _asked(JurySection.singleTone)) m];
    final ok = [
      for (final m in all)
        if (_ok(m)) m!,
    ];
    if (ok.isEmpty) return _nothing(JurySection.singleTone, all);
    final right = ok.where((m) => m.right > 0).length;
    final slips = [
      for (final (i, m) in all.indexed)
        if (_ok(m) && m!.right == 0) (i, m),
    ];
    double off(JuryMark m) => m.tallies.firstOrNull?.off ?? 0;
    final octaves = slips.where((s) => s.$2.octave > 0).toList();
    final onlyOctaves = octaves.length == ok.length && ok.length > 1;
    final tuning = _tuning([
      for (final m in ok)
        if (m.right > 0) off(m),
    ]);
    final traits = _traits([for (final m in ok) ?m.held]);
    final bad = traits.where((t) => !t.good).firstOrNull;
    final good = traits.where((t) => t.good).firstOrNull;
    final wrong = slips.where((s) => s.$2.wrong > 0);
    final far = wrong.where((s) => off(s.$2).abs() > 100).firstOrNull;
    final near = wrong.firstOrNull;
    final String what;
    if (onlyOctaves) {
      final (whereTr, whereEn) = octaves.every((s) => off(s.$2) < 0)
          ? ('aşağıdaki', 'the octave below')
          : octaves.every((s) => off(s.$2) > 0)
          ? ('yukarıdaki', 'the octave above')
          : ('başka bir', 'another octave');
      what = tr(
        'Sesleri $whereTr oktavdan söyledin. Notaların adını bulmuşsun, ama yeri piyanonunki değil.',
        'You sang the notes in $whereEn. You found their names, but not the place the piano had.',
      );
    } else if (ok.length == 1) {
      what = right == 1
          ? tr('Ölçülen ses yerindeydi.', 'The measured note was right.')
          : tr(
              'Ölçülen ses yerine oturmadı.',
              'The measured note was not in its place.',
            );
    } else {
      what = _allOf(right, ok.length, 'sesin', 'notes');
    }
    return JuryNote(
      JurySection.singleTone,
      percent: _ratio(ok),
      summary: tr(
        '$right/${ok.length} ses',
        '$right of ${ok.length} ${ok.length == 1 ? 'note' : 'notes'}',
      ),
      marks: ok,
      remarks: [
        ..._partly(all.length, ok.length),
        what,
        if (!onlyOctaves)
          for (final (i, m) in slips.take(2))
            if (m.tallies.isNotEmpty)
              _slip(m.tallies.first, m, '${_nth(i)} ${tr('ses', 'note')}'),
        ...[?tuning?.$1, ?bad?.words, ?good?.words].take(2),
      ],
      practice: far != null
          ? _Practice.find
          : octaves.isNotEmpty
          ? _Practice.octave
          : near != null
          ? _Practice.byEar(off(near.$2))
          : tuning?.$2 != null
          ? _Practice.byEar(tuning!.$2!)
          : bad?.practice ??
                tr(
                  'Bir adım ötesi: aynı işi geniş atlamalı seslerle dene.',
                  'One step further: try the same with wide leaps.',
                ),
    );
  }

  JuryNote _melody() {
    final asked = _asked(JurySection.melody);
    final all = [for (final (_, m) in asked) m];
    final ok = [
      for (final m in all)
        if (_ok(m)) m!,
    ];
    if (ok.isEmpty) return _nothing(JurySection.melody, all);
    final several = all.length > 1;
    String titleOf(int i) => juryQuestion(JurySection.melody, i, asked.length);
    final tuning = _tuning([
      for (final m in ok)
        for (final t in m.tallies)
          if (t.hit == JuryHit.right) t.off,
    ]);
    final right = ok.fold(0, (s, m) => s + m.right);
    final expected = ok.fold(0, (s, m) => s + m.expected);
    final extra = ok.fold(0, (s, m) => s + m.extra);
    final remarks = _partly(all.length, ok.length).toList();
    final said = <String>{};
    String? practice;
    for (final (i, (at, m)) in asked.indexed) {
      if (!_ok(m)) continue;
      final (:slips, :manner) = _melodyWords(m!, result.steps[at].sound!);
      practice ??= _melodyPractice(m);
      if (several) {
        // What holds for all of them is said once.
        final words = [...slips.take(3), ...manner.where(said.add)];
        remarks.add('${titleOf(i)}: ${words.join(' ')}');
      } else {
        remarks.addAll(
          [...slips, if (right >= 3) ?tuning?.$1, ...manner].take(5),
        );
      }
    }
    if (several && right >= 3) {
      if (tuning case (final words, _)) remarks.add(words);
    }
    return JuryNote(
      JurySection.melody,
      percent: _ratio(ok),
      summary: tr(
        '$right/$expected nota${_extraTr(extra)}',
        '$right of $expected notes${_extraEn(extra)}',
      ),
      marks: ok,
      titles: [
        if (several)
          for (final (i, m) in all.indexed)
            if (_ok(m)) titleOf(i),
      ],
      remarks: remarks,
      practice:
          practice ??
          (tuning?.$2 != null
              ? _Practice.byEar(tuning!.$2!)
              : tr(
                  'Bir adım ötesi: aynı ezgiyi başka bir sesten başlat.',
                  'One step further: begin the same melody on another note.',
                )),
    );
  }

  /// What became of one melody's notes, and how it was sung as a whole.
  ({List<String> slips, List<String> manner}) _melodyWords(
    JuryMark m,
    SoundSpec sound,
  ) {
    final wrong = [
      for (final t in m.tallies)
        if (t.hit != JuryHit.right && t.hit != JuryHit.extra) t,
    ];
    final events = sound.events;
    final piano = events.length < 2
        ? null
        : _middle([
            for (var i = 1; i < events.length; i++)
              events[i].startSeconds - events[i - 1].startSeconds,
          ]);
    final speed = m.stride != null && piano != null && m.right + m.octave >= 3
        ? m.stride! / piano
        : null;
    final shift = m.shift;
    return (
      slips: [
        shift != null
            ? _shifted(shift, 'Ezginin', 'the melody')
            : _allOf(m.right, m.expected, 'notanın', 'notes'),
        if (shift == null)
          for (final t in wrong.take(2))
            _slip(t, m, tr('${t.asked! + 1}. nota', 'Note ${t.asked! + 1}')),
        if (m.extra > 0 && shift == null)
          tr(
            'Araya fazladan ${m.extra == 1 ? 'bir' : m.extra} nota girdi.',
            m.extra == 1
                ? 'One extra note slipped in.'
                : '${m.extra} extra notes slipped in.',
          ),
        if (m.right < m.expected &&
            shift == null &&
            m.turns >= 3 &&
            m.turnsRight == m.turns)
          tr(
            'İniş ve çıkış yönünü hep doğru izledin.',
            'You always went the right way, up or down.',
          ),
      ],
      manner: [
        if (speed != null && (speed - 1).abs() > _Bound.melodyTempo)
          tr(
            'Piyanodan daha ${speed > 1 ? 'yavaş' : 'hızlı'} söyledin; bu yüzdeyi etkilemez.',
            'You sang ${speed > 1 ? 'slower' : 'faster'} than the piano; it does not change the percentage.',
          ),
      ],
    );
  }

  /// What to work on after one melody; null when all of it was right.
  String? _melodyPractice(JuryMark m) {
    final first = [
      for (final t in m.tallies)
        if (t.hit != JuryHit.right && t.hit != JuryHit.extra) t,
    ].firstOrNull;
    return m.shift != null
        ? _shiftPractice(m.shift!)
        : first != null
        ? first.asked == 0
              ? _Practice.key
              : tr(
                  '${_name(m.asked[first.asked! - 1])}–${_name(m.asked[first.asked!])} geçişini tek başına, yavaşça söyle; iki notayı önce içinden duy.',
                  'Sing ${_name(m.asked[first.asked! - 1])}–${_name(m.asked[first.asked!])} by itself, slowly; hear both notes inside first.',
                )
        : m.extra > 0
        ? tr(
            'Ezgiyi önce içinden bir kez söyle, notaları say, sonra seslendir.',
            'Sing the melody inside once, count its notes, then sing it aloud.',
          )
        : null;
  }

  JuryNote _rhythm() {
    final asked = _asked(JurySection.rhythm);
    final all = [for (final (_, m) in asked) m];
    final ok = [
      for (final m in all)
        if (_ok(m)) m!,
    ];
    if (ok.isEmpty) return _nothing(JurySection.rhythm, all);
    bool isUneven(int i) => i > 0 && i == asked.length - 1;
    String titleOf(int i) => juryQuestion(JurySection.rhythm, i, asked.length);
    String? practice;
    final remarks = _partly(all.length, ok.length).toList();
    for (final (i, (at, m)) in asked.indexed) {
      if (!_ok(m)) continue;
      final uneven = isUneven(i), count = _number(m!.expected);
      final words = [
        tr(
          '${titleOf(i)}: ${m.right == m.expected
                  ? '$count vuruşun hepsi yerinde'
                  : m.right == 0
                  ? '$count vuruştan hiçbiri yerinde değil'
                  : '$count vuruştan ${_number(m.right)} tanesi yerinde'}'
              '${m.extra > 0 ? ', ${m.extra} fazla vuruş var' : ''}.',
          '${titleOf(i)}: ${m.right == m.expected
                  ? 'all ${m.expected} beats in place'
                  : m.right == 0
                  ? 'none of the ${m.expected} beats in place'
                  : '${m.right} of ${m.expected} beats in place'}'
              '${m.extra > 0 ? ', ${m.extra} extra' : ''}.',
        ),
      ];
      final late = [
        for (final t in m.tallies)
          if (t.hit == JuryHit.right && t.off.abs() >= _Bound.beatMs) t,
      ]..sort((a, b) => b.off.abs().compareTo(a.off.abs()));
      final missed = [
        for (final t in m.tallies)
          if (t.hit == JuryHit.missed) t.asked! + 1,
      ];
      final l = m.lengths;
      String ratio(({double asked, double given}) l) => tr(
        '(oran ${_tenths(l.given)}, olması gereken ${_tenths(l.asked)})',
        '(ratio ${_tenths(l.given)}, it should be ${_tenths(l.asked)})',
      );
      if (l != null && l.given < l.asked * .87) {
        words.add(
          uneven
              ? tr(
                  'Uzun ve kısa vuruşları birbirine yaklaştırdın ${ratio(l)}; aksaklık kayboluyor.',
                  'You brought the long and short beats close together ${ratio(l)}; the unevenness gets lost.',
                )
              : tr(
                  'Kısa vuruşları yeterince kısa almadın ${ratio(l)}.',
                  'The short beats were not short enough ${ratio(l)}.',
                ),
        );
        practice = uneven ? _Practice.uneven : practice ?? _Practice.short;
      } else if (l != null && l.given > l.asked * 1.15) {
        words.add(
          tr(
            'Uzun vuruşları fazla uzattın ${ratio(l)}.',
            'You held the long beats too long ${ratio(l)}.',
          ),
        );
        practice ??= uneven ? _Practice.uneven : _Practice.short;
      } else if (missed.isNotEmpty) {
        final some = missed.take(2);
        words.add(
          tr(
            '${some.map((n) => '$n.').join(' ve ')} vuruş ${missed.length > 2 ? 'başta olmak üzere bazıları ' : ''}yerinde duyulmadı.',
            missed.length > 2
                ? 'Some beats were not heard in place, first of all ${some.join(' and ')}.'
                : missed.length == 2
                ? 'Beats ${some.join(' and ')} were not heard in place.'
                : 'Beat ${some.single} was not heard in place.',
          ),
        );
        practice ??= _Practice.beat;
      } else if (late.firstOrNull case final t?) {
        final ms = (t.off.abs() / 10).round() * 10;
        words.add(
          tr(
            '${t.asked! + 1}. vuruş yaklaşık $ms ms ${t.off < 0 ? 'erken' : 'geç'}.',
            'Beat ${t.asked! + 1} came about $ms ms ${t.off < 0 ? 'early' : 'late'}.',
          ),
        );
        practice ??= _Practice.beat;
      } else if (m.full && l != null && uneven) {
        words.add(
          tr(
            'İkili ve üçlü grupları net ayırdın.',
            'You kept the groups of two and three clearly apart.',
          ),
        );
      }
      if (m.tempo case final tempo? when (tempo - 1).abs() > _Bound.tempo) {
        final by = ((tempo - 1).abs() * 100).round();
        words.add(
          tempo >= 1.5
              ? tr(
                  'Piyanodan yaklaşık ${_tenths(tempo)} kat yavaş alkışladın; bu yüzdeyi etkilemez.',
                  'You clapped about ${_tenths(tempo)} times slower than the piano; it does not change the percentage.',
                )
              : tr(
                  'Hızın piyanodan yaklaşık %$by ${tempo > 1 ? 'yavaş' : 'hızlı'}; bu yüzdeyi etkilemez.',
                  'Your tempo was about $by% ${tempo > 1 ? 'slower' : 'faster'} than the piano; it does not change the percentage.',
                ),
        );
      }
      if (m.extra > 0) practice ??= _Practice.beat;
      if (replays[at] case final times? when times > 0) {
        words.add(
          tr(
            'Jüri bu ritmi $times kez yeniden çaldı; son alkışın değerlendirildi.',
            'The jury played this rhythm $times more ${times == 1 ? 'time' : 'times'}; your last claps were assessed.',
          ),
        );
      }
      remarks.add(words.join(' '));
    }
    final right = ok.fold(0, (s, m) => s + m.right);
    final expected = ok.fold(0, (s, m) => s + m.expected);
    final extra = ok.fold(0, (s, m) => s + m.extra);
    return JuryNote(
      JurySection.rhythm,
      percent: _ratio(ok),
      summary: tr(
        '$right/$expected vuruş${_extraTr(extra)}',
        '$right of $expected beats${_extraEn(extra)}',
      ),
      marks: ok,
      titles: [
        for (final (i, m) in all.indexed)
          if (_ok(m)) titleOf(i),
      ],
      remarks: remarks,
      practice:
          practice ??
          tr(
            'Bir adım ötesi: ayağınla vuruş tutarken aynı ritmi alkışla.',
            'One step further: clap the same rhythm while your foot keeps the beat.',
          ),
    );
  }

  /// How much lower the start was sung the second time.
  String? get _lowerWords {
    final asked = result.steps.indexWhere((s) => s.turn == JuryTurn.singLower);
    if (result.piece == null || result.readings[asked] == null) return null;
    final lower = result.lower;
    final by = lower == null
        ? null
        : startShift(result.piece!.opening, lower.opening);
    if (by == null) {
      return tr(
        'Eserinin ikinci başlangıcı ilkiyle karşılaştırılamadı.',
        'The second start of your piece could not be compared with the first.',
      );
    }
    if (by <= -.7) {
      return tr(
        'Eserinin başını yaklaşık ${_semitones(by)} pesten aldın; isteneni yaptın.',
        'You took the start of your piece about ${_semitones(by)} lower, as asked.',
      );
    }
    if (by >= .7) {
      return tr(
        'Eserinin başını daha pesten istedik, yaklaşık ${_semitones(by)} tizden söyledin.',
        'We asked for the start of your piece lower; you sang it about ${_semitones(by)} higher.',
      );
    }
    return tr(
      'Eserinin başını daha pesten istedik, aynı yerden söyledin.',
      'We asked for the start of your piece lower; you sang it at the same height.',
    );
  }

  JuryNote _piece() {
    final p = result.piece;
    if (p == null) {
      final problem = result.pieceProblem;
      return JuryNote(JurySection.piece, remarks: [_whyNot(problem)]);
    }
    final bad = <(String, String)>[], good = <String>[];
    if (p.longestPause >= _Bound.longPause) {
      bad.add((
        tr(
          'Bir yerde ${_tenths(p.longestPause)} saniye sustun. Eserde orada es yoksa akışı kesme.',
          'You were silent for ${_tenths(p.longestPause)} seconds at one point. If the piece has no rest there, keep it flowing.',
        ),
        tr(
          'Eseri baştan sona, yanlış yapsan da durmadan bir kez söyle.',
          'Sing the piece once from start to end without stopping, slips and all.',
        ),
      ));
    }
    final tuning = p.tuningCents, drift = p.driftCents, wobble = p.wobbleCents;
    if (tuning != null && tuning.abs() >= _Bound.tuningOfPiece) {
      bad.add((
        tr(
          'Eserin başıyla sonu arasında akordun yaklaşık ${_cents(tuning)} sent ${tuning < 0 ? 'pesleşti' : 'tizleşti'}.',
          'Between the start and the end of the piece your tuning went about ${_cents(tuning)} cents ${_side(tuning)}.',
        ),
        tr(
          'Eserin sonunda ilk sesi piyanodan yeniden al ve ne kadar kaydığını dinle.',
          'At the end of the piece take the first note from the piano again and hear how far you moved.',
        ),
      ));
    }
    if (drift != null && drift.abs() >= _Bound.drift) {
      bad.add((
        tr(
          'Uzun seslerin sonu ${drift < 0 ? 'pesleşiyor' : 'tizleşiyor'}: yaklaşık ${_cents(drift)} sent.',
          'Your long notes ${drift < 0 ? 'sink' : 'rise'} towards the end: about ${_cents(drift)} cents.',
        ),
        drift < 0 ? _Practice.sinking : _Practice.rising,
      ));
    }
    if (wobble != null && wobble >= _Bound.wobble) {
      bad.add((
        tr(
          'Uzun seslerde perde dalgalanıyor (${wobble.round()} sent).',
          'The pitch wavers in long notes (${wobble.round()} cents).',
        ),
        _Practice.wobble,
      ));
    }
    if (p.dynamicsDb < _Bound.flatDynamics) {
      bad.add((
        tr(
          'Gürlüğün neredeyse hep aynı (fark ${p.dynamicsDb.round()} dB).',
          'Your loudness hardly changes (${p.dynamicsDb.round()} dB apart).',
        ),
        tr(
          'Bir cümleyi hafif, sonrakini dolgun söyleyerek eseri konuştur.',
          'Let the piece speak: one phrase soft, the next one full.',
        ),
      ));
    }
    if (tuning != null && tuning.abs() < _Bound.steadyTuning) {
      good.add(
        tr(
          'Baştan sona akordunu korudun.',
          'You kept your tuning from start to end.',
        ),
      );
    }
    if (p.vibrato case final v?) {
      good.add(
        tr(
          'Uzun seslerde vibraton düzenli: ${_swing(v)}.',
          'Your vibrato is regular in long notes: ${_swing(v)}.',
        ),
      );
    } else if (wobble != null && wobble <= _Bound.steady) {
      good.add(
        tr('Uzun sesleri düzgün tutuyorsun.', 'You hold long notes evenly.'),
      );
    }
    if (p.dynamicsDb >= _Bound.richDynamics) {
      good.add(
        tr(
          'Hafif ile güçlü arasında belirgin fark var (${p.dynamicsDb.round()} dB).',
          'There is a clear difference between soft and loud (${p.dynamicsDb.round()} dB).',
        ),
      );
    }
    final n = p.pauses.length;
    return JuryNote(
      JurySection.piece,
      summary: tr(
        '${p.seconds.round()} saniye',
        '${p.seconds.round()} seconds',
      ),
      piece: p,
      remarks: [
        n == 0
            ? tr(
                'Duraksız en uzun söyleyişin ${_tenths(p.longestPhrase)} saniye, arada durak yok.',
                'Your longest stretch was ${_tenths(p.longestPhrase)} seconds, without a pause.',
              )
            : tr(
                'Duraksız en uzun söyleyişin ${_tenths(p.longestPhrase)} saniye; $n durak var, en uzunu ${_tenths(p.longestPause)} saniye.',
                'Your longest stretch without a pause was ${_tenths(p.longestPhrase)} seconds; there ${n == 1 ? 'was one pause of' : 'were $n pauses, the longest'} ${_tenths(p.longestPause)} seconds.',
              ),
        if ((p.low, p.high) case (final low?, final high?))
          tr(
            'Söylediğin aralık yaklaşık ${_full(low)}–${_full(high)}.',
            'You sang from about ${_full(low)} to ${_full(high)}.',
          ),
        ...good.take(2),
        for (final (words, _) in bad.take(2)) words,
        ?_lowerWords,
      ],
      practice:
          bad.firstOrNull?.$2 ??
          tr(
            'Bir adım ötesi: eseri aynı gün iki farklı tondan söyle.',
            'One step further: sing the piece in two keys on the same day.',
          ),
      caution: tr(
        'Eserinin notaları bilinmediği için yanlış nota ya da oktav söylenmez, yüzde verilmez.',
        'The notes of your piece are not known, so no wrong note or octave is named and there is no percentage.',
      ),
    );
  }

  JuryNote _range() {
    final all = [for (final (_, m) in _asked(JurySection.range)) m];
    final ok = [
      for (final m in all)
        if (_ok(m)) m!,
    ];
    if (ok.isEmpty) return _nothing(JurySection.range, all);
    final right = ok.fold(0, (s, m) => s + m.right);
    final expected = ok.fold(0, (s, m) => s + m.expected);
    final extra = ok.fold(0, (s, m) => s + m.extra);
    // A scale that lies elsewhere as a whole says nothing about single notes.
    final placed = [
      for (final m in ok)
        if (m.shift == null) m,
    ];
    bool atTop(JuryMark m, JuryTally t) =>
        m.asked[t.asked!] - m.asked.first >= 5;
    final hits = [
      for (final m in placed)
        for (final t in m.tallies)
          if (t.hit == JuryHit.right)
            (key: m.asked[t.asked!], off: t.off, top: atTop(m, t)),
    ];
    final slipsAtTop = [
      for (final m in placed)
        for (final t in m.tallies)
          if (t.asked != null && t.hit != JuryHit.right) atTop(m, t),
    ];
    final top = [
      for (final h in hits)
        if (h.top) h.off,
    ];
    final bottom = [
      for (final h in hits)
        if (!h.top) h.off,
    ];
    final climb = top.length >= 3 && bottom.length >= 3
        ? _mean(top) - _mean(bottom)
        : null;
    final tuning = _tuning([for (final h in hits) h.off]);
    final shifted = [
      for (final (i, m) in all.indexed)
        if (_ok(m) && m!.shift != null) (i, m.shift!),
    ];
    final allShifted =
        shifted.length == ok.length &&
        shifted.every((s) => (s.$2 - shifted.first.$2).abs() < .5);
    String? practice;
    final extraPlaced = placed.fold(0, (s, m) => s + m.extra);
    final remarks = [
      ..._partly(all.length, ok.length),
      right == expected
          ? tr(
              '$expected notanın hepsi yerindeydi.',
              'All $expected notes were right.',
            )
          : right == 0
          ? tr(
              '$expected notanın hiçbiri yerine oturmadı.',
              'None of the $expected notes was in its place.',
            )
          : tr(
              '$expected notanın $right tanesi yerindeydi.',
              '$right of $expected notes were right.',
            ),
      if (extraPlaced > 0)
        tr(
          'Araya $extraPlaced fazla nota girdi.',
          extraPlaced == 1
              ? 'One extra note slipped in.'
              : '$extraPlaced extra notes slipped in.',
        ),
    ];
    if (allShifted) {
      remarks.add(_shifted(shifted.first.$2, 'Alıştırmanın', 'the exercise'));
      practice = _shiftPractice(shifted.first.$2);
    } else if (shifted.isNotEmpty) {
      // Where each exercise began: who stays in the old key did not climb.
      final roots = [
        for (final (i, m) in all.indexed)
          _ok(m) ? i + (m!.shift ?? 0) : double.nan,
      ];
      final stayed = [
        for (final (i, _) in shifted)
          if (i > 0 && (roots[i] - roots[i - 1]).abs() < .5) i,
      ];
      practice = _Practice.key;
      final (first, shift) = shifted.first;
      remarks.add(
        stayed.isNotEmpty
            ? tr(
                '${stayed.length > 1 ? '${_nth(stayed[0])} ve ${_nth(stayed[1]).toLowerCase().replaceAll('i̇', 'i')}' : _nth(stayed.single)} alıştırmada yarım ses yükselmen istendi, önceki tonda kaldın.',
                'In the ${stayed.map((i) => _nth(i).toLowerCase()).join(' and ')} exercise you were asked to go up a semitone and stayed in the key before.',
              )
            : tr(
                '${_nth(first)} alıştırma: ${_shifted(shift, 'dizinin', '')}',
                '${_nth(first)} exercise: ${_lowerFirst(_shifted(shift, '', 'the scale'))}',
              ),
      );
    }
    if (hits.isNotEmpty) {
      final keys = [for (final h in hits) h.key];
      remarks.add(
        tr(
          'Yerinde söylediğin en kalın ses ${_full(keys.reduce(math.min))}, en ince ses ${_full(keys.reduce(math.max))}.',
          'The lowest note you sang right was ${_full(keys.reduce(math.min))}, the highest ${_full(keys.reduce(math.max))}.',
        ),
      );
    }
    if (climb != null && climb.abs() >= _Bound.top) {
      remarks.add(
        tr(
          'İnce seslere çıkınca ${climb < 0 ? 'pesleşiyorsun' : 'tizleşiyorsun'}: alttaki seslere göre ${_cents(climb)} sent.',
          'You go ${_side(climb)} on the high notes: ${_cents(climb)} cents against the low ones.',
        ),
      );
      practice ??= climb < 0
          ? tr(
              'Çıkarken sesi itmeden, nefesi canlı tutarak yarım ses yarım ses ilerle.',
              'Climb a semitone at a time, without pushing and with the breath alive.',
            )
          : tr(
              'Tepedeki sesleri daha hafif söyle; çıkarken güç ekleme.',
              'Sing the top notes more softly; add no strength on the way up.',
            );
    } else if (shifted.isEmpty &&
        slipsAtTop.length >= 3 &&
        slipsAtTop.where((t) => t).length >= slipsAtTop.length * .7) {
      remarks.add(
        tr(
          'Kaçırdığın notaların çoğu üstteki seslerde.',
          'Most of the notes you missed are the high ones.',
        ),
      );
      practice ??= tr(
        'Alıştırmayı iki yarım ses aşağıdan başlat, rahatladıkça yükselt.',
        'Begin the exercise two semitones lower and raise it as it gets easy.',
      );
    } else if (tuning != null && !allShifted) {
      remarks.add(tuning.$1);
      if (tuning.$2 case final lean?) practice ??= _Practice.byEar(lean);
    }
    return JuryNote(
      JurySection.range,
      percent: _ratio(ok),
      summary: tr(
        '$right/$expected nota${_extraTr(extra)}',
        '$right of $expected notes${_extraEn(extra)}',
      ),
      marks: ok,
      titles: [
        for (final (i, m) in all.indexed)
          if (_ok(m)) juryQuestion(JurySection.range, i, all.length),
      ],
      remarks: remarks,
      practice:
          practice ??
          (right == expected
              ? tr(
                  'Bir adım ötesi: alıştırmayı iki yarım ses daha yukarı taşı.',
                  'One step further: take the exercise two semitones higher.',
                )
              : tr(
                  'Diziyi yavaş söyle, her sesi duymadan öbürüne geçme.',
                  'Sing the scale slowly; do not go on before you hear each note.',
                )),
    );
  }

  static String _lowerFirst(String s) =>
      s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

  // ---- Over all of it ----

  /// −1 or 1 when most answers to the piano lay a whole octave off: then the
  /// questions did not fit the voice, and that is the first thing to say.
  int get _octaveOff {
    final all = [
      for (final s in [
        JurySection.singleTone,
        JurySection.melody,
        JurySection.range,
      ])
        for (final (_, m) in _asked(s))
          if (_ok(m)) m!,
    ];
    var sum = 0.0;
    for (final m in all) {
      if (m.expected == 1) {
        if (m.octave > 0) sum += (m.tallies.firstOrNull?.off ?? 0).sign;
      } else if (m.shift case final s? when _isOctave(s)) {
        sum += s.sign;
      }
    }
    return all.length >= 2 && sum.abs() >= all.length * .6
        ? sum.sign.toInt()
        : 0;
  }

  List<String> _opening(Map<JurySection, JuryNote> cards) {
    if (result.measured == 0) {
      return [
        result.piece == null
            ? tr(
                'Yüzde yok: ölçülebilen cevap olmadı.',
                'No percentage: no answer could be measured.',
              )
            : tr(
                'Yüzde yok: piyano sorularında ölçülebilen cevap olmadı.',
                'No percentage: no answer to the piano could be measured.',
              ),
      ];
    }
    final out = <String>[];
    // The first of equals stands, in the exam's order.
    final ranked = [
      for (final s in JuryResult.measuredSections)
        if (cards[s]?.percent != null) cards[s]!,
    ];
    if (_octaveOff case final way when way != 0) {
      out.add(
        tr(
          'Piyano sorularını bir oktav ${way < 0 ? 'aşağıdan' : 'yukarıdan'} söyledin; yüzdenin düşüklüğü bundan. Ses aralığını yeniden ölçüp bir daha gir.',
          'You sang the piano questions an octave ${way < 0 ? 'lower' : 'higher'}; that is why the percentage is low. Measure your vocal range again and come back.',
        ),
      );
    } else if (ranked.length >= 2) {
      var best = ranked.first, worst = ranked.first;
      for (final c in ranked) {
        if (c.percent! > best.percent!) best = c;
        if (c.percent! <= worst.percent!) worst = c;
      }
      final (high, low) = (_percent(best.percent!), _percent(worst.percent!));
      String name(JuryNote c) => c.section.title.toLowerCase();
      out.add(
        high != low
            ? tr(
                'En güçlü bölümün ${name(best)} ($high). Önce ${name(worst)} üzerinde çalış ($low).',
                'Your strongest part is ${name(best)} ($high). Work on ${name(worst)} first ($low).',
              )
            : worst.percent == 1
            ? tr(
                'Ölçülen bölümlerin hepsinde tam isabet var.',
                'Everything was right in all the measured parts.',
              )
            : tr(
                'Ölçülen bölümler birbirine yakın: hepsi $low.',
                'The measured parts are close together: all $low.',
              ),
      );
    }
    if (result.overall == null) {
      out.add(
        result.sections.values.any((m) => m.ratio == null)
            ? tr(
                'Genel yüzde için tek ses, ezgi, ritim ve ses genişliğinin dördü de ölçülmeli.',
                'An overall percentage needs all four: single notes, melody, rhythm and vocal range.',
              )
            : tr(
                'Genel yüzde yok: ${result.asked} sorudan ${result.measured} tanesi ölçülebildi.',
                'No overall percentage: ${result.measured} of ${result.asked} questions could be measured.',
              ),
      );
    }
    return out;
  }

  List<String> _conduct() {
    final starts = [
      for (final s in JuryResult.measuredSections)
        for (final (_, m) in _asked(s))
          if (_ok(m)) ?m!.startedAt,
    ];
    final out = <String>[];
    if (starts.length >= 3) {
      final usual = _middle(starts);
      out.add(
        tr(
          'Sıra sana geçince genelde ${_tenths(usual)} saniyede başladın.',
          'On your turn you usually began after ${_tenths(usual)} seconds.',
        ),
      );
      if (usual >= _Bound.lateStart) {
        out.add(
          tr(
            'Bekledikçe ses akıldan silinir; piyano susunca gir.',
            'The note fades from memory as you wait; come in when the piano stops.',
          ),
        );
      }
    }
    if (octave != 0) {
      out.add(
        tr(
          'Bir oktav ${octave < 0 ? 'aşağıdan' : 'yukarıdan'} söylediğin için piyano da oraya geçti. Ses aralığını ölçersen sınav baştan oradan sorar.',
          'You sang an octave ${octave < 0 ? 'lower' : 'higher'}, so the piano moved there. Measure your vocal range and the exam will ask there from the start.',
        ),
      );
    }
    if (out.isEmpty && unheard == 0 && repeats == 0) return const [];
    out.add(
      repeats > 0
          ? tr(
              '$repeats kez tekrar istedin; sınavda bu hakkın var, sonucunu düşürmez.',
              'You asked to hear it again ${repeats == 1 ? 'once' : '$repeats times'}; that is your right in an exam and costs nothing.',
            )
          : tr('Hiç tekrar istemedin.', 'You never asked to hear it again.'),
    );
    if (unheard > 0) {
      out.add(
        tr(
          '$unheard kez sesin duyulmadı ve jüri yeniden sordu. Daha dolgun başla.',
          'You were not heard ${unheard == 1 ? 'once' : '$unheard times'} and the jury asked again. Begin with a fuller voice.',
        ),
      );
    }
    if (pieceCut == false && result.piece != null) {
      out.add(
        tr('Eserini kendin bitirdin.', 'You finished your piece yourself.'),
      );
    }
    return out;
  }
}
