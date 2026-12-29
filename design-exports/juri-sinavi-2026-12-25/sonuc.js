// Son ekran: yorum.js'in notlarını kart kart gösterir. Çizimler ölçümün kendisidir: kesik bant ±50 sent, nokta söylediğin yer.
const Sonuc = (() => {
  const kac = (s) => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]), ond = (v, n = 1) => v.toFixed(n).replace('.', ',');
  const X = (x, y, r = 5) => `<path d="M${x - r} ${y - r}l${2 * r} ${2 * r}M${x + r} ${y - r}l${-2 * r} ${2 * r}" class="yn"/>`;
  // Her sütun istenen bir nota. Bandın içi doğru; dışında ✕; başka oktav ok; duyulmayan çizgi.
  function sapma(r, { sayi = true } = {}) {
    const n = r.hedef.length, W = 310, w = W / n, H = 46, o = H / 2 + 2, B = 13, ic = [], soz = []; for (const a of r.adimlar) {
      if (a.i == null) continue; const x = w * (a.i + .5), ad = Yorum.ad(r.hedef[a.i]); ic.push(`<text x="${x}" y="${H + 20}" class="na">${ad}</text>`);
      if (a.t === 'eksik') { ic.push(`<path d="M${x - 7} ${o}h14" class="ek"/>`); soz.push(`${ad} duyulmadı`); } else if (a.t === 'oktav') { const y = a.sent < 0 ? H - 7 : 9, d = a.sent < 0 ? 1 : -1; ic.push(`<path d="M${x} ${y + 5 * d}l-6 ${-9 * d}h12z" class="ok"/>`); soz.push(`${ad} başka oktavda`); }
      else { const y = o - Math.max(-1.5, Math.min(1.5, a.sent / 50)) * B, m = Math.round(a.sent), s = m ? `${m < 0 ? '−' : '+'}${Math.abs(m)}` : '0'; ic.push(a.t === 'dogru' ? `<circle cx="${x}" cy="${y}" r="5.5" class="dg"/>` : X(x, y)); if (sayi) ic.push(`<text x="${x}" y="${H + 35}" class="se">${Math.abs(a.sent) < 1000 ? s : ''}</text>`); soz.push(`${ad} ${a.t === 'dogru' ? 'doğru' : 'yanlış'}, ${s} sent`); }
    }
    return `<svg viewBox="0 0 ${W} ${H + (sayi ? 40 : 25)}" role="img" aria-label="${kac(soz.join('; '))}"><rect x="0" y="${o - B}" width="${W}" height="${2 * B}" rx="8" class="bn"/><path d="M0 ${o}H${W}" class="or"/>${ic.join('')}</svg>`;
  }
  // Üstte piyanonun vuruşları, altta alkışların (hız farkı çıkarılmış).
  function vurus(r, ad) {
    const W = 310, son = r.hedef[r.hedef.length - 1], hep = [...r.soylenen, son, 0], a = Math.min(...hep), b = Math.max(...hep), x = (t) => 10 + (W - 20) * (t - a) / (b - a || 1), yok = new Set(r.adimlar.filter(q => q.t === 'eksik').map(q => q.i)), fazla = new Set(r.adimlar.filter(q => q.t === 'fazla').map(q => q.j));
    return `<figure><figcaption>${kac(ad)}</figcaption><svg viewBox="0 0 ${W} 40" role="img" aria-label="${kac(`${r.dogru}/${r.istenen} vuruş yerinde, ${r.fazla} fazla`)}"><path d="M0 20H${W}" class="or"/>${r.hedef.map((t, i) => `<path d="M${x(t)} 3v15" class="${yok.has(i) ? 'ek' : 'vr'}"/>`).join('')}${r.soylenen.map((t, j) => fazla.has(j) ? X(x(t), 30, 4) : `<circle cx="${x(t)}" cy="30" r="5" class="dg"/>`).join('')}</svg></figure>`;
  }
  function cizim(c) {
    if (c.olculmedi) return ''; if (c.ad === 'Tek ses') return sapma({ hedef: c.veri.map(r => r.hedef[0]), adimlar: c.veri.map((r, i) => ({ ...r.adimlar[0], i })) }); if (c.ad === 'Ezgi') return sapma(c.veri[0]); if (c.ad === 'Ritim') return c.veri.map((r, i) => vurus(r, c.adlar[i])).join('') + '<p class="acik">Üstte piyano, altta alkışın.</p>';
    if (c.ad === 'Ses genişliği') return `<details><summary>Notaların tek tek yeri</summary>${c.veri.map(r => sapma(r, { sayi: false })).join('')}</details>`;
    const r = c.veri[0], s = [['Söylediğin süre', `${Math.round(r.sure)} sn`], ['Duraksız en uzun', `${ond(r.uzunCumle)} sn`], ['Durak', String(r.esler.length)], r.dalga != null && ['Uzun seste dalgalanma', `${Math.round(r.dalga)} sent`], r.vibrato && ['Vibrato', `${ond(r.vibrato.hz)}/sn, ±${Math.round(r.vibrato.sent)} sent`], ['Hafif–güçlü farkı', `${Math.round(r.nuans)} dB`]].filter(Boolean);
    return `<details><summary>Ölçümün ayrıntısı</summary><dl>${s.map(([a, b]) => `<div><dt>${a}</dt><dd>${b}</dd></div>`).join('')}</dl></details>`;
  }
  const BOLUM = ['Tek ses', '2, 3 ve 4 ses', 'Ezgi', 'Ritim', 'Eser', 'Ses genişliği'], SAHIP = { Eser: 'A' };
  function kart(b, c, yapildi) {
    if (!c) return `<li class="bosluk"><div><b>${b}</b><small>${b === '2, 3 ve 4 ses' ? 'Piyano kayıtları bekleniyor, değerlendirilmedi' : yapildi ? 'Ölçülmedi' : 'Bu provada atlandı'}</small></div></li>`;
    return `<li><header><h4>${b}</h4>${c.yuzde == null ? '' : `<strong>%${Yorum.yuzde(c.yuzde)}</strong>`}<small>${c.olculmedi ? 'Ölçülemedi' : c.ozet}</small></header>${b === 'Ritim' ? c.soz.map(s => `<p>${kac(s)}</p>`).join('') : `<p>${kac(c.soz.join(' '))}</p>`}${cizim(c)}${c.uyari ? `<p class="acik">${kac(c.uyari)}</p>` : ''}${c.calis ? `<p class="calis"><b>Çalış</b> ${kac(c.calis)}</p>` : ''}<footer><small>${KISI[SAHIP[b] || 'P'].ad}</small><button aria-pressed="false" data-ad="${b}">Zorlandım</button></footer></li>`;
  }
  function kur(kok, { y, yapilan, yeniden, ornek = null, ornekMi = false }) {
    kok.classList.remove('sira'); kok.querySelector('.ozet')?.remove(); const o = document.createElement('div'), zor = new Set(), var_ = y.olculen > 0; o.className = 'ozet'; o.tabIndex = -1;
    const K = Object.fromEntries(y.kartlar.map(c => [c.ad, c])), giris = var_ ? y.gorus.join(' ') : ornek ? 'Mikrofon kapalı olduğu için sesin ölçülmedi. Değerlendirilmek için sayfayı mikrofonu açabilen bir tarayıcıda aç.' : 'Ölçülebilen bir cevap olmadı.';
    o.innerHTML = `${ornekMi ? '<p class="ornek-et"><b>Örnek.</b> Yapay bir ses sınavdan geçirildi; bu senin sonucun değil.</p>' : ''}<div class="genel">${y.genel == null ? '<h3>Sınavın bitti</h3>' : `<span>Deneme ölçümü</span><h3>%${Yorum.yuzde(y.genel)}</h3>`}</div><p class="gorus">${kac(giris)}</p>${ornek ? '<button class="ikinci-ana" data-is="ornek">Örnek değerlendirmeyi göster</button>' : ''}
      <ul>${BOLUM.map(b => kart(b, K[b], yapilan.has(b))).join('')}${y.tavir ? `<li><header><h4>Sınav içindeki halin</h4></header><p>${kac(y.tavir.join(' '))}</p></li>` : ''}</ul><p class="oneri" aria-live="polite"></p>
      ${var_ ? '<p class="dip">Notlar otomatik ölçümden yazıldı; gerçek seslerle ve bir eğitimciyle henüz denetlenmedi. Nota, ±50 sent içinde ve kendi oktavında olunca doğru sayılır (sent, yarım sesin yüzde biri). Tını, diksiyon, yorum ve duruş ölçülmez; onları öğretmenin değerlendirir.</p>' : ''}<button class="ana" data-is="yeniden">Yeniden gir</button>`;
    o.onclick = (e) => { const b = e.target.closest('button'); if (!b) return; if (b.dataset.is === 'yeniden') return yeniden(); if (b.dataset.is === 'ornek') return ornek(); const v = b.getAttribute('aria-pressed') !== 'true'; b.setAttribute('aria-pressed', v); v ? zor.add(b.dataset.ad) : zor.delete(b.dataset.ad); o.querySelector('.oneri').textContent = zor.size ? `Zorlandığını işaretledin: ${[...zor].join(', ')}.` : ''; };
    kok.append(o); o.focus({ preventScroll: true });
  }
  return { kur };
})();
