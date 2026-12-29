// Sınavın sırası. Cevap mikrofondan alınır (mik.js), kurallarla ölçülür (olcum.js) ve jüri notuna çevrilir (yorum.js, sonuc.js).
// "Sıra sende" süreleri örnektir.
const $ = (s, k = document) => k.querySelector(s), tel = $('#tel');
const AZ = matchMedia('(prefers-reduced-motion:reduce)').matches;
const ayar = { cevap: 'dogru', gor: 'tam', konusma: 'yazi', tekrar: 'bir', kes: 'evet', ses: 'kalin', boy: 'buyuk', adlar: 'acik' };
const AYAR = {
  cevap: ['Mikrofon yokken cevabım', { dogru: 'Doğru sayılsın', yanlis: 'Yanlış sayılsın' }],
  gor: ['Konuşan kişi', { yarim: 'Eşit', buyuk: '%30 büyük', tam: 'Tam ekran' }],
  tekrar: ['Tekrar isteme', { bir: 'Bir kez', yok: 'Yok' }],
  kes: ['Eser', { evet: 'Jüri yarıda keser', hayir: 'Sonuna kadar' }],
  ses: ['Piyanonun yeri', { kalin: 'Kalın sesler', ince: 'İnce sesler' }],
  konusma: ['Jürinin konuşması', { yazi: 'Yalnız yazı', gecici: 'Bilgisayar sesi' }],
  boy: ['Telefon', { buyuk: '390', kucuk: '320' }],
  adlar: ['Klip adları', { acik: 'Göster', kapali: 'Gizle' }],
};
const DUR = 'durduruldu'; const OLCULEN = { 2: ['Tek ses'], 4: ['Ezgi'], 5: ['Ritim'], 6: ['Eser', 'Pesten'], 7: ['Ses genişliği'] };
let kayit = {}, olculen = [], odaDb = null, kesildi = null, duyulmayan = 0; // yalnız bu sayfa açıkken durur
let ctl = null, simdi = -1, tekrarSayisi = 0, yapilan = new Set(), secim = null, geciciSes = null, duzey = 0, acikMik = false;

const dur = (ms) => { const s = ctl.signal; return new Promise((ok, no) => { if (s.aborted) return no(DUR); const t = setTimeout(ok, ms); s.addEventListener('abort', () => { clearTimeout(t); no(DUR); }, { once: true }); }); };
// Düğmelerden birini ya da süreyi bekler; basılanın adını döndürür.
function bekle(dugmeler, ms) {
  const s = ctl.signal, d = $('.dug'); d.replaceChildren(...dugmeler.map(([ad, yazi, sinif = '']) => { const b = document.createElement('button'); b.className = sinif; b.dataset.ad = ad; b.textContent = yazi; return b; }));
  return new Promise((ok, no) => {
    if (s.aborted) return no(DUR); let t = 0; const son = (v) => { clearTimeout(t); d.onclick = null; if (v !== DUR) d.replaceChildren(); v === DUR ? no(DUR) : ok(v); };
    if (ms) t = setTimeout(() => son('sure'), ms); d.onclick = (e) => { const b = e.target.closest('button'); if (b) son(b.dataset.ad); }; s.addEventListener('abort', () => son(DUR), { once: true });
  });
}

function yaz(kim, soz, alt = '', mik = false) {
  $('.kim').innerHTML = (mik && Mik.durum() === 'var' ? '<i></i>' : '') + `<span>${mik && Mik.durum() !== 'var' ? 'Mikrofon kapalı, süreyle ilerler' : kim}</span>`; $('.kim').classList.remove('duyuldu'); $('.soz').textContent = soz; if (alt) { const s = document.createElement('small'); s.textContent = alt; $('.soz').append(s); }
  acikMik = mik; Mik.dinle(mik); tel.classList.toggle('sira', mik);
}
const on = (k) => { for (const x of ['A', 'P']) { const c = Klip.el[x]?.kok.classList; c?.toggle('on', x === k); c?.toggle('geri', x !== k); } };
// Konuşan ya da çalan kişi büyür; sıra öğrencideyken (k boş) ikisi eşit görünür.
const odak = (k = '') => { tel.dataset.odak = k; };
const hal = (a, p) => { Klip.goster('A', a); Klip.goster('P', p); };
const baslik = (b, alt = '') => { $('.ustserit b').textContent = b; $('.ustserit small').textContent = alt; };

function konustur(id) {
  if (ayar.konusma !== 'gecici' || !geciciSes) return null; const u = new SpeechSynthesisUtterance(SOZ[id]); u.voice = geciciSes; u.lang = 'tr-TR'; u.pitch = id[0] === 'P' ? .75 : 1.05;
  return new Promise(r => { u.onend = u.onerror = r; speechSynthesis.speak(u); setTimeout(r, 15000); });
}
async function soyle(id) {
  const k = id[0] === 'A' ? 'A' : 'P', bos = k + '-dinliyor'; Klip.goster(k === 'A' ? 'P' : 'A', k === 'A' ? 'P-dinliyor' : 'A-dinliyor'); on(k); odak(k);
  const video = Klip.goster(k, Klip.var(bos) && !Klip.var(id) ? bos : id); // sözün klibi yoksa fotoğrafa dönmez, canlı durur; söz yazıyla gelir
  yaz(KISI[k].ad, SOZ[id]);
  await Promise.race([video || konustur(id) || dur(sozSuresi(id) * 1000), bekle([['gec', 'Geç', 'sade']])]); $('.dug').replaceChildren(); $('.dug').onclick = null; speechSynthesis?.cancel();
  if (ctl.signal.aborted) throw DUR; Klip.goster(k, k + '-dinliyor'); await dur(260);
}
// Piyano sussun, yarım saniye geçsin, sonra sıra öğrencinin.
async function cal(notalar, hiz, son = 1.6) { const t = Ses.ham() + .15; for (const [m, v, s] of notalar) Ses.cal(m, t + v * hiz, s * hiz, .9); const u = Math.max(...notalar.map(n => n[1] * hiz)); await dur((u + son) * 1000 + 150); }
// Önce tuşlara bakar, sonra çalar; ses bitmeden gözünü kaldırmaz. Klip yoksa ses hemen başlar.
async function caldir(notalar, hiz, son) {
  const ses = Math.max(...notalar.map(n => n[1] * hiz)) + son, K = CALMA.find(c => ses <= c.sure);
  hal('A-dinliyor', K.id); on('P'); odak('P'); yaz('Mikrofon kapalı', 'Dinle'); const v = Klip.el.P.video, bizde = () => v && Klip.el.P?.video === v;
  for (let i = 0; i < 60 && bizde() && v.currentTime < K.indi; i++) await dur(40);
  // Baş .5 sn sonra kalkmaya başlar; o yüzden çıkış sesin bitişinden biraz önce sürer.
  const cikis = ses - .4; let calar = true;
  const don = async () => { while (calar && bizde() && v.currentTime < K.don) await dur(16); if (calar && bizde()) v.pause(); };
  await Promise.all([cal(notalar, hiz, son), don(), dur(cikis * 1000).then(() => { calar = false; if (bizde()) v.play().catch(() => 0); })]);
  for (let i = 0; i < 70 && bizde() && !v.ended && v.currentTime < K.dondu; i++) await dur(40);
}
const sira = async (baslikYazi, alt, ms, dug) => { hal(Klip.var('A-dinliyor') ? 'A-dinliyor' : 'A-yaziyor', 'P-dinliyor'); on('A'); odak(); yaz('Mikrofon açık', baslikYazi, alt, true); const d = $('.dug'), kes = (e) => { if (e.target.closest('button')) Mik.kes(); }; d.addEventListener('pointerdown', kes); try { return await bekle(dug, ms); } finally { d.removeEventListener('pointerdown', kes); Mik.kes(); if (!ctl.signal.aborted) yaz('', ''); } };
// Cevap bitince, ancak doğruysa, klibi olan üyeler başıyla onaylar. Yanlışta ve ölçülemeyende yüz yansız kalır, olumsuz mimik yoktur.
// Kararı ölçüm verir: bütün notalar ya da vuruşlar yerinde ve fazlası yoksa onay gelir. Mikrofon yoksa "cevabım" ayarı konuşur.
async function tepki(r) {
  const dogru = r.durum === 'olculdu' ? r.dogru === r.istenen && !r.fazla : r.durum === 'mikrofonsuz' && ayar.cevap === 'dogru', kim = dogru ? ['A', 'P'].filter(k => Klip.var(k + '-onay')) : []; if (!kim.length) return dur(500);
  await Promise.all(kim.map(async (k) => {
    await dur(ONAY[k].gec); Klip.goster(k, k + '-onay'); const v = Klip.el[k].video;
    for (let i = 0; i < 130 && v && Klip.el[k]?.video === v && !v.ended && v.currentTime < ONAY[k].sn; i++) await dur(30);
  }));
}
// sn: onay klibinde yüzün yeniden durulduğu saniye; klip değişirse yeniden ölç. gec: ikisi aynı anda baş sallamasın diye bekleme (ms).
const ONAY = { A: { sn: 2.6, gec: 0 }, P: { sn: 2.8, gec: 350 } };
// Ses hiç duyulmazsa jüri en fazla iki kez yeniden sorar, sonra ilerler. Mikrofon yoksa bilinemez, tekrar ettirmez. Bu tekrarlar öğrencinin tekrar
// hakkından düşmez. Duyulmayan cevap doğru da yanlış da değildir, onay almaz. birKez(n, ipucu): bir kez sorar; n, kaçıncı yeniden soruş.
// itiraz(): duyulan cevaba bakar; { soz, ipucu } dönerse jüri o sözle yeniden sorar. İki tekrar hakkı ikisinin toplamıdır.
const SESSIZ_HAK = 2, YAKLAS = 'Sesin duyulmadı, mikrofona biraz yaklaş';
async function dinlet(birKez, itiraz) {
  let ipucu = '';
  for (let n = 0; ; n++) {
    const r = await birKez(n, ipucu), duydu = Mik.duydu() !== false, i = duydu ? await itiraz?.() : { soz: 'Y15-duyamadim', ipucu: YAKLAS }; if (!i) return { r, duydu, n };
    if (n === SESSIZ_HAK) { await soyle('Y14-olsun-devam'); return { r, duydu, n, bitti: true }; }
    if (!duydu) duyulmayan++; ipucu = i.ipucu; await soyle(i.soz);
  }
}
// Ritimde çok alakasız bir alkış gelirse ya da alkış yerine başka bir ses gelirse jüri ritmi yeniden çalar. Küçük hatalar tekrar ettirmez.
const ritimItirazi = (r) => r.durum === 'mikrofonsuz' || r.durum === 'hata' ? null : r.durum !== 'olculdu' ? { soz: 'Y15-duyamadim', ipucu: 'Alkışın anlaşılmadı, net alkışla' } : Olcum.alakasiz(r) ? { soz: 'Y07-pek-olmadi', ipucu: 'Önce sonuna kadar dinle, sonra alkışla' } : null;
// Cevabı ölçer ve bölümüne yazar. Ses ölçülür ölçülmez bırakılır.
function olcCevap(bolum, i, gorev, duydu) {
  const s = Mik.al(), yer = kayit[bolum] ||= [], benim = kayit, once = yer[i]; yer[i] = { durum: 'olculuyor' }; // yeniden sorulunca son ölçülen cevap kalır
  const is = (!s ? Promise.resolve({ durum: 'mikrofonsuz' }) : !duydu ? Promise.resolve({ durum: 'duyulmadi' }) : Olcer.olc(gorev, s.x, s.hz, odaDb)).then(r => { if (r.oda != null && r.durum === 'olculdu') odaDb = Math.min(odaDb ?? 0, r.oda); if (benim === kayit) yer[i] = r.durum !== 'olculdu' && once?.durum === 'olculdu' ? once : r; return r; }); olculen.push(is); return is;
}
async function soru(notalar, hiz, son, alt, ms, bolum, i, gorev) {
  let hak = ayar.tekrar === 'bir' ? 1 : 0, sonuc = null, itiraz = false;
  const { duydu, bitti, n: kez } = await dinlet(async (n, ipucu) => {
    for (;;) {
      await caldir(notalar, hiz, son); await dur(300);
      const r = await sira('Sıra sende', ipucu || alt, ms, [...(hak > 0 ? [['tekrar', 'Tekrar rica edebilir miyim?', 'ikinci']] : []), ['bitti', 'Bitirdim']]);
      if (r !== 'tekrar') return r; hak--; tekrarSayisi++; await soyle('P04-tekrar');
    }
  }, async () => { sonuc = await olcCevap(bolum, i, gorev, true); const it = gorev.tur === 'ritim' ? ritimItirazi(sonuc) : null; if (it) itiraz = true; return it; });
  if (!sonuc) return void await olcCevap(bolum, i, gorev, false); const y = kayit[bolum]?.[i]; if (y && itiraz) y.yeniden = kez; if (duydu && !bitti) await tepki(sonuc);
}
const nota = (...hedef) => ({ tur: hedef.length > 1 ? 'dizi' : 'nota', hedef }), ritim = (n, hiz) => ({ tur: 'ritim', hedef: n.map(([, v]) => (v - n[0][1]) * hiz * 1000) });

const taban = () => ayar.ses === 'ince' ? 60 : 48;
const BOLUM = [
  ['Kapı', kapi],
  ['Karşılama', async () => {
    hal('A-dinliyor', 'P-dinliyor'); await dur(700); await soyle('A01-karsilama'); await soyle('A01b-adiniz'); await dinlet(n => sira('Adını söyle', n ? YAKLAS : '', 5000, [['bitti', 'Söyledim']]));
    for (const s of ['A02-siralama', 'A03-eser-haberi', 'A04-rahatla']) await soyle(s); hal('A-dinliyor', 'P-dinliyor'); odak(); yaz('', 'Hazır olunca başla', 'Acele etme, bir nefes al.'); await bekle([['hazir', 'Hazırım']]);
  }],
  ['Tek ses', async () => { const s = [7, 4, 9]; for (let i = 0; i < 3; i++) { baslik('Tek ses', `${i + 1} / 3`); await soyle(['P01-tek-ses', 'P02-ikincisi', 'P03-sonuncusu'][i]); await soru([[taban() + s[i], 0, 1.9]], 1, 2, '“Na” ile aynı sesi söyle', 4500, 'Tek ses', i, nota(taban() + s[i])); } }],
  ['2, 3 ve 4 ses', async () => { hal('A-dinliyor', 'P-dinliyor'); on('P'); odak(); yaz('Provada kapalı', 'İki, üç ve dört ses senin piyano kayıtlarını bekliyor.', 'Kayıtlar gelince jüri burada soracak.'); await bekle([['gec', 'Devam et']]); }, true],
  ['Ezgi', async () => { await soyle('A05-ezgiye-gecis'); await soyle('P05-ezgi'); await soru([0, 4, 2, 5, 4].map((n, i) => [taban() + n, i, .95]), .7, 1.5, 'Aynı ezgiyi söyle', 6500, 'Ezgi', 0, nota(...[0, 4, 2, 5, 4].map(n => taban() + n))); }],
  ['Ritim', async () => {
    const r = (v) => v.map(x => [taban() + 9, x, .45]); baslik('Ritim', '1 / 2'); await soyle('P06-ritim'); const duz = r([0, 1, 2, 2.5, 3, 4]), aksak = r([0, 2, 5, 7, 10]).map(([m, v]) => [m, v, 1.3]); await soru(duz, .68, .9, 'Aynı ritmi alkışla', 5500, 'Ritim', 0, ritim(duz, .68));
    baslik('Ritim', '2 / 2 · 5/8'); await soyle('P07-aksak'); await soru(aksak, 60 / 220, .9, 'Aynı ritmi alkışla', 5500, 'Ritim', 1, ritim(aksak, 60 / 220));
  }],
  ['Eser', async () => {
    await soyle('A06-esere-gecis'); await dinlet(n => sira('Eserinin adını söyle', n ? YAKLAS : '', 6000, [['bitti', 'Söyledim']])); await soyle('A07-esere-basla');
    const { r, duydu } = await dinlet(n => sira('Eserini söyle', n ? YAKLAS : 'Yanlış yapsan da durma', ayar.kes === 'evet' ? 25000 : 0, [['bitti', 'Bitirdim']])); kesildi = r === 'sure'; olcCevap('Eser', 0, { tur: 'eser' }, duydu); if (!duydu) return; await soyle(kesildi ? 'A08-eser-yeterli' : 'A09-eser-bitti');
    // Kullanıcı kararı: eserin başı, eser biter bitmez istenir; araya ses alıştırması girmez. Eser duyulmadıysa istenmez.
    baslik('Eser', 'Daha pesten'); await soyle('P10-daha-pesten'); const p = await dinlet(n => sira('Eserinin başını daha pesten söyle', n ? YAKLAS : 'Rahat ettiğin yerden başla', 0, [['bitti', 'Bitirdim']])); olcCevap('Pesten', 0, { tur: 'eser' }, p.duydu);
  }],
  ['Ses genişliği', async () => {
    const d = [0, 2, 4, 5, 7, 5, 4, 2, 0]; await soyle('P08-ses-alistirmasi');
    for (let i = 0; i < 3; i++) { const gorev = nota(...d.map(x => taban() + x + i)); baslik('Ses genişliği', `${i + 1} / 3`); if (i === 1) await soyle('P09-yarim-ses'); const { duydu } = await dinlet(async (n) => { await caldir(d.map((x, j) => [taban() + x + i, j, j === 8 ? 2 : .97]), .36, 1.1); return sira('Sıra sende', n ? YAKLAS : 'Duyduğun gibi, “na” ile', 5000, [['bitti', 'Bitirdim']]); }); const r = await olcCevap('Ses genişliği', i, gorev, duydu); if (duydu) await tepki(r); }
  }],
  ['Kapanış', async () => { await soyle('A10-kapanis'); await dur(400); await sonucGoster(); }],
];

const X = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18"/></svg>';
function sahneKur() {
  Klip.sifirla(); odak(); tel.dataset.gor = ayar.gor; tel.className = `tel ${ayar.boy === 'kucuk' ? 'kucuk ' : ''}${ayar.adlar === 'kapali' ? 'adsiz' : ''}`;
  tel.innerHTML = `<div class="ustserit"><button aria-label="Sınavdan çık">${X}</button><div><b></b><small></small></div></div><div class="oda"></div><div class="panel"><div class="kim"></div><div class="soz" aria-live="polite"></div><div class="bant"><canvas></canvas></div><div class="dug"></div></div>`;
  $('.ustserit button').onclick = () => baslat(0);
}
// Kapının gerçek görüntüsü (JURI2.md, "Kapı açılışı"). Saniyeler: yaklas'ta görüntü içeri doğru büyür, gec'te jüri belirir. Dosya yoksa çizim kapı kalır.
const KAPI = { video: 'kapi/kapi-acilis.mp4', kare: 'kapi/kapi-kapali.jpg', yaklas: 2.2, gec: 3.4 };
async function kapiVideo() {
  const v = document.createElement('video'); v.className = 'kapi-video'; v.muted = v.playsInline = true; v.preload = 'auto'; v.poster = KAPI.kare; v.src = KAPI.video;
  const var_ = await new Promise(r => { v.onloadeddata = () => r(true); v.onerror = () => r(false); setTimeout(r, 4000, false); }); return var_ ? v : null;
}
// Kapı ekranı jürinin üstünde kalır, sönerken altından jüri görünür.
function kapidanGec() { const v = $('.kapi-video'); if (!v) return; tel.classList.remove('kapida'); v.classList.add('sondu'); setTimeout(() => v.remove(), AZ ? 0 : 750); }
// Mikrofon açılamadıysa bunu saklama: dalga hareket etmez, nedeni ve çözümü yazılır. Claude'un içindeki tarayıcı mikrofona hiç izin vermez.
const MIK_YOK = navigator.userAgent.includes('Claude/') ? ['Bu pencere mikrofonu açmıyor', 'Değerlendirilmek için sayfayı Chrome’da aç. Burada sınav süreyle ilerler, sesin ölçülmez.'] : ['Mikrofon kapalı', 'Değerlendirilmek için adres çubuğundan mikrofona izin ver, sonra sayfayı yenile. İzinsiz sınav süreyle ilerler, sesin ölçülmez.'];
Mik.degisince(d => { const u = $('#mikyok'); u.hidden = d !== 'yok'; if (d === 'yok') u.innerHTML = `<b>${MIK_YOK[0]}.</b> ${MIK_YOK[1]} <span>Adres: ${location.href}</span>`; });
async function kapi() {
  const benim = ctl, v = await kapiVideo(); if (benim.signal.aborted) throw DUR;
  if (v) { tel.append(v); tel.classList.add('kapida'); }
  const oda = $('.oda'); oda.innerHTML = v ? '' : `<div class="kapi-sahne">${Oda.kapi}</div>`; yaz('', 'Sıradaki aday sensin', Klip.yz() ? 'Sessiz bir yerde ayakta dur. Jüri üyeleri kurgusal, görüntüler yapay zekâ ile üretildi.' : 'Sessiz bir yerde ayakta dur. İçeride jüriden iki kişi var, ikisi de kurgusal.');
  await bekle([['gir', 'İçeri gir']]); await Ses.ac(); yaz('', '');
  const izin = Mik.ac(); if (await Promise.race([izin, dur(500)]) === undefined) { yaz('', 'Mikrofona izin ver', 'Cevabını dinleyip ölçmek için. Yalnız sıra sendeyken açılır; sesin bu bilgisayardan çıkmaz, kaydedilmez.'); await Promise.race([izin, bekle([['gec', 'Mikrofonsuz devam et', 'ikinci']])]); $('.dug').replaceChildren(); $('.dug').onclick = null; yaz('', ''); }
  if (Mik.durum() === 'yok') { yaz('', ...MIK_YOK); await bekle([['gec', 'Mikrofonsuz devam et', 'ikinci']]); yaz('', ''); }
  if (benim.signal.aborted) throw DUR; if (!v) { $('.kapi-sahne').classList.add('acildi'); return dur(AZ ? 100 : 950); }
  tel.classList.add('aciliyor'); if (AZ) return dur(100); let oynar = true; v.play().catch(() => { oynar = false; });
  for (let i = 0; i < 300 && oynar && !v.ended && v.currentTime < KAPI.gec; i++) { if (v.currentTime >= KAPI.yaklas) v.classList.add('yaklas'); await dur(20); }
}
// Ölçümü sayfayı dondurmadan ayrı bir işçide yapar; işçi açılamazsa burada.
const Olcer = (() => {
  let w = null, no = 0; const bek = new Map(); try { w = new Worker('olcum.js?v=3'); w.onmessage = ({ data }) => { bek.get(data.no)?.ok(data.y); bek.delete(data.no); }; w.onerror = () => { w = null; for (const b of bek.values()) b.ok(b.kendin()); bek.clear(); }; } catch { w = null; }
  const kendin = (g, x, hz, oda) => { try { return Olcum.olc(g, x, hz, oda); } catch { return { durum: 'hata' }; } };
  return { olc: (g, x, hz, oda = null) => !w ? Promise.resolve(kendin(g, x, hz, oda)) : new Promise(ok => { bek.set(++no, { ok, kendin: () => kendin(g, x, hz, oda) }); w.postMessage({ no, g, x, hz, oda }); }) };
})();
async function sonucGoster() {
  yaz('', 'Notların hazırlanıyor'); await Promise.all(olculen); if (ctl.signal.aborted) throw DUR; const { Pesten: p, ...k } = kayit, e = k.Eser?.[0], pes = !p ? null : p[0].durum === 'olculdu' && e?.durum === 'olculdu' ? { fark: Olcum.basFarki(e.bas, p[0].bas) } : null;
  Sonuc.kur(tel, { y: Yorum.hazirla(k, { tekrar: tekrarSayisi, duyulmayan, kesildi, pes }), ham: k, yapilan: new Set([...yapilan].map(i => BOLUM[i][0])), yeniden: () => baslat(0), ornek: Mik.durum() !== 'var' ? ornekGoster : null });
}
// Mikrofon olmadan da son ekran görülebilsin: yapay bir aday gerçek ölçümden geçer. Ekranın üstünde bunun örnek olduğu yazar.
async function ornekGoster(ad = 'karma') {
  ctl?.abort(); ctl = new AbortController(); const benim = ctl; Ses.kes(); await Klip.hazirla(); sahneKur(); yaz('', 'Örnek hazırlanıyor', 'Yapay bir ses sınavdan geçiriliyor.'); const { k, d } = await Adaylar.gecir(typeof ad === 'string' ? ad : 'karma', Olcer.olc); if (benim.signal.aborted) return;
  yaz('', ''); Sonuc.kur(tel, { y: Yorum.hazirla(k, d), ham: k, yapilan: new Set(Object.keys(k)), yeniden: () => baslat(0), ornekMi: true });
}

async function baslat(i) {
  ctl?.abort(); ctl = new AbortController(); const benim = ctl; Ses.kes(); window.speechSynthesis?.cancel(); await Klip.hazirla(); if (benim.signal.aborted) return;
  if (i <= 1) { tekrarSayisi = duyulmayan = 0; kesildi = null; kayit = {}; olculen = []; yapilan = new Set(); } if (i) { Mik.ac(); await Ses.ac(); } if (benim.signal.aborted) return; sahneKur();
  try {
    for (let j = i; j < BOLUM.length; j++) {
      simdi = j; for (const b of OLCULEN[j] || []) delete kayit[b]; [...$('#bolumler').children].forEach((l, n) => n === j ? l.firstChild.setAttribute('aria-current', 'step') : l.firstChild.removeAttribute('aria-current'));
      baslik(j ? BOLUM[j][0] : 'Kapının önü'); if (j && !Klip.el.A) { $('.oda').replaceChildren(); Klip.kur($('.oda')); if (Klip.yz()) $('.oda').insertAdjacentHTML('beforeend', '<div class="yz">Yapay zekâ</div>'); hal('A-dinliyor', 'P-dinliyor'); on('A'); kapidanGec(); }
      await BOLUM[j][1](); yapilan.add(j);
    }
  } catch (e) { if (e !== DUR) throw e; }
}

// Ses bandı: beklerken ince, sönük noktalar; ses gelince ortadan dışa yayılan dalga ve "Seni duyuyorum". Doğru ya da yanlış söylemez.
const GECMIS = 48; let gecmis = new Array(GECMIS).fill(0), adim = 0, parlak = 0, onceki = 0;
function ciz(ms) {
  const t = ms / 1000, dt = Math.min(.1, t - onceki); onceki = t; const { guc, duyuldu } = Mik.oku(t), hedef = duyuldu ? Math.max(.18, guc) : 0;
  duzey += (hedef - duzey) * Math.min(1, dt * (hedef > duzey ? 24 : 7)); parlak += ((duyuldu ? 1 : 0) - parlak) * Math.min(1, dt * 9);
  for (adim += dt * 60; adim >= 1; adim--) { gecmis.unshift(duzey); gecmis.length = GECMIS; }
  const k = $('.kim'); if (k && acikMik && Mik.durum() === 'var' && k.classList.contains('duyuldu') !== duyuldu) { k.classList.toggle('duyuldu', duyuldu); k.lastChild.textContent = duyuldu ? 'Seni duyuyorum' : 'Mikrofon açık'; }
  const c = $('.bant canvas'); if (c) {
    const W = c.clientWidth, H = c.clientHeight, o = Math.min(2, devicePixelRatio || 1); if (c.width !== Math.round(W * o)) c.width = Math.round(W * o); if (c.height !== Math.round(H * o)) c.height = Math.round(H * o);
    const g = c.getContext('2d'); g.setTransform(o, 0, 0, o, 0, 0); g.clearRect(0, 0, W, H);
    if (acikMik || duzey > .02) {
      const n = Math.round(W / 8), b = Math.min(1, H / 96), y0 = H / 2;
      if (parlak > .02) { const r = W * .46, i = g.createRadialGradient(0, 0, 0, 0, 0, r); i.addColorStop(0, `rgb(242 127 210/${.34 * parlak * (.45 + duzey)})`); i.addColorStop(1, 'rgb(242 127 210/0)'); g.save(); g.translate(W / 2, y0); g.scale(1, H / 2 / r); g.fillStyle = i; g.beginPath(); g.arc(0, 0, r, 0, 7); g.fill(); g.restore(); }
      for (let i = 0; i < n; i++) {
        const u = (i + .5) / n, uz = Math.abs(u - .5) * 2, z = Math.cos(uz * Math.PI / 2), h = (AZ ? duzey : gecmis[Math.min(GECMIS - 1, Math.round(uz * 34))]) * z, f = AZ ? 0 : t * 5;
        for (let s = -2; s <= 2; s++) {
          const y = y0 + b * (s * (2.5 + 13 * h) + Math.sin(uz * 9 - f + s * .55) * 13 * h), m = 1 - Math.abs(s) * .16;
          g.globalAlpha = Math.min(1, (s ? .1 : .42) * z + h * 1.5 * m); g.fillStyle = s % 2 ? '#F9B9E8' : '#FFF3FB'; g.beginPath(); g.arc(u * W, y, 1.25 + 2.1 * h * m, 0, 7); g.fill();
        }
      } g.globalAlpha = 1;
    }
  } requestAnimationFrame(ciz);
}

function olcek() { const w = ayar.boy === 'kucuk' ? 320 : 390, h = ayar.boy === 'kucuk' ? 640 : 844, s = Math.min(1, Math.max(.62, (innerHeight - 40) / h), (document.documentElement.clientWidth - 28) / w); tel.style.transform = `scale(${s})`; $('#cerceve').style.cssText = `width:${w * s}px;height:${h * s}px`; }
$('#bolumler').innerHTML = BOLUM.map(([ad], i) => `<li><button data-i="${i}">${ad}</button></li>`).join('');
$('#bolumler').onclick = (e) => { const b = e.target.closest('button'); if (b) baslat(+b.dataset.i); };
$('#ayar').innerHTML = Object.entries(AYAR).map(([k, [ad, s]]) => `<div><span id="l-${k}">${ad}</span><div class="sec" role="group" aria-labelledby="l-${k}">${Object.entries(s).map(([v, y]) => `<button data-k="${k}" data-v="${v}" aria-pressed="${ayar[k] === v}">${y}</button>`).join('')}</div></div>`).join('');
$('#ayar').onclick = (e) => {
  const b = e.target.closest('button'); if (!b) return; ayar[b.dataset.k] = b.dataset.v; for (const x of b.parentElement.children) x.setAttribute('aria-pressed', x === b);
  tel.dataset.gor = ayar.gor; tel.classList.toggle('kucuk', ayar.boy === 'kucuk'); tel.classList.toggle('adsiz', ayar.adlar === 'kapali'); olcek();
};
// Yalnız cihazdaki Türkçe ses; ağ üstünden okuyan sesler kullanılmaz.
function sesBul() { geciciSes = window.speechSynthesis?.getVoices().find(v => v.lang.startsWith('tr') && v.localService) || null; const b = $('[data-v=gecici]'); b.disabled = !geciciSes; b.title = geciciSes ? '' : 'Bu bilgisayarda Türkçe ses yok'; b.style.opacity = geciciSes ? 1 : .45; }
sesBul(); window.speechSynthesis?.addEventListener('voiceschanged', sesBul);
addEventListener('resize', olcek); olcek(); requestAnimationFrame(ciz); baslat(0).then(() => 0);
$('#juriSec').innerHTML = 'Jüri: ' + [[3, 'Gökçe Deniz ve Pehlevan'], [2, 'Gökçe Deniz ve Kaya'], [1, 'Perihan ve Pehlevan (ilk ikili)']].map(([n, ad]) => n === JURI ? `<b>${ad}</b>` : `<a href="index.html${n === 3 ? '' : '?juri=' + n}">${ad}</a>`).join(' · ');
$('#ornek').onclick = () => ornekGoster();
Klip.hazirla().then(() => { $('#klipSay').textContent = Klip.sayi() ? `Klasörde ${Klip.sayi()} dosya bulundu.` : 'Klasörde henüz klip yok; hepsi yer tutucu.'; });
