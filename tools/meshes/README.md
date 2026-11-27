# Moonlight cosmetics as meshes (Blender pipeline)

Each cosmetic is remodelled in Blender as a textured mesh, sized and placed exactly like its parts version built by
`studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau`. Nothing here is Rojo-mapped or in the
code-quality gate. Blender 5.3 (`/Applications/Blender.app/Contents/MacOS/Blender`). No pip installs: numpy and bpy only.

## 1. Dump the specs

    python3 tools/meshes/dump_specs.py --out <dir>/specs.json [--ref mb1-parts | --local] [--catalogue <file>]

Runs the real Kit, ProfileParts and Catalogue sources (`dump_specs.luau`, on Vector3/CFrame stand-ins) and writes one
JSON: `items[id]` for every item with a parts spec, and `finishes` (every finish used, resolved). Per item: `slot`,
`name`, `frame` (`on`, `anchor`, `house`, `lean` for flair, and `unit` = `{part, axis, studs}`), and `pieces` from
`ProfileParts.pieces(spec, 1)` (item units): `name, class, shape, size, cf {pos, rot (3x3 row-major)}, finish,
resolved {material, rgb 0-255, transparency, reflectance}, fx, fxTo, liquid, stand`. Stand pieces have `stand: true`.
The default reads everything at git ref `mb1-parts` (the VIP set, the premium line and the pieces' fx exist only there);
`--local` reads the working tree. Colours always come from this dump.

## 2. Render and export

    blender --background --factory-startup --python tools/meshes/build.py -- \
        --items id1,id2 --specs <dump.json> --out <dir> [--render] [--export] [--tex-size 512] [--upload <dir>]

- `--render`: `<out>/<item>/turnaround.png` (the mesh from front, three-quarter, side, back and top three-quarter on the
  house black, over a PARTS row of the parts reference from front and three-quarter, with the item name, triangle
  count and box) and `fit.txt` (the mesh box against the parts box per axis, item units; reported, never pass/fail).
- `--export`: per textured mesh, only the maps it asks for baked (Cycles CPU, one atlas per mesh, `--tex-size` px),
  one FBX per mesh object, `manifest.json`, and under `<out>` the batch files `upload_list.tsv` / `upload_list.md` (one
  row per FBX and PNG: upload name, type, file, item, blank id) and `tools/meshes/ids.json` (`--ids` to change it):
  upload name -> id, null until filled; filled ids are kept on later runs (a swatch already filled keeps its id).
  The list is one per `--out` dir, covering every item exported there, deduplicated by upload name.
- `--upload <dir>`: fills a folder with only what the user uploads: every FBX and PNG listed for `--out` (flat) plus
  `upload_list.md` / `.tsv` (file column = bare file name). No manifests, no renders.
- `--items-dir <dir>`: an extra folder of item modules searched first (a throwaway test item outside `items/`).
- Run anything over a minute in the background with a log.

Output per item (`<out>/<item>/`): `<Mesh>.fbx`, `<Mesh>Color.png` (and `Normal`, `Roughness`, `Metalness` if asked),
`manifest.json`, `turnaround.png`, `fit.txt`. Per mesh the manifest holds `name, kind, file, maps` (per map kind: `upload` name, `file` relative to the item folder, `shared`), triangles, box_size,
box_centre` (item units, in the item's frame: Roblox puts an uploaded MeshPart's origin at its box centre) and, for a
glow mesh, `glow_finish`. The export re-imports each FBX and records the box error (`reimport_ok`).

## 3. Generate the mesh module

    python3 tools/meshes/gen_catalogue_meshes.py --out <export dir> [--out <another batch dir> ...]

Reads every `manifest.json` under each `--out` and `tools/meshes/ids.json` and writes
`studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau` (generated, never hand-edited; deterministic, so a
rerun with no change is a no-op diff). Rerun it with every batch's `--out` after filling ids.

It feeds an Edit-time build, not a run-time one (a script can't create a mesh or set a SurfaceAppearance's maps from an
asset id at run time): `studio/build/Build/CosmeticMeshes.luau` (ServerStorage.DalbitBuild.Build.CosmeticMeshes, run
from `execute_luau` at a MOONLIGHT turn) builds the templates into ReplicatedStorage.DalbitCosmeticMeshes, rebuilding
only the items whose entry's fingerprint changed, and ProfileMeshes clones them. New ids reach the game only when that
constructor runs again.

## Frame and units

The item frame is Roblox's: x right, y up, z back (the wearer faces -Z). Roblox (x, y, z) is Blender (x, -z, y); with
Blender's default FBX axes (forward -Z, up Y) that is FBX (x, y, z) again, so file coordinates equal the item frame. Roblox's import
turns an uploaded mesh's file geometry 180 degrees about its own y around the box's centre (measured on the table meshes,
brief 86 item 2.1, and on the cosmetics, item 4), so every placement carries that turn in the mesh's own frame and the two
cancel: `tablemeshes gen` ends every table mesh's rot with it (`IMPORT_TURN`, exported as `FoodMeshes.Turn`), and the
cosmetics' runtime places each mesh at `CFrame.new(centre) * turn`, a liquid mesh at its Liquid piece's cframe * turn
(`ProfileMeshRules`' `turn`, read from `FoodMeshes.Turn`; `CatalogueMeshes` carries no rotation).
Model in studs (1 Blender unit = 1 stud) at the unit's reference length so detail thicknesses are real. `ctx.unit` is
the studs per item unit: PIN, NECK and POCKET 2 (UpperTorso X), HEAD and FACE 1.2 (Head Y), HAND 1.2 (LeftUpperLeg Y),
CHOPSTICKS 0.95 and TONGS 1 (house piece X), CUP 0.15 (house cup height), PLATE 1.144 (house plate width). A dumped
length is item units; multiply by `ctx.unit` (`ctx.studs`). A flair item's `lean` is not applied: the game applies it.
FBX files are written with no unit scaling (file number = studs); confirm the size on the first Studio import against
the manifest's box.

## Item module contract

`tools/meshes/items/<item_id>.py` defines `build(ctx) -> list[bpy object]` (and optionally `ITEM_ID` when the module
name differs from the spec id). `ctx` (`lib/ctx.py`) gives `pieces`, `worn_pieces()`, `unit`, `studs()`,
`piece_matrix(piece)`, `material(finish_name)`. Tag every returned object with `ctx.tag(obj, kind, ...)`:

- `textured`: exported with maps. `maps=` picks them (default colour only; add normal, roughness, metalness only when the
  look needs them: each is a separate upload). `ctx.high(obj, high_obj)` bakes the normal map from a high-detail object.
  `uniform={MAP_METALNESS: 1.0, MAP_ROUGHNESS: 0.3}` (not also in `maps`) gives a roughness or metalness that is one
  value over the whole mesh: not baked; the export points the mesh at a shared 4x4 swatch PNG named by kind and whole
  percent (`SwatchMetalness100`, `SwatchRoughness030`, under `<out>/swatches/`), uploaded once for every mesh with
  that value and listed once with item `shared`. Roblox resamples a map over the whole UV, so a tiny uniform image is exact.
  UVs the item makes are kept; else smart UV.
- `glow`: exported with no maps; the game sets its colour or glow at run time (pieces with an fx or a lit finish such as
  LitTip, SignalGlow, VisorEdge, Neon). `glow_finish=` names the finish.
- `parts`: not exported, still drawn in renders (a cup's Liquid, a NECK stand). Renders also draw the reference's
  liquid and stand pieces next to every mesh.

Library (`lib/`): `frames` (axes, boxes), `reference` (the parts version as objects), `materials` (finish to Principled;
`noise_bump`, `brushed_metal`, `fabric_weave`, `edge_wear`), `geometry` (`bevelled_box`, `cylinder`, `sphere`, `lathe`,
`torus`, `sweep`, `crescent`, `smooth`, `apply_modifiers`, `join`, `tri_count`), `render`, `bake`, `export`, `fit`.
`items/_sample.py` is a throwaway proof, not an item.

## Asset names

Object names are the upload names: plain CamelCase letters and digits, the object not its content ("SmallCup", never a
drink, intoxication, violence or slang word; `lib/export.py` refuses a list of such words). A map's name is the mesh's
plus Color, Normal, Roughness or Metalness (`GoldMoonCupColor`).

## Table items (brief 72)

The table's food, drinks and tableware (everything on the table but the grill top) with their consumption stages, on
the same library. Contract (manifest schema, the generated runtime table, what each role does at run time):
`docs/detail-notes/72/mesh-contract.md`.

    tablemeshes dump --out <dump.json>          (Rust, tools/rs/tablemeshes: every item, every stage's parts pieces)
    blender --background --factory-startup --python tools/meshes/build_table.py -- \
        --items mod1,mod2 --specs <dump.json> --out <dir> [--render] [--export] [--baked] [--tex-size 1024] \
        [--upload <dir>] [--uploaded <earlier upload dir> ...] [--ids <file>] [--items-dir <dir>]

`tablemeshes` (`dump`; `blender --slots N -- <args>` for heavy runs: bakes, many items; `gen`, which writes the runtime
table `DalbitFood/FoodMeshes.luau` from the manifests and `table_ids.json`, typed by `FoodMeshRules`) is
`tools/rs/tablemeshes`. Frame: studs (unit 1) in the model's WorldPivot frame (foot centre, Roblox axes); Blender axes
as above. `gen` turns the table items' manifests into `Items` (an item whose manifest's `variant.lengths` lists a
length family, a held grill piece's short, mid and long, also gets `lengths = { { id, share } ... }` by share, which
`FoodMeshRules.nearestLength` reads to dress a piece as the family's item nearest its share of the cut), and a cosmetic finish's manifest (a `unit_part`, no
`schema` or `select`, as the cosmetics pipeline writes it) into an entry of `Finishes` with `finishComplete(key)`; a
finish's boxes and places are in item units (its `studs` per unit), not the studs of the table items.

Each dump item carries `select`, a list of `{recipe, attrs, absent}` naming the entries it is (the recipe an entry
carries, its attributes that must equal `attrs` and the names in `absent` that must be unset), and the export copies it
into `manifest.json` unchanged. A morsel is one item per source food (`morsel_<food>`: a banchan food, a plated dish
or stew's spoonful, the garlic dish). An Edit-time prop that looks as a live item (the plate, a banchan dish) is a
selector of that item, not an item.

- `--render`: per stage `turnaround_<stage>.png` (five views over the parts reference at that stage), `stages.png` (every
  stage at three-quarter view over its parts reference), `tint.png` for meat (a first row with both sides at each stage, then each side at raw, browning, done and burnt
  from the dump's `tones`, the other side raw), `fit.txt` (per stage, the meshes' box against the parts box; for a
  liquid, its height against the spec FullH). A liquid and its riders are drawn at each stage's fill as setFill moves
  them.
- `--export`: the item atlas (one texture set per item, every stage's textured meshes UV-packed in it, 1024 px), an own
  set per `own_maps` mesh, one FBX per unique mesh in its own frame (origin at its box centre), `manifest.json`, the
  batch list and upload folder as for the cosmetics, and the ids in `tools/meshes/table_ids.json`.
- `--baked`: `baked_stages.png` and `baked_tint.png` drawn from the exported FBX files and maps, each instance placed by
  its manifest `cf`: what the judge checks the real textures and placements on.

Module contract: `tools/meshes/table/<module>.py` defines `NAME` (the plain CamelCase upload prefix: recipe ids such
as SojuGlass carry refused words), optionally `ITEM_ID` (the dump item, default the module name), `ATLAS_UV`
(`"pack"` default: the pipeline packs every atlas mesh's UVs; `"item"`: the module's UVs are the final atlas layout),
`TEX_SIZE`, `DETAILS`, and `build(ctx) -> [objects]`, called once for all stages. `ctx` (`lib/table_ctx.py`):
`stages`, `pieces(stage)`, `piece(name, stage, path)`, `find(name, stage)`, `models()`, `tones()`, `meat_class()`,
`liquid_piece()`, `liquid_frame()` (the Liquid's full cf and FullH), `material(finish)`, `mesh_name(*tokens)`
(`NAME` + CamelCase tokens: stage meshes are `<Name><Part><Stage>`). Tag every object:

- `ctx.tag(obj, role, stages=..., maps=, uniform=, side=, model=, part=, alpha=, finish=, own_maps=, vessel=)`: `stages`
  default every stage, so a mesh unchanged across stages is built once and exported once (the export asserts no two
  meshes of one item share a shape, role and side). Roles: `solid`; `tone`, `fat`, `sear` (meat, per `side` 1|2: tone
  and fat partition the side and take the live tint, the map neutral; sear is an alpha overlay faded in); `liquid` (in
  place at full fill; exported in the Liquid's frame, height along +X); `rider` (`part="Foam"`); `glow` (`finish`);
  `parts` (renders only). `model` names the nested Model (Chopsticks, Scissors, Piece<i>). `alpha=True`
  bakes the colour map's alpha from the material's Alpha input. `own_maps=True` gives a vessel shared by several items
  its own texture set (named after the mesh). `vessel=True` (a solid mesh) flags the vessel of a plate or cup flair slot,
  the mesh a worn flair replaces (the manifest carries `vessel: true`; its food or liquid stays). Its module lays its final UVs in 0..1 (the kit's surface UVs), never packed
  by the item, so it hashes equal in every item.
- `ctx.copy(obj, roblox_matrix(offset, yaw_deg, about), stages=, model=)`: the same upload shown again (a meat
  plate's Piece1..Piece4).
- `ctx.keep_part(name, path=, show=)`: a real Part the runtime keeps (the tablet's Screen shown; the Tablet slab and the
  tray's Board kept invisible; a stew's Bubbles).

A liquid keeps its full-fill shape as setFill shortens it (Size.X only), so in a flared vessel its top stays at the
full-fill radius as the level falls: model the liquid no wider than the vessel's inside at its lowest shown level, or
accept the overlap the stage strip shows, or tag a liquid (and its riders) with a stage subset so each stage has its own
mesh: the manifest gives each its own box (`size`, `full_h` = its X) and place per stage, and `tablemeshes gen` writes
them per stage. Finish names in the dump are Kit paths (`Palette.Ceramic`,
`Food.Models.Finish.Glow`) or null for tinted and jittered parts (`ctx.material` then uses the piece's resolved look).

Shared kit `table/_kit.py`: `lathe` (turned forms with surface UVs), `bowl`, `plate`, `pot`, `glass`, `bottle` (each
returns its inside profile), `fill` (contents up to a level), `mound`, `scatter`, `piece`, `rng`. Families reuse it
rather than growing a copy. `table/_sample_bowl.py`, `_sample_glass.py` and `_sample_meat.py` are throwaway proofs over
the hand fixture `table/_fixture.json` (dump shape), not items.
