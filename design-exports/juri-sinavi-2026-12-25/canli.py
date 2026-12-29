#!/usr/bin/env python3
"""indirilen3/{A,P}-*.mp4 → klipler3/J3-{A,P}-*.mp4. Dinleme: sondaki ton sıçramasını atar, sakin bölümü ileri geri oynatıp başa yumuşak
bağlar (tekrar 6 yerine 10,7 ve 11,9 sn; süreler farklı ki iki üye aynı anda aynı hareketi yapmasın). Onay: baştaki beklemeyi ve sondaki sıçramayı
keser. Hız değişmez."""
import os, subprocess
os.chdir(os.path.dirname(os.path.abspath(__file__))); W, H, F = 704, 1248, 24; N = W * H * 3 // 2
def oku(y):
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', y, '-pix_fmt', 'yuv420p', '-f', 'rawvideo', '-'], capture_output=True, check=True).stdout
    return [b[i:i + N] for i in range(0, len(b), N)]
def yaz(k, y):
    p = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'yuv420p', '-s', f'{W}x{H}', '-r', str(F), '-i', '-', '-c:v', 'libx264', '-crf', '17', '-preset', 'medium', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', y], stdin=subprocess.PIPE)
    for x in k: p.stdin.write(x)
    p.stdin.close(); assert p.wait() == 0
def karis(a, b, u):
    m = [round(i * (1 - u) * 256) for i in range(256)]; n = [round(i * u * 256) for i in range(256)]
    return bytes((m[x] + n[y] + 128) >> 8 for x, y in zip(a, b))
def dongu(k, durak, ilk=0, g=10):
    """durak: sırayla gidilen kareler (ileri ya da geri). Son g kare ilk g kareye karışır. ilk: döngünün hangi kareden başlayacağı."""
    a = oku(f'indirilen3/{k}-dinliyor.mp4'); sira = [durak[0]]
    for i, j in zip(durak, durak[1:]): sira += range(i + 1, j + 1) if j > i else range(i - 1, j - 1, -1)
    s = [a[i] for i in sira]; son = len(s) - g
    tam = s[g:son] + [karis(s[son + i], s[i], (i + 1) / (g + 1)) for i in range(g)]; yaz(tam[ilk:] + tam[:ilk], f'klipler3/J3-{k}-dinliyor.mp4'); print(k, son, 'kare', round(son / F, 2), 'sn')
def onay(k, bas, son): yaz(oku(f'indirilen3/{k}-onay.mp4')[bas:son], f'klipler3/J3-{k}-onay.mp4')
dongu('A', [4, 138, 122, 138, 104, 138, 122, 138])                 # ton sıçraması 139'da; 104–138 arasında bir göz kırpma var
# Ton sıçraması 140'ta; 131–136 arasında göz kırpma var, 133'te gözler eşit değil. Kaynağın 106. karesinden başlar: baş eğme 8. saniyeden sonraya kalır,
# kısa cevap başı dikken biter ve sonraki klibe sıçramadan geçer.
dongu('P', [4, 130, 112, 130, 112, 138, 112, 130, 112, 138], ilk=92)
onay('A', 12, 91); onay('P', 6, 92)
