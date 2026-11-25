# Brief 85: coordinated firing for lasers and lamps (ECLIPSE and HANMADANG)

## The user's request (2026-11-24)

- "I want to elaborate more visual improvements to the light lamp and laser firing patterns in ECLIPSE and HANMADANG"
- "The idea is coordination over seemingly random visual spam"
- "In parallel, get the roblox implementation started. Develop the generic modules and code that can be fitted with
  the patterns and sequences later"

## Owner

The **lasers** builder (`docs/builders/lasers.md`: the laser and show engine). This brief also reaches the heads,
strobes, pars, LED and landing light in `studio/club` (the ECLIPSE rig and the stadium's), so lasers owns those show
paths for this brief and tells the area owners of any file it changes outside its own.

## The research (session scratchpad, not in git; the director passes the path)

`firing/` in the director's scratchpad: `survey/INDEX.md` (today's sequences and the worst offenders),
`research/REPORT.md` (how real consoles coordinate), `roblox-research/REPORT.md` (engine limits),
`proposals/INDEX.md` (the coordination layer and six patterns, still being judged). The patterns are NOT the spec yet:
this brief builds only the generic layer they plug into.

## The user's answers

1. **Directions:** all four: moving heads choreographed all night; heads and lasers as one picture; strobes and washes
   (build-ups, breakdown sparkle, a full-room white hit on drop downbeats, pars and washes on the beat); more laser
   shapes.
2. **Real landing light:** "right now it views as some generic bright texture with no true world interaction".
   Budget: "Bump it up to 24 shadowed for extra working room", then "bump limit to 64 shadowed lights. don't bother with
   playtest for performance".
3. **Main sections:** "Add variants" (each main pattern gets 2 or 3 variants, picked per track by a fixed key).
4. **Head speed:** "make max head movement speed 1.5x"; "my intent is to permit faster transition and less mandatory
   dark time" (speed and acceleration caps 1.5x; moves go lit as coordinated group sweeps where they can).

## Measured facts (TestPlace benches, 2026-11-24)

- SpotLights and SurfaceLights narrower than about 60 degrees light the floor in grid steps when they move; 60 degrees
  and wider, and PointLights, move smoothly. Characters are lit smoothly by all.
- Drawn pool discs read as flat stickers; real light reads as a stage pool.
- 64 unshadowed and 24 shadowed lights all rendered; 300 beams moved per frame all kept updating (desktop Studio).

## Build items (generic layer only; no pattern content)

1. **One clock and one song analysis.** Every fixture type (lasers, heads, strobes, pars and washes, LED, landing
   light) reads the same beat grid and the same section list (the lasers' track analysis), so there is one drop
   downbeat. Times in beats, changes on bar or 8-bar phrase lines; phrases count from a section's first bar; a section
   under 8 bars holds the look before it (builds and drops always play).
2. **Named fixture orders.** Per venue, named, ordered groups every fixture type can be addressed by: ECLIPSE rows by
   distance from the DJ, quarters (the halo's four arcs, HaloShow's u) and the mirror line; the stadium's 8 blocks (one
   per pylon) and rings by radius. Data, not hard-coded indices.
3. **Phase rules.** One function family that places each member of an ordered group in a cycle by rule: unison,
   chase (0..360), half-cycle wave, mirror, odd/even, blocks. Seeded and repeatable, never per-fixture random.
4. **Layer roles.** A section declares which layer leads; the others support in the leader's order or hold a base
   look. The flash gate (20 a second per emitter), the beam caps (ECLIPSE 24, stadium 40), clearance and REDUCE MOTION
   (no flashes) stay where they are and apply to every layer.
5. **Head looks and moves.** Named head looks (a pose per head) and a move planner that times a change between looks
   under the head speed and acceleration caps (1.5x today's, Kit values), lit as a group sweep where it fits, dark only
   where it must.
6. **Landing light.** A client module that puts real light where a head's beam lands: a wide SpotLight (Angle 60 or
   more) on the beam's own line, distance r / tan(Angle / 2) back from the hit, following the head every frame;
   shadowed; up to 64 per player, chosen nearest the player; no drawn disc under a real one (a toned-down drawn pool only
   for spots beyond the budget). Values in Kit.
7. **Pattern slot.** A pattern is data (which layer leads, each layer's look, order, phase rule and beat grid per
   section and venue, plus variants keyed per track) that the layer plays. Ship it with one trivial test pattern only,
   so the six designs drop in later without new code.
8. Offline tests for each module; the ECLIPSE and HANMADANG movement-data procedure
   (`docs/detail-notes/45-precomputed-shows/README.md`) wherever the change touches show plans or generated movement.
   Code quality rules and the gate as always. Never change `HttpEnabled`; never load code over HTTP.
9. No Play and no performance runs for this brief's first step; the director releases a Play when a pattern is wired.

## Round 2 (2026-11-24, lasers' questions; the director's answers, keeping today's build)

10. **Head caps:** every head speed and acceleration cap rises 1.5x, read from Kit (ClubRig's scan 180 / 135 deg/s; the
    show core 540 / 405 deg/s and 2700 deg/s^2), from the user's "make max head movement speed 1.5x" and "my intent is
    to permit faster transition and less mandatory dark time". The numerics and SeoulShowPlan regeneration it forces
    lands last, as its own commit.
11. **Item 1's scope:** the shared song read only. Today's head scenes, cone looks, strobes and halo stay on their own
    cue paths until each pattern takes its section over (no change to today's look without a Play).
12. **Landing light** lands switched off by a Kit flag and is turned on at the released Play.

## Round 3 (2026-11-24): the designs accepted

13. **The six patterns and the layer are the spec** (the user: "Accepted"): `docs/detail-notes/85-coordinated-firing/`
    (RUNWAY, CAROUSEL with ROUND/MIRROR/OPPOSITES, KICK WAVE with OUT/BOUNCE/SIDES, RISER, BURST, CANOPY). The build
    matches them; the generic layer (items 1 to 9) is built first, then the patterns are fitted as data.
14. **Values the spec leaves open** (lasers' proposal, the director's yes): the drawn pool beyond the 64-light budget
    at 0.5 of today's level; the landing SpotLight's Range ends 2 studs past the hit (RangeMargin).
15. **Fitting order** (the director): the three pattern data packages (BURST and RISER; KICK WAVE and CAROUSEL with
    variants; CANOPY and RUNWAY with the outro) are written in parallel once PatternSlot's types are fixed, beside the
    engine's figure adapters; one Play covers all six at both venues, one case per pattern.
16. **Stadium heads tilt through straight down** (the user, 2026-11-24, asked how the two stadium 1-beat moves the
    accepted design can't make lit at 1.5x (RINGS<->SPIRAL for the r139 heads, ONE<->TIGHT RING for the r115 heads)
    should go; answer "Tilt through straight down", against the rec "those heads go dark"): the stadium heads' tilt limit
    lets a beam swing through straight down instead of panning round, a fixture-limit change in SeoulShowPlan with its
    regeneration. A move that still can't fit lit after this is reported to the director, not darkened silently.
17. **RINGS<->SPIRAL at the stadium takes two beats** (the user, 2026-11-24: "Two-beat sweep (Rec)"; after item 16 the
    r139 heads still need 0.436 s of pan against a 0.309 s beat at 194 bpm): for that change only, the stadium heads
    start a beat earlier and land on the bar line, all lit (0.619 s window). ONE<->TIGHT RING fits one beat lit after
    item 16 (tilt limit about 8.3 degrees past straight down).
18. **Tilt depth** (lasers' decision under item 16, the director's yes): the stadium heads may tilt 47.7 degrees past
    straight down (TiltMin about -2.40 rad; the need is 47.64 and the page rounds TiltMin to 3 places), the deepest any planned move needs (RISER's glide to the meeting point and
    BURST's fly-out for the r139 heads; RINGS<->SPIRAL needs 11.1, ONE<->TIGHT 8.7), so every move takes its shortest
    travel. The regeneration test asserts the source covers what HeadLooks derives.
19. **The regeneration's route** (the director, on lasers' trial): SeoulShowPlan's committed pages differ from today's
    full `seoul_plan.py` output (35 pages, 9 Roof FAILs), so no full run is committed. The change lands as the two
    HeadLimits blocks exactly as the generator emits them from the changed `seoul_production_client.py` and Kit inputs,
    with a test that the page's HeadLimits equal the generator's; the rest of the page is untouched. The 18
    PreparedNumerics SharedFamilyScene renames keep their folder, so they are safe for every served checkout (Rojo
    quirks: a file rename crashes nothing); approved as the procedure's migration. The joints_test CHANGED rows for
    HEAD_PAN_SPEED and HEAD_TILT_SPEED cite item 10 in DECISIONS; the seoul-production kit_inputs guard takes the
    HeadTiltPastDown key (item 18).
20. **Headroom** (the user, 2026-11-24: "Rescale to fit (Rec)"; the accepted spec's checker tested only the lowest
    beam): in ECLIPSE, CANOPY's wave is rescaled into the halo's Under headroom (its peak about 1 stud lower, the shape
    kept); BURST's upper rungs and the Stacks' fans keep their aims, clipped to the clearance as today. At the stadium,
    HoopInner's level chords slope down about 1.4 degrees to clear the ring rig.
21. **The Play is released in advance** (the user, 2026-11-24: "I grant release for play test when it comes"): the
    one 13-case Play in TestPlace2 runs as soon as the patterns, the regeneration and the landing are ready, with no
    further ask. The ECLIPSE MOONLIGHT turn still needs the user's release.
22. **Two differences from the drawings, accepted** (the user, 2026-11-24: "Accept both (Rec)"): RUNWAY's REDUCE
    MOTION outro fades out (the drawn version would flash); ECLIPSE's beam ends land on the floor plan's real wall
    faces, up to 2 studs from the drawings.
23. **The ECLIPSE MOONLIGHT turn is released in advance** (the user, 2026-11-24: "MOONLIGHT write is approved if test
    passes"): once the rerun Play passes and lasers-85 lands, the moonlight-writer runs the drafted turn with no further
    ask; the director then notifies the user to save.
24. **Peak-drop moments under the slot** (the director's reading of the spec: BURST's "all heads white on the hit" and
    INDEX.md's moments "started on the same downbeat as BURST's hit"): the pattern owns the heads through RISER's
    black beat and BURST's hit; the moment starts on that downbeat for every fixture but the heads and takes the heads
    from the next stage on, at both venues. Outside the slot the moments are unchanged.
25. **Lasers at a pattern change** (the director's reading: the spec's dark-change rule names heads only): a lit laser
    may cut straight to its new aim at a pattern handover, which falls on a phrase line; inside a pattern, aims hold
    as the spec draws them.
26. **Live in MOONLIGHT** (the user, 2026-11-25: "Begin work on the fixes for lighting and lasers. Current scope is only
    to resolve those issues, and deploy the new set of lighting and lasers to MOONLIGHT."): once the fixes pass their
    Play, the MOONLIGHT turn ships with `Kit.ShowCoord.Pattern.Enabled` and `Landing.Enabled` on, merged with main.
27. **Ring heads under patterns** (the user, 2026-11-25, "Patterns own all heads"): while a pattern plays, every head
    it lights is lit as drawn; the brief 46 ring-head dimming rule (`HeadLitShare`) applies only outside patterns.
28. **Ring lasers ride the rings** (the user, 2026-11-25, "Ride with the rings"): in still-aim patterns, a ring laser's
    aim stays fixed relative to its ring, so its beam moves with the ring's ride; still-aim checks compare aim
    directions in the ring's frame, not beam ends.
