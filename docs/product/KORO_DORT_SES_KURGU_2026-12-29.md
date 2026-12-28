# Koro kaydı: dinle, söyle, puanını gör, dört sesi birleştir

**Tarih:** 2026-12-29 · **Kod:** KORO-DORTSES-01 · **Durum:** 1. dilim kodlandı (ADR-050), gerçek telefonda denenmedi; 2–5. dilimler öneri. Hiçbir şey canlıya alınmadı.

**İstek:** Partisyonlar eseri MIDI'den dinleyip seslendirsin. Nota uyumu, ses ve başarı partisyon bazında puanlansın ("Bas %90, Tenor %85"). Sonra dört grubun okuyuşu aç/kapa ile dinlensin; hepsi açılınca eser dört sesli çalsın.

**Dayanak:** koro kodunun, ses analizinin ve sunucu kurallarının okunması (`db05001`). Uygulama çalıştırılmadı, gerçek kayıt dinlenmedi.

## 1. Kısa özet

Fikir bugünkü yapıya oturuyor. Ödev, MIDI'den parti çalma, kulaklıkla kayıt, partisyon şefi ve şef akışı hazır. Eksik olan üç şey var:

1. **Yalın ses.** Uygulama bugün koristin sesini MIDI ile karıştırıp saklıyor, yalın sesi siliyor. Puan ve aç/kapa için yalın ses gerekir. İşin temeli budur.
2. **Ölçüm.** Mevcut analiz en fazla 10 saniyelik kayıt içindir. Bütün bir bölümü MIDI notalarıyla karşılaştıran yeni bir analiz gerekir.
3. **Dört kanallı çalar.** Bugün tek ses dosyası çalınıyor.

**Önerilen ilk adım:** her şeyi **tek telefonda, sunucusuz** kurmak. Dört kişi aynı telefona sırayla söyler, herkes deneme puanını görür, sonra dört ses aç/kapa ile dinlenir. Fikrin tamamı bir provada sınanır; canlı sisteme dokunulmaz.

**Yorumum:** "Partisyon seslendirsin" ifadesini, her koristin kendi telefonunda tek başına kaydetmesi ve sonucun partisyonda toplanması olarak aldım. Bütün grubun tek telefona birlikte söylemesi ayrı bir iştir (§11).

## 2. Kullanıcı akışı

```text
ŞEF                 KORİST                     PARTİSYON ŞEFİ     ŞEF              KORO
eseri verir    →    dinler → söyler →     →    dinler, şefe   →   birleştirir  →   aç/kapa ile
MIDI'yi onaylar     puanını görür, gönderir    gönderir                            dinler
```

1. **Şef** eseri ve ölçü aralığını seçer, "Koro kaydı" düğmesini açar. Uygulama MIDI'yi denetler (§5).
2. **Korist** önce dinler. Bugünkü beş çalışma basamağı aynen durur.
3. **Korist** kulaklıkla söyler. Beğenmezse yeniden söyler; yalnız gönderdiği kayıt sayılır. Kaç kez denediği kimseye gösterilmez.
4. **Korist** sonucu görür: yüzde, hangi ölçüde ne oldu, kendi sesi.
5. **Partisyon şefi** dinler, şefe gönderir ya da yeniden ister. Bu kural değişmez.
6. **Şef** partisyon tablosunu ve zor ölçüleri görür, her partiden bir kayıt seçer, dört sesi birleştirir.
7. **Koro** birleşmiş kaydı dinler. Kendi partisini kapatıp gerçek koro arkadaşlarının üstüne söyleyebilir.

## 3. Ekranlar

### 3.1 Koristin sonucu

```text
┌──────────────────────────────┐
│ Gloria · ölçü 12–28 · Bas    │
│                              │
│   %90   Nota uyumu · deneme  │
│   40 notanın 36'sı doğru     │
│   2 nota ölçülemedi          │
│                              │
│ Ölçü 12 13 14 15 16 17 18 …  │
│       ●  ●  ●  ◐  ●  ○  ●    │
│                              │
│ Ölçü 17: La yerine Sol       │
│ [ ▶ Doğrusu ]  [ ▶ Seninki ] │
│                              │
│ Uzun notalarda kayma: 18 sent│
│ [ Yeniden söyle ] [ Gönder ] │
└──────────────────────────────┘
```

Yüzde tek başına bırakılmaz: altında hangi ölçünün zor olduğu ve onu çalıştıran düğme vardır. Ölçüye dokununca mevcut "zor yer" döngüsü açılır.

### 3.2 Dört ses

```text
┌──────────────────────────────┐
│ Gloria · Koro kaydı          │
│ Ölçü 17            0:21/0:48 │
│ ▁▃▅▂▆▃▁▃▅▇▃▂▁▃▅▂  (şerit)   │
│                              │
│ Soprano  %88  5/6 kişi  [AÇIK]│
│ Alto     %81  4/7 kişi  [AÇIK]│
│ Tenor    %85  3/4 kişi [KAPALI]│
│ Bas      %90  6/8 kişi  [AÇIK]│
│                              │
│ [ Hepsi ]    ▶    [ Baştan ] │
└──────────────────────────────┘
```

- **Aç/kapa** çalarken çalışır; eser baştan başlamaz, diğer sesler kesilmez.
- Satıra uzun basınca yalnız o parti duyulur. Aynı iş ekran okuyucu için ayrı düğmedir.
- **"Hepsi"** dört sesi birden açar.
- Partinin ses düzeyi satırın içinde, kapalı durur.
- Hepsi kapalıyken eser sessiz ilerler; ekranda "Bütün sesler kapalı" yazar.
- Kaydı olmayan partide **MIDI sesi** çalar ve satırda yüzde yerine "MIDI" yazar. Böylece dört ses ilk kayıttan itibaren duyulur.
- Sıra hep Soprano, Alto, Tenor, Bas'tır. Yüzdeye göre sıralama, madalya ya da "en iyi parti" yoktur.

Görünüm TEMA-01 sahnesini ve jöle dilini kullanır: çalan parti dolu, kapalı parti boş. Yeni palet açılmaz.

### 3.3 Şefin tablosu

```text
┌──────────────────────────────┐
│ Gloria · ölçü 12–28          │
│ Soprano  %88   5/6 kişi      │
│ Alto     %81   4/7 kişi      │
│ Tenor    %85   3/4 kişi      │
│ Bas      %90   6/8 kişi      │
├──────────────────────────────┤
│ PROVADA BAK                  │
│ Alto, ölçü 17 · 4 kişiden 3'ü│
│   aynı notayı pes söylemiş   │
│ Tenor, ölçü 24 · oktav       │
├──────────────────────────────┤
│ [ Dört sesi birleştir ]      │
└──────────────────────────────┘
```

"Provada bak" bölümü şefe yüzdeden daha çok yarar: hangi grubun hangi ölçüde ortak hata yaptığını söyler.

## 4. Puan nasıl hesaplanır

### 4.1 Üç bilgi, tek yüzde

| İstediğin | Ekrandaki adı | Ne ölçer | Yüzdeye girer mi |
|---|---|---|---|
| Nota uyumu ve başarı | **Nota uyumu %** | Doğru söylenen nota ÷ ölçülebilen nota | Evet, tek ana sayı |
| Ses | **Uzun notalarda kayma** | Uzun notada perdenin ortalama kaç sent oynadığı | Hayır; ayrı satırda yalnız sayı, "iyi/kötü" denmez |
| (ek) | **Girişler** | Notaya ne kadar erken ya da geç girildiği | Hayır; ilk sürümde yok (§4.4) |

Tını, ses güzelliği, nefes ve gruba karışma **puanlanmaz**. Uygulama bunları ölçemez; şef dinler ve yazar.

### 4.2 Bir nota nasıl değerlendirilir

MIDI her notanın perdesini ve zamanını veriyor. Kayıtta o notanın orta bölümüne bakılır; başındaki ünsüz ve kayma dışarıda kalır.

| Durum | Sonuç |
|---|---|
| Perde hedefe ±50 sent içinde | Doğru |
| Perde başka notada | Yanlış; tiz ya da pes olduğu söylenir |
| Doğru nota, yanlış oktav | **Doğru sayılmaz**; ayrıca "bir oktav tiz/pes" yazılır |
| Kaydın geri kalanı söylenmiş, bu notada ses yok | Söylenmedi; yanlış sayılır |
| Nota çok kısa, gürültü var, perde okunamıyor | **Ölçülemedi**; hesaba girmez, sayısı gösterilir |

- **±50 sent** uygulamanın bugünkü nota toleransıdır; yenisi yazılmaz.
- **Kaydın genelinde yeterli ses yoksa puan çıkmaz:** "Sesini duyamadık" yazar. Susan ya da mikrofonu kapalı kalan kişi sıfır almaz.
- Notaların %80'inden azı ölçülebildiyse **yüzde verilmez**: "Bu kayıt ölçülemedi" yazar, sıfır yazmaz. %80 bir başlangıç varsayımıdır.
- **Örnek:** 42 nota, 2'si ölçülemedi, 36'sı doğru → 36 ÷ 40 = **%90**.

### 4.3 Partisyonun yüzdesi

Partisyon puanı, şefe ulaşmış kayıtların **ortancasıdır**; yanında hep kişi sayısı yazar.

**Örnek (Bas):** 8 kişiden 6'sı ölçüldü: 94, 92, 91, 89, 85, 70. Ortanca **%90**. Ortalama 87 olurdu; tek zor kayıt bütün grubu aşağı çekerdi.

- Göndermeyen kişi sıfır sayılmaz, "6/8 kişi" içinde görünür.
- **Ölçülen kişi 3'ten azsa** partisyon yüzdesi bütün koroya gösterilmez, çünkü kişinin kendi puanı olur. Kişi, partisyon şefi ve şef görür.
- Kişisel puanı yalnız o kişi, partisyon şefi ve kayıt ona ulaştıysa şef görür. Bugünkü geri bildirim kuralının aynısı.
- Puanlar lige, sıralamaya, seviyeye ve XP'ye girmez.

### 4.4 Sahte puana karşı kurallar

| Risk | Kural |
|---|---|
| **Kulaklıktan sızan ses.** Bugün kayıtta kişinin kendi partisi tam sesle çalıyor. Mikrofona sızarsa hiç söylemeyen biri %90 alabilir. | Puanlı kayıtta kendi partisi **kapalıdır**; diğer partiler ve vuruş duyulur. Ayrıca baştaki sayım tıkları kayıtta aranır: duyuluyorsa puan verilmez. |
| Kendi partisi kapalıyken ilk notayı bilememek | Sayımdan önce partinin ilk notası bir kez çalınır ve kayıt penceresinden önce biter. |
| Hoparlörle kayıt | Puanlı kayıt başlamaz. |
| Bluetooth gecikmesi | Nota penceresi için bütün kayda **tek sabit kayma** aranır: önceden belirlenmiş dar bir aralıkta ve yalnız ses başlangıçlarından. Puanı en yükseğe çıkaran değer seçilmez. Güvenle bulunamazsa puan yok. |
| Giriş zamanlaması | Telefonun gerçek ses gecikmesi hâlâ ölçülmedi. Ölçülene kadar "geç girdin" denmez. |
| Hizalama kaydırıcısı | Yalnız dinlenen karışımı değiştirir, puanı değiştirmez. |
| Dışarıdan eklenen kayıt | Dinlenir, puanlanmaz. |

Kendi partisini duymadan söylemek yeni başlayana zor gelebilir. Bunun için **"Rehberli kayıt"** kalır: kendi partisi çalar, kayıt şefe gider, dört sese de girebilir; yalnız **puanı yoktur**.

### 4.5 "Deneme" etiketi

Ölçüm gerçek koro sesleriyle hiç sınanmadı. Bu yüzden her yüzde **deneme** etiketi taşır. Etiketin kalkması için iki kişinin nota nota etiketlediği, izinli gerçek kayıtlarla karşılaştırma gerekir (projedeki BENCH-01, VAD-01 ve CHOIR-01 kapıları). Tolerans, sonuçlara bakılarak gevşetilmez.

## 5. MIDI denetimi

Puan ancak MIDI doğruysa doğrudur. Şef eseri verirken uygulama şunlara bakar:

| Kontrol | Sorun varsa |
|---|---|
| Dört parti ayrı track'te mi? | Hangi track'in hangi parti olduğu bugünkü gibi onaylatılır. İki parti tek track'teyse o partiler puanlanmaz. |
| Partide aynı anda iki nota var mı (Soprano 1/2)? | O notalar ölçülmez; şefe ölçü numarası söylenir. |
| **Oktav doğru mu?** | Tenor partisi dosyada bir oktav tiz yazılmış olabilir; düzeltilmezse bütün tenorlar sıfır alır. Şefe partinin ilk notası çalınır ve sorulur; gerekirse parti bir oktav indirilir. |
| Çok kısa notalar çok mu? | "Bu bölümün 9 notası ölçülemeyecek" denir. |
| Bölüm uzunluğu | Dört ses için önerilen bölüm 2 dakikaya kadardır. |
| Paylaşım hakkı | Bugünkü hak beyanı geçerlidir. |

Kayıt geldikten sonra seçilen MIDI ve ölçü aralığı değişmez; sunucu bunu bugün de koruyor. Track–parti eşlemesi ve oktav ayarı ise bugün korunmuyor; bu koruma 2. dilimde eklenir. O zamana kadar eşleme değişirse eski puan "eskidi" olur.

## 6. Yalın ses ve hizalama

**Bugün:** [take_controller.dart](../../lib/choir/audio/take_controller.dart) yalın sesi (`vocal.wav`) MIDI ile karıştırıp `take.wav` yapıyor. Yalnız karışım saklanıyor; yalın ses ekrandan çıkınca siliniyor.

**Sonuç:** bugüne kadar alınmış kayıtlar dört sese ve puana giremez. Dördü üst üste çalınsa MIDI de dört kez duyulurdu.

**Yeni:** her kayıttan iki dosya çıkar.

| Dosya | İçerik | Kullanım |
|---|---|---|
| Karışım | Ses + MIDI, bugünkü gibi | Partisyon şefi ve şefin dinlemesi |
| Yalın ses | Yalnız insan sesi, sayım kesilmiş, bölümün başından itibaren | Puan ve dört ses |

Mevcut `mixTake`, eşlik sesi sıfır verilince aynı hizayla yalın sesi de üretebilir; bölüm sonuna kadar sessizlikle tamamlama eklenir.

**Dört sesin birlikte oturması** için hepsi aynı MIDI, aynı ölçüler ve aynı hızla kaydedilir. İki kayma kaynağı gerçek telefonda ölçülmelidir:

1. Çalma ve kayıt başlangıcı arasındaki fark bugün yazılımla tahmin ediliyor.
2. Ses küçültülünce (AAC) başına kısa boşluk eklenebilir ve iPhone ile Android farklı davranabilir.

Yine de kayan kayıt için şefin elinde parti başına küçük bir kaydırma ayarı olur.

## 7. Dört kanallı çalar

Dört ayrı oynatıcı aynı anda başlatılmaz; ortak saatleri olmadığı için zamanla ayrılırlar. İki yol var:

| Yol | Artısı | Eksisi |
|---|---|---|
| **A. Yeniden karıştır:** düğmeye basınca açık partiler telefonda tek sese karıştırılır, aynı yerden sürer | Yeni paket yok, partiler kaymaz | Geçişte kısa bir boşluk duyulabilir |
| **B. Çok kanallı motor** (ör. [flutter_soloud](https://pub.dev/packages/flutter_soloud)) | Aç/kapa anında ve yumuşak | Yeni paket; dört sesin tam eşzamanlı başladığı doğrulanmadı |

**Önerim:** A ile başla, telefonda dinle. Boşluk rahatsız ederse B'yi ayrı bir denemeyle sına. Partilerin ses düzeyi birbirine yaklaştırılır; perde düzeltme, yankı ve benzeri efekt eklenmez.

## 8. Dört sesi kim duyar

Bugünkü kurala göre kaydı yalnız sahibi, kendi partisindekiler ve ulaştıysa şef duyar. "Bütün koro dört sesi dinlesin" bu gizlilik sözünü değiştirir. Çözüm, **kayıtları değil birleşmiş sonucu paylaşmaktır:**

1. Şefin telefonu seçilen kayıtlardan dört parti dosyası üretir.
2. Koroya yalnız bu dört dosya gider. Kişilerin tek tek kayıtlarına erişim kuralı değişmez.
3. Her koristten ayrı izin istenir: "Sesim koro kaydında kullanılsın." Kayıt iznine gömülmez ve geri alınabilir.
4. İzin geri alınırsa o ses çıkarılır, eski birleşim silinir, şefe "yeniden birleştir" denir.
5. Partide tek ses varsa kişiye önceden söylenir: "Sesin tek başına duyulabilir."
6. Koro dışına paylaşma ve dosya indirme yoktur.

**Boyut:** 2 dakikalık yalın ses yaklaşık 1,4 MB. 35 kişinin kaydı 50 MB kadar; her üyenin indireceği birleşim ise yalnız 6 MB kadar.

**Koroya açılmadan önce gerekenler:** 13–17 yaş için veli onayı metninin bunu kapsaması, gizlilik metninin güncellenmesi ve hukuki inceleme. Şefin kendisine ulaşan kayıtları birleştirip **yalnız kendisinin** dinlemesi bugünkü kurallara uyar; bu yüzden önce gelir.

## 9. Teknik yol

### 9.1 Yeni ve değişen parçalar

| Parça | İş |
|---|---|
| `take_controller.dart`, `wav_io.dart` | Yalın sesi hizalı üretme; sayım tıkı kontrolü |
| Yeni `part_score.dart` | Saf Dart: MIDI notaları + perde izi → nota sonuçları, yüzde ya da "ölçülemedi" |
| Yeni `take_pitch_track.dart` | Uzun kaydı parça parça, arka planda analiz; mevcut perde algılayıcılarından biri |
| Yeni `midi_check.dart` | §5 denetimi, oktav ayarı |
| Yeni `stem_mixer.dart` + dört ses ekranı | §7 |
| `choir_store.dart` | Yalın sesin saklanması, silinmesi, gönderilmesi |
| Yeni yerel dörtlü oturumu (yalnız 1. dilim) | Aynı telefona söyleyen dört kişinin kaydı. Bugünkü kayıt kişinin kendi partisine bağlı olduğu için ödevden ayrı tutulur; gönderilmez, tek dokunuşla silinir. Her kişi kayıttan önce onay verir. |

Mevcut `RecordingPitchAnalyzer` (10 sn) ve `PitchSequenceAligner` (64 nota) bu iş için genişletilmez; öbür ekranların kurallarını değiştirmemek için yanlarına yenisi yazılır. Perde algılayıcı hedef notayı **bilmez**; karşılaştırma sonra yapılır.

### 9.2 Veri

Eski sürümlerin eşitlemesi bozulmasın diye **var olan listelere yeni değer eklenmez** (`TakeKind`, `SubmissionStatus`). Yalnız isteğe bağlı alanlar gelir.

```text
Kayıt eki:   yalın ses kimliği · rehber açık/kapalı · eser parmak izi (MIDI, parti eşlemesi, ölçü, hız, oktav)
Puan:        durum · beklenen, ölçülen, doğru nota sayısı · ölçü başına sayılar
             ses yolu · analiz sürümü · deneme etiketi
Koro kaydı:  dört parti dosyası (insan sesi ya da "MIDI") · hangi kayıtlardan · eskidi mi
```

Nota nota ham analiz telefondan çıkmaz; sunucuya yalnız sayılar gider. Puan telefonda, küçültülmemiş sesten hesaplanır. Eser parmak izi farklı olan iki kayıt birleştirilmez.

### 9.3 Sunucu (yalnız 2. dilimden sonra)

- `submissions` tablosuna yalın ses kimliği; `can_read_media` onu da aynı `can_listen` kuralına bağlar.
- Puan tablosu; kişisel satır için `can_read_feedback` kuralı.
- Partisyon özetini döndüren fonksiyon; 3 kişi kuralını sunucu uygular, istemciye güvenilmez.
- Birleşim izni ve "koro kaydı" kaydı; değişince koro sürüm sayacı artar.
- Hesap silme, üyelikten çıkma ve kayıt silme, yalın sesi ve puanı da kapsar.
- Eski uygulama yalın ses göndermeden kayıt yollamaya devam edebilir; kaydı "puansız" görünür.

## 10. Değişen kararlar ve metinler

Bu kurgu yazılı kararlardan bazılarını değiştirir. Onaylarsan yeni bir karar kaydı (ADR-050) açılır:

- "Koro kayıtları puanlanmaz" (ADR-035, ADR-036) → **deneme etiketli nota uyumu** puanlanır; tını, nefes ve birlikte uyum puanlanmaz.
- Refactor planı §12'deki "koro sesini puanlama kapsam dışı" → kapsama girer.
- "Cevaba bakarak hizalama yapılmaz" (ARCHITECTURE, ritim motoru) → ritim ve giriş zamanlaması için aynen kalır; yalnız perde penceresini yerleştirmek için §4.4'teki sınırlı istisna açılır.
- Düet planındaki D3 ve D4 → bu kurgunun 3. dilimi.

Yayına çıkmadan değişmesi gereken sözler: sitede ve [gizlilik metninde](../../site/gizlilik.html) "Kayıtlar otomatik puanlanmaz" yazıyor. Uygulamadaki kayıt izni metni de puanı ve birleşimi anlatmıyor.

## 11. Dilimler

Her dilim tek başına kullanılabilir. Sonraki dilim öncekinin denemesinden sonra başlar.

| Dilim | Ne gelir | Sunucu | Kabul | Ayrı iznin |
|---|---|---|---|---|
| **1. Tek telefonda dört ses** | Yalın ses, MIDI denetimi, S-A-T-B sırayla aynı telefona kayıt, kişisel deneme puanı, aç/kapa çalar, eksik partide MIDI | Yok | Dört ses kulağa birlikte gelir. Susan kişi puan almaz. Bilerek yanlış ve bir oktav tiz söylenen nota yakalanır. Aç/kapada yer kaymaz. | Başlama onayı |
| **2. Şefin partisyon tablosu** | Yalın ses ve puanın gönderilmesi, partisyon yüzdesi, zor ölçüler, şefin kendi mikseri | Migration | İki telefon ve gerçek sunucuyla uçtan uca deneme; yetki testleri; eski sürüm eşitlemesi bozulmaz | **Canlıya alma**, site ve izin metni |
| **3. Koroya açma** | Ayrı izin, birleşimin paylaşılması, "gerçek koroyla söyle" | Migration | İzin geri alınınca ses birleşimden çıkar; 3 kişi kuralı sunucuda | **Hukuk incelemesi, canlıya alma** |
| **4. Etiketin kalkması** | Etiketli gerçek kayıtlarla ölçüm raporu | Yok | Önceden yazılmış ölçütleri geçer | Kayıt izinleri, eğitimci |
| **5. Bütün grup** | Parti başına tek kayıt yerine gruptaki izinli bütün sesler | Küçük | Şef dinleyip onaylar | Başlama onayı |

**1. dilimin test planı:** bilinen perdelerle üretilmiş ses (doğru, yanlış, oktav, sessiz, kısa nota, kaymış başlangıç), sızıntılı kayıt, tek track'li ve oktavı yanlış MIDI, 2 dakikalık kayıtta süre ve bellek. Bunlar kodu sınar; **insan sesinde doğruluğun kanıtı değildir.** Ardından bir provada dört gerçek sesle deneme yapılır.

**Kapsam dışı:** grubun tek telefona birlikte söyleyip puanlanması (aynı anda söyleyen sesler ayrılamaz), canlı puan, otomatik perde düzeltme, tını puanı, partiler arası yarışma, koro dışına paylaşım.

### 11.1 Birinci dilimde kurgudan ayrılanlar

- **Girişler azsa:** bölümde esten sonra en az iki giriş yoksa kayma bulunamaz. Kablolu kulaklıkta 0 alınır ve puan verilir; Bluetooth'ta puan verilmez.
- **Hizalama** kayıt ekranında değil, dört ses ekranında partinin ayarlarındadır. Girişler tutarlı biçimde geç ya da erkense düzeltme önerilir, kendiliğinden uygulanmaz.
- **Yalın ses** kırpılmadan, başlangıç yeriyle birlikte saklanır; böylece hizalama ses kaybettirmez.
- **Ölçüye dokununca "zor yer" döngüsü** henüz yok; hatalı ölçüde "Doğrusu" ve "Seninki" dinlenir.
- **Erken biten kayıt:** söylenmemiş kısım yanlış değil "ölçülemedi" sayılır; çok eksikse yüzde çıkmaz.
- Ödev kayıtları değişmedi: yalın ses orada hâlâ saklanmaz (2. dilim).

## 12. Senden gereken kararlar

Yalnız ilki 1. dilimi bekletir. Öbürlerinde önerimle ilerlerim; istediğini değiştir.

| # | Karar | Önerim | Ne zaman |
|---|---|---|---|
| 1 | 1. dilime başlansın mı? | Evet | Şimdi |
| 2 | Puanlı kayıtta kendi partisi duyulsun mu? | Hayır; rehberli kayıt puansız kalsın | 1. dilim |
| 3 | Partisyon puanı nasıl toplansın? | Ortanca ve kişi sayısı | 2. dilim |
| 4 | Partisyon yüzdelerini kim görsün? | Önce şef ve partisyon şefi, 3. dilimde bütün koro | 2. dilim |
| 5 | Partiyi hangi kayıt temsil etsin? | Şefin seçtiği tek kayıt, sonra bütün grup | 2. dilim |

## 13. Bilinmeyenler

- Ölçüm gerçek korist sesinde, vibratoda ve sözlü söyleyişte denenmedi. Sözlü bölümde ünsüzler yüzünden daha çok nota "ölçülemedi" çıkabilir.
- Dört telefondan gelen seslerin ne kadar iyi oturacağı bilinmiyor; 1. dilim yalnız tek telefonu gösterir.
- 2 dakikalık kaydın telefonda kaç saniyede analiz edileceği ölçülmedi.
- Kendi partisini duymadan söylemenin koristlere zor gelip gelmediği provada görülür.
- Hukuki değerlendirme yapılmadı.
- Hiçbir şef, korist ya da eğitimci bu kurguyu görmedi.
