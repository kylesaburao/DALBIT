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

**Pipeline** (`tools/meshes/README.md`): `dump_specs.py` (parts specs from Catalogue; the VIP and premium specs are
on main now, so `--local` on a worktree at main), `build.py --render` (turnaround in `docs/61-captures/`), `--export --upload <folder>
--uploaded <earlier folders>` (FBX per mesh, colour maps, shared roughness/metalness swatches uploaded once, the fill-in
list), `gen_catalogue_meshes.py --out <each batch's out dir>` (writes CatalogueMeshes from the manifests and ids.json).
Shared helpers in `items/_*.py`; a mesh shared by several items (silk scarf, tong arms and hinge) names each item's maps
by `map_prefix`; `FRAME_FROM` borrows a sibling's frame for an item with no parts spec yet (the 4 NEW items).

**Batches:** all 57 cosmetics (4 VIP, 9 premium, 40 MOON shop, 4 NEW IN SHOP) modelled, then refined by an Opus pass
(brief 61 item 56) and approved by the user in one review. Exported by `scratchpad/mb3/export_all.sh` into
`/Users/kyle/Documents/MOONLIGHT/uploads/`: cosmetics-vip, -premium, -shop-chopsticks, -shop-cup, -shop-tongs,
-shop-plate, -shop-pin, -shop-neck, -shop-head, -shop-face, -shop-pocket, -shop-hand, -new, in that order, each listing
the files an earlier folder already uploads. Chopsticks bake at 1024 px (`TEX_SIZE` in their modules); the rest at 512.
Fixed answers: the HEXA mask is solid; the norigae hangs at the breast pocket; the gat is a see-through weave with chin
strings (real geometry, no alpha).

**Library rules learned:** a mesh shared by several items (silk scarf, tong arms and hinge) needs fixed UVs built from
the surface, not smart UV (the export asserts a shared mesh hashes the same in every item); a boolean leaves an empty
material slot (the bake asserts; drop it in the item); render and export run as separate Blender runs; black cloth
renders with `deep_black` (no specular) and one rim light.

**Worktrees:** session scratchpad `mb3/wt` on `mb3-meshes` (work), `mb3/push` on `mb3-push` (merges main and pushes,
so helpers' uncommitted files in `wt` never meet a rebase). Exports go to `mb3/out/<batch>`.

**Live:** tools/meshes and CatalogueMeshes on main; mb1's runtime switch (ProfileMeshes, ProfileMeshRules, ProfileMeshCache) on main at 53e5e5f0. No ids yet, so every item still shows its parts.

**Open items:**
- ids come back from the user through m1 into `tools/meshes/ids.json`; then run `gen_catalogue_meshes.py` with every
  `--out` under `scratchpad/mb3/out/final/` and merge.
- mb2 builds the 4 NEW items' parts to the sizes mb3 sent; the bouquet's box grew in the refinement (0.645 x 0.695 x
  0.485 units) and mb2 has the new size.
- the item 37 Play run (mb1's list) checks the meshes in Studio: AssetService key names, Size scaling and axes.
