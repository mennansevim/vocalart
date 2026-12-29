#!/usr/bin/env python3
"""2. jürinin ElevenLabs dışa aktarımını (zaman sırası) sözlerle eşler, okuyuslar2/ içine adıyla kopyalar."""
import os, re, shutil, subprocess, sys
os.chdir(os.path.dirname(os.path.abspath(__file__)))
KAYNAK = '../../juri_voices/ElevenLabs_Export_2026-12-29T00_16_02'
soz = dict(re.findall(r"^  '([APY]\d\d\w?-[\w-]+)': '(.*)',$", open('metin2.js').read(), re.M))
ids = [i for i in soz if i not in ('A01-karsilama', 'A01b-adiniz')]  # bu dördü ayrı indirilir
sn = lambda y: float(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', y]))
d = sorted(os.listdir(KAYNAK), key=lambda a: (a[11:30], '(1)' in a))
assert len(d) == 2 * len(ids), (len(d), len(ids))
os.makedirs('okuyuslar2', exist_ok=True)
for n, i in enumerate(ids):
    a, b = d[2 * n], d[2 * n + 1]
    assert ('Gökçe' in a) == ('Gökçe' in b) == (i[0] == 'A'), (i, a, b)
    s = [sn(f'{KAYNAK}/{x}') for x in (a, b)]
    for k, x in enumerate((a, b), 1): shutil.copyfile(f'{KAYNAK}/{x}', f'okuyuslar2/{i}-{k}.mp3')
    print(f'{i:20} {a[23:30]} {b[23:30]}  {s[0]:5.2f} {s[1]:5.2f}  kar {len(soz[i]):3}  kar/sn {len(soz[i])/s[0]:4.1f} {len(soz[i])/s[1]:4.1f}')
