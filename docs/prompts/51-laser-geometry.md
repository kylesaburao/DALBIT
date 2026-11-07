# Brief 51: lasers with a geometric anchor (discussion; answers so far)

The user, 2026-11-07: "there are patterns that look like a complete random mess and have no geometric anchor. I want laser effects that line up with actual raves on geometry and firing pattern, rather than lasers that randomly aim and hold the beam for very long durations. The geometry should be under levels such as multi laser groups from the emitter itself (fan out arc) or coordinated between emitters nearby, or the entire stadium as a whole".

Not yet a spec: the user is discussing it. The director's reading of today's code: looks are fields in each projector's own pan and tilt plane (`LaserLooks`), item 71 cut each laser to 1 beam so a fan look shows one ray of its fan, neighbours share no world target (only mirrored pairs and the ring chase relate projectors; tower shapes is the one world-anchored look), slow looks (negative space, curtain, rhythmic gate) hold for a whole cue, and rapid fire's random family and the independent relationship draw keyed random picks.

## The user's answers (2026-11-07, all the rec except item 4)

1. **The clutter limit:** "Limit beams, not lasers". About 40 beams on screen at most (for example 8 lasers with 5-beam fans, or 24 lasers with 1 beam for a stadium-wide shape); whole-rig bursts on peak drops stay. Replaces item 71's "1 beam per laser" and "at most 24".
2. **Three levels, by section:** an emitter's fan, a neighbour group (a tower's lasers or adjacent towers), the whole venue. Breakdowns: slow venue-wide sheets or halos. Build-ups: neighbour groups converging, speeding up. Drops: fans firing on the beat, venue-wide hits on downbeats.
3. **Longest still hold:** "About 2 bars": a still beam moves, blanks or changes shape within about 2 bars; shapes change on bar or phrase lines.
4. **Scope:** "Both venues", against the rec (stadium only). ECLIPSE takes the same three-level system; its proofs and golden change on purpose.
5. **Rapid fire and tower shapes:** "Fold them in". Rapid fire becomes fans firing in ordered chases on the beat, with no random picks; tower shapes stays as a venue-wide shape.
6. **Mirroring:** "Default, not forced". Neighbour and venue-wide looks mirror by default; looks that run round the ring (waves, halos) may go one way.
7. **Beams in a fan:** 5.
8. **REDUCE MOTION:** "One steady shape": a still venue-wide shape (a sheet or halo) that changes only on phrase lines with a slow fade; no firing, no flashes.

## The shape menu (the user, 2026-11-07)

9. **A laser's fan (5 beams):** all four moves: open and close (spread wide, snap narrow on the beat); sweep (the whole fan swings as one, side to side or up and down); ripple (beams light one after another across the fan and back); scissor (two halves swing past each other and cross).
10. **A neighbour group:** all four shapes: converge on one point in the air; a parallel sheet; one wide fan joined from the group's fans; an X with the next group, mirrored.
11. **The whole venue:** all four: a star over the stage (every beam meets one point above it); a laser ceiling (a flat sheet over the crowd's heads, slowly rising and dipping); a halo round the bowl with a wave of lit beams running round it; the tower columns (today's tower shapes).
12. **ECLIPSE's neighbour groups:** "Lasers on one truss or wall" (the rec): groups follow how the club's lasers are mounted.
13. **More fan moves:** cone (the 5 beams in a circle, a cone of light that can spin); height wave (beams rise and fall one after another across the fan); flicker chase (each beam blinks in turn on fast beats while the fan holds); roll (the fan turns round its centre like a propeller).
14. **More group shapes:** crossfire (groups on opposite sides fire beams that meet head-on over the middle of the floor); cage (two groups' sheets cross at an angle into a grid); group chase (lit beams run across the group's lasers one by one, then back); tunnel (the group's beams form a tube of light).
15. **More venue shapes:** sunburst (spokes from the bowl's centre); vortex (a spiral of beams turning slowly over the floor); light walls (upright curtains of beams ringing the floor); grid ceiling (two crossed sheets over the crowd).
16. **Changing shape:** "Snap on the downbeat" (the rec): the next shape hits exactly on a bar's first beat.
17. **Layering:** "Two layers in drops" (the rec): in drops, one venue-wide shape plus one fan or group layer together, within the ~40-beam limit; elsewhere one level at a time.
18. **Meeting points:** above the stage; over the floor's centre; a moving point that travels round the bowl to the music.
19. **Ceiling height:** "Just over heads" (the rec): a laser or grid ceiling sits a few studs over a standing player.
20. **The stands:** "Yes, some shapes" (the rec): sweeps, the halo and the sunburst reach the stands and balconies; nothing is aimed into faces.
21. **Research** (the user, 2026-11-07: "use sonnet agent to research laser patterns and firing patterns ... edm events, techno, modern"): a Sonnet research report feeds the spec; `docs/detail-notes/51-laser-research.md`.

## After the research (the user, 2026-11-07; `docs/detail-notes/51-laser-research.md`)

22. **Holds by genre** (replaces item 3): "Split by genre" (the rec). EDM and house tracks: a beam stays still at most about 1 bar. Techno tracks: up to 4 bars, only while another layer moves.
23. **Build-ups:** "Yes, with the dark beat" (the rec). Speed and density rise in steps every 2 bars; the last bar narrows to one sweep; one beat of darkness; then every laser hits the drop look together on beat one.
24. **Colour by section:** "Yes" (the rec). One colour (or white) in calm parts and build-ups; two or full colour only on drops; colour changes only on phrase lines. Techno tracks stay at one or two colours throughout. Palette and Lighting don't change.
25. **Rest:** "Yes" (the rec). After about 16 bars of high energy, a calm look for at least 4 bars; lasers dark in some quiet stretches, on for roughly two-thirds of a hard track.
26. **Ceiling height** (replaces item 19): "About 11 studs up", against the rec (just over heads). Every beam over the crowd, a ceiling included, stays at least about 11 studs above a standing player.
27. **Chase timing:** "Yes" (the rec). Chases step by 1/16 of a bar on fast tracks and 1/8 on slower ones, finishing within one bar.
28. **Haze timing:** "Yes" (the rec). Haze swells on the last bar of a build-up and eases back 2 to 4 bars after the drop, within the half density of brief 50 item 10.
29. **Hero and accent** (refines item 17): "Yes" (the rec). In drops, one hero shape on most lasers and one accent shape on at most about a quarter of them.

## Shapes by section (the user, 2026-11-07)

30. **Calm parts and breakdowns:** laser ceiling (slow sheet, gently rising and dipping); a slow halo (a still ring round the bowl, one wave crawling round it); a single slow fan (one laser per side, drifting); a tunnel (a group's tube, turning slowly).
31. **Build-ups:** converge, tightening each step; group chase, speeding every 2 bars; vortex, speeding each step; cone, closing toward a single beam before the drop.
32. **Drop heroes:** star over the stage; fans firing (open and close on the beat); crossfire; sunburst flashing on the beat.
33. **Drop accents (at most a quarter of the lasers):** flicker chase; scissor; light walls; grid ceiling (above 11 studs).
34. **Turning speed:** "Tied to bars" (the rec): one turn per 4 bars in calm parts, one per bar in drops, stepping up through a build.
35. **The moving meeting point:** "Jumps on phrase lines" (the rec): stage, floor centre, then round the bowl, snapping to a new spot every 4 or 8 bars.
36. **Genre looks:** "Yes" (the rec). Techno: ceilings, sheets, tunnels, slow scans, hard on/off hits, few colours. EDM and house: fans, stars, sunbursts, crossfire, big drop hits, full colour.
37. **Shape order:** "Set order per track" (the rec): each track has its own fixed order through its sections' shapes, the same every play.
38. **Older looks:** "Rebuild or retire" (the rec). Looks that fit a level are rebuilt on it (roof sweep as a venue sweep over the roof, pendulum as a group sweep); the rest are retired.
39. **STAFF's LASER SWEEP:** "As a venue shape" (the rec): it fires a whole-venue sweep from the new menu, snapping in on the next downbeat.
40. **The stadium roof:** "Sunburst and vortex" (the rec) reach across the roof's oak underside; other shapes stay lower. Supersedes brief 46 items 39 and 44's roof lasers.
41. **Peak-drop bursts:** "Star then sunburst" (the rec): every laser hits the star over the stage, then bursts into a full sunburst on the next beat. Supersedes brief 50 item 11 ("Keep it", the full strobe).
42. **More emitters** (the user, 2026-11-07: "Add in additional laser emitters if required to improve shape generation"): new laser emitters may be added in either venue where a shape needs them; placement comes to the user.
43. **Stadium centre cluster:** "Yes, on the DJ platform" (the rec): about 8 lasers in a ring on the DJ platform's top, aiming outward and up; the sunburst's spokes, the vortex and the star's centre come from here.
44. **Stadium edge ring:** "Yes, at the floor's edge" (the rec): about 12 lasers round the floor's rim, mounted at ceiling height (11 studs or more over a player), throwing level sheets across the bowl and upright walls.
45. **ECLIPSE emitters:** "Yes, same idea, smaller" (the rec): a few behind the DJ booth for the star and sunburst, and a few along the walls at ceiling height for sheets.
46. **The suspended ring rig** (the user, 2026-11-07: "there is an overhead circular ring rig suspended from the roof, so lasers that attempt to fire above or through it will have the shape disrupted"; beams stop at their first hit, `BeamCast`). "Design around it" (the rec): shapes below the rig stay under its underside; the roof shapes (sunburst, vortex) thread their beams through the open gaps between rings; an offline check proves every beam of every shape reaches its intended end unblocked, in both venues (ECLIPSE's own overhead rig included).
47. **Drop colour:** "Hero one colour, accent another" (the rec): the hero shape in the track's colour, the accent layer in a contrasting one; white only on hits.
48. **New emitters' look:** "Bars in today's finish" (the rec, after the user picked both): slim bar units with a row of lenses, in today's lasers' housing colour and finish, for both new sets in both venues.
49. **Edge mount:** "On short posts" (the rec): slim posts at the floor's rim lift each laser to ceiling height, spaced evenly.
50. **Track identity:** "Yes, a signature per track" (the rec): each track picks its own favourite hero shape and colour pair.
51. **ECLIPSE's beam limit:** "About 24 beams" (the rec); peak bursts go beyond it as in the stadium.
52. **REDUCE MOTION's shape** (refines item 8): "Laser ceiling" (the rec): a still sheet at 11 studs or more, fading to a new colour on phrase lines.
53. **STAFF:** "Add a laser shape row", against the rec (no new buttons): buttons that force a fan, group or venue shape, snapping in on the next downbeat; the pending outline of brief 49 applies.
54. **Shape length** (the user's own answer): "2,4,8 bars depending on energy genre etc": 2 bars in high-energy EDM drops and fills, 4 bars by default, 8 bars for calm sections and techno; always changing on those bar lines.
55. **The drop's first beat:** "One shared hit" (the rec): lasers, moving heads, strobes and CO2 land together, and nothing else changes on that beat.
56. **Between tracks:** "Fade to a slow halo" (the rec); the next track's first look snaps in on its first downbeat.
57. **Intros:** "Sparse calm look" (the rec): one slow fan per side or a faint ceiling, building only once the music does.

## The spec (the director, 2026-11-07, after the user's "keep asking 3 rounds of questions then start")

Items 1 to 57 are the spec, with the later item winning where two disagree (22 over 3, 26 over 19, 29 over 17, 52 over 8). The director's calls below are for the user to overrule.

### Shape and ownership

58. **One engine for both venues.** One venue-agnostic level engine (fan, group, venue), whose shapes are fields over world-space anchors (points, planes, rings) and each venue's rig as data: emitter ids, positions, pan and tilt spans, groups (a stadium tower's lasers, adjacent towers, ECLIPSE's truss or wall), mirror partners and the venue's anchors (the stage point, the floor centre, the bowl's halo ring, the 11-stud ceiling plane, the ring rig's gaps). No venue keeps its own copy of a look, as `BusColour` did for colour (brief 50 item 24). The builder applies the conceptual-first rule to the restructure of `Show/Lasers`, `LaserLooks`, `PatternPlan` and `TowerShapes`.
59. **Per-track data.** Genre is a Kit table keyed by track key (techno or EDM), defaulting from the key's name ("Techno" in the key is techno; everything else EDM) and overridable per track. The shape order (item 37), the signature hero and colour pair (item 50) and the section map (items 2, 30 to 33) derive from `TrackData`'s sections and phrases plus a stable keyed pick from the track key, with a small override table in Kit. No random draw at runtime.
60. **Shape length (item 54):** 2 bars in EDM drops and fills, 4 bars by default, 8 bars in calm sections and on techno tracks.
61. **Comfort binds every look:** the flash cap of 10 a second, `FlashGate` and the calm rate of brief 46 item 61, and REDUCE MOTION's no flashes. `flash_cap` and `FlashGate` aren't changed.

### The rig's new emitters (items 43 to 45, 48, 49)

62. **The contract first.** Before any geometry is built, the rig-data names are fixed in Kit: the stadium's DJ-platform ring (8), the edge ring (12, on posts at the floor's rim at 11 studs or more), ECLIPSE's booth set and wall set (a few each), with ids, positions, spans and groups. The engine is written and tested offline against these names while the geometry is built.
63. **Clearance check (item 46):** an offline geometric test, run with the suites (no Studio loop): every beam of every shape, from its emitter to its intended end, clear of the ring rig (its plan radii and hang heights) and of every built part the plan knows, and every beam over the crowd at 11 studs or more. The ring rig's heights are read from the plan data; if they aren't in it, that comes to the director.

### Delivery

64. **Ship what's ready.** The engine lands first on today's lasers (72 in the stadium, ECLIPSE's rig as built), through Rojo with no rebuild, with the shapes that today's emitters can throw. The new emitters follow in a Production/Stadium rebuild after the roof's MOONLIGHT turn, and in an ECLIPSE rebuild; the shapes that need them switch on with them.
65. **The proofs change on purpose.** `eclipse_proofs.sh` and `rave_golden.sh` will differ. The proof for this brief is: the dump diff is confined to the laser rows (nothing else in a frame moves), and the movement-data procedure (CLAUDE.md) keeps geometry, show plans and generated data in step. After the user approves the look in Play, the golden and dump references are re-recorded as part of the delivery, not before.
66. **Offline checks** for every track in both venues: beams on screen at most 40 (stadium) and 24 (ECLIPSE) outside peak bursts; no still beam longer than its genre's hold (item 22); shapes change only on their bar lines; no random draw in the laser path; lasers on for roughly two-thirds of a hard track with the rests of item 25.
67. **Supersessions.** This brief replaces brief 46 items 39 and 44 (roof lasers), 62 (rapid fire), 64 and 76 (tower shapes and turns), 71 (1 beam, 24 lasers, mirror everywhere), 79 (random pairs) and 82 (shape and fire spells), and brief 50 items 11 (the full strobe burst) and 16 (even halves). Their answer-check rows read "moved to 51".
68. **Owners.** b2: the engine, the section map, per-track data, the STAFF shape row (item 53), the haze coupling (item 28), the offline checks of item 66, the movement-data procedure for the engine's landing. b1: the rig-data contract (item 62, first, so b2 can start against it), the clearance check (item 63), the new emitters' geometry in both venues, the answer-check rows of item 67, and the rebuild preparation. b3 keeps the roof. Play: a new `playtest` subagent per run, one per venue after the engine lands, then after each rebuild.

## The rig-data contract (b1's survey at d5c9efeb)

69. **Clearance** (refines item 26; the user, 2026-11-07): "Stadium above heads, club lower" (the rec). Stadium: beams over the crowd stay 11 studs over a standing player's head (16.5 over the floor). ECLIPSE (ceiling 16): beams over the crowd stay just under its overhead rig, at least about 11 studs over the floor. Both are named values derived from `Plan.AVATAR_H` and the rig's heights.
70. **The director's calls, for the user to overrule:**
    - The DJ-platform ring sits low on the deck, without tall posts: the lens-height rule (`seoul_production_checks.py` LaserMinZ) gains a named exception for stage emitters that only aim upward; the clearance check still holds every beam over the crowd at item 69's height.
    - The ring rig's gaps reach the client as precomputed clear gap windows (radial band and azimuth ranges, at the built height and at the ripple's lowest), emitted by the generator; the cross members and hangers stay server-only.
    - The generator emits a Stands anchor from the terrace data.
    - The edge ring: its own 12 slim posts, evenly spaced, offset 7.5 degrees from the 24 monitor masts' 15-degree grid; the plan render comes to the director before building.
    - A Kit switch per new set: the generator always computes positions and runs the checks and the render, but emits the rows only at that set's rebuild.
    - b1 owns the render_plan.py edits for ECLIPSE's positions, with both plan checks passing.
71. **The director's calls on b2's module plan (2026-11-07), for the user to overrule:** the plan is approved in eight slices (0: the proofs' output hash split into laser and non-laser rows, landing SAME; 1 to 4: section map, track score, rig adapters, shape fields, engine and checks, each SAME; 5: the renderer swap in both venues; 6: the STAFF row and sweep; 7: the haze swell). The haze swell (item 28) applies in both venues, the stadium within brief 50's half density and ECLIPSE within its current values. `flash_cap`'s fixture assertions that name rapid fire and tower shapes are re-pointed to the new drop looks; its cap logic is unchanged.
72. **The proof, refined (the director's call, for the user to overrule):** lasers share the room's flash budget with heads, arches, strobes and events (`RoomShow`, `FlashGuard`), so a laser change may legitimately move other families' accepted flashes. Item 65's proof becomes: a second compile with the lasers removed prints every laser-free row, and those stay SAME after the swap; in the normal compile, laser-free rows may move only through the shared flash budget, and every track keeps the room rate at or under the cap of 10 (and the calm rate where it applies).
73. **Builds before every drop** (the user, 2026-11-07): "Yes, last 8 bars" (the rec). Where the analysis marks no build before a drop, the 8 bars before it act as one: two 2-bar steps up, the narrowing last bar, the dark beat, then the unison hit (item 23).
74. **b2's slice 1 calls (the director accepts them, for the user to overrule):** high energy is 0.85 of the track's loudest bar and quiet 0.6; chases step 1/16 at 135 BPM or more; dark stretches last at least 4 bars, take at most a third of a track and never fall in an intro; main sections use the menu shapes not assigned to calm, build or drop (sweep, ripple, height wave, roll, sheet, joined fan, X, cage, tower columns); techno drops' heroes are ceiling, sheet and tunnel, with no scissor accent; every drop opens on the track's signature hero and later drop slots walk the other heroes; the colour pair is the room's two accents; REDUCE MOTION's ceiling stays lit through dark bars.

## The placements (b1's plan renders, `docs/51-captures/stadium-emitters-plan.png` and `eclipse-emitters.png`, 2026-11-07)

75. **The stadium's DJ-platform ring** (refines item 43; the user): "10 lasers" (the rec): one between each pair of the 10 DJ approach lanes, all clear of the walks.
76. **ECLIPSE's north and south wall pairs:** "West half, as placed" (the rec).
77. **ECLIPSE's west wall lasers:** "Stand-off brackets" (the rec): short brackets hold each laser just off the acoustic panels.
78. **The director's calls, for the user to overrule:** the Deck aim's lowest tilt rises until the clearance check clears the DJs' heads (no unit moves); the stadium's Stands anchor is the concourse roof band inside the bowl (r 223 to 249, z 30 to 67), since no laser can reach the terraces outside the drum; ECLIPSE's ceiling is 12 studs (11 over its highest floor, the VIP ledge and DJ plinth), aligned in Kit; the four edge posts beside the moved masts by the stair wells stay where placed (2.5 studs clear).
79. **Where a beam ends** (the user, 2026-11-07): "First hit, like real lasers" (the rec). A shape's target is a waypoint: the beam carries on through it to its first hit, which every shape is designed to make an intended surface (a wall, the stands or concourse, the roof through the ring gaps, the rig's underside). No beam ends in mid-air, and the whole ray keeps item 69's clearance over the crowd, so meeting points are reached level or from below. Until the new emitters are built, today's lasers throw the shapes that meet this; the rest switch on with their rebuilds.
80. **The stadium's DJ podium for 4 DJs** (the user, 2026-11-07: "rescale the dj podium for 4 djs. determine how much smaller to make it"): a study is running; the DJ-platform laser ring (items 43, 75) waits on its outcome.
81. **ECLIPSE's stack lasers** (the director's call, for the user to overrule): their lenses sit 0.16 under the halo, so their beams can't both stay under the overhead band and clear a head on the west wall's climbable tops. The stacks stay under the band (`Rig.Aims.Stack`); a player who climbs those tops may stand in the beams (the user's "no player restrictions" rule). The booth and wall sets carry ECLIPSE's main shapes.
82. **The STAFF laser row** (refines item 53; the user, 2026-11-07): "3 chips: FAN, GROUP, VENUE" (the rec). A LASERS row; each press forces a shape at that level from the current section's menu, snapping in on the next downbeat and holding for the shape's length, with brief 49's pending outline. LASER SWEEP stays on the LIGHTS row as the venue-sweep force. Server: ClubLights writes LaserLevel and LaserAt on the venue's Configuration.
83. **Today's rig under item 79 (the director's calls, for the user to overrule):** the bowl's inner wall face at or above the clearance counts as an intended first hit (item 79 names "a wall"), with the whole ray clear over the crowd, so most stadium shapes run on today's lasers. ECLIPSE keeps today's laser looks until its Booth and Walls sets are built (item 45); the engine takes over there at that rebuild, since its two stack lenses sit in a 1.5-stud band under the halo where no shape fits. The engine's per-venue preparation (6 to 13 s of CPU measured) is made cheaper, then spread over frames, with no persisted cache.
84. **The DJ-platform lasers on brief 53's deck** (replaces items 43 and 75's count; the director's call, sent to the user as a plan render for overrule): 8 lasers at r 9.52 m on the 36-degree slots the two CDJ sets leave free (archive 18, 54, 126, 162, 198, 234, 306, 342), four in each walk sector, mirrored half a turn apart, each on a 1.2 m post so its underside sits level with the parapet's top (lens 13.08 studs over the floor), facing outward, panning 36 degrees either side. Least clearances: parapet 0.17 m, DJ walk 0.18, walkway ring 0.90. The DJ walk's width is confirmed with b3 before building.
85. **When an emitter takes a shape** (b2's call, accepted by the director, for the user to overrule): an emitter takes a shape when at least 90% of its sampled beams pass the checks (`Kit` `Select.PassShare`); its beams that fail stay dark.
86. **The bowl's glazing as a beam end** (b2's call, accepted by the director, for the user to overrule): the bowl's enclosure over the stands band (the glazing up to the roof) counts as an allowed first hit, like a wall (item 83).
87. **No beam tracing in game** (the user, 2026-11-07: "WHY are we doing this", on the engine's per-venue preparation; the director's call). The engine's prepare casts and per-frame ray test only depended on Kit, the plan, fixed geometry and track data, so they go. Item 63's offline check becomes strict: every emitter a shape picks must clear every beam on every frame of every track, enforced by the suites, and a shape that fails is fixed in its field or menu rather than tolerated. Picks come from a cheap rule that the suite proves. The game keeps only today's `BeamCast` for each beam's length to its first hit (the one step that needs the live world). Nothing is stored or generated. This replaces item 85's 90% share and item 83's preparation sentence; slice 5a's prepare-cost work is dropped.
88. **No invented checks** (the user, 2026-11-07: "Please stop all of these arbitrary checks"). The 0.54 lit-share floor (no brief set it) and item 85's pass share are dropped. The laser checks keep only what the user's answers set: the beam limits (items 1, 51), clearance over the crowd (item 69), designing around the ring rig (item 46), the genre holds (item 22), bar-line changes and no random draw (item 59), and the flash cap (item 61). Item 66's "roughly two-thirds" stays a description of the rests, not a gate. The rule for every area is in `docs/ops/rules.md` "No invented checks".
