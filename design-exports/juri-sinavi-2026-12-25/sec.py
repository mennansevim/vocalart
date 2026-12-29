#!/usr/bin/env python3
"""Seçilen okuyuşları okuyuslar/ içinden alır, düzeyler, sessizlik ekler, sesler/ içine WAV yazar."""
import json, os, re, subprocess
os.chdir(os.path.dirname(os.path.abspath(__file__)))
# Kullanıcının seçimi, 29 Aralık 2026.
SECIM = dict(A01=2, A01b=2, A02=1, A03=2, A04=1, A05=2, A06=1, A07=2, A08=1, A09=1, A10=2,
             P01=2, P02=1, P03=1, P04=2, P05=1, P06=1, P07=1, P08=1, P09=1, P10=2, P11=1, P12=1, P13=1)
HEDEF, TEPE, BAS, SON = -19.0, -1.5, .6, 1.0  # LUFS, dBTP, saniye, saniye

def ff(*a):
    r = subprocess.run(['ffmpeg', '-hide_banner', '-y', *a], capture_output=True, text=True)
    assert r.returncode == 0, r.stderr[-600:]
    return r.stderr

def olc(yol):
    m = json.loads(re.findall(r'\{[^{}]*\}', ff('-i', yol, '-af', 'loudnorm=print_format=json', '-f', 'null', '-'))[-1])
    return float(m['input_i']), float(m['input_tp'])

os.makedirs('sesler', exist_ok=True)
adlar = re.findall(r"^  '([AP]\d\d\w?-[\w-]+)':", open('metin.js').read(), re.M)
assert {a.split('-')[0] for a in adlar} == set(SECIM)
for ad in adlar:
    kaynak = f"okuyuslar/{ad}-{SECIM[ad.split('-')[0]]}.mp3"
    kazanc = HEDEF - olc(kaynak)[0]
    ff('-i', kaynak, '-af', f'aresample=48000,volume={kazanc}dB,alimiter=limit={10 ** (TEPE / 20)}:level=0:latency=1,'
       f'adelay={int(BAS * 1000)}:all=1,apad=pad_dur={SON}', '-ac', '1', '-c:a', 'pcm_s16le', f'sesler/{ad}.wav')
    i, tp = olc(f'sesler/{ad}.wav')
    sn = float(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', f'sesler/{ad}.wav']))
    print(f'{ad:21} {SECIM[ad.split("-")[0]]}. okuyuş  {kazanc:+5.1f} dB → {i:6.1f} LUFS  tepe {tp:5.1f}  {sn:5.2f} sn')
