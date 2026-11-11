# mb3: cosmetics as meshes (brief 61 item 50)

**Area:** every cosmetic (about 60 MOON shop items, the VIP set, the 9 part-built premium items, the 4 NEW IN SHOP
items) remodelled as a textured mesh in Blender, sized and placed as its parts version. Reports to m1 (the monetization
director), never to the user. Every helper runs on Sonnet. No Studio writes, no test place.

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

**Pipeline** (`tools/meshes/README.md`): `dump_specs.py` (parts specs from Catalogue on mb1-parts until the VIP and
premium specs reach main), `build.py --render` (turnaround in `docs/61-captures/`), `--export --upload <folder>
--uploaded <earlier folders>` (FBX per mesh, colour maps, shared roughness/metalness swatches uploaded once, the fill-in
list), `gen_catalogue_meshes.py --out <each batch's out dir>` (writes CatalogueMeshes from the manifests and ids.json).
Shared helpers in `items/_*.py`; a mesh shared by several items (silk scarf, tong arms and hinge) names each item's maps
by `map_prefix`; `FRAME_FROM` borrows a sibling's frame for an item with no parts spec yet (the 4 NEW items).

**Batches:** the VIP set, the premium line (9), the 4 NEW IN SHOP items and the 40 MOON shop items are all modelled.
Exported (user-approved): cosmetics-vip, cosmetics-premium (with the MOON HALO add-on list), cosmetics-shop-neck,
-chopsticks, -tongs, -pin under `/Users/kyle/Documents/MOONLIGHT/uploads/`. With the user for one review: cups,
plates, pocket, heads, faces, hands and the 4 NEW items (two questions: the HEXA mask's eye slits, the norigae at the
pocket). Then export them and send m1 one upload note listing every folder (the user's request).

**Worktrees:** session scratchpad `mb3/wt` on `mb3-meshes` (work), `mb3/push` on `mb3-push` (merges main and pushes,
so helpers' uncommitted files in `wt` never meet a rebase). Exports go to `mb3/out/<batch>`.

**Live:** tools/meshes and CatalogueMeshes on main (d4e2e4fa1); no ids yet, so every item still shows its parts.

**Open items:** ids come back from the user through m1 into `tools/meshes/ids.json`, then rerun the generator with
every batch's `--out` and merge; mb1's runtime switch; mb2 builds the 4 NEW items' parts to the sizes mb3 sent.
