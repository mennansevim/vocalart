// Uygulamadaki ölçümün (lib/trainer/exam/jury/jury_measure.dart) bu klasördeki olcum.js ile aynı sonucu verdiğini
// denetleyen örnekleri yazar: node olcum-beklenen.js → test/trainer/jury/olcum_beklenen.json. Sesler yapaydır (ornek.js);
// test aynı sesleri Dart'ta yeniden üretir. olcum.js değişirse yeniden çalıştırılır.
const O = require('./olcum.js'), R = require('./ornek.js'), A = require('./adaylar.js'), fs = require('fs'), path = require('path');
const s16 = (x) => Float32Array.from(x, v => Math.floor(v * 32767 + .5) / 32768), yuv = (v) => typeof v === 'number' ? Math.round(v * 1e4) / 1e4 : Array.isArray(v) ? v.map(yuv) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).filter(([k]) => k !== 'f').map(([k, q]) => [k, yuv(q)])) : v;
const ornek = []; let no = 1;
function ekle(ad, g, ses) { const { tur, notalar, anlar, s } = ses, q = tur === 'ses' ? R.soyle(notalar, s) : R.alkis(anlar, s), y = O.olc(g, s16(q.x), q.hz); ornek.push({ ad, g, ses, y: yuv({ ...y, ...(g.tur === 'ritim' && y.durum === 'olculdu' ? { alakasiz: O.alakasiz(y) } : {}) }) }); return y; }
const ses = (notalar, s = {}) => ({ tur: 'ses', notalar, s: { hz: 48000, tohum: no++, ...s } }), alk = (anlar, s = {}) => ({ tur: 'alkis', anlar, s: { hz: 48000, tohum: no++, ...s } });
const EZGI = [57, 59, 60, 62, 64, 62, 60, 59, 57, 60, 64, 65, 67, 65, 64, 62, 60, 62, 59, 57], eserN = (kay, pes = 0, n = 20) => EZGI.slice(0, n).map((k, i) => ({ k: k - 5 - pes + kay * i / 19, sn: i % 8 === 7 || i === 19 ? 1.5 : .62, ara: i && i % 8 === 0 ? .6 : 0, guc: [.45, 1, .7][Math.floor(i / 8)] }));
const bas = [];
for (const [ad, a] of Object.entries(A.ADAY)) {
  const H = A.HEDEF(48);
  H['Tek ses'].forEach((g, i) => ekle(`${ad} tek ${i}`, g, ses([{ k: g.hedef[0] + a.tek[i], sn: 1.7, alt: a.alt || 0 }], a.s)));
  ekle(`${ad} ezgi`, H.Ezgi[0], ses(H.Ezgi[0].hedef.map((q, j) => ({ k: q + a.ezgi[j], sn: j === 4 ? 1.1 : .66 })), a.s));
  H.Ritim.forEach((g, i) => ekle(`${ad} ritim ${i}`, { ...g, hedef: g.hedef.map(Math.round) }, alk(g.hedef.map((q, j) => a.alkis[i][j] == null ? null : q / 1000 + a.alkis[i][j]).filter(q => q != null))));
  ekle(`${ad} dizi`, H['Ses genişliği'][1], ses(H['Ses genişliği'][1].hedef.map((q, j) => ({ k: q + a.dizi[1][j], sn: j === 8 ? .9 : .4 })), a.s));
  const e = ekle(`${ad} eser`, H.Eser[0], ses(eserN(a.eser), a.s)), p = ekle(`${ad} pesten`, H.Eser[0], ses(eserN(0, a.pes, 10), a.s)); bas.push({ ad, a: yuv(e.bas), b: yuv(p.bas), fark: yuv(O.basFarki(e.bas, p.bas)) });
}
const D = [0, 680, 1360, 1700, 2040, 2720];
ekle('ilgisiz iki alkış', { tur: 'ritim', hedef: D }, alk([0, 1.1])); ekle('ilgisiz on iki alkış', { tur: 'ritim', hedef: D }, alk(Array.from({ length: 12 }, (_, i) => i * .18))); ekle('tek alkış', { tur: 'ritim', hedef: D }, alk([.4]));
ekle('dar yarım ses', { tur: 'dizi', hedef: [60, 61, 60] }, ses([{ k: 60, sn: .7 }, { k: 60.62, sn: .7 }, { k: 60, sn: .7 }], { hece: true })); ekle('kısa eser', { tur: 'eser' }, ses([{ k: 57, sn: 3 }])); ekle('sessizlik', { tur: 'nota', hedef: [55] }, alk([.1], { guc: 0 })); ekle('bozuk ses', { tur: 'nota', hedef: [55] }, ses([{ k: 55, sn: 1.2 }], { guc: 6 }));
const cikis = path.join(__dirname, '../../test/trainer/jury/olcum_beklenen.json'); fs.writeFileSync(cikis, JSON.stringify({ ornek, bas }) + '\n'); console.log(ornek.length, 'örnek', fs.statSync(cikis).size, 'bayt');
