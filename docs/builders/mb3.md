# mb3: cosmetics as meshes (brief 61 item 50)

**Area:** every cosmetic (about 60 MOON shop items, the VIP set, the 9 part-built premium items, the 4 NEW IN SHOP
items) remodelled as a textured mesh in Blender, sized and placed as its parts version. Reports to its director (dir5
in session 2026-11-17), never to the user. Every helper runs on Sonnet. No Studio writes, no test place.

**Files owned:**
- `tools/meshes/`: the Blender scripts (spec dump, shared library, item modules, build driver, `ids.json`).
- `studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau` (generated, once the first ids exist): per
  item its meshes `{ name, mesh, maps, size, centre, glow }`, box size and centre in the item's frame and unit.
- Upload folders `/Users/kyle/Documents/MOONLIGHT/uploads/cosmetics-<batch>/` (outside git), each with a list file.

**Seam with mb1** (agreed 2026-11-10; the user chose separate uploads with ids sent back, brief 61 item 51): mb1 owns
ProfileParts and the displays and writes the runtime switch against CatalogueMeshes (`complete(id)`, else the parts;
AssetService CreateMeshPartAsync and CreateSurfaceAppearanceAsync). Each Mesh is `{ name, mesh?, maps, want, size,
centre, glow?, liquid?, finish? }`. Glowing or animated pieces are their own untextured glow mesh; a cup's drink is a
liquid mesh shaped to its bowl, authored in the Liquid piece's frame (height along X) so FoodDrinks.setFill works
unchanged; the NECK stand stays parts.

**Pipeline** (`tools/meshes/README.md`): `dump_specs.py` (parts specs from Catalogue; the VIP and premium specs are
on main now, so `--local` on a worktree at main), `build.py --render` (turnaround in `docs/61-captures/`), `--export --upload <folder>
--uploaded <earlier folders>` (FBX per mesh, colour maps, shared roughness/metalness swatches uploaded once, the fill-in
list), `gen_catalogue_meshes.py --out <each batch's out dir>` (writes CatalogueMeshes from the manifests and ids.json).
Shared helpers in `items/_*.py`; a mesh shared by several items (silk scarf, tong arms and hinge) names each item's maps
by `map_prefix`; `FRAME_FROM` borrows a sibling's frame for an item with no parts spec yet (the 4 NEW items).

**Batches:** all 57 cosmetics (4 VIP, 9 premium, 40 MOON shop, 4 NEW IN SHOP) modelled, then refined by an Opus pass
(brief 61 item 56) and approved by the user in one review. Exported by `tools/meshes/export_all.sh <out root> <specs.json>` into
`/Users/kyle/Documents/MOONLIGHT/uploads/`: cosmetics-vip, -premium, -shop-chopsticks, -shop-cup, -shop-tongs,
-shop-plate, -shop-pin, -shop-neck, -shop-head, -shop-face, -shop-pocket, -shop-hand, -new, in that order, each listing
the files an earlier folder already uploads. Chopsticks bake at 1024 px (`TEX_SIZE` in their modules); the rest at 512.
Fixed answers: the HEXA mask is solid; the norigae hangs at the breast pocket; the gat is a see-through weave with chin
strings (real geometry, no alpha).

**Library rules learned:** a mesh shared by several items (silk scarf, tong arms and hinge) needs fixed UVs built from
the surface, not smart UV (the export asserts a shared mesh hashes the same in every item); a boolean leaves an empty
material slot (the bake asserts; drop it in the item); render and export run as separate Blender runs; black cloth
renders with `deep_black` (no specular) and one rim light.

**Worktrees:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-mb3` on `mb3-ids` (work, beside the repo);
`/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-mb3-export` detached at ae53ebc85 (the close-out tools, for re-exports).
Exports: `/Users/kyle/Documents/MOONLIGHT/mb3-out/out2/<batch>` (the 57 manifests; `outs.txt` there is the generator's
`--out` list), scratch upload folders in `mb3-out/uploads2` (never uploaded).

**Live:** tools/meshes and CatalogueMeshes (all ids null) on main; mb1's runtime switch on main. Nothing from mb3-ids is
landed, so every cosmetic still shows its parts.

**In flight** (closeout 2026-11-18): branch `mb3-ids`, tip d27c58fd2, in `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-mb3`:
- 8f982c2e0, 3bc53ef6b: ids from the 2026-11-17 upload filled in `tools/meshes/ids.json` (Mesh and Image rows only),
  CatalogueMeshes regenerated, generator wraps long tables as StyLua does (the user's one allowed Python fix),
  jade_tongs ids nulled (dir5: it becomes jade_chopsticks, which m9 makes). 44 of 57 items complete.
- a5f8124e9, d27c58fd2: Edit-time templates (dir5's choice (b): at run time CreateSurfaceAppearanceAsync rejects
  `Content.fromUri`, "ColorMap value should be an EditableImage Content", seen on TestPlace6). `Build/CosmeticMeshes`
  (constructor: `build(parent, catalogue) -> {built, kept, removed, skipped, failed, items, meshes, appearances}`, one
  pcall per create, a failed item stays absent and the next run retries it), `Build/CosmeticMeshPlan` (pure planner,
  fingerprints) with `build/tests/cosmetic_meshes.luau`, `ProfileMeshNames` (folder `ReplicatedStorage.DalbitCosmeticMeshes`,
  in ReplicatedStorage because clients clone too), ProfileMeshes clones from the folder (no AssetService). Four other
  owners' suite headers (build/tests ground_hall, on_frame, sky_car; npc/tests servespot) list the two new Build files.

**Resume steps** (in order):
1. In the mb3-ids worktree, rerun the five suites: `tools/rs/bin/run_suites --cache --only build/tests/cosmetic_meshes.luau
   --only build/tests/ground_hall.luau --only build/tests/on_frame.luau --only build/tests/sky_car.luau --only
   npc/tests/servespot.luau` (background job with a log, `mwait`). The four header suites failed only on the missing
   header names, which d27c58fd2 adds.
2. Gate: `tools/rs/bin/code_quality --check-new`, then record the 3 NEW files with its downward `--rebaseline` (every
   count 0). Then merge main into mb3-ids (this file: take main's version) and run `which_suites main`'s list.
3. Rojo check of the range (adds only, no folder vanishes), then ask the director to move TestPlace6 (placeId
   108603495422362, port 34878) to the sha; run a size compare (`tools/rs/bin/msizes`, kit route).
4. TestPlace6 build (the director releases the write; a moonlight-writer or playtest runs it in Edit):
   `local c = game.ServerStorage.DalbitBuild:Clone(); local cat = require(game.ReplicatedStorage.DalbitProfile.CatalogueMeshes:Clone());
   local r = require(c.Build.CosmeticMeshes).build(game.ReplicatedStorage, cat); c:Destroy(); return r.items, r.meshes, r.appearances, #r.built, #r.failed, r.failed`.
   Expected (offline count): 44 items, 75 meshes, 57 SurfaceAppearances, 0 failed; a second run builds nothing.
   Open questions it answers: are the `*MapContent` properties writable from execute_luau in Edit; does
   CreateMeshPartAsync work in Edit; do the templates save and replicate.
5. Play on TestPlace6 (a new Sonnet playtest), the cut checklist: (1) gold_moon_chopsticks, gold_moon_cup,
   gold_leaf_plate, vip_crescent_pin, neck_scarf_teal show as meshes with no mesh warning; (2) size and placement look
   right; (3) teal and ivory scarves show their own colours; (4) desktop and phone captures at the table;
   (5) face_shield_shades_2100 shows parts with one warning. Equip route: player attribute `SkyStaff` true, then
   `DalbitProfile.Request` ("Equip", slot, id) at least 0.25 s apart.
6. Then the director puts the MOONLIGHT turn (Kit-free; studio/build merges at that turn) to the user.

**Open items:**
- Still on parts (no ids): chopsticks_najeon, hand_mugunghwa_bouquet, head_gat_2100, pocket_norigae_charm (the new
  batch), face_shield_shades_2100 (ShieldVisor uploaded but its Mesh id not in the CSV; listed for the user),
  hand_unbroken_lightstick (UnbrokenSteelRoughness), chopsticks_red_lacquer (BrassLine) and moon_halo (HaloGlow), both
  Model rows only. The four shop tongs are retired, and jade_tongs is nulled (brief 74 item 36, m9 makes its chopsticks).
- ProfileMeshes doesn't compare a template's fingerprint with CatalogueMeshes (the fingerprint lives in ServerStorage):
  after a regenerate, rerun the constructor or an item can show stale meshes. CosmeticMeshPlan's canonical text
  duplicates SkyCar's private `canonical` (a shared helper means a SkyCar change).
- Re-exporting: `python3 tools/meshes/gen_catalogue_meshes.py $(cat /Users/kyle/Documents/MOONLIGHT/mb3-out/outs.txt)`
  reads the 57 manifests in `/Users/kyle/Documents/MOONLIGHT/mb3-out/out2/`. If lost, re-export from the export worktree
  (detached at ae53ebc85) with specs from `dump_specs.py --ref 7948869ce` and a copy of `export_all.sh` whose `U` points at
  scratch; accept only if the all-null run reproduces main's CatalogueMeshes byte for byte.
- mb2 refits the GAT 2100 parts fallback to the mesh shape; the 3 other NEW items' parts are on main (37d0a501c).
