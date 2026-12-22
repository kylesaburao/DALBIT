# Relay-01 I • Live-only 16-bar audition

Use the blank Relay-01-I-Test.als. Work in Arrangement View, 140 BPM, 4/4. Loop from 1.1.1 to 17.1.1 exclusive. Use eight stereo audio tracks, each routed to Main, pan center, sends off. Main 0 dB. No MIDI clips, prior stems, external synthesis, reference audio, microphone or master processing. Keep all earlier sets intact.

## Source and device sheet

Search Live's Core Library for the exact filenames. All paths below start at /Applications/Ableton Live 12 Trial.app/Contents/App-Resources/Core Library/Samples/. Leave the library files in place. Start devices from default. HP and LP mean 12 dB per octave high-pass and low-pass in EQ Eight, Q 0.71, other bands off. Faders are starting values for this new mix.

| Track | Relative stock source | Fader | Devices in order |
|---|---|---:|---|
| 1 Kick | One Shots/Drums/Kick/Kick Rerubbed Punch.wav | −10 dB | Saturator, Analog Clip, Drive +2.5 dB, Output −2.5 dB, 100% wet |
| 2 Low | One Shots/Instrument/Bass/Bass Slide F1.wav | −15 dB | Saturator, Analog Clip, +4 dB drive, −4 dB output, 100% wet → EQ Eight HP 30 Hz, LP 420 Hz → Compressor, sidechain from Kick Post FX, ratio 4:1, attack 1 ms, release 95 ms, threshold −22 dB initially, makeup off. Aim for 3–5 dB reduction on kicks under long notes. |
| 3 Break | Loops/Drums/Full/Break Funk Chop 115 bpm.wav | −12 dB | EQ Eight HP 165 Hz → Drum Buss, Soft, Drive 12%, Crunch 7%, Boom 0%, Damp 10 kHz, Dry/Wet 55% |
| 4 Room | Loops/Drums/Full/Garage Room 135 bpm.wav | −16 dB | EQ Eight HP 320 Hz. Keep the sampled room sound. |
| 5 Ride | Loops/Drums/Top/Ride 140 bpm.wav | −20 dB | EQ Eight HP 1.8 kHz |
| 6 Call | One Shots/Stab/Stab Dub Direction Gmin.wav | −11 dB | EQ Eight HP 220 Hz → Auto Filter low-pass 12 dB, resonance 13% → Delay linked sync 3/16, feedback 24%, Dry/Wet 0% initially |
| 7 Breath | One Shots/Vocal/Vocal Chant Breath.wav | −18 dB | EQ Eight HP 550 Hz, LP 10 kHz. No echo. |
| 8 Roll | One Shots/Drums/Snare/Snare Roll Taka Natural.wav | −16 dB | EQ Eight HP 240 Hz → Auto Filter low-pass 12 dB, resonance 10% |

## Build the clips

Positions use bar.beat.sixteenth. A bar range includes both listed bars. For one-shots use Warp off, Loop off, clip gain 0 dB unless noted, transpose 0 unless noted. Trim in Arrangement. Use short 3–6 ms fades at cuts, keeping the attack intact. Only the main break needs warping. Preserve the source timing inside each slice.

1. **Kick.** Start at 1.1.1. Trim to one beat and duplicate on all four beats of bars 1–9 and 13–16. Remove 4.4.1 and 16.4.1. No kick in bars 10–12. There are 50 hits.
2. **Low.** Pitch −1 semitone as the sustained opening of this particular sample measures near 46 Hz. Trim to an eighth note, with a 7 ms attack fade and 22 ms tail. Place at 1.1.3, 1.2.3, 1.3.3 and 1.4.3. In bar 2 use 2.1.3, 2.2.3 and one longer hit from 2.3.3 to 3.1.1. Duplicate this pair across bars 1–8 and 13–16. Shorten the long hit at 4.4.1 and 16.4.1. In bar 9 keep only 9.1.3 and 9.2.3. No low clips in 10–12. The last two beats of 9 let the kick stand alone.
3. **Break.** Warp in Beats mode. Set the first downbeat to 1.1.1, source tempo 115 BPM and end at 3.1.1, exactly two bars. Preserve Transients. No groove quantization. Repeat in bars 1–12, cutting at 12.4.1. At bar 13 start with the source's second bar, then its first bar at 14. Repeat that reversed bar order at 15–16. Cut at 16.4.1. Raise clip gain 1.5 dB only during 10–11 as the bass disappears.
4. **Room.** With Warp off, take just 0.75–0.88 seconds from the source audio. This is the rattling pickup before its next kick. Place the slice at 2.3.3, 4.3.3, 6.3.3, 8.3.3, 13.2.3, 13.4.3, 14.3.3 and 16.3.3. For the pair at bar 13 pitch the second slice down 3 semitones and reduce that clip by 3 dB.
5. **Ride.** The file is eight bars at 140. Leave Warp off. Use its first four bars from 5.1.1 to 9.1.1. Use its last three bars from 14.1.1, trimming at 16.4.1. No ride in 13. Keep the return dry and heavy.
6. **Call.** Transpose −2 semitones from G minor toward F minor. Cut a short version of the attack, one sixteenth long, and a second version two sixteenths long. Use a 10 ms fade-out. Short placements at 1.1.4, 1.3.4, 3.1.4, 5.1.4, 5.3.4, 7.1.4, 8.1.2, 8.2.1, 8.2.4, 8.3.3, 8.4.2 and 15.1.4. Longer placements at 2.1.2, 4.1.2, 6.1.2 and 16.1.2. Let 9.1.1 ring for two beats including its recorded tail. No other stabs in bars 9–14. The first two bars after the drop belong to the bass and room hits.
7. **Breath.** Use only the opening 0.19 seconds. Place at 2.4.3, 6.4.3, 10.2.3 and 15.4.3. Reverse the 10.2.3 copy in Live so it leads into beat 3. Keep it clearly separate from the stab.
8. **Roll.** Use the natural roll's first beat or its full 350 ms, whichever ends first. Place on each beat of bar 10. In bar 11 repeat every eighth with each clip trimmed to that length. In bar 12 repeat every sixteenth for beats 1–3 only. Lower every second clip by 3 dB. Keep 12.4.1 to 13.1.1 clear of dry hits. Use the original roll texture within each clip.

## Perform two moves inside Live

- **Call.** Ride Auto Filter from 2.8 kHz at 1.1.1 toward 6.2 kHz by 8.4.1. Open to 8 kHz at 9.1.1, then pull back to 1.4 kHz at 10.1.1. Reset to 3.8 kHz at 15.1.1. Raise Delay Dry/Wet from 0% at 8.3.1 to 23% at 9.1.1, then down to 0% at 10.3.1. Leave it dry afterward.
- **Roll.** Open the filter from 1.6 kHz at 10.1.1 through 3.8 kHz at 11.1.1 to 7 kHz at 12.3.1. Pull it down to 2.2 kHz by 12.4.1 and cut the roll. Aim for a performed sweep. Do not quantize the source break or apply swing across the set.

## Check and export

Listen first to Kick, Low and Break together. Keep the kick as the strongest transient. Check the room and breath replies can be distinguished without covering it. If the full mix peaks above −3 dBFS, lower all eight track faders equally. If the snare buildup overwhelms the kick return, lower Roll by 2 dB. Do not normalize or master. These starting levels are unrendered.

Save Relay-01-I-Test.als. Export Relay-01-I-Test.wav from Main, start 1.1.1, length 16.0.0, stereo PCM WAV 44.1 kHz 24-bit. Normalize off, Render as Loop off, no dither. Expect 27.429 seconds. Return the two paths and any deviations. Compare against G and H at matched loudness, especially 13.71–20.57 s and the next two bars. Hold at 16 bars for the user's decision.
