# Jüri klipleri: iki karakterin bütün istemleri

Bu dosya `metin.js` ve `istemler.js`ten üretilir (`node belge-yaz.js`). Tek tek kopyalamak için `klipler.html`.
Sözler Türkçe ve onaylı; görüntü tarifleri İngilizce, çünkü video modelleri genelde İngilizceyi daha iyi izler.

## Karakterler

- **Kadın (dosya adları A ile başlar):** Kadın, ellili yaşların başı. Koro şefi ve şan eğitmeni. Sıcak ama ölçülü; aday onun yanında acele etmez.
- **Erkek (dosya adları P ile başlar):** Erkek, otuzlu yaşların sonu. Piyanist ve kulak eğitimi hocası. Az konuşur, net sorar, sakin durur.

## Baştan sona akış

SORU = P-caliyor: tuşlara bakar, piyano duyulur, ses bitince başını kaldırır; kadın A-dinliyor; ardından P-sirayi-veriyor.
CEVAP = A-yazmaya-basliyor, A-yaziyor (cevap bitene kadar), A-basini-kaldiriyor.

| An | Kadın | Erkek |
|---|---|---|
| Kapıdan girdin | A01-karsilama, sonra A01b-adiniz | P-dinliyor |
| Adını söylüyorsun | A-dinliyor | P-dinliyor |
| Sınav anlatılıyor | A02-siralama, A03-eser-haberi, A04-rahatla | P-dinliyor, arada P-nota-duzeltiyor |
| Hazır olmanı bekliyorlar | A-dinliyor, uzarsa A-gozluk-duzeltiyor | P-dinliyor |
| 1. tek ses | A-dinliyor | P01-tek-ses, sonra SORU |
| Söylüyorsun | CEVAP | P-dinliyor |
| 2. ve 3. tek ses | A-dinliyor, sen söylerken CEVAP | P02-ikincisi ve P03-sonuncusu, her birinden sonra SORU |
| Tekrar istersen | A-dinliyor | P04-tekrar, sonra SORU |
| Ezgiye geçiş | A05-ezgiye-gecis, sonra A-meslektasina-bakiyor | P-dinliyor |
| Ezgi | A-dinliyor, sen söylerken CEVAP | P05-ezgi, sonra SORU |
| Düz ritim | A-dinliyor, sen alkışlarken CEVAP | P06-ritim, sonra SORU |
| 5/8’lik ritim | A-dinliyor, sen alkışlarken CEVAP | P07-aksak, sonra SORU; bitince P-meslektasina-bakiyor |
| Eserine geçiş | A-sayfa-ceviriyor, sonra A06-esere-gecis | P-dinliyor |
| Eserinin adını söylüyorsun | A-dinliyor | P-dinliyor |
| Eserin | A07-esere-basla, sonra A-eser-dinliyor ile CEVAP dönüşümlü; uzarsa A-arkasina-yaslaniyor | P-eser-dinliyor ile P-dinliyor dönüşümlü |
| Eserin bitti | A09-eser-bitti; süre dolduysa A08-eser-yeterli | P-dinliyor |
| Daha pesten | A-eser-dinliyor | P10-daha-pesten, sonra P-eser-dinliyor |
| Ses genişliği | A-dinliyor, sen söylerken CEVAP | P08-ses-alistirmasi, SORU; P09-yarim-ses, SORU; üçüncüde söz yok, yalnız SORU |
| Kapanış | A10-kapanis | P-dinliyor |

Küçük tepkiler (gözlük, kâğıt, yaslanma) seyrek girer: aynı tepki bir sınavda en çok bir ya da iki kez.
Hiçbir tepki cevabın doğru ya da yanlış olduğuna bağlı değildir.

## Üretirken

1. Önce `A.png`, sonra onu örnek vererek `P.png`. Yüzleri beğenmeden klibe geçme.
2. Her klibi bu görüntüden başlat. Yazma döngüsü aşağı bakarak başlar: onun için `A-yazmaya-basliyor` klibinin son karesini başlangıç görüntüsü yap.
3. Araç ilk ve son kareyi ayrı ayrı alıyorsa ikisini de ver; klipler dikişsiz bağlanır.
4. Araç 10 saniyeye izin vermiyorsa döngüyü 8 saniye üret. Uzun bir cümle sığmıyorsa cümleyi bölme, ses dosyasıyla çalışan bir araç kullan.
5. Ses ayrı üretilecekse her karakter için tek ses seç ve bütün cümlelerde onu kullan. Konuşan yüz aracına “kısa istem” yeter.

**Olumsuz istem (ayrı kutusu olan araçlar için)**

```text
head shaking, judging nod, frown, grimace, raised eyebrows, big grin, laughing, exaggerated gestures, tapping, swaying to a rhythm, camera movement, zoom, cut, scene change, extra people, extra fingers, deformed hands, visible piano keys, changing face, changing clothes, flickering light, subtitles, text, logo, watermark, background music, cartoon, plastic skin
```

**Seçilen sesler (ElevenLabs, 29 Aralık 2026)**

- Kadın: Perihan, `EVZ9Mv5NEajeG0B2GSD5`
- Erkek: Pehlevan, `xaNcOz6XT53bvKHuJadT`

Bütün cümlelerde bu iki ses kullanılır. Aşağıdaki tarifler yalnız ses yeniden tasarlanırsa gerekir.

**Kadının ses tarifi (ses tasarlama aracı için)**

```text
A Turkish woman in her early fifties, an experienced choir conductor and voice teacher. Warm, slightly low voice with a clear, relaxed tone. Standard Istanbul Turkish, careful but natural articulation, unhurried pace, short natural pauses. Kind and professional, never theatrical, never like an advertisement. Clean studio recording, no room echo.
```

**Erkeğin ses tarifi (ses tasarlama aracı için)**

```text
A Turkish man in his late thirties, a pianist and ear-training teacher. Calm, medium-low voice, soft attack, precise. Standard Istanbul Turkish, natural articulation, a little quieter than normal conversation, short sentences with clean endings. Kind and focused, never theatrical, never like an advertisement. Clean studio recording, no room echo.
```

## Hareketsiz görüntüler

Önce bunlar. Bütün klipler bu iki görüntüden başlar.

### A.png

```text
Photorealistic vertical 9:16 still photograph. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her. Does not resemble any real or famous person.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

Sharp focus on the eyes, 50 mm lens look, natural colours. No text, no logo, no other people.
```

### P.png

```text
Photorealistic vertical 9:16 still photograph. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely. Does not resemble any real or famous person.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

Sharp focus on the eyes, 50 mm lens look, natural colours. No text, no logo, no other people.
```

## Kadın: sessiz klipler

Konuşmadığı anlar ve araya giren küçük tepkiler.

### A-dinliyor.mp4

**Ne zaman:** Konuşmadığı bütün anlar · **Süre:** 10 sn, döngü

**Oyunculuk:** Seni dinliyor: sakin, dik, gözleri sende.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 10 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–3 s: holds the neutral pose, one slow breath, one blink. 3–6 s: the head tilts by two or three degrees as she listens, eyes stay on the candidate. 6–8 s: the head returns to level, one blink. 8–10 s: neutral pose, still. Seamless loop: the first and the last frame are the same neutral pose.

FACE: Attentive and open, soft eyes, relaxed jaw. The same friendly neutrality from start to end. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–3 s: holds the neutral pose, one slow breath, one blink. 3–6 s: the head tilts by two or three degrees as she listens, eyes stay on the candidate. 6–8 s: the head returns to level, one blink. 8–10 s: neutral pose, still. Attentive and open, soft eyes, relaxed jaw. The same friendly neutrality from start to end. Lips closed. Small, natural movements only, locked camera.
```

### A-yaziyor.mp4

**Ne zaman:** Sen söylerken ve alkışlarken, doğru da olsa yanlış da olsa · **Süre:** 10 sn, döngü

**Oyunculuk:** Not alıyor: kâğıda bakar, sakin sakin yazar, arada durup dinler.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 10 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

POSE: seated upright, shoulders relaxed, head lowered, eyes on the paper. Left hand flat on the table, right hand writing with a pen. She does not look up during this clip.

ACTION: 0–4 s: already looking down at the paper, writes one short line in small calm strokes. 4–6 s: the pen pauses, she listens with her eyes still on the paper, one blink. 6–9 s: writes a few more words. 9–10 s: the pen rests on the paper. Seamless loop: the first and the last frame are the same, looking down at the paper with the pen resting on it.

FACE: Concentrated and neutral. The face does not react to what she hears or writes. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–4 s: already looking down at the paper, writes one short line in small calm strokes. 4–6 s: the pen pauses, she listens with her eyes still on the paper, one blink. 6–9 s: writes a few more words. 9–10 s: the pen rests on the paper. Concentrated and neutral. The face does not react to what she hears or writes. Lips closed. Small, natural movements only, locked camera.
```

### A-yazmaya-basliyor.mp4

**Ne zaman:** Sıra sana geçince, A-yaziyor döngüsünden hemen önce · **Süre:** 3 sn

**Oyunculuk:** Gözlerini kâğıda indirir, kalemi hazırlar.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 3 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.7 s: neutral pose. 0.7–2 s: the eyes and then the head lower to the paper, the pen tip comes to the page. 2–3 s: stays there, about to write. Starts in the neutral pose, ends looking down at the paper with the pen resting on it.

FACE: Calm and routine. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–0.7 s: neutral pose. 0.7–2 s: the eyes and then the head lower to the paper, the pen tip comes to the page. 2–3 s: stays there, about to write. Calm and routine. Lips closed. Small, natural movements only, locked camera.
```

### A-basini-kaldiriyor.mp4

**Ne zaman:** Cevabın bitince, jüri konuşmadan hemen önce · **Süre:** 3 sn

**Oyunculuk:** Yazıdan başını kaldırıp sana bakar.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 3 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.8 s: looking down at the paper, the pen resting on the page. 0.8–2 s: lifts the head and looks at the candidate. 2–3 s: neutral pose. Starts looking down at the paper, ends in the neutral pose.

FACE: Neutral and attentive. Not surprised, not pleased, not disappointed. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–0.8 s: looking down at the paper, the pen resting on the page. 0.8–2 s: lifts the head and looks at the candidate. 2–3 s: neutral pose. Neutral and attentive. Not surprised, not pleased, not disappointed. Lips closed. Small, natural movements only, locked camera.
```

### A-gozluk-duzeltiyor.mp4

**Ne zaman:** Uzun beklemede, en çok bir kez · **Süre:** 5 sn

**Oyunculuk:** Gözlüğünü bir parmağıyla düzeltir.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 5 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–1 s: neutral pose. 1–3 s: the left hand rises, one finger pushes the bridge of the glasses up a little. 3–4 s: the hand goes back flat on the table. 4–5 s: neutral pose. Starts and ends in the same neutral pose.

FACE: Absent-minded everyday gesture, eyes stay on the candidate, face unchanged. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–1 s: neutral pose. 1–3 s: the left hand rises, one finger pushes the bridge of the glasses up a little. 3–4 s: the hand goes back flat on the table. 4–5 s: neutral pose. Absent-minded everyday gesture, eyes stay on the candidate, face unchanged. Lips closed. Small, natural movements only, locked camera.
```

### A-arkasina-yaslaniyor.mp4

**Ne zaman:** Eser uzadığında · **Süre:** 6 sn

**Oyunculuk:** Hafifçe arkasına yaslanır, dinler, eski yerine gelir.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 6 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–1 s: neutral pose. 1–2.5 s: leans back a few centimetres and lets the shoulders sink. 2.5–4.5 s: listens there, one blink. 4.5–6 s: comes forward again into the neutral pose. Starts and ends in the same neutral pose.

FACE: Comfortable and attentive, like someone settling in to listen. Not bored. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–1 s: neutral pose. 1–2.5 s: leans back a few centimetres and lets the shoulders sink. 2.5–4.5 s: listens there, one blink. 4.5–6 s: comes forward again into the neutral pose. Comfortable and attentive, like someone settling in to listen. Not bored. Lips closed. Small, natural movements only, locked camera.
```

### A-meslektasina-bakiyor.mp4

**Ne zaman:** Sözü piyanoya bırakırken (A05’ten sonra) · **Süre:** 4 sn

**Oyunculuk:** Piyanodaki üyeye kısa bir bakış: “sıra sende”.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 4 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–1 s: neutral pose. 1–2.5 s: turns the eyes and slightly the head toward the right side of the frame, where her colleague sits, and holds the look for a moment. 2.5–4 s: returns to the candidate, neutral pose. Starts and ends in the same neutral pose.

FACE: Collegial and matter-of-fact. No smile, no secret signal, no comment on the candidate. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–1 s: neutral pose. 1–2.5 s: turns the eyes and slightly the head toward the right side of the frame, where her colleague sits, and holds the look for a moment. 2.5–4 s: returns to the candidate, neutral pose. Collegial and matter-of-fact. No smile, no secret signal, no comment on the candidate. Lips closed. Small, natural movements only, locked camera.
```

### A-sayfa-ceviriyor.mp4

**Ne zaman:** Bölüm değişirken · **Süre:** 5 sn

**Oyunculuk:** Önündeki kâğıdı çevirir.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 5 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–1 s: neutral pose. 1–3.5 s: looks down, the left hand turns one sheet of paper over and smooths it. 3.5–5 s: looks up at the candidate, hand flat on the table, neutral pose. Starts and ends in the same neutral pose.

FACE: Calm and routine. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–1 s: neutral pose. 1–3.5 s: looks down, the left hand turns one sheet of paper over and smooths it. 3.5–5 s: looks up at the candidate, hand flat on the table, neutral pose. Calm and routine. Lips closed. Small, natural movements only, locked camera.
```

### A-eser-dinliyor.mp4

**Ne zaman:** Sen eserini söylerken, A-yaziyor ile dönüşümlü · **Süre:** 10 sn

**Oyunculuk:** Eserini bir müzisyen gibi dinler: derin, kıpırtısız.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 10 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–2 s: neutral pose. 2–5 s: the gaze softens and lowers a little, as if following a musical line, one slow breath. 5–8 s: the eyes return to the candidate, the head tilts by two degrees and stays there. 8–10 s: neutral pose. No movement in time with any music. Starts and ends in the same neutral pose.

FACE: Deep musical attention: soft eyes, relaxed forehead, lips closed. Respectful and neutral. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–2 s: neutral pose. 2–5 s: the gaze softens and lowers a little, as if following a musical line, one slow breath. 5–8 s: the eyes return to the candidate, the head tilts by two degrees and stays there. 8–10 s: neutral pose. No movement in time with any music. Deep musical attention: soft eyes, relaxed forehead, lips closed. Respectful and neutral. Lips closed. Small, natural movements only, locked camera.
```

## Kadın: konuşmalar

Sözler onaylı metinden, kelimesi kelimesine.

### A01-karsilama.mp4

**Söz:** “Merhaba, hoş geldiniz. Sesinizi ve ses sınırlarınızı daha iyi tanımak için kısa bir ses testi yapacağız.”

**Ne zaman:** Kapıdan girince · **Süre:** 10 sn

**Oyunculuk:** Kapıdan giren adaya sıcak bir karşılama, sonra ne yapılacağının kısa ve sakin bilgisi.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 10 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–8.7 s: speaks to the candidate. A slight welcoming nod on "hoş geldiniz", then almost still. 8.7–10 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Merhaba, hoş geldiniz. Sesinizi ve ses sınırlarınızı daha iyi tanımak için kısa bir ses testi yapacağız."

VOICE: a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher. Welcoming, a little brighter than the other lines; small pause after "hoş geldiniz"; the second sentence calm and informative.

FACE: The eyes warm first, then a small closed-lip smile on "Merhaba" that softens back to neutral by the end. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
A slight welcoming nod on "hoş geldiniz", then almost still. The eyes warm first, then a small closed-lip smile on "Merhaba" that softens back to neutral by the end. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### A01b-adiniz.mp4

**Söz:** “Sizi tanıyabilir miyiz? Adınız nedir?”

**Ne zaman:** Karşılamanın hemen ardından · **Süre:** 5 sn

**Oyunculuk:** Kibar, ilgili iki kısa soru. Sorgu gibi değil, tanışma gibi.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 5 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–3.9 s: speaks to the candidate. A very small tilt of the head on the first question. On "Adınız nedir?" the pen moves to the paper, ready to write. 3.9–5 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Sizi tanıyabilir miyiz? Adınız nedir?"

VOICE: a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher. Two polite questions, each rising naturally; short pause between them.

FACE: Friendly interest, eyes on the candidate. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
A very small tilt of the head on the first question. On "Adınız nedir?" the pen moves to the paper, ready to write. Friendly interest, eyes on the candidate. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### A02-siralama.mp4

**Söz:** “Teşekkür ederiz. Önce piyanodan sesler duyacaksınız, ardından bir ezgi ve ritimler gelecek.”

**Ne zaman:** Adını söyledikten sonra · **Süre:** 9 sn

**Oyunculuk:** Sırayı anlatır. Üç şey ayrı ayrı duyulur: sesler, ezgi, ritim.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 9 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–7.8 s: speaks to the candidate. On "piyanodan" the left hand opens slightly toward the right side of the frame, where the piano is, then rests again. 7.8–9 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Teşekkür ederiz. Önce piyanodan sesler duyacaksınız, ardından bir ezgi ve ritimler gelecek."

VOICE: a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher. Clear and orderly; short pauses after "Teşekkür ederiz" and "duyacaksınız"; the sentence closes downward.

FACE: Friendly and explanatory, eyes on the candidate, eyebrows still. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
On "piyanodan" the left hand opens slightly toward the right side of the frame, where the piano is, then rests again. Friendly and explanatory, eyes on the candidate, eyebrows still. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### A03-eser-haberi.mp4

**Söz:** “Son olarak hazırladığınız eseri dinleyeceğiz.”

**Ne zaman:** A02’nin ardından · **Süre:** 6 sn

**Oyunculuk:** Merakla değil, güven vererek: “hazırladığınız eser” onun için önemli.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 6 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–4.5 s: speaks to the candidate. Leans forward by two centimetres on "hazırladığınız eseri", then returns. 4.5–6 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Son olarak hazırladığınız eseri dinleyeceğiz."

VOICE: a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher. Even and reassuring; light emphasis on "hazırladığınız".

FACE: Interested and respectful, a trace of warmth around the eyes. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Leans forward by two centimetres on "hazırladığınız eseri", then returns. Interested and respectful, a trace of warmth around the eyes. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### A04-rahatla.mp4

**Söz:** “Acelemiz yok. Rahat bir duruş alın, hazır olduğunuzda başlayalım.”

**Ne zaman:** Sorulardan önce · **Süre:** 7 sn

**Oyunculuk:** Sakinleştirir. Kendi de yavaşlar ve nefes alır, aday onu taklit edebilir.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 7 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–5.9 s: speaks to the candidate. The shoulders sink slowly with a quiet, visible breath before "Rahat bir duruş alın". Hands stay on the table. 5.9–7 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Acelemiz yok. Rahat bir duruş alın, hazır olduğunuzda başlayalım."

VOICE: a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher. The slowest line of all; real pauses after "Acelemiz yok" and "duruş alın".

FACE: Soft eyes, the face visibly relaxes, a hint of a closed-lip smile that is gone by the end. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
The shoulders sink slowly with a quiet, visible breath before "Rahat bir duruş alın". Hands stay on the table. Soft eyes, the face visibly relaxes, a hint of a closed-lip smile that is gone by the end. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### A05-ezgiye-gecis.mp4

**Söz:** “Teşekkürler. Bir nefes alın lütfen, şimdi ezgiye geçiyoruz.”

**Ne zaman:** Tek seslerden sonra · **Süre:** 7 sn

**Oyunculuk:** Övgü yok, yalnız teşekkür. Cevap nasıl olursa olsun aynı söylenir.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 7 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–5.5 s: speaks to the candidate. Eyes stay on the candidate. A calm visible breath on "Bir nefes alın". 5.5–7 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Teşekkürler. Bir nefes alın lütfen, şimdi ezgiye geçiyoruz."

VOICE: a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher. "Teşekkürler" short and level; pause after it; "şimdi ezgiye geçiyoruz" simply informative.

FACE: Neutral and friendly. No proud or pleased look on "Teşekkürler". Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Eyes stay on the candidate. A calm visible breath on "Bir nefes alın". Neutral and friendly. No proud or pleased look on "Teşekkürler". Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### A06-esere-gecis.mp4

**Söz:** “Teşekkürler, işitme bölümünü tamamladık. Bize hangi eseri seslendireceksiniz?”

**Ne zaman:** Ritimlerden sonra · **Süre:** 8 sn

**Oyunculuk:** Zor bölüm kapandı, sıra adayın kendi müziğinde. Sorusu gerçekten merak ettiği için.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 8 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–6.8 s: speaks to the candidate. Leans slightly forward on "Bize hangi eseri seslendireceksiniz?" and holds eye contact. 6.8–8 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Teşekkürler, işitme bölümünü tamamladık. Bize hangi eseri seslendireceksiniz?"

VOICE: a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher. "Teşekkürler" short and level, not praise; pause after "tamamladık"; a natural question at the end.

FACE: Neutral on the first sentence; on the question the eyes open with genuine interest. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Leans slightly forward on "Bize hangi eseri seslendireceksiniz?" and holds eye contact. Neutral on the first sentence; on the question the eyes open with genuine interest. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### A07-esere-basla.mp4

**Söz:** “Teşekkürler. Hazır olduğunuzda başlayabilirsiniz.”

**Ne zaman:** Eserinin adını söyledikten sonra · **Süre:** 6 sn

**Oyunculuk:** Alanı adaya bırakır. Söyler ve bekler.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 6 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–4.8 s: speaks to the candidate. Does not write. Becomes completely still, giving the room to the candidate. 4.8–6 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Teşekkürler. Hazır olduğunuzda başlayabilirsiniz."

VOICE: a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher. Soft and slow; a full pause after "Teşekkürler".

FACE: Quiet encouragement in the eyes, no smile. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Does not write. Becomes completely still, giving the room to the candidate. Quiet encouragement in the eyes, no smile. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### A08-eser-yeterli.mp4

**Söz:** “Teşekkür ederiz, bu kadarı yeterli.”

**Ne zaman:** Eserin süresi dolunca · **Süre:** 5 sn

**Oyunculuk:** Eseri keser ama kırmaz. Gerçek sınavda da sık olur; kötü söylediğin anlamına gelmez.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 5 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–3.8 s: speaks to the candidate. The left hand lifts a few centimetres from the table, palm down, on "Teşekkür ederiz", and rests again. 3.8–5 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Teşekkür ederiz, bu kadarı yeterli."

VOICE: a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher. Polite and clear enough to be heard over singing, never sharp; "yeterli" closes gently.

FACE: Kind and matter-of-fact. No impatience, no disappointment, no pity. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
The left hand lifts a few centimetres from the table, palm down, on "Teşekkür ederiz", and rests again. Kind and matter-of-fact. No impatience, no disappointment, no pity. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### A09-eser-bitti.mp4

**Söz:** “Teşekkür ederiz.”

**Ne zaman:** Eserini kendin bitirince · **Süre:** 4 sn

**Oyunculuk:** Kısa, saygılı bir teşekkür. Beğeni ya da beğenmeme yok.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 4 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–2.4 s: speaks to the candidate. One small bow of the head, as musicians thank each other, then level again. 2.4–4 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Teşekkür ederiz."

VOICE: a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher. Short, warm, level.

FACE: Respectful and calm, eyes on the candidate. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
One small bow of the head, as musicians thank each other, then level again. Respectful and calm, eyes on the candidate. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### A10-kapanis.mp4

**Söz:** “Sınavınız tamamlandı. Katıldığınız için teşekkür ederiz, geçmiş olsun.”

**Ne zaman:** En sonda · **Süre:** 8 sn

**Oyunculuk:** Sınav bitti; gerginlik çözülür. En sıcak an burası.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 8 seconds.

CHARACTER: A fictional Turkish woman in her early fifties, an accomplished choir conductor and voice teacher. Short dark bob with some grey strands, thin round metal glasses, light natural make-up, navy blazer over a cream blouse, no jewellery except a plain wristwatch. Upright, open posture of someone who has stood in front of choirs for decades: relaxed shoulders, long neck, attentive eyes. She sits behind a plain light wooden table with a few sheets of paper in front of her.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Left hand flat on the table, right hand resting on the paper and loosely holding a pen.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–6.3 s: speaks to the candidate. Puts the pen down on the paper on "tamamlandı" and folds both hands on the table. 6.3–8 s: mouth closed. Ends looking at the candidate, hands folded, face friendly and calm. This is the last clip, so it does not return to the neutral pose.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Sınavınız tamamlandı. Katıldığınız için teşekkür ederiz, geçmiş olsun."

VOICE: a warm, slightly low female voice, clear Istanbul Turkish, unhurried, the calm of an experienced teacher. Relaxed and warm; pause before "geçmiş olsun", which is said kindly, the way Turkish teachers say it after an exam.

FACE: The face opens into a small, real smile on "geçmiş olsun" that settles back to a friendly neutral. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Puts the pen down on the paper on "tamamlandı" and folds both hands on the table. The face opens into a small, real smile on "geçmiş olsun" that settles back to a friendly neutral. Ends looking at the candidate, hands folded, face friendly and calm. This is the last clip, so it does not return to the neutral pose. Small, natural movements only, locked camera.
```

## Erkek: sessiz klipler

Konuşmadığı anlar ve araya giren küçük tepkiler. Çalarken tuşlara bakar; eller ve tuşlar sehpanın arkasında kalır.

### P-dinliyor.mp4

**Ne zaman:** Konuşmadığı ve çalmadığı bütün anlar · **Süre:** 10 sn, döngü

**Oyunculuk:** Seni dinliyor: nota sehpasının üstünden bakar, kıpırtısı az.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 10 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–4 s: holds the neutral pose, one slow breath, one blink. 4–7 s: the gaze lowers slightly to the music stand as he listens, then returns to the candidate. 7–10 s: one blink, neutral pose, still. Seamless loop: the first and the last frame are the same neutral pose.

FACE: Quiet concentration, soft eyes, relaxed jaw. The same friendly neutrality from start to end. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–4 s: holds the neutral pose, one slow breath, one blink. 4–7 s: the gaze lowers slightly to the music stand as he listens, then returns to the candidate. 7–10 s: one blink, neutral pose, still. Quiet concentration, soft eyes, relaxed jaw. The same friendly neutrality from start to end. Lips closed. Small, natural movements only, locked camera.
```

### P-caliyor.mp4

**Ne zaman:** Piyano duyulurken, her soruda · **Süre:** 5 sn

**Oyunculuk:** Tuşlara bakar, çalar, başını kaldırıp sırayı sana verir. Orta bölüm piyano sürdükçe uzar.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 5 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.8 s: neutral pose, then the eyes and the head lower toward the keys hidden behind the music stand. 0.8–3.6 s: keeps looking down at the keys and plays softly; only a slight, slow movement of the forearms and shoulders, no visible key strikes, no hands above the stand. 3.6–5 s: lifts the head, looks at the candidate again, neutral pose. Starts and ends in the same neutral pose.

FACE: Quiet concentration on the keyboard, soft forehead, lips closed. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–0.8 s: neutral pose, then the eyes and the head lower toward the keys hidden behind the music stand. 0.8–3.6 s: keeps looking down at the keys and plays softly; only a slight, slow movement of the forearms and shoulders, no visible key strikes, no hands above the stand. 3.6–5 s: lifts the head, looks at the candidate again, neutral pose. Quiet concentration on the keyboard, soft forehead, lips closed. Lips closed. Small, natural movements only, locked camera.
```

### P-sirayi-veriyor.mp4

**Ne zaman:** Piyano sustuğunda, sen söylemeden önce · **Süre:** 3 sn

**Oyunculuk:** Küçük bir baş işaretiyle sırayı sana verir.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 3 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.8 s: neutral pose. 0.8–2 s: one very small, slow inviting nod, meaning "your turn". 2–3 s: neutral pose. Starts and ends in the same neutral pose.

FACE: Friendly invitation in the eyes, mouth closed. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music. The single small nod is an invitation before the answer, not an approval.
```

Kısa istem:

```text
0–0.8 s: neutral pose. 0.8–2 s: one very small, slow inviting nod, meaning "your turn". 2–3 s: neutral pose. Friendly invitation in the eyes, mouth closed. Lips closed. Small, natural movements only, locked camera.
```

### P-nota-duzeltiyor.mp4

**Ne zaman:** Bölüm değişirken ya da uzun beklemede · **Süre:** 5 sn

**Oyunculuk:** Sehpadaki kâğıdı düzeltir.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 5 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–1 s: neutral pose. 1–3.5 s: one hand appears at the edge of the music stand and straightens a sheet of paper, the eyes follow the paper. 3.5–5 s: the hand disappears behind the stand, the eyes return to the candidate, neutral pose. Starts and ends in the same neutral pose.

FACE: Calm and routine. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–1 s: neutral pose. 1–3.5 s: one hand appears at the edge of the music stand and straightens a sheet of paper, the eyes follow the paper. 3.5–5 s: the hand disappears behind the stand, the eyes return to the candidate, neutral pose. Calm and routine. Lips closed. Small, natural movements only, locked camera.
```

### P-meslektasina-bakiyor.mp4

**Ne zaman:** Sözü ona bırakırken (5/8’lik ritimden sonra) · **Süre:** 4 sn

**Oyunculuk:** Karşılayan üyeye kısa bir bakış.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 4 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–1 s: neutral pose. 1–2.5 s: turns the eyes and slightly the head toward the left side of the frame, where his colleague sits, and holds the look for a moment. 2.5–4 s: returns to the candidate, neutral pose. Starts and ends in the same neutral pose.

FACE: Collegial and matter-of-fact. No smile, no secret signal, no comment on the candidate. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–1 s: neutral pose. 1–2.5 s: turns the eyes and slightly the head toward the left side of the frame, where his colleague sits, and holds the look for a moment. 2.5–4 s: returns to the candidate, neutral pose. Collegial and matter-of-fact. No smile, no secret signal, no comment on the candidate. Lips closed. Small, natural movements only, locked camera.
```

### P-eser-dinliyor.mp4

**Ne zaman:** Sen eserini söylerken, P-dinliyor ile dönüşümlü · **Süre:** 10 sn

**Oyunculuk:** Eserini dinler: başı hafif eğik, gözleri bir an aşağıda.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 10 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–2 s: neutral pose. 2–5 s: the head tilts by three degrees, the gaze rests on the music stand, listening. 5–8 s: the eyes return to the candidate, one slow blink. 8–10 s: head level, neutral pose. No movement in time with any music. Starts and ends in the same neutral pose.

FACE: Quiet, inward listening. Respectful and neutral. Does not speak, lips closed the whole time.

SOUND: silent.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
0–2 s: neutral pose. 2–5 s: the head tilts by three degrees, the gaze rests on the music stand, listening. 5–8 s: the eyes return to the candidate, one slow blink. 8–10 s: head level, neutral pose. No movement in time with any music. Quiet, inward listening. Respectful and neutral. Lips closed. Small, natural movements only, locked camera.
```

## Erkek: konuşmalar ve sorular

Sözler onaylı metinden, kelimesi kelimesine.

### P01-tek-ses.mp4

**Söz:** “Tek seslerle başlıyoruz. Ses bitince 'na' hecesiyle tekrarlayın lütfen.”

**Ne zaman:** İlk piyano sorusundan önce · **Süre:** 8 sn

**Oyunculuk:** Ne yapılacağını tek seferde, net anlatır.

**Okunuş:** “na” kısa ve açık “a” ile okunur; harf harf (“ne-a”) okunmaz.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 8 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–6.4 s: speaks to the candidate. Almost still. On "Ses bitince" one small tilt of the head toward the candidate. 6.4–8 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Tek seslerle başlıyoruz. Ses bitince 'na' hecesiyle tekrarlayın lütfen."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. Precise and calm; clear pause between the two sentences; "na" is said lightly, almost sung.

FACE: Focused and friendly, eyes on the candidate over the music stand. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Almost still. On "Ses bitince" one small tilt of the head toward the candidate. Focused and friendly, eyes on the candidate over the music stand. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### P02-ikincisi.mp4

**Söz:** “Şimdi ikinci ses.”

**Ne zaman:** İkinci tek sesten önce · **Süre:** 4 sn

**Oyunculuk:** Kısa bir geçiş. İlk cevaba yorum katmadan geçer.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 4 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–2.5 s: speaks to the candidate. Looks at the candidate while speaking, then the eyes begin to lower toward the keys and come back. 2.5–4 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Şimdi ikinci ses."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. Short and light, closing downward.

FACE: Unchanged, calm focus. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Looks at the candidate while speaking, then the eyes begin to lower toward the keys and come back. Unchanged, calm focus. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### P03-sonuncusu.mp4

**Söz:** “Ve son ses.”

**Ne zaman:** Üçüncü tek sesten önce · **Süre:** 4 sn

**Oyunculuk:** Bölümün bittiğini haber verir, rahatlatır.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 4 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–2.1 s: speaks to the candidate. A very small tilt of the head, then level. 2.1–4 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Ve son ses."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. Light, unhurried, closing downward.

FACE: Calm, a touch softer than before. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
A very small tilt of the head, then level. Calm, a touch softer than before. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### P04-tekrar.mp4

**Söz:** “Elbette, bir kez daha çalıyorum.”

**Ne zaman:** Tekrar istediğinde · **Süre:** 5 sn

**Oyunculuk:** Tekrar istemek normaldir: isteyerek, hemen kabul eder.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 5 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–3.6 s: speaks to the candidate. One small accepting nod on "Elbette", then still. 3.6–5 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Elbette, bir kez daha çalıyorum."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. "Elbette" warm and immediate; the rest relaxed.

FACE: Friendly and willing, a hint of warmth in the eyes. No sigh, no surprise. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
One small accepting nod on "Elbette", then still. Friendly and willing, a hint of warmth in the eyes. No sigh, no surprise. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### P05-ezgi.mp4

**Söz:** “Şimdi kısa bir ezgi çalacağım. Sonuna kadar dinleyin, ardından aynısını söyleyin lütfen.”

**Ne zaman:** Ezgiden önce · **Süre:** 9 sn

**Oyunculuk:** Asıl uyarı “sonuna kadar dinleyin”: aday erken başlamasın.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 9 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–7.6 s: speaks to the candidate. Almost still; a brief look down at the music stand after "çalacağım", then back. 7.6–9 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Şimdi kısa bir ezgi çalacağım. Sonuna kadar dinleyin, ardından aynısını söyleyin lütfen."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. Measured; light emphasis on "sonuna kadar"; pause before "ardından aynısını söyleyin lütfen".

FACE: Clear and attentive, slightly more serious on "Sonuna kadar dinleyin". Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Almost still; a brief look down at the music stand after "çalacağım", then back. Clear and attentive, slightly more serious on "Sonuna kadar dinleyin". Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### P06-ritim.mp4

**Söz:** “Şimdi bir ritim. Önce dinleyin, sonra alkışla aynısını yapın.”

**Ne zaman:** Düz ritimden önce · **Süre:** 7 sn

**Oyunculuk:** Kısa ve canlı; iş değişti, artık alkış var.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 7 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–5.7 s: speaks to the candidate. Straightens the back a little on "ritim". Does not clap and does not show hands. 5.7–7 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Şimdi bir ritim. Önce dinleyin, sonra alkışla aynısını yapın."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. A little brisker than the singing questions; clean pauses after "ritim" and "dinleyin".

FACE: Alert and friendly. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Straightens the back a little on "ritim". Does not clap and does not show hands. Alert and friendly. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### P07-aksak.mp4

**Söz:** “Bu ritim aksak, beş sekizlik. Önce dinleyin, sonra alkışla aynısını yapın.”

**Ne zaman:** 5/8’lik ritimden önce · **Süre:** 8 sn

**Oyunculuk:** “Aksak” korkutmasın: sıradan bir bilgi gibi söyler.

**Okunuş:** “aksak” ve “beş sekizlik” müzik terimi; düz ve net okunur.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 8 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–6.6 s: speaks to the candidate. Almost still. Does not count or beat time. 6.6–8 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Bu ritim aksak, beş sekizlik. Önce dinleyin, sonra alkışla aynısını yapın."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. Clear articulation of "beş sekizlik"; pause after it; the instruction relaxed.

FACE: Calm and matter-of-fact, no warning look. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Almost still. Does not count or beat time. Calm and matter-of-fact, no warning look. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### P08-ses-alistirmasi.mp4

**Söz:** “Şimdi kısa bir ses alıştırması yapacağız. Beş ses çıkıp ineceğiz, benden sonra tekrarlayın lütfen.”

**Ne zaman:** Ses genişliği bölümünden önce · **Süre:** 10 sn

**Oyunculuk:** Bir ses dersindeki gibi: birlikte yapıyoruz duygusu.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 10 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–8.3 s: speaks to the candidate. The head rises by a few degrees on "çıkıp" and lowers on "ineceğiz", very small. 8.3–10 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Şimdi kısa bir ses alıştırması yapacağız. Beş ses çıkıp ineceğiz, benden sonra tekrarlayın lütfen."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. Friendly teaching tone; pause after "yapacağız"; "benden sonra tekrarlayın" clear.

FACE: Encouraging and practical. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
The head rises by a few degrees on "çıkıp" and lowers on "ineceğiz", very small. Encouraging and practical. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### P09-yarim-ses.mp4

**Söz:** “Şimdi yarım ses yukarıdan.”

**Ne zaman:** Alıştırma yükselirken · **Süre:** 5 sn

**Oyunculuk:** Çalmaya ara vermeden söylenmiş küçük bir bilgi.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 5 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–3.2 s: speaks to the candidate. Eyes rise from the music stand to the candidate, then neutral. 3.2–5 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Şimdi yarım ses yukarıdan."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. Short, quiet, informative.

FACE: Calm focus, brief eye contact. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Eyes rise from the music stand to the candidate, then neutral. Calm focus, brief eye contact. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### P10-daha-pesten.mp4

**Söz:** “Eserinizin başını bir de daha pesten söyler misiniz? Rahat ettiğiniz yerden başlayabilirsiniz.”

**Ne zaman:** Eser biter bitmez · **Süre:** 9 sn

**Oyunculuk:** Rica eder. “Tiz geldi, olmadı” demek değildir; herkesten istenir.

**Okunuş:** “pesten” ince “e” ile: “pes-ten”.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 9 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–8 s: speaks to the candidate. Leans forward slightly on the question, returns on "Rahat ettiğiniz yerden başlayabilirsiniz". 8–9 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Eserinizin başını bir de daha pesten söyler misiniz? Rahat ettiğiniz yerden başlayabilirsiniz."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. A real, polite question rising on "misiniz"; pause; the second sentence soft and reassuring.

FACE: Friendly curiosity, open eyes, no concern. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Leans forward slightly on the question, returns on "Rahat ettiğiniz yerden başlayabilirsiniz". Friendly curiosity, open eyes, no concern. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

## Erkek: 2, 3 ve 4 ses soruları

Bunlar piyano kayıtların gelince gerekecek; şimdi üretme.

### P11-iki-ses.mp4

**Söz:** “Şimdi iki sesi birlikte çalacağım. Önce kalın olanı, sonra ince olanı söyleyin lütfen.”

**Ne zaman:** İki sesten önce (piyano kayıtları gelince) · **Süre:** 9 sn

**Oyunculuk:** Kuralı açık söyler: önce kalın ses.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 9 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–7.4 s: speaks to the candidate. Almost still; a slight lowering of the head on "kalın olanı". 7.4–9 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Şimdi iki sesi birlikte çalacağım. Önce kalın olanı, sonra ince olanı söyleyin lütfen."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. Measured; pause after "çalacağım"; light emphasis on "kalın" and "ince".

FACE: Clear and attentive. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Almost still; a slight lowering of the head on "kalın olanı". Clear and attentive. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### P12-uc-ses.mp4

**Söz:** “Şimdi üç ses. Yine kalından inceye doğru söyleyin lütfen.”

**Ne zaman:** Üç sesten önce (piyano kayıtları gelince) · **Süre:** 7 sn

**Oyunculuk:** Kısa hatırlatma, aynı kural.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 7 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–5.4 s: speaks to the candidate. Almost still. 5.4–7 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Şimdi üç ses. Yine kalından inceye doğru söyleyin lütfen."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. Short; pause after "üç ses"; "kalından inceye" smooth.

FACE: Calm focus. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Almost still. Calm focus. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```

### P13-dort-ses.mp4

**Söz:** “Son olarak dört ses. Aynı şekilde, kalından inceye doğru ilerleyeceğiz.”

**Ne zaman:** Dört sesten önce (piyano kayıtları gelince) · **Süre:** 8 sn

**Oyunculuk:** Son soru olduğunu duyurur; zor diye uyarmaz.

```text
Vertical 9:16 video, one single continuous shot, locked-off camera, no zoom, no cuts. Camera at the eye level of a standing candidate about two metres away. Waist-up framing, person centred within the middle 60% of the frame, eyes one third down from the top, table or piano edge two thirds down. Bright, plain conservatory exam room, plain light grey wall behind, nothing else visible, soft daylight from the left. Photorealistic, natural skin texture, normal human blinking and breathing. Length 8 seconds.

CHARACTER: A fictional Turkish man in his late thirties, an accomplished pianist and ear-training teacher. Short dark hair, neatly trimmed beard, burgundy knit sweater over a white shirt collar, no jewellery. Quiet concentration of a chamber musician: still upper body, soft shoulders, focused and kind eyes. He sits behind a black upright piano that faces the camera; a music stand with two sheets of paper stands in front of his chest and hides his hands and the keys completely.

NEUTRAL POSE: seated upright, shoulders relaxed, head level, looking over the music stand straight into the lens as if into the candidate's eyes, mouth closed, face calm and friendly without a smile. Both hands out of sight behind the music stand.

ACTION: 0–0.6 s: neutral pose, mouth closed. 0.6–6.4 s: speaks to the candidate. Almost still, one blink. 6.4–8 s: mouth closed, returns to the neutral pose and holds it.

DIALOGUE, spoken once in natural Turkish, exactly these words: "Son olarak dört ses. Aynı şekilde, kalından inceye doğru ilerleyeceğiz."

VOICE: a calm, medium-low male voice, clear Istanbul Turkish, short and precise sentences, gentle tone. Relaxed, closing downward.

FACE: Calm and friendly. Accurate lip movement for Turkish.

SOUND: only the voice, close and clean, no music, no piano, no other speech.

Avoid: nodding or shaking the head in judgement, raised eyebrows, frowning, wincing, big smile, laughing, thumbs up, looking away for long, waving hands, moving to a beat, extra fingers, visible piano keys, change of face, clothes, light or background, text, subtitles, logo, music.
```

Kısa istem:

```text
Almost still, one blink. Calm and friendly. Starts and ends still, mouth closed. Small, natural movements only, locked camera.
```
