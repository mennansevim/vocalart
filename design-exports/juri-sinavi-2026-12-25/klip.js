// Klip yuvaları. Klasörde dosya varsa o oynar, yoksa oda.js'teki yer tutucu görünür.
// Jüri çiftleri: 3 (seçilen) Gökçe Deniz + 1. jürinin sakallı erkeği, 1 ilk ikili, 2 genç ikili (?juri=1, ?juri=2). 2 ve 3 metin2.js'i
// söyler. Dosya adlarının başındaki J2- ve J3- okunurken atılır. Araya giren Y sözlerinden provada Y14 ve Y15 (ses duyulmayınca) ile Y07 (ritimde çok alakasız alkış) var.
const JURI = { 1: 1, 2: 2 }[new URLSearchParams(location.search).get('juri')] || 3;
const KAYNAK = { 1: [['klipler/', /./]], 2: [['klipler2/', /./]], 3: [['klipler2/', /^A/], ['klipler/', /^P\.png$/], ['klipler3/', /^(P|Y07|Y1[45]|A-)/]] }[JURI];
if (JURI !== 1) for (const id in SOZ) SOZ[id] = SOZ2[id];
Object.assign(SOZ, { 'Y07-pek-olmadi': SOZ2['Y07-pek-olmadi'] }, JURI === 1 ? { 'Y15-duyamadim': 'Sizi tam duyamadım. Bir daha söyler misiniz?', 'Y14-olsun-devam': 'Olsun, devam edelim.' } : { 'Y15-duyamadim': SOZ2['Y15-duyamadim'], 'Y14-olsun-devam': SOZ2['Y14-olsun-devam'] });
if (JURI === 3) SOZ['P09-yarim-ses'] = 'Şimdi yarım ses yukarıdan.'; // klipten "hadi" kesildi; Kaya'nın klibinde duruyor
// Çalma kliplerinde saniyeler: başlangıç (bas), bakış tuşlarda (indi), baş en durgun (don), gözler yeniden kamerada (dondu). Klip hep normal
// hızda oynar; ses sürerken don karesinde bekler, çıkış aynı kareden sürer. Klip değişirse yeniden ölç. sure: bu klibin yettiği en uzun ses.
const CALMA = JURI === 3 ? [
  { id: 'P-caliyor-kisa', sure: 2.5, bas: 0, indi: .6, don: 1.6, dondu: 2.9 },
  { id: 'P-caliyor-orta', sure: 99, bas: 0, indi: .6, don: 3.6, dondu: 5.1 },
] : [{ id: 'P-caliyor', sure: 99, bas: .4, indi: 1.15, don: 2.9, dondu: 4.6 }];
const calma = (id) => CALMA.find(c => c.id === id);
if (JURI === 3) for (const c of CALMA) DONGU[c.id] = DONGU['P-caliyor'];
for (const k of ['A', 'P']) DONGU[k + '-onay'] = ['Başıyla onaylıyor']; // doğru cevaptan sonra bir kez oynar, döngü değildir
const Klip = (() => {
  const blob = {}, durgun = {}; let hazir = null;
  async function bul() { // geliştirme sunucusu klasör listesi verir; vermezse yer tutucuyla sürer
    try {
      await Promise.all(KAYNAK.map(async ([KLASOR, sec]) => {
      const h = await (await fetch(KLASOR, { cache: 'no-store' })).text(), ad = [...new DOMParser().parseFromString(h, 'text/html').querySelectorAll('a')].map(a => decodeURIComponent(a.getAttribute('href') || ''));
      await Promise.all(ad.map(async (d) => {
        const m = d.replace(/^J\d-/, '').match(/^([^/]+)\.(mp4|webm|mov|png|jpe?g|webp)$/i); if (!m || !sec.test(m[0])) return;
        const video = /mp4|webm|mov/i.test(m[2]); if (video ? !(SOZ[m[1]] || DONGU[m[1]]) : !KISI[m[1]]) return;
        const yol = KLASOR + encodeURIComponent(d), u = SOZ[m[1]] ? yol + '?v=2' : URL.createObjectURL(await (await fetch(yol, { cache: 'no-store' })).blob()); // sözler büyük, sırası gelince yüklenir
         (video ? blob : durgun)[m[1]] = u;
      }));
      }));
    } catch { }
  }
  const el = {}; // A, P → { kok, yer, et, video }
  function kur(oda) {
    for (const k of ['A', 'P']) {
      const kok = document.createElement('div'); kok.className = 'kisi ' + k; kok.innerHTML = durgun[k] ? `<img src="${durgun[k]}" alt="">` : Oda[k];
      const et = document.createElement('div'); et.className = 'et'; kok.append(et); oda.append(kok); el[k] = { kok, et, video: null };
    }
  }
  const birak = (e, v) => { if (!v) return; v.classList.remove('acik'); v.pause(); setTimeout(() => v.remove(), 220); if (e.video === v) e.video = null; };
  // Bir klibi göster. Dönen söz: klip varsa videonun bitişi, yoksa null.
  function goster(k, id) {
    const e = el[k], soz = !!SOZ[id]; if (!e) return null; if (e.id === id && !soz) return null; e.id = id;
    e.kok.dataset.hal = soz ? 'konusuyor' : id;
    e.et.innerHTML = `<b>${id}</b>${soz ? 'konuşma · yaklaşık ' + String(sozSuresi(id)).replace('.', ',') + ' sn' : DONGU[id][0] + (id.endsWith('-onay') ? '' : ' · döngü')}`;
    const eski = e.video; if (!blob[id]) { birak(e, eski); return null; }
    const v = document.createElement('video'); v.src = blob[id]; v.playsInline = true; v.loop = !soz && !id.endsWith('-onay'); v.muted = !soz; v.preload = 'auto'; const c = calma(id); if (c) { v.loop = false; v.currentTime = c.bas; } e.kok.insertBefore(v, e.et); e.video = v;
    v.oncanplay = () => { v.classList.add('acik'); if (eski) birak(e, eski); };
    const bitti = new Promise(r => { v.onended = () => r(); v.onerror = () => { if (e.video === v) e.video = null; v.remove(); r(); }; });
    v.play().catch(() => v.onerror()); return soz ? bitti : null;
  }
  return { hazirla: () => hazir ||= bul(), kur, goster, el, sifirla() { for (const k in el) { el[k].video?.pause(); delete el[k]; } }, sayi: () => Object.keys(blob).length + Object.keys(durgun).length, var: (id) => !!blob[id], yz: () => Object.keys(blob).length + Object.keys(durgun).length > 0 };
})();
