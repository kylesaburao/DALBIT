# meshes: the table items' mesh pipeline and runtime switch (brief 72)

**Area:** every food, drink and tableware item on a table except the grill top, remodelled as a textured Blender
mesh with consumption stages (brief 72), and the runtime switch that shows the meshes once an item's ids exist.
Started by the director (session dir4, 2026-11-16). Test place: TestPlace5 (placeId 87187194299516, Rojo port 34877,
checkout `k-bbq-roblox-testplace5`).

**Files owned:**
- The table items' Blender modules and their additions to `tools/meshes/` (shared with the cosmetics pipeline; mb3's
  cosmetics modules stay as they are).
- The new Rust crates for the food spec dump driver and the runtime mesh-table generator (in `tools/rs/`; builder rust
  owns the workspace conventions and is told about each crate).
- The generated runtime mesh table and the switch's owner module in DalbitFood (to be named at design). Changes to
  food's files (FoodModels, SettingModels, FoodDrinks and the other Food* models) are agreed with builder food first.
- Upload folders `/Users/kyle/Documents/MOONLIGHT/uploads/table-<batch>/` (outside git), each with a fill-in list.

**Seams:**
- food (DalbitFood owner; briefs 71, 73): the switch lands behind FoodModels; brief 71's rings build models through
  MenuCardModel → FoodRecipes → FoodModels in a ViewportFrame, so that path keeps working, and a mesh model keeps
  the parts model's PrimaryPart and bounding box. Grill-piece meshes fit brief 73's capacities (Kit.Food.Grill.Capacity).
- quality: also works in DalbitFood.
- npc-clock: owns studio/npc (NPC diners' food uses the same stage path).
- Cosmetics with meshes (CatalogueMeshes cups, plates, chopsticks, tongs) keep theirs.

**Worktrees:** session scratchpad `meshes/wt` on `meshes-72` (integration); `meshes/rs` on `meshes-72-rs` (Rust crate
`tablemeshes`: dump, the Blender pool wrapper, gen); `meshes/kit` on `meshes-72-kit` (Blender table mode, stages, the
contract `docs/detail-notes/72/mesh-contract.md`).

**Live:** nothing yet.

**In flight:** the skeleton (dump crate, Blender stage support, contract). Survey: `docs/detail-notes/72/survey.md`.

**Settled (director, 2026-11-16):** meshed held items swap sculpted bite stages instead of scaling, and "finished"
exists only for what stays on the table; each menu item is modelled as served; the stew pot is wired to its 8
spoonfuls (9 stages), bubbles and steam unchanged; a meshed item shows its mesh at every distance and the parts keep
the 50-stud switch; the empty-setting props are in, swapped at run time on clients; the champagne coupes and
tabletStand are out; a cut bite is a quarter strip long (brief 73). The props swap needs no studio/build change: a
client finds the Edit-time props by their existing names (a Build change only if truly unavoidable, then at the next
MOONLIGHT turn). DalbitWork's staff trays (WorkGear, WorkPropsParts; no builder) take the same tray mesh through the
same switch. Held morsels are one item per source food; the review sheet lists the upload count. User (items 17-19):
NPC food empties (npc-clock steps levels through food's API); a vessel per drink (survey section 8); sheet first, no
pilot.

The runtime switch lands on main only after its Play check in TestPlace5 has passed (BUILDER.md, 24de23b85).

**Open items:** design, pipeline extension, modelling batches, review sheet, uploads, runtime switch, Play check
(brief 72 items 12 to 16).
- Phase 2 (runtime): grill sides on a Slab or Piece show as their own food (director, 2026-11-17: Mushroom →
  mushroom_slice, Garlic → morsel_garlic, Kimchi → morsel_leaf), at their own laid size on the slab centre, with a
  plain darkening tint by the cook stage; the parts keep today's look until the meshes land.
- Before the final export: fold m2's table/_plated.py and m3's table/_plated_food.py (both define stage_top, share, mix,
  food_material, blob, place) into one helper, re-rendering to confirm the same output.
