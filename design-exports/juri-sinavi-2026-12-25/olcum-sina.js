// Ölçümü, doğru cevabı önceden bilinen seslerle sınar: node olcum-sina.js [bölüm]
// Bölümler: tek, tutus, ezgi, dizi, ritim, alaka, eser, zor, piyano. Yapay ses insan sesi değildir; geçmesi gerçek adayla geçeceğini göstermez.
const O = require('./olcum.js'), R = require('./ornek.js'), fs = require('fs'), path = require('path'), arg = process.argv.slice(2), hangi = arg.filter(a => !/^[-\d]/.test(a));
// "0/4" biçiminde bir sayı çok notalı sınamaları dilimler, "-a" kaçan örneğin notalarını yazar.
const [DL, DN] = (arg.find(a => /^\d+\/\d+$/.test(a)) || '0/1').split('/').map(Number), AYRINTI = arg.includes('-a'), YENI = +(process.env.TOHUM || 0); // TOHUM=5000: hiç görülmemiş örnekler
let hata = 0; const kosul = (ad, ok, not = '') => { if (!ok) hata++; console.log(`${ok ? '  tamam ' : '  HATA  '} ${ad}${not ? ' · ' + not : ''}`); };
const yuz = (a, b) => `${a}/${b}`, orta = (v) => [...v].sort((a, b) => a - b)[v.length >> 1], enb = (v) => Math.max(...v.map(Math.abs));
const B = {
  tek() { // 480 ses: perde, sapma, vibrato, alttan giriş ve oda gürültüsü rastgele
    const f = [], yanlis = []; let sinirda = 0;
    for (let i = DL; i < 480; i += DN) {
      const r = R.rastgele(11 + 577 * i + YENI);
      const ist = 45 + Math.floor(r() * 32), sap = (r() * 2 - 1) * 100, okt = r() < .12 ? (r() < .5 ? -12 : 12) : 0, k = ist + sap / 100 + okt; if (k < 41 || k > 81) continue;
      const s = R.soyle([{ k, sn: .8 + r() * 1.6, alt: r() < .3 ? .5 + r() * 1.5 : 0 }], { tohum: i + 1, vib: r() < .5 ? .15 + r() * .5 : 0, vibHz: 5 + r() * 1.5, odaDb: -70 + r() * 20, hz: r() < .5 ? 48000 : 44100, guc: .05 + r() * .25 }), y = O.olc({ tur: 'nota', hedef: [ist] }, s.x, s.hz);
      if (y.durum !== 'olculdu') { yanlis.push(`${i}: ${y.durum}`); continue; } const e = y.adimlar[0].sent - 100 * (k - ist); f.push(e);
      const bek = okt ? (Math.abs(sap) <= 50 ? 'oktav' : 'yanlis') : Math.abs(sap) <= 50 ? 'dogru' : 'yanlis'; if (Math.abs(Math.abs(sap) - 50) < 5) { sinirda++; continue; } if (y.adimlar[0].t !== bek) yanlis.push(`${i}: ${sap.toFixed(0)} sent ${bek}→${y.adimlar[0].t}`); if (AYRINTI && Math.abs(e) > 10) console.log(`    ${i}: istenen ${ist}, söylenen ${k.toFixed(2)}, okunan ${y.soylenen[0].toFixed(2)}, ses ${s.notalar[0].sn.toFixed(2)} sn, alt ${s.notalar[0].alt.toFixed(2)} · ${O.notalar(O.perdeIzi(s.x, s.hz, y.oda + 12), false).map(q => `${q.k.toFixed(2)}@${q.a.toFixed(2)}–${q.b.toFixed(2)}`).join(' ')}`);
    }
    kosul('tek ses kararı', !yanlis.length, `${f.length} ses, sınırda ${sinirda} ayrı; hata: ${yanlis.join(', ') || 'yok'}`); kosul('perde okuma farkı', enb(f) < 12, `ortanca ${orta(f.map(Math.abs)).toFixed(1)}, en çok ${enb(f).toFixed(1)} sent`);
  },
  tutus() {
    const y = (n, s) => { const q = R.soyle(n, s); return O.olc({ tur: 'nota', hedef: [57] }, q.x, q.hz).tutus; };
    let t = y([{ k: 57, sn: 2 }], { vib: 0 }); kosul('düz ses: vibrato yok, dalga küçük', !t.vibrato && t.dalga < 8 && Math.abs(t.kayma) < 8, `dalga ${t.dalga.toFixed(1)}, kayma ${t.kayma}`);
    for (const [v, h] of [[.3, 5.5], [.5, 6.2], [.8, 5]]) { t = y([{ k: 57, sn: 2 }], { vib: v, vibHz: h }); kosul(`vibrato ±${v * 100} sent, ${h}/sn`, t.vibrato && Math.abs(t.vibrato.hz - h) < .25 && Math.abs(t.vibrato.sent - v * 100) < 12, t.vibrato && `±${t.vibrato.sent.toFixed(0)}, ${t.vibrato.hz.toFixed(1)}/sn`); }
    for (const k of [-.4, .4]) { t = y([{ k: 57 - k / 2, kay: k, sn: 2 }]); kosul(`${k * 100} sent kayma`, Math.abs(t.kayma - k * 100) < 15, `${t.kayma}`); }
    t = y([{ k: 57, sn: 1.6, alt: 1.5 }]); kosul('alttan giriş', t.giris.sent < -60 && t.giris.sn > .08, `${t.giris.sent} sent, ${t.giris.sn.toFixed(2)} sn`); t = y([{ k: 57, sn: 1.6 }]); kosul('doğrudan giriş', Math.abs(t.giris.sent) < 40, `${t.giris.sent} sent, ${t.giris.sn.toFixed(2)} sn`);
  },
  ezgi() { cok('ezgi', [0, 4, 2, 5, 4], .7, 60); },
  dizi() { cok('ses genişliği', [0, 2, 4, 5, 7, 5, 4, 2, 0], .36, 60); },
  ritim() {
    const r = R.rastgele(5); for (const [ad, v] of [['düz', [0, 1, 2, 2.5, 3, 4].map(x => x * .68)], ['aksak', [0, 2, 5, 7, 10].map(x => x * 60 / 220)]]) {
      const ist = v.map(x => x * 1000), g = { tur: 'ritim', hedef: ist }; let ok = 0, ek = 0, faz = 0, hiz = 0; const N = 40;
      for (let i = 0; i < N; i++) { const c = .8 + r() * .5, a = v.map(x => x * c + (r() - .5) * .05); a[0] = Math.max(0, a[0]); const s = R.alkis(a, { tohum: i, guc: .12 + r() * .7, odaDb: -66 + r() * 12 }), y = O.olc(g, s.x, s.hz); if (y.dogru === ist.length && !y.fazla) ok++; if (y.oran && Math.abs(y.oran - c) < .05) hiz++;
        const b = R.alkis(v.filter((_, j) => j !== 2), { tohum: i }), z = O.olc(g, b.x, b.hz); if (z.dogru === ist.length - 1 && z.eksik === 1) ek++; const f = [...v, v[1] + (v[2] - v[1]) * .5].sort((p, q) => p - q), h = R.alkis(f, { tohum: i }), w = O.olc(g, h.x, h.hz); if (w.dogru === ist.length && w.fazla === 1) faz++; }
      kosul(`${ad} ritim`, ok === N && ek === N && faz === N && hiz === N, `doğru ${yuz(ok, N)}, eksik ${yuz(ek, N)}, fazla ${yuz(faz, N)}, hız ${yuz(hiz, N)}`);
    }
    const s = R.alkis([0, .6, 1.2, 1.8, 2.4], {}), y = O.olc({ tur: 'ritim', hedef: [0, 2, 5, 7, 10].map(x => x * 60000 / 220) }, s.x, s.hz); kosul('düzleşen aksak', y.boy && Math.abs(y.boy.oldu - 1) < .05 && Math.abs(y.boy.olmali - 1.5) < .01, `uzun/kısa ${y.boy?.oldu.toFixed(2)}, uyan ${y.dogru}/5`);
  },
  alaka() { // jüri ritmi yeniden çalsın mı: küçük hata tekrar ettirmez, ilgisiz alkış ettirir
    const H = { düz: [0, 1, 2, 2.5, 3, 4].map(x => x * .68), aksak: [0, 2, 5, 7, 10].map(x => x * 60 / 220) }, N = 60;
    for (const [ad, v] of Object.entries(H)) {
      const n = v.length, L = v[n - 1], r = R.rastgele(77 + n + YENI), oyn = (a, q) => a.map((x, i) => i ? x + (r() * 2 - 1) * q : 0).sort((p, q) => p - q), hiz = () => .8 + r() * .5, ras = (m, en, ek) => { let t = 0; return Array.from({ length: m }, (_, i) => i ? t += en + r() * ek : 0); };
      const say = (f) => { let k = 0; for (let i = 0; i < N; i++) { const s = R.alkis(f(), { hz: 24000, tohum: i + 1 + YENI }), y = O.olc({ tur: 'ritim', hedef: v.map(q => q * 1000) }, s.x, s.hz); if (y.durum !== 'olculdu' || O.alakasiz(y)) k++; } return k; };
      const yakin = { doğru: () => { const c = .5 + r() * 1.5; return oyn(v.map(x => x * c), .03 * c); }, 'acemi ±90 ms': () => oyn(v, .09), 'bir eksik': () => { const c = hiz(), j = 1 + Math.floor(r() * (n - 1)); return oyn(v.filter((_, i) => i !== j).map(x => x * c), .03); }, 'bir fazla': () => { const c = hiz(), j = Math.floor(r() * (n - 1)); return oyn([...v, (v[j] + v[j + 1]) / 2].sort((p, q) => p - q).map(x => x * c), .03); } };
      const uzak = { 'iki alkış': () => [0, .3 + r() * 1.5], 'üç alkış': () => ras(3, .2, 1.4), 'on iki hızlı alkış': () => Array.from({ length: 12 }, (_, i) => i * .18), '10-14 rastgele': () => ras(10 + Math.floor(r() * 5), .15, .5) };
      for (const [k, f] of Object.entries(yakin)) { const t = say(f); kosul(`${ad}, ${k}: tekrar ettirmiyor`, t === 0, yuz(t, N)); } for (const [k, f] of Object.entries(uzak)) { const t = say(f); kosul(`${ad}, ${k}: tekrar ettiriyor`, t === N, yuz(t, N)); }
      const a = say(() => ras(n, .15, 1.1)), b = say(() => oyn(v.map((_, i) => i * L / (n - 1)), .03)), c = say(() => oyn(H[ad === 'düz' ? 'aksak' : 'düz'], .03)); console.log(`  bilgi  ${ad}: aynı sayıda rastgele ${yuz(a, N)}, eşit aralıklı ${yuz(b, N)}, öbür ritim ${yuz(c, N)} tekrar`);
    }
  },
  eser() {
    const c = (ks, sn, ara) => ks.map((k, i) => ({ k, sn, ara: i ? 0 : ara })), E = [57, 59, 60, 62, 64, 62, 60, 59], n = [...c(E, .5, 0), ...c([64, 65, 67, 65, 64], .8, .7), ...c([60, 59, 57, 55, 57], .7, .5), { k: 57, sn: 1.6, ara: .4 }];
    let s = R.soyle(n, { vib: .3 }), y = O.olc({ tur: 'eser' }, s.x, s.hz); kosul('eser: durak, uzun cümle, aralık', y.esler.length === 3 && Math.abs(y.uzunCumle - 4) < .15 && y.kalin === 55 && y.ince === 67, `durak ${y.esler?.length}, en uzun ${y.uzunCumle?.toFixed(2)}, ${y.kalin}–${y.ince}, vibrato ${y.vibrato?.hz.toFixed(1)} ±${y.vibrato?.sent.toFixed(0)}`);
    for (const d of [-60, 0, 50]) { const m = Array.from({ length: 28 }, (_, i) => ({ k: 57 + E[i % 8] - 57 + d / 100 * i / 27, sn: .5, ara: i % 8 ? 0 : .4 })); s = R.soyle(m); y = O.olc({ tur: 'eser' }, s.x, s.hz); kosul(`eser boyunca ${d} sent akort kayması`, y.akort != null && Math.abs(y.akort - d * 20 / 27) < 14, `${y.akort} (pencere ortalarında beklenen ${Math.round(d * 20 / 27)})`); }
    const k = Array.from({ length: 28 }, (_, i) => ({ k: 57 + (i * 137 % 71) / 10, sn: .5 })); s = R.soyle(k); y = O.olc({ tur: 'eser' }, s.x, s.hz); kosul('ortak akordu olmayan söyleyiş: sonuç yok', y.akort === null);
    const bas = (t) => { const q = R.soyle(n.slice(0, 10).map(z => ({ ...z, k: z.k - t })), { tohum: t + 2 }); return O.olc({ tur: 'eser' }, q.x, q.hz).bas; }; for (const t of [0, 2, 3, 5]) { const f = O.basFarki(bas(0), bas(t)); kosul(`eserin başı ${t} yarım ses pesten`, f != null && Math.abs(f + t) < .15, String(f?.toFixed(2))); }
  },
  zor() { // cevap olmayanlar, cevap diye okunmamalı
    const r = R.rastgele(3), hep = (ad, x, hz, bek) => { const v = [{ tur: 'nota', hedef: [55] }, { tur: 'dizi', hedef: [48, 52, 50, 53, 52] }, { tur: 'ritim', hedef: [0, 680, 1360] }, { tur: 'eser' }].map(g => O.olc(g, x, hz)); kosul(ad, v.every(y => y.durum !== 'olculdu') && (!bek || v[0].durum === bek), v.map(y => y.durum).join(', ')); };
    hep('sessizlik', new Float32Array(48000 * 4), 48000, 'duyulmadi'); hep('yalnız oda', R.oda(4, 48000, -60, r), 48000, 'duyulmadi'); hep('gürültülü oda', R.oda(4, 48000, -28, r), 48000, 'gurultu'); hep('çok kısa kayıt', new Float32Array(2000).fill(.1), 48000);
    const s = R.soyle([{ k: 55, sn: 1.5 }], { guc: 6 }); kosul('bozulmuş (kırpılmış) ses', O.olc({ tur: 'nota', hedef: [55] }, s.x, s.hz).durum === 'bozuk');
    const u = R.soyle([{ k: 55, sn: 1.5 }], { ugultu: .002 }); let y = O.olc({ tur: 'nota', hedef: [55] }, u.x, u.hz); kosul('şebeke uğultusu altında ses', y.dogru === 1, `${y.adimlar?.[0].sent.toFixed(0)} sent`);
    const w = R.soyle([{ k: 55, sn: 3 }], { bas: .02, son: .02 }); y = O.olc({ tur: 'nota', hedef: [55] }, w.x, w.hz, -60); kosul('hiç susmadan söyleyen (oda önceden biliniyor)', y.dogru === 1, y.durum);
    const a = R.alkis([0, .7, 1.4], {}); for (const g of [{ tur: 'nota', hedef: [55] }, { tur: 'dizi', hedef: [48, 52, 50] }]) { y = O.olc(g, a.x, a.hz); kosul(`${g.tur} sorusunda alkış nota sayılmıyor`, !y.dogru, y.durum); }
  },
  piyano() { // gerçek kayıt, bilinen perde: kullanıcının piyanosu
    const kok = path.join(__dirname, '../../design-exports/piyano-kayitlari-mennan-sevim'), AD = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 }, f = [], kotu = [];
    for (const d of fs.readdirSync(kok).filter(q => /^[A-G]\d\.wav$/.test(q))) { const m = 12 * (+d[1] + 1) + AD[d[0]]; if (m < 41 || m > 81) continue; const { x, hz } = wav(path.join(kok, d)), y = O.olc({ tur: 'nota', hedef: [m] }, x, hz, -70); if (y.durum !== 'olculdu') { kotu.push(`${d} ${y.durum}`); continue; } f.push(y.adimlar[0].sent); if (!y.dogru) kotu.push(`${d} ${y.adimlar[0].sent.toFixed(0)}`); }
    kosul('gerçek piyano notaları', !kotu.length, `${f.length} nota, ortanca sapma ${orta(f.map(Math.abs)).toFixed(1)}, en çok ${enb(f).toFixed(1)} sent; ${kotu.join(', ') || 'yanlış yok'}`);
  },
};
function wav(d) { const b = fs.readFileSync(d); let i = 12, hz, kn, bit; while (i < b.length) { const ad = b.toString('latin1', i, i + 4), n = b.readUInt32LE(i + 4); if (ad === 'fmt ') { kn = b.readUInt16LE(i + 10); hz = b.readUInt32LE(i + 12); bit = b.readUInt16LE(i + 22); } if (ad === 'data') { if (bit !== 16) throw Error(d + ' 16 bit değil'); const say = Math.min(n, b.length - i - 8) / 2 / kn, x = new Float32Array(say); for (let j = 0; j < say; j++) x[j] = b.readInt16LE(i + 8 + 2 * j * kn) / 32768; return { x, hz }; } i += 8 + n + n % 2; } }
// Çok notalı cevaplar: doğru söyleyiş, bir yanlış, bir eksik, bir fazla, oktav, ton kayması. Hız, vibrato, hece, gürültü rastgele.
function cok(ad, bicim, sn, N) {
  const g = (t) => ({ tur: 'dizi', hedef: bicim.map(k => t + k) }), h = { dogru: [], yanlis: [], eksik: [], fazla: [], oktav: [], ton: [] }, f = [];
  for (let i = DL; i < N; i += DN) {
    const r = R.rastgele(77 + 991 * i + YENI), t = 48 + Math.floor(r() * 14), c = .85 + r() * .5, s = { tohum: i + 1, vib: r() < .5 ? .1 + r() * .35 : 0, vibHz: 5 + r() * 1.5, hece: r() < .7, kayma: .04 + r() * .05, odaDb: -68 + r() * 14, guc: .06 + r() * .2 }, sap = bicim.map(() => (r() * 2 - 1) * .35), n = bicim.map((k, j) => ({ k: t + k + sap[j], sn: sn * c * (j === bicim.length - 1 ? 1.6 : 1), alt: !j && r() < .4 ? 1 : 0 })), son = (a, yeni = s) => { const q = R.soyle(a, yeni); return O.olc(g(t), q.x, q.hz); }, L = bicim.length, acik = (v, ad, i, y, n) => { if (AYRINTI && !v[v.length - 1]) console.log(`    ${ad} ${i}: söylenen ${n.map(q => q.k.toFixed(2)).join(' ')} · okunan ${y.soylenen?.map(q => q.toFixed(2)).join(' ')} · vib ${s.vib.toFixed(2)} hız ${c.toFixed(2)} oda ${s.odaDb.toFixed(0)} güç ${s.guc.toFixed(2)}`); }, p = 1 + Math.floor(r() * (L - 2));
    let y = son(n); h.dogru.push(y.dogru === L && !y.fazla); acik(h.dogru, 'dogru', i, y, n); if (y.dogru === L) y.adimlar.forEach((a, j) => f.push(a.sent - 100 * sap[j]));
    const yon = r() < .5 ? -1 : 1; let e = n.map((q, j) => j === p ? { ...q, k: q.k - sap[j] + yon * (1 + Math.floor(r() * 2)) } : q); if (Math.abs(e[p].k - e[p - 1].k) > .8 && Math.abs(e[p].k - e[p + 1].k) > .8) { y = son(e); h.yanlis.push(y.dogru === L - 1 && y.yanlis === 1); acik(h.yanlis, 'yanlis', i, y, e); }
    if (Math.abs(n[p - 1].k - n[p + 1].k) > .8) { y = son(n.filter((_, j) => j !== p)); h.eksik.push(y.dogru === L - 1 && y.eksik === 1); acik(h.eksik, 'eksik', i, y, n.filter((_, j) => j !== p)); }
    e = [...n]; e.splice(p, 0, { k: t + (bicim[p] + bicim[p - 1]) / 2 + 3.5, sn: sn * c }); y = son(e); h.fazla.push(y.dogru === L && y.fazla === 1);
    y = son(n.map(q => ({ ...q, k: q.k - 12 }))); if (t >= 53) { h.oktav.push(y.oktav === L && !y.dogru); acik(h.oktav, 'oktav', i, y, n); } y = son(n.map(q => ({ ...q, k: q.k + 2 }))); h.ton.push(y.ton && Math.abs(y.ton.ses - 2) < .4);
  }
  for (const k in h) kosul(`${ad}: ${k}`, h[k].every(Boolean), `${yuz(h[k].filter(Boolean).length, h[k].length)}${h[k].every(Boolean) ? '' : ' kaçan: ' + h[k].flatMap((v, i) => v ? [] : [i]).join(' ')}`); kosul(`${ad}: perde okuma farkı`, enb(f) < 20, `ortanca ${orta(f.map(Math.abs)).toFixed(1)}, en çok ${enb(f).toFixed(1)} sent`);
}
module.exports = { wav }; if (require.main === module) { for (const b of hangi.length ? hangi : Object.keys(B)) { console.log(b); const t = Date.now(); B[b](); console.log(`  (${((Date.now() - t) / 1000).toFixed(1)} sn)`); } console.log(hata ? `${hata} hata` : 'hepsi tamam'); process.exitCode = hata ? 1 : 0; }
