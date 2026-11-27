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
- **Pass 2 ids** (main f9b3afa07..13ec58374, MOONLIGHT turn 2026-11-20): the house chopsticks and scissors
  (`held_chopsticks`, `held_scissors`, selectors `Kit.Food.SeatTools.Mesh`), the dip dish, service tray and tool tray
  re-exports (15 replaced ids). FoodMeshes: 100 items, 5 finishes; MOONLIGHT templates 594, MeshParts 594,
  SurfaceAppearances 572 (built 12, a rerun builds 0). Play passed in MOONLIGHT; the service tray's brass band was read
  live, not judged by eye (the capture was too dark). Gen used one folder of symlinks,
  `scratch/meshes-72-p2ids/out`, because an item in two `--out` folders is an error.

## Brief 86 item 2.1: the import turn (2026-11-27, builder meshes)
- Roblox's mesh import turns a table mesh's file geometry 180 degrees about y (measured: uploaded FBX against
  EditableMesh in Edit on the scissors steel, house chopsticks and kettle body). `tablemeshes gen` ends every mesh
  placement's rot with `IMPORT_TURN` (`FoodMeshes.Turn`); a meshed liquid's RelCF is its item-frame pose
  (`FoodMeshRules.unturn`) and `FoodDrinks.setFill` keeps each part's own turn (seam note in `docs/builders/food.md`).
  No re-uploads; the templates are unchanged. Branch `meshes-b86-turn` (wt/b86turn).
- EditableMesh is blocked at run time in the test places (the experience's Security setting); geometry reads run in
  Edit, where it works.

## Brief 86 items 4 and 5: the cosmetics (2026-11-27, builder meshes; taken over from mb3 for these items)
- Item 4: the cosmetics were turned the same way (measured on 9 meshes, one per batch). ProfileParts places each
  cosmetic mesh at `CFrame.new(centre) * turn` (`ProfileMeshRules`' `turn` = `FoodMeshes.Turn`); a flair Liquid's RelCF
  is its pose without the turn. Python is frozen, so CatalogueMeshes' generator carries no turn.
- Item 5: 15 uploads (cosmetics-new, ShieldVisor, UnbrokenSteelRoughness) and 2 Mesh ids read from Model rows
  (BrassLine, HaloGlow); the 24 retired tongs rows stay blank. Landed at 40971aef0; MOONLIGHT's DalbitCosmeticMeshes
  rebuilt to 52 items, 91 MeshParts, 71 SurfaceAppearances (built 8), not saved until the user saves.

## Branches (worktrees under `$MOONLIGHT_ROOT/k-bbq-roblox-meshes/wt/`)
- `meshes-p2-tools` 5bc0985b9 (wt/p2tools), landed as part of 13ec58374: the dump's held_chopsticks and held_scissors items (selectors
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

- The chopsticks finishes carry the turn by batch (food-72, the measured kettle's), not measured on their own.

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
