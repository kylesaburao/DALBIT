# Brief 72: the table meshes' contract (manifest, runtime table, roles)

Owner: the meshes area (`docs/builders/meshes.md`). The Blender side is `tools/meshes/build_table.py` (README "Table
items"); the generator of the runtime table is `tablemeshes gen` (Rust, `tools/rs/tablemeshes`); the runtime switch is
the food area's. Lengths are studs in the item's frame: the model's WorldPivot (the foot centre), Roblox axes (x right,
y up, z back). A `cf` is `{pos: [x, y, z], rot: 3x3 row-major}` in that frame.

## 1. Input: the spec dump (`tablemeshes dump`)

`{items: {<item_id>: {recipe, variant, constructor, held, levelShown, class?, models, other, stages: [{name, driver,
value, hidden, box, pieces}]}}, finishes, tones, values, meta}`. `variant` and `driver` are objects (for example
`driver = {DishLeft, Level, PortionsLeft, Step}`); the manifest passes both through verbatim. A stage name is lowercase letters and digits (p6..p0, s8..s0, fill<k>,
shots<k>, b<k>, n<k>, raw, full), `value` the count left or the fill fraction. A piece is `{name, path (nested model
names, [] the root), class, shape, size, cf, finish (null for a jittered or tinted part), resolved {material, rgb,
transparency, reflectance}, attrs {Keep, T0, FoodSide, FoodRole, RelCF, FullH, ...}}`; pieces hidden at a stage are
omitted. `models[<path joined by />]` is each nested Model's WorldPivot. `tones` is the published FoodTone ramp.

## 2. Output: `<out>/<item_id>/manifest.json` (schema 1)

```
{ schema: 1, item, recipe, variant, constructor,
  name,                      the item's upload prefix (plain CamelCase, never a drink or alcohol word)
  texture_px,                atlas side
  atlas: { <kind>: {upload, file} },          the item's one texture set, shared by every stage
  meshes: [ {                                  each upload once
      name,                  upload name = the FBX's name
      role,                  section 4
      file,                  <name>.fbx: vertices in the mesh's own frame, origin at its box centre
      maps: { <kind>: {upload, file, shared, value?} },   colour, normal, roughness, metalness; a shared swatch
                             (SwatchRoughness045) carries its value
      alpha?: true,          the colour map's alpha cuts the mesh (SurfaceAppearance.AlphaMode Transparency)
      size: [x, y, z],       box in the mesh's own frame (the MeshPart's Size)
      rot,                   the mesh frame's rotation (identity, or the Liquid's for liquid and rider)
      side?: 1|2,            tone, fat, sear: FoodSide
      finish?, look?,        liquid and glow: the colour; a textured mesh: the Transparency it takes. finish is the
                             Kit finish name or null (a liquid's finish has no Kit name); look is always the resolved
                             {material, rgb 0-255, transparency, reflectance}, so the runtime needs no look-up
      part?,                 the runtime part name it is found by: Liquid, Foam
      full_h?,               liquid: its height along its frame's X (= size[0])
      triangles, geometry_hash, reimport_error_studs, reimport_ok } ],
  stages: [ { name, driver, value,             as the dump's
      show: [ {mesh, cf, model?} ] } ],        every mesh shown at the stage and where (cf of its box centre and
                             frame); model = the nested Model it is parented to (Chopsticks, Spoon, Tongs, Scissors,
                             Piece<i>), absent for the item's root. One upload may be shown several times (Piece1..4).
  models: { <path>: cf },                      the dump's nested Model pivots
  keep: [ {name, path, show} ] }               real Parts of the parts version the runtime keeps (below)
```

The batch files are the cosmetics' (`upload_list.tsv`/`.md`, the `--upload` folder) and the ids go to
`tools/meshes/table_ids.json` (upload name -> id, null until filled). A mesh name used by two items (a shared
vessel, the thick cut in Pork and Beef) must be the same geometry and UVs (the export asserts it).

## 3. The generated runtime table (proposal: `DalbitFood/FoodMeshes.luau`, written by `tablemeshes gen`)

```
export type Mesh = { name: string, mesh: string?, maps: Maps, want: {string}, size: Vec, cf: CFrame-ish {pos, rot},
                     role: string, side: number?, finish: string?, part: string?, model: string?, alpha: boolean? }
FoodMeshes.Items[item_id] = { recipe, variant, stages = { [stage name] = { value, driver, meshes = { Mesh } } },
                              order = { stage names in dump order }, models = { [path] = cf }, keep = { ... } }
FoodMeshes.complete(item_id) -> Item?   only when every mesh id and every wanted map id of every stage is set
FoodMeshes.stageFor(item_id, attrs) -> string   the stage the entry's attributes select (or a pure FoodMeshRules)
```

One entry per stage instance: the same upload appears in several stages and placements, each with its own `cf` and
`model`. `want` lists the map kinds the mesh has; `maps` the ones with ids. Until `complete` returns, the item keeps
its parts version (brief 72 item 5).

## 4. Roles at run time

| role | maps | what the runtime does |
|---|---|---|
| `solid` | yes | a MeshPart with its SurfaceAppearance; only a stage swap changes it. A `look` gives it that Transparency (a glass body). |
| `tone` | yes | one side's lean (`side`): `SurfaceAppearance.Color = FoodTone.part("tone", side's stage, fraction).Color`; the map is neutral (near white with grain) so the tint gives raw to charred. |
| `fat` | yes | one side's fat, an exact partition of the side with `tone`: Color from FoodTone.part("fat"). |
| `sear` | yes, alpha | one side's sear and grill marks just off the surface: Color from FoodTone.part("sear"), MeshPart.Transparency = its Transparency (invisible until browning). |
| `liquid` | no | a MeshPart named `part` (Liquid), a direct child of the model, Color, Material and Transparency from `look`; attributes `RelCF` = its `cf` relative to the pivot and `FullH` = `full_h`, so `FoodDrinks.setFill` scales Size.X and moves it unchanged. The manifest's box is the truth: RelCF and FullH come from the mesh, not the parts Liquid. |
| `rider` | yes | a direct child named `part` (Foam) with `RelCF` = its `cf`: setFill drops it with the level and hides it at 0. |
| `glow` | no | colour and material from `look` at run time (lit bits). |

Kept parts (`keep`): the parts version's Part at `path`/`name` stays a real Part beside the meshes: `show` true keeps
it visible (the tablet's lit Screen, which the screen client draws on; a stew's Bubble), false keeps it invisible
(Transparency 1) for what finds it by name (the Tablet slab the MENU prompt hangs on, the tray's Board the welds use).

Nested models (`model`): the runtime makes a Model of that name under the item, WorldPivot from `models`, so
`FoodRecipes.trimTo` (Piece<i>) and the cosmetics' flair swap (Chopsticks, Tongs) find it as today.

Stages: drinks keep their liquid in every stage and move it by `setFill` as today; a stage swap changes only the vessel's
details (foam lacing, a last film, condensation). Meat stages are `raw` (the tint does the cooking); meat plates by
`n<k>` (each Piece<i> its own model); dishes by `p<k>`/`s<k>`; held bites by `b<k>`.

## 5. Open questions for the Studio check

- SurfaceAppearance.Color tinting with AlphaMode Transparency on the sear overlay, and MeshPart.Transparency fading a
  SurfaceAppearance mesh (assumed; Color itself was verified in Studio).
- A see-through glass body: MeshPart Transparency over a SurfaceAppearance (assumed to work as on parts).
- An uploaded mesh's Size equals the manifest `size` on import (studs, no unit scaling), as for the cosmetics.
