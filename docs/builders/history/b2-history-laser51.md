# b2 history: the laser engine (brief 51) and the show tools (brief 48), to 2026-11-07 (now b1's area)

b2's durable state (docs/builders/README.md), written 2026-11-07 at a safe point for a fresh b2. The previous
session's state (brief 41's show core and music logging) is in `docs/builders/history/b2-history-show41.md`; brief 48's show
tool speed is in `docs/builders/b11-show-tools.md`.

## The area
- **Brief 51's laser engine** (`docs/prompts/51-laser-geometry.md`, items 58 to 91): the one venue-agnostic level
  engine (fan, group, venue) in `studio/club/client/Show/Laser/`, the section map and per-track data, the STAFF laser
  force (item 53, server and `LaserForce`), the haze coupling (item 28), the offline checks (item 66 as narrowed by
  item 88), and the movement-data procedure for the engine's landings. b1 owns the rig contract (`RigTypes`,
  `RigRows`, `Kit.ShowVenues.<venue>.Rig`, `LaserClearance`), the new emitters' geometry, the plan generators and the
  Kit aim windows (item 89). b1 also owns the STAFF panel's drawing (brief 54).
- **Brief 48's show tools**: all landed or closed; `b11-show-tools.md` holds it.
- Test place: TestPlace2 (placeId 72231162201649, Rojo 34873); its checkout is moved only by the director.

## Rules that bind this area (the user and the director, this session)
- **No invented checks** (item 88, `docs/ops/rules.md`): the laser checks hold only what the user's answers set: beam
  limits (40 stadium, 24 ECLIPSE outside bursts; items 1, 51), crowd clearance (69), first hit (79, with 85 and 86's
  allowed ends: the bowl's inner wall face at or above the clearance plane, the stands band, the enclosure over it, the
  rig's underside; halo fixtures count as rig ends, line arrays don't), the ring rig (46), genre holds (22), bar lines
  and no random draw (59), the flash cap (61). No lit-share floor, no pass share, no new threshold without asking.
- **Item 91 (the user, superseding items 87 and 90)**: "My concern was you were overbuilding a system that could be
  resolved in runtime while the song is playing." No per-venue preparation, no generator picks, no every-track proof.
  While the track plays, in the bar before each shape starts, the engine casts that shape's beams from its candidate
  lasers against the live world and leaves out any laser whose beams would hit the ring rig or a pylon, or dip under the
  crowd clearance: a few casts per shape, spread over the bar. BeamCast still draws each beam to its first hit. The
  offline suites test the engine's logic against the user's rules only.
- **ECLIPSE keeps today's laser looks** until its Booth and Walls rebuild (item 83); the engine declines a venue with no
  live set it can use.
- **Proofs** (items 65, 72): `eclipse_dump` and `flash_probe` print laser-only (`LASER_`) and laser-free rows, plus
  `NOLASER_` rows from a flash plan without laser onsets; after the swap every `NOLASER_` row must stay SAME, laser-free
  rows may move only through the shared flash budget, and every track keeps ROOMRATE at or under 10. Golden and dump
  references are re-recorded only after the user approves the look in Play.
- Numerics: every `Show/*` change runs `generate_numerics.py --plain` then `--check --plain`; whoever merges second
  regenerates on the merged tree; generated files are never hand-merged. New files are recorded in the gate baseline at
  0 with the gate's own `--rebaseline` (never a hand edit). Python is Apple's 3.9.6 (`/usr/bin/python3`).

## Landed (on main)
- Brief 50 item 6: b13-r1b (d16161d1). `flash_probe` native 5.07 to 3.90 and 4.97 to 4.05 CPU-s, plain 12.97 to 10.60
  and 13.82 to 13.56; PROOFS SAME, GOLDEN SAME.
- Brief 50 item 16, even halves (9e5b419d); item 25, the pending pulse waits on its own venue and a one-track SKIP gives
  no pulse (8513e90e); item 28, full suite 469 of 469 on 681e9aae.
- The hung ring lasers' pitch cap so no beam ends on its own ring (3090e34a; `BeamLimit.under`).
- Brief 51 slice 0, the dump split and `NOLASER_` rows (cb612cd9); slice 1, `SectionMap`, `LaserNames`, `LaserScore`,
  `Kit.LaserTracks`, `Kit.LaserEngine` (a872ab85) and item 73's 8-bar builds (48459c57); slice 3, `LaserAimWorld`,
  `LaserHeadroom`, `LaserField`, the three level modules (3eb4f5e1); main's red after b1's Rig.Aims fixed (31c4a970);
  slice 4, `LaserEngine`, `LaserSelect`, `LaserPlan`, `LaserFrame`, `LaserDraw`, `LaserRay` and the item 66 suite
  (62d50f77); slice 6, the server `Lasers` request, `ClubLights.laser`, `LaserLevel`/`LaserAt`, `LaserForce`, the
  panel files with the LASERS row held out of `PanelLayout.ORDER` for b1's brief 54 rework (15984189).

## In flight (not on main)
- **The candidate: `b2-51-s5b` at 3ef8fd50** (worktree `../k-bbq-roblox-b2-51s5b`, pushed; 5a, 5c and origin/main
  merged; numerics regenerated, `--check` PASS; README's StadiumRig laser path updated). No Build or context
  constructor reads the Kit keys it changes, so it lands without a MOONLIGHT turn. Not landed at the 2026-11-07
  close-out (14:10 cut-off). Its full suite on 3ef8fd50: 485 passed, 1 failed, the code-quality gate only, failing
  for baseline bookkeeping: 4 new files not recorded (LaserLatch, LaserHost, LaserVenueInput, StadiumLasers; each at 0
  diagnostics in the implementers' per-file checks) and 5 stale entries for deleted files. Next: the gate's own
  downward `--rebaseline` in that worktree (it refuses any new file above 0), then rerun the gate.
  The proofs (`eclipse_proofs.sh --plain origin/main`) print DIFF as expected; the script shows only the first 5 of
  flash_probe's 286 differing lines, so the item 72 reading is still to do: compare the full ref and tree dumps,
  confirm every `NOLASER_` row SAME, laser-free rows moving only through the shared flash budget and every ROOMRATE at
  most 10 (StadiumHardstyle goes 6.000 to 10.000, at the cap). Then fast-forward main and send b1 the sha.
- **What the candidate does** (items 92 and 93):
  - Engine (5a a4e1d2a9): selects nothing; `LaserSelect`, `LaserRay`, prepare/job, the strict suite, `Kit...Select`,
    picks and menu fallbacks gone. Members are `layout.order` (roof shapes `layout.core`) thinned evenly to the beam cap,
    mirror pairs together. `LaserEngine.rig(input)` is pure, no casting. Contract: `Out.epoch` (changes at every shape
    change, the burst's beat-2 star-to-sunburst turn included) and `BeamOut.layer` (`LaserEngine.Layers`).
  - 5b list (f847dd86): LaserHost/LaserVenueInput on `LaserEngine.rig`; colour pair required; ECLIPSE keeps today's
    looks (`LaserVenueInput.eclipseLive` reads Kit Booth and Walls `Live`, both false; EclipseRoom builds no host).
  - Renderer hit test (423ad310, 4c1d5247): `BeamCast.cast` returns the RaycastResult; `LaserSystem.cast`/`show` and
    `LaserFan.castEngine`/`showEngine` split so the cast runs before the beam shows; pure `LaserLatch` darkens a laser
    and its partner until the epoch changes on a rig Frame (steel) or Compound (pylon) hit (`StadiumLaserStops.classOf`)
    or a crowd dip (`LaserHeadroom.dips`, whole drawn ray); one warning per epoch for an all-dark layer. Suite
    `stadium_render_latch`.
  - 5c (`b2-51-s5c` 0185831d, worktree `../k-bbq-roblox-b2-51s5c`): item 93 facing (`LaserField.facingOf`: Towers Out
    and Down face the bearing to the floor centre, the rest their built yaw; `ahead` darkens targets behind a laser;
    fans centre on facing; line shapes split by `rankAlong`); `StillDegrees` dropped (exact stillness, no jitter found).
    Stadium out-of-span share of lit samples 16.4% to 8.5%; the rest is item 89's windows.
- **Open for the director/user**: speakers on a pylon or ring count as Clear (only Frame and Compound darken); the dip
  check uses the whole drawn ray, no-hit beams included; `LaserLatch` has no standalone pure suite (only through
  `stadium_render_latch`); Workspace.README's StadiumRig laser path still says `LaserFan.writeEngine` (now castEngine,
  latch, showEngine).

## Next, in order
1. Finish the candidate above and land slice 5; tell b1 the main sha (its STAFF row reads
   `ClubLightsNames.Player.LaserForce`, "ClubLightsLaserForce").
2. b1's item 89 aim windows (tool `b1-89aim-tool` a64b4e74, Kit `b1-89aim` d4d0275e) derive Highs and Pans on the item 93
   LaserDraw; then drop `LaserDraw.openSpans` once every window has a Low.
3. One stadium Play run (a new `playtest`), after b1's windows land.
4. Slice 7, the haze swell from `SectionMap` (item 28).

## Follow-ups
- Remove `LaserGroups` and the dead rapid_fire and tower_shapes code from the shared `Show/Lasers`, `LaserLooks`,
  `RoomTypes`, `RoomNames` (ECLIPSE never runs it; prove with eclipse_proofs and rave_golden SAME).
- `RingRipple.laserPitch` and `LaserScan.pitch` are unused at runtime after 5b; a comment in
  `studio/context/seoul_production_client.py` still names TowerShapes (b1's file).
- `studio/sky/Sky.server.luau` is at 989 lines: split it in its own commit before the next addition (the director).
- Brief 50 item 1's held-out panel row returns in b1's brief 54 pane.
- The ECLIPSE obstacle builder (halo fixtures, line arrays) moves to client code with b1's ECLIPSE rebuild prep.

## Worktrees (keep; all under `~/Documents/MOONLIGHT/`)
`k-bbq-roblox-b2-r1b`, `-b2-51s0`, `-b2-51s1`, `-b2-51s3`, `-b2-51s4`, `-b2-51s5a`, `-b2-51s5b`, `-b2-51s6`,
`-b2-beamfix`, `-b2-aimfix`, `-b2-handoff`. Every branch is pushed; only 5a and 5b hold work not on main.
