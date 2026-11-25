# Firing proposals: index

Six patterns, each one coordinated picture across every fixture type (lasers, moving heads, strobes, pars and washes, LED, landing light), at both venues, and the coordination layer they all sit on. Together they cover a whole track.

Everything here was generated from one data description of each pattern (`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/src/patterns.py`): the diagrams, the timing strips and the limit numbers in each README come from the same data, checked by `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/src/plots.py` (`check`). Venue plans and fixture positions are the survey's (`firing/survey`), to scale. In all images blue stands in for the track's first colour and pink for its second; white is white.

## The proposals

| Proposal | Section | Leads | In one line | Folder |
|---|---|---|---|---|
| **RUNWAY** | intro, outro | heads | Intro and outro. The heads lay rows of light from the DJ outward, one row a bar, then the DJ's lasers open a flat sheet from the centre out. The outro runs it backwards. | `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/runway/` |
| **CAROUSEL** | main (odd 8-bar phrases) | heads | Main, heads lead. A ring of beams fences the floor (the tunnel round the floor) and one pointer of light walks round the room in eighth notes: a block of heads on the beat, the next side of the fence on the off-beat. | `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/carousel/` |
| **KICK WAVE** | main (even 8-bar phrases) | lasers | Main, lasers lead. Aims stay still and the firing travels: the DJ's fan, then each pair of side lasers in turn down the room, an eighth note apart, twice a bar. Pars and LED fire with the same rank. | `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/kickwave/` |
| **RISER** | build | strobes | Build, strobes lead. The strobes climb from quarter notes to eighths to sixteenths while every laser closes an iris onto a point in front of the DJ and the heads glide their pools to it; the last beat is black for the whole rig. | `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/riser/` |
| **BURST** | drop | every fixture for the hit, then lasers | Drop. One white hit from every fixture on the drop's downbeat, a wave of light out from the DJ with the pools flying out under it, then a held drop look: the DJ's full 24-beam fan on beats 1 and 3, half the fan plus the side lasers' rungs on beats 2 and 4. | `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/burst/` |
| **CANOPY** | breakdown | lasers | Breakdown. One flat sheet of 20 beams from the DJ just over heads (a 24-beam tent from the rig in the stadium), with a slow wave crossing it group by group, stepped on the sixteenth grid; strobes pop one at a time round the ring on the off-beats; pars sweep between the two colours. | `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/canopy/` |

Each folder holds `README.md`, `eclipse_filmstrip.png`, `eclipse_timing.png`, `stadium_filmstrip.png` and `stadium_timing.png`. Also: `runway/eclipse_outro.png` and `runway/stadium_outro.png` (the outro), `carousel/*_variants.png` and `kickwave/*_variants.png` (one frame per variant), `canopy/stadium_side.png` (the stadium tent in section).

## Whole-track storyboards and order maps

- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/storyboard_eclipse.png`: a real ECLIPSE track (EclipseIndustrialHeartbeat) end to end: a key frame of each pattern, the one section list, the pattern each section plays, and the job (lead, support, hold, dark) of each fixture type, with the drop downbeat as one line through every lane.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/storyboard_stadium.png`: the same for a real stadium track (StadiumOverdriveRave).
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/orders_eclipse.png`: ECLIPSE's rows, quarters, the fence and the eight CAROUSEL stations.
- `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1ecd9053-7ce5-459c-be9e-240145908bcd/scratchpad/firing/proposals/orders_stadium.png`: the stadium's blocks B1 to B8, the rings and laser hoops, and the two head looks.

## The coordination layer

1. **One clock.** The track's beat grid drives everything. Every rate is a whole fraction of a beat; the finest step is a sixteenth note; patterns start and end on bar lines, change on 8-bar phrase lines, and every lap is a whole number of beats that divides the bar or the phrase. Nothing runs on seconds.
2. **One song analysis.** One section list per track, the lasers' section map, read by every fixture type. The heads' scene plan, the cone looks, the strobes, the pars and the LED stop reading their own cue lists. There is one drop downbeat for the whole rig.

   | Section map says | Pattern | Leading layer |
   |---|---|---|
   | `intro` | RUNWAY | heads |
   | `main`, phrases 1, 3, 5 ... of the section | CAROUSEL (one of three variants, fixed per track) | heads |
   | `main`, phrases 2, 4, 6 ... of the section | KICK WAVE (one of three variants, fixed per track) | lasers |
   | `build` | RISER | strobes |
   | `drop` | BURST | every fixture for the hit, then lasers |
   | `calm`, `rest` | CANOPY | lasers |
   | last 8 bars of the track | RUNWAY reversed (the outro) | heads |
   | `between` | hold the outro's last frame | none |

   Phrases count from the section's first bar. An intro, main or breakdown section shorter than 8 bars does not start its own pattern: the rig holds the look of the section before it, or the base look (heads at COLUMNS or RINGS, pars and LED at base level) if there is none. Builds and drops always play RISER and BURST. A section whose length is not a whole number of 8-bar phrases ends in a partial phrase, and the same rule covers it: the leftover bars do not start the next pattern. The pattern of the phrase before them plays on to the section line, its cycle, direction and colours carrying on, and stops on that bar line wherever its cycle has reached (a 12-bar main is 12 bars of CAROUSEL, never 8 of CAROUSEL and a 4-bar KICK WAVE; a 20-bar main is 8 of CAROUSEL and 12 of KICK WAVE). The outro has precedence over the section map: the track's last 8 bars always play RUNWAY reversed, whatever section the map names there. A section the outro line falls inside is measured to that line: if under 8 bars are left of an intro, main or breakdown it does not play its pattern and the rig holds the look before it up to the line; if 8 bars or more are left it plays its pattern to the line. A build or drop the line falls inside plays up to it; a build or drop that would start inside the last 8 bars does not play, the one exception to builds and drops always playing. Precedence, highest first: the outro, then builds and drops, then the short-section and partial-phrase rule. The storyboards follow these rules.
3. **One leading layer per section.** The leader draws the picture; supporters fire in the leader's order; the rest hold a still base look. About half the rig is holding at any time, and every pattern has a breather: a dark half bar, a black beat, a held base, or dark strobes.
4. **Named orders, no per-fixture randomness.**
   - ECLIPSE rows (front to back from the DJ), quarters (E, N, W, S round the room by the north side), the mirror line (the room's centre line), front and back pairs of pars, the strobes' ring order (outer 45, 135, 225, 315; inner 90, 270).
   - Stadium blocks B1 to B8: eight slices of the bowl, one per pylon, each the bearings nearest that pylon, numbered from the stage front by rising bearing. Every laser, head, LED bar and wash belongs to the block its bearing falls in, and every fixture in a block does the same thing, so a 72-head rig reads as eight big units. Front half: B7, B8, B1, B2.
   - Stadium rings by radius from the stage (deck r 32, inner laser ring r 53, LED bars r 67, head rings r 89, 115, 139, outer laser ring r 145, pylons r 165 to 183, rim and washes r 220), used for waves out from the stage.
   - Phase rules used: unison, odd and even, a full-turn chase over the order, a half-cycle wave, mirror from the centre out, blocks.
5. **One colour pair.** Lasers and lamps take the same two colours from the track; white is for hits and strobes only.
6. **Head looks and head moves.** Heads hold named positions and change them on bar lines. ECLIPSE: COLUMNS (straight down), CROWN (pools three tenths in toward the floor centre), SPREAD (three tenths out). Stadium: RINGS (four circles round the stage), SPIRAL (those circles twisted into arms), ONE RING (all 48 ring heads on one circle of radius 120, pylon heads on a second) and TIGHT RING (that circle drawn in to 100). Every stadium look is one figure centred on the stage. A change every head makes together by one rule is a lit sweep timed in beats that lands on the bar line, with no dark time: the crown closing every bar in CAROUSEL, the pools spreading every 2 bars in KICK WAVE and BURST, the glide to the DJ across RISER, the fly-out from the DJ in BURST. Sweeps are sized to the caps the user set, 1.5 times today's: 180 degrees a second pan, 135 tilt, 2700 degrees a second squared (today's values: Kit.luau:2884-2885; the moments' acceleration, Kit.luau:8090-8093). The largest is 68 degrees of tilt, which needs 0.55 s and is given 0.99 s; every pattern's README has its table. Only a change between unrelated looks at a section line is made dark, in the time that move needs. The heads' BASELINE scan and the hash-picked cone looks are not used.
7. **Landing light.** See below.
8. **Flashes.** The finest step is a sixteenth note (bpm / 15 a second: 10 a second at ECLIPSE's fastest 151 bpm, 13 at the stadium's fastest 194), so the 20-a-second limit is reached only at 300 bpm; above that, sixteenth-note stages fall back to eighth notes. The existing flash guard stays behind this.
9. **REDUCE MOTION.** Every pattern has a version with no flashes, no strobes and no white: the picture is held and levels fade over 4 beats or longer. Each timing strip shows it under the normal one.

## Variants for the main sections (the user: "Add variants")

- CAROUSEL: ROUND (one pointer, a full turn), MIRROR (two pointers leave station 1 together, one each way, meet at the back and return), OPPOSITES (two pointers half a turn apart). The phrase-by-phrase reversal applies to ROUND and OPPOSITES (each pointer turns the other way); MIRROR is its own mirror image and has none.
- KICK WAVE: OUT (every wave runs from the DJ outward), BOUNCE (the beat-1 wave runs out, the beat-3 wave runs back in), SIDES (the beat-1 wave fires the north half in ECLIPSE or the front half in the stadium, the beat-3 wave the other half; the DJ's fan, or the deck fan, splits with the rest, and only the LED on the centre line, or the stadium's whole LED rings, fire in both halves; the half that sits out alternates, bar 2 dropping its beat-3 wave and bar 4 its beat-1 wave, so each half fires 3 of its 4 waves in 4 bars).
- Which variant a track plays is fixed by the track, never picked at random and never changed mid-track: variant number = the track's place in its venue's playlist (the Kit's playlist order, counted from 0) modulo 3, so neighbouring tracks in a set differ and the same track always looks the same. CAROUSEL uses that number as it is and KICK WAVE uses it plus 1 (modulo 3), so a track's two main looks are not always the same pairing. All variants keep the same clock, orders and limits, and none lights more beams than the version drawn in the strips: CAROUSEL's three all hold the same 10 (ECLIPSE) or 32 (stadium) beams; KICK WAVE's OUT and BOUNCE peak at 16 of 24 and 28 of 40, and SIDES at 8 of 24 and 15 of 40, about half of OUT's rank for rank. The checker passes each one at both venues.
- One frame of each: `carousel/eclipse_variants.png`, `carousel/stadium_variants.png`, `kickwave/eclipse_variants.png`, `kickwave/stadium_variants.png`.

## Landing light

- A real light per lit landing spot: a shadowed SpotLight of Angle 60 on the head's own beam line, at d = r / tan(Angle/2) back from the spot (r = 8 gives 14 studs in ECLIPSE; the stadium cone's landing radius of about 12 gives 21), so dancers are lit from the fixture's side. Brightness 6 to 10, stated per pattern, never enough to blow faces out. A PointLight over the spot is the fallback. Never a narrow spot: its floor patch moves in visible grid steps.
- No drawn disc under a real light. Up to 64 shadowed lights per player (the user's budget): the lit spots nearest the player's character get them; a spot beyond the 64 keeps a toned-down drawn pool.
- ECLIPSE: 12 head spots and the 4 pars' own lights, 16 in all. Fix for today's stepping: the head's lens light narrows to Angle 20 on a burst and its floor patch steps; the wide landing spot above takes over the floor lighting and the narrow shaft stays a drawn beam.
- Stadium: 72 heads, so the 64 nearest lit spots are real and at most 8 far ones keep a drawn pool. The stadium has 72 moving heads today: `studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau` holds 72 rows with `Family = "Head"` (the first at line 196), and `studio/club/client/SeoulManifest.luau:134-144` builds the head list from exactly those rows. The figure of 168 is the earlier plan (`docs/detail-notes/45-precomputed-shows/tools/profile_prepare.luau:74` calls it "the original Hanmadang manifest"; `docs/prompts/45-precomputed-shows.md:34`). The budget sum stands: 64 real lights for the 64 lit spots nearest the player, 8 far spots on a drawn pool. If a larger plan returns, the same nearest-64 rule applies unchanged.
- The patterns suit it: heads hold positions between sweeps and an Angle 60 light follows a sweep smoothly; in CANOPY and RUNWAY the pools are still throughout, which is where dancers' shadows read best.

## How each worst offender is answered

| Offender (survey) | Answer | Where to see it |
|---|---|---|
| The heads' random BASELINE scan with the cone looks | Heads hold named looks and change on bar lines in every section; in main they lead CAROUSEL with a beat chase by quarters or blocks | `carousel/*_filmstrip.png`, every timing strip's heads rows |
| Lasers and lamps on two readings of the song | One section list for every fixture type; one drop downbeat | `storyboard_*.png` (the white line through every lane), `riser/*_timing.png` into `burst/*_timing.png` |
| Main flipping every 4 bars between every laser and toy-size groups | Main is two whole-room looks alternating by 8-bar phrase: CAROUSEL (10 of ECLIPSE's 12 lasers, 32 beams in the stadium, held) and KICK WAVE (every ECLIPSE laser, 60 stadium lasers, every bar) | `carousel/`, `kickwave/` |
| Sync modes that change aims but not timing | KICK WAVE: aims fixed, the firing travels a rank every eighth note; CAROUSEL: a chase in time round eight stations | `kickwave/*_timing.png` (the diagonal), `carousel/*_timing.png` |
| Strobes with no build-up | RISER: quarter, eighth, sixteenth stages with a phase rule each, then a shared black beat; CANOPY adds breakdown sparkle; BURST one flash a bar | `riser/*_timing.png` |
| Stadium ring heads never reading bowl-wide | Every stadium head look is one figure centred on the stage (RINGS, ONE RING), and heads act by block | `orders_stadium.png`, `carousel/stadium_filmstrip.png` |
| The unrelated drop accent | BURST's second layer is the answer to the first: the side lasers (or the pylon and outer hoops) reply to the DJ's fan on beats 2 and 4 in the second colour | `burst/*_filmstrip.png`, `burst/*_timing.png` |
| Also: sweep and height_wave hairball, zigzag and starfield scatter, shockwave's dark beats | Not used; KICK WAVE, CANOPY's ordered sparkle and BURST's never-dark drop look take their places | |

## The four directions and landing light

| Direction | Patterns |
|---|---|
| (a) heads choreographed all night | every pattern: seven named looks, changed by lit sweeps on bar lines; heads lead RUNWAY and CAROUSEL, glide to the DJ in RISER and fly out in BURST |
| (b) heads and lasers as one picture | CAROUSEL (one pointer made of both), RISER (both close on the DJ), BURST (one hit, one wave), KICK WAVE (shared ranks) |
| (c) strobes and washes | RISER (build-up), CANOPY (breakdown sparkle, colour sweep), BURST (full-room white hit), CAROUSEL and KICK WAVE (pars and washes bumping) |
| (d) more laser shapes | CAROUSEL (the beam tunnel round the floor: the fence and the three hoops), CANOPY (the ceiling sheet over heads), RISER into BURST (beams meeting on the DJ, then bursting out) |
| real landing light | all six; rule above |

## Checker results (both venues, each venue's fastest tempo)

| Pattern | Venue | Tempo checked | Worst flashes a second (limit 20) | Beams peak / cap | Beams, REDUCE MOTION | Lowest beam / clearance | Real landing lights / 64 |
|---|---|---|---|---|---|---|---|
| RUNWAY | ECLIPSE | 151 bpm | 1 | 12 / 24 | 12 / 24 | 12.0 / 12.0 | 16 |
| RUNWAY | HANMADANG | 194 bpm | 1 | 24 / 40 | 24 / 40 | 19.3 / 16.5 | 64 |
| CAROUSEL | ECLIPSE | 151 bpm | 1 | 10 / 24 | 10 / 24 | 12.0 / 12.0 | 16 |
| CAROUSEL | HANMADANG | 194 bpm | 2 | 32 / 40 | 32 / 40 | 17.8 / 16.5 | 64 |
| KICK WAVE | ECLIPSE | 151 bpm | 2 | 16 / 24 | 22 / 24 | 12.0 / 12.0 | 16 |
| KICK WAVE | HANMADANG | 194 bpm | 2 | 28 / 40 | 32 / 40 | 17.8 / 16.5 | 64 |
| RISER | ECLIPSE | 151 bpm | 10 | 12 / 24 | 12 / 24 | 12.0 / 12.0 | 16 |
| RISER | HANMADANG | 194 bpm | 13 | 28 / 40 | 28 / 40 | 26.1 / 16.5 | 64 |
| BURST | ECLIPSE | 151 bpm | 3 | 24 / 24 | 24 / 24 | 12.0 / 12.0 | 16 |
| BURST | HANMADANG | 194 bpm | 4 | 40 / 40 | 40 / 40 | 17.8 / 16.5 | 64 |
| CANOPY | ECLIPSE | 151 bpm | 1 | 20 / 24 | 20 / 24 | 12.0 / 12.0 | 16 |
| CANOPY | HANMADANG | 194 bpm | 1 | 24 / 40 | 24 / 40 | 27.5 / 16.5 | 64 |

Also checked for every pattern at both venues: no laser turns more than 90 degrees from its facing or above its Kit tilt limit; REDUCE MOTION has no strobe, no white and no level rise faster than a 4-beat fade; in the stadium every fixture in a block does the same thing.

## Confirmed from the code, and what is still assumed

- Confirmed: the ECLIPSE halo is addressable as arcs (HaloShow.luau:10-17, 271-272; EclipseManifest.luau:149-163).
- Confirmed: the stadium's outer-ring lasers are the Kit's `Down` aim class (`LowRule = Clearance`, High 7 degrees, Kit.luau:9735-9739), and the clearance rule (LaserAimWorld.luau:12-20, 76-78) lets a lens at r 145 and 99 studs up dip atan((99 - 16.5) / sqrt(223.3^2 - 145^2)) = 25.9 degrees. The patterns ask for 11 to 12 degrees (RISER's iris, CANOPY's tent).
- Confirmed: 72 stadium heads (see Landing light).
- Head sweeps assume the user's 1.5 times caps (180 and 135 degrees a second, 2700 degrees a second squared) apply to the ordinary heads in both venues.
- Stadium pylons stand at r 165 to 190 and reach 76 studs up. No pattern fires a low beam inward from the floor rim; rim lasers fire only post to post along the rim.
- The 32 stadium pylon lasers that face the stands and the speakers are unused by these patterns.
- The playlist order used for the variant pick is the Kit's playlist for the venue; if a playlist is reshuffled at run time, the pick should use the track's fixed index in the Kit list, not its place in the shuffle.
- Today's strongest pictures (the strobe lattice, the star, the heads' moments) can stay as specials for a track's peak drop, started on the same downbeat as BURST's hit.
