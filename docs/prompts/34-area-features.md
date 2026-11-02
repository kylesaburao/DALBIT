# Brief 34: area features for b3, b4 and b5

Director's brief, 2026-10-31. The spec is three design notes, written by d2 from the user's interview (the user
agreed every item and the summary). Each note's numbered items and the user's answers in them are binding:

- b3: `docs/detail-notes/b3-features-design.md` (bb5b6427): seated poses, the street soundscape.
- b4: `docs/detail-notes/b4-features-design.md` (6cce47ed): the staff LIGHTS row, CO2 jets on peak drops, confetti
  particles on event-night peaks, the glowstick throw.
- b5: `docs/detail-notes/b5-features-design.md` (d3f018d0): the drone shows, the thunderstorm, misty dawn, rain at
  the street, the busker, the market vendor, the LED tower screens.

## Who does what across areas

Each note names its owners. The pieces another builder carries:
- **b1:** NPC diners use b3's seated poses (the dining routine in `studio/npc`). b1 also generates every new
  animation in `studio/anim/build_anims.py` (it owns the file): the owner of each animation sends b1 the motion spec,
  and b1 adds it and the generated `.rbxmx`.
- **b3:** the sounds behind b5's features (thunder reach, the drone hum, wet footsteps through `Footsteps.client`,
  the busker's emitter if it goes through the sound system); the THROW button in the DANCE panel for b4.
- **b5:** the LIGHTS row on the staff sky panel, which passes b4's cues; the crossing timing that b3's crossing
  chime and countdown read.
- **b6:** build changes for the next MOONLIGHT turn: the LED screen surfaces on the far south, far north and Lotus
  Star towers (`studio/context`); CO2 nozzle fittings on the booth front if b4 needs them. Layout changes go through
  `plans/render_plan.py` first, with both checks passing.

## Uploads

Each animation becomes an `.rbxmx` under `studio/anim/out/features34` (the user's folder name, 2026-10-31), merged to main; the user uploads
it with Save to Roblox from ServerStorage.DalbitAnims. The director adds each
item to `USER_REQUIRED_ACTIONS.md` when its file is ready. Plain names (docs/ops/rules.md "Asset names"):
`SeatLeanBack`, `SeatCrossLegs`, `SeatChinRest`, `SeatArmOverBack` (b3); `OverarmThrow` (b4); `UmbrellaWalk`,
`HandOverHeadWalk`, `GuitarStrum`, `GriddleFlip` (b5). Sounds are Roblox library sounds, no uploads.

## Rules

- Order: each builder finishes its current cleanup and bug items first, then starts this brief.
- New modules follow d3's architecture proposal (`docs/reviews/architecture-proposal.md`, pending the user's
  approval): names in a Names table, runtime values in the owner's Config, pure rules with tests, thin wiring. No
  `:: any` (P5; the gate counts it).
- Until the user approves that proposal, no existing module is split or restructured: features go in new modules.
- New files at 0 on every gate count. No FPS checks; the part cap of about 250,000 applies. Palette and Lighting stay
  frozen except where the note records the user's yes (the drone show's colours, the storm's sky flash, the street's
  grey rain sky).
- One Play run per builder on its own test place, by a new `playtest` subagent, only for what offline tests can't show.
- Never change HttpEnabled or load code over HTTP.

## Ownership rulings (director, 2026-10-31, from b3's survey; within the approved rules, one owner per file)

- **Street soundscape:** b3 adds the new street emitters as a new runtime module in `studio/sound`. It places them at
  server start from DistrictPlan points, with values in b3's sound Config. No Build turn is needed, and the change is
  add-only. `studio/context/StreetSound.client.luau` (the crossing beeps, a runtime sound) passes from b6 to b3, who
  makes the chime-on-walk and countdown change. `DistrictSound.luau` stays b6's and is unchanged.
- **THROW button:** b4 adds the button in its `DanceHud.client.luau`. b3 adds the server side of the throw on its
  glowstick remote in `Emotes.server`, validated and rate-limited, to b4's spec.
- **Seated pose ids:** in b3's new `ReplicatedStorage.DalbitPlayer.SeatPoses` (the owner's Config), not in Kit.Npc.Anim.

## City screens: placement (the user, 2026-10-31 night)

The design note's screen spots were each tower's bounding square, not a real face (b6). Placement:
- **Far south tower:** the NE slab's north face (about 50 wide), in the portal's line.
- **Far north tower:** the west slab's south face (about 62 wide, nearer the portal's line), "West slab".
- **Lotus Star:** "Tall narrow strip": a screen about 16 studs wide running up one face of the yaw-0 square, read as
  a vertical ribbon. No new frame.
Contract (b5 and b6): tag CityScreen, Screen/Width/Height attributes, Front face, no SurfaceGui; names in
BuildNames.CityScreens.
- **Lotus Star text (the user, 2026-10-31 night, "Stacked letters, short words"):** upright letters one per line,
  like a Korean vertical sign. The strip shows a short word per slot (MOONLIGHT, 달빛, RAIN, DRONES and the like)
  instead of the landscape screens' full line. Faces as built by b6: far south 44.4 x 38, far north 56.4 x 38, Lotus
  Star 12.2 x 177.
