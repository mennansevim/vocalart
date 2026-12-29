// node belge-yaz.js → ISTEMLER.md (metin.js ve istemler.js'ten)
const fs = require('fs'), oku = (f) => fs.readFileSync(__dirname + '/' + f, 'utf8');
const g = new Function(oku('metin.js') + oku('istemler.js') + '\nreturn { SOZ, KISI, SESSIZ, KONUSMA, KARAKTER, AKIS, PARCA, GRUP, OLUMSUZ, istem, kisaIstem, klipSuresi };')();
// Her söz, sessiz klip ve akışta adı geçen klip tanımlı olmalı.
const hata = [], hepsi = new Set([...Object.keys(g.SOZ), ...Object.keys(g.SESSIZ)]);
for (const i of Object.keys(g.SOZ)) if (!g.KONUSMA[i]) hata.push('tarif yok: ' + i);
for (const i of Object.keys(g.KONUSMA)) if (!g.SOZ[i]) hata.push('söz yok: ' + i);
for (const m of [...g.AKIS.flat(), ...Object.values(g.PARCA)].join(' ').matchAll(/\b[AP](?:\d\d\w?)?-[a-z-]+/g)) if (!hepsi.has(m[0])) hata.push('akışta bilinmeyen: ' + m[0]);
if (g.GRUP.flatMap(x => x[1]).length !== hepsi.size + 2) hata.push('grupta eksik klip var');
if (hata.length) { console.error(hata.join('\n')); process.exit(1); }
const kod = (t) => '```text\n' + t + '\n```\n';
let o = `# Jüri klipleri: iki karakterin bütün istemleri

Bu dosya \`metin.js\` ve \`istemler.js\`ten üretilir (\`node belge-yaz.js\`). Tek tek kopyalamak için \`klipler.html\`.
Sözler Türkçe ve onaylı; görüntü tarifleri İngilizce, çünkü video modelleri genelde İngilizceyi daha iyi izler.

## Karakterler

- **Kadın (dosya adları A ile başlar):** ${g.KARAKTER.A.kim}
- **Erkek (dosya adları P ile başlar):** ${g.KARAKTER.P.kim}

## Baştan sona akış

SORU = ${g.PARCA.SORU}.
CEVAP = ${g.PARCA.CEVAP}.

| An | Kadın | Erkek |
|---|---|---|
${g.AKIS.map(r => `| ${r.join(' | ')} |`).join('\n')}

Küçük tepkiler (gözlük, kâğıt, yaslanma) seyrek girer: aynı tepki bir sınavda en çok bir ya da iki kez.
Hiçbir tepki cevabın doğru ya da yanlış olduğuna bağlı değildir.

## Üretirken

1. Önce \`A.png\`, sonra onu örnek vererek \`P.png\`. Yüzleri beğenmeden klibe geçme.
2. Her klibi bu görüntüden başlat. Yazma döngüsü aşağı bakarak başlar: onun için \`A-yazmaya-basliyor\` klibinin son karesini başlangıç görüntüsü yap.
3. Araç ilk ve son kareyi ayrı ayrı alıyorsa ikisini de ver; klipler dikişsiz bağlanır.
4. Araç 10 saniyeye izin vermiyorsa döngüyü 8 saniye üret. Uzun bir cümle sığmıyorsa cümleyi bölme, ses dosyasıyla çalışan bir araç kullan.
5. Ses ayrı üretilecekse her karakter için tek ses seç ve bütün cümlelerde onu kullan. Konuşan yüz aracına “kısa istem” yeter.

**Olumsuz istem (ayrı kutusu olan araçlar için)**

${kod(g.OLUMSUZ)}
**Seçilen sesler (ElevenLabs, 29 Aralık 2026)**

- Kadın: Perihan, \`EVZ9Mv5NEajeG0B2GSD5\`
- Erkek: Pehlevan, \`xaNcOz6XT53bvKHuJadT\`

Bütün cümlelerde bu iki ses kullanılır. Aşağıdaki tarifler yalnız ses yeniden tasarlanırsa gerekir.

**Kadının ses tarifi (ses tasarlama aracı için)**

${kod(g.KARAKTER.A.sesTasarim)}
**Erkeğin ses tarifi (ses tasarlama aracı için)**

${kod(g.KARAKTER.P.sesTasarim)}`;
for (const [ad, l, not] of g.GRUP) {
  o += `\n## ${ad}\n\n${not}\n`;
  for (const i of l) {
    const s = g.SOZ[i], d = g.KONUSMA[i] || g.SESSIZ[i];
    o += `\n### ${i}.${g.KISI[i] ? 'png' : 'mp4'}\n\n`;
    if (d) o += (s ? `**Söz:** “${s.replace(/[“”]/g, "'")}”\n\n` : '') + `**Ne zaman:** ${d.an} · **Süre:** ${g.klipSuresi(i)} sn${d.tur === 'dongu' ? ', döngü' : ''}\n\n**Oyunculuk:** ${d.nasil || d.ne}${d.oku ? `\n\n**Okunuş:** ${d.oku}` : ''}\n\n`;
    o += kod(g.istem(i));
    if (d) o += `\nKısa istem:\n\n${kod(g.kisaIstem(i))}`;
  }
}
fs.writeFileSync(__dirname + '/ISTEMLER.md', o);
console.log('ISTEMLER.md', hepsi.size + 2, 'istem', o.length, 'karakter');
