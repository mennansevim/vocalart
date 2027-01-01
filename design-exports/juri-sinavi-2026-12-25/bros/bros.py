"""Vocalart broşunu kadın jürinin yakasına işler. Kullanım: bros.py kaynak.mp4 cikti.mp4 [crf]
Ses varsa olduğu gibi kopyalanır. Yaka her karede ilk kareye göre hizalanır (kayma birikmez)."""
import sys, subprocess, json, pathlib
import cv2, numpy as np
YER, EN, EGIM = (514, 745), 73.5, 2     # 704x1248 karede broş merkezi, genişliği, derece
ALAN = (440, 590, 625, 960)             # izlenen yaka bölgesi x0 y0 x1 y1

def kesim():
    q = cv2.imread(str(pathlib.Path(__file__).with_name('bros.png')), cv2.IMREAD_UNCHANGED).astype(np.float32)   # ciz.py üretir
    return q[..., :3], q[..., 3]/255, q.shape[1]

def oku(yol):
    b = json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','v','-show_entries','stream=width,height,r_frame_rate','-of','json',yol]))['streams'][0]
    w, h = b['width'], b['height']
    ham = subprocess.check_output(['ffmpeg','-v','error','-i',yol,'-map','0:v:0','-sws_flags','bicubic+accurate_rnd+full_chroma_int+full_chroma_inp','-f','rawvideo','-pix_fmt','bgr24','-'])
    return np.frombuffer(ham, np.uint8).reshape(-1, h, w, 3), b['r_frame_rate']

def izle(kareler, k):
    """704 genişlikte izler; dönen dönüşümler tam boy içindir. Önce klibin ilk karesi ortak başvuru karesine oturtulur:
    broş bütün kliplerde yakanın aynı noktasına gelir."""
    x0, y0, x1, y1 = ALAN
    def kes(f):
        if f.shape[1] != 704: f = cv2.resize(f, (704, round(f.shape[0]*704/f.shape[1])), interpolation=cv2.INTER_AREA)
        return f[y0:y1, x0:x1]
    gri = lambda q: cv2.GaussianBlur(cv2.cvtColor(q, cv2.COLOR_BGR2GRAY), (0, 0), 1.2)
    def maske(q):       # yakanın gömlekle sınırı en belirgin çizgi; maske onu da içine alacak kadar geniş
        q = q.astype(int); return cv2.dilate(((q[..., 0]-q[..., 2]) > 35).astype(np.uint8)*255, np.ones((15, 15)))
    ecc = lambda a, b, M, m: cv2.findTransformECC(a, b, M, cv2.MOTION_EUCLIDEAN, (3, 100, 1e-6), m, 5)
    ref = kes(cv2.imread(str(pathlib.Path(__file__).with_name('yaka-ref.png')))); f0 = kes(kareler[0]); ilk, m0 = gri(f0), maske(f0)
    c0, M0 = ecc(gri(ref), ilk, np.eye(2, 3, dtype=np.float32), maske(ref))
    O = np.diag([k, k, 1.]) @ np.array([[1, 0, x0], [0, 1, y0], [0, 0, 1.]]); Oi = np.linalg.inv(O)
    tam = lambda M: O @ np.vstack([M, [0, 0, 1]]) @ Oi
    T0 = tam(M0); M = np.eye(2, 3, dtype=np.float32); out, cc = [], []
    for f in kareler:
        c, M = ecc(ilk, gri(kes(f)), M, m0); out.append(tam(M) @ T0); cc.append(c)
    return np.array(out), np.array(cc), c0

def yumusat(T):
    k = np.array([1, 4, 6, 4, 1])/16
    P = np.pad(T, ((2, 2), (0, 0), (0, 0)), mode='edge')
    return sum(k[i]*P[i:len(T)+i] for i in range(5))

def isle(kareler, T, k):
    im, a, w = kesim(); H, W = kareler[0].shape[:2]
    o = EN*k/w; r = np.deg2rad(EGIM)
    # Önce küçültülür, sonra taşınır: her karede aynı keskinlik, titreme yok.
    n = 3; oo = o*n
    kucuk = lambda q: cv2.resize(q, None, fx=oo, fy=oo, interpolation=cv2.INTER_AREA)
    a_ = kucuk(a); im_ = kucuk(im*a[..., None])            # ön çarpımlı
    gri = im_.mean(-1, keepdims=True); im_ = (im_*.93 + gri*.07)*.95   # sahnenin ışığına yaklaştır
    ch, cw = a_.shape; C = np.array([[1, 0, -cw/2], [0, 1, -ch/2], [0, 0, 1.]])
    R = np.array([[np.cos(r)/n, -np.sin(r)/n, YER[0]*k], [np.sin(r)/n, np.cos(r)/n, YER[1]*k], [0, 0, 1]])
    im_, a_ = cv2.GaussianBlur(im_, (0, 0), n*.25), cv2.GaussianBlur(a_, (0, 0), n*.25)
    for f, t in zip(kareler, T):
        B = t @ R @ C
        g = lambda q, d=0: cv2.warpAffine(q, (np.array([[1,0,d],[0,1,d*1.3],[0,0,1]]) @ B)[:2], (W, H), flags=cv2.INTER_LINEAR)
        al, renk = g(a_), g(im_)
        temas = cv2.GaussianBlur(g(a_, 1.2*k), (0, 0), 1.3*k)*.45
        yay = cv2.GaussianBlur(g(a_, 3.2*k), (0, 0), 4*k)*.35
        z = f.astype(np.float32)*((1-temas)*(1-yay))[..., None]
        yeni = z*(1-al[..., None]) + renk
        yield np.where(((al+temas+yay) > .004)[..., None], np.clip(yeni+.5, 0, 255), f).astype(np.uint8)

if __name__ == '__main__':
    kay, cik = sys.argv[1:3]; crf = sys.argv[3] if len(sys.argv) > 3 else '23'
    kareler, hiz = oku(kay)
    if kareler[0].shape[1] < 1080:       # dinleme klibi 704: yazı net çıksın diye konuşma klipleriyle aynı genişliğe
        h_ = round(kareler[0].shape[0]*1080/kareler[0].shape[1]/2)*2
        kareler = [cv2.resize(f, (1080, h_), interpolation=cv2.INTER_LANCZOS4) for f in kareler]
    H, W = kareler[0].shape[:2]; k = W/704
    ham, cc, c0 = izle(kareler, k); T = yumusat(ham)
    nk = np.array([YER[0]*k, YER[1]*k, 1]); hy, yy = (ham@nk)[:, :2], (T@nk)[:, :2]
    print(f'{pathlib.Path(cik).name}: {len(kareler)} kare; başvuruya uyum {c0:.3f}, yeri {np.round(yy[0]/k-YER,1)}; uyum en düşük {cc.min():.4f}; yol x {np.ptp(yy[:,0]):.1f} y {np.ptp(yy[:,1]):.1f} px; '
          f'yumuşatma farkı en çok {np.abs(hy-yy).max():.2f} px; döngü farkı {np.round(yy[-1]-yy[0],2)}')
    np.save(sys.argv[4], T) if len(sys.argv) > 4 else None      # denetim için iz
    p = subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','bgr24','-s',f'{W}x{H}','-r',hiz,'-i','-','-i',kay,
        '-map','0:v','-map','1:a?','-sws_flags','bicubic+accurate_rnd+full_chroma_int+full_chroma_inp','-c:a','copy','-c:v','libx264','-preset','slow','-profile:v','high','-pix_fmt','yuv420p','-crf',crf,
        '-movflags','+faststart','-map_metadata','-1',cik], stdin=subprocess.PIPE)
    for f in isle(kareler, T, k): p.stdin.write(f.tobytes())
    p.stdin.close(); sys.exit(p.wait())
