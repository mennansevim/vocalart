// Jürinin bütün sözleri ve klip adları burada. Prova da klip listesi de bu dosyayı okur.
// Dosya adı = klip adı: klipler/A01-karsilama.mp4. Yoksa yer tutucu görünür.
const SOZ = {
  // A: karşılayan üye
  'A01-karsilama': 'Merhaba, hoş geldiniz. Sesinizi ve ses sınırlarınızı daha iyi tanımak için kısa bir ses testi yapacağız.',
  'A01b-adiniz': 'Sizi tanıyabilir miyiz? Adınız nedir?',
  'A02-siralama': 'Teşekkür ederiz. Önce piyanodan sesler duyacaksınız, ardından bir ezgi ve ritimler gelecek.',
  'A03-eser-haberi': 'Son olarak hazırladığınız eseri dinleyeceğiz.',
  'A04-rahatla': 'Acelemiz yok. Rahat bir duruş alın, hazır olduğunuzda başlayalım.',
  'A05-ezgiye-gecis': 'Teşekkürler. Bir nefes alın lütfen, şimdi ezgiye geçiyoruz.',
  'A06-esere-gecis': 'Teşekkürler, işitme bölümünü tamamladık. Bize hangi eseri seslendireceksiniz?',
  'A07-esere-basla': 'Teşekkürler. Hazır olduğunuzda başlayabilirsiniz.',
  'A08-eser-yeterli': 'Teşekkür ederiz, bu kadarı yeterli.',
  'A09-eser-bitti': 'Teşekkür ederiz.',
  'A10-kapanis': 'Sınavınız tamamlandı. Katıldığınız için teşekkür ederiz, geçmiş olsun.',
  // P: piyanodaki üye
  'P01-tek-ses': 'Tek seslerle başlıyoruz. Ses bitince “na” hecesiyle tekrarlayın lütfen.',
  'P02-ikincisi': 'Şimdi ikinci ses.',
  'P03-sonuncusu': 'Ve son ses.',
  'P04-tekrar': 'Elbette, bir kez daha çalıyorum.',
  'P05-ezgi': 'Şimdi kısa bir ezgi çalacağım. Sonuna kadar dinleyin, ardından aynısını söyleyin lütfen.',
  'P06-ritim': 'Şimdi bir ritim. Önce dinleyin, sonra alkışla aynısını yapın.',
  'P07-aksak': 'Bu ritim aksak, beş sekizlik. Önce dinleyin, sonra alkışla aynısını yapın.',
  'P08-ses-alistirmasi': 'Şimdi kısa bir ses alıştırması yapacağız. Beş ses çıkıp ineceğiz, benden sonra tekrarlayın lütfen.',
  'P09-yarim-ses': 'Şimdi yarım ses yukarıdan.',
  'P10-daha-pesten': 'Eserinizin başını bir de daha pesten söyler misiniz? Rahat ettiğiniz yerden başlayabilirsiniz.',
  'P11-iki-ses': 'Şimdi iki sesi birlikte çalacağım. Önce kalın olanı, sonra ince olanı söyleyin lütfen.',
  'P12-uc-ses': 'Şimdi üç ses. Yine kalından inceye doğru söyleyin lütfen.',
  'P13-dort-ses': 'Son olarak dört ses. Aynı şekilde, kalından inceye doğru ilerleyeceğiz.',
};
// Piyano kayıtları gelene kadar provada kullanılmayanlar.
const SONRA = ['P11-iki-ses', 'P12-uc-ses', 'P13-dort-ses'];

// Sessiz bekleme döngüleri.
const DONGU = {
  'A-dinliyor': ['Seni dinliyor'],
  'A-yaziyor': ['Not alıyor'],
  'P-dinliyor': ['Seni dinliyor'],
  'P-caliyor': ['Tuşlara bakıp çalıyor'],
};

const KISI = { A: { ad: 'Karşılayan üye' }, P: { ad: 'Piyanodaki üye' } };

const sozSuresi = (id) => Math.round((SOZ[id].length / 14 + .7) * 10) / 10; // saniye, yer tutucu için tahmin
// Görüntü, yüz ve ses tarifleri ile hazır istemler: istemler.js
