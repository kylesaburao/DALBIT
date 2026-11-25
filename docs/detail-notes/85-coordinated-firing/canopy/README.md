# CANOPY

Breakdown. One flat sheet of 20 beams from the DJ just over heads (a 24-beam tent from the rig in the stadium), with a slow wave crossing it group by group, stepped on the sixteenth grid; strobes pop one at a time round the ring on the off-beats; pars sweep between the two colours.

## When it plays

Breakdowns (the section map's `calm` and `rest`). Both venues.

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

- **Lasers (lead).** One sheet: Booth1-4, five beams each, 20 beams spread evenly 55 degrees either side of straight down the room, all in the first colour, all starting at 12 studs. A wave crosses the sheet from the south edge to the north edge in four groups of five beams, one Booth laser a group (Booth1, then Booth2, Booth3, Booth4). The wave is a step table of 32 steps, a sixteenth note a step, so one cycle is 2 bars (the table is under "Phase rule and fixture order"). On each sixteenth-note line a group takes the next step's level and far-end height and holds both for the whole sixteenth; nothing changes between the lines. Each group reads the table 4 steps (one beat) behind the group to its south. Levels step between 0.25 and 0.95 and far ends between 12.5 and 15.5 studs, by at most 0.07 of level and 0.3 studs a step. No beam ever goes out. Stacks and Walls stay dark.
- **Heads (hold).** CROWN at 0.25 in the first colour, steady.
- **Strobes (sparkle).** One low flash (0.35) on every off-beat, the four outer strobes in turn round the ring, one lap a bar; the two inner strobes flash together on the downbeat of every second bar.
- **Pars.** Level 0.5; the colour steps from the first colour to the second and back over 4 bars by the same table, an eighth note a step (the table's last row is the share of the second colour); the back pair reads 8 steps (4 beats, a quarter cycle) behind the front pair.
- **LED.** Halo, inner ring and corona hold at 0.3, the LED wall at 0.4, first colour.
- **Landing light.** 12 dim held pools with real lights; 16 lights with the pars. Still pools under a quiet room: dancers' shadows read here.

## What each fixture does: HANMADANG stadium

- **Lasers (lead).** A tent of beams hung from the rig: the outer ring's 12 lasers (r 145, 99 studs up; the Kit's `Down` aim class), two beams each (24), each 12 degrees below level and turned 25 and 45 degrees to the same side of the line to the stage. In section (`stadium_side.png`: each beam's height against its distance from the stage centre line) the twelve beams of each turn fall on one curve, so the straight beams form two nested waisted surfaces round the stage, like cooling towers: they leave the rig at 99 studs, pass nearest the stage at 71 to 77 studs up, and are down to 26 studs at their lowest, by the far edge of the floor. Seen from any one seat it reads as a woven roof of beams sloping down across the bowl, not a flat sheet. From above the same beams draw a twelve-pointed rosette with an open eye about 120 studs across over the stage. The level steps between 0.25 and 0.95 by the same 32-step table as ECLIPSE, here an eighth note a step, so one cycle is 4 bars. It runs as a wave round the bowl by block: each block reads the table 4 steps (2 beats) behind the block before it, so the eight blocks make one full turn. Levels change only on eighth-note lines and hold between them; the aims never move. Beams end at their first hit beyond the floor (a far pylon, the fascia or the stands). The floor rim's lasers are not used: level beams from the rim would meet the pylons.
  The 12-degree dip is inside the lasers' reach: the Kit gives the `Down` class `LowRule = Clearance` and High 7 degrees (Kit.luau:9735-9739), and the clearance rule (LaserAimWorld.luau:12-20, 76-78) allows a dip of atan((99 - 16.5) / sqrt(223.3^2 - 145^2)) = 25.9 degrees for a lens at r 145.
- **Heads (hold).** ONE RING at 0.25 in the first colour.
- **Strobes: LED bars (sparkle).** One low flash on every off-beat, one block at a time round the bowl, a lap every 2 bars.
- **Washes.** Level 0.5; the colour steps between the two colours over 4 bars by the same table, an eighth note a step; the back four blocks read 8 steps (4 beats, a quarter cycle) behind the front four.
- **LED strip rings.** Hold at 0.3.
- **Landing light.** 72 dim held pools; the 64 nearest the player have real lights.
- **Lasers not used.** The 32 pylon lasers that face the stands and the speakers (the wall and speaker sets) stay dark in this pattern, as do any laser groups not named above.

## Phase rule and fixture order

Lasers, ECLIPSE: a half-cycle wave over four groups of five beams (one Booth laser a group, south to north). The groups sit at 0, 45, 90 and 135 degrees of the cycle: 4 steps, one beat, apart in a cycle of 32 sixteenth-note steps (8 beats). Lasers, stadium: a full-turn wave round the eight blocks (0 to 360 degrees), 4 steps, 2 beats, apart in a cycle of 32 eighth-note steps (4 bars). Strobes: a chase round the four outer strobes on the off-beats (a bar a lap) or round the eight blocks (2 bars a lap). Pars and washes: front half then back half, 8 eighth-note steps (4 beats, a quarter cycle) apart, 16 beats a cycle.

**The step table.** Every moving value in this pattern is read from one table of 32 steps, and changes only on a step line: a sixteenth-note line for the ECLIPSE sheet, an eighth-note line for the stadium tent and for the pars and washes at both venues. A value is held flat for its whole step. Steps 0 to 16 are below; steps 17 to 31 climb back by the same values (step 32 - k equals step k). The timing strips draw each group's level as a staircase under the strip, with every riser on a gridline.

| Step | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Wave value | 1.00 | 0.99 | 0.96 | 0.92 | 0.85 | 0.78 | 0.69 | 0.60 | 0.50 | 0.40 | 0.31 | 0.22 | 0.15 | 0.08 | 0.04 | 0.01 | 0.00 |
| Level | 0.95 | 0.943 | 0.922 | 0.894 | 0.845 | 0.796 | 0.733 | 0.67 | 0.6 | 0.53 | 0.467 | 0.404 | 0.355 | 0.306 | 0.278 | 0.257 | 0.25 |
| Far-end height, ECLIPSE (studs) | 15.5 | 15.47 | 15.38 | 15.26 | 15.05 | 14.84 | 14.57 | 14.3 | 14 | 13.7 | 13.43 | 13.16 | 12.95 | 12.74 | 12.62 | 12.53 | 12.5 |
| Level, REDUCE MOTION | 0.77 | 0.767 | 0.756 | 0.743 | 0.719 | 0.695 | 0.665 | 0.634 | 0.6 | 0.566 | 0.535 | 0.505 | 0.481 | 0.457 | 0.444 | 0.433 | 0.43 |
| Second colour in the pars and washes | 0.00 | 0.01 | 0.04 | 0.08 | 0.15 | 0.22 | 0.31 | 0.40 | 0.50 | 0.60 | 0.69 | 0.78 | 0.85 | 0.92 | 0.96 | 0.99 | 1.00 |

## Worst case against the limits

Counted by a checker from the same data the diagrams are drawn from, at each venue's fastest track tempo. A flash is any jump up in level of a quarter or more, or a turn to white.

| Check | ECLIPSE | HANMADANG |
|---|---|---|
| Fastest tempo the venue plays | 151 bpm | 194 bpm |
| Flashes a second at that tempo, worst emitter of each type (limit 20) | lasers 0, heads 0, strobes 1, pars/washes 0, LED 0 | lasers 0, heads 0, strobes 1, pars/washes 0, LED 0 |
| Laser beams lit at once, peak | 20 of 24 | 24 of 40 |
| Laser beams lit, REDUCE MOTION | 20 of 24 | 24 of 40 |
| Lowest point of any beam over the floor | 12.0 studs (clearance 12.0) | 27.5 studs (clearance 16.5) |
| Widest turn of a laser from its facing (limit 90) | 55 degrees | 45 degrees |
| Real shadowed landing lights per player, peak (budget 64) | 16 (12 head spots and the 4 pars) | 64 (of 72 lit spots; the rest keep a toned-down drawn pool) |
| REDUCE MOTION: flashes, strobes, white | none | none |
| Colours | the track's two colours and white | the track's two colours and white |
| Lighting settings | unchanged | unchanged |

The finest step anywhere is a sixteenth note, which is bpm / 15 a second: it reaches the 20-a-second limit only at 300 bpm. If a track ever exceeds 300 bpm, sixteenth-note stages fall back to eighth notes; the room's existing flash guard stays in place behind this.

Landing-light brightness for this pattern: 6, steady.

## Head moves

The heads hold one look for the whole pattern: no moves.

## Fits the engine

- Lasers are the existing beam emitters; aims are held (only levels and colours change) except where a step is stated, so few beams move in any frame.
- Landing lights are SpotLights of Angle 60 with Range a little over their distance (about 16 studs in ECLIPSE, 23 in the stadium), far inside the 120-stud maximum; shadowed, at most 64 per player.
- Strobes, pars, washes and LED use the fixtures that exist today. No Lighting property changes.
- Beams end at their first hit, as today.

## REDUCE MOTION

A stepped fade: the sheet keeps its wave at half depth, by the same step table (levels 0.43 to 0.77, at most 0.034 a step, a 2-bar cycle in ECLIPSE and a 4-bar cycle in the stadium), with the far ends held level at 13 studs; no strobe sparkle; pars and washes hold the first colour.

## Nearest existing sequence, and what is new

Each nearest sequence today, and the difference:
- `ceiling`: 12 beams, one from each laser on every wall, crossing at one height and bobbing together. Here every beam comes from one side (ECLIPSE) or one ring (stadium), 20 or 24 of them, and a wave travels across the groups.
- `sheet`: one neighbour group's beams (two lasers in ECLIPSE) spread along a line and drifting across the floor. Here the sheet is fixed, room-wide, and only its level and far-end height move.
- `height_wave`: each beam nods 8 degrees, all in unison at one beam a laser. Here the rise and fall runs across the sheet group by group, a beat apart.
- `grid_ceiling`: two crossed ceiling sheets. Here one sheet, nothing crossing it.
- `slow_fan` and `starfield`: slow single-beam drift and scattered single beams. Here the calm movement is one ordered wave, and the sparkle moves to the strobes in ring order on the off-beats.

## What it answers

Directions (c: breakdown sparkle; pars and washes sweeping colour) and (d: the ceiling sheet over heads). Real landing light on held pools. Also replaces `starfield` and `slow_fan`, the survey's scattered and drifting calm looks.

## Images

- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/canopy/eclipse_filmstrip.png`: 8 top-down frames on the ECLIPSE plan, to scale, with every laser beam, head shaft and pool, strobe, par and LED state, and which landing spots carry a real light.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/canopy/eclipse_timing.png`: every ECLIPSE emitter as a row (12 lasers, 12 heads, 6 strobes, 4 pars, 8 LED elements) against sixteenth steps, with the REDUCE MOTION version under it and the beam and landing-light counts against their limits.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/canopy/stadium_filmstrip.png`: the same 8 frames on the stadium plan, with the block labels B1 to B8.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/canopy/stadium_timing.png`: the stadium strip; each row is one block of one fixture group (every fixture in a block does the same), with REDUCE MOTION and the counts under it.

In all images blue stands in for the track's first colour and pink for its second; white is white. Grey marks are fixtures that are dark.

- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/canopy/stadium_side.png`: the stadium tent in section (height against distance from the stage), to scale, with the clearance line.
