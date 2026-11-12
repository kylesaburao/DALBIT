# needle-lobby: NEEDLE's ground hall fit-out (brief 64 items 32 and 36)

Started 2026-11-12 by the director (session k-bbq-roblox). Brief: `docs/detail-notes/64/fitout-brief.md`. The first
needle-lobby (Fable) did the survey and the plan; an Opus needle-lobby orchestrates the build from this file and calls
Fable design subagents for fine physical detail (the user, 2026-11-12, `.claude/agents/builder.md`).

## The area

- **Owns:** the fit-out of NEEDLE's one street-level lift floor: the ground hall (the `Lobby` stop, z 0), the
  inside of its street portal and the hall side of its three stadium doors. Package, once b6's skeleton is on main:
  `tools/rs/seoul-facades/src/game/fitout/needle_lobby.rs` and its folder and tests.
- **Does not own:** the crate, its registration files, the `Fitout` kind, the shared furniture kit
  `src/game/fitout/pieces`, the LiftLobby, the core, both slabs, the portal cut, the passage and stadium doors (b6);
  the glass, the portal's frame, threshold and lit head (T1) and the pier chamfers (b7); Below's stair, service shaft
  and landing (b5); `SkyFloor` (needle-sky); Kit's Palette, Finish and Lighting.
- **Worktree and branch:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-needle-lobby`, `needle-lobby-plan` (docs
  only so far; cut a new branch from main for code).

## Live state (2026-11-12, end of step 2's plan revision; no code written, no implementer started)

- **In MOONLIGHT:** nothing of mine. The hall is 73 parts (23 floor slabs, the 39-part LiftLobby, 11 Heads parts),
  2 Lights, no Seat: one 88-high room, a 550 octagon at plan x 1977.067 to 2527.067, y -475 to 75.
- **The plan (the spec for the build):** `docs/detail-notes/64/fitout/needle-lobby/plan.md` on main at a83bf4015,
  with `lobby-plan.png` and `lobby-plan.svg` beside it. 68,052 parts, 511 Lights, 762 Seats: 11 named zones, 84
  pavilion bays (32 square, 6 apart, 8 from the glass) of six types, a hung coffered ceiling at 85 to 88, floor joint
  lines and inlays, cladding and a hero moon on the core, a portal vestibule, glass-foot skirting and 12 window
  ledges. Section 2 holds every walk, zone and bay rectangle in plan coordinates and the rule for the inside of a
  bay; section 3 the parts per piece; section 7 the boundaries.
- **How the plan's tables were made:** a throwaway script generated the bay positions (a greedy scan on a 2-stud
  grid against the walks, fixed pieces and zones), both part tables and the render. It is not committed; the plan's
  tables are the record, and `layout.rs` should carry the same rectangles as data.
- **The user's answers** (brief 64 item 36): density "Denser" (this plan); additions "Accept all" (the lit hall
  through the collar glass, the hero moon, greenery, the lobby bar, floor lamps and picture lights, sliding portal
  leaves parked open); finishes "Allow them" (house finishes for interiors and furniture, tower entries for the
  building, tower hanji glow only as framed paper). The director: one hidden fill Light per pavilion and coffer,
  downlight rings Neon only; signs built when the rows' text field lands.
- **Judging:** step 1 ran five Sonnet rounds (13, 9, 8, 5, 7 issues, all fixed or one upheld as not applicable);
  step 2's revision had one round (4 issues, fixed). The last fixes of each were not judged again.

## Agreed with other builders (2026-11-12)

- **b6:** one `Fitout` element kind and a stub per package; ids
  `seoul.towers.facade.towers.Needle.fitout.Lobby.<zone>.<n>`; Models flat in the tower's container named
  `Fitout-Lobby-<zone>` by the skeleton's function (never a literal); no new row joins an existing element. The
  hall's walks are registered as waypoints (the plan's section 2 lists mine; b6 takes them into `WALK_CORE` and a
  stadium route). Mine: the hung ceiling under the uncut slab, floor lines flush with no lip at doors, cladding and
  the moon standing proud of the core's faces, skirting. Rows carry parts, Seats and Lights; text comes with b6's
  and b5's rows change.
- **b7:** T1 is b7's, within 1 of the portal cut's faces and outside the glass line; everything inside the hall
  glass is mine, from 2 inside the glass line. None of b7's trim reaches inside the glass.

## b6's skeleton (b6, 2026-11-12: on main at f5f97bf3e)

- My stub is `tools/rs/seoul-facades/src/game/fitout/needle_lobby.rs`, exporting `PACKAGE` (name, tower, stops,
  `hall_via` waypoints in the tower's study frame (x, z), build). Change only that file and its folder.
- Inputs: `FitoutInputs { t, place, stops (StopVolume keep-outs), walks, pieces (PieceValues from Kit) }`.
- Ids through `Stop::element`; Model names through `fitout::model_name` (`Fitout-<Floor>-<zone>-<n>`, flat in the
  tower's container).
- Shared pieces: `src/game/fitout/pieces.rs`; its header holds the table of shared pieces. A piece takes a `Frame`
  (plan origin, yaw in plan degrees counter-clockwise from +x), a finish struct, its house sizes, `&PieceValues` and
  a `PieceTag`, and returns `PieceOut { rows, lights }`. `bench()` is the one worked piece so far; b6 fills the
  others.
- Signs: `GameSign { part, face, text, font, colour, style }` in `GameOut.signs`.
- The plan's waypoints are in plan coordinates; `hall_via` wants the study frame (plan = (2252.067 - z_study,
  -200 - x_study), `src/lower/place.rs`).
- Starting builds is the director's call.

## Next

1. Read b6's skeleton and `pieces` kit on main (above), then confirm with b6: the core's outer
   size (30.3), the three doors' built positions (30.1), and the walk registration.
2. Check the moved service shaft against b5's regenerated page (the plan uses today's shaft moved 14.06 east: plan
   x 2007.567 to 2027.567, landing to 2039.567, y -153.5 to -138.5).
3. Build through `implementer` subagents (model "opus"), one per module in the plan's section 8, keep-outs first;
   Fable design subagents for the fine detail of each piece and bay.
4. Signs (30 parts) when the rows' text field lands. Which street the east face fronts is still to be checked.

## Open items

- The hall floors' treatment is being settled once for the lobby packages (b6 asked skygate-lobby to bring it to the
  director); my lines assume flush joint lines over b6's slab.
- The plan's section 7 list.
