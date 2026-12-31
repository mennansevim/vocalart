"""Uygulamanın piyano notalarını Salamander Grand Piano V3'ten hazırlar (AUDIO-PIANO-02).
Kullanım: python uygulama.py <flac klasörü>   (numpy ve ffmpeg gerekir)
Kaynak: github.com/sfzinstruments/SalamanderGrandPiano, Samples/<nota>v10.flac; dosya adlarında # yerine s.
İşlem: sağ kanal (iki mikrofonun toplamı La3, Do5 gibi notalarda birbirini götürüyor), kısmi seslerin güç
ağırlıklı sapmasıyla akort, vuruştan 10 ms önce başlar, 3,5 sn, son 0,4 sn söner, ilk yarım saniye -17 dBFS."""
import sys, os, json, subprocess, numpy as np
SRC = sys.argv[1]; ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..')
REL = 'assets/audio/piano/notes'; R = 48000
PC = ['C','Cs','D','Ds','E','F','Fs','G','Gs','A','As','B']
name = lambda m: f'{PC[m % 12]}{m // 12 - 1}'
def pcm(m, rate=R):
    af = 'pan=mono|c0=c1' + ('' if rate == R else f',asetrate={rate},aresample={R}:filter_size=64:cutoff=0.97')
    b = subprocess.run(['ffmpeg','-v','error','-i',f'{SRC}/{name(m)}.flac','-af',af,'-f','f64le','-'], capture_output=True, check=True).stdout
    return np.frombuffer(b, '<f8').copy()
def cents(x, m):
    f0 = 440 * 2 ** ((m - 69) / 12); z = x[7200:7200 + R*3//2]
    Z = abs(np.fft.rfft(z * np.hanning(len(z)), 1 << 20)); fr = np.fft.rfftfreq(1 << 20, 1 / R); c, p = [], []
    for h in range(1, 7):
        if h * f0 > 12000: break
        k = (fr > h * f0 * .97) & (fr < h * f0 * 1.03); i = Z[k].argmax()
        c.append(1200 * np.log2(fr[k][i] / (h * f0))); p.append(Z[k][i] ** 2)
    return float(np.dot(c, p) / sum(p))
notes = {}
# Küçük üçlü aralıklarla kayıt; E1, D♯1'den yarım ses yukarı taşınır ki alt sınır eskisi gibi kalsın.
for src, dst in [(27, 28)] + [(m, m) for m in range(30, 97, 3)]:
    off = cents(pcm(src), src)
    x = pcm(src, round(R * 2 ** (((dst - src) * 100 - off) / 1200)))
    on = int(np.argmax(abs(x) > .05 * abs(x).max())); x = x[max(0, on - 480):][:int(3.5 * R)]
    n = int(.4 * R); x[-n:] *= .5 + .5 * np.cos(np.pi * np.arange(n) / n); x[:240] *= .5 - .5 * np.cos(np.pi * np.arange(240) / 240)
    o = 480; x *= min(10 ** (-17 / 20) / np.sqrt((x[o:o + R//2] ** 2).mean()), .92 / abs(x).max())  # tiz notaların vuruşu sivri
    path = f'{REL}/{name(dst)}.wav'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f64le','-ar',str(R),'-ac','1','-i','-','-c:a','pcm_s16le','-fflags','+bitexact','-flags:a','+bitexact',f'{ROOT}/{path}'], input=x.astype('<f8').tobytes(), check=True)
    notes[name(dst).replace('s', '#')] = path
    print('%-4s kaynak sapma %6.1f  sonra %5.1f  tepe %.2f  sure %.2f' % (name(dst), off, cents(x, dst), abs(x).max(), len(x) / R))
json.dump({'schemaVersion': 2, 'kind': 'prerecorded_piano_notes', 'status': 'cleared',
  'rightsReference': 'Salamander Grand Piano V3, Alexander Holm, CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/). '
    'Kaynak: https://github.com/sfzinstruments/SalamanderGrandPiano. Eser sahibi uygulamada Ayarlar > Yardım ve gizlilik > Teşekkürler bölümünde ve lisans listesinde anılır. Kullanıcı 2026-12-31\'de sohbette seçti.',
  'changes': 'Tek vuruş gücü (v10), sağ kanal, akort düzeltmesi, kısaltma, gürlük eşitleme; E1, D#1 kaydından yarım ses yukarı.',
  'format': 'mono PCM16 48 kHz WAV',
  'spacing': 'Küçük üçlü: aradaki her nota en yakın kayıttan yarım ses kaydırılır (PianoSampler).',
  'notes': notes}, open(f'{ROOT}/{REL}/catalog.json', 'w'), ensure_ascii=False, indent=2)
open(f'{ROOT}/{REL}/catalog.json', 'a').write('\n')
