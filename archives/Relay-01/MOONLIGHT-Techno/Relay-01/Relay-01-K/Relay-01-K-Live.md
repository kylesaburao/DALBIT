# Relay-01 K • Live build for a 16-bar audition

Use the staged Relay-01-K-Test.als in the Relay-01 Project. Stay in Arrangement View at 148 BPM, 4/4. Set the Arrangement loop from 1.1.1 to 17.1.1 exclusive. Keep the old sets closed. Use eight audio tracks total (reuse the two empty audio tracks). No MIDI, vocals, breath, choir, room-crowd samples, G stems, reference clips, full drum loops or master processing.

## Sounds and starting levels

The two original mono 24-bit source WAVs sit beside this sheet in /Users/kyle/Downloads/MOONLIGHT-Techno/Relay-01/Relay-01-K/. Each is exactly two bars to sample precision, with no kick, cymbal or spatial processing. The other six are installed stock one-shots. Find those by filename under Core Library/Samples/One Shots/Drums/. No external DJ audio.

| Track | Source | Fader | Pan |
|---|---|---:|---|
| 1 Drive | Kick/Kick DM Distorted.wav | −12 dB | center |
| 2 Low | K-Low-148.wav | −16 dB | center |
| 3 Steel | K-Steel-148.wav | −13 dB | center |
| 4 Skin | Tom/Tom 909 Lo 3.wav | −16 dB | 10L |
| 5 Hat | Hihat/Hihat Open 909.aif | −17 dB | 8R |
| 6 Ride | Ride/Ride 909.aif | −18 dB | 8R |
| 7 Tick | Hihat/Hihat Closed 909.aif | −22 dB | 15L |
| 8 Iron | FX Hit/FX Metallic Charred.wav | −16 dB | 16R |

All tracks to Main, Main at unity. Sends off. Warp, clip loop and global groove off. Clip gain 0 dB and transpose 0 unless noted. Use a fixed 1/16 grid. All numbers such as 8.4.1 are bar.beat.sixteenth. Ranges of bars are inclusive. Duplicate a time selection including its empty space. On cut one-shots, retain the original attack with a 0–0.3 ms entry fade and fade the cut tail. Do not stretch a one-shot across the gaps. If a pitch shift changes clip length, retrim the end.

## First make the low end work

**1 Drive.** Cut one quarter note from the very start of the distorted kick (405.4 ms), 16 ms tail fade. Repeat on all four beats throughout. Delete only 8.4.1 and 12.4.1. There should be 62 hits. EQ Eight high-pass 28 Hz, 12 dB/oct, Q 0.71 → Drum Buss Hard, Drive 8%, Crunch 4%, Damp 9 kHz, Boom 0, Transients +0.12, Comp off, Dry/Wet 45%. The sustained body should reach into the next offbeat. Do not gate it to a click.

**2 Low.** Place the two-bar source at 1.1.1. Duplicate at odd-numbered bars 3, 5, 7, 9, 11, 13 and 15. Trim to the grid if required. In bars 5–6 and 13–14 swap the two halves by cutting at the bar line and moving the second bar first. Avoid overlap. Apply 3 ms fades at new cuts. Delete 8.4.1–9.1.1 and 12.3.1–13.1.1. Fade the last 30 ms before these gaps. Keep the kick on 12.3.1.

Use EQ Eight HP 33 Hz, LP 750 Hz → Saturator Analog Clip, Drive +3 dB, Output −3 dB, Dry/Wet 75% → Compressor, sidechain on, Audio From Drive Post FX, sidechain EQ off, ratio 4:1, attack 1 ms, release 85 ms, makeup off. Start threshold at −14 dB. Adjust for about 3–5 dB reduction on the beat, recovering between hits. Check tracks 1 and 2 together. If they obscure each other, pull Low down 2 dB before changing anything else.

## Make the riff change shape in Live

**3 Steel.** The source has a spaced call in its first bar (A) and a tighter answer in its second (B). Place at 1.1.1 and split at 2.1.1. Use these one-bar audio clips in order. A dash means leave the track empty for the bar.

| Live bars | Steel clips |
|---|---|
| 1–4 | A, B, A, — |
| 5–8 | B, A, B, B |
| 9–12 | —, A, B, edited roll below |
| 13–16 | —, B, A, B |

Cut the last beat of bar 16. Use the first beat of B from 11.1.1–11.2.1 as the source for bar 12. Place that beat once at 12.1.1, then the first eighth of the same beat twice across beat 2. Its opening sixteenth is a rest. For beat 3 use **only the sounding second sixteenth** of that source beat and repeat it four times, with clip gains 0, −3, −1, −4 dB. At beat 4 stop the dry signal. Give chops 2–4 ms tail fades. Keep the original longer riff playing across the missing kick at 8.4.1.

Chain EQ Eight HP 190 Hz → Saturator Analog Clip, Drive +4 dB, Output −4 dB, 55% wet → Auto Filter low-pass 12 dB, resonance 17% → Delay linked sync 3/16, feedback 22%, Dry/Wet 0%. Leave all other controls at default. Draw the following lanes **after** finishing clip edits to avoid duplicated automation. Linear between points.

| Position | Cutoff | Delay wet |
|---|---:|---:|
| 1.1.1 | 2.6 kHz | 3% |
| 4.1.1 | 4.6 kHz | 3% |
| 5.1.1 | 2.1 kHz | 2% |
| 8.3.1 | 6.2 kHz | 4% |
| 8.4.1 | 6.8 kHz | 26% |
| 9.2.1 | 2.0 kHz | 0% |
| 10.1.1 | 2.0 kHz | 3% |
| 11.1.1 | 3.8 kHz | 8% |
| 12.3.1 | 6.5 kHz | 15% |
| 12.4.1 | 1.7 kHz | 7% |
| 13.1.1 | 1.7 kHz | 0% |
| 14.1.1 | 4.8 kHz | 3% |
| 16.4.1 | 2.6 kHz | 3% |

## Moving percussion over a fixed clock

**4 Skin.** Short, dry low answers from Tom 909 Lo 3. Cut to one sixteenth, 15 ms exit fade. EQ Eight HP 100 Hz, LP 2.4 kHz. Make two patterns, each a bar. For pattern A place hits at 1.1.4, 1.2.3, 1.3.4, 1.4.2 with respective clip gains 0, −4, −1, −4 dB. Pattern B at 2.1.3, 2.2.4, 2.3.2, 2.4.3 with gains −3, 0, −4, −1 dB. Transpose only the second and fourth B hits −3 semitones. Duplicate in groups of four bars: ABAB / BAAB / ABBA / BABA. Remove any hits on beat 4 of bars 8 and 12. Retain the first tom answer in bar 13.

**5 Hat and 6 Ride.** Use one or the other on the straight eighth offbeats. Hat length one sixteenth, exit fade 18 ms, EQ Eight HP 2.8 kHz. Ride length one eighth, tail fade 45 ms, EQ Eight HP 2 kHz. Make a bar of four hits at beat positions 1.3, 2.3, 3.3 and 4.3 (e.g. 1.1.3, 1.2.3, 1.3.3, 1.4.3). Hat gains 0, −2, 0, −2 dB. Ride gains −2, 0, −2, 0 dB. Hats only in bars 1–4, 9–11, 13 and 16. Ride only in bars 5–8 and 14–15. Omit 8.4.3. Leave bar 12 clear of both. Keep 13.1.3 and 16.4.3. Check 36 hats and 23 rides. No swing, offset or layered ride loop.

**7 Tick.** Closed hat, one sixteenth long, exit fade 12 ms, EQ Eight HP 4 kHz. Place at the second and fourth sixteenths of each beat, never on the open cymbal. Use a one-bar pattern with gains −6, 0, −4, −2, −6, 0, −4, −2 dB in order. Make a second pattern by swapping each pair's gains. Use the first pattern in bars 1–2, 5–6, 10–11 and 14. Use the second in 3–4, 7–8, 12 and 15–16. Omit all ticks in 9 and 13 and on beat 4 of bars 8 and 12. Change accents, never slide the grid.

**8 Iron.** Use the stock metallic hit, independent of Steel. Trim to two beats with a 55 ms exit fade. EQ Eight HP 440 Hz, LP 7.5 kHz → Reverb decay 0.65 s, predelay 14 ms, Dry/Wet 17%. Place at 2.4.1, 4.3.1, 6.4.1, 8.4.1, 9.4.1, 11.3.1, 13.3.1 and 15.4.1. At 4.3.1 and 13.3.1 transpose −5 semitones. At 8.4.1 shorten to one beat. Leave 12.4.1 clear of every new hit. No clap on beats 2 and 4, no voice, no breath track.

## Export and hold

Check at a sensible monitor level. Keep the kick dominant, with a clear bass rebound and the rasp audible even when the low end cuts. If Main exceeds −3 dBFS peak, reduce all eight faders equally. Do not normalize or master. These are unrendered starting levels.

Save only Relay-01-K-Test.als. Export Relay-01-K-Test.wav from Main, 1.1.1 for 16.0.0, ending 17.1.1 exclusive. Stereo 44.1 kHz 24-bit PCM WAV, Normalize off, Render as Loop off, Dither None. Expect 25.946 seconds. Return the set and WAV paths for a timing, balance, energy and seam check against G, J and both reference sets. Hold at 16 bars pending user judgment.

The two local source WAVs were synthesized for Relay. No sample was taken from any DJ set. The other sources are from Ableton's installed Core Library. Keep this test local and within the applicable Live license.
