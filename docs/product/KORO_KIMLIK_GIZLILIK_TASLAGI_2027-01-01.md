# Koristin doğum günü ve fotoğrafı: gizlilik metni taslağı ve yayın sırası

Durum: **taslak, yayımlanmadı.** Site, sunucu ve veli e-postası değişmedi.
Hukuk incelemesi yapılmadı. Ekran ve sunucu kuralı: `KORO_KIMLIK_2027-01-01.md`.

## 1. Siteye eklenecek metin

**gizlilik.html, §3 "Çevrimiçi koro" tablosu, yeni satır**

> | Girersen: doğum günün (yılı isteğe bağlı) ve fotoğrafın | Koronun şefinin panosu: doğum günü hatırlatması, yaş ortalaması ve seni tanıması. Yalnız sen ve şef görür. İstediğin zaman değiştirebilir ya da kaldırabilirsin |

**gizlilik.html, §4 Supabase maddesi:** "üyelik, ödev" yerine "üyelik, girdiysen doğum günün ve fotoğrafın, ödev".

**gizlilik.html, §5, yeni madde**

> Koroya girdiğin doğum günü ve fotoğraf, sen kaldırınca, korodan ayrılınca, koro ya da hesabın silinince sunucudan silinir. Şefin telefonundaki kopya, o telefon koroyu bir sonraki yenilediğinde silinir.

**gizlilik.html, §5, şefin notları için yeni madde**

> Şef, koristleri hakkında kendi telefonunda not, doğum günü ve resim tutabilir. Bunlar sunucuya gönderilmez.

**privacy.html, aynı yerlere**

> | If you enter them: your birthday (the year is optional) and your picture | The choir conductor's overview: birthday reminders, the average age and knowing you by face. Only you and the conductor see them. You can change or remove them at any time |

> The birthday and picture you enter for a choir are deleted from the server when you remove them, leave the choir, or the choir or your account is deleted. The copy on the conductor's phone is deleted the next time that phone refreshes the choir.

> A conductor may keep notes, birthdays and pictures of their singers on their own phone. These are not sent to the server.

## 2. Veli onayı (13–17 yaş)

Bugünkü veli metni doğum gününü ve fotoğrafı saymıyor. Sunucu bu yüzden 18 yaşından küçük koristin kartını kabul etmez; uygulama "Velinin onayı doğum gününü ve fotoğrafı kapsamıyor" der. Açmak için:

1. `supabase/functions/_shared/consent_core.ts` ve `site/veli-onayi.html` içindeki metne eklenir: "isterse koro şefine gösterilen doğum gününü ve fotoğrafını".
2. `CONSENT_VERSION` en az `2027-01-01` yapılır; sunucu bu sürümü arar.
3. **Karar gerekir:** eski metne onay vermiş veliden yeniden nasıl onay alınacak? Bugünkü akış onaylanmış hesaba ikinci bağlantı göndermez.

## 3. Yayın sırası (her adım ayrı onay ister)

1. Gizlilik metni yayımlanır.
2. `supabase/migrations/20270101130000_member_cards.sql` uzak projeye uygulanır; `supabase/tests/member_cards_test.sql` gerçek pgTAP ile koşulur.
3. Uygulama `--dart-define=MEMBER_CARD_SERVER=true` ile derlenir ve iki gerçek hesapla denenir. Bu bayrak yoksa uygulama kartı ne sorar ne gösterir.
4. App Store gizlilik bildirimi gözden geçirilir: "Photos or Videos" ve doğum günü kullanıcıya bağlı veridir.
