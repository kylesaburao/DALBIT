# needle-sky: NEEDLE's sky floors (brief 64 item 32)

Started 2026-11-12 by the director (session k-bbq-roblox). The user: "Every floor accessible by the elevators should
be fully detailed at the level of furniture and construction detail as the moonlight bbq floor".

## The area

- **Owns:** the fit-out of NEEDLE's lift stops above the street. There is one: `SkyFloor` at 3,010 (storey 226,
  "전망대 / SKY DECK"), the whole 470 octagon inside the crown's first glass tier.
- **Does not own:** `tools/rs/seoul-facades` outside its package (b6's: the lobby, its floor, the 30.3 shell, the
  `Fitout` skeleton and the shared `src/game/fitout/pieces` library), b7's windows and trim, b5's crates, the show
  fixtures, Kit's Palette, Finish and Lighting.
- **The brief:** `docs/detail-notes/64/fitout-brief.md`, brief 64 items 32 and 33.
- **Worktree and branch:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-needle-sky`, `needle-sky-64-plan`.
- **No test place.** Sibling on the tower: needle-lobby.

## State (2026-11-12, hand-over: the design is done, no code written, nothing built)

The Fable builder that wrote the plan stops here (the user: Fable for detailed physical design, Opus to
orchestrate; `.claude/agents/builder.md`). A new needle-sky orchestrates the build from this file and calls Fable
design subagents for fine detail.

- **Live:** nothing of this area. MOONLIGHT 397,491 parts; NEEDLE 18,941.
- **The plan (the spec for the build):** `docs/detail-notes/64/fitout/needle-sky/plan.md` at main cdfaaee59, with
  `footprints.md` (153 footprints: the layout's record) and `plan.png`. Programme: arrival court, four avenues, bar
  lounge, tea house, gallery, winter garden, promenade. Estimate 44,831 parts, budget 49,000; about 240 lights;
  about 476 Seats; 24 sign plates.
- **Judge loop** (item 33): five rounds, 12, 7, 6, 5 and 6 points (no blockers); all fixed or recorded in the
  plan's section 12; no judge returned "no issues". Round 5's fixes, b6's and b7's answers folded in afterwards and
  section 13 are unjudged.
- **The user's answers** (brief 64 item 36): built as planned at 49,000; the three departures accepted (the lit
  interior through the glass, the tile floor, rafts and trees seen from outside); house finishes allowed for the
  interior and furniture; in-ground uplights kept, recessed.
- **Sign texts:** the 24 plates and their texts are the plan's section 13, settled (the director, 2026-11-12: the
  builder's to settle, no user look): plain names, Korean then English, Kit's names where they exist.
- **Agreed with b6** (by message, 2026-11-12):
  - Element ids `seoul.towers.facade.towers.Needle.fitout.1.<zone>.<n>` (stop 1 = SkyFloor; zones 0 to 7 in the
    order floor, court, avenues, bar, tea, gallery, garden, promenade; n = 0, or the face 0 to 7 for the promenade).
    One Model per element, flat in the tower's container, named `Fitout-<Stop>-<zone>-<n>` (`Needle.Fitout-SkyFloor-7-0` to `-7-7` for the promenade) by the skeleton's one naming function, never a literal (b6, 2026-11-12: `fitout` sorts before `lobby`, so a model inside the stop's would be left unparented). No row joins an existing element.
  - Pieces take plan coordinates (x, y, z height) and a yaw in plan degrees counter-clockwise from plan +x; NEEDLE's 270 turn is this package's to apply (the footprint table is already in plan x, y). The shared library holds atomic pieces and compositions two or more packages use; compositions only this package uses (lounge cluster, venue cells) are this package's, built from the shared pieces (b6, 2026-11-12).
  - b6 lands the `Fitout` skeleton (branch `b6-64-fitout`) with `src/game/fitout/pieces`: a local frame of origin
    and yaw, a finish set passed in, the house constructor's size parameters; returns rows and lights. A piece two
    or more packages ask for is shared; one only this package asks for is this package's. The table in
    `pieces.rs`'s header says which. Zones can start against the declared signatures while b6 fills the pieces in.
  - This package owns only `src/game/fitout/needle_sky.rs`, its folder and its tests.
  - The shell cladding (walnut slats, skirting, crown on the shell's three blind outer faces, in this package's
    rows, `COPLANAR_SET` off b6's walls, the mouth face and the lift wall's bay clear): yes.
  - Signs: the skeleton adds a signs list wired to seoul-core's sign rows.
  - The floor inside the lobby and shell is b6's; this package's tile floor starts at the mouth line and bevels
    down to the lobby's 3,010 with no lip. The soffit beams stop at the shell's keep-out.
- **Agreed with b7:** none of its rows come inside this tier's glass or assume it stays empty.
- **Open with b6:**
  1. The skeleton's sha (not on main at c6ba8f8a8; b6 will send it).
  2. The split of the piece list (the plan's section 9) between the shared library and this package.
  3. The SkyFloor shell's outer size and top at NEEDLE, from b6's item 30 pages at integration. Until then the
     keep-out is provisional: plan x 2236 to 2264, y -219 to -181, floor to soffit, with a 12-wide clear mouth east
     of x 2263.817. When it arrives, re-check the court ring at 12 wide.
- **Open for the build:** answered: `Sky.DayNight` finds lights by its CollectionService tag and the light's kind
  name anywhere in the place, so `GardenUplight`s built through `src/game/park/lights.rs`'s carrier and tag switch at
  dusk here; the Sky Garden's ceiling dimming (`SkyCeilingGlow`) reaches only the Sky Garden.
- **Next:** the implementer briefs are drafted in `docs/detail-notes/64/fitout/needle-sky/build-briefs.md` (common
  part with b6's contract, the order L, P, zones in parallel, S; a coverage table giving every plan row one brief and
  element; one section per brief). Their **[skeleton]** blocks wait on b6's sha (the entry point, naming function,
  `pieces.rs`'s signatures and table, the signs row type). Reuse found: the `keepout` crate for the keep-outs and
  `src/checks/grid.rs` and `walks.rs` for README section 4's flood. Paused 2026-11-12 by the usage cut (critical path
  only until the 11pm reset): no implementer or design subagent started. On resume: (1) a Fable design pass split by
  piece kind (seating compositions and the two counters; gallery, garden and hero pieces; floor, overhead and glass
  line, parametric on the shell keep-out; promenade bays, telescope and sign placement) into `detail/` beside the plan,
  if the director clears its cost; (2) fill the [skeleton] blocks from b6's skeleton, on main at f5f97bf3e (b6, 2026-11-12): the stub `src/game/fitout/needle_sky.rs` exports `PACKAGE` (name, tower, stops, hall_via, build); inputs `FitoutInputs` { t, place, stops (StopVolume keep-outs), walks, pieces (PieceValues) }; ids via `Stop::element`; names via `fitout::model_name`; pieces in `pieces.rs` (header table of shared pieces; `Frame` in plan x, y, z and yaw CCW from +x; each piece takes its finish struct, house sizes, `&PieceValues` and a `PieceTag`, returns `PieceOut { rows, lights }`; only `bench()` is filled, the rest after the usage reset); signs as `GameSign` in `GameOut.signs`; (3) start L, then P, then the
  zones.

## Facts worth keeping

- Tower axis plan (2252.067, -200), turn 270. DalbitSeoul's world frame is (plan x, plan z - 2000, -plan y).
- Inner glass apothem 226.5; clear height 56 (3,010 to 3,066); 32 piers 0.5 proud of the glass; hanji screens
  outside each face's middle third. The stone course's top is the walkable floor today.
- The lobby: plan x 2240.317 to 2263.817, y -215 to -185; the mouth opens east at x 2263.817.
- Crate rules for game rows (b6): shapes Box, Wedge, Cyl, Ball; nothing thinner than 0.135; different finishes
  never coplanar (`Kit.Detail.COPLANAR_SET`); finishes `P:<entry>` or `K:SeoulTowers.<entry>`; lights through
  `GameLight`; flags collide, seat, shadow; signs through the skeleton's signs list.
- The restaurant's parts per piece and density: the plan's section 4 and 5 (measured on the offline mock build).
- The step-1 drawing script was a throwaway in the session scratchpad; the footprint table is the layout's record.

## Open items

- None beyond the state above.
