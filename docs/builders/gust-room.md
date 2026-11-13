# gust-room: MOONLIGHT's outer walls made into a room of GUST's junction storey (brief 66 answers 20, 21)

Started 2026-11-13 by dir1 (a second director session under the main director dir-1). Reports to dir1 as `main`.
Runs on Opus; fine physical design goes to Fable design subagents, judges are Sonnet (`.claude/agents/builder.md`).
The second gust-room took the area over from the first on 2026-11-13 (dir1's overlapped replacement).

## The area

- **Owns:** the Building's outer walls, now standing inside GUST's junction storey J, made into a room of GUST
  rather than a building inside a building: their design and build, and fixes to them.
- **The user's words** (`docs/prompts/66-moonlight-move.md`): answers 20 and 21 (the walls become a room integrated
  with GUST), 22 (after the move), 23 (nothing opaque between MOONLIGHT and the outside on J's faces), 24 (NPC paths
  walkable at `Kit.Npc.AgentRadius` on the turned frame; the preserved interior isn't moved without the user's word).
  The design answers: 21.4, 21.8 to 21.11, 21.16 to 21.19, 21.23 ("Accept, build it", "5 tiers, 2 high"), 21.28 (the
  joins), 21.30 (near-view detail, "GUST's titanium"), 21.32 ("Release it").
- **Files (all in `studio/build`):**
  - `Build/Room.luau` (the cladding, its near-view detail and the shared surface: PartSpec, keep-outs, write) and
    `Build/RoomSteps.luau` (the sitting steps and their detail); `Kit.Room` (values, names, finish roles, gate, deck,
    keep-outs, `Declared` stand-outs, and the one switch `Kit.Room.Built`);
  - the walls' changes to existing elements, each keyed on `Kit.Room.Built` in `Build/init.luau`: `Systems.Structure`
    (CladIn set-back, no deck edge bands), `Systems.Envelope` (no fins, HWA's blank-wall lower panes TowerOak),
    `Systems.Portal` (the gate into `Facade.portalEnd`), `Zones.Portal.Garden` (the lean rail cut, the telescope skip),
    `Systems.Room` and `Zones.Room.Steps`;
  - `Build/Facade.luau`'s gate end (posts, guards, deck piece and their detail);
  - tests: `studio/gates/tests/room_joints_test.luau`, `room_steps_joints_test.luau`, and the walls' lines in
    `service_joints_test.luau`, `build_mock_test`, `studio/build/tests/ground_hall.luau` and `on_frame.luau`.
  The Building's changes merge to main only at this area's MOONLIGHT turn.
- **Does not own:** the hall and park round the building (gust-hall), the Building's frame, NPC walks and the
  updraft (gust-sky: `studio/player/client/UpdraftRules.luau` and F6, whose cut and catch read `Kit.Room`), GUST's
  facade and the Junction keep-out (b6, `tools/rs/seoul-facades`), the preserved interior.

## Worktrees and branches

All under `/Users/kyle/Documents/MOONLIGHT/`:
- `k-bbq-roblox-gust-room` on `gust-room-design`: the design note and page. Docs only; lands through `tools/land.sh`.
- `k-bbq-roblox-gust-room-build`: the build worktree. Its branches `gust-room-build`, `gust-room-turn` and
  `gust-room-sums` are landed; `gust-room-record` holds the record step.
- `k-bbq-roblox-gust-room-xjunction` (`gust-room-xjunction`): b6's approved Junction keep-out growth by the steps
  (5438ba16b), being rebased on main with b6's checks (below).

## Live (MOONLIGHT, saved by the user 2026-11-13)

- **On main:** the walls at 596512cb2 (gust-room-turn: the walls, the UpdraftRules cut and gust-sky's F6 fef92be4c);
  the live sums at 5d0c97dab.
- **The Building:** 58,558 rows (checksum 461340516), 57,473 parts. Rows: Structure 387, Envelope 336, Portal 842,
  Portal/Garden 848, Room 1,408, Room/Steps 1,645. Seats 870 (192 player-only pads in Room/Steps). Workspace 400,508
  parts. Locks PASS; joints and coplanar PASS (offline on 596512cb2).
- **The route gate on the move's frame:** 334 targets, 328 ok, 2 narrow, 4 leg, 0 FAIL; both controls behaving
  (playtest a8bb8e5489b914294).
- **The one switch:** `Kit.Room.Built` false builds the Building exactly as before the walls (mock_snapshot --ref
  origin/main all SAME at a458c14b0, digest included; rules.md "Construction architecture" item 7).
- **The backup** `ServerStorage.Building_PreGustRoom` (the Building before the walls) stays in MOONLIGHT until the
  phase gate passes; then gust-room deletes it. TestPlace holds `Building_GustRoomPre` and `Building_PreGustRoom`
  (test place, not saved).

## In flight

- **The record step** (`gust-room-record`): Workspace.README sections 1, 3, 5, 13, 18 (and 32's walls cut if
  missing), DECISIONS, STATE and this file; lands through land.sh.
- **The Junction patch** (`gust-room-xjunction`): rebase on main, then b6's conditions: `towers --check` 0 of 16
  files differ, `Kit.Room.KeepOut` reads Static under b5's option A, the crate's tests and clippy. Then land, with
  no generated row changes (cache keys change once). b6's condition 4: soffit slab 826 (1,999 to 2,001) reaches 1 into
  the plate keep-out's bottom, the move's declared contact (mass in mass, no face showing); MOONLIGHT's sibling
  build showed nothing, so it stands as a known invisible overlap.

## Open items

- **gust-sky (F6, its next turn; the user: "we shouldn't be holding back the actual physical build on the player
  safety mechanism"):** the W court isn't covered by F6's net; a walk-off from the N steps is a Direct set-down to
  (148, 235.2) beyond GustReach and its gust is refused (F6b announces it); the carry velocity.
- **gust-hall:** `Kit.Hall.PaveT` is agreed as the home of `Kit.Room.Detail.HallPave` (0.1, the paving's top over
  J's slab). When gust-hall's Kit hunk lands it sends the sha; `Room.luau` then reads `Kit.Hall.PaveT` and `HallPave`
  goes, a value-identical change that waits for a MOONLIGHT turn (it is Build-read). gust-hall's bridges butt the deck
  pieces (x 186.7 to 199.5) and its floor courses stop 0.02 short of the kerb (21.29 v3.2).
- **render_plan:** `plans/render_plan.py` and its sheet stay stale at the corridor's ends (two telescopes and full
  rails) until its Rust rewrite folds `Kit.Room.Gate` into the plan source (the user, 21.19).
- **Splits outside this brief:** `Kit.luau` (about 18k lines) and `Build/init.luau` (about 5.6k) are past the split
  rule.

## Lessons kept (for whoever builds here next)

- A test place's scratch stand-ins (TestPlace's `Workspace.DalbitSeoul.Towers.ScratchGust`) block routes and updraft
  cases: take them out for the Play only (gates.md).
- Held doors are read back open and given `Kit.Npc.DoorSettle` before their targets (gates.md); the four restroom
  doors are on the list.
- `msizes snippet --digest` is the one-call sync check (tools/rs/README.md "msizes").
