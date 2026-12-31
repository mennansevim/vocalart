import '../../../domain/lang.dart';

/// The two people the learner sings for. Both are fictional.
enum Juror {
  /// Welcomes, takes notes, listens to the piece.
  greeter('A'),

  /// Sits at the piano and asks.
  pianist('P');

  const Juror(this.code);

  /// First letter of this juror's clip names. What the pianist says between
  /// the questions starts with a Y; what the welcoming juror says while the
  /// pianist is on the screen starts with an S.
  final String code;

  String get title => switch (this) {
    greeter => tr('Karşılayan üye', 'Welcoming juror'),
    pianist => tr('Piyanodaki üye', 'Juror at the piano'),
  };
}

/// What the jury says, friendly and in "sen". The Turkish words are the ones
/// spoken in the clips and are not to be reworded; their source is
/// `design-exports/juri-sinavi-2026-12-25/metin2.js` (`jury_steps_test`
/// compares the two). The English ones are drafts, shown as subtitles: the
/// clips speak Turkish. [clip] names the film in `assets/jury`.
///
/// P11–P13 wait for the two, three and four-note piano recordings. P09 ("a
/// semitone higher") belonged to the five-note exercise the exam had before.
enum JuryLine {
  a01(
    'A01-karsilama',
    'Merhaba, hoş geldin! Bugün seninle tanışacağımız için çok mutluyuz. Sesini ve ses sınırlarını tanımak için kısa bir ses testi yapacağız.',
    'Hello, welcome! We are so happy to meet you today. We will do a short voice test, to get to know your voice and its limits.',
  ),
  a01b(
    'A01b-adiniz',
    'Önce tanışalım, adın ne?',
    'Let us get to know each other first: what is your name?',
  ),
  a02(
    'A02-siralama',
    'Çok memnun olduk! Önce piyanodan sesler duyacaksın, ardından bir ezgi ve ritimler gelecek.',
    'Very nice to meet you! First you will hear notes from the piano, then a melody and rhythms will follow.',
  ),
  a03(
    'A03-eser-haberi',
    'Son olarak da hazırladığın eseri dinleyeceğiz, merakla bekliyoruz.',
    'At the end we will listen to the piece you have prepared; we are looking forward to it.',
  ),
  a04(
    'A04-rahatla',
    'Hiç acelemiz yok. Omuzlarını bırak, rahatla, hazır olunca başlayalım.',
    'There is no hurry at all. Let your shoulders go and relax; we will start when you are ready.',
  ),
  a05(
    'A05-ezgiye-gecis',
    'Teşekkürler! Rahat bir nefes al, sırada ezgi var.',
    'Thank you! Take an easy breath, the melody is next.',
  ),
  a06(
    'A06-esere-gecis',
    'Teşekkürler, işitme bölümü bitti! Şimdi sıra senin eserinde. Bize ne söyleyeceksin?',
    'Thank you, the listening part is over! Now it is time for your piece. What will you sing for us?',
  ),
  a07(
    'A07-esere-basla',
    'Teşekkürler! Sahne senin, hazır olunca başla.',
    'Thank you! The stage is yours, begin when you are ready.',
  ),
  a08(
    'A08-eser-yeterli',
    'Teşekkür ederiz! Burada durabiliriz, bu kadarı yeterli.',
    'Thank you! We can stop here, that is enough.',
  ),
  a09('A09-eser-bitti', 'Çok teşekkür ederiz!', 'Thank you very much!'),
  a10(
    'A10-kapanis',
    'Ve bitti! Bizimle olduğun için çok teşekkürler. Geçmiş olsun, kendine iyi bak!',
    'And that is it! Thank you so much for being with us. Well done for getting through it, take care!',
  ),
  p01(
    'P01-tek-ses',
    'Selam! Tek seslerle başlıyoruz. Ses bitince “na” hecesiyle tekrarlayabilirsin, olur mu?',
    'Hi! We are starting with single notes. When the note ends you can repeat it on “na”, all right?',
  ),
  p02(
    'P02-ikincisi',
    'Hadi, ikinci sese geçelim.',
    'Come on, let us move to the second note.',
  ),
  p03('P03-sonuncusu', 'Ve son ses geliyor.', 'And here comes the last note.'),
  p04(
    'P04-tekrar',
    'Tabii ki, hemen bir daha çalıyorum.',
    'Of course, I am playing it once more right away.',
  ),
  p05(
    'P05-ezgi',
    'Şimdi kısa bir ezgi çalacağım. Sonuna kadar dinle, ardından aynısını sen söyle.',
    'Now I will play a short melody. Listen to the end, then sing the same yourself.',
  ),
  p06(
    'P06-ritim',
    'Sıra ritimde! Önce dinle, sonra alkışla aynısını yap.',
    'Rhythm is next! Listen first, then clap the same.',
  ),
  p07(
    'P07-aksak',
    'Bu seferki aksak bir ritim, beş sekizlik. Yine önce dinle, sonra alkışla aynısını yap.',
    'This one is an uneven rhythm, in five-eight. Again listen first, then clap the same.',
  ),
  p08(
    'P08-ses-alistirmasi',
    'Şimdi birlikte küçük bir ses alıştırması yapalım.',
    'Now let us do a little vocal exercise together.',
  ),

  /// How the vocal range is found, before its first note.
  p14(
    'P14-ses-araligi',
    'Ses aralığını, sırayla vereceğim notalarla ölçeceğiz. Her birini dinle, sonra “na” hecesiyle aynısını söyle.',
    'We will measure your vocal range with notes I give you in order. Listen to each one, then sing the same on “na”.',
  ),
  p15(
    'P15-adim-adim',
    'Önce başlangıç notasından adım adım yukarı çıkacağız. Sonra aynı notaya dönüp bu kez adım adım aşağı ineceğiz.',
    'First we will go up step by step from the starting note. Then we will come back to the same note and go down step by step.',
  ),
  p16(
    'P16-ekranda-gor',
    'Söylediğin notayı ekranda göreceksin. Zorlandığın yerde dur, kendini zorlama.',
    'You will see the note you sing on the screen. Stop where it gets hard, do not strain.',
  ),
  p10(
    'P10-daha-pesten',
    'Eserinin başını bir de daha pesten söyler misin? Sana rahat gelen yerden başlayabilirsin.',
    'Would you sing the start of your piece once more, lower? You can begin where it is comfortable for you.',
  ),

  /// Said when the claps had nothing to do with the rhythm.
  y07(
    'Y07-pek-olmadi',
    'Pek olmadı sanki. Bir daha dinleyelim mi?',
    'That was not quite it. Shall we listen once more?',
  ),

  /// Said when asking again twice did not help.
  y14('Y14-olsun-devam', 'Olsun, devam edelim.', 'Never mind, let us go on.'),

  /// Said when no answer was heard.
  y15(
    'Y15-duyamadim',
    'Seni tam duyamadım. Bir daha söyler misin?',
    'I could not quite hear you. Would you do it once more?',
  ),

  /// Said at once when all of an answer was right, see [praises].
  s01('S01-evet-guzel', 'Evet, güzel!', 'Yes, lovely!'),
  s02('S02-iste-bu', 'İşte bu!', 'That is it!'),
  s03('S03-harika', 'Harika!', 'Wonderful!'),
  s04('S04-cok-basarili', 'Çok başarılı!', 'Very well done!'),
  s05('S05-tam-yerinde', 'Evet, tam yerinde!', 'Yes, spot on!'),
  s06('S06-cok-guzel-oldu', 'Çok güzel oldu!', 'That was lovely!'),

  /// Said when the learner has sung for the last time.
  s07(
    'S07-agzina-saglik',
    'Ağzına sağlık, çok teşekkürler!',
    'Beautifully sung, thank you so much!',
  ),

  /// Said before the second and the third melody or rhythm.
  s08(
    'S08-daha-uzunu',
    'Şimdi biraz daha uzunu geliyor.',
    'Now a slightly longer one is coming.',
  ),
  s09(
    'S09-en-uzunu',
    'Ve en uzunu. Dikkatle dinle.',
    'And the longest one. Listen carefully.',
  );

  const JuryLine(this.clip, this.wordsTr, this.wordsEn);
  final String clip;
  final String wordsTr, wordsEn;

  String get words => tr(wordsTr, wordsEn);

  /// Whose voice it is, and who is seen meanwhile: the pianist nods or
  /// listens, mouth closed, while the other one speaks beside him.
  Juror get speaker => clip.startsWith('A') || clip.startsWith('S')
      ? Juror.greeter
      : Juror.pianist;
  Juror get seen => clip.startsWith('A') ? Juror.greeter : Juror.pianist;

  /// Only ever said to an answer that was right from start to end.
  static const praises = [s01, s02, s03, s04, s05, s06];

  /// How long the words stay up when no clip speaks them.
  Duration get reading => Duration(milliseconds: 1100 + words.length * 80);
}
