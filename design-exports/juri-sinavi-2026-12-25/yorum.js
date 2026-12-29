// Ölçümden jüri notu. Her cümlenin arkasında olcum.js'ten gelen bir sayı vardır; ölçülmeyen şey için cümle kurulmaz.
// Doğru sayma sınırı uygulamanınki (±50 sent, ±120 ms). Aşağıdaki SINIR değerleri yalnız hangi sözün söyleneceğini seçer,
// yüzdeyi değiştirmez; taslaktır, eğitimci onayı bekler. Kişilik, yetenek, tını, diksiyon ve yorum hakkında hüküm verilmez.
const Yorum = (() => {
  const SINIR = { akort: 12, giris: 60, girisSn: .1, kayma: 20, duz: 10, dalga: 22, guc: 8, hiz: .15, ezgiHiz: .25, vurus: 60, uzunEs: 2.5, akortEser: 30, nuansAz: 7, nuansCok: 14, tepe: 15, gecGiris: 2.5 };
  const AD = ['Do', 'Do♯', 'Re', 'Re♯', 'Mi', 'Fa', 'Fa♯', 'Sol', 'Sol♯', 'La', 'La♯', 'Si'], SAYI = ['Sıfır', 'Bir', 'İki', 'Üç', 'Dört', 'Beş', 'Altı', 'Yedi', 'Sekiz', 'Dokuz'], SIRA = ['Birinci', 'İkinci', 'Üçüncü'];
  const ad = (k) => AD[((Math.round(k) % 12) + 12) % 12], adOkt = (k) => ad(k) + (Math.floor(Math.round(k) / 12) - 1), ond = (v, n = 1) => v.toFixed(n).replace('.', ','), ort = (v) => v.reduce((a, b) => a + b, 0) / v.length, orta = (v) => { const s = [...v].sort((a, b) => a - b); return s[(s.length - 1) >> 1]; };
  const yon = (c) => c < 0 ? 'pes' : 'tiz', kac = (n) => SAYI[n] || String(n), kck = (n) => kac(n).toLocaleLowerCase('tr'), yuzde = (r) => Math.round(r * 100), sent = (c) => Math.round(Math.abs(c));
  const DURUM = {
    mikrofonsuz: 'Mikrofon kapalıydı, bu bölüm değerlendirilmedi.', duyulmadi: 'Sesin duyulmadı, bu bölüm değerlendirilmedi.', gurultu: 'Oda çok gürültülüydü; sesin güvenle ölçülemedi.', bozuk: 'Ses mikrofonda bozuldu, ölçülemedi. Biraz uzaktan söyle.',
    belirsiz: 'Ses geldi ama perdesi seçilemedi.', kisa: 'Eserden beş saniyeden az duyuldu; değerlendirmeye yetmedi.', uzun: 'Cevap ölçülemeyecek kadar uzundu.', hata: 'Ölçüm tamamlanamadı.',
  };
  const oran = (v) => { const d = v.reduce((a, r) => a + r.dogru, 0), i = v.reduce((a, r) => a + r.istenen + r.fazla, 0); return i ? d / i : null; };
  // Ölçülebilen soruların sayısı eksikse bunu baştan söyle: yüzde yalnız ölçülenlerden gelir.
  const eksikSoru = (v, o) => o.length < v.length ? [`${v.length} sorudan ${o.length} tanesi ölçülebildi.`] : [];
  const tumu = (d, n, ne) => d === n ? `${kac(n)} ${ne} ${d === 1 ? 'yerindeydi' : 'hepsi yerindeydi'}.` : d === 0 ? `${kac(n)} ${ne} hiçbiri yerine oturmadı.` : `${kac(n)} ${ne} ${kck(d)} tanesi yerindeydi.`;

  // Doğru seslerin ortaya yakınlığı: hep aynı yana mı kayıyor, yoksa temiz mi?
  function akort(s) { if (s.length < 2) return null; const o = ort(s), m = ort(s.map(Math.abs)); if (Math.abs(o) >= SINIR.akort && s.filter(q => Math.sign(q) === Math.sign(o)).length >= s.length * .75) return { iyi: false, soz: `Doğru seslerin de hafifçe ${yon(o)}: ortalama ${sent(o)} sent.`, yon: o }; return m <= SINIR.akort ? { iyi: true, soz: `Akordun temiz; doğru seslerde ortalama sapma ${Math.round(m)} sent.` } : null; }
  // Seslerin girişi ve tutuluşu.
  function teknik(t) {
    const y = [], g = t.filter(q => q.giris.sn >= SINIR.girisSn && q.giris.sent <= -SINIR.giris).length, u = t.filter(q => q.dalga != null); if (g && g >= t.length / 2) y.push({ ne: 'giris', soz: 'Sese alttan girip sonra yerine oturuyorsun.' });
    if (!u.length) return y; const k = orta(u.map(q => q.kayma)), d = orta(u.map(q => q.dalga)), v = u.filter(q => q.vibrato), p = orta(u.map(q => q.guc));
    if (Math.abs(k) >= SINIR.kayma) y.push({ ne: k < 0 ? 'pesleme' : 'tizleme', soz: `Uzun tutunca ses ${k < 0 ? 'pesleşiyor' : 'tizleşiyor'}: yaklaşık ${sent(k)} sent.` }); if (d >= SINIR.dalga) y.push({ ne: 'dalga', soz: `Tutarken perde dalgalanıyor (${Math.round(d)} sent).` });
    if (p <= -SINIR.guc) y.push({ ne: 'guc', soz: 'Sesin sonuna doğru gücün belirgin düşüyor.' });
    if (v.length && v.length >= u.length / 2) y.push({ ne: 'vibrato', iyi: true, soz: `Vibraton düzenli: saniyede ${ond(orta(v.map(q => q.vibrato.hz)))} salınım, ±${Math.round(orta(v.map(q => q.vibrato.sent)))} sent.` }); else if (d <= SINIR.duz && Math.abs(k) < SINIR.kayma) y.push({ ne: 'duz', iyi: true, soz: 'Uzun sesi düzgün tutuyorsun.' }); return y;
  }
  const CALIS = {
    aralik: (a, b) => `${ad(a)}–${ad(b)} geçişini tek başına, yavaşça söyle; iki notayı önce içinden duy.`, uzak: 'Piyanoda tek bir ses çal, önce mırıldanarak bul, sonra “na” ile söyle.', oktav: 'Aynı notayı piyanoda iki oktavda çal ve hangisinin senin söylediğin yer olduğunu ayırt et. Provada “Piyanonun yeri” ayarını da sesine göre seç.',
    pes: 'Uzun bir sesi tutarken nefesini sonuna kadar canlı tut; notanın hafifçe üstünü düşün.', tiz: 'Aynı sesleri daha hafif söyle; iten ses tizleşir.', giris: 'Sesi söylemeden önce içinden duy, sonra doğrudan üstüne gir.', pesleme: 'Sesi dört vuruş tut ve son vuruşta gevşeme; nefesin sese sonuna kadar eşlik etsin.', tizleme: 'Uzun sesi yarı güçte tut; ses uzadıkça itme.',
    dalga: 'Rahat bir seste düz ve kısık bir “na”yı altı vuruş tut; önce düzgünlük, sonra güç.', guc: 'Uzun sesi hafif başlat, sonuna doğru azaltmadan tut.', ton: 'Başlamadan ilk sesi içinden duy. Piyanodan yalnız ilk notayı al, gerisini oradan söyle.', aksak: '“Bir-ki, bir-ki-üç” diye sayarken alkışla; üçlü grubu acele etmeden doldur.', vurus: 'Ayağınla düzenli vuruş tut, alkışı onun üstüne koy.', kisa: 'Kısa vuruşları “ti-ti”, uzunları “taa” diye söyleyerek alkışla.',
  };
  const kur = (b, o) => ({ ad: b, yuzde: null, ozet: '', soz: [], calis: null, ...o });
  const bos = (b, v) => { const d = v.map(r => r.durum), n = ['mikrofonsuz', 'gurultu', 'bozuk', 'belirsiz', 'kisa', 'uzun', 'hata'].find(q => d.includes(q)) || 'duyulmadi'; return kur(b, { olculmedi: true, soz: [DURUM[n]] }); };

  function yanlisNota(a, hedef, soy, yer) {
    if (a.t === 'eksik') return `${yer} (${ad(hedef[a.i])}) ayrı bir ses olarak duyulmadı: ya atladın ya da yanındaki seste kaldın.`; if (a.t === 'oktav') return `${yer} (${ad(hedef[a.i])}) ${a.sent < 0 ? 'aşağıdaki' : 'yukarıdaki'} oktavdan geldi; adı doğru, yeri değil.`;
    return Math.abs(a.sent) <= 100 ? `${yer} (${ad(hedef[a.i])}) ${sent(a.sent)} sent ${yon(a.sent)} kaldı.` : `${yer} ${ad(hedef[a.i])} olacaktı, ${ad(soy[a.j])} söyledin.`;
  }
  const enCok = (v, n) => v.filter(Boolean).slice(0, n);

  function tekSes(b, v) {
    const o = v.filter(r => r.durum === 'olculdu'); if (!o.length) return bos(b, v); const d = o.filter(r => r.dogru), y = v.map((r, i) => [r, i]).filter(([r]) => r.durum === 'olculdu' && !r.dogru), okt = y.filter(([r]) => r.oktav), ak = akort(d.map(r => r.adimlar[0].sent)), tk = teknik(o.map(r => r.tutus).filter(Boolean)), hepOkt = okt.length === o.length && o.length > 1;
    const kotu = tk.find(q => !q.iyi), iyi = tk.find(q => q.iyi), uzak = y.find(([r]) => r.yanlis && Math.abs(r.adimlar[0].sent) > 100), yakin = y.find(([r]) => r.yanlis);
    return kur(b, { yuzde: oran(o), ozet: `${d.length}/${o.length} ses`, veri: o, soz: [...eksikSoru(v, o), ...(hepOkt ? [`Sesleri${okt.every(([r]) => r.adimlar[0].sent < 0) ? ' aşağıdaki' : okt.every(([r]) => r.adimlar[0].sent > 0) ? ' yukarıdaki' : ' başka bir'} oktavdan söyledin. Notaların adını bulmuşsun, ama yeri piyanonunki değil.`] : [o.length === 1 ? (d.length ? 'Ölçülen ses yerindeydi.' : 'Ölçülen ses yerine oturmadı.') : tumu(d.length, o.length, 'sesin'), ...y.slice(0, 2).map(([r, i]) => yanlisNota(r.adimlar[0], r.hedef, r.soylenen, `${SIRA[i] || i + 1 + '.'} ses`))]), ...enCok([ak?.soz, kotu?.soz, iyi?.soz], 2)],
      calis: uzak ? CALIS.uzak : okt.length ? CALIS.oktav : yakin ? CALIS[yon(yakin[0].adimlar[0].sent)] : ak && !ak.iyi ? CALIS[yon(ak.yon)] : kotu ? CALIS[kotu.ne] : 'Bir adım ötesi: aynı işi geniş atlamalı seslerle dene.' });
  }
  const yarim = (n) => n < 2 ? 'yarım ses' : n + ' yarım ses';
  const tonSozu = (s, ne) => { const n = Math.round(Math.abs(s)); return Math.abs(Math.abs(s) - 12) < .5 ? `${ne} biçimi doğru, ama bir oktav ${s < 0 ? 'aşağıdan' : 'yukarıdan'} söyledin.` : `${ne} biçimini tuttun, ama bütününü yaklaşık ${yarim(n)} ${s < 0 ? 'pesten' : 'tizden'} söyledin.`; };
  function ezgi(b, v, istenenHiz = .7) {
    const o = v.filter(r => r.durum === 'olculdu'); if (!o.length) return bos(b, v); const r = o[0], y = r.adimlar.filter(a => a.t !== 'dogru' && a.t !== 'fazla'), ds = r.adimlar.filter(a => a.t === 'dogru').map(a => a.sent), ak = akort(ds), tam = r.dogru === r.istenen, h = r.arayla && r.dogru + r.oktav >= 3 ? r.arayla / istenenHiz : null, ilk = y[0];
    return kur(b, { yuzde: oran(o), ozet: `${r.dogru}/${r.istenen} nota${r.fazla ? `, ${r.fazla} fazla` : ''}`, veri: o, soz: enCok([r.ton ? tonSozu(r.ton.ses, 'Ezginin') : tumu(r.dogru, r.istenen, 'notanın'), ...(r.ton ? [] : y.slice(0, 2).map(a => yanlisNota(a, r.hedef, r.soylenen, `${a.i + 1}. nota`))), r.fazla && !r.ton ? `Araya fazladan ${r.fazla === 1 ? 'bir' : r.fazla} nota girdi.` : null, !tam && !r.ton && r.yonSay >= 3 && r.yon === r.yonSay ? 'İniş ve çıkış yönünü hep doğru izledin.' : null, r.dogru >= 3 ? ak?.soz : null, h && Math.abs(h - 1) > SINIR.ezgiHiz ? `Piyanodan daha ${h > 1 ? 'yavaş' : 'hızlı'} söyledin; bu yüzdeyi etkilemez.` : null], 5),
      calis: r.ton ? (Math.abs(Math.abs(r.ton.ses) - 12) < .5 ? CALIS.oktav : CALIS.ton) : ilk ? (ilk.i ? CALIS.aralik(r.hedef[ilk.i - 1], r.hedef[ilk.i]) : CALIS.ton) : r.fazla ? 'Ezgiyi önce içinden bir kez söyle, notaları say, sonra seslendir.' : ak && !ak.iyi ? CALIS[yon(ak.yon)] : 'Bir adım ötesi: aynı ezgiyi başka bir sesten başlat.' });
  }
  function ritim(b, v, adlar = ['Düz ritim', 'Aksak ritim']) {
    const o = v.filter(r => r.durum === 'olculdu'); if (!o.length) return bos(b, v); const soz = [...eksikSoru(v, o)]; let calis = null;
    v.forEach((r, i) => {
      if (r.durum !== 'olculdu') return; const kayan = r.adimlar.filter(a => a.t === 'dogru' && Math.abs(a.ms) >= SINIR.vurus).sort((p, q) => Math.abs(q.ms) - Math.abs(p.ms))[0], eksik = r.adimlar.filter(a => a.t === 'eksik'), x = [], aksak = i === 1, tam = r.dogru === r.istenen && !r.fazla;
      x.push(`${adlar[i]}: ${tam ? `${kck(r.istenen)} vuruşun hepsi yerinde` : `${kck(r.istenen)} vuruştan ${r.dogru ? kck(r.dogru) + ' tanesi' : 'hiçbiri'} yerinde`}${r.fazla ? `, ${r.fazla} fazla vuruş var` : ''}.`);
      const b = r.boy, dz = b && b.oldu < b.olmali * .87, uz = b && b.oldu > b.olmali * 1.15;
      if (dz) { x.push(aksak ? `Uzun ve kısa vuruşları birbirine yaklaştırdın (oran ${ond(b.oldu)}, olması gereken ${ond(b.olmali)}); aksaklık kayboluyor.` : `Kısa vuruşları yeterince kısa almadın (oran ${ond(b.oldu)}, olması gereken ${ond(b.olmali)}).`); calis = aksak ? CALIS.aksak : calis || CALIS.kisa; } else if (uz) { x.push(`Uzun vuruşları fazla uzattın (oran ${ond(b.oldu)}, olması gereken ${ond(b.olmali)}).`); calis ||= aksak ? CALIS.aksak : CALIS.kisa; }
      else if (eksik.length) { x.push(`${eksik.slice(0, 2).map(a => a.i + 1 + '.').join(' ve ')} vuruş ${eksik.length > 2 ? 'başta olmak üzere bazıları ' : ''}yerinde duyulmadı.`); calis ||= CALIS.vurus; } else if (kayan) { x.push(`${kayan.i + 1}. vuruş yaklaşık ${Math.round(Math.abs(kayan.ms) / 10) * 10} ms ${kayan.ms < 0 ? 'erken' : 'geç'}.`); calis ||= CALIS.vurus; } else if (tam && b && aksak) x.push('İkili ve üçlü grupları net ayırdın.');
      if (r.oran && Math.abs(r.oran - 1) > SINIR.hiz) x.push(r.oran >= 1.5 ? `Piyanodan yaklaşık ${ond(r.oran)} kat yavaş alkışladın; bu yüzdeyi etkilemez.` : `Hızın piyanodan yaklaşık %${Math.round(Math.abs(r.oran - 1) * 100)} ${r.oran > 1 ? 'yavaş' : 'hızlı'}; bu yüzdeyi etkilemez.`); if (r.fazla) calis ||= CALIS.vurus; if (r.yeniden) x.push(`Jüri bu ritmi ${r.yeniden} kez yeniden çaldı; son alkışın değerlendirildi.`); soz.push(x.join(' '));
    });
    return kur(b, { yuzde: oran(o), ozet: `${o.reduce((a, r) => a + r.dogru, 0)}/${o.reduce((a, r) => a + r.istenen, 0)} vuruş${o.some(r => r.fazla) ? `, ${o.reduce((a, r) => a + r.fazla, 0)} fazla` : ''}`, veri: o, adlar: v.map((r, i) => r.durum === 'olculdu' ? adlar[i] : null).filter(Boolean), soz, calis: calis || 'Bir adım ötesi: ayağınla vuruş tutarken aynı ritmi alkışla.' });
  }
  // Eserin başı ikinci kez, daha pesten istendi: ne kadar pesten alındığı.
  const pesSozu = (pes) => pes.fark == null ? 'Eserinin ikinci başlangıcı ilkiyle karşılaştırılamadı.' : pes.fark <= -.7 ? `Eserinin başını yaklaşık ${yarim(Math.round(-pes.fark))} pesten aldın; isteneni yaptın.` : pes.fark >= .7 ? `Eserinin başını daha pesten istedik, yaklaşık ${yarim(Math.round(pes.fark))} tizden söyledin.` : 'Eserinin başını daha pesten istedik, aynı yerden söyledin.';
  function eser(b, v, { kesildi = false, pes = null } = {}) {
    const r = v[v.length - 1]; if (r.durum !== 'olculdu') return bos(b, v); const kotu = [], iyi = [];
    if (r.uzunEs >= SINIR.uzunEs) kotu.push(['es', `Bir yerde ${ond(r.uzunEs)} saniye sustun. Eserde orada es yoksa akışı kesme.`, 'Eseri baştan sona, yanlış yapsan da durmadan bir kez söyle.']); if (r.akort != null && Math.abs(r.akort) >= SINIR.akortEser) kotu.push(['akort', `Eserin başıyla sonu arasında akordun yaklaşık ${sent(r.akort)} sent ${r.akort < 0 ? 'pesleşti' : 'tizleşti'}.`, 'Eserin sonunda ilk sesi piyanodan yeniden al ve ne kadar kaydığını dinle.']);
    if (r.kayma != null && Math.abs(r.kayma) >= SINIR.kayma) kotu.push(['kayma', `Uzun seslerin sonu ${r.kayma < 0 ? 'pesleşiyor' : 'tizleşiyor'}: yaklaşık ${sent(r.kayma)} sent.`, r.kayma < 0 ? CALIS.pesleme : CALIS.tizleme]); if (r.dalga != null && r.dalga >= SINIR.dalga) kotu.push(['dalga', `Uzun seslerde perde dalgalanıyor (${Math.round(r.dalga)} sent).`, CALIS.dalga]);
    if (r.nuans < SINIR.nuansAz) kotu.push(['nuans', `Gürlüğün neredeyse hep aynı (fark ${Math.round(r.nuans)} dB).`, 'Bir cümleyi hafif, sonrakini dolgun söyleyerek eseri konuştur.']);
    if (r.akort != null && Math.abs(r.akort) < 20) iyi.push('Baştan sona akordunu korudun.'); if (r.vibrato) iyi.push(`Uzun seslerde vibraton düzenli: saniyede ${ond(r.vibrato.hz)} salınım, ±${Math.round(r.vibrato.sent)} sent.`); else if (r.dalga != null && r.dalga <= SINIR.duz) iyi.push('Uzun sesleri düzgün tutuyorsun.'); if (r.nuans >= SINIR.nuansCok) iyi.push(`Hafif ile güçlü arasında belirgin fark var (${Math.round(r.nuans)} dB).`);
    return kur(b, { ozet: `${Math.round(r.sure)} saniye`, veri: [r], soz: [`Duraksız en uzun söyleyişin ${ond(r.uzunCumle)} saniye${r.esler.length ? `; ${r.esler.length} durak var, en uzunu ${ond(r.uzunEs)} saniye` : ', arada durak yok'}.`, ...(r.kalin != null ? [`Söylediğin aralık yaklaşık ${adOkt(r.kalin)}–${adOkt(r.ince)}.`] : []), ...enCok(iyi, 2), ...kotu.slice(0, 2).map(k => k[1]), ...(pes ? [pesSozu(pes)] : [])], calis: kotu[0]?.[2] || 'Bir adım ötesi: eseri aynı gün iki farklı tondan söyle.', uyari: 'Eserinin notaları bilinmediği için yanlış nota ya da oktav söylenmez, yüzde verilmez.', kesildi });
  }
  function genislik(b, v) {
    const o = v.filter(r => r.durum === 'olculdu'); if (!o.length) return bos(b, v); const d = o.reduce((a, r) => a + r.dogru, 0), n = o.reduce((a, r) => a + r.istenen, 0), t0 = o.filter(r => !r.ton), dogru = t0.flatMap(r => r.adimlar.filter(a => a.t === 'dogru').map(a => ({ k: r.hedef[a.i], sent: a.sent, tepe: r.hedef[a.i] - r.hedef[0] >= 5 }))), hata = t0.flatMap(r => r.adimlar.filter(a => a.i != null && a.t !== 'dogru').map(a => r.hedef[a.i] - r.hedef[0] >= 5));
    const ust = dogru.filter(q => q.tepe).map(q => q.sent), alt = dogru.filter(q => !q.tepe).map(q => q.sent), fark = ust.length >= 3 && alt.length >= 3 ? ort(ust) - ort(alt) : null, ak = akort(dogru.map(q => q.sent)), ton = v.map((r, i) => [r, i]).filter(([r]) => r.durum === 'olculdu' && r.ton), hepTon = ton.length === o.length && ton.every(([r]) => Math.abs(r.ton.ses - ton[0][0].ton.ses) < .5), soz = [...eksikSoru(v, o)]; let calis = null;
    soz.push(d === n ? `${n} notanın hepsi yerindeydi.` : d ? `${n} notanın ${d} tanesi yerindeydi.` : `${n} notanın hiçbiri yerine oturmadı.`); const fazla = t0.reduce((a, r) => a + r.fazla, 0); if (fazla) soz.push(`Araya ${fazla} fazla nota girdi.`);
    if (hepTon) { soz.push(tonSozu(ton[0][0].ton.ses, 'Alıştırmanın')); calis = Math.abs(Math.abs(ton[0][0].ton.ses) - 12) < .5 ? CALIS.oktav : CALIS.ton; } else if (ton.length) {
      const kok = v.map((r, i) => r.durum === 'olculdu' ? i + (r.ton?.ses || 0) : NaN), kalan = ton.filter(([, i]) => i && Math.abs(kok[i] - kok[i - 1]) < .5).map(([, i]) => SIRA[i]); calis = CALIS.ton;
      soz.push(kalan.length ? `${kalan.length > 1 ? `${kalan[0]} ve ${kalan[1].toLocaleLowerCase('tr')}` : kalan[0]} alıştırmada yarım ses yükselmen istendi, önceki tonda kaldın.` : `${SIRA[ton[0][1]]} alıştırma: ${tonSozu(ton[0][0].ton.ses, 'dizinin')}`);
    }
    if (dogru.length) { const k = dogru.map(q => q.k); soz.push(`Yerinde söylediğin en kalın ses ${adOkt(Math.min(...k))}, en ince ses ${adOkt(Math.max(...k))}.`); }
    if (fark != null && Math.abs(fark) >= SINIR.tepe) { soz.push(`İnce seslere çıkınca ${fark < 0 ? 'pesleşiyorsun' : 'tizleşiyorsun'}: alttaki seslere göre ${sent(fark)} sent.`); calis ||= fark < 0 ? 'Çıkarken sesi itmeden, nefesi canlı tutarak yarım ses yarım ses ilerle.' : 'Tepedeki sesleri daha hafif söyle; çıkarken güç ekleme.'; } else if (!ton.length && hata.length >= 3 && hata.filter(Boolean).length >= hata.length * .7) { soz.push('Kaçırdığın notaların çoğu üstteki seslerde.'); calis ||= 'Alıştırmayı iki yarım ses aşağıdan başlat, rahatladıkça yükselt.'; } else if (ak && !hepTon) { soz.push(ak.soz); if (!ak.iyi) calis ||= CALIS[yon(ak.yon)]; }
    return kur(b, { yuzde: oran(o), ozet: `${d}/${n} nota${o.some(r => r.fazla) ? `, ${o.reduce((a, r) => a + r.fazla, 0)} fazla` : ''}`, veri: o, soz, calis: calis || (d === n ? 'Bir adım ötesi: alıştırmayı iki yarım ses daha yukarı taşı.' : 'Diziyi yavaş söyle, her sesi duymadan öbürüne geçme.') });
  }
  // Kişi hakkında yalnız sınavda ölçülen davranış: ne kadar çabuk girdin, kaç kez tekrar istedin, sesin duyuldu mu.
  function tavir(hepsi, { tekrar = 0, duyulmayan = 0, kesildi = null } = {}) {
    const b = hepsi.filter(r => r.durum === 'olculdu' && r.basladi != null && r.tur !== 'eser').map(r => r.basladi), soz = []; if (b.length >= 3) { const g = orta(b); soz.push(`Sıra sana geçince genelde ${ond(g)} saniyede başladın.${g >= SINIR.gecGiris ? ' Bekledikçe ses akıldan silinir; piyano susunca gir.' : ''}`); }
    if (!soz.length && !duyulmayan && !tekrar) return null; soz.push(tekrar ? `${tekrar} kez tekrar istedin; sınavda bu hakkın var, sonucunu düşürmez.` : 'Hiç tekrar istemedin.'); if (duyulmayan) soz.push(`${duyulmayan} kez sesin duyulmadı ve jüri yeniden sordu. Daha dolgun başla.`); if (kesildi === false) soz.push('Eserini kendin bitirdin.'); return soz;
  }
  // Piyano sorularının çoğu aynı yöne bir oktav farklıysa asıl haber budur: kulak değil, piyanonun yeri uymamış.
  function oktavFarki(k) { const v = ['Tek ses', 'Ezgi', 'Ses genişliği'].flatMap(b => k[b] || []).filter(r => r.durum === 'olculdu'), y = v.map(r => r.tur === 'nota' ? (r.oktav ? Math.sign(r.adimlar[0].sent) : 0) : r.ton && Math.abs(Math.abs(r.ton.ses) - 12) < .5 ? Math.sign(r.ton.ses) : 0), t = y.reduce((a, b) => a + b, 0); return v.length >= 2 && Math.abs(t) >= v.length * .6 ? Math.sign(t) : 0; }
  // k: { 'Tek ses': [ölçüm…], Ezgi, Ritim, Eser, 'Ses genişliği' }, d: { tekrar, duyulmayan, kesildi, pes: { fark } }
  function hazirla(k, d = {}) {
    const K = [['Tek ses', tekSes], ['Ezgi', ezgi], ['Ritim', ritim], ['Eser', eser], ['Ses genişliği', genislik]].filter(([b]) => k[b]?.length).map(([b, f]) => f(b, k[b], b === 'Eser' ? d : undefined));
    // Genel yüzde uygulamadaki kuralla: dört bölümün ortalaması; biri hiç ölçülmediyse ya da soruların beşte birinden çoğu ölçülemediyse yok.
    const Y = ['Tek ses', 'Ezgi', 'Ritim', 'Ses genişliği'], p = Y.map(b => K.find(q => q.ad === b)?.yuzde ?? null), sor = Y.flatMap(b => k[b] || []), olc = sor.filter(r => r.durum === 'olculdu').length, genel = p.includes(null) || olc < sor.length * .8 ? null : ort(p);
    const s = K.filter(q => q.yuzde != null).sort((a, b) => b.yuzde - a.yuzde), g = [], okt = oktavFarki(k); if (okt) g.push(`Piyano bölümlerini bir oktav ${okt < 0 ? 'aşağıdan' : 'yukarıdan'} söyledin; yüzdenin düşüklüğü bundan. “Piyanonun yeri” ayarını sesine göre değiştirip yeniden gir.`); else if (s.length >= 2) { const u = s[0], a = s[s.length - 1]; if (yuzde(u.yuzde) === yuzde(a.yuzde)) g.push(a.yuzde === 1 ? 'Ölçülen bölümlerin hepsinde tam isabet var.' : `Ölçülen bölümler birbirine yakın: hepsi %${yuzde(a.yuzde)}.`); else g.push(`En güçlü bölümün ${u.ad.toLocaleLowerCase('tr')} (%${yuzde(u.yuzde)}). Önce ${a.ad.toLocaleLowerCase('tr')} üzerinde çalış (%${yuzde(a.yuzde)}).`); }
    if (genel == null && olc) g.push(p.includes(null) ? 'Genel yüzde için tek ses, ezgi, ritim ve ses genişliğinin dördü de ölçülmeli.' : `Genel yüzde yok: ${sor.length} sorudan ${olc} tanesi ölçülebildi.`); return { genel, gorus: g, kartlar: K, tavir: tavir(Object.values(k).flat(), d), olculen: olc };
  }
  return { hazirla, ad, adOkt, yuzde, DURUM, SINIR };
})();
if (typeof module !== 'undefined') module.exports = Yorum;
