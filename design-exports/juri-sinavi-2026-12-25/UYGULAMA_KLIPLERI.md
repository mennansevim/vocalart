# `assets/jury` klasöründeki klipler (SINAV-JURI-01)

Deneme sınavındaki iki jüri üyesi. İkisi de kurgusaldır; görüntü ve ses yapay zekâ ile üretildi (ElevenLabs, kullanıcının hesabı, Aralık 2026).
Uygulamada "Yapay zekâ" etiketiyle gösterilir.

- `A…` karşılayan üye (ses: Gökçe Deniz), `P…` ve `Y…` piyanodaki üye (ses: Pehlevan). Sözler: `metin2.js`, uygulamada `jury_lines.dart`.
- `X-dinliyor` sessiz dinleme döngüsü, `X-onay` baş sallama, `P-caliyor-*` piyano çalma, `kapi` salonun kapısı. Bunlarda ses kanalı yoktur:
  mikrofon açıkken de oynarlar.
- `*.jpg` döngünün ve kapının ilk karesidir; klip açılana kadar görünür.
- Kaynak ve yapım: `design-exports/juri-sinavi-2026-12-25/` (`JURI2.md`, `uygulama-klipleri.sh`). Klip değişirse `jury_player.dart`
  içindeki saniyeler yeniden ölçülmelidir.
