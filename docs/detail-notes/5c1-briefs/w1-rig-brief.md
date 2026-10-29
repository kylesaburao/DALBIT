# Phase 5c1 writer brief W1 (from BA2): the ECLIPSE light rig, the DJ and the club door

You write Kit and Build code for BA2, the phase 5c1 builder (ECLIPSE detail) of Dalbit, a Roblox Korean BBQ place. The repo is /Users/kyle/Desktop/k-bbq-roblox. You are the only writer of studio/build/Kit.luau and studio/build/Build*.luau right now. A plan writer is editing plans/render_plan.py and Plan.luau in parallel, so don't touch those two.

## Rules (binding)
- Edit the mirrors in studio/build/ only. Test UNPARENTED in Studio: clone ServerStorage.DalbitBuild to nil, set your new Sources into the CLONE, require from the clone, build into an unparented Model, measure, then destroy it. Never parent anything into the DataModel, never change the place's own scripts, and never enter Play. Read docs/TOOLING.md for the Studio MCP (load the tools with ToolSearch "Roblox Studio"; pick the instance by placeId 104997607967276) and for how to get long Sources into Studio (HttpService is disabled: line-patch scripts verified by checksum; helper generators from earlier phases are in /private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox/837e7afd-e3d5-4aec-8566-ca77fcd1d430/scratchpad/h4/ and h3/).
- Code rules (README §17; docs/prompts/05-lower-fit-out.md §3):
  - coordinates come from Plan, finishes from Kit.Finish, and sizes, timings and counts from Kit.Detail, each with a one-line reason, derived from existing values where they relate;
  - Build code holds no numeric literals beyond 0, ±1, halving or doubling, right-angle yaws, seat counts, TURN and UDim2.fromScale(1,1). Derived angles (atan2 of D values) are fine; typed angles are not;
  - constructors are parametric and reused, extended through an opts table rather than copied;
  - current-state comments only; everything anchored; no CSG, no meshes, no uploads, no MaterialVariants;
  - build in chunks (Kit.chunk / flush).
- Don't commit. Don't edit docs or the README.
- Keep every existing caller's output byte-identical: Build.slice and the other zones must snapshot exactly as now. Only ECLIPSE and the club door's HWA face may change.

## Read first
- docs/prompts/08-detail-refinement.md: §2 items 6, 8 (the ECLIPSE effects), 9 (the ECLIPSE door) and 10, §3, §6.
- docs/prompts/08b-detail-catalogue.md §D (D2, D3, D4, D6, D7, D8).
- studio/Workspace.README.lua §§9, 14, 17, 18 (ECLIPSE).
- studio/build/Kit.luau: Palette, Finish, LightColor*, Kit.Light, Kit.light, Detail, helpers.
- studio/build/Build.luau: Zones Lower Eclipse, Systems.Sound, the order of zones and systems, how StripMotion and ClubMuffle are installed.
- studio/build/Build/StripMotion.client.luau and ClubMuffle.client.luau (the AudioAnalyzer wiring, the `Music` ObjectValue; StripMotion treats EVERY direct BasePart child of its Strips model as a strip).
- studio/build/Build/Fitout.luau for idioms.
- The lighting survey /private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox/837e7afd-e3d5-4aec-8566-ca77fcd1d430/scratchpad/5c/lighting.md.

## The user's answers that bind this work
- 8 moving heads on swivel mounts, hung in a truss rig over the pit, scanning the dance floor and the VIP ledge.
- POOLS ONLY: SpotLights, no Beam on the heads.
- White plus a violet/UV accent.
- Down-flashers: dedicated strobes firing straight down AND the heads snapping down and flashing on drops.
- Music-driven now (the same AudioAnalyzer source as StripMotion), with a cue hook for phase 6 DJ/staff control.
- Flashes capped at 3 per second for the new strobes and heads (a Kit value). The strips' existing STRIP_STROBE (about 8.3/s) stays as it is: write a comment beside the new cap saying it covers the new strobes and heads, not the strips.
- Shadows ON for the heads. Strobes, LED wall, lasers: no shadows.
- D7: thin violet laser Beam lines fanning from the DJ booth. This is the ONE place Beams are allowed.
- D4: haze machines at the room's edges, with at most a very faint ParticleEmitter (default texture).
- D6: an LED wall of white panels behind the DJ, animated with the music on each client.
- D2: DJ booth gear (two CDJs, a mixer, a laptop on a stand, headphones, cable runs, a booth monitor, an LED face panel on the console front).
- D3: a black box-truss grid carrying the heads and strobes, with clamps and safety cables.
- D8: lit step nosings on the pit risers (Neon LedWhite lines; no new lights).
- Visible speakers at the 7 club sound points: flown line arrays at the 4 pit corners, a ceiling pair over the VIP ledge, a wall speaker over the service back-bar, and detailed DJ speaker stacks (cabinets, grilles, woofer cones).
- Door from the HWA side (item 9): a thin cool-white LED frame around the black flush door, a small backlit ECLIPSE plaque (SurfaceGui text, built-in font), and a violet light leaking under the door that pulses with the music.
- The user's level is "very rich": generous block detail. Rough targets: head ≈ 20–30 parts, strobe ≈ 8, line array ≈ 20–30, truss ≈ 300–450, DJ gear ≈ 100+.

## Kit additions (approved values)
- Palette: `UvViolet = { M.Neon, rgb(118, 64, 232) }` (ECLIPSE laser lenses, door leak; the user's approval in principle, value shown at the end review) and `ClubLeather = { M.Leather, rgb(26, 24, 24) }` (ECLIPSE seating only; the user said yes). Keep the existing entries' order and add these at the end with comments.
- `Kit.LightColorUv = rgb(140, 80, 255)`.
- New Finish entries map only to existing or these new palette entries, e.g. ClubTruss = Hood, ClubLens = LedWhite, ClubUv = UvViolet. List every one in your report.
- Kit.Light entries:
  - ClubHead: SpotLight, shadows on, white; Range enough to reach the pit floor and the VIP ledge from the truss; Angle narrow.
  - ClubStrobe: SurfaceLight, Bottom, no shadows.
  - ClubLedWall: SurfaceLight facing the room, no shadows.
  - ClubDoorLeak: violet, no shadows.
  - Justify each value against README §9 and the lighting survey (the strips' Range 16 doesn't reach the pit floor).
- Kit.Detail: every size, count and timing, including FLASH_MAX_RATE (3, the user's cap) and the head pan/tilt ranges and speeds.

## Plan constants (being added now by the plan writer; read studio/build/Plan.luau when BA2 tells you it's ready)
The expected names are:
- CLUB_TRUSS (rectangle plus cross members), CLUB_TRUSS_Z, CLUB_TRUSS_D;
- CLUB_HEADS ((x, y) × 8), CLUB_STROBES, CLUB_ARRAYS (the 4 pit corners);
- the VIP ceiling speaker pair and the service-bar wall speaker;
- CLUB_LED_WALL, CLUB_LASERS, CLUB_HAZE;
- CLUB_DOOR_PLAQUE.
Write the constructors parametric first (positions as arguments), so you can start before the names land. Wire the zone once BA2 confirms the final names. If a name differs, use the real one.

## Build
1. A new module `Build/Club.luau` (and its mirror), or extend Fitout: your call, say which. Constructors:
   - truss(parent, x0, y0, x1, y1, zUnder, d): a box truss of 4 chords + lacing (diagonals at derived angles) + end plates, with clamps and drop cables to the ceiling;
   - movingHead(parent, name, x, y, zHang): clamp, a yoke on a pan bearing, a head on its tilt axis, a lens with the SpotLight, fins and a handle. Pan and Tilt are separate Models or parts, named so the client script can rotate them about their own pivots. At rest it points straight down;
   - strobe(...);
   - lineArray(...) (bumper, chains, stacked angled cabinets with grilles);
   - wallSpeaker(...) / ceilingSpeaker(...);
   - djGear(...);
   - ledWall(...) (a grid of LedWhite panels in a black frame, with named panels the script animates);
   - laser(...) (an emitter box with a UvViolet lens and Attachments + Beams fanning; Beam colour from LightColorUv, thin width from Detail);
   - hazeMachine(...) (box, nozzle, with an optional faint ParticleEmitter);
   - pitNosings(...);
   - clubDoorFace(...) (the LED frame, the plaque and the violet leak strip on the HWA side of the flush door, at INT_X − the wall face; read how the door and the wall are built in Walls.luau/Build.luau first).
   Put the rig in its OWN Model (Workspace.Dalbit.Building.…/Eclipse/Rig or similar), never under Strips, with ModelStreamingMode Atomic.
2. A new client Script template `Build/ClubRig.client.luau`, installed like StripMotion. It:
   - wires its own AudioAnalyzer from the club's music player (the same source StripMotion uses);
   - reads a `Cue` string attribute on the Rig model (default "Music"; it documents the other cues phase 6 can set, e.g. "Scan", "Strobe", "Hold", "Off");
   - pans and tilts the 8 heads in a scanning pattern over the pit and the VIP ledge, with speed and spread following the music level;
   - detects drops (a level jump over a Kit threshold), and then snaps the heads straight down and flashes them, and fires the strobes, never faster than FLASH_MAX_RATE;
   - shifts some heads to violet (LightColorUv) on a slower cycle;
   - animates the LED wall panels and the laser fan, and pulses the door leak with the level;
   - rotates the anchored parts by setting CFrame (client only; the server rest pose is what the snapshot records);
   - runs on RenderStepped or Heartbeat with a dt-based clock;
   - gets all values from attributes set at build time from Kit. Follow StripMotion's pattern for how it gets Kit values.
3. Zone code: add the rig, the DJ gear, the speaker detail, the LED wall, the lasers, the haze, the nosings and the door face to the Eclipse zone (or a new sub-zone) in Build.luau.

## Test (unparented)
- Build the full Build.building unparented from the cloned kit. Snapshot it with the cloned Snapshot. Compare against studio/snapshots/building.txt with a line diff. Every changed or added line must belong to ECLIPSE or the door's HWA face: give the counts. The slice must still snapshot to studio/snapshots/vertical-slice.txt exactly.
- Count the parts and lights you added, the lights with shadows, and the Beams.
- 0 unanchored parts.
- Grep your code for numeric literals.
- Sanity-check ClubRig.client.luau by loading it as a ModuleScript-wrapped function in the cloned kit (syntax), and by running its math on a fake rig if practical. Real motion is checked later in Play by BA2.

## Report to BA2
Message "main" early with anything that doesn't fit. When done, report:
- the files changed;
- the new Kit entries (Palette, Finish, Light, Detail) with values and reasons;
- the constructors and their part counts per piece;
- the zone part, light and shadow totals;
- the snapshot diff summary (unchanged elsewhere, slice exact);
- the cue design;
- any literal left;
- anything you couldn't do.
