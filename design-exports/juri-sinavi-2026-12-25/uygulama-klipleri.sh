#!/bin/bash
# Provadaki klipleri uygulamaya hazırlar: assets/jury/. Sözlerin sesi olduğu gibi kopyalanır, görüntü yeniden sıkıştırılır.
# Sessiz kliplerden (dinleme, çalma, kapı) ses kanalı atılır: mikrofon açıkken oynarlar, ses oturumuna dokunmasınlar.
set -euo pipefail
cd "$(dirname "$0")"; D=../../assets/jury
soz(){ ffmpeg -v error -y -i "$1" -map 0:v:0 -map 0:a:0 -c:v libx264 -preset slow -profile:v high -pix_fmt yuv420p -crf 28 -c:a copy -movflags +faststart -map_metadata -1 "$D/$2.mp4"; }
sessiz(){ ffmpeg -v error -y -i "$1" -map 0:v:0 -an -c:v libx264 -preset slow -profile:v high -pix_fmt yuv420p -crf "$3" -movflags +faststart -map_metadata -1 "$D/$2.mp4"; }
# Kadının klipleri: yakasına Vocalart broşu işlenir (bros/bros.py; resmi bros/ciz.py çizer). opencv-python-headless, numpy, pillow ister.
brosl(){ "${PY:-python3}" bros/bros.py "$1" "$D/$2.mp4" "$3"; }
export -f soz sessiz brosl; export D
"${PY:-python3}" bros/mikrofon-sil.py
{
  # A09: eserden sonraki "daha pesten" adımıyla birlikte çıktı (SINAV-GECMIS-01).
  for f in klipler2/J2-A*.mp4; do b=$(basename "$f" .mp4); [ "$b" = J2-A09-eser-bitti ] || [ "$b" = J2-A08-eser-yeterli ] || echo "brosl $f ${b#J2-} 28"; done
  # A08'deki iki yaka mikrofonu önce silinir (bros/mikrofon-sil.py).
  echo "brosl bros/J2-A08-mikrofonsuz.mp4 A08-eser-yeterli 28"
  for f in klipler3/J3-P0[1-7]*.mp4 klipler3/J3-P1[456]*.mp4 klipler3/J3-Y*.mp4; do b=$(basename "$f" .mp4); echo "soz $f ${b#J3-}"; done
  echo "brosl klipler3/J3-A-dinliyor.mp4 A-dinliyor 23"
  for k in P-dinliyor P-caliyor-kisa P-caliyor-orta; do echo "sessiz klipler3/J3-$k.mp4 $k 23"; done
  echo "sessiz kapi/kapi-acilis.mp4 kapi 26"
} | xargs -P 4 -I{} bash -c '{}'
# P08'in yalnız ilk cümlesi: uygulamada beş seslik dizi yerine tek tek sesler sorulur. 2,88. saniyede ağız kapalı ve ses yok.
# P09 ("yarım ses yukarıdan") bu yüzden uygulamada kullanılmaz.
ffmpeg -v error -y -i klipler3/J3-P08-ses-alistirmasi.mp4 -t 2.88 -map 0:v:0 -map 0:a:0 -c:v libx264 -preset slow -profile:v high -pix_fmt yuv420p -crf 28 -c:a aac -b:a 128k -movflags +faststart -map_metadata -1 "$D/P08-ses-alistirmasi.mp4"
# Durağan kareler: klip açılana kadar ve açılamazsa görünür. Döngünün ve kapının ilk karesidir, geçişte sıçrama olmaz.
for k in A P; do ffmpeg -v error -y -i "$D/$k-dinliyor.mp4" -frames:v 1 -q:v 4 "$D/$k.jpg"; done
ffmpeg -v error -y -i "$D/kapi.mp4" -frames:v 1 -q:v 4 "$D/kapi.jpg"
