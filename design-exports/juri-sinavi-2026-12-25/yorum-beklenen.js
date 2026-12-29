// Uygulamadaki jüri notlarının (lib/trainer/exam/jury/jury_notes.dart) buradaki yorum.js ile aynı şeyi söylediğini denetleyen
// örnekleri yazar: node yorum-beklenen.js → test/trainer/jury/yorum_beklenen.json. Sesler yapaydır. yorum.js, olcum.js ya da
// adaylar.js değişirse yeniden çalıştırılır. Ses genişliği örneklere girmez: provada beş seslik dizidir, uygulamada 29 Aralık
// 2026'dan beri ses aralığı testinin merdiveni (tek tek sesler); onu uygulamanın kendi testleri denetler.
const gercek = require('./ornek.js'), fs = require('fs'), path = require('path'); let son = null;
globalThis.Olcum = require('./olcum.js');
globalThis.Ornek = { ...gercek, soyle: (notalar, s) => { son = { tur: 'ses', notalar, s }; return gercek.soyle(notalar, s); }, alkis: (anlar, s) => { son = { tur: 'alkis', anlar, s }; return gercek.alkis(anlar, s); } };
const A = require('./adaylar.js'), Y = require('./yorum.js'), s16 = (x) => Float32Array.from(x, v => Math.floor(v * 32767 + .5) / 32768);
(async () => {
  const cikti = [];
  for (const ad of Object.keys(A.ADAY)) {
    const sorular = [], { k, d } = await A.gecir(ad, async (g, x, hz) => { if (g.tur === 'ritim') g = { ...g, hedef: g.hedef.map(Math.round) }; sorular.push({ g, ses: son }); return Olcum.olc(g, s16(x), hz); }); sorular.splice(-4, 3); delete k['Ses genişliği']; const y = Y.hazirla(k, d);
    cikti.push({ ad, tekrar: d.tekrar, sorular, y: { genel: y.genel, gorus: y.gorus, tavir: y.tavir, kartlar: y.kartlar.map(({ ad, yuzde, ozet, soz, calis }) => ({ ad, yuzde, ozet, soz, calis })) } });
  }
  const cikis = path.join(__dirname, '../../test/trainer/jury/yorum_beklenen.json'); fs.writeFileSync(cikis, JSON.stringify(cikti) + '\n'); console.log(cikti.length, 'aday', fs.statSync(cikis).size, 'bayt');
})();
