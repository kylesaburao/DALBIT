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

**Worktrees:** session scratchpad `meshes/wt` on `meshes-72`.

**Live:** nothing yet.

**In flight:** survey of the table items (`docs/detail-notes/72/`).

**Open items:** design, pipeline extension, modelling batches, review sheet, uploads, runtime switch, Play check
(brief 72 items 12 to 16).
