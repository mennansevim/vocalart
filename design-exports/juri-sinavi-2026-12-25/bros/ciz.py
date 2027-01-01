"""Broşun resmi: uygulama simgesindeki nota (bantsız) + altında aynı sarıda kabartma 'Vocalart' yazısı -> bros.png"""
import sys, pathlib
import cv2, numpy as np
from PIL import Image, ImageDraw, ImageFont
B = pathlib.Path(__file__).resolve().parent; KOK = B.parents[2]
SUP = '/System/Library/Fonts/Supplemental/'
YAZI = {'snell': (SUP+'SnellRoundhand.ttc', 'Black'), 'brush': (SUP+'Brush Script.ttf', None),
        'serif': (str(KOK/'assets/fonts/DMSerifDisplay-Regular.ttf'), None)}
KALIN = {'snell': 13, 'brush': 7, 'serif': 5}            # ince çizgiler telefonda erimesin

def nota():
    im = cv2.imread(str(KOK/'tool/brand/source/logo_master.webp')).astype(np.float32)
    def maske(q):
        hsv = cv2.cvtColor(q/255, cv2.COLOR_BGR2HSV)
        m = ((hsv[..., 1] > .72) & (hsv[..., 2] > .5)).astype(np.uint8)
        return cv2.morphologyEx(m, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (31, 31)))
    hsv = cv2.cvtColor(im/255, cv2.COLOR_BGR2HSV)
    g = cv2.morphologyEx(((hsv[..., 1] < .12) & (hsv[..., 2] < .85)).astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5)))
    bant = max(cv2.findContours(g, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0], key=cv2.contourArea)
    b = np.zeros(g.shape, np.uint8); cv2.fillPoly(b, [cv2.boxPoints(cv2.minAreaRect(bant)).astype(np.int32)], 1)
    m0 = maske(im)*(1-cv2.dilate(b, np.ones((9, 9))))
    # Bandın altındaki sap düz bir çubuk: üstündeki ve altındaki temiz satırların arası doldurulur.
    xs = np.where(m0[cv2.boundingRect(bant)[1]+10])[0]; x0, x1 = xs.min()-14, xs.max()+14
    kap = np.where(cv2.dilate(b, np.ones((15, 15)))[:, x0+14:x1-14].any(1))[0]; ya, yb = kap.min()-6, kap.max()+6
    print('sap', x0, x1, 'bant satırları', ya, yb)
    ust, alt = im[ya-6:ya, x0:x1].mean(0), im[yb:yb+6, x0:x1].mean(0)
    t = np.linspace(0, 1, yb-ya)[:, None, None]
    im[ya:yb, x0:x1] = ust*(1-t)+alt*t
    yan = np.zeros_like(b); yan[ya:yb] = 1; yan[:, x0:x1] = 0
    yan &= cv2.dilate(b, np.ones((15, 15)))
    m = maske(im)*(1-yan)
    c = [c for c in cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0] if cv2.contourArea(c) > 3000]
    a = np.zeros(m.shape, np.uint8); cv2.drawContours(a, c, -1, 255, -1); a = cv2.erode(a, np.ones((3, 3)))
    x, y, w, h = cv2.boundingRect(a)
    return im[y:y+h, x:x+w], cv2.GaussianBlur(a, (0, 0), 1)[y:y+h, x:x+w]/255.

def yazi(ad, gen):
    yol, stil = YAZI[ad]; n = 0
    f = ImageFont.truetype(yol, 300, index=0)
    if stil:
        for n in range(6):
            f = ImageFont.truetype(yol, 300, index=n)
            if f.getname()[1] == stil: break
    i = Image.new('L', (2600, 800)); cz = ImageDraw.Draw(i)
    if ad == 'serif':                                     # harf arası biraz açık: küçükken birbirine karışmasın
        for j in range(8): cz.text((300+f.getlength('Vocalart'[:j])+10*j+(14 if j > 1 else 0), 200), 'Vocalart'[j], 255, f, stroke_width=KALIN[ad])
    else: cz.text((300, 200), 'Vocalart', 255, f, stroke_width=KALIN[ad])
    q = np.array(i.crop(i.getbbox())); q = cv2.resize(q, (gen, round(q.shape[0]*gen/q.shape[1])), interpolation=cv2.INTER_AREA)
    a = np.pad(q, 12)/255.
    d = cv2.GaussianBlur(np.minimum(cv2.distanceTransform((a > .5).astype(np.uint8), 2, 5), 14), (0, 0), 2.5)
    gy, gx = np.gradient(d); N = np.dstack([-gx, -gy, np.full_like(gx, .9)]); N /= np.linalg.norm(N, axis=2, keepdims=True)
    L = np.array([-.45, -.65, .62]); L /= np.linalg.norm(L); l = np.clip(N@L, 0, 1)
    renk = np.array([8, 196, 252.])                       # notanın sarısı, BGR
    golge = np.clip(1.0-l, 0, 1)[..., None]*np.array([.45, .26, .10])   # gölge turuncuya kayar, yeşile değil
    c = renk*(1.06-golge) + 255*.55*np.clip((l-.93)/.07, 0, 1)[..., None]**2
    return np.clip(c, 0, 255), a

def bros(ad='serif', nota_boy=340, yazi_gen=760, ara=6):
    ni, na = nota(); o = nota_boy/ni.shape[0]; ni, na = (cv2.resize(q, None, fx=o, fy=o, interpolation=cv2.INTER_AREA) for q in (ni, na))
    yi, ya = yazi(ad, yazi_gen); p = 10
    W = max(ni.shape[1], yi.shape[1])+2*p; H = ni.shape[0]+ara+yi.shape[0]+2*p
    R, A = np.zeros((H, W, 3)), np.zeros((H, W))
    for im, a, y in ((ni, na, p), (yi, ya, p+ni.shape[0]+ara)):
        x = (W-im.shape[1])//2; s = np.s_[y:y+im.shape[0], x:x+im.shape[1]]
        R[s] = im*a[..., None]+R[s]*(1-a[..., None]); A[s] = a+A[s]*(1-a)
    return np.dstack([R/np.maximum(A, 1e-3)[..., None], A*255]).clip(0, 255).astype(np.uint8)

if __name__ == '__main__':
    ad = sys.argv[1] if len(sys.argv) > 1 else 'serif'
    cv2.imwrite(str(B/'bros.png'), bros(ad))
