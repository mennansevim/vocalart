// Örnek adaylar: aynı sınavı farklı kusurlarla geçen yapay sesler. Sınama (yorum-sina.js) ve sayfadaki "örnek sonuç" bunları kullanır.
const Adaylar = (() => {
  const HEDEF = (t) => ({ 'Tek ses': [7, 4, 9].map(k => ({ tur: 'nota', hedef: [t + k] })), 'Ezgi': [{ tur: 'dizi', hedef: [0, 4, 2, 5, 4].map(k => t + k) }], 'Ritim': [[0, 1, 2, 2.5, 3, 4].map(x => x * 680), [0, 2, 5, 7, 10].map(x => x * 60000 / 220)].map(hedef => ({ tur: 'ritim', hedef })), 'Eser': [{ tur: 'eser' }], 'Ses genişliği': [0, 1, 2].map(i => ({ tur: 'dizi', hedef: [0, 2, 4, 5, 7, 5, 4, 2, 0].map(k => t + k + i) })) });
  const EZGI = [57, 59, 60, 62, 64, 62, 60, 59, 57, 60, 64, 65, 67, 65, 64, 62, 60, 62, 59, 57], eserNotalari = (kay, pes = 0, n = 20) => EZGI.slice(0, n).map((k, i) => ({ k: k - 5 - pes + kay * i / 19, sn: i % 8 === 7 || i === 19 ? 1.5 : .62, ara: i && i % 8 === 0 ? .6 : 0, guc: [.45, 1, .7][Math.floor(i / 8)] }));
  // Her aday: sapma (yarım ses) listeleri ve ses özellikleri.
  const ADAY = {
    karma: { ad: 'Karışık', tek: [-.08, .1, -.85], ezgi: [0, .05, -.1, -1.1, 0], alkis: [[0, .02, -.03, .02, .03, 0], [0, .1, 0, .12, 0]], eser: -.55, dizi: [[0, 0, -.05, -.1, -.3, -.12, 0, 0, 0], [0, 0, -.1, -.2, -.62, -.2, -.1, 0, 0], [0, 0, -.1, -.25, -.7, -.62, -.1, 0, 0]], pes: 3, s: { vib: .3 }, alt: 1.1 },
    temiz: { ad: 'Kusursuz', tek: [0, .04, -.03], ezgi: [0, .02, 0, -.03, 0], alkis: [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0]], eser: 0, dizi: [[0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0, 0]], pes: 2, s: { vib: 0 } },
    oktav: { ad: 'Bir oktav aşağıda', tek: [-12, -12, -12], ezgi: [-12, -12, -12, -12, -12], alkis: [[0, 0, 0, null, 0, 0], [0, 0, 0, 0, 0]], eser: 0, dizi: [Array(9).fill(-12), Array(9).fill(-12), Array(9).fill(-12)], pes: 0, s: {} },
    kayik: { ad: 'Başka tondan', tek: [1.4, -.3, -.28], ezgi: [2, 2.05, 2, 1.95, 2], alkis: [[0, .5, .9, 1.7, 2.2, 3], [0, .03, 0, -.04, 0]], eser: .5, dizi: [Array(9).fill(0), Array(9).fill(-1), Array(9).fill(-2)], pes: -2, s: { vib: .2 } },
  };
  // Her cevabı sırayla verir: (bölüm, soru, görev, ses) → ölçüm. Sayfa donmasın diye arada nefes alır.
  async function gecir(ad, olc, t = 48, hz = 32000) {
    const a = ADAY[ad], H = HEDEF(t), k = {}; let no = 1; const ver = async (b, i, g, s) => { (k[b] ||= [])[i] = await olc(g, s.x, s.hz); await new Promise(r => setTimeout(r)); }, S = (n, e = {}) => Ornek.soyle(n, { hz, tohum: no++, ...a.s, ...e }), son = (j, n) => j === n - 1;
    for (let i = 0; i < 3; i++) await ver('Tek ses', i, H['Tek ses'][i], S([{ k: H['Tek ses'][i].hedef[0] + a.tek[i], sn: 1.7, alt: a.alt || 0 }]));
    await ver('Ezgi', 0, H.Ezgi[0], S(H.Ezgi[0].hedef.map((q, j) => ({ k: q + a.ezgi[j], sn: son(j, 5) ? 1.1 : .66 }))));
    for (let i = 0; i < 2; i++) await ver('Ritim', i, H.Ritim[i], Ornek.alkis(H.Ritim[i].hedef.map((q, j) => a.alkis[i][j] == null ? null : q / 1000 + a.alkis[i][j]).filter(q => q != null), { hz, tohum: no++ }));
    await ver('Eser', 0, H.Eser[0], S(eserNotalari(a.eser))); for (let i = 0; i < 3; i++) await ver('Ses genişliği', i, H['Ses genişliği'][i], S(H['Ses genişliği'][i].hedef.map((q, j) => ({ k: q + a.dizi[i][j], sn: son(j, 9) ? .9 : .4 }))));
    const p = S(eserNotalari(0, a.pes, 10)), r = await olc({ tur: 'eser' }, p.x, p.hz); return { k, d: { tekrar: ad === 'karma' ? 1 : 0, duyulmayan: 0, kesildi: false, pes: { fark: Olcum.basFarki(k.Eser[0].bas, r.bas) } } };
  }
  return { ADAY, gecir, HEDEF };
})();
if (typeof module !== 'undefined') module.exports = Adaylar;
