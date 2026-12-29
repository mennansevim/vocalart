#!/usr/bin/env python3
"""2. jüri: bütün okunuşları düzeyler, konuşmayı 0,2 sn öncesi ve 0,3 sn sonrasıyla keser; sesler2/ içine WAV yazar, video kredisini hesaplar."""
import array, glob, json, math, os, re, subprocess
from concurrent.futures import ThreadPoolExecutor
os.chdir(os.path.dirname(os.path.abspath(__file__)))
HEDEF, TEPE, HZ, ESIK, KREDI = -19.0, -1.5, 48000, 200, 303
os.makedirs('sesler2', exist_ok=True)
def ff(*a):
    r = subprocess.run(['ffmpeg', '-hide_banner', '-y', *a], capture_output=True); assert r.returncode == 0, r.stderr[-500:]; return r
def isle(y):
    ad = os.path.basename(y)[:-4]
    m = json.loads(re.findall(r'\{[^{}]*\}', ff('-i', y, '-af', 'apad=whole_dur=3.5,loudnorm=print_format=json', '-f', 'null', '-').stderr.decode())[-1])
    pcm = array.array('h', ff('-i', y, '-af', f"aresample={HZ},volume={HEDEF - float(m['input_i'])}dB,alimiter=limit={10 ** (TEPE / 20)}:level=0:latency=1", '-ac', '1', '-f', 's16le', '-').stdout)
    # 10 ms'lik pencerelerin tepesi
    p = HZ // 100; t = [max(map(abs, pcm[i:i + p])) for i in range(0, len(pcm), p)]
    ses = [i for i, v in enumerate(t) if v > ESIK]; b, s = ses[0] * p, min(len(pcm), (ses[-1] + 1) * p)
    on, son = int(.2 * HZ), int(.3 * HZ)
    a = pcm[max(0, b - on):min(len(pcm), s + son)]
    a = array.array('h', [0] * (on - min(b, on))) + a + array.array('h', [0] * (son - min(len(pcm) - s, son)))
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 's16le', '-ar', str(HZ), '-ac', '1', '-i', '-', f'sesler2/{ad}.wav'], input=a.tobytes(), check=True)
    sn = len(a) / HZ; return ad, round(sn, 2), math.ceil(sn) * KREDI
with ThreadPoolExecutor(6) as h: L = sorted(h.map(isle, glob.glob('okuyuslar2/*.mp3')))
json.dump({a: [s, k] for a, s, k in L}, open('sesler2/sureler.json', 'w'), indent=1)
S = {}
for a, s, k in L: S.setdefault(a[:-2], []).append((s, k))
for i, v in S.items(): print(f'{i:20}', *(f'{s:5.2f} sn {k:5}' for s, k in v))
def top(q, f): 
    x = sorted((f(k for _, k in v) for i, v in S.items() if q(i)), reverse=True); return sum(x), sum(x) - sum(x[:10]) / 2
for ad, q in (('A+P', lambda i: i[0] != 'Y'), ('Y', lambda i: i[0] == 'Y')): print(ad, 'ucuz okunuş', top(q, min), 'pahalı', top(q, max))
