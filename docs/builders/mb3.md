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

**Live:** tools/meshes and CatalogueMeshes on main; mb1's runtime switch (ProfileMeshes, ProfileMeshRules,
ProfileMeshCache) on main. Ids filled on `mb3-ids` (2026-11-17 upload), not landed: 44 of 57 items complete.

**Open items** (2026-11-17):
- Regenerating: `python3 tools/meshes/gen_catalogue_meshes.py $(cat /Users/kyle/Documents/MOONLIGHT/mb3-out/outs.txt)`.
  If the manifests are lost again, re-export from the export worktree: specs from `python3 tools/meshes/dump_specs.py
  --ref 7948869ce --out <specs.json>` (the ProfileParts with fx and without ProfileMeshRules, which dump_specs can't
  load; `--local` on main fails), then a copy of `export_all.sh` with `U` pointed at a scratch folder (as written it
  rebakes over the user's upload folders). Accept only if the generator with main's all-null ids.json reproduces
  main's CatalogueMeshes byte for byte.
- Still on parts (no ids): chopsticks_najeon, hand_mugunghwa_bouquet, head_gat_2100, pocket_norigae_charm (the new
  batch), face_shield_shades_2100 (ShieldVisor: uploaded, but its Mesh id was not in the CSV; listed for the user), hand_unbroken_lightstick (UnbrokenSteelRoughness),
  chopsticks_red_lacquer (BrassLine) and moon_halo (HaloGlow): those two came back as Model rows only. The four shop
  tongs are retired (brief 74 item 36, chopsticks family m9); jade_tongs has its ids nulled in ids.json (dir5, 2026-11-17: it becomes jade_chopsticks, which m9 makes).
- mb2 refits the GAT 2100 parts fallback to the mesh shape (crown radius 0.51 down to 0.475 over y -0.2..0.36, 0.96
  brim, chin strings to y -1.018); the other 3 NEW items' parts are on main (37d0a501c).
- The first Play run with ids checks the meshes in Studio: AssetService key names, Size scaling and axes, and
  whether a shared mesh id loads once.
