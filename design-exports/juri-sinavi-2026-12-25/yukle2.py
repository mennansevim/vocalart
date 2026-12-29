#!/usr/bin/env python3
"""sesler2/ kayıtlarını video için hazırlar: saniye sınırını en çok 0,13 sn aşanların baş ve son sessizliğini kısaltır (kredi yukarı yuvarlanır)."""
import json, math, os, subprocess
os.chdir(os.path.dirname(os.path.abspath(__file__))); os.makedirs('yukle2', exist_ok=True)
S = json.load(open('sesler2/sureler.json')); C = {}
for ad, (sn, _) in S.items():
    if ad[0] == 'Y': continue
    sn = float(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', f'sesler2/{ad}.wav']))
    alt = math.floor(sn); fazla = sn - (alt - .01) if 0 < sn - alt <= .13 else 0
    bas = min(.05, fazla / 2)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{bas:.3f}', '-t', f'{sn - fazla:.3f}', '-i', f'sesler2/{ad}.wav', '-c:a', 'pcm_s16le', f'yukle2/{ad}.wav'], check=True)
    y = float(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', f'yukle2/{ad}.wav']))
    C[ad] = [round(y, 3), math.ceil(y) * 303]
json.dump(C, open('yukle2/sureler.json', 'w'), indent=1)
for k in (1, 2):
    x = sorted((v[1] for a, v in C.items() if a.endswith(f'-{k}') and not a.startswith(('A01b', 'P02'))), reverse=True)
    print(k, 'numaralı okunuşlar', len(x), 'video, tam', sum(x), 'indirimli', sum(x) - sum(x[:9]) / 2)
