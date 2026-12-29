// Yapay aday: perdesi, zamanı ve kusurları önceden bilinen "na" sesi ve alkış. İki işi var: ölçümü sınamak (olcum-sina.js)
// ve mikrofon yokken sonuç ekranının örneğini göstermek. İnsan sesi değildir; gerçek sesle sınamanın yerini tutmaz.
const Ornek = (() => {
  const rastgele = (t) => () => { t = (t + 0x6D2B79F5) | 0; let q = Math.imul(t ^ (t >>> 15), 1 | t); q = (q + Math.imul(q ^ (q >>> 7), 61 | q)) ^ q; return ((q ^ (q >>> 14)) >>> 0) / 4294967296; };
  const TAB = Float32Array.from({ length: 65536 }, (_, i) => Math.sin(2 * Math.PI * i / 65536)), sinus = (d) => TAB[((d - Math.floor(d)) * 65536) & 65535]; // d: dönem
  // Oda: pesi baskın hışırtı ve isteğe bağlı şebeke uğultusu.
  function oda(sn, hz, db, r, ugultu = 0) { const x = new Float32Array(Math.round(sn * hz)), g = 10 ** (db / 20); let a = 0; for (let i = 0; i < x.length; i++) { a = .9 * a + .1 * (r() * 2 - 1); x[i] = g * (a * 6 + .4 * (r() * 2 - 1)) + ugultu * (Math.sin(2 * Math.PI * 50 * i / hz) + .5 * Math.sin(2 * Math.PI * 100 * i / hz)); } return x; }
  // notalar: { k: perde, sn, ara (önündeki sessizlik), alt (alttan giriş, yarım ses), kay (nota boyunca kayma, yarım ses), guc }
  function soyle(notalar, s = {}) {
    const { hz = 48000, tohum = 1, bas = .8, son = .5, guc = .16, kayma = .07, vib = 0, vibHz = 5.6, oynama = .06, odaDb = -62, hece = true, ugultu = 0, nefes = .012 } = s, r = rastgele(tohum), T = [];
    let t = bas; for (const n of notalar) { t += n.ara || 0; T.push({ ...n, a: t, b: t + n.sn }); t += n.sn; } const x = oda(t + son, hz, odaDb, r, ugultu), F = [[750, 130, 1], [1200, 150, .55], [2700, 220, .3], [3400, 300, .18]];
    const kaz = (f, n) => n ? Math.exp(-f / 320) : .06 + F.reduce((a, [c, w, g]) => a + g / (1 + ((f - c) / w) ** 2), 0); let faz = 0, w1 = 0, w2 = 0, hed = 0, G = null;
    for (let j = 0; j < T.length; j++) {
      const n = T[j], o = T[j - 1], bagli = o && n.a - o.b < .001, sonra = T[j + 1] && T[j + 1].a - n.b < .001; hed = 0;
      for (let i = Math.round(n.a * hz); i < Math.round(n.b * hz); i++) {
        const u = i / hz - n.a; if (i % 480 === 0) hed = (r() * 2 - 1) * oynama; w1 += (hed - w1) * .0006; w2 += (w1 - w2) * .002;
        let k = n.k + (n.kay || 0) * u / n.sn + w2; if (bagli && u < kayma) k += (o.k + (o.kay || 0) - n.k) * (.5 + .5 * Math.cos(Math.PI * u / kayma)); if (n.alt && u < .22) k -= n.alt * (.5 + .5 * Math.cos(Math.PI * u / .22));
        if (vib) k += vib * Math.min(1, Math.max(0, (u - .15) / .25)) * Math.sin(2 * Math.PI * vibHz * u);
        const f = 440 * 2 ** ((k - 69) / 12); faz += f / hz; const burun = hece && u < .06; if (!G || i % 96 === 0) { const H = Math.min(28, Math.floor(5200 / f)); G = Array.from({ length: H }, (_, h) => kaz(f * (h + 1), burun) / (h + 1) ** .6); }
        let v = 0; for (let h = 0; h < G.length; h++) v += G[h] * sinus((h + 1) * faz + h * h * .111);
        const zarf = Math.min(1, bagli ? 1 : u / .04) * Math.min(1, sonra ? 1 : (n.b - n.a - u) / .08) * (burun ? .7 : 1); x[i] += guc * (n.guc || 1) * zarf * (v * .55 + nefes * (r() * 2 - 1) * 4);
      }
    }
    for (let i = 0; i < x.length; i++) x[i] = Math.max(-1, Math.min(1, x[i])); return { x, hz, notalar: T };
  }
  // Alkış: 2 ms'de açılan, 40 ms'de sönen gürültü ve küçük bir oda yankısı.
  function alkis(anlar, s = {}) {
    const { hz = 48000, tohum = 1, bas = .8, son = .5, guc = .5, odaDb = -62 } = s, r = rastgele(tohum), x = oda(bas + anlar[anlar.length - 1] + son, hz, odaDb, r);
    for (const t of anlar) { const g = guc * (.7 + .6 * r()); let b = 0; for (let i = 0; i < hz * .18; i++) { const u = i / hz, j = Math.round((bas + t) * hz) + i; if (j >= x.length) break; b = .55 * b + .45 * (r() * 2 - 1); x[j] += g * b * (Math.min(1, u / .002) * Math.exp(-u / .012) + .06 * Math.exp(-u / .05)); } }
    for (let i = 0; i < x.length; i++) x[i] = Math.max(-1, Math.min(1, x[i])); return { x, hz };
  }
  return { soyle, alkis, oda, rastgele };
})();
if (typeof module !== 'undefined') module.exports = Ornek;
