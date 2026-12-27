// Jürinin bütün sözleri ve klip adları burada. Prova da klip listesi de bu dosyayı okur.
// Dosya adı = klip adı: klipler/A01-karsilama.mp4. Yoksa yer tutucu görünür.
const SOZ = {
  // A: karşılayan üye
  'A01-karsilama': 'Merhaba, hoş geldin. Adını alalım.',
  'A02-siralama': 'Teşekkürler. Önce piyanodan sesler duyacaksın, sonra bir ezgi ve ritim.',
  'A03-eser-haberi': 'En sonda hazırladığın eseri dinleyeceğiz.',
  'A04-rahatla': 'Acelemiz yok. Rahat bir duruş al, hazır olunca başlayalım.',
  'A05-ezgiye-gecis': 'Güzel, devam ediyoruz. Bir nefes al, sırada ezgi var.',
  'A05b-ezgiye-gecis-notr': 'Bu bölüm bitti. Bir nefes al, sırada ezgi var.',
  'A06-esere-gecis': 'Güzel, işitme bölümü bitti. Şimdi eserini dinleyelim. Ne söyleyeceksin?',
  'A06b-esere-gecis-notr': 'İşitme bölümü bitti. Şimdi eserini dinleyelim. Ne söyleyeceksin?',
  'A07-esere-basla': 'Teşekkürler. Hazır olunca başla.',
  'A08-eser-yeterli': 'Teşekkürler, bu kadarı yeterli.',
  'A09-eser-bitti': 'Teşekkür ederiz.',
  'A10-kapanis': 'Teşekkür ederiz, sınavın bitti. Geçmiş olsun.',
  // P: piyanodaki üye
  'P01-tek-ses': 'Tek seslerle başlıyorum. Ses bitince “na” ile söyle.',
  'P02-ikincisi': 'İkincisi.',
  'P03-sonuncusu': 'Ve sonuncusu.',
  'P04-tekrar': 'Tabii, bir kez daha çalıyorum.',
  'P05-ezgi': 'Kısa bir ezgi çalacağım. Sonuna kadar dinle, sonra söyle.',
  'P06-ritim': 'Şimdi ritim. Dinle, sonra alkışla.',
  'P07-aksak': 'Bu aksak, beş sekizlik. Dinle, sonra alkışla.',
  'P08-ses-alistirmasi': 'Şimdi kısa bir ses alıştırması. Beş ses çıkıp ineceğiz, benden sonra söyle.',
  'P09-yarim-ses': 'Yarım ses yukarıdan.',
  'P10-daha-pesten': 'Eserinin başını bir de daha pesten söyler misin? Rahat ettiğin yerden başla.',
  'P11-iki-ses': 'Şimdi iki ses birlikte. Önce kalın olanı söyle.',
  'P12-uc-ses': 'Üç ses. Yine kalından inceye.',
  'P13-dort-ses': 'Son olarak dört ses.',
};
// Piyano kayıtları gelene kadar provada kullanılmayanlar.
const SONRA = ['P11-iki-ses', 'P12-uc-ses', 'P13-dort-ses'];

// Sessiz bekleme döngüleri.
const DONGU = {
  'A-dinliyor': ['Seni dinliyor'],
  'A-yaziyor': ['Not alıyor'],
  'P-dinliyor': ['Seni dinliyor'],
};

const KISI = { A: { ad: 'Karşılayan üye' }, P: { ad: 'Piyanodaki üye' } };

const sozSuresi = (id) => Math.round((SOZ[id].length / 14 + .7) * 10) / 10; // saniye, yer tutucu için tahmin
// Görüntü, yüz ve ses tarifleri ile hazır istemler: istemler.js
