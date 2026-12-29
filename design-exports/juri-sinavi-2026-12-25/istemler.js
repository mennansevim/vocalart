// Klip istemlerinin tek kaynağı. Sözler metin.js'ten gelir ve orada onaylıdır; burada yalnız görüntü, yüz ve ses tarifi var.
// ISTEMLER.md bundan üretilir: node belge-yaz.js
const KARAKTER = {
  A: {
    kim: 'Kadın, ellili yaşların başı. Koro şefi ve şan eğitmeni. Sıcak ama ölçülü; aday onun yanında acele etmez.',
    tarif: 'A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes.',
    yer: 'She sits behind a plain light wooden table with a few sheets of paper in front of her.',
    durus: 'NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate\'s eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.',
    ses: 'a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher',
    sesTasarim: 'A Turkish woman in her early fifties, an experienced choir conductor and voice teacher. Warm, slightly low voice with a clear, relaxed tone. Standard Istanbul Turkish, careful but natural articulation, unhurried pace, short natural pauses. Kind and professional, never theatrical, never like an advertisement. Clean studio recording, no room echo.',
  },
  P: {
    kim: 'Erkek, otuzlu yaşların sonu. Piyanist ve kulak eğitimi hocası. Az konuşur, net sorar, sakin durur.',
    tarif: 'A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes.',
    yer: 'He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.',
    durus: 'NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate\'s eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.',
    ses: 'a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone',
    sesTasarim: 'A Turkish man in his late thirties, a pianist and ear-training teacher. Calm, medium-low voice, soft attack, precise. Standard Istanbul Turkish, natural articulation, a little quieter than normal conversation, short sentences with clean endings. Kind and focused, never theatrical, never like an advertisement. Clean studio recording, no room echo.',
  },
};

const SAHNE = 'Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing.';
const KACIN = 'Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.';
const OLUMSUZ = 'head shaking, judging nod, frown, grimace, raised eyebrows, big grin, laughing, exaggerated gestures, tapping, swaying to a rhythm, camera movement, zoom, cut, scene change, extra people, extra fingers, deformed hands, visible piano keys, changing face, changing clothes, flickering light, subtitles, text, logo, watermark, background music, cartoon, plastic skin';

// Sessiz klipler. ne: Türkçe açıklama · an: nerede kullanılır · sn: süre · hareket: saniye saniye · yuz: yüz ifadesi
const SESSIZ = {
  'A-dinliyor': { tur: 'dongu', sn: 10, ne: 'Seni dinliyor: sakin, dik, gözleri sende.', an: 'Konuşmadığı bütün anlar',
    hareket: '0–3 s: holds the neutral pose, one slow breath, one blink. 3–6 s: the head tilts by two or three degrees as she listens, eyes stay on the candidate. 6–8 s: the head returns to level, one blink. 8–10 s: neutral pose, still.', yuz: 'Attentive and open, soft eyes, relaxed jaw. The same friendly neutrality from start to end.' },
  'A-yaziyor': { tur: 'dongu', sn: 10, ne: 'Not alıyor: kâğıda bakar, sakin sakin yazar, arada durup dinler.', an: 'Sen söylerken ve alkışlarken, doğru da olsa yanlış da olsa',
    hareket: '0–4 s: already looking down at the paper, writes one short line in small calm strokes. 4–6 s: the pen pauses, she listens with her eyes still on the paper, one blink. 6–9 s: writes a few more words. 9–10 s: the pen rests on the paper.', yuz: 'Concentrated and neutral. The face does not react to what she hears or writes.', basla: 'Seamless loop: the first and the last frame are the same, looking down at the paper with the pen resting on it.' },
  'A-yazmaya-basliyor': { tur: 'tepki', sn: 3, ne: 'Gözlerini kâğıda indirir, kalemi hazırlar.', an: 'Sıra sana geçince, A-yaziyor döngüsünden hemen önce',
    hareket: '0–0.7 s: neutral pose. 0.7–2 s: the eyes and then the head lower to the paper, the pen tip comes to the page. 2–3 s: stays there, about to write.', yuz: 'Calm and routine.', basla: 'Starts in the neutral pose, ends looking down at the paper with the pen resting on it.' },
  'P-dinliyor': { tur: 'dongu', sn: 10, ne: 'Seni dinliyor: nota sehpasının üstünden bakar, kıpırtısı az.', an: 'Konuşmadığı ve çalmadığı bütün anlar',
    hareket: '0–4 s: holds the neutral pose, one slow breath, one blink. 4–7 s: the gaze lowers slightly to the music stand as he listens, then returns to the candidate. 7–10 s: one blink, neutral pose, still.', yuz: 'Quiet concentration, soft eyes, relaxed jaw. The same friendly neutrality from start to end.' },

  'A-basini-kaldiriyor': { tur: 'tepki', sn: 3, ne: 'Yazıdan başını kaldırıp sana bakar.', an: 'Cevabın bitince, jüri konuşmadan hemen önce',
    hareket: '0–0.8 s: looking down at the paper, the pen resting on the page. 0.8–2 s: lifts the head and looks at the candidate. 2–3 s: neutral pose.', yuz: 'Neutral and attentive. Not surprised, not pleased, not disappointed.', basla: 'Starts looking down at the paper, ends in the neutral pose.' },
  'A-gozluk-duzeltiyor': { tur: 'tepki', sn: 5, ne: 'Gözlüğünü bir parmağıyla düzeltir.', an: 'Uzun beklemede, en çok bir kez',
    hareket: '0–1 s: neutral pose. 1–3 s: the left hand rises, one finger pushes the bridge of the glasses up a little. 3–4 s: the hand goes back flat on the table. 4–5 s: neutral pose.', yuz: 'Absent-minded everyday gesture, eyes stay on the candidate, face unchanged.' },
  'A-arkasina-yaslaniyor': { tur: 'tepki', sn: 6, ne: 'Hafifçe arkasına yaslanır, dinler, eski yerine gelir.', an: 'Eser uzadığında',
    hareket: '0–1 s: neutral pose. 1–2.5 s: leans back a few centimetres and lets the shoulders sink. 2.5–4.5 s: listens there, one blink. 4.5–6 s: comes forward again into the neutral pose.', yuz: 'Comfortable and attentive, like someone settling in to listen. Not bored.' },
  'A-meslektasina-bakiyor': { tur: 'tepki', sn: 4, ne: 'Piyanodaki üyeye kısa bir bakış: “sıra sende”.', an: 'Sözü piyanoya bırakırken (A05’ten sonra)',
    hareket: '0–1 s: neutral pose. 1–2.5 s: turns the eyes and slightly the head toward the right side of the frame, where her colleague sits, and holds the look for a moment. 2.5–4 s: returns to the candidate, neutral pose.', yuz: 'Collegial and matter-of-fact. No smile, no secret signal, no comment on the candidate.' },
  'A-sayfa-ceviriyor': { tur: 'tepki', sn: 5, ne: 'Önündeki kâğıdı çevirir.', an: 'Bölüm değişirken',
    hareket: '0–1 s: neutral pose. 1–3.5 s: looks down, the left hand turns one sheet of paper over and smooths it. 3.5–5 s: looks up at the candidate, hand flat on the table, neutral pose.', yuz: 'Calm and routine.' },
  'A-eser-dinliyor': { tur: 'tepki', sn: 10, ne: 'Eserini bir müzisyen gibi dinler: derin, kıpırtısız.', an: 'Sen eserini söylerken, A-yaziyor ile dönüşümlü',
    hareket: '0–2 s: neutral pose. 2–5 s: the gaze softens and lowers a little, as if following a musical line, one slow breath. 5–8 s: the eyes return to the candidate, the head tilts by two degrees and stays there. 8–10 s: neutral pose. No movement in time with any music.', yuz: 'Deep musical attention: soft eyes, relaxed forehead, lips closed. Respectful and neutral.' },

  'P-caliyor': { tur: 'tepki', sn: 5, ne: 'Tuşlara bakar, çalar, başını kaldırıp sırayı sana verir. Orta bölüm piyano sürdükçe uzar.', an: 'Piyano duyulurken, her soruda',
    hareket: '0–0.8 s: neutral pose, then the eyes and the head lower toward the keys hidden behind the music stand. 0.8–3.6 s: keeps looking down at the keys and plays softly; only a slight, slow movement of the forearms and shoulders, no visible key strikes, no hands above the stand. 3.6–5 s: lifts the head, looks at the candidate again, neutral pose.', yuz: 'Quiet concentration on the keyboard, soft forehead, lips closed.', basla: 'Starts and ends in the same neutral pose.' },
  'P-sirayi-veriyor': { tur: 'tepki', sn: 3, ne: 'Küçük bir baş işaretiyle sırayı sana verir.', an: 'Piyano sustuğunda, sen söylemeden önce',
    hareket: '0–0.8 s: neutral pose. 0.8–2 s: one very small, slow inviting nod, meaning "your turn". 2–3 s: neutral pose.', yuz: 'Friendly invitation in the eyes, mouth closed.', kacin: 'The single small nod is an invitation before the answer, not an approval.' },
  'P-nota-duzeltiyor': { tur: 'tepki', sn: 5, ne: 'Sehpadaki kâğıdı düzeltir.', an: 'Bölüm değişirken ya da uzun beklemede',
    hareket: '0–1 s: neutral pose. 1–3.5 s: one hand appears at the edge of the music stand and straightens a sheet of paper, the eyes follow the paper. 3.5–5 s: the hand disappears behind the stand, the eyes return to the candidate, neutral pose.', yuz: 'Calm and routine.' },
  'P-meslektasina-bakiyor': { tur: 'tepki', sn: 4, ne: 'Karşılayan üyeye kısa bir bakış.', an: 'Sözü ona bırakırken (5/8’lik ritimden sonra)',
    hareket: '0–1 s: neutral pose. 1–2.5 s: turns the eyes and slightly the head toward the left side of the frame, where his colleague sits, and holds the look for a moment. 2.5–4 s: returns to the candidate, neutral pose.', yuz: 'Collegial and matter-of-fact. No smile, no secret signal, no comment on the candidate.' },
  'P-eser-dinliyor': { tur: 'tepki', sn: 10, ne: 'Eserini dinler: başı hafif eğik, gözleri bir an aşağıda.', an: 'Sen eserini söylerken, P-dinliyor ile dönüşümlü',
    hareket: '0–2 s: neutral pose. 2–5 s: the head tilts by three degrees, the gaze rests on the music stand, listening. 5–8 s: the eyes return to the candidate, one slow blink. 8–10 s: head level, neutral pose. No movement in time with any music.', yuz: 'Quiet, inward listening. Respectful and neutral.' },
};

// Konuşmalar. nasil: Türkçe yönetmen notu · yuz ve hareket: istemdeki tarif · ton: ses · oku: okunuş notu
const KONUSMA = {
  'A01-karsilama': { an: 'Kapıdan girince', nasil: 'Kapıdan giren adaya sıcak bir karşılama, sonra ne yapılacağının kısa ve sakin bilgisi.', yuz: 'The eyes warm first, then a small closed-lip smile on "Merhaba" that softens back to neutral by the end.', hareket: 'A slight welcoming nod on "hoş geldiniz", then almost still.', ton: 'Welcoming, a little brighter than the other lines; small pause after "hoş geldiniz"; the second sentence calm and informative.' },
  'A01b-adiniz': { an: 'Karşılamanın hemen ardından', nasil: 'Kibar, ilgili iki kısa soru. Sorgu gibi değil, tanışma gibi.', yuz: 'Friendly interest, eyes on the candidate.', hareket: 'A very small tilt of the head on the first question. On "Adınız nedir?" the pen moves to the paper, ready to write.', ton: 'Two polite questions, each rising naturally; short pause between them.' },
  'A02-siralama': { an: 'Adını söyledikten sonra', nasil: 'Sırayı anlatır. Üç şey ayrı ayrı duyulur: sesler, ezgi, ritim.', yuz: 'Friendly and explanatory, eyes on the candidate, eyebrows still.', hareket: 'On "piyanodan" the left hand opens slightly toward the right side of the frame, where the piano is, then rests again.', ton: 'Clear and orderly; short pauses after "Teşekkür ederiz" and "duyacaksınız"; the sentence closes downward.' },
  'A03-eser-haberi': { an: 'A02’nin ardından', nasil: 'Merakla değil, güven vererek: “hazırladığınız eser” onun için önemli.', yuz: 'Interested and respectful, a trace of warmth around the eyes.', hareket: 'Leans forward by two centimetres on "hazırladığınız eseri", then returns.', ton: 'Even and reassuring; light emphasis on "hazırladığınız".' },
  'A04-rahatla': { an: 'Sorulardan önce', nasil: 'Sakinleştirir. Kendi de yavaşlar ve nefes alır, aday onu taklit edebilir.', yuz: 'Soft eyes, the face visibly relaxes, a hint of a closed-lip smile that is gone by the end.', hareket: 'The shoulders sink slowly with a quiet, visible breath before "Rahat bir duruş alın". Hands stay on the table.', ton: 'The slowest line of all; real pauses after "Acelemiz yok" and "duruş alın".' },
  'A05-ezgiye-gecis': { an: 'Tek seslerden sonra', nasil: 'Övgü yok, yalnız teşekkür. Cevap nasıl olursa olsun aynı söylenir.', yuz: 'Neutral and friendly. No proud or pleased look on "Teşekkürler".', hareket: 'Eyes stay on the candidate. A calm visible breath on "Bir nefes alın".', ton: '"Teşekkürler" short and level; pause after it; "şimdi ezgiye geçiyoruz" simply informative.' },
  'A06-esere-gecis': { an: 'Ritimlerden sonra', nasil: 'Zor bölüm kapandı, sıra adayın kendi müziğinde. Sorusu gerçekten merak ettiği için.', yuz: 'Neutral on the first sentence; on the question the eyes open with genuine interest.', hareket: 'Leans slightly forward on "Bize hangi eseri seslendireceksiniz?" and holds eye contact.', ton: '"Teşekkürler" short and level, not praise; pause after "tamamladık"; a natural question at the end.' },
  'A07-esere-basla': { an: 'Eserinin adını söyledikten sonra', nasil: 'Alanı adaya bırakır. Söyler ve bekler.', yuz: 'Quiet encouragement in the eyes, no smile.', hareket: 'Does not write. Becomes completely still, giving the room to the candidate.', ton: 'Soft and slow; a full pause after "Teşekkürler".' },
  'A08-eser-yeterli': { an: 'Eserin süresi dolunca', nasil: 'Eseri keser ama kırmaz. Gerçek sınavda da sık olur; kötü söylediğin anlamına gelmez.', yuz: 'Kind and matter-of-fact. No impatience, no disappointment, no pity.', hareket: 'The left hand lifts a few centimetres from the table, palm down, on "Teşekkür ederiz", and rests again.', ton: 'Polite and clear enough to be heard over singing, never sharp; "yeterli" closes gently.' },
  'A09-eser-bitti': { an: 'Eserini kendin bitirince', nasil: 'Kısa, saygılı bir teşekkür. Beğeni ya da beğenmeme yok.', yuz: 'Respectful and calm, eyes on the candidate.', hareket: 'One small bow of the head, as musicians thank each other, then level again.', ton: 'Short, warm, level.' },
  'A10-kapanis': { an: 'En sonda', nasil: 'Sınav bitti; gerginlik çözülür. En sıcak an burası.', yuz: 'The face opens into a small, real smile on "geçmiş olsun" that settles back to a friendly neutral.', hareket: 'Puts the pen down on the paper on "tamamlandı" and folds both hands on the table.', ton: 'Relaxed and warm; pause before "geçmiş olsun", which is said kindly, the way Turkish teachers say it after an exam.', son: 'Ends looking at the candidate, hands folded, face friendly and calm. This is the last clip, so it does not return to the neutral pose.' },

  'P01-tek-ses': { an: 'İlk piyano sorusundan önce', nasil: 'Ne yapılacağını tek seferde, net anlatır.', yuz: 'Focused and friendly, eyes on the candidate over the music stand.', hareket: 'Almost still. On "Ses bitince" one small tilt of the head toward the candidate.', ton: 'Precise and calm; clear pause between the two sentences; "na" is said lightly, almost sung.', oku: '“na” kısa ve açık “a” ile okunur; harf harf (“ne-a”) okunmaz.' },
  'P02-ikincisi': { an: 'İkinci tek sesten önce', nasil: 'Kısa bir geçiş. İlk cevaba yorum katmadan geçer.', yuz: 'Unchanged, calm focus.', hareket: 'Looks at the candidate while speaking, then the eyes begin to lower toward the keys and come back.', ton: 'Short and light, closing downward.' },
  'P03-sonuncusu': { an: 'Üçüncü tek sesten önce', nasil: 'Bölümün bittiğini haber verir, rahatlatır.', yuz: 'Calm, a touch softer than before.', hareket: 'A very small tilt of the head, then level.', ton: 'Light, unhurried, closing downward.' },
  'P04-tekrar': { an: 'Tekrar istediğinde', nasil: 'Tekrar istemek normaldir: isteyerek, hemen kabul eder.', yuz: 'Friendly and willing, a hint of warmth in the eyes. No sigh, no surprise.', hareket: 'One small accepting nod on "Elbette", then still.', ton: '"Elbette" warm and immediate; the rest relaxed.' },
  'P05-ezgi': { an: 'Ezgiden önce', nasil: 'Asıl uyarı “sonuna kadar dinleyin”: aday erken başlamasın.', yuz: 'Clear and attentive, slightly more serious on "Sonuna kadar dinleyin".', hareket: 'Almost still; a brief look down at the music stand after "çalacağım", then back.', ton: 'Measured; light emphasis on "sonuna kadar"; pause before "ardından aynısını söyleyin lütfen".' },
  'P06-ritim': { an: 'Düz ritimden önce', nasil: 'Kısa ve canlı; iş değişti, artık alkış var.', yuz: 'Alert and friendly.', hareket: 'Straightens the back a little on "ritim". Does not clap and does not show hands.', ton: 'A little brisker than the singing questions; clean pauses after "ritim" and "dinleyin".' },
  'P07-aksak': { an: '5/8’lik ritimden önce', nasil: '“Aksak” korkutmasın: sıradan bir bilgi gibi söyler.', yuz: 'Calm and matter-of-fact, no warning look.', hareket: 'Almost still. Does not count or beat time.', ton: 'Clear articulation of "beş sekizlik"; pause after it; the instruction relaxed.', oku: '“aksak” ve “beş sekizlik” müzik terimi; düz ve net okunur.' },
  'P08-ses-alistirmasi': { an: 'Ses genişliği bölümünden önce', nasil: 'Bir ses dersindeki gibi: birlikte yapıyoruz duygusu.', yuz: 'Encouraging and practical.', hareket: 'The head rises by a few degrees on "çıkıp" and lowers on "ineceğiz", very small.', ton: 'Friendly teaching tone; pause after "yapacağız"; "benden sonra tekrarlayın" clear.' },
  'P09-yarim-ses': { an: 'Alıştırma yükselirken', nasil: 'Çalmaya ara vermeden söylenmiş küçük bir bilgi.', yuz: 'Calm focus, brief eye contact.', hareket: 'Eyes rise from the music stand to the candidate, then neutral.', ton: 'Short, quiet, informative.' },
  'P10-daha-pesten': { an: 'Eser biter bitmez', nasil: 'Rica eder. “Tiz geldi, olmadı” demek değildir; herkesten istenir.', yuz: 'Friendly curiosity, open eyes, no concern.', hareket: 'Leans forward slightly on the question, returns on "Rahat ettiğiniz yerden başlayabilirsiniz".', ton: 'A real, polite question rising on "misiniz"; pause; the second sentence soft and reassuring.', oku: '“pesten” ince “e” ile: “pes-ten”.' },
  'P11-iki-ses': { an: 'İki sesten önce (piyano kayıtları gelince)', nasil: 'Kuralı açık söyler: önce kalın ses.', yuz: 'Clear and attentive.', hareket: 'Almost still; a slight lowering of the head on "kalın olanı".', ton: 'Measured; pause after "çalacağım"; light emphasis on "kalın" and "ince".' },
  'P12-uc-ses': { an: 'Üç sesten önce (piyano kayıtları gelince)', nasil: 'Kısa hatırlatma, aynı kural.', yuz: 'Calm focus.', hareket: 'Almost still.', ton: 'Short; pause after "üç ses"; "kalından inceye" smooth.' },
  'P13-dort-ses': { an: 'Dört sesten önce (piyano kayıtları gelince)', nasil: 'Son soru olduğunu duyurur; zor diye uyarmaz.', yuz: 'Calm and friendly.', hareket: 'Almost still, one blink.', ton: 'Relaxed, closing downward.' },
};

const kisiKodu = (id) => id[0];
const sn = (x) => String(Math.round(x * 10) / 10);
const alinti = (s) => s.replace(/[“”]/g, "'");
// Konuşma klibinin toplam süresi: başta 0,6, sonda 1 sn kapalı ağız; en az 3 sn.
const klipSuresi = (id) => SOZ[id] ? Math.max(3, Math.ceil(.6 + sozSuresi(id) + 1)) : SESSIZ[id].sn;

/** Tam istem: her şey içinde, görüntüden videoya araçlar için. */
function istem(id) {
  const k = KARAKTER[kisiKodu(id)], kisi = `CHARACTER: ${k.tarif} ${k.yer}`;
  if (KISI[id]) return `Photorealistic vertical 9:16 still photograph. ${SAHNE.split('. ').slice(1).join('. ')}\n\n${kisi} Does not resemble any real or famous person.\n\n${k.durus}\n\nSharp focus on the eyes, 50 mm lens look, natural colours. No text, no logo, no other people.`.replace(', normal human blinking and breathing', '');
  if (SOZ[id]) {
    const d = KONUSMA[id], bit = .6 + sozSuresi(id), son = klipSuresi(id);
    return `${SAHNE} Length ${son} seconds.\n\n${kisi}\n\n${k.durus}\n\nACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–${sn(bit)} s: speaks to the candidate. ${d.hareket} ${sn(bit)}–${son} s: ${d.son ? 'mouth closed. ' + d.son : 'mouth closed, returns to the neutral pose and holds it.'}\n\nDIALOGUE, spoken once in natural Turkish, exactly these words: "${alinti(SOZ[id])}"\n\nVOICE: ${k.ses}. ${d.ton}\n\nFACE: ${d.yuz} Accurate lip movement for Turkish.\n\nSOUND: only the voice, close and clean, no music, no piano, no other speech.\n\n${KACIN}`;
  }
  const d = SESSIZ[id], asagi = id === 'A-yaziyor';
  const durus = !asagi ? k.durus : 'POSE: seated upright, shoulders relaxed, head lowered, eyes on the paper. Left hand flat on the table, right hand writing with a pen. She does not look up during this clip.';
  return `${SAHNE} Length ${d.sn} seconds.\n\n${kisi}\n\n${durus}\n\nACTION: ${d.hareket} ${d.basla || (d.tur === 'dongu' ? 'Seamless loop: the first and the last frame are the same neutral pose.' : 'Starts and ends in the same neutral pose.')}\n\nFACE: ${d.yuz} Does not speak, lips closed the whole time.\n\nSOUND: silent.\n\n${KACIN}${d.kacin ? ' ' + d.kacin : ''}`;
}

/** Kısa istem: kişinin görüntüsünü ve ses dosyasını ayrıca alan araçlar için (HeyGen, Hedra, Kling Avatar). */
function kisaIstem(id) {
  const d = SOZ[id] ? KONUSMA[id] : SESSIZ[id];
  return d && `${d.hareket} ${d.yuz} ${SOZ[id] ? d.son || 'Starts and ends still, mouth closed.' : 'Lips closed.'} Small, natural movements only, locked camera.`;
}

// Sınavın baştan sona akışı: uygulamadaki sırayla (lib/trainer/exam/jury/jury_steps.dart).
// [an, kadın, erkek]; tekrar eden parçalar SORU ve CEVAP ile anlatılır.
const AKIS = [
  ['Kapıdan girdin', 'A01-karsilama, sonra A01b-adiniz', 'P-dinliyor'],
  ['Adını söylüyorsun', 'A-dinliyor', 'P-dinliyor'],
  ['Sınav anlatılıyor', 'A02-siralama, A03-eser-haberi, A04-rahatla', 'P-dinliyor, arada P-nota-duzeltiyor'],
  ['Hazır olmanı bekliyorlar', 'A-dinliyor, uzarsa A-gozluk-duzeltiyor', 'P-dinliyor'],
  ['1. tek ses', 'A-dinliyor', 'P01-tek-ses, sonra SORU'],
  ['Söylüyorsun', 'CEVAP', 'P-dinliyor'],
  ['2. ve 3. tek ses', 'A-dinliyor, sen söylerken CEVAP', 'P02-ikincisi ve P03-sonuncusu, her birinden sonra SORU'],
  ['Tekrar istersen', 'A-dinliyor', 'P04-tekrar, sonra SORU'],
  ['Ezgiye geçiş', 'A05-ezgiye-gecis, sonra A-meslektasina-bakiyor', 'P-dinliyor'],
  ['Ezgi', 'A-dinliyor, sen söylerken CEVAP', 'P05-ezgi, sonra SORU'],
  ['Düz ritim', 'A-dinliyor, sen alkışlarken CEVAP', 'P06-ritim, sonra SORU'],
  ['5/8’lik ritim', 'A-dinliyor, sen alkışlarken CEVAP', 'P07-aksak, sonra SORU; bitince P-meslektasina-bakiyor'],
  ['Eserine geçiş', 'A-sayfa-ceviriyor, sonra A06-esere-gecis', 'P-dinliyor'],
  ['Eserinin adını söylüyorsun', 'A-dinliyor', 'P-dinliyor'],
  ['Eserin', 'A07-esere-basla, sonra A-eser-dinliyor ile CEVAP dönüşümlü; uzarsa A-arkasina-yaslaniyor', 'P-eser-dinliyor ile P-dinliyor dönüşümlü'],
  ['Eserin bitti', 'A09-eser-bitti; süre dolduysa A08-eser-yeterli', 'P-dinliyor'],
  ['Daha pesten', 'A-eser-dinliyor', 'P10-daha-pesten, sonra P-eser-dinliyor'],
  ['Ses genişliği', 'A-dinliyor, sen söylerken CEVAP', 'P08-ses-alistirmasi, SORU; P09-yarim-ses, SORU; üçüncüde söz yok, yalnız SORU'],
  ['Kapanış', 'A10-kapanis', 'P-dinliyor'],
];
const PARCA = {
  SORU: 'P-caliyor: tuşlara bakar, piyano duyulur, ses bitince başını kaldırır; kadın A-dinliyor; ardından P-sirayi-veriyor',
  CEVAP: 'A-yazmaya-basliyor, A-yaziyor (cevap bitene kadar), A-basini-kaldiriyor',
};
const GRUP = [
  ['Hareketsiz görüntüler', ['A', 'P'], 'Önce bunlar. Bütün klipler bu iki görüntüden başlar.'],
  ['Kadın: sessiz klipler', Object.keys(SESSIZ).filter(i => i[0] === 'A'), 'Konuşmadığı anlar ve araya giren küçük tepkiler.'],
  ['Kadın: konuşmalar', Object.keys(KONUSMA).filter(i => i[0] === 'A'), 'Sözler onaylı metinden, kelimesi kelimesine.'],
  ['Erkek: sessiz klipler', Object.keys(SESSIZ).filter(i => i[0] === 'P'), 'Konuşmadığı anlar ve araya giren küçük tepkiler. Çalarken tuşlara bakar; eller ve tuşlar sehpanın arkasında kalır.'],
  ['Erkek: konuşmalar ve sorular', Object.keys(KONUSMA).filter(i => i[0] === 'P' && !SONRA.includes(i)), 'Sözler onaylı metinden, kelimesi kelimesine.'],
  ['Erkek: 2, 3 ve 4 ses soruları', SONRA, 'Bunlar piyano kayıtların gelince gerekecek; şimdi üretme.'],
];
