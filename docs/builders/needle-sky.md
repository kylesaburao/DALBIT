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
    Models `Needle.SkyFloor.Fitout.<zone>`. No row joins an existing element.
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
- **Open for the build:** whether the Sky Garden's dusk switch (`Kit.SkyArt.GardenLights`) reaches lights of kind
  `GardenUplight` on this floor (the plan's open item 5).
- **Next:** when the skeleton lands, brief implementers (Opus) per zone in `src/game/fitout/needle_sky`: the layout
  data with the keep-outs reserved first and the four README section 4 checks as its test, then the floor, the
  court, the four venues, the promenade and the sign plates; each brief gives the plan, the footprint table and
  b6's contract above. Files: the plan's section 10. Then one `moonlight-writer` turn through b6's expected diff
  and one Play, both cleared with the director.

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
