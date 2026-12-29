// Cevabın ölçümü. Aynı ses her zaman aynı sonucu verir; yapay zekâ yoktur, hiçbir şey kaydedilmez ya da gönderilmez.
// Doğru sayma kuralları uygulamadakiyle aynı (lib/trainer/exam/jury/jury_marks.dart): nota ±50 sent içinde ve kendi oktavında,
// sırası tam; alkış kendi vuruşunun ±120 ms yakınında. Ölçülemeyen cevap sıfır değildir, "durum" ile döner.
// Sayfada bir Worker içinde, sınamada Node ile çalışır (olcum-sina.js).
const Olcum = (() => {
  const SENT = 50, ALKIS_MS = 120, HZ = [60, 1200], ADIM = .01, PENCERE = .035, ESIK = .2;
  const ort = (v) => v.reduce((a, b) => a + b, 0) / v.length, orta = (v) => { const s = [...v].sort((a, b) => a - b); return s[(s.length - 1) >> 1]; };
  const dB = (e) => e <= 1e-12 ? -120 : 10 * Math.log10(e), hzPerde = (m) => 440 * 2 ** ((m - 69) / 12), perde = (hz) => 69 + 12 * Math.log2(hz / 440);

  // ---- Perde izi: her 10 ms'de bir YIN ----
  // Önce 16 kHz dolayına iner (örtüşmeyi önleyen süzgeçle); insan sesinin perdesi için yeter, hız kazandırır.
  function indir(x, hz) {
    const k = Math.max(1, Math.round(hz / 16000)); if (k === 1) return { x, hz };
    const N = 8 * k, fc = .45 / k, h = new Float64Array(2 * N + 1); let t = 0;
    for (let i = -N; i <= N; i++) t += h[i + N] = (i ? Math.sin(2 * Math.PI * fc * i) / (Math.PI * i) : 2 * fc) * (.54 + .46 * Math.cos(Math.PI * i / N));
    const y = new Float32Array(Math.floor(x.length / k));
    for (let j = 0; j < y.length; j++) { let s = 0; const m = j * k; for (let i = Math.max(-N, -m); i <= N && m + i < x.length; i++) s += h[i + N] * x[m + i]; y[j] = s / t; }
    return { x: y, hz: hz / k };
  }
  function perdeIzi(ham, hamHz, kapi) {
    const { x, hz } = indir(ham, hamHz), W = Math.round(hz * PENCERE), L = Math.ceil(hz / HZ[0]) + 1, enAz = Math.max(2, Math.floor(hz / HZ[1])), boy = W + L + 1, d = new Float64Array(L + 2), n = new Float64Array(L + 2), iz = [];
    for (let j = 0; ; j++) {
      const a = Math.round(j * ADIM * hz); if (a + boy > x.length) break;
      let o = 0, e = 0; for (let i = a; i < a + boy; i++) o += x[i]; o /= boy; for (let i = a; i < a + boy; i++) e += (x[i] - o) ** 2;
      const kare = { t: (a + boy / 2) / hz, db: dB(e / boy), k: null }; iz.push(kare); if (kare.db < kapi) continue;
      let top = 0; n[0] = 1; for (let l = 1; l <= L; l++) { let s = 0; for (let i = a; i < a + W; i++) { const f = x[i] - x[i + l]; s += f * f; } d[l] = s; top += s; n[l] = top > 0 ? s * l / top : 1; }
      let l = enAz; while (l < L && n[l] >= ESIK) l++; if (l >= L) continue; while (l < L - 1 && n[l + 1] < n[l]) l++;
      const uc = (l) => { const p = d[l - 1] - 2 * d[l] + d[l + 1]; return l + (p > 0 ? Math.max(-.5, Math.min(.5, (d[l - 1] - d[l + 1]) / (2 * p))) : 0); };
      let T = uc(l); // birkaç dönem ötedeki aynı çukur, dönemi daha ince okutur
      const kat = Math.min(4, Math.floor((L - 2) / T)); if (kat > 1) { let m = Math.round(kat * T); for (const y of [m - 2, m - 1, m + 1, m + 2]) if (y > 1 && y < L && d[y] < d[m]) m = y; if (n[m] < ESIK && m > 1 && m < L) { const y = uc(m) / kat; if (Math.abs(y - T) < .6) T = y; } }
      kare.k = perde(hz / T);
    }
    // Tek tük sıçramalar (oktav yanılması, tıkırtı) komşularının ortancasına iner.
    const k = iz.map(q => q.k); iz.forEach((q, i) => { if (q.k == null) return; const y = []; for (let j = i - 2; j <= i + 2; j++) if (k[j] != null) y.push(k[j]); if (y.length >= 3 && Math.abs(q.k - orta(y)) > .5) q.k = orta(y); });
    return iz;
  }

  // ---- Cevap nerede, oda ne kadar sessiz? ----
  function duzey(x, hz, odaBilinen = null) {
    const b = Math.round(hz * .05), v = []; for (let a = 0; a + b <= x.length; a += b) { let s = 0; for (let i = a; i < a + b; i++) s += x[i] * x[i]; if (s > 0) v.push(dB(s / b)); }
    if (v.length < 5) return { durum: 'duyulmadi' };
    let oda = [...v].sort((p, q) => p - q)[Math.floor(v.length / 20)]; if (odaBilinen != null && oda > odaBilinen + 12) oda = odaBilinen; // hiç susmadan söyleyen, odayı gürültülü göstermesin
    if (oda > -45) return { durum: 'gurultu', oda };
    let kirp = 0; for (const s of x) if (Math.abs(s) >= .999) kirp++;
    const kapi = Math.max(oda + 12, -58); return { durum: !v.some(s => s >= kapi) ? 'duyulmadi' : kirp > x.length * .001 ? 'bozuk' : 'var', oda, kapi };
  }

  // ---- Notalara ayırma ----
  // Perde izini, ortalamadan sapmanın karesi en küçük olacak biçimde düz parçalara böler (en iyi bölünme, tahmin yok).
  // Vibrato tek nota kalır, yarım ses ayrılır. Beklenen notalar burada bilinmez; karşılaştırma sonra yapılır.
  const CEZA = 3.5, EN_KISA = 5;
  function bol(k) {
    const n = k.length, S = new Float64Array(n + 1), Q = new Float64Array(n + 1); for (let i = 0; i < n; i++) { S[i + 1] = S[i] + k[i]; Q[i + 1] = Q[i] + k[i] * k[i]; }
    const C = new Float64Array(n + 1).fill(Infinity), P = new Int32Array(n + 1); C[0] = 0;
    for (let j = EN_KISA; j <= n; j++) for (let i = 0; i <= j - EN_KISA; i++) { if (C[i] === Infinity) continue; const m = S[j] - S[i], c = C[i] + CEZA + Q[j] - Q[i] - m * m / (j - i); if (c < C[j]) { C[j] = c; P[j] = i; } }
    const y = []; for (let j = n; j > 0 && C[n] < Infinity; j = P[j]) y.unshift([P[j], j]); return y;
  }
  // Dar söylenmiş yarım ses (.2–.5) ilk bölünmede tek nota kalır. Ancak ani bir basamaksa ya da arada hecenin düzey çukuru varsa ayrılır;
  // aynı sesin yavaş kayması ve vibrato ayrılmaz.
  function darBol(f) {
    const i = basamakYeri(f, f.map(q => q.k)) || (f.length >= 50 && basamakYeri(f, f.map((_, i) => { const p = f.slice(Math.max(0, i - 9), i + 10); return ort(p.map(q => q.k)); }), 9)); // ikincisi vibratonun bir dönemi kadar yumuşatılmış iz
    return i ? [...darBol(f.slice(0, i)), ...darBol(f.slice(i))] : [f];
  }
  function basamakYeri(f, k, pay = 4) {
    const n = f.length, E = 12; if (n < 2 * E) return 0; const S = [0], Q = [0]; k.forEach((q, i) => { S.push(S[i] + q); Q.push(Q[i] + q * q); }); const h = (i, j) => Q[j] - Q[i] - (S[j] - S[i]) ** 2 / (j - i); let en = null; for (let i = E; i <= n - E; i++) { const c = h(0, i) + h(i, n); if (!en || c < en.c) en = { c, i }; }
    const i = en.i, ic = (v) => v.length > 2 * pay + 8 ? v.slice(pay, -pay) : v, A = ic(k.slice(0, i)), B = ic(k.slice(i)), d = orta(B) - orta(A), m = Math.abs(d); if (m < .2) return 0;
    const yay = (v) => { const o = ort(v); return Math.sqrt(ort(v.map(q => (q - o) ** 2))); }, git = (v) => { const p = Math.max(3, v.length >> 2); return Math.sign(d) * (orta(v.slice(-p)) - orta(v.slice(0, p))); };
    const basamak = h(0, n) - en.c > .8 && Math.max(yay(A), yay(B)) < m / 3 && git(A) < m / 2 && git(B) < m / 2, db = (a, b) => orta(ic(f.slice(a, b)).map(q => q.db)), dip = Math.min(...f.slice(Math.max(0, i - 7), i + 7).map(q => q.db)), cukur = Math.min(db(0, i), db(i, n)) - dip >= 2.5 && git(A) < m && git(B) < m;
    return basamak || cukur ? i : 0;
  }
  // Vibratolu notanın perdesi, kulağın duyduğu gibi salınımın ortasıdır: uzun notada önce bir vibrato dönemi kadar yumuşatılır.
  const nota = (f) => { const p = Math.floor(f.length * .2); let k = f.map(q => q.k); if (k.length >= 40) k = k.map((_, i) => ort(f.slice(Math.max(0, i - 9), i + 10).map(q => q.k))); return { f, a: f[0].t, b: f[f.length - 1].t + ADIM, k: orta(k.slice(p, k.length - p)) }; };
  const sure = (s) => s.b - s.a;
  function notalar(iz, dar = true) {
    const ses = iz.filter(q => q.k != null), kosu = []; ses.forEach((q, i) => { if (!i || q.t - ses[i - 1].t > .055) kosu.push([]); kosu[kosu.length - 1].push(q); });
    let p = kosu.flatMap(f => bol(f.map(q => q.k)).map(([a, b]) => nota(f.slice(a, b))));
    const birles = () => { for (let i = 1; i < p.length; i++) if (p[i].a - p[i - 1].b < .12 && Math.abs(p[i].k - p[i - 1].k) <= .5) { p.splice(i - 1, 2, nota([...p[i - 1].f, ...p[i].f])); i = 0; } };
    birles(); if (!p.length) return p;
    // Notadan notaya kayma, alttan giriş ve sonda bırakma nota değildir: komşularına yapışık ve onlardan çok kısa parçalar.
    const uzun = p.filter(s => sure(s) >= .1), sinir = Math.min(.16, .5 * orta((uzun.length ? uzun : p).map(sure)));
    p = p.filter((s, i) => { const yapisik = (i && s.a - p[i - 1].b < .05) || (p[i + 1] && p[i + 1].a - s.b < .05); return sure(s) >= .1 && !(yapisik && sure(s) < sinir); }); birles(); return dar ? p.flatMap(s => darBol(s.f).map(nota)) : p;
  }

  // ---- Bir notanın tutuluşu ----
  function tutus(s, iz) {
    const once = iz.filter(q => q.k != null && q.t < s.a && s.a - q.t < .4), bas = [...once.filter((q, i) => i === once.length - 1 || once[i + 1].t - q.t < .055), ...s.f];
    let o = 0; while (o < bas.length && !bas.slice(o, o + 8).every(q => Math.abs(q.k - s.k) <= .5)) o++;
    const giris = { sent: Math.round(100 * (orta(bas.slice(0, 5).map(q => q.k)) - s.k)), sn: o * ADIM };
    const ic = bas.slice(o).filter(q => q.t < s.b - .1), sn = ic.length * ADIM, y = { sn: sure(s), giris }; if (sn < .6) return y;
    // Eğim: sesin yavaş yavaş pesleşmesi ya da tizleşmesi. Kalan: eğim ve vibrato çıkınca geriye kalan dalgalanma.
    const t0 = ort(ic.map(q => q.t)), m = ort(ic.map(q => q.k)), e = ic.reduce((a, q) => a + (q.t - t0) * (q.k - m), 0) / ic.reduce((a, q) => a + (q.t - t0) ** 2, 0), r = ic.map(q => 100 * (q.k - m - e * (q.t - t0)));
    let en = { g: 0 }; for (let f = 4; f <= 8; f += .1) { let c = 0, z = 0; ic.forEach((q, i) => { const w = 2 * Math.PI * f * q.t; c += r[i] * Math.cos(w); z += r[i] * Math.sin(w); }); const g = 2 * Math.hypot(c, z) / ic.length; if (g > en.g) en = { g, f }; }
    const v = ort(r.map(q => q * q)), pay = v ? en.g ** 2 / 2 / v : 0, titrer = sn >= .7 && en.g >= 15 && pay >= .5, sinc = (q) => Math.sin(Math.PI * q) / (Math.PI * q), D = Math.max(1, Math.floor(ic.length / 4));
    y.kayma = Math.round(100 * e * sn); y.vibrato = titrer ? { hz: en.f, sent: en.g / sinc(en.f * PENCERE) } : null; y.dalga = Math.sqrt(Math.max(0, titrer ? v - en.g ** 2 / 2 : v));
    y.guc = ort(ic.slice(-D).map(q => q.db)) - ort(ic.slice(0, D).map(q => q.db)); return y;
  }

  // ---- İstenen notalarla eşleştirme (uygulamadaki PitchSequenceAligner) ----
  const tur = (c) => Math.abs(c) <= SENT ? 'dogru' : Math.round(c / 1200) && Math.abs(c - 1200 * Math.round(c / 1200)) <= SENT ? 'oktav' : 'yanlis';
  function hizala(ist, soy) {
    const iyi = (a, b) => a.h < b.h || (a.h === b.h && (a.d > b.d || (a.d === b.d && a.u < b.u))), n = ist.length, m = soy.length, C = Array.from({ length: n + 1 }, () => []);
    C[0][0] = { h: 0, d: 0, u: 0 }; for (let i = 1; i <= n; i++) C[i][0] = { h: i, d: 0, u: 0, t: 'eksik' }; for (let j = 1; j <= m; j++) C[0][j] = { h: j, d: 0, u: 0, t: 'fazla' };
    for (let i = 1; i <= n; i++) for (let j = 1; j <= m; j++) {
      const c = 100 * (soy[j - 1] - ist[i - 1]), t = tur(c), o = C[i - 1][j - 1], q = t === 'dogru' ? 1 : 0; let e = { h: o.h + 1 - q, d: o.d + q, u: o.u + Math.abs(c), t };
      const y = { ...C[i - 1][j], t: 'eksik' }; y.h++; if (iyi(y, e)) e = y; const z = { ...C[i][j - 1], t: 'fazla' }; z.h++; if (iyi(z, e)) e = z; C[i][j] = e;
    }
    const a = []; for (let i = n, j = m; i || j;) { const t = C[i][j].t; if (t === 'eksik') a.unshift({ t, i: --i }); else if (t === 'fazla') a.unshift({ t, j: --j }); else { i--; j--; a.unshift({ t, i, j, sent: 100 * (soy[j] - ist[i]) }); } } return a;
  }
  const say = (a, t) => a.filter(q => q.t === t).length;
  const ozet = (a, n) => ({ dogru: say(a, 'dogru'), istenen: n, yanlis: say(a, 'yanlis'), oktav: say(a, 'oktav'), eksik: say(a, 'eksik'), fazla: say(a, 'fazla') });

  // Ezgi baştan sona aynı aralıkla kaydıysa bu, tek tek yanlış notadan başka bir şeydir: "biçimi doğru, tonu başka".
  function tonKaymasi(ist, soy) {
    let en = { d: 0, s: 0 }; for (const a of soy) for (const b of ist) { const s = a - b, h = hizala(ist.map(q => q + s), soy), e = h.filter(q => q.t === 'dogru'); if (e.length > en.d || (e.length === en.d && Math.abs(s) < Math.abs(en.s))) en = { d: e.length, s: orta(e.map(q => soy[q.j] - ist[q.i])) }; }
    return Math.abs(en.s) > .5 && en.d >= Math.max(3, Math.ceil(ist.length * .8)) ? { ses: en.s, uyan: en.d } : null;
  }

  function dinle(x, hz, oda) { const g = duzey(x, hz, oda); if (g.durum !== 'var') return { g }; const iz = perdeIzi(x, hz, g.kapi), ses = iz.filter(q => q.k != null); return { g, iz, ses, basladi: ses.length ? ses[0].t : null }; }
  const YOK = (durum, oda) => ({ durum, oda });

  // Tek ses: tutulan notanın ortanca perdesi, belirgin bir nota yoksa bütün cevabınki. Vibrato birden çok nota sayılmaz.
  function tekSes(x, hz, ist, oda) {
    const { g, iz, ses, basladi } = dinle(x, hz, oda); if (g.durum !== 'var') return YOK(g.durum, g.oda); if (ses.length < 15) return YOK('belirsiz', g.oda);
    const n = notalar(iz, false), u = n.length ? n.reduce((a, b) => sure(b) > sure(a) ? b : a) : null, k = u && sure(u) >= .6 * ses.length * ADIM ? u.k : orta(ses.map(q => q.k)), sent = 100 * (k - ist), t = tur(sent);
    return { durum: 'olculdu', oda: g.oda, tur: 'nota', adimlar: [{ t, i: 0, j: 0, sent }], hedef: [ist], soylenen: [k], ...ozet([{ t }], 1), basladi, tutus: u && Math.abs(u.k - k) < .5 ? tutus(u, iz) : null };
  }
  function dizi(x, hz, ist, oda) {
    const { g, iz, basladi } = dinle(x, hz, oda); if (g.durum !== 'var') return YOK(g.durum, g.oda); const n = notalar(iz); if (!n.length) return YOK('belirsiz', g.oda); if (n.length > 64) return YOK('uzun', g.oda);
    const soy = n.map(s => s.k), a = hizala(ist, soy), z = ozet(a, ist.length); let yon = 0, yonSay = 0;
    for (let i = 1; i < a.length; i++) if (a[i].i != null && a[i].j != null && a[i - 1].i != null && a[i - 1].j != null) { yonSay++; if (Math.sign(ist[a[i].i] - ist[a[i - 1].i]) === Math.sign(soy[a[i].j] - soy[a[i - 1].j])) yon++; }
    return { durum: 'olculdu', oda: g.oda, tur: 'dizi', adimlar: a, hedef: ist, soylenen: soy, ...z, basladi, ton: z.dogru === ist.length ? null : tonKaymasi(ist, soy), yon, yonSay, arayla: n.length > 1 ? orta(n.slice(1).map((s, i) => s.a - n[i].a)) : null, son: tutus(n[n.length - 1], iz) };
  }

  // ---- Alkış (uygulamadaki ClapOnsetDetector, normalizeClapTempo ve EventRhythmAnalyzer) ----
  function alkislar(x, hz) {
    const h = Math.round(hz * .005), y = []; let once = -120, taban = -70, son = null, bas = 0; while (bas < x.length && x[bas] === 0) bas++;
    for (let a = bas; a + h <= x.length; a += h) {
      let s = 0; for (let i = a; i < a + h; i++) s += x[i] * x[i]; const db = 10 * Math.log10(s / h + 1e-12), ms = (a - bas) * 1000 / hz;
      if (ms >= 150 && (son == null || ms - son >= 90) && db >= -42 && db - taban >= 16 && db - once >= 9) { son = ms; y.push(ms); }
      taban += (db - taban) * (db < taban || ms < 150 ? .3 : .01); once = db;
    }
    return { y, bas: bas * 1000 / hz };
  }
  // Alkış sorulanla ilgisiz mi? Puanı değiştirmez, yalnız jürinin yeniden sormasına karar verir. En uygun hız ve başlangıçla kaç vuruşun oturduğuna
  // bakar; bir vuruşu kaçıran, fazladan vuran ya da başka hızda alkışlayan ilgisiz sayılmaz. Sınırlar yapay alkışlarla seçildi, taslaktır.
  const ALAKA = { ms: 90, enAz: .75, hiz: [.45, 2.2] };
  function alakasiz({ hedef: ist, soylenen: y }) {
    const n = ist.length, m = y.length; if (Math.abs(m - n) * 2 > n) return true; let en = 0;
    for (let i = 0; i < n; i++) for (let k = i + 1; k < n; k++) for (let j = 0; j < m; j++) for (let l = j + 1; l < m; l++) {
      const c = (ist[k] - ist[i]) / (y[l] - y[j]); if (c < ALAKA.hiz[0] || c > ALAKA.hiz[1]) continue; const b = ist[i] - c * y[j]; let s = 0;
      for (let q = 0, p = 0; q < n && p < m;) { const d = c * y[p] + b - ist[q]; if (Math.abs(d) <= ALAKA.ms) { s++; q++; p++; } else if (d < 0) p++; else q++; } en = Math.max(en, s);
    }
    return 2 * en / (n + m) <= ALAKA.enAz;
  }
  function ritim(x, hz, ist, oda) {
    const g = duzey(x, hz, oda), { y, bas } = alkislar(x, hz); if (y.length < 2) return YOK(g.durum === 'gurultu' ? 'gurultu' : 'duyulmadi', g.oda);
    const R = ist[ist.length - 1] - ist[0], U = y[y.length - 1] - y[0], esit = y.length === ist.length, oran = esit ? U / R : null, v = y.map(q => (q - y[0]) * (esit ? R / U : 1) + ist[0]);
    const n = ist.length, m = v.length, C = Array.from({ length: n + 1 }, () => Array.from({ length: m + 1 }, () => ({ s: 0, u: 0, t: 'eksik' }))); for (let j = 1; j <= m; j++) C[0][j].t = 'fazla';
    const iyi = (a, b) => a.s > b.s || (a.s === b.s && a.u < b.u);
    for (let i = 1; i <= n; i++) for (let j = 1; j <= m; j++) { let e = { ...C[i - 1][j], t: 'eksik' }; const z = { ...C[i][j - 1], t: 'fazla' }; if (iyi(z, e)) e = z; const u = Math.abs(v[j - 1] - ist[i - 1]); if (u <= ALKIS_MS) { const o = C[i - 1][j - 1], w = { s: o.s + 1, u: o.u + u, t: 'dogru' }; if (iyi(w, e)) e = w; } C[i][j] = e; }
    const a = []; for (let i = n, j = m; i || j;) { const t = !i ? 'fazla' : !j ? 'eksik' : C[i][j].t; if (t === 'dogru') { i--; j--; a.unshift({ t, i, j, ms: v[j] - ist[i] }); } else if (t === 'eksik') a.unshift({ t, i: --i }); else a.unshift({ t, j: --j }); }
    // Uzun ve kısa aralıkların oranı: aksak ritmin kimliği budur. Hızdan etkilenmez.
    const ara = ist.slice(1).map((q, i) => q - ist[i]), kisa = Math.min(...ara), uzunA = Math.max(...ara), f = y.slice(1).map((q, i) => q - y[i]);
    const ayni = (p, q) => Math.abs(p - q) <= 2, boy = esit && !ayni(uzunA, kisa) ? { olmali: uzunA / kisa, oldu: ort(f.filter((_, i) => ayni(ara[i], uzunA))) / ort(f.filter((_, i) => ayni(ara[i], kisa))) } : null; // 2 ms: yuvarlanmış vuruşlar eşit sayılır
    return { durum: 'olculdu', oda: g.oda, tur: 'ritim', adimlar: a, hedef: ist, soylenen: v, ...ozet(a, n), basladi: (bas + y[0]) / 1000, oran, boy };
  }

  // ---- Eser ----
  // Notaları bilinmediği için doğru ya da yanlış denmez; yalnız sesin kendisi okunur.
  function eser(x, hz, oda) {
    const { g, iz, ses, basladi } = dinle(x, hz, oda); if (g.durum !== 'var') return YOK(g.durum, g.oda); if (!ses.length) return YOK('belirsiz', g.oda);
    const cumle = [[ses[0]]]; ses.slice(1).forEach((q, i) => { if (q.t - ses[i].t >= .25) cumle.push([]); cumle[cumle.length - 1].push(q); });
    const boy = cumle.map(c => c[c.length - 1].t - c[0].t + ADIM), top = boy.reduce((a, b) => a + b, 0); if (top < 5) return YOK('kisa', g.oda);
    const n = notalar(iz), kalici = n.filter(s => sure(s) >= .2), uzun = n.filter(s => sure(s) >= .6).map(s => tutus(s, iz)).filter(q => q.dalga != null), vib = uzun.filter(q => q.vibrato), es = cumle.slice(1).map((c, i) => c[0].t - cumle[i][cumle[i].length - 1].t - ADIM);
    const db = ses.map(q => q.db).sort((a, b) => a - b);
    return { durum: 'olculdu', oda: g.oda, tur: 'eser', basladi, sure: ses[ses.length - 1].t - ses[0].t, cumle: boy, uzunCumle: Math.max(...boy), esler: es, uzunEs: es.length ? Math.max(...es) : 0, notaSay: kalici.length, bas: kalici.slice(0, 10).map(s => s.k),
      kalin: kalici.length ? Math.round(Math.min(...kalici.map(s => s.k))) : null, ince: kalici.length ? Math.round(Math.max(...kalici.map(s => s.k))) : null, uzunSay: uzun.length, dalga: uzun.length ? orta(uzun.map(q => q.dalga)) : null, kayma: uzun.length ? orta(uzun.map(q => q.kayma)) : null,
      vibrato: vib.length >= 2 && vib.length >= uzun.length / 2 ? { hz: orta(vib.map(q => q.vibrato.hz)), sent: orta(vib.map(q => q.vibrato.sent)), say: vib.length } : null, nuans: db[Math.floor(db.length * .95)] - db[Math.floor(db.length * .1)], akort: akortKaymasi(kalici) };
  }
  // Eşlik yokken sesin genel yüksekliği kayar mı? Notalar bilinmediği için yalnız yarım sesin içindeki yere bakılır ve pencere pencere izlenir.
  // Notalar ortak bir akorda toplanmıyorsa (makam perdeleri, konuşur gibi söyleyiş) sonuç verilmez.
  function akortKaymasi(n) {
    if (n.length < 16) return null; const P = 8, y = []; for (let i = 0; i + P <= n.length; i += 2) { let c = 0, s = 0, t = 0; for (const q of n.slice(i, i + P)) { const w = Math.min(1, sure(q)); c += w * Math.cos(2 * Math.PI * q.k); s += w * Math.sin(2 * Math.PI * q.k); t += w; } if (Math.hypot(c, s) / t < .7) return null; y.push(Math.atan2(s, c) / (2 * Math.PI)); }
    let top = 0; for (let i = 1; i < y.length; i++) { let f = y[i] - y[i - 1]; f -= Math.round(f); if (Math.abs(f) > .3) return null; top += f; } return Math.round(100 * top);
  }
  // Eserin başı ikinci kez söylenince ilkine göre kaç yarım ses aşağıda? Aynı başlangıç tanınmazsa null.
  function basFarki(a, b) { if (!a?.length || !b?.length) return null; const n = Math.min(8, a.length, b.length); if (n < 4) return null; const p = a.slice(0, n), q = b.slice(0, n), t = tonKaymasi(p, q); if (t) return t.ses; return hizala(p, q).filter(r => r.t === 'dogru').length >= Math.max(3, Math.ceil(n * .8)) ? 0 : null; }

  const olc = (g, x, hz, oda = null) => g.tur === 'nota' ? tekSes(x, hz, g.hedef[0], oda) : g.tur === 'dizi' ? dizi(x, hz, g.hedef, oda) : g.tur === 'ritim' ? ritim(x, hz, g.hedef, oda) : eser(x, hz, oda);
  return { olc, alakasiz, basFarki, perdeIzi, notalar, hizala, hzPerde, perde };
})();
if (typeof module !== 'undefined') module.exports = Olcum;
else if (typeof WorkerGlobalScope !== 'undefined' && self instanceof WorkerGlobalScope) onmessage = ({ data: { no, g, x, hz, oda } }) => { let y; try { y = Olcum.olc(g, x, hz, oda); } catch (e) { y = { durum: 'hata', neden: String(e) }; } postMessage({ no, y }); };
