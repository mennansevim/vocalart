import '../../../domain/lang.dart';

/// The two people the learner sings for. Both are fictional.
enum Juror {
  /// Welcomes, takes notes, listens to the piece.
  greeter('A'),

  /// Sits at the piano and asks.
  pianist('P');

  const Juror(this.code);

  /// First letter of this juror's clip names.
  final String code;

  String get title => switch (this) {
    greeter => tr('Karşılayan üye', 'Welcoming juror'),
    pianist => tr('Piyanodaki üye', 'Juror at the piano'),
  };
}

/// What the jury says. The Turkish words were approved by the user on
/// 2026-12-25 and are not to be reworded; their source is
/// `design-exports/juri-sinavi-2026-12-25/metin.js` (`jury_steps_test`
/// compares the two). The English ones are drafts. [clip] names the video
/// that will carry the line one day.
///
/// The neutral lines A05b and A06b are not used, and P11–P13 wait for the
/// two, three and four-note piano recordings.
enum JuryLine {
  a01(
    'A01-karsilama',
    'Merhaba, hoş geldin. Adını alalım.',
    'Hello, welcome. Your name, please.',
  ),
  a02(
    'A02-siralama',
    'Teşekkürler. Önce piyanodan sesler duyacaksın, sonra bir ezgi ve ritim.',
    'Thank you. First you will hear notes from the piano, then a melody and '
        'a rhythm.',
  ),
  a03(
    'A03-eser-haberi',
    'En sonda hazırladığın eseri dinleyeceğiz.',
    'At the end we will listen to the piece you prepared.',
  ),
  a04(
    'A04-rahatla',
    'Acelemiz yok. Rahat bir duruş al, hazır olunca başlayalım.',
    'There is no hurry. Stand comfortably; we start when you are ready.',
  ),
  a05(
    'A05-ezgiye-gecis',
    'Güzel, devam ediyoruz. Bir nefes al, sırada ezgi var.',
    'Good, let us go on. Take a breath; the melody is next.',
  ),
  a06(
    'A06-esere-gecis',
    'Güzel, işitme bölümü bitti. Şimdi eserini dinleyelim. Ne söyleyeceksin?',
    'Good, the listening part is over. Now your piece. What will you sing?',
  ),
  a07(
    'A07-esere-basla',
    'Teşekkürler. Hazır olunca başla.',
    'Thank you. Begin when you are ready.',
  ),
  a08(
    'A08-eser-yeterli',
    'Teşekkürler, bu kadarı yeterli.',
    'Thank you, that is enough.',
  ),
  a09('A09-eser-bitti', 'Teşekkür ederiz.', 'Thank you.'),
  a10(
    'A10-kapanis',
    'Teşekkür ederiz, sınavın bitti. Geçmiş olsun.',
    'Thank you, your exam is over. Well done for getting through it.',
  ),
  p01(
    'P01-tek-ses',
    'Tek seslerle başlıyorum. Ses bitince “na” ile söyle.',
    'I will start with single notes. When the note ends, sing it on “na”.',
  ),
  p02('P02-ikincisi', 'İkincisi.', 'The second one.'),
  p03('P03-sonuncusu', 'Ve sonuncusu.', 'And the last one.'),
  p04(
    'P04-tekrar',
    'Tabii, bir kez daha çalıyorum.',
    'Of course, I will play it once more.',
  ),
  p05(
    'P05-ezgi',
    'Kısa bir ezgi çalacağım. Sonuna kadar dinle, sonra söyle.',
    'I will play a short melody. Listen to the end, then sing it.',
  ),
  p06(
    'P06-ritim',
    'Şimdi ritim. Dinle, sonra alkışla.',
    'Now a rhythm. Listen, then clap it.',
  ),
  p07(
    'P07-aksak',
    'Bu aksak, beş sekizlik. Dinle, sonra alkışla.',
    'This one is uneven, in five-eight. Listen, then clap it.',
  ),
  p08(
    'P08-ses-alistirmasi',
    'Şimdi kısa bir ses alıştırması. Beş ses çıkıp ineceğiz, benden sonra '
        'söyle.',
    'Now a short vocal exercise. We go up five notes and back down; sing it '
        'after me.',
  ),
  p09('P09-yarim-ses', 'Yarım ses yukarıdan.', 'A semitone higher.'),
  p10(
    'P10-daha-pesten',
    'Eserinin başını bir de daha pesten söyler misin? Rahat ettiğin yerden '
        'başla.',
    'Would you sing the start of your piece again, lower? Begin where it is '
        'comfortable.',
  );

  const JuryLine(this.clip, this.wordsTr, this.wordsEn);
  final String clip;
  final String wordsTr, wordsEn;

  String get words => tr(wordsTr, wordsEn);
  Juror get speaker =>
      clip.startsWith(Juror.greeter.code) ? Juror.greeter : Juror.pianist;

  /// How long the words stay up while there is no clip to speak them.
  Duration get reading => Duration(milliseconds: 1100 + words.length * 80);
}
