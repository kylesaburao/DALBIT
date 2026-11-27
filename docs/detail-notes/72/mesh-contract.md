# Brief 72: the table meshes' contract (manifest, runtime table, roles)

Owner: the meshes area (`docs/builders/meshes.md`). The Blender side is `tools/meshes/build_table.py` (README "Table
items"); the generator of the runtime table is `tablemeshes gen` (Rust, `tools/rs/tablemeshes`); the runtime switch is
the food area's. Lengths are studs in the item's frame: the model's WorldPivot (the foot centre), Roblox axes (x right,
y up, z back). A `cf` is `{pos: [x, y, z], rot: 3x3 row-major}` in that frame.

## 1. Input: the spec dump (`tablemeshes dump`)

`{items: {<item_id>: {recipe, variant, constructor, select, held, levelShown, class?, models, other, stages: [{name, driver,
value, hidden, box, pieces}]}}, finishes, tones, values, meta}`. `select` is the item's list of `{recipe, attrs, absent}`:
the live or Edit-time entries the item is (the recipe an entry carries, its attributes that must equal `attrs`, the names
in `absent` that must be unset). Every item has at least one, and no two items carry the same one (the dump refuses it).
A morsel is one item per source food (`morsel_<food>`); an Edit-time prop that looks as a live item (the plate, a banchan
dish) is a selector of that item (its recipe is the prop id, no attrs), not an item. The empty setting's other props are items with the prop id as their recipe: `prop_chopsticks`, `prop_tumbler`, `prop_utensil_box` (`Props.utensilBox`: the walnut sujeo box with the spoons and chopsticks standing in it; parts `UtensilBox`, `Spoons`, `Chopsticks`), `prop_chopstick_rest` (`Props.chopstickRest`: the per-place ceramic rest; part `ChopstickRest`), the bottles. The seated tools' held models (brief 74 item 38) are `held_chopsticks` and `held_scissors`: the house pair and the scissors `HeldTools` holds, built by its house constructors (`SettingModels.chopsticks`, `.scissors`) in `CFrame.identity`, the frame the switch dresses them in before `HeldTools` scales the pair and moves the pivot for the Tool; each is selected by its `Kit.Food.SeatTools.Mesh` recipe (HeldChopsticks, HeldScissors) with no attributes, one stage `full`. A held grill piece is three fixed-length items per cut, `piece_<cut>_short|_mid|_long` (held items of the family swap sculpted stages, never scale), at `variant.share` = `Kit.Food.Grill.Strip.MinPiece`, the midpoint of that and `BiteMax`, and `BiteMax` (fractions of the strip's length, as `FoodModels.meat`'s `share`); each keeps the bite stages `b<k>`. A selector is unique to one item, so only `_mid` carries the live Piece selector; `_short` and `_long` are selected by their own id (never matched live). Every one of the three lists all three at `variant.lengths` = `[{id, length, share}]` (short, mid, long) and its own at `variant.length`: a runtime picks the nearest `share` to a piece's and takes that item's mesh, up to the longest; a piece longer than the longest `share` (a whole strip off a platter, a strip lifted uncut) shows its cut's slab meat (the `Slab` selector) shortened to its share, which has no bite stages and is scaled at each bite. A drink's vessel (brief 72 item 18) is one item per vessel and per drink it holds whose look differs, present only in a dump of a
checkout that has `Kit.Food.Table.Vessel` (the dump feature-detects it): `highball_glass` (FullMoon), `highball_glass_blue_hour`,
`tall_glass` (Moonwater), `tall_glass_lightstick_soda` (with its GlowStick), `rocks_glass` (UmbraOldFashioned),
`rocks_glass_oxblood_negroni`, `rocks_glass_walnut_smoke`, `coupe` (Eclipse), `coupe_gramophone`, `stem_glass` (Halo),
`brass_bowl`, `tea_cup`, `brass_kettle`, `teapot`; `variant.drink` is the menu item it holds. The vessel's recipe is its
`select` (`Kit.Food.Table.Vessel`'s name) and the default drink's item also takes any other FoodItem, as `beer_glass`
does; another drink is selected by `FoodItem`. Stages are `fill<k>` (a glass, bowl or cup, one per sip left, ending
`fill0`) or `shots<k>` (the kettle and the teapot, one per shot left, ending `shots0`). Each has a root `Liquid` with
`RelCF` and `FullH` (a pourer's lies inside its solid body); the pieces are the block's (`Body`, `Bowl` for a footed
one, `Ice`, `GlowStick`), and `values.Models` holds the blocks `Highball`, `Tall`, `Rocks`, `Coupe`, `Stem`, `Bowl`, `Cup`,
`Kettle`, `Teapot` and the liquid and ice finishes in `Models.Finish`. `variant` and `driver` are objects (for example
`driver = {DishLeft, Level, PortionsLeft, Step}`); the manifest passes both through verbatim. A stage name is lowercase letters and digits (p6..p0, s8..s0, fill<k>,
shots<k>, b<k>, n<k>, raw, full), `value` the count left or the fill fraction. A piece is `{name, path (nested model
names, [] the root), class, shape, size, cf, finish (null for a jittered or tinted part), resolved {material, rgb,
transparency, reflectance}, attrs {Keep, T0, FoodSide, FoodRole, RelCF, FullH, ...}}`; pieces hidden at a stage are
omitted. `models[<path joined by />]` is each nested Model's WorldPivot. `tones` is the published FoodTone ramp.

## 2. Output: `<out>/<item_id>/manifest.json` (schema 1)

```
{ schema: 1, item, recipe, variant, constructor,
  select: [ {recipe, attrs, absent} ],         the dump's, copied unchanged
  name,                      the item's upload prefix (plain CamelCase, never a drink or alcohol word)
  texture_px,                atlas side
  atlas: { <kind>: {upload, file} },          the item's one texture set, shared by every stage
  meshes: [ {                                  each upload once
      name,                  upload name = the FBX's name
      role,                  section 4
      file,                  <name>.fbx: vertices in the mesh's own frame, origin at its box centre
      maps: { <kind>: {upload, file, shared, value?} },   colour, normal, roughness, metalness; a shared swatch
                             (SwatchRoughness045) carries its value
      vessel?: true,         solid only (ctx.tag vessel=True): the vessel of a plate or cup flair slot, the mesh a worn
                             flair replaces; its food or liquid stays
      alpha?: true,          the colour map's alpha cuts the mesh (SurfaceAppearance.AlphaMode Transparency)
      size: [x, y, z],       box in the mesh's own frame (the MeshPart's Size)
      rot,                   the mesh frame's rotation (identity, or the Liquid's for liquid and rider)
      side?: 1|2,            tone, fat, sear: FoodSide
      finish?, look?,        liquid and glow: the colour; a textured mesh: the Transparency it takes. finish is the
                             Kit finish name or null (a liquid's finish has no Kit name); look is always the resolved
                             {material, rgb 0-255, transparency, reflectance}, so the runtime needs no look-up
      part?,                 the runtime part name it is found by: Liquid, Foam
      full_h?,               liquid: its height along its frame's X (= size[0]); a liquid or rider tagged with a
                             stage subset is that stage's own mesh with its own size, full_h and cf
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

## 3. The generated runtime table (`DalbitFood/FoodMeshes.luau`, written by `tablemeshes gen`)

Typed by `FoodMeshRules` (Item, Stage, Mesh, Frame, Keep, Selector).

```
FoodMeshes.Items[item_id] = { select = { {recipe, attrs, absent} }, order = { stage names in dump order },
                              stages = { [stage name] = { value, meshes = { Mesh } } },
                              models = { [path] = Frame }, keep = { {name, path, show} } }
Mesh = { name, mesh?, maps, want, size, cf = {pos, rot}, role, side?, finish?, look?, vessel?, part?, model?, alpha? }
FoodMeshes.complete(item_id) -> Item?   only when every mesh id and every wanted map id of every stage is set
FoodMeshRules.itemFor(index, recipe, attrs) -> (id?, reason?)   the item an entry is: its most specific matching selector
FoodMeshRules.stageFor(item, attrs, ctx) -> (stage?, changeAt?)   the stage the entry's attributes select
```

One entry per stage instance: the same upload appears in several stages and placements, each with its own `cf` and
`model`. `want` lists the map kinds the mesh has; `maps` the ones with ids. `look` is written only where the finish has no
Kit name, `vessel` only when true. A liquid or rider with its own stage subset is written per stage with that stage's
box and `cf`. Until `complete` returns, the item keeps its parts version (brief 72 item 5).

## 4. Roles at run time

| role | maps | what the runtime does |
|---|---|---|
| `solid` | yes | a MeshPart with its SurfaceAppearance; only a stage swap changes it. A `look` gives it that Transparency (a glass body). |
| `tone` | yes | one side's lean (`side`): `SurfaceAppearance.Color = FoodTone.part("tone", side's stage, fraction).Color`; the map is neutral (near white with grain) so the tint gives raw to charred. |
| `fat` | yes | one side's fat, an exact partition of the side with `tone`: Color from FoodTone.part("fat"). |
| `sear` | yes, alpha | one side's sear and grill marks just off the surface: Color from FoodTone.part("sear"), MeshPart.Transparency = its Transparency (invisible until browning). |
| `liquid` | no | a MeshPart named `part` (Liquid), a direct child of the model, Color, Material and Transparency from `look`; attributes `RelCF` = its `cf` relative to the pivot with the import turn taken off (`FoodMeshRules.unturn`: its pose in the item frame) and `FullH` = `full_h`, so `FoodDrinks.setFill` scales Size.X, steps it along that pose's X and keeps the part's own turn. The manifest's box is the truth: RelCF and FullH come from the mesh, not the parts Liquid. |
| `rider` | yes | a direct child named `part` (Foam) with `RelCF` = its `cf` without the import turn: setFill drops it with the level and hides it at 0. |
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
