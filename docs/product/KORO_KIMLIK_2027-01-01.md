# Koro kimliği: koristler, ses dengesi, eser seçimi

**Tarih:** 2027-01-01 · **Kod:** KORO-KIMLIK-01 · **Durum:** 1. ve 2. dilim kodda (commit edilmedi, yayımlanmadı); 3. dilim ve sonrası öneri.

**İstek (kullanıcı, 2027-01-01):** Şef koristlerin doğum günlerini girsin, hatırlatma gelsin. Yaş, genel yetenek ve ses aralığı (ses aralığı testinden taşınarak) görünsün. Bu ekran koro üyelerinin panosu olsun. Deneysel: notası verilen eserde zorlanılacak yerler gösterilsin ya da dört ses söyleyerek canlandırılsın; eser seçiminde kullanılsın. Geniş aralıklı koristlerden bas/tenor ya da alto/soprano söyleyebilecekler gösterilsin.

**Ek istek (aynı gün):** Kullanışlı bir pano; şef bu tek ekrana bakarak koro hakkında her şeyi görsün. Görsel tasarım iyileşsin, koristlerin resimleri yüklenebilsin.

## 1. Kararlar

| Konu | Karar | Neden |
|---|---|---|
| Kim görür | Yalnız şef | Yaş ve gözlem kişisel bilgidir; korist listesi herkese açık kalır. |
| Nerede durur | Şefin yazdıkları ve eklediği resimler yalnız onun telefonunda | Koro paketine ve eşitlemeye girmez. |
| Koristin kendi bilgisi | Çevrimiçi korist doğum gününü ve fotoğrafını Koro sayfasından kendisi girer; göndermeden önce koroda kullanılacağını ve şefin göreceğini okur | Kullanıcı isteği, 2027-01-01. Sunucuda durur, yalnız kendisi ve şef okur (partisyon şefi ve diğer koristler okumaz). Panoda şefin yazdığından önce gelir; kaldırılırsa şefin notu geri görünür. |
| Doğum günü | Gün ve ay zorunlu, yıl isteğe bağlı | Yıl yoksa kutlama çalışır, yaş "bilinmiyor" kalır. Hesaptaki doğum yılı **kullanılmaz**: veli onayı için alındı. |
| Ses aralığı | Koristin paylaştığı test kendiliğinden gelir; şef duyduğu aralığı ayrıca yazabilir | İkisi ayrı gösterilir, birleştirilmez. Hesapta yeni olan kullanılır, hangisi olduğu yazılır. |
| Resim | Şef korist kartından ekler, değiştirir, siler; yüzü daireye kendisi yerleştirir | Yalnız kesilen kare saklanır (480 piksel, yeni PNG). Özgün fotoğraf, çekildiği yer ve tarih saklanmaz. Telefonun kendi resim seçicisi açılır; uygulama yalnız seçilen resmi görür. |
| Yetenek | Yedi başlık, üç basamak, şefin gözlemi | Toplam puan, sıralama ve "en iyi korist" yoktur. |
| Ses türü | Uygulama söylemez | "Bu notalara ulaşıyor" der. Partiyi şef belirler. |
| Bilinmeyen | Sıfır ya da "yapamaz" sayılmaz | Her toplam kaç kişiden çıktığını yazar: "12 / 18 kişi". |
| Uygulamada olmayan korist | Şef adıyla ekleyebilir, sonra üyeyle eşleştirir | Koronun tamamı uygulamaya girmeden de pano işe yarar. |

## 2. Şef ne sorar, ekran ne cevap verir

| Şefin sorusu | Cevap |
|---|---|
| Bu hafta kimin doğum günü var, kaç yaşına giriyor? Provaya denk geliyor mu? | Doğum günleri, bildirim |
| Kaç sopranom, altom, tenorum, basım var? Biri gelmezse parti ne olur? | Ses dengesi |
| Koro kaç yaşında? Partiler arasında yaş farkı var mı? Sesi değişme çağında kim var? | Yaş |
| Tenorlarım en tizde nereye kadar çıkıyor; kaç kişi çıkıyor? | Parti aralığı: herkesin ulaştığı notalar, en az bir kişinin ulaştığı notalar |
| Kim partisini tek başına tutar? Hangi partide öyle biri yok? | Yetenek tablosu |
| Kim iki partide söyleyebilir? | İki parti listesi |
| Yanlış partide duran var mı? | "Aralığı öteki partiye daha yakın" |
| Bu eser bize uyar mı? Kim nerede zorlanır? | Eser uyumu |
| Yarım ses indirsek olur mu? | Ton önerisi |
| Hangi eseri seçeyim? | Eserlerin yan yana listesi |
| Bu eserde tenorlarım yetmiyor; kim destek olur? | Aynı ses grubundaki öteki partiden o hatta ulaşanlar (tenora bas, altoya soprano) |
| Sıradaki provaya kim geliyor, hangi parti boş kalıyor? | Sırada; parti tablosu; "… partisinde bir kişi kalıyor" |
| Ödevi kim tamamladı, kimi bekliyorum? | Ödevler |
| Kim uzun süredir ses vermiyor? | Son 3 ödeve hiç kayıt göndermeyenler |
| Dinlemem ya da onaylamam gereken ne var? | Sırada |
| Kim parti şefi, kim solo söyler, kim çalgı çalar, kim yeni geldi? | Roller ve yeni gelenler |
| Neyi bilmiyorum? | Eksikler listesi |

## 3. Ekranlar

Şefin **Üyeler** sekmesi **Pano** olur: **Özet**, **Koristler**, **Sesler**, **Eserler**. Sekmeler üstte sabit durur; dokunarak ya da yana kaydırarak geçilir. Özet ilk açılan bölümdür: parti seçilince rakamlar yerinde değişir, karşılaştırmak için sayfa açılmaz (KORO-PANO-SADE-01, 2027-01-02). Bugünkü davet, istek, parti ve Drive sayfası Koristler'de "Davet ve partiler" satırında aynen durur.

- **Özet**, yukarıdan aşağı:
  1. Koro yarım dairede yüzleriyle durur; yüze dokununca kartı açılır. Altında parti seçici: Tümü, Soprano, Alto, Tenor, Bas ve kişi sayıları. Seçilen partinin yüzleri öne çıkar; ikinci dokunuş tümüne döner.
  2. Kartlar, seçilen parti için: provaya geliyorum diyen ve yanıtlar, sıradaki ödevi tamamlayan ve beklenenler, çalışma günü, ses aralığı, yaş ortalaması ve dağılımı. Koro çevrimiçi değilse ödev kartında tarih yazar.
  3. Sırada: etkinlik, dinlenecek kayıtlar, katılma istekleri, en yakın doğum günü, konser.
  4. Bakılacak yerler: ilk üçü görünür, gerisi yerinde açılır.
- **Sesler:** partilerin aralığı, iki partide söyleyebilenler, güçlü olanlar.
- **Koristler süzgeci:** Parti şefi, Solo, Çalgı, Yeni gelen, Eksik bilgi; yalnız dolu olanlar görünür. Eksik bilgide her satır neyin eksik olduğunu yazar.
- **Parti renkleri** (`PartTone`): soprano mürdüm, alto kil, tenor petrol, bas açık mavi. Aynı renk yüz halkasında, tabloda, aralık çizgisinde ve listede kullanılır. Parti her yerde adıyla ya da baş harfiyle de yazılır; renk hiçbir zaman iyi ya da kötü demez.
- **Resmi olmayan korist** adının baş harfleriyle görünür.
- **Koristler:** yaklaşan doğum günleri; parti parti liste. Her satırda ad, yaş, aralık çubuğu. Dokununca korist kartı.
- **Korist kartı:** resim, doğum günü, yaş, aralığı ve dört partiye göre yeri, yedi gözlem, uygulamadan gelen işaretler (gönderdiği kayıt, hazır dediği ödev), çalgı, solo, not.
- **Eserler:** MIDI'si bağlı eserler, partisi en çok zorlanandan en rahatına. Dokununca eser uyumu.
- **Eser uyumu:** parti parti "En tiz La5: 3 / 8 kişi ulaşıyor"; zor ölçüler ve nedeni; ton önerisi; destek olabilecekler. Yapay sesle dinleme sayfanın altında sabit durur; zor yere dokununca bir önceki ölçüden başlayarak orayı söyler. Eserin kendi sayfasından da açılır.

## 4. Hesap kuralları

Hepsi sabit kurallıdır, yapay zekâ kullanılmaz. Eşikler **taslaktır**; eğitimci onayı yoktur.

- **Parti aralığı:** uygulamanın bugünkü sınırları (`VoicePart`): soprano Do4–La5, alto Fa3–Re5, tenor Do3–La4, bas Mi2–Mi4.
- **İki parti:** aralık iki partinin her birinin notalarının en az %80'ini kaplıyorsa. Yalnız kadın sesleri (soprano–alto) ve erkek sesleri (tenor–bas) kendi içinde karşılaştırılır; alto ile tenor karşılaştırılmaz (kullanıcı kararı, 2027-01-02). Aynı ayrım başka partiye yakınlıkta, eserde destek önerisinde ve korist kartında da geçerlidir. Yüzde, kapsanan yarım ses sayısından çıkar.
- **Başka partiye yakın:** aynı ses grubundaki öteki partiyi kendi partisinden en az 20 puan çok kaplıyorsa.
- **Eksik parti:** partide iki ya da daha az kişi varsa. En kalabalık parti en küçüğün iki katı ya da fazlasıysa.
- **Yaş:** 18 altı korist varsa aralık testinin sık yenilenmesi önerilir. Uygulama kimseye "sesi değişiyor" demez.
- **Eski test:** 180 günden eski aralık.
- **Provada boşalan parti:** en az bir kişi "gelemiyorum" dedi ve geriye en çok bir kişi kaldıysa. Yanıt vermeyen ve uygulamada olmayan korist gelebilir sayılır. Yanıt yoklama değildir.
- **Ödevi tamamlayan:** ödevin bütün parçaları gönderilmiş ve hiçbiri yeniden istenmemiş.
- **Ses vermeyen korist:** partisine verilmiş, katıldıktan sonra açılmış ve süresi bitmiş son 3 ödevin hiçbirine kayıt göndermemiş. Üçten az ödevde bir şey söylenmez.
- **Sıra:** koristler partiye, sonra Türk alfabesine göre sıralanır.
- **Yeni gelen:** son 30 günde katılan; koronun yarısından çoğu yeniyse yazılmaz.
- **29 Şubat:** artık olmayan yılda 28 Şubat'ta hatırlatılır.

### Eserde zor yer

Kaynak **MIDI** ve şefin onayladığı parti eşlemesidir. PDF ya da nota fotoğrafı okunmaz. Her ölçü için:

| Neden | Kural |
|---|---|
| Ulaşılamayan nota | Aralığı bilinen koristlerden en az biri ulaşamıyor; kaç kişi olduğu yazılır |
| Sınırda nota | Nota koristin sınırına iki yarım sesten yakın; partinin en az yarısı için |
| Büyük atlama | 8 yarım ses ve üstü; 6 yarım ses (üç tam ses) |
| Uzun cümle | Aynı partide 12 saniye ve üstü es yok. MIDI nefes işaretini taşımaz; nefes yeri notada varsa bu uyarı fazladır |
| Hızlı geçiş | Ölçüde en az 4 nota ve saniyede 5 nota ve üstü |
| Sürtünme | Başka bir partiyle yarım ses uzaklıkta, en az 0,25 saniye |
| Zor giriş | Sustuktan sonra girilen nota, önceki 2 saniyede hiçbir partide duyulmamış |
| Bölünme | Parti ikiye ayrılıyor ve dörtten az kişi var |

Aralığı bilinen kimse yoksa partinin genel sınırıyla karşılaştırılır ve bu açıkça yazılır. Sıralama önce ulaşamayan kişi, sonra neden sayısına göredir; "zorluk puanı" verilmez. Bir hat bir oktav yukarıda yazılmış görünüyorsa (tenor nota anahtarı gibi) önce şefe sorulur; yanıtı telefonda saklanır, o MIDI için bir daha sorulmaz; "Değiştir" ile yeniden sorulur.

**Ton önerisi:** −4 ile +3 yarım ses arasında, ulaşılamayan kişi × süre toplamı en küçük olan. Eşitlikte özgün tona en yakın olan.

## 5. Söyleyerek canlandırma

İki ayrı şey:

1. **Bu sürümde:** telefon eseri, koronun gerçek kişi sayısıyla yapay "a" sesiyle söyler. Her korist ayrı bir sestir; aralığı bilinen korist ulaşamadığı notada susar. Böylece tenorun zayıfladığı ölçü **duyulur**. Aynı partide en çok altı ses ayrı ayrı hesaplanır, fazlası gürlüğe eklenir. Aralığı bilinmeyen korist her notayı söyler. Partiler tek tek açılıp kapanır. Söz yoktur; gerçek insan sesi değildir ve öyle yazılır. Dışarı veri gitmez, ücreti yoktur.
2. **Sonra (karar gerekir):** sözlü, gerçekçi koro sesi. Ücretli bir ses üretim hizmeti ya da gerçek dört sesli kayıt ister; eserin telif durumu da sorulur. KORO-DORTSES-01'deki gerçek koro kayıtları bu işi daha doğru yapabilir.

## 6. Dilimler

1. **Korist panosu** (bu sürüm): profil, doğum günü bildirimi, yaş, aralık, yetenek, koro özeti.
2. **Eser uyumu** (bu sürüm, deneysel): zor yerler, ton, destek, yapay sesle dinleme.
3. **Yoklama** (öneri): provaya kim geldi; partinin eksik kaldığı prova; konser kadrosu. "Geliyorum" yanıtı yoklama değildir.
4. **Konser kadrosu ve oturma düzeni** (öneri): eser başına kim söylüyor, 1./2. ses dağılımı, sıralar.
5. **Koristin kendi doğum günü ve fotoğrafı** (kodda, kapalı): migration ve gizlilik metni hazır, yayımlanmadı. `MEMBER_CARD_SERVER` bayrağı açılana kadar uygulamada görünmez. 18 yaşından küçükler, veli metni bunu sayana kadar giremez. Metin ve yayın sırası: `KORO_KIMLIK_GIZLILIK_TASLAGI_2027-01-01.md`. Şefin gözlem ve notlarını sunucuya taşımak öneri değildir.
6. **Sözlü koro sesi** (karar gerekir): §5.

## 7. Sınırlar

- Şefin yazdıkları ve eklediği resimler yalnız bu telefondadır. Telefon yedeği alınmadan değişirse kaybolur. Çıkış yapınca silinmez, aynı hesapla geri gelir; koro ya da hesap silinince silinir. Korodan çıkıldığını yalnız sunucunun bu hesap için verdiği liste gösterir; yüklenemeyen liste notları silmez.
- Aralık testi uç notaları söyler, rahat söylenen bölgeyi değil. "Sınırda" kuralı bu yüzden taslaktır.
- Hatırlatma kendiliğinden açılmaz: ilk doğum günü girilince bir kez önerilir, izin şefin dokunuşuyla istenir.
- Bildirim telefonun kendisindedir; en yakın 24 doğum günü kurulur ve uygulama her açıldığında yenilenir.
- Resim seçme yalnız iOS simülatöründe denendi (bir HEIC örnek fotoğrafla). Gerçek telefon ve yan çekilmiş fotoğraf açık.
- Koristin kendi bilgisi gerçek sunucuda ve iki gerçek hesapla denenmedi.
- Gerçek telefon, gerçek koro ve eğitimci denemesi yapılmadı.
