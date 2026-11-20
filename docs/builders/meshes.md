# meshes: the table items' mesh pipeline and runtime switch (brief 72)

**Area:** every food, drink and tableware item on a table except the grill top, remodelled as a textured Blender
mesh with consumption stages (brief 72), the held tools' meshes (brief 74 item 38), and the runtime switch that shows
the meshes once an item's ids exist. Builder meshes, started by the director (dir4, 2026-11-16); this file is the
hand-over state of 2026-11-20 (director dir6). No test place of its own: Play checks run in TestPlace (placeId
135283198056591, port 34874) when the director opens it.

## Live (on main and in MOONLIGHT)
- **Templates** (aee69e0ef): `tools/meshes/table_ids.json` holds every uploaded id; the generated
  `DalbitFood/FoodMeshes.luau` (98 items + `Finishes` for the 5 chopsticks finishes, all complete; `lengths` per cut);
  `FoodMeshKeys` (one template per distinct mesh-and-maps spec, key the upload name or `name@owner`), `FoodMeshNames`;
  `Build/FoodMeshTemplates` fills `ReplicatedStorage.DalbitFoodMeshes` at Edit time (MOONLIGHT: 591 templates, 591
  MeshParts, 569 SurfaceAppearances; a rerun builds 0). Run it by the execute_luau in
  `docs/detail-notes/72/runtime-switch.md` section 1, in a spawned task (one call times out at about 3 minutes).
- **Runtime switch** (20e8c8c09): `FoodMeshModels` (dress, restage, paint, shorten, finish, bitten); the food files per
  runtime-switch.md section 2; `Kit.Food.Mesh`; HeldTools shows the chopsticks finishes; stage values compare at the
  table's 6-decimal precision; the hotbar redraws on MeshStage; an eaten-up portion Tool goes with its bites.
- **Held fix** (298654e7f): a piece past its length family dresses as its cut's slab meat shortened to its share and
  scales per bite; a pick that leaves a hand load puts the seat Tool away, and equipping a seat Tool sets the load back.
- **Order-row flash** (dee5ac969): OrderRowView stays hidden until the billboard reports a real size (OrderRowFit).
- **Grip** (4c4fb0f97, the user: "Pinched at one end"): `TipGrip` lays any keeps-size held item (strip, piece, leaf,
  wrap), parts and meshes alike, along the sticks, pinched TipGripShare in from its near end. Live check passed.

## Waiting on the user's uploads (ids back through the director)
- `$MOONLIGHT_ROOT/uploads/tools-74/`: the house chopsticks (3 files). `uploads/reupload-uv/`: dip dish and service
  tray re-exports (9 files; its list names the old ids replaced). `uploads/scissors-fix/`: the house and tray scissors
  rebuilt as two crossing blades (9 files; tray rows replace old ids). The 9 stale scissor files are held out in
  `$MOONLIGHT_ROOT/k-bbq-roblox-meshes/scratch/meshes-72-tools/held-out/`.
- When the ids come back: merge `meshes-p2-tools` onto main; put the ids into `tools/meshes/table_ids.json` (new keys
  for the house tools, replaced ids overwritten); `tablemeshes gen` with `--out` for `scratch/final/out`,
  `scratch/meshes-72-m9/out` and the tools exports (`scratch/meshes-72-tools/out` for held_chopsticks, `out_uv` for
  setting_dish and tray, `out_scissors` for held_scissors and setting_tools); land; then a MOONLIGHT turn rebuilding the
  templates (changed ones are replaced by fingerprint).

## Branches (worktrees under `$MOONLIGHT_ROOT/k-bbq-roblox-meshes/wt/`)
- `meshes-p2-tools` 5bc0985b9 (wt/p2tools): the dump's held_chopsticks and held_scissors items (selectors
  `Kit.Food.SeatTools.Mesh`), their modules, the `_setting.join` UV fix, the crossing-blade scissors, judge-brief.md's
  working-construction check, food's two-tools-contract.md section 5 line. Lands with the ids.
- `meshes-p2-recipes` e8f877669 (wt/p2recipes): `PlayKitRecipe.run(name)` / `report(name)` and the 8 food recipes
  (brief 83 item 5). Offline only; its first Play needs glue fixes. `food.finish` stays NOT RUN until the Profile owner
  adds a test-place grant for owner-only items. Known calls for its Play: the Order remote from the client
  (`ReplicatedStorage.DalbitFood.Remotes.Order:FireServer(tableKey, {Item = n}, seq)`), `ServerStorage.DalbitFood.EatCall`
  from the server, a table with no NPC diners.
- Scratch: `scratch/final/out` (the 98 items' export), `scratch/meshes-72-m9/out` (finishes), `scratch/meshes-72-tools/`.
  The other worktrees (wt, m1 to m9, gen, kit, rs, rsgen, rt, dump, pause, p2len, p2icons, p2t) hold landed or dead work.

## Held items (director's decisions)
- runtime-switch.md 2.9 (Build/Props empty setting): its own MOONLIGHT turn, an early one through rust's mturn.
- Grill sides on a slab or a Piece stay parts (food's CutKind call, next pass).
- The table's laid CHOPSTICKS flair stays parts (next pass).
- The dip dish's salt reads blue-grey in the baked render (pre-existing minor).
- The tray band wrapping the board's side stays as accepted.

## Rules learned
- The judge checks working construction: a mechanical object is built the way the real one works (scissors: two
  blades crossing at the pivot, each loop on its own blade opposite its tip); a strip split into a V is MAJOR
  (judge-brief.md check 3).
- A join of UV'd and bare parts collapses the bare ones to one texel; `_setting.join` drops all UVs then.
- Upload names avoid what Roblox's filter hit (Bottom, Fat, Bitten, Body, Shot); each upload batch gets its own
  folder holding only what its list names (the user bulk-imports whole folders).

**Files owned:** the table items' Blender modules and `tools/meshes/` table additions; `tools/rs/tablemeshes`;
`DalbitFood/FoodMeshes` (generated), `FoodMeshRules`, `FoodMeshKeys`, `FoodMeshNames`, `FoodMeshModels`, `TipGrip`;
`Build/FoodMeshTemplates`; `docs/detail-notes/72/`; the upload folders.

**Seams:** food (DalbitFood owner): changes to its files go through the runtime-switch agreement (section 5).
quality: EatHeldModel, EatFood, FoodClient. mb3: CosmeticMeshes and CosmeticMeshPlan (reused unchanged). npc-clock: NPC
food uses the same stage path.
