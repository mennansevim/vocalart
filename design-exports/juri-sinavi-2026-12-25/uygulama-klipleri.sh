#!/bin/bash
# Provadaki klipleri uygulamaya hazırlar: assets/jury/. Sözlerin sesi olduğu gibi kopyalanır, görüntü yeniden sıkıştırılır.
# Sessiz kliplerden (dinleme, onay, çalma, kapı) ses kanalı atılır: mikrofon açıkken oynarlar, ses oturumuna dokunmasınlar.
set -euo pipefail
cd "$(dirname "$0")"; D=../../assets/jury
soz(){ ffmpeg -v error -y -i "$1" -map 0:v:0 -map 0:a:0 -c:v libx264 -preset slow -profile:v high -pix_fmt yuv420p -crf 28 -c:a copy -movflags +faststart -map_metadata -1 "$D/$2.mp4"; }
sessiz(){ ffmpeg -v error -y -i "$1" -map 0:v:0 -an -c:v libx264 -preset slow -profile:v high -pix_fmt yuv420p -crf "$3" -movflags +faststart -map_metadata -1 "$D/$2.mp4"; }
export -f soz sessiz; export D
{
  for f in klipler2/J2-A*.mp4; do b=$(basename "$f" .mp4); echo "soz $f ${b#J2-}"; done
  for f in klipler3/J3-P0[1-9]*.mp4 klipler3/J3-P10*.mp4 klipler3/J3-Y*.mp4; do b=$(basename "$f" .mp4); echo "soz $f ${b#J3-}"; done
  for k in A-dinliyor P-dinliyor A-onay P-onay P-caliyor-kisa P-caliyor-orta; do echo "sessiz klipler3/J3-$k.mp4 $k 23"; done
  echo "sessiz kapi/kapi-acilis.mp4 kapi 26"
} | xargs -P 4 -I{} bash -c '{}'
# Durağan kareler: klip açılana kadar ve açılamazsa görünür. Döngünün ve kapının ilk karesidir, geçişte sıçrama olmaz.
for k in A P; do ffmpeg -v error -y -i "$D/$k-dinliyor.mp4" -frames:v 1 -q:v 4 "$D/$k.jpg"; done
ffmpeg -v error -y -i "$D/kapi.mp4" -frames:v 1 -q:v 4 "$D/kapi.jpg"
