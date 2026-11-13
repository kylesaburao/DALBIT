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
- **Worktree and branch:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust-lobby`, `gust-lobby-64-plan` (docs
  only so far; landed with `tools/land.sh`).

## Live state (2026-11-12: the plan is done, no code exists)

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

## Next steps (for the builder that takes this over)

1. The build is released (the director's task message to gust-lobby, 2026-11-12: reserve, judge, build offline, land):
   offline in `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust-lobby-build`, branch `gust-lobby-64-build`.
2. Build zone by zone as separate elements (keep-outs first: routes, the block's keep-outs, the heads, columns' 6), with
   a Fable design subagent detailing each zone's pieces to the restaurant's counterparts named in the plan's section
   5, and Opus implementers writing them and the shared pieces (b6's terms above). The garden waits for b7's planting
   shapes.
4. The package's test: every route at 12 and every seat, counter and zone at 6 by the crate's walk flood; nothing in
   a keep-out. No other threshold.

## Open items

- Lighting coverage is unproven on paper (`RaftDown` only just reaches the floor from +24). If the built hall reads
  dark, a brighter tower-hall fill is a new light value needing the user's yes (plan section 11 question 5).
- The stadium door's x is b6's item 30.1 value (drawn provisionally at x -6 to 18).
- README section 33.4 gets the hall's fit-out at the turn.
