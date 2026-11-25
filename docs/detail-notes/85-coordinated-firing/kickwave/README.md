# KICK WAVE

Main, lasers lead. Aims stay still and the firing travels: the DJ's fan, then each pair of side lasers in turn down the room, an eighth note apart, twice a bar. Pars and LED fire with the same rank.

## When it plays

Main sections (the section map's `main`), on the even 8-bar phrases; CAROUSEL takes the odd ones. Both venues.

## Leading layer

**Lasers.** The others support it in the same order or hold, as listed below.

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

- **Lasers (lead).** Aims never move; the firing travels. Twice a bar (on beats 1 and 3) a wave leaves the DJ and each row fires an eighth note after the one before, for an eighth note:
  - row 0: the DJ's fan, 16 beams (Booth1-4 three each, spread 40 degrees either side of straight down the room; Stacks1-2 two each, firing across the centre line to the far side walls);
  - row 1: Walls4 and Walls6, three beams each, crossing over the room's centre line at x 185;
  - row 2: Walls3 and Walls5, three each, crossing at x 165;
  - row 3: Walls1 and Walls2, three each, crossing at x 160 by the back wall.
  The wave on beat 1 is in the first colour, the wave on beat 3 in the second. In every second bar the beat-3 wave is left out: half a bar with no lasers.
- **Heads (hold, and move in the gap).** Steady at 0.5 in the first colour. COLUMNS for two bars, then SPREAD for two bars, and so on: the change is one lit sweep, every pool moving out (or back) together, over the last beat of the laser-free half bar, so the heads fill the lasers' gap.
- **Strobes.** Dark.
- **Pars (support).** Base 0.25; the front pair bumps to the wave's colour when row 1 fires, the back pair when row 2 fires.
- **LED (support).** DJ light, LED wall and halo E fire with row 0; halo N and S with rows 1 and 2; halo W with row 3; inner ring and corona hold.
- **Landing light.** 12 held, steady pools with real lights: with nothing moving on the floor this is where dancers' shadows read best. 16 lights with the pars.
- **In the SIDES variant** everything splits by the side of the room's centre line it stands on, row 0 included. The beat-1 wave is the north half: Booth3, Booth4 and Stacks2 (8 of the fan's 16 beams), then Walls4, Walls3, Walls2 (3 beams each), with the north pars and halo N. The beat-3 wave is the south half: Booth1, Booth2 and Stacks1 (8 beams), then Walls6, Walls5, Walls1, with the south pars and halo S. The DJ light, LED wall, halo E and halo W lie on the centre line and fire in both halves. The half that sits out alternates: in each 4 bars, bar 2 leaves out its beat-3 wave and bar 4 its beat-1 wave, so each half fires 3 of its 4 waves and each 4 bars still has two laser-free half bars. The heads' sweep at the end of bar 2 falls in the laser-free half bar as in the other variants; the sweep at the end of bar 4 runs, lit, under the last two rows of the south wave.

## What each fixture does: HANMADANG stadium

- **Lasers (lead).** Aims never move; the firing travels outward by radius. Twice a bar a wave leaves the stage, each rank an eighth note after the one before, for an eighth note:
  - rank 0: the 8 deck lasers, two beams each, up and out (16 beams);
  - rank 1: the inner ring's hoop (12 lasers at r 53, each firing at the next);
  - rank 2: the outer ring's hoop (12 at r 145);
  - rank 3: both pylon hoops and the floor rim's hoop (16 and 12 beams).
  First colour on beat 1, second colour on beat 3; in every second bar the beat-3 wave is left out.
- **Heads (hold, and move in the gap).** Steady at 0.5 in the first colour. RINGS for two bars, then SPIRAL for two bars, and so on: the change is one lit sweep, the three rings of pools twisting together, over the last beat of the laser-free half bar.
- **Strobes (LED bars).** Dark.
- **Washes (support).** Base 0.25; all bump to the wave's colour with rank 3.
- **LED strip rings (support).** r 53 with rank 0, r 68 and r 98 with rank 1, r 122 and r 146 with rank 2.
- **Landing light.** 72 held, steady pools; the 64 nearest the player have real lights.
- **In the SIDES variant** everything splits by block, rank 0 included. The beat-1 wave is the front half (B7, B8, B1, B2): 4 deck lasers (8 of the fan's 16 beams), then the front part of each hoop, with the front washes. The beat-3 wave is the back half (B3 to B6) the same way. The LED strip rings are whole circles round the stage and fire in both halves. The half that sits out alternates: in each 4 bars, bar 2 leaves out its beat-3 wave and bar 4 its beat-1 wave, so each half fires 3 of its 4 waves and each 4 bars still has two laser-free half bars. The heads' sweep at the end of bar 2 falls in the laser-free half bar as in the other variants; the sweep at the end of bar 4 runs, lit, under the last two ranks of the back wave.
- **Lasers not used.** The 32 pylon lasers that face the stands and the speakers (the wall and speaker sets) stay dark in this pattern, as do any laser groups not named above.

## Phase rule and fixture order

A wave by rank: rank r fires r eighth notes after the wave starts, so the four ranks spread three quarters of the half-bar cycle (0, 90, 180, 270 degrees). Ranks are rows from the DJ in ECLIPSE and rings from the stage in the stadium. Everything in a rank fires together (mirror pairs across the centre line in ECLIPSE). Head look changes: a unison lit sweep over one beat.

## Worst case against the limits

Counted by a checker from the same data the diagrams are drawn from, at each venue's fastest track tempo. A flash is any jump up in level of a quarter or more, or a turn to white.

| Check | ECLIPSE | HANMADANG |
|---|---|---|
| Fastest tempo the venue plays | 151 bpm | 194 bpm |
| Flashes a second at that tempo, worst emitter of each type (limit 20) | lasers 2, heads 0, strobes 0, pars/washes 2, LED 2 | lasers 2, heads 0, strobes 0, pars/washes 2, LED 2 |
| Laser beams lit at once, peak | 16 of 24 | 28 of 40 |
| Laser beams lit, REDUCE MOTION | 22 of 24 | 32 of 40 |
| Lowest point of any beam over the floor | 12.0 studs (clearance 12.0) | 17.8 studs (clearance 16.5) |
| Widest turn of a laser from its facing (limit 90) | 66 degrees | 77 degrees |
| Real shadowed landing lights per player, peak (budget 64) | 16 (12 head spots and the 4 pars) | 64 (of 72 lit spots; the rest keep a toned-down drawn pool) |
| REDUCE MOTION: flashes, strobes, white | none | none |
| Colours | the track's two colours and white | the track's two colours and white |
| Lighting settings | unchanged | unchanged |

The finest step anywhere is a sixteenth note, which is bpm / 15 a second: it reaches the 20-a-second limit only at 300 bpm. If a track ever exceeds 300 bpm, sixteenth-note stages fall back to eighth notes; the room's existing flash guard stays in place behind this.

Landing-light brightness for this pattern: 8, steady.

## Head moves

Largest move of each kind, at the head caps the user set (180 degrees a second pan, 135 tilt, 2700 degrees a second squared, ramp up and down included) and at the venue's fastest tempo, where a beat is shortest. A head pointing straight down has no pan to turn.

| Venue | Largest angle | Time the head needs | Time the pattern gives it | How |
|---|---|---|---|---|
| ECLIPSE | 33 tilt, 0 pan | 0.29 s | 1 beats = 0.40 s at 151 bpm | lit sweep, all heads together |
| HANMADANG | 1 tilt, 35 pan | 0.26 s | 1 beats = 0.31 s at 194 bpm | lit sweep, all heads together |

## Variants

- **OUT**: every wave runs from the DJ (stage) outward (the version drawn in the strips).
- **BOUNCE**: the beat-1 wave runs out and the beat-3 wave runs back in.
- **SIDES**: the beat-1 wave fires only the north half (stadium: the front half), the beat-3 wave the other half; each half sits out one wave in 4 bars.

Which variant a track plays is fixed by the track, never picked at random and never changed mid-track: variant number = the track's place in its venue's playlist (the Kit's playlist order, counted from 0) modulo 3, so neighbouring tracks in a set differ and the same track always looks the same. CAROUSEL uses that number as it is and KICK WAVE uses it plus 1 (modulo 3), so a track's two main looks are not always the same pairing. All variants keep the same clock, orders and limits, and none lights more beams than the version drawn in the strips: CAROUSEL's three all hold the same 10 (ECLIPSE) or 32 (stadium) beams; KICK WAVE's OUT and BOUNCE peak at 16 of 24 and 28 of 40, and SIDES at 8 of 24 and 15 of 40, about half of OUT's rank for rank. The checker passes each one at both venues.

One frame of each: `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/kickwave/eclipse_variants.png`, `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/kickwave/stadium_variants.png`.

## Fits the engine

- Lasers are the existing beam emitters; aims are held (only levels and colours change) except where a step is stated, so few beams move in any frame.
- Landing lights are SpotLights of Angle 60 with Range a little over their distance (about 16 studs in ECLIPSE, 23 in the stadium), far inside the 120-stud maximum; shadowed, at most 64 per player.
- Strobes, pars, washes and LED use the fixtures that exist today. No Lighting property changes.
- Beams end at their first hit, as today.

## REDUCE MOTION

No travelling fire. The whole figure is held at 0.5 in the first colour: in ECLIPSE the DJ's fan thinned to 10 beams with the three crossings at two beams each (22 beams); in the stadium the rim, lower pylon and inner hoops (32 beams). Heads hold COLUMNS or RINGS without changing look; pars, washes and LED hold. Colours swap on phrase lines by a 4-beat crossfade.

## Nearest existing sequence, and what is new

Each nearest sequence today, and the difference:
- `cross_x`: one pair of fans crossing, held. Here three crossings and the DJ's fan fire one after another down the room.
- `wipe`: a sheet swept across the room by moving its aims. Here no aim moves; the firing moves.
- `room_chase`: one beam at a time, laser by laser round the ring. Here whole rows fire (6 to 16 beams), front to back, with mirror pairs together.
- `waterfall`: each laser steps through its own five beams with a lag per laser. Here every beam of a row fires at once and the lag is between rows, an eighth note.
- `call_response`: the left half for a bar, the right half for a bar, then all for two. Here the unit is a row by distance from the DJ and the step is an eighth note (the SIDES variant does split north and south, but each half still runs as a wave of rows).
- `ripple`: one beam of a fan lit at a time, inside a single laser. Here the ripple is across the room.
- `shockwave`: a ring opening for one beat, then three beats dark. Here two waves a bar and only one half bar in eight is dark.
- the `wave` sync mode: it lags each laser's aim while every laser fires on one shared half-beat grid. Here the lag is in the firing itself.
Also new: pars, washes and LED fire on the same rank as the lasers beside them.

## What it answers

Offender 4, sync modes that change aims but not timing (the timing strip shows the fire rolling). Offender 3, main flipping between every laser and toy-size groups (every laser, every bar). Directions (b) and (c: pars and washes bumping with the wave).

## Images

- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/kickwave/eclipse_filmstrip.png`: 8 top-down frames on the ECLIPSE plan, to scale, with every laser beam, head shaft and pool, strobe, par and LED state, and which landing spots carry a real light.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/kickwave/eclipse_timing.png`: every ECLIPSE emitter as a row (12 lasers, 12 heads, 6 strobes, 4 pars, 8 LED elements) against sixteenth steps, with the REDUCE MOTION version under it and the beam and landing-light counts against their limits.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/kickwave/stadium_filmstrip.png`: the same 8 frames on the stadium plan, with the block labels B1 to B8.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/kickwave/stadium_timing.png`: the stadium strip; each row is one block of one fixture group (every fixture in a block does the same), with REDUCE MOTION and the counts under it.

In all images blue stands in for the track's first colour and pink for its second; white is white. Grey marks are fixtures that are dark.

- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/kickwave/eclipse_variants.png`, `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/kickwave/stadium_variants.png`: one frame of each variant.
