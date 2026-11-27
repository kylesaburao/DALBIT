# mb3: cosmetics as meshes (brief 61 item 50)

**Area:** every cosmetic (about 60 MOON shop items, the VIP set, the 9 part-built premium items, the 4 NEW IN SHOP
items) remodelled as a textured mesh in Blender, sized and placed as its parts version. Reports to its director (dir5
in session 2026-11-17), never to the user. Every helper runs on Sonnet. No Studio writes, no test place.

**Files owned:**
- `tools/meshes/`: the Blender scripts (spec dump, shared library, item modules, build driver, `ids.json`).
- `studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau` (generated, once the first ids exist): per
  item its meshes `{ name, mesh, maps, size, centre, glow }`, box size and centre in the item's frame and unit.
- Upload folders `$MOONLIGHT_ROOT/uploads/cosmetics-<batch>/` (outside git), each with a list file.

**Seam with mb1** (agreed 2026-11-10; the user chose separate uploads with ids sent back, brief 61 item 51): mb1 owns
ProfileParts and the displays and writes the runtime switch against CatalogueMeshes (`complete(id)`, else the parts;
AssetService CreateMeshPartAsync and CreateSurfaceAppearanceAsync). Each Mesh is `{ name, mesh?, maps, want, size,
centre, glow?, liquid?, finish? }`. Glowing or animated pieces are their own untextured glow mesh; a cup's drink is a
liquid mesh shaped to its bowl, authored in the Liquid piece's frame (height along X) so FoodDrinks.setFill works
unchanged; the NECK stand stays parts.
ProfileParts places each mesh at `CFrame.new(centre) * turn` (a liquid at its piece's cframe times the turn): Roblox's
import turns a mesh file 180 degrees about y, and `ProfileMeshRules`' `turn` is `FoodMeshes.Turn` (brief 86 item 4). A
flair Liquid's RelCF is its pose without the turn.

**Pipeline** (`tools/meshes/README.md`): `dump_specs.py` (parts specs from Catalogue; the VIP and premium specs are
on main now, so `--local` on a worktree at main), `build.py --render` (turnaround in `docs/61-captures/`), `--export --upload <folder>
--uploaded <earlier folders>` (FBX per mesh, colour maps, shared roughness/metalness swatches uploaded once, the fill-in
list), `gen_catalogue_meshes.py --out <each batch's out dir>` (writes CatalogueMeshes from the manifests and ids.json).
Shared helpers in `items/_*.py`; a mesh shared by several items (silk scarf, tong arms and hinge) names each item's maps
by `map_prefix`; `FRAME_FROM` borrows a sibling's frame for an item with no parts spec yet (the 4 NEW items).

**Batches:** all 57 cosmetics (4 VIP, 9 premium, 40 MOON shop, 4 NEW IN SHOP) modelled, then refined by an Opus pass
(brief 61 item 56) and approved by the user in one review. Exported by `tools/meshes/export_all.sh <out root> <specs.json>` into
`$MOONLIGHT_ROOT/uploads/`: cosmetics-vip, -premium, -shop-chopsticks, -shop-cup, -shop-tongs,
-shop-plate, -shop-pin, -shop-neck, -shop-head, -shop-face, -shop-pocket, -shop-hand, -new, in that order, each listing
the files an earlier folder already uploads. Chopsticks bake at 1024 px (`TEX_SIZE` in their modules); the rest at 512.
Fixed answers: the HEXA mask is solid; the norigae hangs at the breast pocket; the gat is a see-through weave with chin
strings (real geometry, no alpha).

**Library rules learned:** a mesh shared by several items (silk scarf, tong arms and hinge) needs fixed UVs built from
the surface, not smart UV (the export asserts a shared mesh hashes the same in every item); a boolean leaves an empty
material slot (the bake asserts; drop it in the item); render and export run as separate Blender runs; black cloth
renders with `deep_black` (no specular) and one rim light.

**Worktrees:** `$MOONLIGHT_ROOT/k-bbq-roblox-mb3` on `mb3-ids` (work, beside the repo);
`$MOONLIGHT_ROOT/k-bbq-roblox-mb3-export` detached at ae53ebc85 (the close-out tools, for re-exports).
Exports: `$MOONLIGHT_ROOT/mb3-out/out2/<batch>` (the 57 manifests; `outs.txt` there is the generator's
`--out` list), scratch upload folders in `mb3-out/uploads2` (never uploaded).

**Live:** mb3-ids landed on main as ca08885dd: ids for 44 of 57 items, CatalogueMeshes regenerated, the Edit-time
templates (`Build/CosmeticMeshes`, `CosmeticMeshPlan`, `ProfileMeshNames`, folder `ReplicatedStorage.DalbitCosmeticMeshes`)
and ProfileMeshes cloning from them. The templates reach MOONLIGHT only with a Build turn there (the director batches it).
TestPlace3 holds a built folder (44 items, 75 meshes, 57 SurfaceAppearances; a rerun builds nothing), not saved.

**In flight** (2026-11-19): branch `mb3-first-equip` at 2cea6802d in `$MOONLIGHT_ROOT/k-bbq-roblox-mb3`:
the first `get(id)` clones the template inline, so a first equip shows the mesh; the dead `onReady` and its two
subscriptions (Displays.server, MoonPreview) are removed. Suites (mesh_cache, parts, prompt_text, screen_text) and the
gate pass; TestPlace3 Play at 2cea6802d passed (first equip of gold_moon_chopsticks is a mesh; the 151 lift hall vitrine
shows cup_onggi_shot and face_round_tinted as meshes). Waiting on the director's landing.

**Open items:**
- Brief 86 item 5 (builder meshes): the 8 items on parts got their ids (uploads 2026-11-27); only the 5 retired
  tongs stay incomplete. Their templates reach MOONLIGHT with a CosmeticMeshes rerun.
- Still on parts (no ids): chopsticks_najeon, hand_mugunghwa_bouquet, head_gat_2100, pocket_norigae_charm (the new
  batch), face_shield_shades_2100 (ShieldVisor uploaded but its Mesh id not in the CSV; listed for the user),
  hand_unbroken_lightstick (UnbrokenSteelRoughness), chopsticks_red_lacquer (BrassLine) and moon_halo (HaloGlow), both
  Model rows only. The four shop tongs are retired, and jade_tongs is nulled (brief 74 item 36, m9 makes its chopsticks).
- ProfileMeshes doesn't compare a template's fingerprint with CatalogueMeshes (the fingerprint lives in ServerStorage):
  after a regenerate, rerun the constructor or an item can show stale meshes. CosmeticMeshPlan's canonical text
  duplicates SkyCar's private `canonical` (a shared helper means a SkyCar change).
- Re-exporting: `python3 tools/meshes/gen_catalogue_meshes.py $(cat $MOONLIGHT_ROOT/mb3-out/outs.txt)`
  reads the 57 manifests in `$MOONLIGHT_ROOT/mb3-out/out2/`. If lost, re-export from the export worktree
  (detached at ae53ebc85) with specs from `dump_specs.py --ref 7948869ce` and a copy of `export_all.sh` whose `U` points at
  scratch; accept only if the all-null run reproduces main's CatalogueMeshes byte for byte.
- mb2 refits the GAT 2100 parts fallback to the mesh shape; the 3 other NEW items' parts are on main (37d0a501c).
