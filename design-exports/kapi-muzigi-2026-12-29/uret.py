"""Deneme sınavının kapı müziği (SINAV-JURI-01, 2026-12-29): J. S. Bach, Prelüd, Do majör, BWV 846.

Beste kamu malı (besteci 1750'de öldü). Alınan yer: ölçü 1–11; kapanış akoru (Do) düzenlemedir. Notalar bellekten yazıldı,
baskıyla karşılaştırılmadı. Ses yalnız design-exports/piyano-kayitlari-mennan-sevim (sahibinin kendi piyano kaydı); Fa♯4 ve La5 kaydı olmadığı
için komşu notadan perdesi kaydırıldı. Salon yankısı yapay efekttir. Çalıştır: python3 uret.py (standart kitaplık, ffmpeg)
"""
import importlib.util, os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('klasik', os.path.join(HERE, '../acilis-klasik-2026-12-28/uret.py'))
k = importlib.util.module_from_spec(spec); spec.loader.exec_module(k)
OLCU = ['C4 E4 G4 C5 E5', 'C4 D4 A4 D5 F5', 'B3 D4 G4 D5 F5', 'C4 E4 G4 C5 E5', 'C4 E4 A4 E5 A5', 'C4 D4 F4+ A4 D5',
        'B3 D4 G4 D5 G5', 'B3 C4 E4 G4 C5', 'A3 C4 E4 G4 C5', 'D3 A3 D4 F4+ C5', 'G3 B3 D4 G4 B4']
D = .205; SON = 3.6                                     # onaltılık; kapanışın tınlaması ve döngü arası (sn)

def kaydir(x, yarim):                                   # perdeyi yarım ses kaydırır (doğrusal ara değer)
    r = 2 ** (yarim / 12); n = int((len(x) - 2) / r)
    return [x[int(i * r)] * (1 - i * r % 1) + x[int(i * r) + 1] * (i * r % 1) for i in range(n)]

k._c['F4+'] = kaydir(k.nota('F4'), 1); k._c['A5'] = kaydir(k.nota('G5'), 2)
notalar, t = [], .05
for i, satir in enumerate(OLCU):
    n = satir.split(); d = D * (1.06 if i == len(OLCU) - 1 else 1)      # son ölçü biraz ağırlaşır
    for yari in (0, 8):
        for j, ad in enumerate(n + n[2:]):
            s = t + (yari + j) * d
            notalar.append((s, ad, .56 if j == 0 and yari == 0 else .48 if j == 0 else (.44, .40, .43, .48)[(j - 1) % 4], t + (yari + 8) * d + .05))
    t += 16 * d
for j, ad in enumerate('C3 G3 C4 E4 C5'.split()):
    notalar.append((t + j * .09, ad, .50 if j in (0, 4) else .38, None))
sure = t + SON
with tempfile.TemporaryDirectory() as tmp:
    l, r = k.calis(notalar, sure, tmp); w = f'{tmp}/son.wav'; tepe = max(max(map(abs, l)), max(map(abs, r)))
    k.yaz(w, [v / tepe * .7 for v in l], [v / tepe * .7 for v in r]); g = .7 / tepe * 10 ** ((-23 - k.lufs(w)[0]) / 20)
    assert tepe * g < .98; k.yaz(w, [v * g for v in l], [v * g for v in r])
    m = os.path.join(HERE, '../../assets/audio/jury/door.mp3')
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', w, '-ar', '44100', '-b:a', '128k', '-map_metadata', '-1', m], check=True)
    print('%.1f sn, LUFS %.1f tepe %.1f dB, %.0f KB' % (sure, *k.lufs(m), os.path.getsize(m) / 1024))
