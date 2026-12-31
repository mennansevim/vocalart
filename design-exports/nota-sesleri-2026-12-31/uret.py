"""Şimdiki piyano kayıtları ile Salamander'ı aynı işlemden geçirip yan yana koyar.
Kullanım: python uret.py <salamander wav klasörü> <çıkış klasörü>   (numpy gerekir)
İşlem lib/trainer/audio/piano_sampler.dart ile aynı: baş boşluğu kırpma, 5 ms giriş, 120 ms bitiş.
MP3 kopyaları sonra ffmpeg ile eşitlendi: ezgiler -18, tek notalar -20 LUFS."""
import sys, os, wave, numpy as np
SAL, OUT = sys.argv[1:3]
APP = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../design-exports/piyano-kayitlari-mennan-sevim')
R, REL, IN = 48000, 5760, 240
PC = {'C':0,'Ds':3,'D':2,'E':4,'F':5,'Fs':6,'G':7,'A':9,'B':11}
def load(d):
    r = {}
    for f in os.listdir(d):
        if not f.endswith('.wav'): continue
        n = f[:-4]; w = wave.open(os.path.join(d, f)); c = w.getnchannels()
        x = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, c)[:, -1] / 32768  # stereo: sağ kanal
        on = np.argmax(abs(x) > .05 * abs(x).max())
        r[12 * (int(n[-1]) + 1) + PC[n[:-1]]] = x[max(0, on - IN):]
    return r
def cents(x, m):
    f0 = 440 * 2 ** ((m - 69) / 12); z = x[R//10:R//10 + R*3//2]
    Z = abs(np.fft.rfft(z * np.hanning(len(z)), 1 << 20)); fr = np.fft.rfftfreq(1 << 20, 1 / R)
    k = (fr > f0 * .95) & (fr < f0 * 1.05); return 1200 * np.log2(fr[k][Z[k].argmax()] / f0)
def note(bank, m, sec, tune):
    s = next(k for k in (0, -1, 1) if m - k in bank); x = bank[m - s]
    step = 2 ** ((s - (cents(x, m - s) / 100 if tune else 0)) / 12)
    n = min(int(sec * R) + REL, int((len(x) - 2) / step)); y = np.interp(np.arange(n) * step, np.arange(len(x)), x)
    e = lambda t: .5 - .5 * np.cos(np.pi * t)
    y[:IN] *= e(np.arange(IN) / IN); y[n-REL:] *= e(1 - np.arange(REL) / REL)
    return y * 10 ** (-20 / 20) / np.sqrt((y[:R//2] ** 2).mean())
def seq(bank, ms, stride, last, tune):
    out = np.zeros(int((stride * (len(ms) - 1) + last) * R) + REL + R // 10)
    for i, m in enumerate(ms):
        y = note(bank, m, last if i == len(ms) - 1 else stride * .96, tune); a = int(i * stride * R); out[a:a+len(y)] += y
    return out
old, new = load(APP), load(SAL)
items = {'mi3':[52],'la3':[57],'do4':[60],'fa4':[65],'fad4':[66],'la4':[69],
         'ezgi-ince':[64,65,67,69,67,65,64],'ezgi-kalin':[52,53,55,57,55,53,52]}
for k, ms in items.items():
    a, b = (seq(bk, ms, .7, 1.9 if len(ms) == 1 else 1.2, t) for bk, t in ((old, False), (new, True)))
    g = min(1, .9 / max(abs(a).max(), abs(b).max()))
    for tag, y in (('simdiki', a), ('yeni', b)):
        w = wave.open(f'{OUT}/{k}-{tag}.wav', 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((y * g * 32767).astype('<i2').tobytes()); w.close()
        print(k, tag, 'tepe %.2f' % abs(y * g).max(), 'sent %.1f' % cents(y, ms[0]) if len(ms) == 1 else '')
