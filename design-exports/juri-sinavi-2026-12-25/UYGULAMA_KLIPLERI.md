# `assets/jury` klasöründeki klipler (SINAV-JURI-01)

Deneme sınavındaki iki jüri üyesi. İkisi de kurgusaldır; görüntü ve ses yapay zekâ ile üretildi (ElevenLabs, kullanıcının hesabı, Aralık 2026).
Uygulamada "Yapay zekâ" etiketiyle gösterilir.

- `A…` karşılayan üye (ses: Gökçe Deniz), `P…` ve `Y…` piyanodaki üye (ses: Pehlevan). Sözler: `metin2.js`, uygulamada `jury_lines.dart`.
- `S…` kısa sözler: ses Gökçe Deniz, görüntü piyanodaki üye. O sırada ağzı kapalıdır; başını sallar (S01–S06, `J3-P-onay`)
  ya da dinler (S07–S09). Yapımı: `yan-sozler.sh`, okunuşlar `okuyuslar3/`. S01–S06 yalnız baştan sona doğru ölçülen cevaba söylenir.
- `X-dinliyor` sessiz dinleme döngüsü, `P-caliyor-*` piyano çalma, `kapi` salonun kapısı. Bunlarda ses kanalı yoktur:
  mikrofon açıkken de oynarlar.
- `*.jpg` döngünün ve kapının ilk karesidir; klip açılana kadar görünür.
- Kaynak ve yapım: `design-exports/juri-sinavi-2026-12-25/` (`JURI2.md`, `uygulama-klipleri.sh`). Klip değişirse `jury_player.dart`
  içindeki saniyeler yeniden ölçülmelidir.
