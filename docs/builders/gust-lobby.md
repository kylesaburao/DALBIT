# gust-lobby: GUST's ground hall fit-out (brief 64 items 32, 33 and 36)

Started 2026-11-12 by the director (session k-bbq-roblox). The user: "full detail population of the lobbies and of the
sky terrace sections. Every floor accessible by the elevators should be fully detailed at the level of furniture and
construction detail as the moonlight bbq floor". The builder orchestrates; fine physical design goes to Fable design
subagents (`.claude/agents/builder.md`), code to implementers with model "opus".

## The area

- **Owns:** the fit-out of GUST's ground hall (`Workspace.DalbitSeoul.Towers.Gust.Lobby`'s floor: 560 x 430 with
  64.5 chamfers, 88 clear) and the inside of its street entrance. Files, once b6's skeleton lands:
  `tools/rs/seoul-facades/src/game/fitout/gust_lobby.rs`, its folder and `tests/fitout_gust_lobby.rs`.
- **Does not own:** `tools/rs/seoul-facades` itself, the glass, the floor, the portal, the Below heads, the stadium
  door, the core shell, the `Fitout` kind, the shared `src/game/fitout/pieces` module and the signs list in `GameOut`
  (all b6's); MOONLIGHT's elevator hall, its six lifts, landing and spawn in the hall (the move's, brief 66;
  gust-sky's plan `docs/detail-notes/66/move-plan.md`); the portal's frame, threshold and lit head and everything
  outside the glass (b7's T1); b5's crates; Kit.
- **Briefs:** `docs/detail-notes/64/fitout-brief.md`; brief 64 items 32, 33 and 36; brief 66 answer 5.
- **Worktrees and branches** (all pushed, 2026-11-12):
  - `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust-lobby`, `gust-lobby-64-plan`: docs, landed with `tools/land.sh`.
  - `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust-lobby-build`, `gust-lobby-64-build` at aac1ffa45: the package,
    on b6's `b6-66-step4` at f11aa8225 (not on main).
  - `-gust-lobby-pa` `gust-lobby-64-pieces-pa` at 726a2459b, `-gust-lobby-pb` `gust-lobby-64-pieces-pb` at 1db0f5297,
    `-gust-lobby-pc` `gust-lobby-64-pieces-pc` at b463b114d: shared pieces, off main, unwired.

## Live state (2026-11-12, wound down: the user, answer 18, put MOONLIGHT's floors into GUST first; the director: "start winding down things outside of the priority")

- **In MOONLIGHT:** nothing of gust-lobby's. The hall holds 123 parts and 2 lights (floor, b6's two-door LiftLobby,
  the Below heads).
- **The plan (the spec for the build):** `docs/detail-notes/64/fitout/gust-lobby/plan.md`, with
  `ground-hall-plan.svg` and `.png` beside it (a schematic of zones, routes and principal pieces). Sections: 2 the
  survey, 3 the restaurant's measured parts per piece, 4 the zones and routes, 5 the build list by zone, 6 the
  estimate, 7 lights, 8 the accepted additions and the sign schedule, 9 boundaries, 10 files and the piece list for
  b6, 11 open questions, then the judge log.
- **The user's answers (brief 64 item 36):** "Denser" (zones to the glass, 12-wide walks only), "Accept all" (columns,
  rafts, lanterns, the wind mobile, the Wind bar, platforms, visible fittings, round booths), "Allow them" (house
  finishes for interiors; `TowerHanji` only as framed paper).
- **Numbers:** 84,014 parts by count (ask 92,400, 26.3 percent of the headroom under 750,000), about 775 lights (60
  shadowed), about 1,060 Seats, 45 signs.
- **Judge record:** step 1 had five Sonnet rounds (0 blockers each; visible 4, 4, 1, 2, 2). The denser revision had
  the one round asked for (0 blockers, 4 visible, 12 minor); its fixes are in the plan and were not judged again.
- **Judge record (step 3, the elevator hall's keep-outs):** one round on 1da4bf189, 0 blockers, 5 visible, 5 minor,
  all fixed.
- **The reserved block** (local x -60 to 48, z -50 to 34): MOONLIGHT's G elevator hall (brief 66 answer 5), laid out
  in plan section 4 "The block's layout". The move's box x -18 to 18, z -24 to 24, core door on the -x face at z -6
  to 6, landing x -30 to -18, z -6 to 6, spawn (4, 0) facing -x (gust-sky's design values; its Opus design pass may
  refine them and will say so); b6's shell outer x -20.02 to 20.02, z -26.02 to 26.02, 0 to 88, door side confirmed
  (b6). Mine: the landing walk x -42 to -30 through the block, the concierge facing the door with 달빛 MOONLIGHT on
  its back wall, the strips' benches and planters, the lining of the shell's N, E and S faces (1,910 parts). b6 moves
  the hall walk's end to the landing; `hall_via` is (-36, 0).

## Agreed seams

- **b6:** one `Fitout` kind; ids `seoul.towers.facade.towers.Gust.fitout.<stop>.<zone>.<n>`; models flat in the
  tower's container, named by the skeleton's one function (`Gust.Fitout-Lobby-<zone>`); no row joins an existing
  element; b6 owns the shared pieces (the plan's section 10 list) and adds signs to `GameOut`; b6 cuts the portal's
  glass (it stood uncut on all three towers) and builds the core shell plain, its outer faces lined by gust-lobby.
- **b6's Fitout skeleton is on main at f5f97bf3e** (b6's message, 2026-11-12; read the files, not this summary):
  the stub is `src/game/fitout/gust_lobby.rs`, exporting `PACKAGE` (name, tower, stops, `hall_via` waypoints in the
  tower's study frame, build); inputs are `FitoutInputs` (t, place, stops as `StopVolume` keep-outs, walks, pieces as
  `PieceValues` from Kit); ids come from `Stop::element`, model names from `fitout::model_name`
  (`Fitout-<Floor>-<zone>-<n>`); pieces are in `src/game/fitout/pieces.rs`, whose header lists the shared set
  (`bench()` is the one worked piece, the rest declared and still to be filled in); signs are `GameSign` rows in
  `GameOut.signs`. Change only the package's own file and folder. Starting builds is the director's call.
- **gust-sky / the move:** the reserved block above.
- **b6, shared pieces (2026-11-12):** gust-lobby's Opus implementers write the shared pieces it needs, one file each
  in `src/game/fitout/pieces/<piece>.rs` re-exported from `pieces.rs`, one commit per piece, the house constructor's
  port at its part count in the landed API with a test of makeup, footprint and yaw, the table's status updated; shas
  to b6 for review before landing. gust-lobby is the only writer of `pieces/` until the other lobby builders start.
- **b7 (2026-11-12, agreed):** T1 and everything at or outside the glass are b7's; gust-lobby starts 2 inside the
  glass. The garden takes b7's planting shapes (`src/game/planting/stems.rs`, on `b7-64-detail` until it lands).

## Where the build stands

- **The package** (`gust-lobby-64-build`, aac1ffa45; switch `BUILT` off, so it adds nothing to the pages):
  fa4624f84 the FitoutInputs contract b6 approved (`Package::read` per-package Kit values, `values: &PackageValues`
  taken by name with a typed error, `ground`, `places`); b5040cc93 the switch, Kit values, study frame, layout and
  keep-outs read from b6's rows, the 12 columns (46 parts each) and route tiles, `hall_via` [[-36, 0]]; aac1ffa45 the
  north side re-laid from the three stadium doors, the Below stair and the service shaft
  (`design/north-relayout.md`), the plan-to-study inverse by dot products, the no-route-crosses-a-fixed-element test.
  Switched on: 24 elements, 848 parts. Tests: `fitout_gust_lobby` 10 pass, 2 red on the service walk only (it runs
  through the shaft; to be re-placed from Places); `--check-new` ALL PASS; `towers --check` not run (`hall_via` and
  the values fingerprint sit outside the switch, so check it before landing). b6 owes nothing: its `clippy
  --all-targets` warnings at f11aa8225 are its implementer's.
- **The service walk's data** (study frame, read from Places): shaft corners (-80.25, 152.82), (-62.77, 162.54),
  (-55.48, 149.43), (-72.96, 139.71); door centre (-76.61, 146.26) facing (-0.874, -0.486); its 12 x 12 landing
  (-73.69, 141.02), (-79.52, 151.51), (-90.01, 145.68), (-84.18, 135.19). The package reads these from Places;
  the walk joins the landing to the north cross aisle, keep-out the shaft's polygon.
- **Shared pieces** (b6's terms in "Agreed seams"; b6's reviews deferred until the work is released):
  pa: b537b8aca `Layer::solid`, `Frame::dir`, `PartRow::with_floor` (fit-out floor Kit.Detail.COPLANAR_SET),
  bab2b2258 sofa 35, b7b314e49 armchair 22, 711ccc536 low table 36, 726a2459b side table 12 (13 with its rim);
  check.sh and `--check-new` PASS. pb: a3b44ee89 slat screen (5 + slats), 92a101d21 planter (10, 25 with its tree),
  5a3d45c24 console with jar (19; the table's 20 counted the call site's light carrier), 3b3ef9597 desk 25;
  check.sh PASS. pc: 0889fe876 seokdeung 11, da7164982 table lamp 6, 88b031799 hanji lantern 21 hanging and 19
  standing, bdd988d69 raft 70 plus its carrier, cccf388ec post lantern 15 (sizes from DistrictPlan, fingerprinted);
  tests and `--check-new` PASS, check.sh stopped at the wind-down before its final line. pb and pc carry
  cherry-picks of pa's first two commits.
- **The plan:** on main at 22dd00aed, with `design/margin-threshold-axis.md`. `gust-lobby-64-plan` adds 1b347cf83
  (`design/north-relayout.md` copied in); plan.md does not yet carry the north re-lay or answer 17.

## Next steps (when the director releases the work again)

1. Merge the north re-lay into plan.md (sections 1, 4, 5 to 8, 9's Kit list with the house Brass, 10, 11): totals
   84,135 parts (ask 92,400 stands), 73 post lanterns, lights 781 by section 7's sum, Seats about 1,060, 54 signs;
   record answer 17; redraw the render (`render3.py` in the scratchpad is throwaway; the rect list is the design's
   item 4). Decide the design's items 7 (assumed piece sizes: read true footprints), 8 (garden court's edge on the
   service walk) and 9 (east strip table 4.5 from the wind bar). One Sonnet judge round, then land.
2. Merge pa, pb and pc into one pieces branch (pieces.rs conflicts are unions), fold the duplicates (the side table's
   and the console's discs; pc's own read of Detail.RECESS against PieceValues.recess), decide the side table at 12 or
   13, give the shared turn check lights, run check.sh to its end, send b6 the sha for review, land on main unwired.
3. The package: rebase on b6's final step 4 sha; place the service walk and landing from Places; then build zone by
   zone from the Fable designs (margin, threshold and axis first: `design/margin-threshold-axis.md`) with Opus
   implementers. The garden waits for b7's planting (`stems.rs`, on main once b7-64-detail lands). Lands in its own
   turn after the move's turn 3 (the user, answer 18), switched on there.
4. The package's test: every route at 12 and every seat, counter and zone at 6 by the crate's walk flood; no route
   crosses a fixed element; nothing in a keep-out. No other threshold.

## Open items

- Lighting coverage is unproven on paper (`RaftDown` only just reaches the floor from +24). If the built hall reads
  dark, a brighter tower-hall fill is a new light value needing the user's yes (plan section 11 question 5).
- Gaps against the house the shared pieces can't carry (PieceOut has no tags or attributes), to raise with the director
  as placeholders: the trees' canopy sway (SwayTag, Pivot), the seokdeung's FlickerTag, the post lantern's day-night
  switch at the StreetLamp hour, the hanji lantern's lettering (goes through signs), the desk's wordmark plate (the
  package hangs 달빛 MOONLIGHT on row DESK_PLATE as a sign).
- The design's lights exceed the plan's: the block's margin 52 against 14 (hanji panels, wordmark washes, desk lamps).
- Doors: three stadium doors (final, b6), sliding leaves run by b3's doors runtime; benches and standing tables within
  40 of a door hold its leaves open (accepted).
- README section 33.4 gets the hall's fit-out at the turn.
