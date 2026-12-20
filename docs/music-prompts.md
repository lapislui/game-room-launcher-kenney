# Music prompts for Google Flow Music

Paste each prompt into Flow Music as it is. One prompt makes one track. Generate 2–3 takes of each and keep the best.

> **Licence check first.** The project rule is CC0 assets only. Flow Music output isn't CC0: Google says it doesn't claim ownership of what you make, but its terms are unclear on commercial use (especially on the free plan), and every track carries Google's SynthID watermark. If these go into the game, Keval has to decide to allow them. Then credit them in `CREDITS.md` ("Music made by Keval with Google Flow Music") instead of the CC0 line, and keep the free-plan question in mind if the launcher is ever sold.

## How the game uses music

- `scripts/audio/soundscape.gd` plays one track, then 20–50 s of quiet, then another track picked by time of day (`day`, `evening` and `night` in `TRACKS`).
- Music sits under ambient sound: birds, crickets, waves, wind and rain. So every track is calm, instrumental, with no big drops and no vocals.
- The current tracks are 70–99 s long and end cleanly (no hard loop), because a gap follows.
- Files go in `assets/music/` as `.ogg`. Flow Music exports MP3 or WAV, so convert with `ffmpeg -i in.wav -c:a libvorbis -q:a 5 out.ogg`.

## Rules baked into every prompt

Instrumental only, soft and steady dynamics, a gentle fade-out ending, no artist or game names, and an exact length and BPM.

---

## A. Time-of-day tracks (drop-in: the code already plays these)

### 1. `day_1.ogg` (morning on the island)
```
Cozy acoustic island morning music, warm and hopeful. Fingerpicked nylon-string guitar leads a simple, singable melody, with soft marimba, light shaker, a warm upright bass and a little glockenspiel sparkle on top. Relaxed 92 BPM, C major, sunny and unhurried, like waking up and opening the front door onto the sea. Gentle steady dynamics, nothing loud or sudden. Starts softly, settles into the melody, ends with a slow fade-out. About 90 seconds. Instrumental only, no vocals.
```

### 2. `day_2.ogg` (midday in the garden)
```
Light, playful lo-fi acoustic background music for a sunny garden at midday. Ukulele and soft electric piano trade a bouncy little tune over brushed drums, warm bass and a hand clap on the offbeat, with a touch of vinyl warmth. 98 BPM, F major, cheerful and easygoing, never busy. Steady medium-soft volume throughout, no drops, no build-ups. Ends with the instruments thinning out to a soft fade. About 85 seconds. Instrumental only, no vocals.
```

### 3. `day_3.ogg` (breezy afternoon, new)
```
Breezy afternoon island music with a calm, wandering feel. Steel-pan melody over soft acoustic guitar strums, a round warm bass, light bongos and airy pad chords, like a walk along the beach road. 88 BPM, G major, relaxed and sunny with a hint of daydreaming. Even, gentle dynamics, no percussion fills or crashes. Ends on a held chord that fades away. About 90 seconds. Instrumental only, no vocals.
```

### 4. `evening.ogg` (golden hour)
```
Warm golden-hour evening music, nostalgic and peaceful. Soft Rhodes electric piano chords, a slow mellow nylon guitar melody, a warm bass and very light brushed drums, with a faint string pad swelling underneath. 76 BPM, D major with gentle minor-seventh colours, the feeling of the sun going down over the sea and the street lamps flickering on. Steady, soft and intimate, no build-ups. Ends with the piano alone and a slow fade. About 95 seconds. Instrumental only, no vocals.
```

### 5. `evening_2.ogg` (lights coming on in town, new)
```
Mellow lo-fi jazz hop for a small seaside town at dusk. Muted trumpet melody, dusty soft piano chords, a lazy boom-bap beat played very quietly, warm upright bass and a little vinyl crackle. 80 BPM, B-flat major, cozy and unhurried like neon signs and warm shop windows. Soft and even throughout, nothing sharp or loud. Ends with the beat dropping out and the piano fading. About 90 seconds. Instrumental only, no vocals.
```

### 6. `night.ogg` (starry night)
```
Very calm night-time ambient music for a quiet island under the stars. Slow felt piano playing sparse, gentle notes, a soft warm synth pad, a faint music-box melody far in the background and the softest low drone. Around 60 BPM, A minor moving to C major, peaceful, safe and sleepy, never dark or scary. Very soft, even dynamics, lots of space between notes. Ends with a single held note fading to silence. About 100 seconds. Instrumental only, no vocals.
```

### 7. `night_2.ogg` (late night, new)
```
Dreamy late-night chillwave for a cozy room at midnight. Washed-out warm synth pads, a slow soft arpeggio, a gentle round bass and a very quiet, slow, muffled beat, like neon light glowing on a bedroom wall while the sea breathes outside. 70 BPM, E-flat major, soft, hazy and calm. No sudden sounds, no drops. Ends with the beat fading out and the pad dissolving. About 100 seconds. Instrumental only, no vocals.
```

**Code change for 3, 5 and 7** (a one-liner in `soundscape.gd`):
`"day": ["day_1", "day_2", "day_3"], "evening": ["evening", "evening_2"], "night": ["night", "night_2"]`

---

## B. Tracks for places and moments (each needs a small code hook)

### 8. `title_theme.ogg` (title screen, loops)
```
Inviting main-menu theme for a cozy game about a gamer's room on a small island. Warm synthwave pads and a soft arpeggio blended with a fingerpicked acoustic guitar melody, light electronic drums at low volume, warm bass. 90 BPM, C major, welcoming, a little nostalgic, a mix of neon bedroom and sunny seaside. Steady, loopable groove with no intro build and no ending: the last bar leads smoothly back into the first. About 60 seconds. Instrumental only, no vocals.
```

### 9. `game_room.ogg` (indoors in the game room, quieter than outside)
```
Chill neon synthwave background music for a gamer's room glowing with RGB lights. Smooth analog synth pads, a soft plucky arpeggio, warm sub bass and a relaxed, quiet drum machine groove, with a gentle lead synth melody that comes and goes. 85 BPM, F minor moving to A-flat major, cool, focused and comfortable, never intense. Even, low-key dynamics so talking or menu sounds sit on top. Ends with the arpeggio fading out. About 90 seconds. Instrumental only, no vocals.
```

### 10. `boombox.ogg` (the bedroom radio, replaces the code-made chiptune)
```
Upbeat, fun chiptune pop for a bedroom boombox. Bright square-wave lead melody, bubbly 8-bit arpeggios, a punchy but small drum kit and a bouncy bass, with a warm modern synth pad underneath so it isn't harsh. 120 BPM, G major, happy and catchy like an old handheld game. Bright but not loud, no harsh high notes. Seamless loop: the last bar leads straight back into the first. About 60 seconds. Instrumental only, no vocals.
```

### 11. `car_radio.ogg` (driving the car to town)
```
Sunny driving music for a coastal road in a sports car. Retro synth-pop groove with a clean funky electric guitar, warm synth bass, steady upbeat drums and a bright, simple synth lead, like windows down by the sea. 110 BPM, A major, carefree and positive, steady energy without big drops. Seamless loop: the end flows back into the start. About 90 seconds. Instrumental only, no vocals.
```

### 12. `town.ogg` (walking in town, daytime)
```
Cozy seaside-town market music. Accordion and mandolin share a light, friendly melody over soft acoustic guitar, a gentle upright bass and a little tambourine, warm and welcoming like shops with their doors open. 100 BPM, D major, cheerful and relaxed, never loud. Even dynamics throughout. Ends with a soft final chord and fade. About 80 seconds. Instrumental only, no vocals.
```

### 13. `dream_tidy.ogg` (sting when H tidies everything up)
```
Short magical dream sting: a soft harp glissando rising into shimmering bell tones and a warm airy synth pad, like things floating gently back into place. Slow and floaty, C major, wonder and calm. Starts softly, blooms, then fades to silence. About 8 seconds. Instrumental only, no vocals.
```

### 14. `wake_up.ogg` (sting when you wake from the bed at 7:00)
```
Short gentle wake-up sting: a soft music-box melody of four rising notes, a warm acoustic guitar chord and light birdsong-like flute trills, bright and fresh like morning sun through a window. G major, calm and happy. Ends with a soft ring-out. About 6 seconds. Instrumental only, no vocals.
```

---

## Checklist once a track is made

1. Listen at low volume with the game's ambience: it should sit under the birds and waves, not on top of them.
2. Trim silence at the start; give it a clean fade at the end (except the loop tracks 8–11).
3. Convert to `.ogg`, name it exactly as above, and put it in `assets/music/`.
4. Section A tracks need nothing else (3, 5 and 7 need the one-line `TRACKS` change). Section B tracks need their hook in code.
5. Update `CREDITS.md` and the README's "Music and sound" section.
