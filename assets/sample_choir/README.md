# Örnek koronun yüzleri ve notaları (KORO-ORNEK-01)

## Yüzler

18 portre, `lib/choir/app/sample_choir.dart` içindeki uydurma koristler için.
Gerçek kişilerin fotoğrafı değildir: 2027-01-01'de Canva'nın görsel
üreticisiyle iki tablo olarak üretildi (tarif: kurgusal yetişkinler, kimseye
benzemesin), sonra tek tek kesildi. Kullanıcının fotoğrafı ya da adı
kullanılmadı.

- `w01`–`w11`: sopranolar ve altolar, listedeki sırayla.
- `m01`–`m07`: tenorlar ve baslar, listedeki sırayla.
- 480×480 JPEG. Canva'daki kaynak sayfa: "Vocalart örnek koro portreleri".

Mağaza yayınından önce Canva'nın yapay zekâ görselleri için kullanım
koşullarına bakılmalı.

## Notalar

`chorale.pdf`, `concert.pdf`, `lullaby.pdf`: bu örnek için yazılan üç eserin
dört sesli partisyonu. Notalar MIDI ile aynı kaynaktan gelir
(`lib/choir/midi/sample_music.dart`). Eser değişirse:

1. `dart tool/sample_choir/write_scores.dart` MusicXML dosyalarını yazar.
2. Her biri MuseScore 4 ile basılır: `mscore -o assets/sample_choir/chorale.pdf
   tool/sample_choir/chorale.musicxml`.

Parti kayıtları dosya olarak saklanmaz; örnek açılırken uygulamanın yapay "a"
sesiyle MIDI'den üretilir.
