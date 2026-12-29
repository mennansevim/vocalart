// Mikrofon: yalnız sıra öğrencideyken dinlenir. Cevap, ölçülene kadar bu sayfanın belleğinde durur (al() verir ve siler);
// diske yazılmaz, tarayıcıdan çıkmaz. "Duyuldu" yalnız odanın sessizliğinden belirgin yüksek bir ses var demektir; doğru
// söylendiğini söylemez. Bütün hesap ses örneklerinden yapılır; ekranın yavaşlaması sonucu değiştirmez.
const Mik = (() => {
  const USTU = 10, EN_AZ = -62, EN_UZUN = 120; // dB: odanın üstünde bu kadar ses "duyuldu" sayılır; sn: bundan sonrası ölçüme girmez
  let ac = null, iz = null, istek = null, durum = 'sorulmadi', acik = false, topluyor = false, haber = () => 0, parca = [], uzunluk = 0;
  let taban = -60, db = -120, zaman = 0, sonSes = -1, duyulan = 0;
  const TOPLA = `registerProcessor('topla',class extends AudioWorkletProcessor{constructor(){super();this.b=new Float32Array(1024);this.n=0}process(g){const x=g[0][0];if(x)for(let i=0;i<x.length;i++){this.b[this.n++]=x[i];if(this.n===1024){this.port.postMessage(this.b);this.n=0}}return true}})`;
  const sustu = () => sonSes < 0 || zaman - sonSes >= .3;
  function gelen(x) {
    if (!topluyor) return; if (uzunluk < EN_UZUN * ac.sampleRate) { parca.push(x); uzunluk += x.length; }
    let e = 0; for (const v of x) e += v * v; const dt = x.length / ac.sampleRate; db = 10 * Math.log10(e / x.length + 1e-12); zaman += dt;
    if (db > -100) taban = Math.min(-42, db < taban ? taban + (db - taban) * Math.min(1, dt * 6) : taban + dt * .8); // oda sessizliği hızla iner, yavaş çıkar; uzun bir ses kendini susturmaz
    if (db > taban + USTU && db > EN_AZ) sonSes = zaman; if (!sustu()) duyulan += dt;
  }
  async function toplayici(kaynak) {
    const u = URL.createObjectURL(new Blob([TOPLA], { type: 'text/javascript' })); try { await ac.audioWorklet.addModule(u); } finally { URL.revokeObjectURL(u); }
    const d = new AudioWorkletNode(ac, 'topla', { numberOfOutputs: 1 }), sus = ac.createGain(); sus.gain.value = 0; kaynak.connect(d).connect(sus).connect(ac.destination); // hoparlöre ses gitmez
    d.port.onmessage = ({ data }) => gelen(data);
  }
  async function iste() {
    if (!navigator.mediaDevices?.getUserMedia) return durum = 'yok';
    try {
      const s = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false } });
      ac = new AudioContext(); await toplayici(ac.createMediaStreamSource(s)); if (ac.state !== 'running') ac.resume();
      iz = s.getAudioTracks()[0]; iz.enabled = acik; iz.onended = () => { durum = 'yok'; iz = null; haber(durum); }; return durum = 'var';
    } catch { return durum = 'yok'; }
  }
  return {
    ac: () => istek ||= iste().then(d => { if (d !== 'var') istek = null; haber(d); return d; }), // reddedilince yeniden sorulabilir
    durum: () => durum, degisince(f) { haber = f; },
    dinle(a) { if (a === acik) return; acik = topluyor = a; if (iz) iz.enabled = a; if (a) { parca = []; uzunluk = zaman = duyulan = 0; sonSes = -1; db = -120; } },
    kes() { topluyor = false; }, // "Bitirdim"e basınca: düğmenin tıkırtısı alkış sayılmasın
    al() { if (durum !== 'var') return null; const x = new Float32Array(uzunluk); let i = 0; for (const p of parca) { x.set(p, i); i += p.length; } parca = []; uzunluk = 0; return { x, hz: ac.sampleRate }; },
    // Son sırada ses geldi mi? null: bilinmiyor (mikrofon yok ya da daha dinlenemedi). Tek bir tıkırtı ses sayılmaz.
    duydu: () => durum !== 'var' || zaman < .4 ? null : duyulan >= .45,
    oku: () => !acik || durum !== 'var' ? { guc: 0, duyuldu: false } : { guc: Math.max(0, Math.min(1, (db - Math.max(taban, EN_AZ) - 6) / 30)), duyuldu: !sustu() }, // dalga için
  };
})();
