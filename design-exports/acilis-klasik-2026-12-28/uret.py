"""Vocalart açılışı için bilinen eserlerden kısa düzenlemeler (2026-12-28).

Besteler kamu malı; ses yalnız design-exports/piyano-kayitlari-mennan-sevim (sahibinin kendi piyano kaydı).
Başka bir kayıttan ya da nota baskısından ses/düzenleme alınmadı. Pachelbel, Satie ve Beethoven
Do majöre aktarıldı (beyaz tuşlar). Salon yankısı yapay efekttir.
Çalıştır: python3 uret.py  (yalnız standart kitaplık ve ffmpeg)
"""
import array, math, os, random, re, subprocess, tempfile, wave
HERE = os.path.dirname(os.path.abspath(__file__))
NOTES = os.path.join(HERE, '../../design-exports/piyano-kayitlari-mennan-sevim/')
SR = 48000
T0 = .80                                             # sahnede ilk notanın göründüğü an

def bach():                                          # BWV 846 Prelüd, ölçü 1-4 (her ölçü bir kez)
    out, d = [], .24
    for b, k in enumerate(['C4 E4 G4 C5 E5 G4 C5 E5', 'C4 D4 A4 D5 F5 A4 D5 F5', 'B3 D4 G4 D5 F5 G4 D5 F5']):
        s = T0 + 8 * d * b
        for i, n in enumerate(k.split()):
            out.append((s + i * d, n, .66 if i == 0 else .60 if i in (4, 7) else .50, s + 8 * d + .04))
    s = T0 + 24 * d
    out.append((s, 'C3', .50, None))                 # kapanış bası: düzenleme
    for i, n in enumerate('C4 E4 G4 C5 E5'.split()): out.append((s + i * d, n, (.60, .48, .48, .52, .60)[i], None))
    return out

def pachelbel():                                     # Kanon, bas dizisi ve ilk keman ezgisi (Re -> Do)
    out, d = [], .72
    satir = [('E5', 'C3', 'G3 E4'), ('D5', 'G2', 'G3 B3'), ('C5', 'A2', 'E3 C4'), ('B4', 'E2', 'G3 E4'),
             ('A4', 'F2', 'A3 C4'), ('G4', 'C3', 'G3 E4'), ('A4', 'F2', 'A3 C4'), ('B4', 'G2', 'B3 D4')]
    for i, (e, b, ic) in enumerate(satir):
        s = T0 + i * d
        out += [(s, e, .76, s + d + .06), (s, b, .54, s + d + .03)]
        out += [(s + (j + 1) * d / 3, n, .38, s + d + .03) for j, n in enumerate(ic.split())]
    s = T0 + 8 * d
    return out + [(s, 'C5', .76, None), (s, 'C3', .56, None), (s + .24, 'G3', .38, None),
                  (s + .48, 'E4', .42, None), (s + .84, 'G4', .40, None)]

def pachelbel_kisa():                                # ezginin başı Mi-Re-Do, Do'da kapanır; adım .64 (uzunda .72)
    return [(.06, 'E5', .74, .74), (.06, 'C3', .54, .72), (.20, 'G3', .38, .72), (.42, 'E4', .36, .72),
            (.70, 'D5', .72, 1.38), (.70, 'G2', .52, 1.36), (.82, 'G3', .38, 1.36), (1.06, 'B3', .36, 1.36),
            (1.34, 'C5', .76, None), (1.34, 'C3', .56, None), (1.58, 'G3', .38, None),
            (1.82, 'E4', .42, None), (2.14, 'G4', .38, None)]

def pachelbel_kisa_yedek():                          # uzunun son iki akoru (Sol, Do), aynı sakinlikte
    return [(.06, 'B4', .72, .74), (.06, 'G2', .54, .72), (.20, 'B3', .38, .72), (.42, 'D4', .36, .72),
            (.70, 'C5', .76, None), (.70, 'C3', .56, None), (.82, 'G3', .38, None),
            (1.18, 'E4', .42, None), (1.54, 'G4', .40, None)]

def satie():                                         # Gymnopédie No. 1, ezginin ilk cümlesi (Re -> Do)
    d = .50; t = lambda v: T0 + v * d
    out = []
    for m, (b, ak) in enumerate([('F2', 'A3 C4 E4'), ('C3', 'G3 B3 E4'), ('F2', 'A3 C4 E4'), ('C3', 'G3 B3 E4')]):
        son = None if m == 3 else t(3 * m + 3) + .04
        out.append((t(3 * m), b, .56, son))
        out += [(t(3 * m + 1), n, .36, son) for n in ak.split()]
    ez = [(1, 'E5'), (2, 'G5'), (3, 'F5'), (4, 'E5'), (5, 'B4'), (6, 'A4'), (7, 'B4'), (8, 'C5'), (9, 'G4')]
    for i, (v, n) in enumerate(ez):
        out.append((t(v), n, .72 if n != 'G5' else .66, None if i == 8 else t(ez[i + 1][0]) + .03))
    return out

def beethoven():                                     # 9. Senfoni, Neşeye Övgü, ikinci cümle (Re -> Do)
    d = .48; t = lambda v: T0 + v * d
    ez = [(0, 'E5'), (1, 'E5'), (2, 'F5'), (3, 'G5'), (4, 'G5'), (5, 'F5'), (6, 'E5'), (7, 'D5'), (8, 'C5'),
          (9, 'C5'), (10, 'D5'), (11, 'E5'), (12, 'D5'), (13.5, 'C5'), (14, 'C5')]
    out = [(t(v), n, .68, None if i == 14 else t(ez[i + 1][0]) + .02) for i, (v, n) in enumerate(ez)]
    ak = [(0, 'C3 G3 C4 E4'), (4, 'E3 G3 C4'), (7, 'B2 G3 D4'), (8, 'A2 E3 C4'), (10, 'G2 D3 B3'),
          (11, 'C3 G3 C4'), (12, 'G2 F3 B3'), (14, 'C3 G3 E4')]
    for i, (v, k) in enumerate(ak):
        son = None if i == 7 else t(ak[i + 1][0]) + .04
        out += [(t(v) + .012 * j, n, .52 if j == 0 else .38, son) for j, n in enumerate(k.split())]
    return out

ESERLER = {'bach-preludo-do-major': bach, 'pachelbel-kanon': pachelbel, 'pachelbel-kanon-kisa': pachelbel_kisa,
           'pachelbel-kanon-kisa-yedek': pachelbel_kisa_yedek,
           'satie-gymnopedie-1': satie, 'beethoven-neseye-ovgu': beethoven}
KISA = {'pachelbel-kanon-kisa', 'pachelbel-kanon-kisa-yedek'}                      # 3,5 sn; ötekiler 9 sn
_c = {}
def nota(ad):
    if ad not in _c:
        w = wave.open(NOTES + ad + '.wav'); assert (w.getframerate(), w.getnchannels(), w.getsampwidth()) == (SR, 1, 2)
        x = [v / 32768 for v in array.array('h', w.readframes(w.getnframes()))]
        esik = .05 * max(map(abs, x)); i = next(k for k, v in enumerate(x) if abs(v) > esik)
        x = x[max(0, i - 240):]
        r = math.sqrt(sum(v * v for v in x[:SR // 2]) / (SR // 2)); x = [v / r for v in x]
        for k in range(240): x[k] *= .5 - .5 * math.cos(math.pi * k / 240)
        n = SR // 2; L = len(x)
        for k in range(n): x[L - n + k] *= .5 + .5 * math.cos(math.pi * k / n)
        _c[ad] = x
    return _c[ad]

def yaz(yol, l, r):
    a = array.array('h', (int(max(-1, min(1, v)) * 32767) for p in zip(l, r) for v in p))
    w = wave.open(yol, 'wb'); w.setparams((2, 2, SR, 0, 'NONE', '')); w.writeframes(a.tobytes()); w.close()

def oku(yol):
    w = wave.open(yol); a = array.array('h', w.readframes(w.getnframes())); w.close()
    return [v / 32768 for v in a[0::2]], [v / 32768 for v in a[1::2]]

def lufs(yol):
    s = subprocess.run(['ffmpeg', '-hide_banner', '-i', yol, '-af', 'ebur128=peak=true', '-f', 'null', '-'],
                       capture_output=True, text=True).stderr.split('Summary')[-1]
    return [float(re.search(k + r'\s+(-?[\d.]+)', s).group(1)) for k in ('I:', 'Peak:')]

def calis(notalar, sure, tmp):
    N = int(sure * SR); L = [0.] * N; R = [0.] * N
    for t, ad, kuvvet, sus in notalar:
        x = nota(ad); s = int(t * SR); n = min(len(x), N - s); h = n
        if sus is not None: h = int((sus - t) * SR); n = min(n, h + int(.30 * SR))
        a = 1 - math.exp(-2 * math.pi * (1400 + 5200 * kuvvet) / SR)      # yumuşak vuruş daha koyu
        midi = 12 * (int(ad[1]) + 1) + dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11)[ad[0]]
        p = max(-.35, min(.35, (midi - 60) / 60)); g = kuvvet ** 1.6
        gl, gr = g * math.cos((p + .5) * math.pi / 2), g * math.sin((p + .5) * math.pi / 2)
        y = 0.; rel = .30 * SR
        for k in range(n):
            y += a * (x[k] - y); v = y
            if k > h: v *= .5 + .5 * math.cos(math.pi * (k - h) / rel)
            L[s + k] += v * gl; R[s + k] += v * gr
    m = max(max(map(abs, L)), max(map(abs, R))); L = [v / m * .5 for v in L]; R = [v / m * .5 for v in R]
    rng = random.Random(12); n = int(1.8 * SR)
    ir = [[0. if k < .018 * SR else rng.gauss(0, .25) * math.exp(-k / SR / .38) for k in range(n)] for _ in '12']
    kuru, yanki, wet = (f'{tmp}/{q}.wav' for q in ('kuru', 'ir', 'wet'))
    yaz(kuru, L, R); yaz(yanki, *ir)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', kuru, '-i', yanki, '-filter_complex',
        '[1]highpass=f=220,lowpass=f=3800[i];[0][i]afir=dry=1:wet=1,volume=0.5', '-ar', str(SR), '-t', str(sure), wet], check=True)
    wl, wr = oku(wet); guc = lambda a, b: math.sqrt(sum(v * v for v in a) + sum(v * v for v in b))
    c = .22 * guc(L, R) / guc(wl, wr); wl += [0.] * (N - len(wl)); wr += [0.] * (N - len(wr))
    L = [a + c * b for a, b in zip(L, wl)]; R = [a + c * b for a, b in zip(R, wr)]
    n = int((1.3 if sure > 5 else .9) * SR)
    for k in range(n):
        f = .5 + .5 * math.cos(math.pi * k / n); L[N - n + k] *= f; R[N - n + k] *= f
    return L, R

if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as tmp:
        for ad, eser in ESERLER.items():
            l, r = calis(eser(), 3.5 if ad in KISA else 9.0, tmp); w = f'{tmp}/son.wav'; m = f'{HERE}/{ad}.mp3'
            tepe = max(max(map(abs, l)), max(map(abs, r)))
            yaz(w, [v / tepe * .7 for v in l], [v / tepe * .7 for v in r])
            g = .7 / tepe * 10 ** ((-19.7 - lufs(w)[0]) / 20)
            assert tepe * g < .98, (ad, tepe * g)
            yaz(w, [v * g for v in l], [v * g for v in r])
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', w, '-ar', '44100', '-b:a', '192k', m], check=True)
            print(ad, 'LUFS %.1f tepe %.1f dB' % tuple(lufs(m)), '%.0f KB' % (os.path.getsize(m) / 1024))
