// Jüri notlarını yazdırır ve denetler: node yorum-sina.js [aday]
globalThis.Olcum = require('./olcum.js'); globalThis.Ornek = require('./ornek.js'); const A = require('./adaylar.js'), Y = require('./yorum.js'); let hata = 0;
const kotu = (s) => /undefined|NaN|null|Infinity|\[object/.test(s);
function yaz(ad, y) { console.log(`\n##### ${ad} · genel ${y.genel == null ? 'yok' : '%' + Y.yuzde(y.genel)}\n${y.gorus.join(' ')}`); for (const c of y.kartlar) console.log(`[${c.ad}] ${c.yuzde == null ? '–' : '%' + Y.yuzde(c.yuzde)} ${c.ozet}\n   ${c.soz.join('\n   ')}${c.calis ? '\n   → ' + c.calis : ''}`); if (y.tavir) console.log(`[Tavır] ${y.tavir.join(' ')}`); if (kotu(JSON.stringify([y.gorus, y.tavir, y.kartlar.map(c => [c.soz, c.calis, c.ozet])]).replace(/null/g, ''))) { hata++; console.log('HATA: bozuk metin'); } }
(async () => {
  for (const ad of process.argv[2] ? [process.argv[2]] : Object.keys(A.ADAY)) { const { k, d } = await A.gecir(ad, async (g, x, hz) => Olcum.olc(g, x, hz)); yaz(ad, Y.hazirla(k, d)); }
  if (process.argv[2]) return; const yok = (d) => ({ durum: d }); yaz('mikrofonsuz', Y.hazirla({ 'Tek ses': Array(3).fill(yok('mikrofonsuz')), Ezgi: [yok('mikrofonsuz')] })); yaz('sessiz ve gürültülü', Y.hazirla({ 'Tek ses': Array(3).fill(yok('duyulmadi')), Ritim: [yok('gurultu'), yok('duyulmadi')], Eser: [yok('kisa')] }, { duyulmayan: 6 })); yaz('hiçbir şey yok', Y.hazirla({}));
  process.exitCode = hata ? 1 : 0;
})();
