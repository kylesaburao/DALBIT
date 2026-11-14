# Brief 65: Hanmadang dark inside by day (investigation)

The user, 2026-11-11: "In parallel, investigate how to make HANMADANG stadium dark inside even when it's daylight
outside. I want it to be an enclosed dark stadium fit for a rave. Ideas include at least placing black tinted glass inset
in the roof cross beam supports" (with a capture of the roof's lit X-beam ring and the sky showing through it); then "Also consider sliding doors".

Lighting is frozen except by the user's word (CLAUDE.md); any Lighting or Palette change the findings need goes to the
user as a question. First step: a read-only investigation (owner: the director's Fable analyst), findings and options
here, then the user's answers.

## Findings (the director's Fable analyst, 2026-11-11; report in the director's scratchpad hanmadang-dark.md)

The roof is closed (no transparent parts, no oculus). Daylight enters through the open band where the wall forks (the
X-beams, README 33.2) stand, 67 to 110 studs up (about 13,000 sq studs open to sky), the louvre band 30 to 55 (about
6,400) and the ground openings (about 2,000). Glass alone can't make the bowl dark: Ambient and OutdoorAmbient light even
windowless rooms here (README 9, why the lift halls have a per-client zone), and the Atmosphere haze is drawn by
distance through walls. Only `SkyCycle` (studio/sky/client) writes Lighting.

## Answers (the user, 2026-11-11)

1. **Always dark** ("Always dark"): fixed black glass in the fork band's cells and behind the louvres; dark-glass sliding
   doors at the arrival and the exits (the existing parked sliding pairs run).
2. **A stadium lighting zone** ("Yes, a stadium zone"): `Kit.Atmosphere.Interiors` gains a Stadium entry with a round
   zone; inside, each player's Lighting blends to a dark, low-haze interior. The user's word for this Lighting change.
3. **A new stadium black glass** ("Add a stadium black glass"): one palette entry, near-opaque black; its exact
   transparency from a test-place trial. The user's word for this Palette change.
4. **The fork band closes** ("Accept, close it"): the climb through the fork cells ends; the forks stay climbable on
   their inner face.
5. The director's calls: a short test-place trial first (glass darkness, shadow, sky occlusion, the zone's values); the
   louvre band closes too; no moving parts on the roof band.
6. **The glass waits for the Rust Stadium** ("Wait for Rust"): the zone and the sliding doors are built now (game code,
   owner b3); the black glass in the fork band and behind the louvres comes with b5's Rust Stadium section (brief 62).
7. **A bit lighter** (the user, 2026-11-13: "Increase the lighting in the HANMADANG stadium... it's way too dark or
   pitch black now, and it compounds worse at night. Just lighten it up a bit"; answer "A bit lighter"): the Stadium
   entry keeps a quarter of the ambient (LiftHall's 0.25) with no exposure drop; no Play ("simple task with no
   playtest required, just get it in").
8. **Lighter again** (the user, 2026-11-13: "Raise the lighting in the stadium again"): the Stadium entry keeps 0.4 of
   the ambient and half the sky's diffuse light (EnvironmentDiffuseScale 0.5), still with no exposure drop.

## Build state (b3, 2026-11-11)

- **The stadium zone** (answer 2), branch b3-65-dark at eda3572af, unmerged:
  - `Kit.Atmosphere.Interiors` gains a Stadium entry and `Shapes.Bowl`; SkyCycle applies it through `Interior`,
    `SkyProps`, `DryZoneLive` and the new pure `BowlZone`.
  - The bowl's shape comes from SeoulShowPlan alone: the Roof DryZone polygons cut to the glazing circle round
    `Production.Anchors.FloorCentre` (radius `Stands.OuterR`), from the dry zone's ZMin to its ZTop. No geometry and
    no regeneration.
  - First values: Ambient and OutdoorAmbient x0.12; ExposureCompensation -0.2; Atmosphere Density x0.1, Haze x0;
    EnvironmentDiffuseScale and EnvironmentSpecularScale x0.25; the 1 s ease. The lift halls are unchanged.
  - The TestPlace3 trial at Noon (a playtest): every value matched inside the bowl and at a stand row, and the plaza
    under the overhang was unchanged. The bowl reads near black with the show's beams, LED strips and screens lit, and
    the sky through the fork band and the louvres still reads daylit blue until the black glass (answer 6). No script
    errors.
- **The sliding doors** (answer 1): the director's call, under answer 6, is no Python generator change.
  - b5's Rust Stadium emits the 28 leaves (4 per entrance at the Arrival and Exits 01, 02, 05, 06, 09 and 10) as
    `DoorLeaf` child models of their entrance model, tagged `SeoulStadiumDoorLeaf`, parked as built, with the
    attributes Entrance, Side, Track, OpenPivot and ClosedPivot. The keys are in `SeoulNames.StadiumDoors`.
  - b3 builds the runtime offline against that contract (the server door state, a pure rule, the client and the
    `Kit.Npc.Doors`/`DoorHold` passes for the venue crowd), unmerged until the Rust Stadium emits the leaves.
    Its first Kit values are confirmed by the director (2026-11-11), to be tuned at its Play: `Kit.StadiumDoors` Radius
    40, Duration 1, HoldMargin 1.5, Scan 0.1.
- **The black glass** (answers 3, 4 and 5): b5's Rust Stadium, from the analyst's item 3a.
