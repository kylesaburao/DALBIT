# RISER

Build, strobes lead. The strobes climb from quarter notes to eighths to sixteenths while every laser closes an iris onto a point in front of the DJ and the heads glide their pools to it; the last beat is black for the whole rig.

## When it plays

Build sections (the section map's `build`). The build is cut into four equal stages; the diagrams show a 4-bar build (one bar a stage), and an 8-bar build gives each stage two bars. The black beat is always the build's last beat. Both venues.

## Leading layer

**Strobes.** The others support it in the same order or hold, as listed below.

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

- **Strobes (lead).** Four stages, each on its own rule, level rising 0.4, 0.6, 0.8, 1.0:
  1. quarter notes, all six together;
  2. eighth notes, alternating: the four outer strobes on the beat, the two inner on the off-beat;
  3. sixteenth notes as a chase: the four outer strobes one after another round the ring (each fires once a beat), the two inner alternating on eighths;
  4. sixteenth notes, all six together, for three beats; then the black beat.
  Each flash lasts half a sixteenth.
- **Lasers (support).** All 12, one steady beam each (never chopped), as an iris round the meeting point: a fixed point on the floor line in front of the DJ, 18 studs ahead of the Stacks and 23 ahead of the Booth lasers, so the DJ's own lasers have a real target ahead of them. Every beam passes the meeting point at the same distance on the same side; that distance closes from 16 studs to 0 one step a beat (16, 14.7, 13.3 ... 1.3, 0) over the first three stages, so through stage 4 all twelve cross on the meeting point. The timing strip draws this distance as a white line. The widest turn any laser makes from its facing is in the limits table (limit 90). First colour for stages 1 and 2, second colour for 3 and 4; level rises with the stage.
- **Heads (support).** One lit glide: every pool travels from COLUMNS to the meeting point over the first three stages, arriving as the iris closes, and holds there through stage 4. Level and colour follow the lasers.
- **Pars and LED.** Second colour, level stepping up 0.3, 0.5, 0.7, 1.0 by stage; the corona joins in stage 4.
- **Black beat.** On the build's last beat every laser, head, strobe, par and LED is off. The heads stay aimed at the meeting point through it.
- **Landing light.** 12 pools gliding together; their real lights follow smoothly (Angle 60). 16 lights with the pars.

## What each fixture does: HANMADANG stadium

- **Strobes: the 24 LED bars (lead).** The same four stages by block, level rising 0.4, 0.6, 0.8, 1.0:
  1. quarter notes, all blocks together;
  2. eighth notes, odd blocks on the beat, even blocks on the off-beat;
  3. sixteenth notes as a chase round the bowl, B1 to B8, each block firing twice a bar;
  4. sixteenth notes, all together, for three beats; then the black beat.
- **Lasers (support).** 28 steady beams as an iris over the stage: both pylon hoops' lasers (16) and the outer ring (12) each fire one beam that passes the stage at 70 studs up, all at the same distance on the same side; the distance closes from 110 studs to 0 one step a beat, so through stage 4 twenty-eight beams meet over the DJ. Colour and level as in ECLIPSE. The floor rim's lasers stay out: their low beams would meet the pylons on the way in.
- **Heads (support).** One lit glide: the 48 ring heads' circles shrink from RINGS to the stage over the first three stages and hold there through stage 4. The 24 pylon heads hold their circle at r 190 (their swing to the stage and back would be the one move too long for BURST's return).
- **Washes.** Second colour, stepping up by stage. **LED strip rings** fill from the outside in: r 146 in stage 1, r 122 in stage 2, r 98 and r 68 in stage 3, r 53 in stage 4.
- **Black beat.** Everything off on the build's last beat.
- **Landing light.** The 64 lit spots nearest the player, following the glide. The iris distance is drawn as a white line on the timing strip (110 studs to 0, a step a beat).
- **Lasers not used.** The 32 pylon lasers that face the stands and the speakers (the wall and speaker sets) stay dark in this pattern, as do any laser groups not named above.

## Phase rule and fixture order

Strobes by stage: unison; odd and even; a chase of one turn over the ring (four outer strobes, one beat a lap) or over the eight blocks (half a bar a lap); unison. Lasers: unison, the iris stepping a beat at a time. Heads: one unison lit glide across the first three stages.

## Worst case against the limits

Counted by a checker from the same data the diagrams are drawn from, at each venue's fastest track tempo. A flash is any jump up in level of a quarter or more, or a turn to white.

| Check | ECLIPSE | HANMADANG |
|---|---|---|
| Fastest tempo the venue plays | 151 bpm | 194 bpm |
| Flashes a second at that tempo, worst emitter of each type (limit 20) | lasers 1, heads 1, strobes 10, pars/washes 1, LED 1 | lasers 1, heads 1, strobes 13, pars/washes 1, LED 1 |
| Laser beams lit at once, peak | 12 of 24 | 28 of 40 |
| Laser beams lit, REDUCE MOTION | 12 of 24 | 28 of 40 |
| Lowest point of any beam over the floor | 12.0 studs (clearance 12.0) | 26.1 studs (clearance 16.5) |
| Widest turn of a laser from its facing (limit 90) | 54 degrees | 37 degrees |
| Real shadowed landing lights per player, peak (budget 64) | 16 (12 head spots and the 4 pars) | 64 (of 72 lit spots; the rest keep a toned-down drawn pool) |
| REDUCE MOTION: flashes, strobes, white | none | none |
| Colours | the track's two colours and white | the track's two colours and white |
| Lighting settings | unchanged | unchanged |

The finest step anywhere is a sixteenth note, which is bpm / 15 a second: it reaches the 20-a-second limit only at 300 bpm. If a track ever exceeds 300 bpm, sixteenth-note stages fall back to eighth notes; the room's existing flash guard stays in place behind this.

Landing-light brightness for this pattern: 6 rising to 10 by stage.

## Head moves

Largest move of each kind, at the head caps the user set (180 degrees a second pan, 135 tilt, 2700 degrees a second squared, ramp up and down included) and at the venue's fastest tempo, where a beat is shortest. A head pointing straight down has no pan to turn.

| Venue | Largest angle | Time the head needs | Time the pattern gives it | How |
|---|---|---|---|---|
| ECLIPSE | 68 tilt, 0 pan | 0.55 s | 12 beats = 4.77 s at 151 bpm | lit sweep, all heads together |
| HANMADANG | 47 tilt, 0 pan | 0.40 s | 12 beats = 3.70 s at 194 bpm | lit sweep, all heads together |

## Fits the engine

- Lasers are the existing beam emitters; aims are held (only levels and colours change) except where a step is stated, so few beams move in any frame.
- Landing lights are SpotLights of Angle 60 with Range a little over their distance (about 16 studs in ECLIPSE, 23 in the stadium), far inside the 120-stud maximum; shadowed, at most 64 per player.
- Strobes, pars, washes and LED use the fixtures that exist today. No Lighting property changes.
- Beams end at their first hit, as today.

## REDUCE MOTION

No strobes and no black beat. The iris is held half closed (8 studs in ECLIPSE, 55 in the stadium) and the heads stay at COLUMNS or RINGS without gliding; every level rises smoothly from 0.4 to 0.8 across the build, in the first colour.

## Nearest existing sequence, and what is new

Nearest today: the lasers' `converge` (one group closing on a point over a build), `star` and `stack_up`; the heads' scene `convergence` (a closing spiral); the strobes have no build today. New here: a strobe ladder (quarter, eighth, sixteenth) with a different phase rule at each stage; the whole laser rig closes one iris on the DJ in beat steps on a fixed point in front of the DJ while the heads' pools glide to the same point; lasers, heads, strobes, pars and LED share the black last beat. This is the first half of the user's "beams meeting on the DJ then bursting out".

## What it answers

Offender 5, strobes with no build-up. Offender 2, two analyses (heads and strobes build with the lasers and share the black beat). Directions (c) and (d: beams meeting on the DJ).

## Images

- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/riser/eclipse_filmstrip.png`: 8 top-down frames on the ECLIPSE plan, to scale, with every laser beam, head shaft and pool, strobe, par and LED state, and which landing spots carry a real light.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/riser/eclipse_timing.png`: every ECLIPSE emitter as a row (12 lasers, 12 heads, 6 strobes, 4 pars, 8 LED elements) against sixteenth steps, with the REDUCE MOTION version under it and the beam and landing-light counts against their limits.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/riser/stadium_filmstrip.png`: the same 8 frames on the stadium plan, with the block labels B1 to B8.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/riser/stadium_timing.png`: the stadium strip; each row is one block of one fixture group (every fixture in a block does the same), with REDUCE MOTION and the counts under it.

In all images blue stands in for the track's first colour and pink for its second; white is white. Grey marks are fixtures that are dark.

