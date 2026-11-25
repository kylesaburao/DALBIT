# BURST

Drop. One white hit from every fixture on the drop's downbeat, a wave of light out from the DJ with the pools flying out under it, then a held drop look: the DJ's full 24-beam fan on beats 1 and 3, half the fan plus the side lasers' rungs on beats 2 and 4.

## When it plays

Drop sections (the section map's `drop`). The hit is the drop's first downbeat; the held look runs to the end of the drop, with one strobe flash on each bar line. Both venues.

## Leading layer

**Every fixture for the hit, then lasers.** The others support it in the same order or hold, as listed below.

## The layer this pattern sits on (the same for every pattern; full text in ../INDEX.md)

- **One clock.** The track's beat grid. Every rate below is a whole fraction of a beat, the finest step is a sixteenth note, and every start, lap and change falls on a bar line or an 8-bar phrase line.
- **One song analysis.** Lasers, heads, strobes, pars, washes and LED all read the same section list (the lasers' section map: intro, main, build, drop, calm, rest). There is one drop downbeat for every fixture.
- **One leading layer.** Named below; the other layers support it in the same order, or hold.
- **Named orders, no per-fixture randomness.**
  - ECLIPSE **rows** (front to back, by distance from the DJ): lasers row 0 = Booth1-4 and Stacks1-2, row 1 = Walls4 and Walls6, row 2 = Walls3 and Walls5, row 3 = Walls1 and Walls2; heads row 0 = H1 H9 H12, row 1 = H5 H8, row 2 = H2 H4 H6 H7, row 3 = H3 H10 H11; pars front pair (67.5, 292.5) then back pair (112.5, 247.5).
  - ECLIPSE **quarters** (round the room from the DJ by the north side): heads E = H1 H9 H12, N = H2 H5 H6, W = H3 H10 H11, S = H4 H7 H8; the halo ring's four arcs the same.
  - Stadium **blocks** B1 to B8: the bowl is cut into eight slices, one per pylon, each slice being the bearings nearest that pylon; B1 is the pylon at the stage front and the numbers rise with the bearing. Every laser, head, LED bar and wash belongs to the block its bearing falls in, and every fixture in a block does the same thing.
  - Stadium **rings** by radius from the stage: deck lasers (r 32), inner laser ring (r 53), LED bars (r 67), head rings (r 89, 115, 139), outer laser ring (r 145), pylons (r 165 to 183), floor rim lasers and washes (r 220).
- **Colour.** One colour pair per track for lasers and lamps alike (the track's two colours) plus white; white is used only for hits and strobes.
- **Head looks and head moves.** Heads hold named positions and change them on bar lines. ECLIPSE: COLUMNS (each head straight down), CROWN (each pool three tenths of the way in toward the floor centre), SPREAD (three tenths further out). Stadium, every look one figure centred on the stage: RINGS (pools on four circles, r 70, 105, 140, 190), SPIRAL (the same circles with the head rings turned 0, 4 and 8 degrees, so the spokes of pools bend into arms), ONE RING (the 48 ring heads on one circle of r 120, the pylon heads on r 190), TIGHT RING (that circle drawn in to r 100). A change that every head makes together by one rule (the crown closing, the rings twisting, the pools flying out from the DJ) is a lit sweep, timed in beats, that lands on the bar line: no dark time. Sweeps are sized to the head caps the user set, 1.5 times today's: 180 degrees a second pan, 135 tilt, 2700 degrees a second squared (today: Kit.luau:2884-2885, and the moments' acceleration at Kit.luau:8090-8093). Each move's angle, time and beats are in the table below. A change between unrelated looks at a section line is made dark, in the time that move needs at the same caps.
- **Phrases and short sections.** 8-bar phrases count from the section's first bar. An intro, main or breakdown section shorter than 8 bars does not start its own pattern: the rig holds the look of the section before it (or the base look, heads at COLUMNS or RINGS with pars and LED at base level, if there is none). Builds and drops always play RISER and BURST. A section whose length is not a whole number of 8-bar phrases ends in a partial phrase, and the same rule covers it: the leftover bars do not start the next pattern. The pattern of the phrase before them plays on to the section line, its cycle, direction and colours carrying on, and stops on that bar line wherever its cycle has reached (a 12-bar main is 12 bars of CAROUSEL, never 8 of CAROUSEL and a 4-bar KICK WAVE; a 20-bar main is 8 of CAROUSEL and 12 of KICK WAVE). The outro has precedence over the section map: the track's last 8 bars always play RUNWAY reversed, whatever section the map names there. A section the outro line falls inside is measured to that line: if under 8 bars are left of an intro, main or breakdown it does not play its pattern and the rig holds the look before it up to the line; if 8 bars or more are left it plays its pattern to the line. A build or drop the line falls inside plays up to it; a build or drop that would start inside the last 8 bars does not play, the one exception to builds and drops always playing. Precedence, highest first: the outro, then builds and drops, then the short-section and partial-phrase rule.
- **Landing light.** Each lit landing spot near the player gets a real light: a shadowed SpotLight of Angle 60 (never a narrow one, which moves in visible grid steps), on the beam's own line, 14 studs back from the landing spot (d = r / tan(Angle/2); pool radius r = 8 in ECLIPSE, and the cone's own landing radius, about 12, in the stadium, which gives 21 studs), so dancers are lit from the fixture's side. Brightness 6 to 10, set per pattern below so faces never blow out. No drawn disc under a real light. The budget is 64 shadowed lights per player (the user): the lit spots nearest the player's character get them and any spot beyond the 64 keeps a toned-down drawn pool. A PointLight over the spot is the fallback. In ECLIPSE this replaces the heads' own lens light as the floor light: today that light narrows to Angle 20 on a burst and its patch steps; the narrow shaft stays drawn by the head's beams and the wide landing spot does the lighting. The heads hold positions between sweeps, and an Angle 60 landing light follows a sweep smoothly.
- **Limits.** Beam caps 24 (ECLIPSE) and 40 (stadium); beams stay at or above head clearance (12 studs in ECLIPSE, 16.5 in the stadium) over the floor; at most 20 flashes a second per emitter; Lighting settings untouched.
- **REDUCE MOTION.** No flashes, no strobes, no white: the picture is held and levels only fade (4 beats or longer).

## What each fixture does: ECLIPSE

- **Assumes RISER before it.** RISER's black beat is the blackout before this hit, and RISER leaves the heads aimed at the meeting point in front of the DJ. A drop with no build before it takes the hit with the heads at COLUMNS and skips the fly-out.
- **The hit (every fixture leads).** For the first eighth note of the drop, everything is white at full: the DJ's 24-beam fan (Booth1-4 and Stacks1-2, four beams each, 46 degrees either side), all 12 heads on the meeting point, all 6 strobes, all 4 pars, every LED.
- **The wave out.** Straight after, a wave runs out from the DJ by rows, a sixteenth note a row, in the second colour: the side lasers' rows 1, 2, 3 (two beams each: Walls4 and Walls6 straight across the room at each other, then Walls3 and Walls5 the same, then Walls1 and Walls2 crossing by the back wall) and the LED from the inside out (inner ring, halo, corona), while the fan holds 12 beams. Under it the 12 pools fly out from the meeting point to COLUMNS, lit in the second colour, as one sweep that lands on beat 4.
- **The held drop look (lasers lead), from beat 4 of the first bar.**
  - Lasers: the full fan on beats 1 and 3, half the fan plus the rungs on beats 2 and 4. The fan's 24 beams are two interleaved halves of 12, A and B (every second beam). Each beat is two eighth notes, and the count is 24 or 12, never over the cap of 24:
    - beats 1 and 3, first eighth: the full fan, A and B, in the first colour at full: 24 beams;
    - beats 2 and 4, first eighth: half A in the first colour at full (12) with the side lasers' 12 rung beams in the second colour (Walls4 and Walls6, and Walls3 and Walls5, straight across the room; Walls1 and Walls2 crossing by the back wall; two beams each): 12 + 12 = 24 beams, spokes from the DJ with rungs across them, one web, the room answering the DJ;
    - the second eighth of every beat (the off-beat): half B alone at 0.6 in the first colour, the rungs out: 12 beams.
    The 0.6 beams are never lit together with the rungs. Every DJ laser has beams in both halves, so none ever goes dark and the fan flickers between its halves without flashing.
  - Heads: COLUMNS for the drop's first two bars, SPREAD for the next two, and so on, each change one lit sweep over the last beat of the second bar. Base 0.4; rows 0 and 2 bump to full in the first colour on beats 1 and 3, rows 1 and 3 in the second colour on beats 2 and 4.
  - Strobes: one flash on each bar line.
  - Pars: second colour at 0.8 for two bars, then the front pair turns to the first colour on bar 3 and the back pair two beats later.
  - LED: second colour at 0.7; the LED wall first colour at full.
- **Landing light.** 12 pools with real lights following each head's level, colour and sweep; the white hit lands as one pool in front of the DJ. 16 lights with the pars.

## What each fixture does: HANMADANG stadium

- **Assumes RISER before it**, as in ECLIPSE: the ring heads start on the stage. With no build before it, the heads take the hit at RINGS and skip the fly-out.
- **The hit.** For the first eighth note everything is white at full: 40 laser beams (the deck's 16, the floor rim's hoop 12, the inner ring's hoop 12), the 48 ring heads on the stage and the 24 pylon heads on their circle, all 24 LED bars, all washes, all LED strip rings.
- **The wave out.** A wave runs out from the stage by radius, a sixteenth note a rank, in the second colour: inner hoop, LED rings, outer hoop, pylon hoop, rim hoop, while the deck's 16 beams hold. Under it the ring heads' pools fly out from the stage to RINGS, lit in the second colour, as one sweep that lands on beat 4.
- **The held drop look, from beat 4 of the first bar.**
  - Lasers: the deck's 16 beams on every beat; with them on beats 1 and 3 the rim hoop and the inner hoop in the first colour (40 beams), on beats 2 and 4 the lower pylon hoop and the outer hoop in the second colour (36 beams). On the off-beats the deck alone at 0.6.
  - Heads: RINGS for the drop's first two bars, SPIRAL for the next two, each change one lit sweep over the last beat of the second bar. Base 0.4; rings r 89 and r 139 bump on beats 1 and 3 (first colour), ring r 115 and the pylon heads on 2 and 4 (second colour).
  - LED bars: one flash on each bar line. Washes: second colour for two bars, then the front four blocks turn to the first colour on bar 3 and the back four two beats later. LED strip rings hold.
- **Landing light.** The 64 lit spots nearest the player, following the sweeps; the white hit lands on the stage.
- **Lasers not used.** The 32 pylon lasers that face the stands and the speakers (the wall and speaker sets) stay dark in this pattern, as do any laser groups not named above.

## Phase rule and fixture order

The hit is unison. The wave is by rank from the DJ, a sixteenth note a rank (rows in ECLIPSE, rings in the stadium). The held look is odd and even: the DJ's side on beats 1 and 3, the answering side on beats 2 and 4; head rows and rings alternate the same way.

## Worst case against the limits

Counted by a checker from the same data the diagrams are drawn from, at each venue's fastest track tempo. A flash is any jump up in level of a quarter or more, or a turn to white.

| Check | ECLIPSE | HANMADANG |
|---|---|---|
| Fastest tempo the venue plays | 151 bpm | 194 bpm |
| Flashes a second at that tempo, worst emitter of each type (limit 20) | lasers 3, heads 2, strobes 1, pars/washes 1, LED 2 | lasers 4, heads 3, strobes 1, pars/washes 1, LED 2 |
| Laser beams lit at once, peak | 24 of 24 | 40 of 40 |
| Laser beams lit, REDUCE MOTION | 24 of 24 | 40 of 40 |
| Lowest point of any beam over the floor | 12.0 studs (clearance 12.0) | 17.8 studs (clearance 16.5) |
| Widest turn of a laser from its facing (limit 90) | 65 degrees | 77 degrees |
| Real shadowed landing lights per player, peak (budget 64) | 16 (12 head spots and the 4 pars) | 64 (of 72 lit spots; the rest keep a toned-down drawn pool) |
| REDUCE MOTION: flashes, strobes, white | none | none |
| Colours | the track's two colours and white | the track's two colours and white |
| Lighting settings | unchanged | unchanged |

The finest step anywhere is a sixteenth note, which is bpm / 15 a second: it reaches the 20-a-second limit only at 300 bpm. If a track ever exceeds 300 bpm, sixteenth-note stages fall back to eighth notes; the room's existing flash guard stays in place behind this.

Landing-light brightness for this pattern: 10 on the hit and the bumps, 6 between.

## Head moves

Largest move of each kind, at the head caps the user set (180 degrees a second pan, 135 tilt, 2700 degrees a second squared, ramp up and down included) and at the venue's fastest tempo, where a beat is shortest. A head pointing straight down has no pan to turn.

| Venue | Largest angle | Time the head needs | Time the pattern gives it | How |
|---|---|---|---|---|
| ECLIPSE | 33 tilt, 0 pan | 0.29 s | 1 beats = 0.40 s at 151 bpm | lit sweep, all heads together |
| ECLIPSE | 68 tilt, 0 pan | 0.55 s | 2.5 beats = 0.99 s at 151 bpm | lit sweep, all heads together |
| HANMADANG | 1 tilt, 35 pan | 0.26 s | 1 beats = 0.31 s at 194 bpm | lit sweep, all heads together |
| HANMADANG | 47 tilt, 0 pan | 0.40 s | 2.5 beats = 0.77 s at 194 bpm | lit sweep, all heads together |

## Fits the engine

- Lasers are the existing beam emitters; aims are held (only levels and colours change) except where a step is stated, so few beams move in any frame.
- Landing lights are SpotLights of Angle 60 with Range a little over their distance (about 16 studs in ECLIPSE, 23 in the stadium), far inside the 120-stud maximum; shadowed, at most 64 per player.
- Strobes, pars, washes and LED use the fixtures that exist today. No Lighting property changes.
- Beams end at their first hit, as today.

## REDUCE MOTION

No white hit and no bumps. The drop look fades in over 4 beats and holds at 0.7: in ECLIPSE 12 beams of the fan in the first colour with the side lasers' rungs in the second (24 beams); in the stadium the deck fan and rim hoop in the first colour with the inner hoop in the second (40 beams). Heads hold COLUMNS or RINGS (no fly-out, no sweeps); pars, washes and LED hold in the second colour.

## Nearest existing sequence, and what is new

Nearest today: the lasers' whole-rig white downbeat hit (lasers only), `sunburst` (four spokes from the booth), `open_close`, `star` and `shockwave`; the heads' all-cone hit and the 2-second white drop strobe (on the heads' own drop list). New here: one hit shared by every fixture type on the one drop downbeat; a wave out from the DJ by rank across lasers, heads and LED; a held drop look that never goes dark (shockwave is dark 3 beats in 4); and the second layer is the answer to the first (the side lasers replying to the DJ's fan on beats 2 and 4), not an unrelated accent shape.

## What it answers

Offender 7, the unrelated drop accent (the answer layer). Offender 2, two analyses (one downbeat for every fixture). Direction (c: the full-room white hit on the drop downbeat) and (d: bursting out from the DJ).

## Images

- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/burst/eclipse_filmstrip.png`: 8 top-down frames on the ECLIPSE plan, to scale, with every laser beam, head shaft and pool, strobe, par and LED state, and which landing spots carry a real light.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/burst/eclipse_timing.png`: every ECLIPSE emitter as a row (12 lasers, 12 heads, 6 strobes, 4 pars, 8 LED elements) against sixteenth steps, with the REDUCE MOTION version under it and the beam and landing-light counts against their limits.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/burst/stadium_filmstrip.png`: the same 8 frames on the stadium plan, with the block labels B1 to B8.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/burst/stadium_timing.png`: the stadium strip; each row is one block of one fixture group (every fixture in a block does the same), with REDUCE MOTION and the counts under it.

In all images blue stands in for the track's first colour and pink for its second; white is white. Grey marks are fixtures that are dark.

