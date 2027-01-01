"""A08 klibindeki iki yaka mikrofonunu siler: aynı yerdeki temiz kumaş A05 klibinden alınır, her karede yakaya hizalanır,
ışığı çevresine eşitlenir. Çıktı bros/J2-A08-mikrofonsuz.mp4; broş bunun üstüne işlenir."""
import pathlib, subprocess
import cv2, numpy as np
import bros
B = pathlib.Path(__file__).resolve().parent
KAY = str(B.parent/'klipler2/J2-A08-eser-yeterli.mp4'); TEMIZ = str(B.parent/'klipler2/J2-A05-ezgiye-gecis.mp4')
CIK = str(B/'J2-A08-mikrofonsuz.mp4')
# İlk karede (1080x1920) mikrofon kutusu ve çevresindeki hizalama alanı: x0 y0 x1 y1
YAN = [((374, 1160, 486, 1284), (270, 1000, 580, 1440)), ((664, 1160, 778, 1284), (570, 1000, 880, 1440))]
ecc = lambda a, b, M, m: cv2.findTransformECC(a, b, M, cv2.MOTION_EUCLIDEAN, (3, 80, 1e-6), m, 5)[1]
gri = lambda q: cv2.GaussianBlur(cv2.cvtColor(q, cv2.COLOR_BGR2GRAY), (0, 0), 1.5)
K, hiz = bros.oku(KAY); C, _ = bros.oku(TEMIZ); out = [f.copy() for f in K]
for (mx0, my0, mx1, my1), (x0, y0, x1, y1) in YAN:
    kes = lambda f: f[y0:y1, x0:x1]; h, w = y1-y0, x1-x0
    kutu = np.zeros((h, w), np.uint8); kutu[my0-y0:my1-y0, mx0-x0:mx1-x0] = 255
    genis = cv2.dilate(kutu, np.ones((25, 25)))
    ilk = gri(kes(K[0])); G = np.eye(2, 3, dtype=np.float32); E = G.copy()
    for i, f in enumerate(K):
        q = kes(f); g = gri(q)
        G = ecc(ilk, g, G, 255-genis)                                   # yakanın bu karedeki yeri
        al = lambda m: cv2.warpAffine(m, G, (w, h))
        dis = 255-al(genis)
        t = C[min(i, len(C)-1)]; E = ecc(g, gri(kes(t)), E, dis)         # kare -> temiz klip
        y = cv2.warpAffine(kes(t), E, (w, h), flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP, borderMode=cv2.BORDER_REPLICATE).astype(np.float32)
        v = (dis > 250).astype(np.float32); bl = lambda z: cv2.GaussianBlur(z, (0, 0), 30)
        # Işık farkı ceket ve gömlekte ayrı hesaplanır; aralarındaki çizgiye bulaşmaz.
        ceket = (y[..., 0]-y[..., 2] > 25).astype(np.float32); duz = np.zeros_like(y)
        for b in (ceket, 1-ceket):
            vb = v*cv2.erode(b, np.ones((7, 7))); duz += (bl((q-y)*vb[..., None])/(bl(vb)+1e-4)[..., None])*b[..., None]
        y += np.clip(cv2.GaussianBlur(duz, (0, 0), 2), -25, 25)
        a = cv2.GaussianBlur(al(kutu).astype(np.float32)/255, (0, 0), 4)[..., None]
        kes(out[i])[:] = np.clip(kes(out[i])*(1-a)+y*a+.5, 0, 255).astype(np.uint8)
H, W = K[0].shape[:2]; SW = ['-sws_flags', 'bicubic+accurate_rnd+full_chroma_int+full_chroma_inp']
p = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'bgr24', '-s', f'{W}x{H}', '-r', hiz, '-i', '-', '-i', KAY,
    '-map', '0:v', '-map', '1:a', '-c:a', 'copy', *SW, '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '8', CIK], stdin=subprocess.PIPE)
for f in out: p.stdin.write(f.tobytes())
p.stdin.close(); raise SystemExit(p.wait())
