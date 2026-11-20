# Brief 76: coordinated, punchy laser patterns

## The user's request (2026-11-16)

"More interesting and coordinated laser firing patterns in ECLIPSE and HANMADANG stadium. Even now it still sorta feels
like a visual mess and there isn't enough variety or laser firing flashing. In particular, there is currently laser
patterns which are just fans moving side to side without flashing and it's quite boring. I would like more laser
patterns which look more coordinated throughout the entire venue so it looks more interesting and cleaner."

"Increase the flash rate"

"I also want the lasers to be more punchy and bright"

## Owner

Interviewed by the interviewer session for the director (k-bbq-roblox-4e). Area: the laser engine on both venues
(`studio/club/client/Show/Laser/`: LaserScore's menus, LaserNames, the fan, group and venue shapes, LaserFrame,
LaserDraw and LaserFan's looks; `Kit.LaserEngine`, `Kit.LaserTracks`), the flash limit (brief 55 items 6, 7 and 23:
FlashGuard and the lamps' gates) and the compiled show plans. No current builder owns it; the director picks one.

**Required procedure:** this changes ECLIPSE's and Hanmadang's repertoire, so follow
[the movement-data update procedure](../detail-notes/45-precomputed-shows/README.md#stage-and-fixture-changes-required-update-procedure)
before delivery: the exported show plans and generated movement data must agree with the engine.

## What exists

- The score (`LaserScore`) gives each bar a phase (between, intro, calm, rest, main, build, drop) and walks a menu of
  shapes per phase and genre. Main's EDM menu is mostly fan-level shapes (Sweep, Ripple, HeightWave, Roll), and intro
  and calm use SlowFan: each laser moves its own 5-beam fan independently, lit throughout. A drop plays a hero shape
  plus an accent layer on up to a quarter of the lasers, from a different menu.
- Flashes: each emitter (laser or lamp) flashes at most once per 0.1 s (brief 55 items 6, 7, 23). REDUCE MOTION shows no
  flashes. Beam caps: ECLIPSE 24, the stadium 40.

## The user's answers (2026-11-16)

1. **Fan moves:** "Keep, but synced and chopped (Rec)". Every fan-level shape becomes venue-wide: all lasers move
   together, mirrored left and right, or in a wave rolling round the room (each shape picks one of the three per
   stretch, keyed as the score's picks are). Their beams fire on the beat (a short burst on, off between) instead of
   staying lit while they sweep, in every phase but intro and calm (item 2).
2. **Firing by section energy:** "By section energy (Rec)". Intro and calm: smooth, steady beams. Main: beams fire on
   every beat or half-beat. Build: the firing speeds up bar by bar through the build. Drop: rapid bursts up to the flash
   limit (item 5), with full-room hits on the downbeats.
3. **New coordinated patterns:** "Room chase, Call and response, Beat snaps, Strobe lattice", each a new shape:
   - **Room chase:** one beam fires laser by laser round the whole venue in beat time, a ring of light running round
     the room, then doubling and reversing.
   - **Call and response:** the left half fires, the right half answers, then everything hits together, in bar phrases
     (left and right as seen from the stage's front, mirrored about the venue's axis).
   - **Beat snaps:** no sweeping: every laser snaps to a new still shape on each beat (a fan, a cross, a star, a sheet),
     like frames of a sequence.
   - **Strobe lattice:** crossing sheets of beams over the crowd that flash together.
4. **Cleaner:** "Accent in the same family" (against the rec of one shape at a time). The drop keeps its second accent
   layer, but the accent is the same kind of shape as the hero, in sync with it, so they read as one picture. The
   accent menus are rebuilt per hero accordingly.
5. **Flash rate:** "20 a second per laser (Rec)". Each laser may flash at most once per 0.05 s (a strict gap, as brief 55
   item 23 reads its 10).
6. **Placement of the new patterns:** "By energy (Rec)". Room chase in main sections and builds (speeding up through a
   build); call and response in main; beat snaps in main and drops; the strobe lattice only at a drop's peak moments
   (where the score's peak burst plays today). Both venues, both genres.
7. **Hits:** "White hits on downbeats (Rec)". Only drops have white hits, now on every downbeat and on the strobe
   lattice; the rest keeps the track's two colours.
8. **Lights too:** "Lasers and lights" (against the rec of lasers only). The per-emitter limit rises to 20 a second for
   every laser and every lamp (moving heads, strobes, pars, the ring LEDs: everything brief 55 item 7 covers).
9. **Punch:** "Brighter, snappier, a touch thicker (Rec)". Beams more solid and brighter at every energy level (lower
   LaserT, higher LaserBrightness, through Kit, never Lighting or Bloom); fired beams snap fully on and cut off with no
   fade; each downbeat hit flares briefly brighter and about 1.5 times thicker before settling. Calm sections take the
   brightness but keep their smooth fades. Palette and Lighting are unchanged.

Round 2 (2026-11-16, the user: "Interview me on more laser firing patterns"):

14. **Eight more patterns:** "Stack-up, Wipe, Shockwave, Pinwheel" and "Lightning zig-zag, Waterfall, Kaleidoscope,
    Starfield", each a new shape (Kaleidoscope a sync mode):
    - **Stack-up:** in a build, lasers join one by one on each beat until the whole room is firing, then the blackout
      for the drop (the build's dark last beat).
    - **Wipe:** a sheet of beams wipes across the venue from one side to the other on each bar, then back.
    - **Shockwave:** on a drop's downbeat, a ring of beams bursts outward from the room's centre, opening like a wave.
    - **Pinwheel:** beams from every laser meet at the stage and rotate round it like a wheel, stepping on each beat.
    - **Lightning zig-zag:** one bright beam jumps across the room laser to laser in a zig-zag on sixteenth notes
      (within the 20-a-second gap per laser).
    - **Waterfall:** each laser's beams cascade from high to low in turn, round the room.
    - **Kaleidoscope:** a fourth sync mode beside item 1's together, mirrored and wave: every move happens in four
      quarters of the room at once, four-way symmetric.
    - **Starfield:** single beams flick on and off in a fixed sparkling order across the whole room, calm but alive.
15. **Their placement:** "By energy (as described) (Rec)". Stack-up in builds; Shockwave on drop downbeats; Starfield in
    breakdowns and calm sections (the one flickering calm look, an exception to item 2's steady calm, and still no
    flashes under REDUCE MOTION); Wipe, Pinwheel and Waterfall in main sections and drops; Lightning zig-zag in drops;
    Kaleidoscope used in drops. Both venues, both genres.

## Build items

10. Every new value (the chop lengths per phase, the build's speed-up, the flare's size and time, the per-emitter gap)
    is a Kit value with the user's word beside it; the 0.1 s gap's comments and README text change to 0.05 s.
11. Offline: the score and shape tests cover the new shapes and menus, synced fan modes, chopping by phase, the accent's
    family rule, and the 20-a-second gap; flash_probe's rows report each emitter's maximum rate at most 20 (brief 55
    item 16's rule). Re-record goldens and dumps only for the rows this brief moves.
12. The beam caps (ECLIPSE 24, the stadium 40), the headroom and clearance rules and REDUCE MOTION (no flashes, its own
    stretches) hold for every new shape.
13. Play check on a test place at both venues, a techno and an EDM track each: intro calm and steady; main firing on the
    beat with synced fans, the room chase and call and response; a build speeding up; a drop's bursts, white downbeat
    hits and same-family accent; the strobe lattice at a peak; REDUCE MOTION with no flashes. Captures from the floor
    and from the stands for the user.
    **Cut (director d2, 2026-11-17, the user's rule "Cut test scope"):** one Play, two tracks, 3 captures and 4 reads.
    The suites already prove the 20-a-second gap, the beam caps, the accent family, the sync modes, firing by phase,
    the build's speed-up, REDUCE MOTION's no-flash rule and the menus, and both venues share the engine and score, so
    the Play checks only that each changed behaviour reaches the screen:
    - ECLIPSE, one EDM track, main: synced fans firing on the beat and a room chase or call and response (a floor
      capture);
    - the stadium, one techno track: intro steady (read); build quickening by bar (read from the frame record); drop
      bursts, the whole-rig white downbeat hit and the strobe lattice at the peak (a floor and a stands capture);
    - REDUCE MOTION in the stadium drop: no flashes (read);
    - the console: no new laser errors or warnings (read).

## Round 3 (2026-11-16, lasers' questions through the director)

16. **Main sections' beams:** "Every laser, 1 beam each" (Rec). The venue-wide fan moves use every laser at one beam
    each, within the main sections' beam budget (the one-group rule of about 16 beams gives way to this).
17. **Downbeat hits and the cap:** "Downbeat hit is exempt" (against the rec). The full-room downbeat hit may light the
    whole rig at once, under the peak burst's existing whole-rig exemption; the strobe lattice and every other shape
    stay within the caps (item 12).
18. **The hall too:** "Yes, everything to 20" (Rec). The one shared flash limit rises to 20 a second for every lamp,
    the main hall's beat pulse included.
19. **Signature looks:** "Re-pick from the bigger set" (against the rec). Each track re-picks its signature hero from
    all shapes, old and new.
20. **The builder's readings, unopposed:** chopped coloured beams count as flashes under the 20-a-second limit;
    chopping on every shape outside intro and calm; "same family" is a family table; kaleidoscope is four mirrored
    quarters round the floor's centre; the brightness rises at every show level; builds speed up per bar.
    - **Builder's reading (item 17, director d2, 2026-11-17):** item 17 says "The full-room downbeat hit may light the
      whole rig at once, under the peak burst's existing whole-rig exemption" and names no shape. The hit draws the venue
      sweep on every laser, one beam each, and a laser whose sweep point stands behind its lens fires its fan's middle
      beam along its own facing. Measured: the peak burst's star lit only 5 of 12 lasers on ECLIPSE and 30 of 92 on the
      stadium, because its members take turns and it leaves out lasers that can't reach the stage point.
    - **Builder's reading (item 4, director d2, 2026-11-17):** a drop accent that its own shape and every fallback leave
      dark while its hero is lit fires its lasers' fan middles along their own facing, the same rule as the hit's, so a
      thin same-family accent never goes dark. Measured: a cross_x accent thinned to one pair (Laser020 and Laser026) lit
      in 132 of 640 sampled frames, leaving 116 dark frames on 2 stadium tracks.

## Round 4 (2026-11-17, lasers' open questions; director, keeps today's build)

Each answer is the director's (session dir5), keeping today's build (`docs/DIRECTOR.md` "smallest fix"); none is the
user's word.

21. **Score:** follow items 1 to 20 as written; where the brief is silent, keep the behaviour as built: the strobe
    lattice plays on the drop slot after the peak burst, and shockwave is not limited to the downbeat slot. A STAFF
    force at the room level still draws: fix `stepOf` LEVELS so it does.
22. **Fire:** no RoomShow means no gate: the lasers fire as they did before brief 76, never dark. A merged onset is
    all-or-nothing: accepted. A STAFF force is never chopped: correct.
23. **Main sections** stay static at one beam (item 16's consequence): noted, no change this pass.

## Round 5 (2026-11-17, the item 13 Play, through director d2)

The user, mid-Play: "a lot of the times, the lasers seem like they flash ON way too quickly and don't really hold. I
still want a high firing rate but it looks like a duty cycle of 5% on, 95% off sometimes". Cause (lasers): drops fire
on the finest grid at or above the 20-a-second gap with the on-time capped at half the gap, so about 29 ms (under 2
frames) at 128 bpm. Asked to mix "fun gameplay, and professional look".

24. **Flash hold:** "Hold, with drop peaks" (Rec). Every laser flash holds at least about 4 frames (a Kit value) and
    fills about two-thirds of its gap, so beams read solid everywhere. For the first bar of each drop, lasers go as fast
    as a flash can still be seen, about 3 frames on (around 12 a second per laser), with the white downbeat hits and
    strobes on top. The 20-a-second limit stays as the ceiling. Lands as a follow-up right after brief 76 ("Right
    after").
25. **The first bar's grid** (director d2's reading of item 24, not the user's word): beat halvings can't reach about 12
    a second at techno tempos with the hold's gaps, so the drop's first bar also uses triplet subdivisions (1/3 and 1/6
    of a beat), staying on the beat: about 12.8 a second at 128 bpm with 3-frame holds. The rest of the drop keeps the
    halvings grid.

## Round 6 (2026-11-19, Dark Techno laser noise, director dir6)

The user: "Help me reduce the laser noise in songs like "Dark Techno" ... it seems to fire almost every laser during most
of the song's medium/high energy sections." Lasers measured EclipseDarkTechno: the score labels 105 of 187 bars as drop.
Offered halves or a quarter chase, the user: "I don't like any of these options. The entire room should be even. 105 of
the 187 are definitely not "drops". This song is not that extreme. The analysis of it must be wrong."

26. **No splitting the room:** the lasers stay even across the whole room (no halves, quarters or chases as the fix).
27. **Fix the track analysis:** find why Dark Techno's sections read as drop and correct the analysis, so drops are the
    song's real drops.
    The user (2026-11-19): "Don't do a tiny patch over what might be a fundamentally invalid algorithm for scanning
    music." The fix judges the analysis method itself first; a threshold tweak counts only if the method is sound.
28. **Track analysis replaced** (the user, 2026-11-19, on lasers' Fable analysis: today's method cuts on rms alone and
    paints every kick return as a whole-section drop, 44% of all bars): the replacement design (per-track groove level,
    full and low runs, drops only after a real breakdown, builds from a breakdown's rising end, phrase phase from a vote
    of kick returns). Answers: minimum breakdown "8 bars (Recommended)"; drop length "8 bars (Recommended)"; a track that
    never breaks down gets "One drop at their peak (Recommended)" (one 8-bar drop at its loudest full run); audio "Logs for
    now (Recommended)": built on the 3-band logs; the 7 weak-kick tracks keep a basic version until audio files exist.
29. **Calm look** (the user, 2026-11-19, after the Dark Techno Play showed ECLIPSE's calm lighting all 12 lasers steady
    at drop brightness): "Leave as is". No change.
