import '../../domain/lang.dart';
import '../../trainer/domain/music.dart';
import '../domain/choir.dart';
import '../domain/choir_identity.dart';
import '../domain/event.dart';
import '../domain/singer_profile.dart';
import '../midi/piece_fit.dart';
import 'choir_text.dart';

/// Words of the conductor's dashboard (KORO-KIMLIK-01).
extension IdentityText on CT {
  String _(String tr, String english) =>
      en ? translateEnglish(english, language) : tr;

  String note(int midi) => PitchClass.midiName(midi, NoteNames.current);
  String span(int low, int high) => '${note(low)}–${note(high)}';
  String share(double ratio) {
    final n = (ratio * 100).round();
    return en ? '$n%' : '%$n';
  }

  String decimal(double v) {
    final s = v.toStringAsFixed(1);
    final short = s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
    return en ? short : short.replaceAll('.', ',');
  }

  // Sample choir (KORO-ORNEK-01)
  String get sampleLoad => _('Örnek koro yükle', 'Load a sample choir');
  String get sampleLoadSub => _(
    'Yapay zekâyla üretilmiş koristlerle dolu bir koro açılır; gerçek korolara karışmaz.',
    'Opens a choir full of AI-made singers; your own choirs stay as they are.',
  );
  String get sampleLoading =>
      _('Örnek koro hazırlanıyor', 'Preparing the sample choir');
  String get sampleFailed => _(
    'Örnek koro hazırlanamadı. Telefonda yer olduğundan emin olup yeniden dene.',
    'The sample choir could not be prepared. Check that the phone has free space and try again.',
  );
  String get sampleTag =>
      _('Örnek koro, kişiler yapay zekâ ürünü', 'Sample choir, AI-made people');
  String get sampleClose => _('Kapat', 'Close');
  String get sampleNotShared =>
      _('Örnek koro paylaşılmaz.', 'The sample choir cannot be shared.');

  // Sections
  String get rosterTab => _('Koristler', 'Singers');
  String get boardTab => _('Pano', 'Overview');
  String get notesStay => _(
    'Koristler hakkında yazdıkların ve eklediğin resimler yalnız bu telefonda durur.',
    'What you write about singers and the pictures you add stay on this phone only.',
  );
  String saidReady(int n) => _(
    '$n kişi hazırım dedi',
    n == 1 ? '1 singer said ready' : '$n singers said ready',
  );
  String showAllSingers(int n) =>
      _('$n koristin hepsini göster', 'Show all $n singers');
  String get addPhoto => _('Resim ekle', 'Add a picture');
  String get changePhoto => _('Resmi değiştir', 'Change picture');
  String get removePhoto => _('Resmi kaldır', 'Remove picture');
  String get removePhotoBody => _(
    'Resim bu telefondan silinir. Doğum günü ve notlar kalır.',
    'The picture is deleted from this phone. Birthday and notes stay.',
  );
  // A singer's own card
  String get myCard => _('Doğum günün ve fotoğrafın', 'Birthday and picture');
  String get myCardEmpty => _(
    'Henüz eklemedin. Koroda kullanılır, şefin görür.',
    'Not added yet. Used in the choir, seen by your conductor.',
  );
  String get myCardShared => _('Şefin görüyor', 'Your conductor sees this');
  String get myCardUseTitle => _('Koroda kullanılacak', 'Used in the choir');
  String myCardUse(String choir) => _(
    'Doğum günün ve fotoğrafın $choir şefinin panosunda görünür: doğum günü '
        'hatırlatması, yaş ortalaması ve seni tanıması için. Diğer koristler '
        'görmez.',
    'Your birthday and picture appear on the overview of the conductor of '
        '$choir: for birthday reminders, the average age and to know you by '
        'face. Other singers do not see them.',
  );
  String get myCardKept => _(
    'Vocalart sunucusunda saklanır. İstediğin zaman değiştirir ya da '
        'kaldırırsın. Korodan ayrılınca silinir.',
    'They are kept on the Vocalart server. Change or remove them at any '
        'time. They are deleted when you leave the choir.',
  );
  String get myBirthdayHelp => _(
    'Yılı yazmak zorunda değilsin. Yazarsan şefin yaşını da görür.',
    'The year is optional. With it your conductor also sees your age.',
  );
  String get myCardSave =>
      _('Kaydet ve şefle paylaş', 'Save and share with conductor');
  String get myCardSaved => _('Kaydedildi', 'Saved');
  String get myCardRemove => _('Bilgilerimi kaldır', 'Remove my details');
  String get myCardRemoveBody => _(
    'Doğum günün ve fotoğrafın sunucudan silinir, şefin artık göremez.',
    'Your birthday and picture are deleted from the server. Your conductor '
        'no longer sees them.',
  );
  String get bySinger => _('Korist kendisi girdi', 'Entered by the singer');
  String get photoBySinger =>
      _('Fotoğrafı korist kendisi ekledi.', 'The singer added this picture.');
  String birthdaysBySingers(int n) => _(
    '$n korist doğum gününü kendisi girdi, burada listelenmez.',
    n == 1
        ? '1 singer entered their own birthday and is not listed here.'
        : '$n singers entered their own birthday and are not listed here.',
  );
  String get singersCanEnter => _(
    'Koristler bunu Koro sayfalarından kendileri girebilir. Girmeyenlerinkini '
        'sen yazabilirsin.',
    'Singers can enter it themselves on their choir page. You can write it '
        'for those who do not.',
  );
  String get placeFace => _('Yüzü daireye yerleştir', 'Place the face');
  String get usePhoto => _('Bu resmi kullan', 'Use this picture');
  String get zoomIn => _('Büyüt', 'Larger');
  String get zoomOut => _('Küçült', 'Smaller');
  String get photoUnreadable => _(
    'Bu resim açılamadı. Başka bir resim dene.',
    'This picture could not be opened. Try another one.',
  );
  String get showThem => _('Hepsini göster', 'Show all');
  String get summaryTab => _('Özet', 'Summary');
  String get comingUp => _('Sırada', 'Coming up');
  String get noEventAhead =>
      _('Takvimde yaklaşan etkinlik yok', 'Nothing ahead in the calendar');
  String takesToHear(int n) => _(
    '$n kayıt dinlenmeyi bekliyor',
    n == 1 ? '1 recording to listen to' : '$n recordings to listen to',
  );
  String get noParts =>
      _('Kimsenin partisi seçilmemiş.', 'Nobody has a part yet.');
  String sayComing(EventKind k) => k == EventKind.concert
      ? _('Konsere geliyorum diyen', 'Say they come to the concert')
      : _('Provaya geliyorum diyen', 'Say they come to rehearsal');
  String get sentHomework =>
      _('Sıradaki ödevi tamamlayan', 'Finished the next assignment');
  String get practiceDays =>
      _('Bu hafta ortalama çalışma günü', 'Average practice days this week');
  String get practiceHelp => _(
    'Çalışma günü, haftasını paylaşanların ortalaması.',
    'Practice days are the average of those who share their week.',
  );
  String spanEveryone(String span) => _('$span herkes', '$span everyone');
  String spanAnyone(String span) =>
      _('$span en az bir kişi', '$span at least one');
  String offAppNotCounted(int n) => _(
    'Uygulamada olmayan $n korist prova ve ödev satırlarında sayılmaz.',
    n == 1
        ? '1 singer outside the app is not in the rehearsal and homework rows.'
        : '$n singers outside the app are not in the rehearsal and homework rows.',
  );
  String thinTurnout(String event, ChoirPart p, int left) => left == 0
      ? _(
          '$event: ${partName(p)} partisinde kimse kalmıyor',
          '$event: nobody left in ${partName(p)}',
        )
      : _(
          '$event: ${partName(p)} partisinde bir kişi kalıyor',
          '$event: one singer left in ${partName(p)}',
        );
  String get thinTurnoutWhy => _(
    'Gelemiyorum diyenlere göre.',
    'Going by those who said they cannot come.',
  );
  String quiet(int n) => _(
    'Son 3 ödeve hiç kayıt göndermeyen $n korist',
    n == 1
        ? '1 singer sent nothing for the last 3 assignments'
        : '$n singers sent nothing for the last 3 assignments',
  );
  String showRest(int n) => _('$n maddenin hepsini göster', 'Show all $n');
  String get homework => _('Ödevler', 'Assignments');
  String homeworkDone(int n, int of) =>
      _('$n / $of kişi tamamladı', '$n of $of finished');
  String stillWaiting(String names) =>
      _('Beklenen: $names', 'Waiting for: $names');
  String moreHomework(int n) =>
      _('$n açık ödev daha var.', n == 1 ? '1 more is open.' : '$n more open.');
  String allWorks(int n) => _('$n eserin hepsini göster', 'Show all $n works');
  String get peopleTitle => _('Roller ve yeni gelenler', 'Roles and newcomers');
  String get leaders => _('Parti şefi', 'Section leaders');
  String get players => _('Çalgı çalan', 'Plays an instrument');
  String get newSingers =>
      _('Son 30 günde katılan', 'Joined in the last 30 days');
  String get everybody => _('Hiç kimsede yok', 'Missing for everyone');
  String get fitTab => _('Eserler', 'Works');
  String get invitesAndParts => _('Davet ve partiler', 'Invites and parts');
  String get invitesAndPartsSub =>
      _('Katılma istekleri, davet, parti değişimi', 'Requests, invites, parts');
  String joinRequestsWaiting(int n) => _(
    '$n katılma isteği bekliyor',
    n == 1 ? '1 request is waiting' : '$n requests are waiting',
  );
  String get onlyYouSee => _(
    'Yazdıklarını yalnız sen görürsün. Bu telefonda durur.',
    'Only you see what you write. It stays on this phone.',
  );
  String get rosterBroken => _(
    'Korist notların okunamadı. Dosya olduğu gibi duruyor, üzerine yazılmıyor.',
    'Your notes on the singers could not be read. The file is left as it is.',
  );
  String get noSingersYet => _(
    'Henüz korist yok. Davet gönder ya da uygulamada olmayan bir korist ekle.',
    'No singers yet. Send an invite, or add a singer who is not in the app.',
  );

  // Birthdays
  String get birthdays => _('Doğum günleri', 'Birthdays');
  String get birthday => _('Doğum günü', 'Birthday');
  String get enterBirthdays => _('Doğum günlerini gir', 'Enter birthdays');
  String birthdaysMissing(int n) =>
      _('$n koristinki eksik', n == 1 ? '1 is missing' : '$n are missing');
  String get noBirthdaysSoon =>
      _('30 gün içinde kutlama yok', 'None in the next 30 days');
  String get birthdayHint => _('gg.aa.yyyy', 'dd.mm.yyyy');
  String get birthdayHelp => _(
    'Yılı bilmiyorsan gün ve ayı yaz; yaş hesaplanmaz.',
    'Without the year, write the day and month; no age is worked out.',
  );
  String get birthdayWrong => _('Böyle bir gün yok', 'There is no such day');
  String inDays(int n) => switch (n) {
    0 => _('Bugün', 'Today'),
    1 => _('Yarın', 'Tomorrow'),
    _ => _('$n gün sonra', 'In $n days'),
  };
  String turning(int age) => _('$age yaşına giriyor', 'turns $age');
  String get rehearsalThatDay => _('o gün prova var', 'rehearsal that day');
  String get concertThatDay => _('o gün konser var', 'concert that day');
  String get reminder => _('Hatırlatma', 'Reminder');
  String get reminderOff => _('Kapalı', 'Off');
  String lead(int days) => switch (days) {
    0 => _('Aynı gün', 'On the day'),
    1 => _('1 gün önce', '1 day before'),
    _ => _('1 hafta önce', '1 week before'),
  };
  String get reminderBody => _(
    'Saat 09.00\'da bu telefona bildirim gelir.',
    'This phone notifies you at 09:00.',
  );
  String get reminderDenied => _(
    'Bildirim izni kapalı. Telefonun ayarlarından açabilirsin.',
    'Notifications are off. You can allow them in the phone\'s settings.',
  );
  String get done => _('Tamam', 'Done');

  // A singer
  String age(int years) => _('$years yaşında', '$years years old');
  String get nothingKnown => _('Bilgi girilmedi', 'Nothing entered');
  String get addOffApp =>
      _('Uygulamada olmayan korist ekle', 'Add a singer not in the app');
  String get offAppTag => _('uygulamada değil', 'not in the app');
  String get singerName => _('Adı', 'Name');
  String get part => _('Parti', 'Part');
  String get edit => _('Düzenle', 'Edit');
  String desk(PartDesk d) =>
      d == PartDesk.first ? _('1. ses', '1st voice') : _('2. ses', '2nd voice');
  String get deskTitle => _('Parti bölününce', 'When the part divides');
  String get vocalRange => _('Ses aralığı', 'Vocal range');
  String get rangeUnknown => _(
    'Bilinmiyor. Korist ses aralığı testini koroyla paylaşınca burada görünür. '
        'Duyduğun aralığı sen de yazabilirsin.',
    'Not known. It shows here once the singer shares their range test with '
        'the choir. You can also write down what you heard.',
  );
  String semitones(int n) => _('$n yarım ses', '$n semitones');
  String rangeFrom(RangeSource s, String date) => s == RangeSource.test
      ? _('Koristin testi, $date', 'The singer\'s test, $date')
      : _('Senin duyduğun, $date', 'Heard by you, $date');
  String otherTest(String span, String date) =>
      _('Koristin testi: $span, $date', 'The singer\'s test: $span, $date');
  String get rangeLimits => _(
    'Uç notaları gösterir, rahat söylediği yeri değil.',
    'These are the outer notes, not where the voice is comfortable.',
  );
  String get coverTitle =>
      _('Partilerin notalarına ulaşması', 'How much of each part it reaches');
  String get heardRange => _('Duyduğun aralık', 'The range you heard');
  String get heardAdd => _('Aralık yaz', 'Write a range');
  String get heardRemove => _('Aralığı sil', 'Remove the range');
  String get lowest => _('En pes', 'Lowest');
  String get highest => _('En tiz', 'Highest');
  String get lower => _('Yarım ses pes', 'A semitone lower');
  String get higher => _('Yarım ses tiz', 'A semitone higher');
  String get observations => _('Gözlemlerin', 'Your observations');
  String get observationsEmpty => _(
    'Henüz gözlem yok. Düzenle\'den ekleyebilirsin.',
    'None yet. Add them under Edit.',
  );
  String get observationsHelp => _(
    'Puan değildir; yalnız bildiklerini işaretle.',
    'Not a score. Mark only what you know.',
  );
  String skill(SingerSkill s) => switch (s) {
    SingerSkill.tuning => _('Doğru ses', 'Tuning'),
    SingerSkill.rhythm => _('Ritim', 'Rhythm'),
    SingerSkill.reading => _('Nota okuma', 'Reading music'),
    SingerSkill.learning => _('Çabuk öğrenme', 'Learning quickly'),
    SingerSkill.independence => _(
      'Partisini tek başına tutma',
      'Holding the part alone',
    ),
    SingerSkill.blend => _('Koroyla kaynaşma', 'Blending in'),
    SingerSkill.breath => _('Nefes ve uzun cümle', 'Breath and long phrases'),
  };
  String level(SkillLevel l) => switch (l) {
    SkillLevel.needsHelp => _('Destek ister', 'Needs help'),
    SkillLevel.steady => _('Yerinde', 'Steady'),
    SkillLevel.strong => _('Güçlü', 'Strong'),
  };
  String get solo => _('Solo söyleyebilir', 'Can sing a solo');
  String get instrument => _('Çaldığı çalgı', 'Plays an instrument');
  String get noteTitle => _('Notun', 'Your note');
  String get other => _('Diğer', 'Other');
  String get fromApp => _('Uygulamadan', 'From the app');
  String takesSent(int n) => _('Gönderdiği kayıt: $n', 'Recordings sent: $n');
  String readyFor(int n, int of) =>
      _('Hazır dediği ödev: $n / $of', 'Says ready: $n of $of assignments');
  String get match => _('Üyeyle eşleştir', 'Match with a member');
  String get matchSub => _(
    'Korist uygulamaya katıldıysa bilgileri ona taşınır.',
    'If the singer has joined, these notes move to them.',
  );
  String get matchEmpty => _(
    'Koroda bilgisi girilmemiş üye yok.',
    'Every member already has notes.',
  );
  String get removeSinger => _('Koristi sil', 'Remove singer');
  String get removeSingerBody => _(
    'Bu korist için yazdıkların silinir. Geri alınamaz.',
    'What you wrote about this singer is deleted for good.',
  );
  String leftSingers(int n) => _(
    'Ayrılan $n koristin bilgisi duruyor',
    n == 1 ? 'Notes on 1 singer who left' : 'Notes on $n singers who left',
  );
  String get leftSingersBody => _(
    'Artık koroda olmayan koristler için yazdıkların silinir. Geri alınamaz.',
    'What you wrote about singers who left is deleted for good.',
  );

  // The choir
  String get singerCount => _('Korist', 'Singers');
  String get averageAge => _('Yaş ortalaması', 'Average age');
  String get rangesKnown => _('Aralığı bilinen', 'Ranges known');
  String outOf(int n, int of) => '$n / $of';
  String people(int n) => _('$n kişi', n == 1 ? '1 singer' : '$n singers');
  String get toLookAt => _('Bakılacak yerler', 'Worth a look');
  String get partRanges => _('Partilerin aralığı', 'Range of each part');
  String get legendUsual =>
      _('Partinin alışılmış notaları', 'Usual notes of the part');
  String get legendAnyone =>
      _('En az bir kişi ulaşıyor', 'At least one reaches');
  String get legendEveryone => _('Herkes ulaşıyor', 'Everyone reaches');
  String knownOf(int n, int of) =>
      _('$n / $of kişi biliniyor', '$n of $of known');
  String get noRangesYet => _(
    'Aralığı bilinen korist yok. Koristler testi paylaştıkça dolar.',
    'No ranges yet. This fills as singers share their test.',
  );
  String get twoPartsTitle =>
      _('İki partide söyleyebilir', 'Could sing in two parts');
  String get twoPartsEmpty => _(
    'Bilinen aralıklara göre iki partiyi birden kapsayan korist yok.',
    'No known range covers two parts.',
  );
  String get twoPartsHelp => _(
    'İki partinin notalarının en az %80\'ine ulaşanlar. Ses rengine ve rahatlığa sen karar verirsin.',
    'Reach at least 80% of both parts\' notes. Tone and comfort are yours to judge.',
  );
  String get ages => _('Yaş', 'Age');
  String ageFrom(int n, int of) => _('$n / $of kişiden', 'from $n of $of');
  String ageBand(AgeBand b) => switch (b) {
    AgeBand.under18 => _('18 altı', 'Under 18'),
    AgeBand.from60 => _('60 ve üstü', '60 and over'),
    _ => '${b.low}–${b.high}',
  };
  String ageLine(int youngest, int oldest, double median) => _(
    'En genç $youngest, en yaşlı $oldest, ortanca ${decimal(median)}',
    'Youngest $youngest, oldest $oldest, median ${decimal(median)}',
  );
  String get noAges => _('Doğum yılı girilmedi.', 'No birth years entered.');
  String get strengths => _('Güçlü olanlar', 'Who is strong');
  String get strengthsHelp => _(
    'Gözlem yazdığın kişiler içinde "güçlü" dediklerin.',
    'Those you marked strong, of those you have judged.',
  );
  String get noStrengths =>
      _('Henüz gözlem yazmadın.', 'You have no observations yet.');
  String get gaps => _('Eksikler', 'Missing');
  String get gapRange => _('Ses aralığı bilinmiyor', 'Range not known');
  String get gapSkills => _('Gözlem yazılmadı', 'No observations');
  String get gapPart => _('Partisi yok', 'No part');
  String get gapBirthday => _('Doğum günü yok', 'No birthday');

  (String, String) concern(Concern c) => switch (c) {
    SmallPart(:final part, :final count) => (
      _('${partName(part)} $count kişi', '${partName(part)}: ${people(count)}'),
      count == 1
          ? _('Gelmezse parti susar.', 'Without them the part is silent.')
          : _(
              'Biri gelmezse öteki tek kalır.',
              'If one is missing, the other is alone.',
            ),
    ),
    UnevenParts(
      :final most,
      :final mostCount,
      :final least,
      :final leastCount,
    ) =>
      (
        _('Partiler dengesiz', 'Uneven parts'),
        '${partName(most)} $mostCount, ${partName(least)} $leastCount',
      ),
    NoAnchor(:final part) => (
      _(
        '${partName(part)} partisinde güçlü dayanak yok',
        'No strong anchor in ${partName(part)}',
      ),
      _(
        'Partisini tek başına tutmada kimseye "güçlü" demedin.',
        'You marked nobody strong at holding the part alone.',
      ),
    ),
    ThinEdge(:final part, :final midi, :final reaching, :final known) => (
      _(
        '${partName(part)}: ${note(midi)} zayıf',
        '${partName(part)}: thin at ${note(midi)}',
      ),
      _(
        'Aralığı bilinen $known kişiden $reaching kişi ulaşıyor.',
        '$reaching of $known known ranges reach it.',
      ),
    ),
    NearerPart(:final singer, :final other) => (
      _(
        '${singer.name}: aralığı ${partName(other)} partisine daha yakın',
        '${singer.name}: range is nearer ${partName(other)}',
      ),
      '${partName(singer.part!)} ${share(c.ownCover)}, '
          '${partName(other)} ${share(c.otherCover)}',
    ),
    YoungSingers(:final count) => (
      _('18 yaşından küçük $count korist', '$count under 18'),
      _(
        'Sesleri değişebilir; ses aralığını sık yenile.',
        'Voices may change; renew their range often.',
      ),
    ),
    OldRanges(:final count) => (
      _(
        '$count koristin aralığı 6 aydan eski',
        '$count ranges over 6 months old',
      ),
      _('Yeni test iste.', 'Ask for a new test.'),
    ),
  };

  // Works and how they fit
  String get fitHelp => _(
    'Deneysel. MIDI dosyası, bildiğin aralıklarla karşılaştırılır.',
    'Experimental. The MIDI is compared with the ranges you know.',
  );
  String get fitNoWorks => _(
    'Henüz eser yok. Eserler\'e bir MIDI eklediğinde burada görünür.',
    'No works yet. One with a MIDI file shows here.',
  );
  String get fitNoMidi => _('MIDI bağlı değil', 'No MIDI linked');
  String get fitNoParts =>
      _('MIDI\'de partiler seçilmemiş', 'The parts of the MIDI are not chosen');
  String get fitReading => _('Okunuyor', 'Reading');
  String get fitFailed => _('Dosya okunamadı', 'The file could not be read');
  String get fitNoRanges => _('Aralığı bilinen korist yok', 'No ranges known');
  String get fitAskOctave =>
      _('Önce oktav sorusunu yanıtla', 'Answer the octave question first');
  String fitAll(ChoirPart p, int n, int of) => _(
    'En zorlanan ${partName(p)}: $n / $of kişi bütün notalara ulaşıyor',
    'Hardest for ${partName(p)}: $n of $of reach every note',
  );
  String fitComfortable(int known, int of) => _(
    'Aralığı bilinen $known kişinin hepsi bütün notalara ulaşıyor (koro $of kişi)',
    'All $known with a known range reach every note (choir of $of)',
  );
  String get choirFit => _('Koroya uyumu', 'How it fits the choir');
  String get choirFitSub => _(
    'Zor yerler, ton, yapay sesle dinleme',
    'Hard spots, key, a made-up choir',
  );
  String octaveAsk(ChoirPart p) => _(
    '${partName(p)} bir oktav yukarıda yazılmış görünüyor. Bir oktav pes mi söyleniyor?',
    '${partName(p)} looks written an octave high. Is it sung an octave lower?',
  );
  String get octaveYes => _('Evet, oktav pes', 'Yes, an octave lower');
  String get octaveNo => _('Hayır, yazıldığı gibi', 'No, as written');
  String octaveKnown(String parts) =>
      _('$parts bir oktav pes sayılıyor', '$parts counted an octave lower');
  String get octaveAsWritten =>
      _('Bütün partiler yazıldığı oktavda', 'Every part in its written octave');
  String get change => _('Değiştir', 'Change');
  String get usualUsed => _(
    'Aralığı bilinen korist yok; partinin alışılmış notalarıyla karşılaştırıldı.',
    'No ranges known; compared with the part\'s usual notes.',
  );
  String get keyTitle => _('Ton', 'Key');
  String keyShift(int n) => switch (n) {
    0 => _('Yazıldığı gibi', 'As written'),
    < 0 => _('${-n} yarım ses pes', '${-n} semitones lower'),
    _ => _('$n yarım ses tiz', '$n semitones higher'),
  };
  String keyAdvice(KeyAdvice a) => a.shift == 0
      ? a.unableNow == 0
            ? _(
                'Aralığı bilinen herkes yazıldığı tonda bütün notalara ulaşıyor.',
                'Everyone with a known range reaches every note as written.',
              )
            : _(
                'Başka ton bunu düzeltmiyor: ${a.unableNow} kişi en az bir notaya ulaşamıyor.',
                'No other key is better: ${a.unableNow} miss at least one note.',
              )
      : _(
          '${keyShift(a.shift)} söylenirse ulaşamayan ${a.unableNow} kişiden ${a.unableThen} kişiye iner.',
          '${keyShift(a.shift)}: ${a.unableThen} instead of ${a.unableNow} miss a note.',
        );
  String get keyTry => _('Bu tonda bak', 'Look at this key');
  String reachLine(int midi, bool high, int n, int of) => high
      ? _(
          'En tiz ${note(midi)}: $n / $of kişi ulaşıyor',
          'Highest ${note(midi)}: $n of $of reach it',
        )
      : _(
          'En pes ${note(midi)}: $n / $of kişi ulaşıyor',
          'Lowest ${note(midi)}: $n of $of reach it',
        );
  String unknownRanges(int n) => _(
    '$n kişinin aralığı bilinmiyor',
    n == 1 ? '1 range is not known' : '$n ranges are not known',
  );
  String partSpan(int low, int high) =>
      _('Eserde ${span(low, high)}', 'In the piece ${span(low, high)}');
  String get noSingersInPart =>
      _('Bu partide korist yok', 'Nobody sings this part');
  String notReaching(String names) =>
      _('Ulaşamayan: $names', 'Out of reach for: $names');
  String couldHelp(String names) =>
      _('Destek olabilir: $names', 'Could help: $names');
  String get hardSpots => _('Zor yerler', 'Hard spots');
  String get noHardSpots =>
      _('Bu partide zor yer bulunmadı', 'No hard spots found');
  String bars(int from, int to) => from == to
      ? _('Ölçü $from', 'Bar $from')
      : _('Ölçü $from–$to', 'Bars $from–$to');
  String showAll(int n) => _('$n yerin hepsini göster', 'Show all $n');
  String sign(HardSign s) => switch (s.reason) {
    HardReason.outOfReach =>
      s.amount == 0
          ? _(
              '${note(s.key!)} partinin alışılmış notalarının dışında',
              '${note(s.key!)} is outside the part\'s usual notes',
            )
          : _(
              '${note(s.key!)} notasına ${s.amount} kişi ulaşamıyor',
              '${s.amount} cannot reach ${note(s.key!)}',
            ),
    HardReason.edge => _(
      '${note(s.key!)} ${s.amount} kişinin sınırında',
      '${note(s.key!)} is at the limit for ${s.amount}',
    ),
    HardReason.leap =>
      s.amount > 0
          ? _(
              '${s.amount} yarım ses yukarı atlama',
              'leap up ${s.amount} semitones',
            )
          : _(
              '${-s.amount} yarım ses aşağı atlama',
              'leap down ${-s.amount} semitones',
            ),
    HardReason.tritone => _('üç tam ses atlama', 'tritone step'),
    HardReason.longPhrase => _(
      '${s.amount} saniye boyunca es yok',
      '${s.amount} seconds without a rest',
    ),
    HardReason.fast => _(
      'saniyede ${s.amount} nota',
      '${s.amount} notes a second',
    ),
    HardReason.rub => _(
      '${partName(s.other!)} ile yarım ses sürtünme',
      'a semitone against ${partName(s.other!)}',
    ),
    HardReason.blindEntry => _(
      '${note(s.key!)} girişi önceden duyulmuyor',
      'entry on ${note(s.key!)} is not heard before',
    ),
    HardReason.divided => _(
      'parti ${s.amount} kişiyle bölünüyor',
      'the part divides with ${s.amount}',
    ),
  };
  String get madeUpChoir => _('Yapay sesle dinle', 'Listen to a made-up choir');
  String get listenMore => _('Partileri seç', 'Choose the parts');
  String get listenHelp => _(
    'Telefon, koristlerinin sayısıyla "a" söyler. Notaya ulaşamayan korist orada susar. Gerçek insan sesi değildir, söz yoktur.',
    'The phone sings "a" with as many voices as you have. A singer who does not reach a note is silent there. Not human voices, no words.',
  );
  String get listenPlay => _('Dinle', 'Play');
  String get listenPause => _('Duraklat', 'Pause');
  String get wholePiece => _('Bütün eser', 'The whole piece');
  String get listenFailed =>
      _('Ses hazırlanamadı.', 'The sound could not be made.');
  String get listenTooLong =>
      _('Eser bunun için çok uzun.', 'The piece is too long for this.');
  String get fitLimits => _(
    'Kurallar taslaktır, eğitimci onayı yoktur. Söz, dil ve ses rengi hesaba katılmaz.',
    'The rules are drafts without an educator\'s approval. Words, language and tone are not counted.',
  );
}
