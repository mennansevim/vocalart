# 2. jüri: genç ikili

Kullanıcı isteği, 29 Aralık 2026: 25 yaşlarında iki kişi; 1. jüriden daha enerjik, daha cana yakın, daha sıcak.
1. jüri (`metin.js`, Perihan ve Pehlevan) olduğu gibi kalır. Sınavın sırası, soruları ve kuralları aynıdır;
yalnız kişiler, sözler ve konuşma tarzı değişir. Klip adları 1. jüriyle aynı, başında `J2-` var (`J2-A01-karsilama`).

## Tarz

- "Sen" der. Uygulamanın kendi yazıları da böyle.
- Kısa, canlı cümleler; konuşurken gülümser. Reklam ya da çocuk programı gibi değil, hevesli bir müzisyen arkadaş gibi.
- **29 Aralık 2026 akşamı değişti (kullanıcı isteği):** baştan sona doğru *ölçülen* cevaba hemen kısa bir övgü söylenir (S01–S06). Yanlış, kısmen
  doğru ya da ölçülemeyen cevapta söz yok. Aşağıdaki kural, cevaptan bağımsız söylenen sözler için sürer.
- Sıcaklık karşılamada, teşekkürde ve "acele yok" sözlerinde. **Cevaba övgü yok** ("harika", "çok iyi", "bravo"):
  bu sözler cevap ne olursa olsun aynı söylenir, övgü yanlış cevapta yanıltır.
- Cevabı dinlerken yüz 1. jürideki kadar tarafsızdır. Gülümseme konuşurken var, cevaptan hemen sonra yok.

## Kişiler

**Kadın (A): 25 yaşında, şan bölümünden yeni mezun, gençlik korosu çalıştırıyor.** Güler yüzlü, hızlı düşünen, rahat.

```text
A fictional Turkish woman aged 25, a recent voice graduate who leads a youth choir. Shoulder-length wavy dark brown hair, light natural make-up, bright friendly eyes, a soft sage-green knit top, small plain earrings. Relaxed upright posture, open shoulders, lively and approachable. Clearly an adult. Does not resemble any real or famous person. She sits behind a plain light wooden table with a few sheets of paper in front of her. NEUTRAL POSE: seated upright, head level, looking straight into the lens, mouth closed, relaxed and friendly with a hint of warmth in the eyes. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.
```

Sesi:

```text
A Turkish woman aged 25, a young voice teacher. Bright, warm, medium-high voice with a natural smile in it. Standard Istanbul Turkish, clear and conversational, a little quicker than average, lively melody. Friendly and genuine, never childish, never theatrical, never like an advertisement. Clean studio recording, no room echo.
```

**Erkek (P): 25 yaşında, piyanist, koro provalarında eşlik ediyor.** Neşeli, rahat, yardımsever.

```text
A fictional Turkish man aged 25, a pianist who accompanies choir rehearsals. Short curly dark hair, light stubble, open friendly face, plain white T-shirt under an unbuttoned mustard overshirt, no jewellery. Relaxed shoulders, lively and kind eyes. Clearly an adult. Does not resemble any real or famous person. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely. NEUTRAL POSE: seated upright, head level, looking over the music stand straight into the lens, mouth closed, relaxed and friendly with a hint of warmth in the eyes.
```

Sesi:

```text
A Turkish man aged 25, a young pianist. Warm, light medium voice, relaxed and upbeat, a smile in it. Standard Istanbul Turkish, clear and conversational, natural rhythm. Friendly and genuine, never childish, never theatrical, never like an advertisement. Clean studio recording, no room echo.
```

**Seçilen sesler (kullanıcı, 29 Aralık 2026, ElevenLabs):** kadın Gökçe Deniz `oPC5I9GKjMReiaM29gjY`, erkek Kaya
`Vv1QW9Yx3WB2mLKFmyZG`. Araya giren sözleri de Kaya söyler. Sözlerin makine okur hâli: `metin2.js`.

Oda, kadraj, ışık ve olumsuz istem 1. jüriyle aynı (`ISTEMLER.md`); böylece uygulamada aynı yere oturur.

**Portreler (kullanıcı, 29 Aralık 2026):** `klipler2/A.png` (kızıl kısa saç, kobalt ceket) ve `klipler2/P.png` (bej kazak,
açık mavi yaka, siyah piyano), 941 × 1672. Yukarıdaki portre istemlerinin yerine geçer. Kadın masada oturur, erkek
piyanonun arkasında; eller ve tuşlar görünmez. Erkeğin masadaki ilk portresi `klipler2/P-masada-eski.png`, kullanılmıyor.

**Video bütçesi (tahmin, saniyesi 303 kredi):** 42 söz 54.237 kredi. ElevenLabs MCP indirimi (%50, 31 Aralık 2026'ya kadar) kişi
başına yalnız ilk 10 videoda geçerli; en uzun 10 sözde kullanılırsa toplam 43.329. A ve P sözleri (24) indirimle 28.179,
Y sözleri (18) tam fiyatla 15.150. Metehan hesabında 29.875 kredi vardı.

**Deneme (29 Aralık 2026):** Metehan hesabı MCP'ye bağlandı. A01b (1. okunuş) MCP'den 454 krediye üretildi, yani indirim çalışıyor;
fiyat sorgusu ise indirimi göstermiyor. P02 (1. okunuş, 1,98 sn) sitede 606 kredi. Kalan 28.815 kredi, 9 indirimli hak. Kalan 22
soru ve karşılama videosu, 9 hak en pahalı sözlerde kullanılırsa okunuşa göre 24.846–26.361 kredi. İki videoda da ağız ilk karede
hafif açık, sonda kapalı; ses eşleşmesi dinlenmedi. Kayıtlar `okuyuslar2/`, kesilmişleri `sesler2/`, seçim sayfası
`okuyuslar2.html`, betikler `sirala2.py` ve `sec2.py`. Dosyalar siteden yüklenince MCP kitaplığında da çıkıyor; akış
"Vocalart 2. jüri" (`A2GOBCqlesyAG0jjAven`).

**Kaya daha sakin (kullanıcı isteği):** "biraz hareketli, daha profesyonel olsun". P02 sakin hareket istemiyle yeniden üretildi (606
kredi, kalan 28.209). Başın yana yatması kalktı; ortada kısa bir baş eğme ve geniş gülümseme sürüyor. Sürerse sıradaki çare
portrede daha hafif gülümseme. Yüklenecek kısaltılmış sesler `yukle2/` (`yukle2.py`).

**Kadının 11 videosu hazır (29 Aralık 2026):** A01b ilk okunuş, öteki 10'u ikinci okunuş. A01, A02, A04, A06, A10 MCP'den yarı
fiyatına (5.302), A03, A05, A07, A08, A09 siteden (5.757); toplam 11.059 kredi. Kalan 17.150 kredi, 4 indirimli hak.
Karelerde yüz, kıyafet ve ışık sabit, son karede ağız kapalı; çoğunda ilk karede ağız hafif açık. Ses eşleşmesi dinlenmedi,
videolar indirilmedi.

**Kaya'nın "çalıyor" klibi (ilk deneme kullanılamaz):** sessiz, 5 sn, Seedance 1 Pro 720p, portre hem ilk hem son kare; 1.560 kredi,
kalan 15.590. Hareket istendiği gibi (başını tuşlara indiriyor, sonda kameraya dönüyor) ama video yatay çıktı, baş kesik. Sitede 9:16
seçilmişti; portre yüklenince ayar "Start frame" oldu ve üretimden önce yeniden bakılmadı.

**"Çalıyor" klibi hazır:** aynı istem ve portreyle MCP'den yeniden üretildi (akışta "P-caliyor" düğümü, kamera sabit, 704×1248,
5,04 sn, 780 kredi). Yaklaşık 0,7 sn'de bakış iniyor, 4,3–4,7 sn arasında kameraya dönüyor; dudaklar kapalı, el görünmüyor, hafif gülümseme
kalıyor. İndirilmedi.

**Kaya'nın konuşmaları hazır, P12 dışında (29 Aralık 2026):** 11 video sakin istemle, ilk okunuşlarla: P07, P08, P01 MCP'den yarı fiyatına
(3.029), öteki sekizi siteden (11.211); toplam 14.240 kredi. Kalan 570 kredi, indirimli hak kalmadı. Süreler ses dosyalarıyla uyuşuyor,
baş çoğunlukla dik, son karede ağız kapalı; kaşlar ara ara kalkıyor, P03 ve P04'te kısa bir baş eğme var. Ses eşleşmesi
dinlenmedi, videolar indirilmedi. P12 (1.515) piyano kayıtlarını beklediği için 28 Ocak 2027'deki kredi yenilenmesine kaldı.

| Klip | Üretim kimliği | Klip | Üretim kimliği |
|---|---|---|---|
| A01b | `lywjxs8P3JPrgIgDSrtE` | P01 | `j8MjchwUwegDsnnMv44x` |
| A01 | `FPKPWjQybhF93veMN9Ph` | P02 | `zXQXN7lz2l4TEoSdrW8D` |
| A02 | `0ZzThsghoC0M4kpNISkd` | P03 | `ZMxiJVCzEDTDCkEwZ9NT` |
| A03 | `QjzFKgODTvb9xwL3VBZv` | P04 | `WTd9pi7ylO2dvyyXuioZ` |
| A04 | `iO1iGLx4BC8pbdiQ3efY` | P05 | `iz0mkerhFx88FOq6TXze` |
| A05 | `fMlCB0OqXybIwOds4P7U` | P06 | `GwFWkyY629WBIkK0VDP3` |
| A06 | `n47QYQh4ZAdoPg6rBwHs` | P07 | `vGsc8DudrlhC6aLdjq7g` |
| A07 | `oheIA1oevhWoiI6aTotQ` | P08 | `8LuSpdqCbPdOUgDxWgKH` |
| A08 | `aIC3F4vJIYGUgiufs0DP` | P09 | `BtDWv3BvN3BcA5U9ztCi` |
| A09 | `M7yOZRWwgGYd7J4t0uu1` | P10 | `VB2ELoQoK0CYd6Rygmen` |
| A10 | `IWxP3MElTjVWlcukcC8M` | P11 | `l0sC22uafB5yuoYd3DK3` |
| P-caliyor | `hxrMLoSEEoeGBProq008` | P13 | `S4fZum74ifczUFhda3Mp` |

**24 video indirildi (29 Aralık 2026, kullanıcı onayıyla):** `klipler2/J2-*.mp4`, toplam 260 MB; 23 konuşma 1080×1920, piyano klibi
704×1248. Hepsi baştan sona hatasız çözülüyor, süreler ses dosyalarıyla uyuşuyor. İlk (hareketli) P02 ve yatay çıkan piyano klibi
alınmadı. Prova: `index.html?juri=2`; dinleme klipleri olmadığı için dinlerken portre durur, P11 ve P13 provada sorulmaz. Dudak ile sesin uyumu
henüz dinlenmedi. Videolar git'e eklenmedi.

**Kullanıcının ilk izleme notları (29 Aralık 2026), provada ve uygulamada:**

- "Nota basıldıktan sonra piyanoya bakıyor." Klipte bakış 0,7. saniyede iniyor, ses 0,15'te başlıyordu. Artık ses, klip 1,15. saniyeye
  gelince başlar. Yavaşlatma beğenilmedi: klip hep normal hızda oynar, ses uzunsa 2,9. saniyede donar ve ses biterken aynı
  kareden sürer (`BAKIS`, `klip.js`). Yeni video gerekmedi.
- Konuşan kişi büyür: "Eşit", "%30 büyük" (65/35) ya da "Tam ekran" (varsayılan; yazı görüntünün üstünde). Kaya çalarken de büyük
  kalır, sıra öğrencideyken ikisi eşit görünür. Seçim kullanıcıda.

## Yeni çift (kullanıcı kararı, 29 Aralık 2026)

Jüri çifti Gökçe Deniz ile 1. jürinin sakallı erkeği (`klipler/P.png`, piyanonun başında). Kaya'nın 13 sözünü (P01–P13) o, **kendi sesi
Pehlevan'la** (`xaNcOz6XT53bvKHuJadT`, eleven_v4) söyler. Ayrıca kısa, orta ve uzun üç piyano klibi (4, 6, 8 sn; Seedance 1 Pro 720p
dikey, kamera sabit). MCP'ye bağlı hesap değişti: 40.000 kredi, 10 yarı fiyatlı video hakkı. Akış: `rWQESASKXUvPDban22pt`.

- Sözler ikişer okunuşla üretildi (yaklaşık 740 kredi). Seçilen okunuşlar akışta düzeylendi, başına 0,2 ve sonuna 0,3 sn sessizlik
  eklendi (saniye sınırını az aşanlarda biraz daha kısa). Kulakla onay açık.
- 16 video üretildi (15.096 kredi, kimlikleri `olgun-uretim.json`): 13 söz HeyGen Avatar 6 Turbo 1080×1920, 3 sessiz piyano klibi Seedance 1 Pro
  704×1248. Karelere bakıldı: hepsi dikey, yüz ve giysi aynı, sözler kapalı ağızla bitiyor (birkaçında ilk karede dudak hafif aralık).
- Orta klipte (6 sn) gövde sabit, bakış 0,4–4,3 sn arası tuşlarda. Kısa klipte (4 sn) baş hafif yana eğiliyor, bakış 0,3–2,0 sn arası
  tuşlarda. **Uzun klipte (8 sn) gövde sağa sola sallanıyor.** Orta ve kısada portre son kare olarak da bağlandı, klip başladığı duruşta
  biter. Öneri: uzun seslerde orta klip dondurularak kullanılır.
- İndirildi (`indirilen3/`, özgün dosyalar) ve bağlandı (`klipler3/`, `J3-` adlarıyla). Sözler Gökçe Deniz'le aynı düzeye getirildi
  (−18,8 LUFS; görüntüye dokunulmadı). Prova sayfası artık bu çiftle açılır; `?juri=2` genç ikili, `?juri=1` ilk ikili.
- Piyano klibi ses uzunluğuna göre seçilir (`CALMA`, `klip.js`): 2,5 saniyeye kadar kısa, daha uzunu orta; ses sürerse klip durgun karede
  bekler. Uzun klip bağlanmadı.
- Bütün bölümler ayrı sekmede sessiz çalıştırıldı: her sözün videosu var, notalar bakış indikten sonra başlıyor, hız hep 1, hata yok.
  Ağız ve ses uyumu ile okunuşlar için kulakla onay açık.

## Kapı açılışı

- Kullanıcı 29 Aralık 2026'da çizim kapının yerine gerçekçi bir açılış istedi; kapıda "VOCALART SALONU" yazar.
- ElevenLabs akışı `lBDXGDjuiDNp83z57iDm`: kapalı kapı `QomjAJ87uBZ1x6hEyc8T` (düğüm `zPE17lxYQDwZeUPXw0ah`), açık kapı
  `fIQj7dDllsRnN3vQv8iG` (düğüm `1HWgLvibnc2SIJEsoAOF`), video `fnVv91A7nO3JCmKWqiqa` (Seedance 1 Pro, 1080p, 4 sn, sessiz, sabit
  kamera, ilk ve son kare bağlı). Üç görsel 656, video 2.967 kredi.
- Prova sayfasında: `kapi/kapi-acilis.mp4`, ilk karesi `kapi/kapi-kapali.jpg`. "İçeri gir" ile açılır, 2,2. saniyede görüntü içeri doğru
  büyür, 3,4. saniyede sönerken jüri belirir (`KAPI`, `akis.js`). Dosya yoksa çizim kapı kalır. Üç jüri çiftinde de aynı kapı var.
- 390 ve 320 genişlikte görüldü, hata yok. Bilinen kusur: açık kapıda kolun yerdeki yansıması kalmış.

## P01'de "na" sözü

- Kullanıcı 29 Aralık 2026'da "nah" gibi duyulduğunu söyledi. Olası neden: "na" ile "hecesiyle"nin h sesi birleşiyor (kulakla doğrulanmadı).
- Pehlevan'ın sesiyle iki yeni söz, ikişer okunuş üretildi (148 kredi, akış `rWQESASKXUvPDban22pt`):
  "… Ses bitince “na” diye tekrarla, olur mu?" → `nyBmYOgoLjtasxBKuG7p`, `EnVso7bWZxyxJsnRhXQJ`;
  "… Ses bitince “naa” diyerek tekrarla, olur mu?" → `ko5pMUOphF2PuJD5Rpcm`, `b1G3brObLC96iDxi7HWC`.
- Kullanıcı bu dördünü almadı, cümleyi kendi yazdı: "Selam! Tek seslerle başlıyoruz. Ses bitince “na” hecesiyle tekrarlayabilirsin, olur mu?"
  İki okunuştan 2.'yi seçti. "Selam!" sonrasından 0,2 sn sessizlik kesildi (5,95 sn), yoksa video bir saniye daha pahalıydı.
- Video üretildi (HeyGen Avatar 6 Turbo, 1.818 kredi; ses düğümü `djOsTcXzeluYG9Xs8pyK`, video `MnJmwtq9r4ab4crlgUoT`), +4 dB ile öteki
  kliplerin düzeyine getirildi (−18,9 LUFS) ve `klipler3/J3-P01-tek-ses.mp4` yerine kondu. Ham dosya `indirilen3/P01-yeni.mp4`, eskisi `indirilen3/P01.mp4`.
  Kaya'nın klibinde eski cümle duruyor.

## P09'dan "hadi" çıkarıldı

- Kullanıcı isteğiyle `klipler3/J3-P09-yarim-ses.mp4` 2,02. saniyede (sessizlik, ağız kapalı) kesildi, sonuna 0,24 sn duruş eklendi. Söz:
  "Şimdi yarım ses yukarıdan." Özgün video `indirilen3/P09.mp4`. Kaya'nın klibinde "hadi" duruyor. Kredi harcanmadı.

## Ses algılandı göstergesi

- Prova sayfası artık gerçek mikrofonu okur (`mik.js`): yalnız sıra öğrencideyken, ses tarayıcıdan çıkmaz (cevap artık ölçülüyor, aşağıda). Ses odanın
  sessizliğinden 10 dB yüksekse dalga büyür ve "Seni duyuyorum" yazar (`ciz`, `akis.js`). Bu "ses geldi" demektir, "doğru" demek değildir.
- Yapay sinyalle denendi: sessizlik, 14 sn uzun ses, üç alkış, mikrofon kapalıyken ses, izin reddi. Gerçek mikrofon ve sesle denenmedi.
- Uygulamada aynı görünüm ve kural: `JuryWave` ve `VoiceLight` (`jury_room.dart`).

## Dinleyen jüri (iki üye de provada)

- Kullanıcı 29 Aralık 2026'da jürinin söylerken canlı dinlemesini, doğru cevapta onaylayan mimik yapmasını istedi.
- Öneri: söylerken iki üyede de yansız dinleme döngüsü (göz kırpma, nefes); cevap bitip ölçülünce doğruysa hafif gülümseme ve baş onayı.
  Yanlışta ve ölçülemeyen cevapta yansız kalır, olumsuz mimik yok. Uygulamada kararı mevcut ölçüm verir; provada düğmeyle denenir.
- Tahmin (Seedance 1 Pro, 720p, 312 kredi/sn): Gökçe Deniz denemesi, 6 sn döngü ve 4 sn onay, 3.120; iki üye 6.240.
- Akış `N2Cuf4QfrIZcjlLriZiw` (bağlı yeni hesap; eski hesabın akışları buradan açılmaz): portre `HcKjSQLXAHSm6nbcRmFl`, dinleme
  `0TAOjCNiU18MYRquR1KF` (6 sn, 1.873 kredi), onay `F6nS4Rqwm79CUbJcdwUT` (4 sn, 1.248 kredi). İlk ve son kare portre. Özgünler `indirilen3/`.
- `canli.py` ikisini işler: dinlemede sondaki ton sıçraması atıldı, sakin bölüm ileri geri uzatıldı, 10,7 sn'lik ek yeri görünmeyen döngü oldu;
  onayda baştaki bekleme kesildi (3,3 sn). Hız değişmedi, kredi harcanmadı.
- Onayda gülümseme ve tek, yavaş baş hareketi var (istemde iki kez istenmişti). Dinlemede baş eğme istenenden belirgin.
- Prova: onayı artık ölçüm verir (`tepki`, `akis.js`): bütün notalar ya da vuruşlar yerinde ve fazlası yoksa. Elle seçim yalnız mikrofon yokken geçerlidir.
- Sakallı jüri, akış `rWQESASKXUvPDban22pt`: dinleme `OB783WaVod4F49JK0vN3` (6 sn, 1.873 kredi), onay `igmzYts1mbrC8UPniUhf` (4 sn, 1.248 kredi).
  Döngü 11,9 sn ve sakin bölümden başlar: baş eğme 8. saniyeden sonra gelir, kısa cevap başı dikken biter. Onay klibi 3,6 sn, tek baş hareketi.
  Onayda dişleri görünen geniş bir gülümseme geldi; istemde kapalı dudaklı, ölçülü gülümseme istenmişti.
- İkisi aynı anda baş sallamasın diye sakallı üye 0,35 sn sonra başlar (`ONAY`, `akis.js`). Doğru cevap her soruya yaklaşık 3 sn ekler.
- Denendi: tek ses (doğru ve yanlış), ezgi, ritim, 5/8, ses genişliği; hata yok. Uygulamada değişiklik yok, telefonda denenmedi.

## Ses duyulmayınca tekrar

- Kullanıcı isteği: ses duyulmazsa jüri yeniden sorar, iki kereden sonra geçer. Cevapta ses yoksa Y15 ("Seni tam duyamadım…"), piyano yeniden
  çalar; üçüncü sessizlikte Y14 ("Olsun, devam edelim.") ve sıradaki soru.
- İki söz 29 Aralık 2026'da Pehlevan'ın sesiyle ikişer okunuş üretildi (62 kredi), birer tanesi süre ve düzey ölçümüyle seçildi, kulakla değil:
  Y15 `9EohQvJcOr1XlpOIZL3h` (öteki `yDtkvxjSK5m2tS0QEitj`), Y14 `Wdy8nG6AUHnunLYsI43i` (öteki `snR2Qa2vDpQgeXe1MrpY`).
  Videolar HeyGen Avatar 6 Turbo 1080p, akış `rWQESASKXUvPDban22pt`: Y15 `0DsYtGhzm7bGM6wv3t7E` (2,96 sn, 909 kredi), Y14 `eQs9JEdhyWMrQoAi7CmY` (1,96 sn, 606 kredi).
  Düzey −18,9 LUFS'a getirildi; `klipler3/J3-Y15-duyamadim.mp4`, `J3-Y14-olsun-devam.mp4`, ham dosyalar `indirilen3/`. Kaya ve 1. jüride bu iki söz hâlâ yalnız yazı.
- Mikrofon hiç yoksa bu kural işlemez, sınav süreyle ilerler. Claude'un tarayıcı bölmesi mikrofonu kapattığı için dalga orada hareket etmez; sayfa bunu yazar.

## Ritimde alakasız alkış

- Kullanıcı isteği: alkışta çok alakasız bir cevap gelirse jüri tekrar ettirsin. Jüri Y07 ("Pek olmadı sanki. Bir daha dinleyelim mi?") der ve ritmi
  yeniden çalar. Alkış yerine başka bir ses gelirse Y15 söylenir, ekranda "Alkışın anlaşılmadı, net alkışla" yazar. Sessizlikle birlikte en çok iki tekrar,
  sonra Y14 ve sıradaki soru. Son ölçülen alkış değerlendirilir; jüri notunda kaç kez yeniden çalındığı yazar.
- Kural (`alakasiz`, `olcum.js`): alkış sayısı yarıdan fazla farklıysa ya da en uygun hızla bile vuruşların dörtte üçünden azı ±90 ms içinde oturuyorsa. Puanı değiştirmez.
- Yapay alkışlarla (`node olcum-sina.js alaka`, görülmemiş örneklerle de): başka hızda, bir vuruşu eksik, bir vuruşu fazla ya da ±90 ms oynayan alkışlar hiç tekrar
  ettirmedi; iki, üç, on iki hızlı ve 10–14 rastgele alkış hep ettirdi. Sayısı tutan rastgele alkışların yaklaşık yarısı ritme benzediği için geçer. Sınırlar taslaktır.
- Y07 sakallı jüride 29 Aralık 2026'da üretildi: iki okunuş (40 kredi), 2.'si süre ölçümüyle seçildi, kulakla değil: `0u9lwEgHQ5Vn25L2R0QZ` (öteki `4iVBCtrtUwvYCURWAaMp`).
  Video HeyGen Avatar 6 Turbo 1080p `cRCa7KJKJZZgxGg0IXPR` (2,96 sn, 909 kredi, akış `rWQESASKXUvPDban22pt`); `klipler3/J3-Y07-pek-olmadi.mp4` (−18,9 LUFS), ham dosya `indirilen3/Y07.mp4`.
  Sayfada yapay alkışla denendi: klip iki ritimde de sonuna kadar oynadı, 0,3 sn sonra ritim yeniden başladı. Kulak onayı açık.
  Kaya ve 1. jüride yalnız yazı. Bu kural yalnız ritim bölümünde var; uygulamada da aynı.

## "Daha pesten" isteğinin yeri

- Kullanıcı kararı (29 Aralık 2026): eserin başı, eser biter bitmez istenir. Eser hiç duyulmadıysa istenmez. Not da Eser kartındadır.
- **Uygulamada eser artık en sonda** (kullanıcı kararı, 29 Aralık 2026, 1.0.72 telefon denemesinden sonra): tek ses → ezgi → ritim → ses genişliği → eser →
  kapanış. Prova sayfasında sıra eskisi gibi: ses alıştırması eserden sonra.

## Uygulamada sonuç grafiği (kullanıcı isteği, 29 Aralık 2026)

- Kullanıcı: "sonuç görsel grafik olarak gösterilsin. 2027 mimarisi modern ve tek seferde anlaşılır grafik olsun, detaylar yine altta yazsın".
- Tek kart (`jury_result_chart.dart`): genel yüzdeyi saran yay, aynı 0–100 ölçeğinde üç çubuk (tek ses, ezgi, ritim), altta ayrı koyu bantta küçük klavye
  üstünde ses genişliği ve eserin süresi. Genişlik ve eser puan olmadığı için yüzde almaz. Ölçülmeyen bölüm boş çubuk değil, içi boş çerçevedir ve
  "ölçülmedi" yazar; %0 ayrı görünür. Hiçbir şey ölçülmediyse grafik çizilmez. Kartlardaki notlar ve ayrıntılı çizimler altta, değişmedi.

## Uygulamada ses genişliği: tek tek sesler (kullanıcı kararı, 29 Aralık 2026)

- Beş seslik üç dizinin yerini uygulamadaki ses aralığı testinin merdiveni aldı (`RangeLadder`): beyaz tuşlarla birer birer önce inceye, sonra kalına; her
  seste iki deneme, ±40 sent, kendi oktavı. Kart, en kalın ve en ince sesi ve genişliği yazar. Genişlik puan değildir; genel yüzde tek ses, ezgi ve ritmin
  ortalamasıdır. `yorum.js` de böyle hesaplar; beklenti örneklerine ses genişliği girmez. Prova sayfasında üç dizi durur.
- **Sözler:** P08'in yalnız ilk cümlesi kullanılır ("Şimdi birlikte küçük bir ses alıştırması yapalım."); klip 2,88. saniyede, ağız kapalıyken kesildi. P09
  uygulamadan çıktı. "Şimdi kalına iniyoruz" gibi yön sözleri yalnız ekranda yazar, seslendirilmedi.

## Ses genişliğinin açıklaması (31 Aralık 2026, uygulamada)

- Kullanıcı bölümün başında ayrıntılı, sesli ve videolu bir açıklama istedi ("ses aralığını sıralı vereceğim notalarla ölçeceğiz gibi"). Sözleri ve yaklaşık
  5.600 krediyi onayladı. P08'in arkasına üç klip geldi, Pehlevan'ın sesi ve sakallı jüriyle:
- P14: "Ses aralığını, sırayla vereceğim notalarla ölçeceğiz. Her birini dinle, sonra “na” hecesiyle aynısını söyle."
- P15: "Önce başlangıç notasından adım adım yukarı çıkacağız. Sonra aynı notaya dönüp bu kez adım adım aşağı ineceğiz." (kullanıcının cümlesi)
- P16: "Söylediğin notayı ekranda göreceksin. Zorlandığın yerde dur, kendini zorlama."
- P15'in ilk hâli "Önce inceye çıkacağız, sonra kalına ineceğiz. …" idi; kullanıcı aynı gün beğenmedi. Yeni cümle ayrıca üretildi (`indirilen3/P15-yeni.mp4`,
  7,96 sn, ses 110 + video 2.424 kredi, 1. okunuş); P16 eski klibin 3,24. saniyeden sonrasıdır (5,2 sn, +0,7 dB, kredi harcanmadı). İnişte başlangıç
  notası yeniden sorulmuyordu; kullanıcının isteğiyle 2026-12-31'den sonra iniş de o notadan başlar (hiç tutturulmadıysa bir altından). Ekrandaki yön yazıları da "Adım adım yukarı çıkıyoruz" ve "Şimdi adım adım aşağı" oldu.
- Kullanıcının Chrome'undaki hesapta üretildi (Creator, 131.000 kredi); `rWQESASKXUvPDban22pt` akışı o hesaptan açılmıyor, portre (`klipler/P.png`) yeniden
  yüklendi. Ses eleven_v4, Türkçe, ikişer okunuş (231 kredi); birinciler duraklama ölçümüyle seçildi, kulakla değil. Başa 0,2, sona 0,14 ve 0,22 sn sessizlik
  eklendi, −18,9 LUFS'a getirildi. Video HeyGen Avatar 6 Turbo 1080×1920, sakin hareket istemi: P14 7,96 sn (2.424 kredi), P15 8,44 sn (2.727 kredi).
  İlk tur 5.382, yeni cümleyle birlikte toplam 7.916 kredi.
- Karelere bakıldı: yüz, giysi ve kadraj öncekilerle aynı, baş dik, sonda ağız kapalı; ilk karede dudak hafif aralık. Ağız ve ses uyumu ile okunuşlar için
  kulakla onay açık. Ham dosyalar `indirilen3/P14.mp4`, `P15.mp4`, `P15-yeni.mp4`; `klipler3/` altında `J3-P14-ses-araligi`, `J3-P15-adim-adim`, `J3-P16-ekranda-gor`.
- Prova sayfasında ses alıştırması eskisi gibi beş seslik dizidir, bu üç klip orada yok.

## Piyanodaki patlama

- Neden: ses dosyaları sıfırdan başlamıyordu ve hemen her notanın başında çıt vardı; sonları da kesiliyordu. `ses.js` 5 ms'lik giriş ve yumuşak bitiş ekler.
- Sekiz örnekle eski ve yeni çıktı karşılaştırıldı: eskide çıt var, yenide yok. Uygulamanın kendi piyanosunda bu geçişler zaten vardı.

## Ölçüm ve jüri notu (prova sayfası ve uygulama)

- Kullanıcı isteği: son ekran, konservatuvar jürisi gibi her bölümü değerlendirsin.
- `mik.js` cevabı bellekte toplar, `olcum.js` ayrı işçide ölçer, ses hemen bırakılır; diske yazılmaz, gönderilmez. `yorum.js` ölçümü Türkçe nota çevirir,
  `sonuc.js` ekranı kurar. Yapay zekâ kullanılmaz; aynı ses hep aynı notu alır.
- Kurallar uygulamanınkidir: ±50 sent, kendi oktavı, sıra; alkış ±120 ms. Genel yüzde tek ses, ezgi, ritim ve ses genişliğinin ortalamasıdır; biri ölçülmediyse
  ya da soruların %80'inden azı ölçüldüyse verilmez. Duyulmayan, gürültülü ya da bozuk ses sıfır değil, "ölçülemedi" olur.
- Her kart: yüzde, ne oldu (hangi nota, kaç sent, başka oktav, atlanan ya da fazla ses, hız), tek çalışma önerisi ve ölçümün çizimi.
  Eserde süre, duraklar, aralık, vibrato, uzun seste dalgalanma, başla son arasındaki kayma ve hafif–güçlü farkı yazar; notaları bilinmediği için yüzde yok.
- Tını, diksiyon, yorum, duruş ve kişilik hakkında cümle yoktur; ölçülmez. Cümleyi seçen eşikler (`SINIR`) taslaktır, eğitimci bakmadı.
- "Son ekranın örneğini göster": yapay bir ses gerçek ölçümden geçer, ekranda örnek olduğu yazar.
- Sınama (bilinen yapay sesler): `node olcum-sina.js`, `node yorum-sina.js`; ölçüm ayrıca hiç görülmemiş örneklerle (`TOHUM=5000`) denendi. 96 seste
  uygulamanın Dart ölçümüyle 96 aynı karar; 23 gerçek piyano kaydında en çok 4,9 sent fark. Sayfada yapay mikrofonla bölüm bölüm denendi.
- Uygulamaya taşındı (29 Aralık 2026): `jury_measure.dart`, `jury_marks.dart`, `jury_notes.dart`, `jury_result_view.dart`. Uygulama ile sayfanın aynı sayıyı ve
  aynı cümleyi verdiğini testler denetler. Bu klasörde ölçüm ya da cümle değişirse `node olcum-beklenen.js` ve `node yorum-beklenen.js` yeniden çalıştırılır.
  Bilinen fark: uygulama siyah tuşları kendi adıyla yazar (Mi♭, La♭) ve "Piyanonun yeri" yerine ses aralığını yeniden ölçmeyi önerir.
- **Açık:** gerçek insan sesi, gerçek telefon mikrofonu, eğitimci.

## Sözler

### Kadın

| Klip | Söz |
|---|---|
| A01-karsilama | Merhaba, hoş geldin! Bugün seninle tanışacağımız için çok mutluyuz. Sesini ve ses sınırlarını tanımak için kısa bir ses testi yapacağız. |
| A01b-adiniz | Önce tanışalım, adın ne? |
| A02-siralama | Çok memnun olduk! Önce piyanodan sesler duyacaksın, ardından bir ezgi ve ritimler gelecek. |
| A03-eser-haberi | Son olarak da hazırladığın eseri dinleyeceğiz, merakla bekliyoruz. |
| A04-rahatla | Hiç acelemiz yok. Omuzlarını bırak, rahatla, hazır olunca başlayalım. |
| A05-ezgiye-gecis | Teşekkürler! Rahat bir nefes al, sırada ezgi var. |
| A06-esere-gecis | Teşekkürler, işitme bölümü bitti! Şimdi sıra senin eserinde. Bize ne söyleyeceksin? |
| A07-esere-basla | Teşekkürler! Sahne senin, hazır olunca başla. |
| A08-eser-yeterli | Teşekkür ederiz! Burada durabiliriz, bu kadarı yeterli. |
| A09-eser-bitti | Çok teşekkür ederiz! |
| A10-kapanis | Ve bitti! Bizimle olduğun için çok teşekkürler. Geçmiş olsun, kendine iyi bak! |

### Erkek

| Klip | Söz |
|---|---|
| P01-tek-ses | Selam! Tek seslerle başlıyoruz. Ses bitince “na” hecesiyle tekrarla, olur mu? |
| P02-ikincisi | Hadi, ikinci sese geçelim. |
| P03-sonuncusu | Ve son ses geliyor. |
| P04-tekrar | Tabii ki, hemen bir daha çalıyorum. |
| P05-ezgi | Şimdi kısa bir ezgi çalacağım. Sonuna kadar dinle, ardından aynısını sen söyle. |
| P06-ritim | Sıra ritimde! Önce dinle, sonra alkışla aynısını yap. |
| P07-aksak | Bu seferki aksak bir ritim, beş sekizlik. Yine önce dinle, sonra alkışla aynısını yap. |
| P08-ses-alistirmasi | Şimdi birlikte küçük bir ses alıştırması yapalım. Beş ses çıkıp ineceğiz, benden sonra tekrarla. |
| P09-yarim-ses | Şimdi yarım ses yukarıdan, hadi! |
| P10-daha-pesten | Eserinin başını bir de daha pesten söyler misin? Sana rahat gelen yerden başlayabilirsin. |
| P11-iki-ses | Şimdi iki sesi birlikte çalacağım. Önce kalın olanı, sonra ince olanı söyle. |
| P12-uc-ses | Şimdi üç ses var. Yine kalından inceye doğru söyle. |
| P13-dort-ses | Ve son olarak dört ses! Aynı şekilde, kalından inceye doğru ilerliyoruz. |

P11–P13, 1. jüride olduğu gibi piyano kayıtlarını bekler.

## Soru sayısı ve araya giren sözler (ÖNERİ, 29 Aralık 2026)

Kullanıcı isteği: her tür en az 3–4 kez sorulsun; soruların arasında jüri cevaba göre konuşsun.

| Bölüm | Bugün | Öneri |
|---|---|---|
| Tek ses | 3 | 4 |
| İki ses | kapalı, kayıt bekliyor | 4 |
| Üç ses | kapalı, kayıt bekliyor | 4 |
| Dört ses | kapalı, kayıt bekliyor | 3 |

### Kurallar

- Söz **ölçülen cevaba** bağlıdır; rastgele "harika" ya da "olmadı" yok. Ölçüm belirsizse yorum da yok.
- Jüri cevap bitip mikrofon kapandıktan sonra konuşur, söyleyenin sözünü kesmez.
- Her cevaba yorum yapılmaz: doğru cevapların bir kısmında yalnız "Evet" der ya da doğrudan sıradakine geçer.
- Yanlışta soru bir kez daha çalınır. İkincide de olmazsa "Olsun, devam edelim" der, ısrar etmez.
- Yanlış oktav doğru sayılmaz. Tolerans uygulamadaki mevcut değerdir, burada değişmez.
- Aynı söz bir sınavda art arda gelmez.

### Sözler (piyanodaki üye)

| Ölçüm | Klip | Söz |
|---|---|---|
| Doğru | Y01 | Evet! |
| Doğru | Y02 | Harika! |
| Bütün sesler ilk seferde doğru | Y03 | Mükemmel! |
| Doğru, bölümün ortası | Y04 | İyi gidiyorsun, devam. |
| Bir ses eksik | Y05 | Sanki bir ses daha var orada. Bir daha dinle. |
| Birden çok ses eksik | Y06 | Arada birkaç sesi kaçırdın. Bir daha çalıyorum. |
| Bir ses yanlış | Y07 | Pek olmadı sanki. Bir daha dinleyelim mi? |
| Yakın ama tiz | Y08 | Çok yaklaştın, biraz tiz kaldı. |
| Yakın ama pes | Y09 | Çok yaklaştın, biraz pes kaldı. |
| Doğru nota, başka oktav | Y10 | Nota doğru, ama oktavı farklı. Bir daha dinle. |
| Fazladan ses | Y11 | Fazladan bir ses duydum sanki. |
| Sesler doğru, sıra ters | Y12 | Sesler doğru. Bu sefer kalından inceye söyle. |
| Tekrarda düzeldi | Y13 | İşte bu, şimdi oldu! |
| Tekrarda da olmadı | Y14 | Olsun, devam edelim. |
| Ölçüm belirsiz ya da ses duyulmadı | Y15 | Seni tam duyamadım. Bir daha söyler misin? |

Soru geçişleri: Y16 "Sıradaki geliyor." · Y17 "Bir tane daha." · Y18 "Bu bölümün sonuncusu."

### 1. jüri

Araştırmada gerçek jürinin düzeltmediği ve puan söylemediği görüldü (`docs/product/JURI_SINAVI_ONERI_2026-12-25.md`,
bölüm 2). **Karar (kullanıcı, 29 Aralık 2026): yorumları yalnız 2. jüri yapar**; 1. jüri gerçek sınav gibi yorumsuz kalır. Soru sayısı ikisinde aynıdır.

### Gerekenler

- Bugün jüri mikrofondan yalnız ses düzeyi alır, nota ölçmez. Tek ses ve ezgi için uygulamadaki ezgi tekrarının
  ölçümü kullanılabilir. 2/3/4 ses için `ChordResponseMatcher` eksik, fazla, yanlış oktav ve sırayı ayırır; yalnız
  yapay veriyle sınandı.
- 2/3/4 ses soruları kullanıcının piyano kayıtlarını bekler.
- "Olmadı" diyen bir söz yanlış ölçümde kırıcı olur: yayından önce gerçek telefon ve gerçek seslerle denenmeli.

## Sıra

1. Bitti (29 Aralık 2026): sözler listelendiği hâliyle kaldı, kullanıcı iki sesi seçti.
2. Bitti (29 Aralık 2026): 42 söz ElevenLabs sitesinde ikişer okuyuşla seslendirildi, 1.999 kredi. Dosyalar sitede;
   sonra indirildi (`okuyuslar2/`).
3. Bitti, P12 dışında (29 Aralık 2026): portreler, videolar, indirme ve prova sayfası. Kullanıcı izleyip karar verecek.
4. Uygulamada jüri seçimi: nerede ve nasıl seçileceği ayrıca kararlaştırılacak, kodlanmadı.

## Kısa sözler ve onay (29 Aralık 2026, akşam)

- Kullanıcı: "doğru bastığım seslerin ardından anlık reaksiyon vermeli. evet güzel işte bu, başarılı gibi"; "şarkı söyledikten sonra ağzına sağlık ya da
  teşekkürler demesi lazım". Dokuz söz ve kredi onaylandı ("Üret").
- **Övgü öne alındı (29 Aralık 2026, telefon geri bildirimi):** Ses 0,4 sn (alkışta en uzun aradan biraz uzun, en az 0,5 sn) kesilince cevap, mikrofon hâlâ
  açıkken ölçülür. Tamamı doğruysa sıra orada biter ve söz başlar; değilse eski bekleme süresi aynen geçer. S01–S06 kliplerinin başındaki ~0,1 sn sessizlik de
  kesildi. Ses genişliğinde söz yalnız her dördüncü seste gelir.
- Ses: Gökçe Deniz, `eleven_v4`, dokuz söz ikişer okunuş, 166 kredi, akış `lzZDRp2x1cifzoO0I9wy`. Hepsinin ilk okunuşu kullanıldı; seçim ölçümle
  (süre, baş ve son sessizliği, ses düzeyi), kulakla değil. İkinci okunuşlar `okuyuslar3/` içinde duruyor.
- Yeni video üretilmedi: her piyano sorusundan sonra ekranda sakallı jüri vardır, söyleyen ekran dışındadır. Ses düzeyi öteki sözlere yaklaştırıldı
  (yaklaşık −18,5 LUFS).
