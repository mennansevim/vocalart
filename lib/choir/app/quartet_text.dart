import '../../domain/lang.dart';
import '../../trainer/domain/music.dart';
import '../domain/choir.dart';
import '../domain/part_score.dart';
import 'choir_text.dart';

/// Words of the four-voice recording on one phone (KORO-DORTSES-01).
extension QuartetText on CT {
  String _(String tr, String english) =>
      en ? translateEnglish(english, language) : tr;

  String get quartet => _('Dört ses', 'Four voices');
  String get quartetHint => _(
    'Aynı telefona sırayla söyleyin, sonra birlikte dinleyin',
    'Sing into one phone in turn, then listen together',
  );
  String get quartetRouteTimedOut => _(
    'Ses çıkışı kontrolü yanıt vermedi. Kulaklığı kontrol edip tekrar dene.',
    'The audio output check did not respond. Check your headphones and try again.',
  );

  // Setting up
  String get quartetIntro => _(
    'Her parti sırayla bu telefona söyler. Sonra sesleri tek tek açıp '
        'kapatarak dinlersiniz. Kaydı olmayan partide MIDI çalar.',
    'Each part sings into this phone in turn. Then you listen and turn '
        'voices on and off. A part without a recording plays its MIDI.',
  );
  String get quartetPassage => _('Bölüm', 'Passage');
  String get firstBar => _('İlk ölçü', 'First bar');
  String get lastBar => _('Son ölçü', 'Last bar');
  String get quartetTempo => _('Hız', 'Tempo');
  String percentOf(int n) => en ? '$n%' : '%$n';
  String get quartetBadBars => _(
    'Bu ölçüler dosyada yok. Ölçü numaralarını düzelt.',
    'These bars are not in the file. Correct the bar numbers.',
  );
  String quartetLength(String clock) =>
      _('Bölüm $clock sürüyor.', 'The passage lasts $clock.');
  String get quartetLong => _(
    '2 dakikaya kadar olan bölümler daha rahat söylenir.',
    'Passages of up to 2 minutes are easier to sing.',
  );
  String get quartetTooLong => _(
    'En fazla 4 dakikalık bölüm seçebilirsin.',
    'A passage can be at most 4 minutes long.',
  );
  String get quartetParts => _('Partileri kontrol et', 'Check the parts');
  String get quartetPartsHint => _(
    'İlk notayı dinle. Parti gerçekte bir oktav aşağıdan söyleniyorsa indir.',
    'Listen to the first note. If the part is really sung an octave lower, '
        'lower it.',
  );
  String firstNote(int key) => _(
    'İlk nota ${PitchClass.midiName(key, NoteNames.current)}',
    'First note ${PitchClass.midiName(key, NoteNames.current)}',
  );
  String get looksHigh =>
      _('Bu parti için tiz görünüyor', 'Looks high for this part');
  String get lowerOctave => _('Bir oktav indir', 'Lower an octave');
  String get undoOctave => _('Oktavı geri al', 'Undo the octave');
  String get noNotesHere =>
      _('Bu bölümde notası yok', 'No notes in this passage');
  String get notInMidi => _('MIDI dosyasında yok', 'Not in the MIDI file');
  String shortNotes(int n) => _(
    '$n nota çok kısa, ölçülemeyecek',
    n == 1
        ? '1 note is too short to measure'
        : '$n notes are too short to '
              'measure',
  );
  String dividedNotes(List<int> bars) => _(
    'Aynı anda iki nota var, ölçülemeyecek: ölçü ${bars.join(', ')}',
    'Two notes at once, cannot be measured: bar ${bars.join(', ')}',
  );
  String get partNotScorable => _(
    'Çok kısa ya da aynı anda söylenen nota çok; bu bölümde bu parti '
        'puanlanamaz. Kaydı yine de alabilirsin.',
    'Too many notes are very short or sung at once, so this part cannot be '
        'scored in this passage. You can still record it.',
  );
  String get delayNotReadable => _(
    'Bu bölümde Bluetooth kulaklıkla puan çıkmaz, çünkü gecikme '
        'anlaşılamıyor. Puan için kablolu kulaklık tak.',
    'This passage gets no score on Bluetooth headphones, because their delay '
        'cannot be worked out. Use wired ones for a score.',
  );
  String get startQuartet => _('Kayda geç', 'Go to recording');
  String get quartetFailed => _(
    'MIDI dosyası açılamadı. Bağlantını kontrol edip yeniden dene.',
    'The MIDI file could not be opened. Check your connection and try again.',
  );

  // Listening
  String quartetBars(int from, int to, int tempo) => _(
    'Ölçü $from–$to${tempo == 100 ? '' : ' · hız %$tempo'}',
    'Bars $from–$to${tempo == 100 ? '' : ' · tempo $tempo%'}',
  );
  String barNow(int bar) => _('Ölçü $bar', 'Bar $bar');
  String get allVoices => _('Hepsi', 'All');
  String get allOff => _('Bütün sesler kapalı', 'All voices are off');
  String voiceSwitch(ChoirPart p) =>
      _('${partName(p)} sesi', '${partName(p)} voice');
  String get midiSound => _('MIDI', 'MIDI');
  String get guidedUnscored => _('Rehberli · puansız', 'Guided · no score');
  String trialPercent(int n) =>
      _('%$n nota uyumu · deneme', '$n% note match · trial');
  String get notScored => _('Puan yok', 'No score');
  String nextSinger(ChoirPart p) =>
      _('${partName(p)} kaydını al', 'Record ${partName(p)}');
  String get recordPart => _('Kaydet', 'Record');
  String get onlyThis => _('Yalnız bu parti', 'Only this part');
  String get partLevel => _('Ses düzeyi', 'Volume');
  String get partShift => _('Hizalama', 'Alignment');
  String get shiftHint => _(
    'Ses geride kaldıysa sağa, öndeyse sola al. Puan değişmez.',
    'If the voice is late, move right; if early, left. The score stays.',
  );
  String shiftProposal(int ms) => _(
    'Girişler ${ms.abs()} ms ${ms > 0 ? 'geç' : 'erken'} görünüyor: düzelt',
    'Entries look ${ms.abs()} ms ${ms > 0 ? 'late' : 'early'}: correct',
  );
  String get seeResult => _('Sonucu gör', 'See the result');
  String get deletePartTake => _('Kaydı sil', 'Delete the recording');
  String get moreFor => _('Ayarlar', 'Options');
  String get deleteQuartet => _('Bütün kayıtları sil', 'Delete all recordings');
  String get deleteQuartetBody => _(
    'Bu eserin dört ses kayıtları ve puanları bu telefondan silinir. '
        'Geri alınamaz.',
    'The four-voice recordings of this work and their scores are deleted '
        'from this phone. This cannot be undone.',
  );
  String get deletePartBody => _(
    'Bu partinin kaydı ve puanı silinir. Geri alınamaz.',
    'This part\'s recording and score are deleted. This cannot be undone.',
  );
  String get mixFailed => _(
    'Sesler birleştirilemedi. Yeniden dene.',
    'The voices could not be mixed. Try again.',
  );
  String get tryAgain => _('Yeniden dene', 'Try again');

  // Recording
  String get singerConsentTitle =>
      _('Söyleyecek kişi okusun', 'For the person who will sing');
  String get singerConsentBody => _(
    'Sesin bu telefona kaydedilir; uygulama onu kimseye göndermez. '
        'Söylediğin notalar MIDI ile karşılaştırılır ve sana bir deneme puanı '
        'gösterilir. Kaydını bu telefonu kullananlar dinleyebilir. '
        'İstediğin zaman sildirebilirsin. 18 yaşından küçüksen velinin iznini '
        'al.',
    'Your voice is saved on this phone; the app sends it to no one. The notes '
        'you sing are compared with the MIDI and you see a trial score. '
        'Whoever uses this phone can listen to it. You can have it deleted at '
        'any time. Under 18? Get a parent\'s or guardian\'s permission.',
  );
  String get scoredHow => _(
    'Önce ilk notanı duyarsın, sonra bir ölçü sayılır. Söylerken kendi partin '
        'çalmaz; öbür partileri ve vuruşu duyarsın.',
    'You hear your first note, then one bar is counted in. Your own part '
        'stays silent while you sing; you hear the others and the beat.',
  );
  String get guidedHow => _(
    'Kendi partin de kulaklığında çalar. Bu kayıt dört sese girer ama puan '
        'almaz.',
    'Your own part plays in your headphones too. This recording joins the '
        'four voices but gets no score.',
  );
  String get guidedSwitch => _('Rehberli kayıt', 'Guided recording');
  String get scoredSing =>
      _('Öbür partilerin üstüne söyle.', 'Sing over the other parts.');
  String get listening =>
      _('Notaların karşılaştırılıyor…', 'Comparing your notes…');
  String get scoreBroke => _(
    'Kayıt hazır ama puan hesaplanamadı.',
    'The recording is ready but could not be scored.',
  );
  String get quartetCleanupFailed => _(
    'Ses kaynağının kapandığı doğrulanamadı. Kayıt ekranından çıkıp yeniden aç.',
    'Audio cleanup could not be confirmed. Exit and reopen the recording screen.',
  );

  // Result
  String get resultTitle => _('Sonuç', 'Result');
  String get noteMatch => _('Nota uyumu', 'Note match');
  String get trial => _('Deneme', 'Trial');
  String get trialNote => _(
    'Bu ölçüm gerçek koro sesleriyle henüz sınanmadı. Son sözü kulağın ve '
        'şefin söyler.',
    'This measurement has not been checked on real choir voices yet. Your ear '
        'and your conductor have the last word.',
  );
  String notesRight(int right, int of) =>
      _('$right/$of nota doğru', '$right of $of notes right');
  String notesUnread(int n) => _(
    '$n nota ölçülemedi',
    n == 1
        ? '1 note not measured'
        : '$n notes not '
              'measured',
  );
  String longNoteDrift(int cents) => _(
    'Uzun notalarda dalgalanma: $cents sent (vibrato dahil)',
    'Movement within long notes: $cents cents (vibrato included)',
  );
  String get byBar => _('Ölçü ölçü', 'Bar by bar');
  String barSummary(MeasureResult m) => m.measured == 0
      ? _('Ölçü ${m.measure}: ölçülemedi', 'Bar ${m.measure}: not measured')
      : _(
          'Ölçü ${m.measure}: ${m.correct}/${m.measured} doğru',
          'Bar ${m.measure}: ${m.correct} of ${m.measured} right',
        );
  String get hearRight => _('Doğrusu', 'As written');
  String get hearMine => _('Seninki', 'Yours');

  String noteTrouble(NoteResult n) {
    String name(int key) => PitchClass.name(key % 12, NoteNames.current);
    final want = name(n.key);
    final heard = n.heard;
    final cents = heard == null ? 0 : ((heard - n.key) * 100).round();
    final high = cents > 0;
    return switch (n.outcome) {
      NoteOutcome.octave => _(
        '$want ${high ? 'tiz' : 'pes'} oktavda',
        '$want in the ${high ? 'higher' : 'lower'} octave',
      ),
      NoteOutcome.missed => _('$want söylenmedi', '$want not sung'),
      NoteOutcome.wrong when cents.abs() < 100 => _(
        '$want ${cents.abs()} sent ${high ? 'tiz' : 'pes'}',
        '$want ${cents.abs()} cents ${high ? 'sharp' : 'flat'}',
      ),
      NoteOutcome.wrong => _(
        '$want yerine ${name(heard!.round())}',
        '${name(heard.round())} instead of $want',
      ),
      _ => want,
    };
  }

  String scoreProblem(ScoreStatus s) => switch (s) {
    ScoreStatus.scored => '',
    ScoreStatus.noVoice => _(
      'Sesini duyamadık. Telefonu biraz yaklaştırıp yeniden söyle.',
      'We could not hear you. Bring the phone closer and sing again.',
    ),
    ScoreStatus.notScorable => partNotScorable,
    ScoreStatus.tooFewNotes => _(
      'Notaların çoğu okunamadı, bu yüzden puan yok. Daha sessiz bir yerde '
          'yeniden dene.',
      'Most notes could not be read, so there is no score. Try again '
          'somewhere quieter.',
    ),
    ScoreStatus.stoppedEarly => _(
      'Kayıt bölüm bitmeden durdu, bu yüzden puan yok.',
      'The recording stopped before the passage ended, so there is no score.',
    ),
    ScoreStatus.bleed => _(
      'Kulaklıktaki ses mikrofona karıştı, bu yüzden puan yok. Kulaklığın '
          'sesini kısıp yeniden dene.',
      'Sound from the headphones reached the microphone, so there is no '
          'score. Turn them down and try again.',
    ),
    ScoreStatus.noAlignment => _(
      'Kulaklığın gecikmesi anlaşılamadı, bu yüzden puan yok. Kablolu '
          'kulaklıkla dene.',
      'The delay of the headphones could not be worked out, so there is no '
          'score. Try wired headphones.',
    ),
  };
}
