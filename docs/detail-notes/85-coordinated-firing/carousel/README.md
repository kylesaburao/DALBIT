# CAROUSEL

Main, heads lead. A ring of beams fences the floor (the tunnel round the floor) and one pointer of light walks round the room in eighth notes: a block of heads on the beat, the next side of the fence on the off-beat.

## When it plays

Main sections (the section map's `main`), on the odd 8-bar phrases; KICK WAVE takes the even ones. Both venues.

## Leading layer

**Heads.** The others support it in the same order or hold, as listed below.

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

- **Heads (lead).** COLUMNS for one bar, CROWN for the next, and so on: over beat 4 of every bar the crown closes or opens as one lit sweep and lands on the bar line. Base level 0.3 in the first colour. One quarter at a time goes to full in the second colour for an eighth note, then 0.6 for the next eighth: station 1 (quarter E) on beat 1, station 3 (N) on beat 2, station 5 (W) on beat 3, station 7 (S) on beat 4.
- **Lasers (support).** The fence: beams run corner to corner round the dance floor and none crosses it. Sides: FRONT (Stacks1 and Stacks2 fire past each other across the DJ's front), NE (Walls4, two beams to the east wall north of the booth), NW (Walls3 and Walls2 fire at each other), SW (Walls1 and Walls5 fire at each other), SE (Walls6, two beams to the east wall south of the booth). All ten beams hold at 0.35 in the first colour. Each side is a station and goes to full in the second colour for its eighth note: NE is station 2 (1-and), NW station 4 (2-and), SW station 6 (3-and), SE station 8 (4-and). FRONT belongs to station 1 and fires with quarter E on beat 1. Booth1-4 stay dark.
- **Strobes.** Dark.
- **Pars.** They belong to the heads' stations: the two north pars (67.5 and 112.5) fire with station 3 (quarter N, beat 2), the two south pars (247.5 and 292.5) with station 7 (quarter S, beat 4); base 0.3 in the first colour between.
- **LED.** The halo's four arcs follow the heads' quarters exactly; inner ring, corona, LED wall and DJ light hold.
- **Landing light.** 12 pools, each with its real light whose level and colour follow the head; 16 lights with the pars.
- **Reversal.** Each CAROUSEL phrase turns the opposite way to the CAROUSEL phrase before it in the same section: the first runs E, NE, N, NW, W, SW, S, SE, the next E, SE, S, SW, W, NW, N, NE. Frame 8 of the filmstrip shows a reversed phrase. Reversal by variant: ROUND turns the other way, as above; OPPOSITES turns the other way with both pointers (stations 1 and 5, then 8 and 4, then 7 and 3, where a forward phrase runs 1 and 5, 2 and 6, 3 and 7); MIRROR is its own mirror image, so it has no reversal and every MIRROR phrase is the same.
- **Breather.** The held base. Every station the pointer is not on sits still at its base level in the first colour (heads, pars and halo arcs 0.3, the fence 0.35): six of the eight stations at any moment in ROUND and never fewer than four in MIRROR and OPPOSITES. The strobes are dark for the whole pattern.

## What each fixture does: HANMADANG stadium

- **Heads (lead).** ONE RING: all 48 ring heads land on one circle of radius 120 round the stage and the 24 pylon heads on a second circle of radius 190, so the whole bowl draws one figure. ONE RING for one lap (2 bars), TIGHT RING (the circle drawn in to radius 100) for the next: over the last beat of each lap the ring draws in or out as one lit sweep. Base level 0.3 in the first colour. One block at a time goes to full in the second colour for a beat, then 0.6 for the next beat: B1 on beat 1 of bar 1 round to B8 on beat 4 of bar 2, a lap every 2 bars.
- **Lasers (support).** Three hoops round the floor, each laser firing at the next laser of its own ring: the 12 floor-rim lasers (18 studs up), the 8 lower pylon lasers (66) and the 12 outer-ring lasers (99): 32 beams, held at 0.35 in the first colour. A block's hoop sides go to full in the second colour half a beat after its heads (the off-beat), and 0.6 for the beat after.
- **Strobes (LED bars).** Dark.
- **Washes.** Each block's washes fire with that block's heads; base 0.3 between.
- **LED strip rings.** Hold at 0.3.
- **Landing light.** 72 pools; the 64 nearest the player have real lights that follow each head's level and colour.
- **Reversal.** Each CAROUSEL phrase turns the opposite way to the one before it in the same section (B1, B8, B7 ... instead of B1, B2, B3 ...). Frame 8 of the filmstrip shows a reversed phrase. Reversal by variant: ROUND turns the other way, as above; OPPOSITES turns the other way with both pointers (B1 and B5, then B8 and B4, then B7 and B3); MIRROR is its own mirror image, so it has no reversal and every MIRROR phrase is the same.
- **Breather.** The held base. Every block the pointer is not on sits still at its base level in the first colour (heads and washes 0.3, the hoops 0.35): in each layer (the heads with their washes, and the hoops, which run half a beat behind them) six of the eight blocks at any moment in ROUND and never fewer than four in MIRROR and OPPOSITES. The LED bars are dark for the whole pattern.
- **Lasers not used.** The 32 pylon lasers that face the stands and the speakers (the wall and speaker sets) stay dark in this pattern, as do any laser groups not named above.

## Phase rule and fixture order

A chase of one full turn (0 to 360 degrees) over eight stations. ECLIPSE: the stations are 1 quarter E (with the FRONT side), 2 side NE, 3 quarter N (with the north pars), 4 side NW, 5 quarter W, 6 side SW, 7 quarter S (with the south pars), 8 side SE, an eighth note each, one lap a bar. Stadium: the stations are blocks B1 to B8, a beat each, the heads and washes on the beat and the hoops half a beat later, one lap every 2 bars. Head look changes: unison lit sweeps over one beat. Phrase reversal applies to ROUND and OPPOSITES; MIRROR is symmetric and has none. Breather: the held base (0.3 heads, 0.35 lasers) on every station the pointer is not on, with the strobes dark.

## Worst case against the limits

Counted by a checker from the same data the diagrams are drawn from, at each venue's fastest track tempo. A flash is any jump up in level of a quarter or more, or a turn to white.

| Check | ECLIPSE | HANMADANG |
|---|---|---|
| Fastest tempo the venue plays | 151 bpm | 194 bpm |
| Flashes a second at that tempo, worst emitter of each type (limit 20) | lasers 1, heads 1, strobes 0, pars/washes 1, LED 1 | lasers 2, heads 1, strobes 0, pars/washes 1, LED 0 |
| Laser beams lit at once, peak | 10 of 24 | 32 of 40 |
| Laser beams lit, REDUCE MOTION | 10 of 24 | 32 of 40 |
| Lowest point of any beam over the floor | 12.0 studs (clearance 12.0) | 17.8 studs (clearance 16.5) |
| Widest turn of a laser from its facing (limit 90) | 64 degrees | 77 degrees |
| Real shadowed landing lights per player, peak (budget 64) | 16 (12 head spots and the 4 pars) | 64 (of 72 lit spots; the rest keep a toned-down drawn pool) |
| REDUCE MOTION: flashes, strobes, white | none | none |
| Colours | the track's two colours and white | the track's two colours and white |
| Lighting settings | unchanged | unchanged |

The finest step anywhere is a sixteenth note, which is bpm / 15 a second: it reaches the 20-a-second limit only at 300 bpm. If a track ever exceeds 300 bpm, sixteenth-note stages fall back to eighth notes; the room's existing flash guard stays in place behind this.

Landing-light brightness for this pattern: 6 at the base level, 10 on the lit quarter or block.

## Head moves

Largest move of each kind, at the head caps the user set (180 degrees a second pan, 135 tilt, 2700 degrees a second squared, ramp up and down included) and at the venue's fastest tempo, where a beat is shortest. A head pointing straight down has no pan to turn.

| Venue | Largest angle | Time the head needs | Time the pattern gives it | How |
|---|---|---|---|---|
| ECLIPSE | 33 tilt, 0 pan | 0.29 s | 1 beats = 0.40 s at 151 bpm | lit sweep, all heads together |
| HANMADANG | 9 tilt, 25 pan | 0.20 s | 1 beats = 0.31 s at 194 bpm | lit sweep, all heads together |

## Variants

- **ROUND**: one pointer, a full turn (the version drawn in the strips).
- **MIRROR**: two pointers leave station 1 together, one each way round, meet at the back and return.
- **OPPOSITES**: two pointers half a turn apart.

Which variant a track plays is fixed by the track, never picked at random and never changed mid-track: variant number = the track's place in its venue's playlist (the Kit's playlist order, counted from 0) modulo 3, so neighbouring tracks in a set differ and the same track always looks the same. CAROUSEL uses that number as it is and KICK WAVE uses it plus 1 (modulo 3), so a track's two main looks are not always the same pairing. All variants keep the same clock, orders and limits, and none lights more beams than the version drawn in the strips: CAROUSEL's three all hold the same 10 (ECLIPSE) or 32 (stadium) beams; KICK WAVE's OUT and BOUNCE peak at 16 of 24 and 28 of 40, and SIDES at 8 of 24 and 15 of 40, about half of OUT's rank for rank. The checker passes each one at both venues.

One frame of each: `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/carousel/eclipse_variants.png`, `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/carousel/stadium_variants.png`.

## Fits the engine

- Lasers are the existing beam emitters; aims are held (only levels and colours change) except where a step is stated, so few beams move in any frame.
- Landing lights are SpotLights of Angle 60 with Range a little over their distance (about 16 studs in ECLIPSE, 23 in the stadium), far inside the 120-stud maximum; shadowed, at most 64 per player.
- Strobes, pars, washes and LED use the fixtures that exist today. No Lighting property changes.
- Beams end at their first hit, as today.

## REDUCE MOTION

No chase and no look changes. The fence (or the three hoops) and all pools (COLUMNS or ONE RING) hold at 0.5 in the first colour, pars and washes and LED at 0.4. The two colours swap by a 4-beat crossfade on each 8-bar phrase line.

## Nearest existing sequence, and what is new

Nearest today: the lasers' `halo` (one beam stepping round the ring once in 8 bars), `room_chase` and `tunnel` (a tube that crosses the floor centre); the heads' moment `circle` (a continuous orbit, peak drops only) and the cone look `chase`. New here: no beam crosses the floor (the beams fence it, which is the tunnel round the floor the user asked for); heads and lasers are stations of one pointer that walks round the room an eighth note at a time; the heads move only as one lit sweep on beat 4, every head together. In the stadium every head lands on one bowl-wide ring instead of each ring head drawing its own small copy.

## What it answers

Offender 1, the heads' random BASELINE scan (replaced in main by held looks and a beat chase). Offender 3, main flipping between every laser and toy-size groups (ten of twelve lasers, or 32 of the stadium's, in one figure for the whole phrase). Offender 6, stadium ring heads never reading bowl-wide (ONE RING, blocks). Directions (a), (b) and (d: the beam tunnel round the floor). Real landing light.

## Images

- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/carousel/eclipse_filmstrip.png`: 8 top-down frames on the ECLIPSE plan, to scale, with every laser beam, head shaft and pool, strobe, par and LED state, and which landing spots carry a real light.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/carousel/eclipse_timing.png`: every ECLIPSE emitter as a row (12 lasers, 12 heads, 6 strobes, 4 pars, 8 LED elements) against sixteenth steps, with the REDUCE MOTION version under it and the beam and landing-light counts against their limits.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/carousel/stadium_filmstrip.png`: the same 8 frames on the stadium plan, with the block labels B1 to B8.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/carousel/stadium_timing.png`: the stadium strip; each row is one block of one fixture group (every fixture in a block does the same), with REDUCE MOTION and the counts under it.

In all images blue stands in for the track's first colour and pink for its second; white is white. Grey marks are fixtures that are dark.

- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/carousel/eclipse_variants.png`, `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/carousel/stadium_variants.png`: one frame of each variant.
