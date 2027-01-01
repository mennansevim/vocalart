# Koro sunucusu (ADR-041)

Supabase: kimlik, üyelik, davet, ödev, durum, geri bildirim ve yetki.
Dosyalar (MIDI, PDF, kayıt, sesli not) koronun Google Drive'ında; uygulama
Drive'a yalnız Edge Function'ın verdiği tek seferlik yükleme adresiyle yazar,
dosyaları yalnız `media` fonksiyonu izin kontrolünden sonra okur.

## Yerelde çalıştırma

```bash
supabase start -x studio,imgproxy,realtime,storage-api,logflare,vector,supavisor,postgres-meta
supabase test db                      # pgTAP: izolasyon, katılım, takvim/yanıt/hazırım kuralları
supabase status -o env                # API_URL, PUBLISHABLE_KEY, SECRET_KEY, MAILPIT_URL
```

Uygulama yalnız sunucu adresi verilirse çevrimiçi koroyu açar:

```bash
flutter run --dart-define=SUPABASE_URL=<API_URL> --dart-define=SUPABASE_KEY=<PUBLISHABLE_KEY>
```

Giriş e-postaları yerelde Mailpit'e düşer (`MAILPIT_URL`). Şablon
`templates/sign_in_code.html` 6 haneli kodu gösterir; uzak projeye de aynı
şablon (magic link + confirmation) girilmeli.

Sunucu kodu entegrasyon testi (isteğe bağlı, kullanıcı oluşturur; paylaşılan
projeye bağlamayın):

```bash
RESONIA_SUPABASE_URL=<API_URL> RESONIA_SUPABASE_KEY=<PUBLISHABLE_KEY> \
RESONIA_SUPABASE_SECRET=<SECRET_KEY> RESONIA_MAILPIT_URL=<MAILPIT_URL> \
RESONIA_FUNCTIONS_URL=<API_URL>/functions/v1 \
flutter test --no-pub test/choir/online_backend_integration_test.dart
```

## Koristin kendi bilgisi (KORO-KIMLIK-01, uzak projede yok)

`member_cards` ve `member_photos`: koristin girdiği doğum günü ve fotoğraf.
Yalnız kendisi ve şef okur; fotoğraf `member_photo()` ile gelir. Uygulama
bunu `--dart-define=MEMBER_CARD_SERVER=true` olmadan sormaz. Yayın sırası:
`docs/product/KORO_KIMLIK_GIZLILIK_TASLAGI_2027-01-01.md`.

## Yalnız şefin gördüğü eser (KORO-GIZLI-01, 2027-01-01'den beri uzak projede)

`20270101140000_hidden_works.sql`: gövdesinde `"hidden": true` olan eser, MIDI ve
kaynak satırını ve dosyasını yalnız şef okur. Uygulama bunu çevrimiçi koroda
`--dart-define=HIDDEN_WORKS_SERVER=true` ile derlenince sunar. Migration'ı
olmayan bir sunucuda bu bayrağı açmayın: uygulama "Yalnız şef" der ama sunucu
eseri koroya gösterir.

`20270101120000_exam_results.sql` ve `20270101130000_member_cards.sql` uzak projede
yok ve ayrı onay bekliyor. Tarihleri uygulanmış son migration'dan eski; onaylanınca
`supabase db push --include-all` gerekir, o da bekleyenlerin hepsini gönderir.

## Edge Functions

- `drive-oauth`: şef tarayıcıda koro hesabıyla Google'a izin verir
  (`drive.file`); refresh token Vault'ta. İzinde yalnız koro klasörü açılır,
  alt klasörler ilk yüklemede (`_shared/layout.ts`, id'ler `choir_drive.folders`
  önbelleğinde):

  ```
  Vocalart/<Koro>/                       (koro klasörü choirId app property ile bulunur)
    Eserler/<Eser>/MIDI ve nota/         repertuvar (upload: kind=repertoire, work)
    Eserler/<Eser>/Kayıtlar/<Parti>/     "2026-11-10 · Ad · Ödev · deneme N.wav",
                                          sesli not: "… · Ad notu · Korist.wav"
    Kaynaklar/Notalar | Prova kayıtları | Diğer   (repertoire + shelf, work yok)
  ```

  Eser adı büyük/küçük harf duyarsız tek klasördür; korist kaydının partisi
  sunucudaki üyelikten gelir, sesli notta `part` istemciden.
- `media`: `upload` (izin + Drive yükleme adresi), `finalize` (dosya bu
  medya kaydına mı ait, boyut doğru mu), `GET /media/<id>` (`can_read_media`).
- `account`: `POST /account/delete` hesap silme. Şef korosu dururken 409;
  kişinin kendi dosyaları koro Drive'ından kalıcı silinir, sonra
  `_delete_account` (service role) kullanıcıyı ve bağlı satırları siler. Drive
  hata verirse hesap kalır (502); o ana kadar silinen dosyalar gider, yeniden
  denemede Drive'da olmayan dosya sorun değildir.

- `verify-subscription`, `app-store-notifications`, `play-store-notifications`:
  Premium aboneliği (PAY-02). Sözleşme, sırlar, mağaza ve deploy adımları
  `IAP_SETUP.md`'de; henüz deploy edilmedi. Ağsız testleri:
  `cd supabase/functions && deno test -A tests/app_store_test.ts
  tests/play_store_test.ts tests/subscription_core_test.ts
  tests/subscription_ownership_test.ts`.

- `parent-consent`: 13–17 yaş veli e-posta onayı (CONSENT-01); kurallar,
  sözleşme, sırlar ve deploy sırası `PARENTAL_CONSENT.md`'de. Migration
  uygulanınca doğum yılı beyan etmemiş hesaplar koro kuramaz/katılamaz.

Gerçek Google ile yerel deneme (sırlar `functions/.env.local`, git dışı):
`supabase functions serve --env-file supabase/functions/.env.local`; secret key
ile test şefi/korist oluştur, `create_choir` → `drive-oauth/start` adresini
koro hesabı tarayıcıda onaylar (10 dk geçerli); sonra `media/upload` →
`uploadUrl`'e PUT → `finalize` → `GET`. Betikler repoda değil.

Yerelde Google yerine disk klasörü (yalnız yerel adreste çalışır):

```bash
cat > /tmp/functions.env <<'ENV'
RESONIA_DEV_DRIVE=1
FUNCTIONS_PUBLIC_URL=http://127.0.0.1:54321/functions/v1
DRIVE_STATE_SECRET=local-only
ENV
supabase functions serve --env-file /tmp/functions.env
```

Deno testleri (yerel veritabanı + disk Drive):

```bash
cd supabase/functions && SUPABASE_URL=<API_URL> SUPABASE_ANON_KEY=<ANON_KEY> \
  SUPABASE_SERVICE_ROLE_KEY=<SERVICE_ROLE_KEY> deno test -A tests/
```

`tests/drive_oauth_test.ts` veritabanı ve Google istemez:
`deno test --allow-env --allow-net --no-check tests/drive_oauth_test.ts`.

Uzak proje (2026-11-11): `vocalart-koro`, ref `wyzbfossrdvnocgsnfuw`, bölge
ap-south-1 (Mumbai). 7 migration yüklü (son: 20261112120100), `media`/`drive-oauth`/`account`
deploy edili, 4 sır girili; OAuth istemcisinde uzak yönlendirme
`https://wyzbfossrdvnocgsnfuw.supabase.co/functions/v1/drive-oauth/callback`.
Güncelleme: `supabase db push --linked`, `supabase functions deploy media
drive-oauth account --project-ref wyzbfossrdvnocgsnfuw --use-api`. SMTP (Resend,
`koro@mail.vocalart.app`) ve 6 haneli kod şablonları panelden kuruldu
(2026-11-11); `config push` kullanılmadı, uzak auth ayarı panelde.

Gizlilik sayfaları `site/` → Cloudflare Pages `vocalart` → `https://vocalart.app`
(güncelleme: `npx wrangler pages deploy site --project-name vocalart`). Google
OAuth uygulaması "In production" (2026-11-11).

Uzak projede gereken sırlar: `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` (Google
Cloud "Web application" OAuth istemcisi; yönlendirme adresi
`<FUNCTIONS_PUBLIC_URL>/drive-oauth/callback`), `DRIVE_STATE_SECRET`,
`FUNCTIONS_PUBLIC_URL`. OAuth onay ekranı "In production" olmalı (Testing'de
refresh token 7 günde düşer).

İsteğe bağlı `DRIVE_REDIRECT_URI`: Google'ın izin sayfasında proje ref'i yerine
okunur adres. Sıra önemli, yoksa bağlama bozulur:

1. `drive-oauth` deploy (uygulamaya dönüş bağlantısı; eski uygulama site sayfasını görür).
2. `site/` yayını: `/drive-izin`, `site/_redirects` ile fonksiyona gider.
3. Google Cloud'da `Vocalart Drive` istemcisine (geliştirici
   hesabının `vocalart` projesi) `https://vocalart.app/drive-izin`
   yönlendirme adresi eklenir; eskisi kalır. `vocalart.app` OAuth
   uygulamasının yetkili alan adlarında da olmalı.
4. `supabase secrets set DRIVE_REDIRECT_URI=https://vocalart.app/drive-izin`.

## Kurallar

- Tablolara doğrudan yazım policy'si yok; her değişiklik rol kontrollü
  `SECURITY DEFINER` fonksiyonla (`migrations/`).
- Kural kaynağı `lib/choir/domain/choir_access.dart` ile aynı; birini
  değiştiren diğerini ve iki test setini günceller.
