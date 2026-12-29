#!/bin/bash
# Kısa sözler (S…): Gökçe Deniz ekranda yokken söyler, görüntüde sakallı jüri vardır; ağzı kapalı olduğu için video üretilmedi.
# S01–S06 onay: baş sallama filmi; söz filmin ilk karesinde başlar ve söz bitince yaklaşık 0,4 sn sonra biter, övgü gecikmesin diye. S07–S09: dinleme döngüsünün bir parçası. Ses: okuyuslar3/ (eleven_v4, ikişer okunuş; ilki kullanıldı).
set -euo pipefail
cd "$(dirname "$0")"; D=../../assets/jury
yap(){ # ad, okunuş, görüntü, görüntünün başı, süre, sesin gecikmesi (ms)
  local g; g=$(ffmpeg -hide_banner -i "okuyuslar3/$2.mp3" -af ebur128 -f null - 2>&1 | awk '/^ +I:/{v=$2} END{printf "%.1f", -18.3-v}')
  ffmpeg -v error -y -ss "$4" -t "$5" -i "klipler3/$3.mp4" -i "okuyuslar3/$2.mp3" \
    -filter_complex "[1:a]volume=${g}dB,alimiter=limit=0.7:level=0,adelay=${6:-100}:all=1,apad,atrim=0:$5,afade=t=out:st=$(echo "$5-0.12" | bc):d=0.12,aresample=48000,aformat=channel_layouts=stereo[a]" \
    -map 0:v:0 -map '[a]' -c:v libx264 -preset slow -profile:v high -pix_fmt yuv420p -crf 26 -c:a aac -b:a 128k -movflags +faststart -map_metadata -1 "$D/$1.mp4"
}
yap S01-evet-guzel S01-1 J3-P-onay 0.2 1.7 0 &
yap S02-iste-bu S02-1 J3-P-onay 0.2 1.7 0 &
yap S03-harika S03-1 J3-P-onay 0.2 1.7 0 &
yap S04-cok-basarili S04-1 J3-P-onay 0.2 1.7 0 &
yap S05-tam-yerinde S05-1 J3-P-onay 0.2 2.05 0 &
yap S06-cok-guzel-oldu S06-1 J3-P-onay 0.2 1.7 0 &
yap S07-agzina-saglik S07-1 J3-P-dinliyor 0 2.8 &
yap S08-daha-uzunu S08-1 J3-P-dinliyor 2 2.6 &
yap S09-en-uzunu S09-1 J3-P-dinliyor 4 2.8 &
wait
