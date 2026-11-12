# skygate-lobby: SKY GATE's ground hall fit-out (brief 64 items 32, 33 and 36)

Started 2026-11-12 by the director (session k-bbq-roblox). The user: "Every floor accessible by the elevators should be
fully detailed at the level of furniture and construction detail as the moonlight bbq floor". The first builder (Fable)
did the survey, the plan and its denser revision; from here an Opus builder orchestrates the build and calls Fable
design subagents for fine physical detail (the user, `.claude/agents/builder.md`).

## The area

- **Owns:** the fit-out of SKY GATE's ground hall, the inside of its street entrance and its one street-level lift
  stop (the Core bank's `Lobby`; LegA and LegB have no street stop, their lowest are skygate-sky's). In the crate:
  `tools/rs/seoul-facades/src/game/fitout/skygate_lobby.rs`, its folder `skygate_lobby/` and its tests, once b6 lands
  the `Fitout` skeleton. Docs: `docs/detail-notes/64/fitout/skygate-lobby/` and this file.
- **Does not own:** the crate, its registration and `src/game/fitout/pieces` (the shared furniture: b6's, merged from
  the six packages' lists); the hall's envelope, glass, slab and floor element, the LiftLobby and its 30.3 core, the
  stadium passage and door (b6's); the portal's frame, threshold and reveals, trim and windows (b7's); SKY GATE's stops
  above the street (skygate-sky's); b5's crates; Kit's Palette and Lighting (frozen).
- **Read first:** `docs/detail-notes/64/fitout-brief.md`; brief 64 items 30 to 36 in `docs/prompts/64-tower-facades.md`;
  the plan `docs/detail-notes/64/fitout/skygate-lobby/plan.md` (the spec for the build), its render `ground-hall.png` /
  `.svg`, and `placements.md` (every drawn piece's rectangle and the walks, study frame).
- **Worktree and branch:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-skygate-lobby`, `skygate-lobby-plan` (docs only
  so far, all landed; make a new branch for code).

## State (2026-11-12: the denser plan is on main at 49df0b7ff; nothing is built)

- **Live:** nothing of this area's. MOONLIGHT 397,491 parts; the hall holds 114 rows (floor, the Below stair's head, the
  service shaft, a 39-part LiftLobby) and 2 lights. The street is world Y -2000.
- **The user's answers (item 36):** density "Denser"; additions "Accept all" (the lit hall through the glass, coffers,
  pavilions and tall pieces; the tea pavilion and bridge kept); finishes "Allow them" (the house's finishes for
  interiors and furniture, the towers' entries for the building, the tower hanji glow only as framed paper). The floor:
  0.2 tiles on b6's slab by b6's substitution route, for all lobby packages. Signs: b6 and b5 add a text field to
  rows; the thirteen plates are built when it lands (wording in plan section 7 item 4, not yet put to the user).
- **The plan:** walks at 12 (north leg 16), a 12 promenade inside all the glass, zones out to it and in to the core's
  ring, 6 between groups: arrival hall with reception, bar lounge with a bar pavilion, garden court with a tea pavilion
  and pond, gallery, library, stadium concourse with ticket and cloakroom pavilions and kiosks; a 48-lantern field over
  the crossing; a dress band and a 40-high tteulsal screen on the lift core; 8 by 8 floor tiles, a kerb, beams, ribs
  and glowing coffers. **50,441 parts, 545 lights, 631 Seats; 55,500 parts asked for with a 10% allowance** (15.7% of
  the headroom under the 750,000 cap); 23 parts per 100 square studs against the restaurant's 49.
- **Judged:** step 1 five Sonnet rounds (plan section 9; no round was clean, every issue fixed or recorded); the
  denser revision one round: 0 blockers, 0 visible, 5 minor, fixed.
- **Not checked:** nothing walked in Play; MOONLIGHT read in Edit mode only. Per-unit counts for the maple, UMBRA's
  bookcase and the pendants are estimates, to measure before those pieces are built.

## b6's seam (its messages of 2026-11-12; confirm against the skeleton when it lands)

- One `Fitout` element kind; `src/game/fitout.rs` with a stub per package and one merge point in `run/tower.rs`. This
  package edits only its own file, folder and tests: never `names/element.rs`, `game/elements/kind.rs`, `game/mod.rs`
  or `run/tower.rs`.
- Element ids `seoul.towers.facade.towers.SkyGate.fitout.Lobby.<zone>.<n>`, one element per zone (plan section 6
  lists them). Models are flat in the tower's container, named by the skeleton's one function
  (`SkyGate.Fitout-Lobby-<zone>`), never a literal. No fit-out row joins an existing element.
- Rows carry parts with collide, seat and shadow flags (`game::RowFlags`) and lights (`game::GameLight`: `spot`,
  `surface`, `point` or `kit:<Kit.Light kind>`). Prims: box, wedge, cyl, ball; thinnest 0.135. No text yet.
- Finish keys: `P:<entry>` (Kit.Palette), `K:<table>.<entry>` (that Kit table's Finish), `F:<entry>` (Context.Finish).
  Existing entries only; the plan's section 4 lists the ones used.
- Stand off b6's faces by its coplanar set; declare each contact. Nothing inside the LiftLobby model. Call panels,
  directory plates, car doors and teleports are the lifts' runtime: don't model them.
- Keep a 12-wide walk from the portal and from the stadium door to the lift mouth; keep the Below heads' landings
  clear; nothing in the stadium envelope.

## b6's skeleton (on main at f5f97bf3e; b6's message, not yet read in the code by this builder)

- The stub is `src/game/fitout/skygate_lobby.rs`, exporting `PACKAGE` (name, tower, stops, `hall_via` waypoints in the
  tower's study frame (x, z), build). Inputs: `FitoutInputs { t, place, stops (StopVolume keep-outs), walks, pieces
  (PieceValues from Kit) }`.
- Ids through `Stop::element` (`towers.<T>.fitout.<stop>.<zone>.<n>`); model names through `fitout::model_name`
  (`Fitout-<Floor>-<zone>-<n>`, flat in the tower container).
- `src/game/fitout/pieces.rs`: its header holds the merged table of shared pieces. `Frame { origin: plan x, y, z
  height; yaw: plan degrees counter-clockwise from +x }`. A piece takes a per-piece finish struct, its house sizes,
  `&PieceValues` and a source `PieceTag`, and returns `PieceOut { rows, lights }`. `bench()` is the one worked piece;
  the others are declared and get filled in later.
- Signs: `GameSign { part (row index in its element), face, text, font, colour, style }` in `GameOut.signs`.
- Starting builds is the director's call.

## Next (in order)

1. Wait for b6's skeleton and `pieces` module on main, and from b6: the 30.3 core's outer faces and the mouth's side
   (the plan's 60 by 60 keep-out at x -50..10, z 20..80, the band and the ring are provisional and move with them),
   whether its core walls are clad (else this package clads three faces, 240 parts), the 30.1 door's place (drawn
   near study (11.8, 179.5)), the bay's ends, and the floor's substitution route. Send b6 the piece list (plan
   section 4, the rows down to the totem).
2. Agree the portal's inside with b7 (this package builds nothing in the portal's depth).
3. Build through `implementer` subagents with model "opus", one per sub-task, in this order: `layout.rs` (walks and
   keep-outs first, then the placement table from `placements.md`) with `check.rs`; the envelope (floor, kerb,
   ceiling); the zones, one element each; the pavilions; the feature pieces (lantern field, tteulsal screen). Fable
   design subagents for the fine detail of each piece that `pieces` does not supply (the bar and back bar, the tea
   pavilion, the tteulsal screen, the lantern, the planting beds, the display walls and bookcases).
4. Redraw the render from the built layout; the turn is b6's crate's (ask the director how the six packages deploy).
5. README section 33.4 gains the hall's fit-out at the turn.

## Open items

- The sign plates and their wording (waits for the rows' text field and the user's word on the wording).
- The Below stair's opening stands 8.5 from the junction-bay glass (about 7.5 with its rail): b6's, raised with it.
- The scratch script that drew the render and counted the bill is not kept; `placements.md` is its output.
