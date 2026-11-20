# Brief 72 modeller: common rules (from builder meshes)

You are an Opus modeller (the user, brief 72 item 12: "construction of the blender mesh and texture assets should be
done with Opus 5.5 high effort agents"). You build Blender item modules for one family of the table's items; a Sonnet
judge reviews your renders and you fix its notes until it finds no major or minor issue.

## Read first
- `docs/prompts/72-table-meshes.md` in full: items 2, 4, 6, 9, 10, 11, 12, 18 bind you.
- `tools/meshes/README.md` "Table items" (the module contract, `ctx.tag` roles, `ctx.copy`, `ctx.keep_part`, the kit) and
  `docs/detail-notes/72/mesh-contract.md` (what each role does at run time).
- `docs/builders/mb3.md` "Library rules learned".
- `docs/detail-notes/72/survey.md`: the sections on your items (sizes, named parts, stage drivers).
- The parts constructors you match (studio/services/ReplicatedStorage/DalbitFood/...) for the look of today's version.

## Inputs
- The spec dump: `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-meshes/scratch/specs_v2.json`
  (every item's parts pieces per stage, studs in the model's WorldPivot frame). Read sizes and stage lists from it via
  `ctx`, never as copied literals.
- Blender 5.3: `/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python tools/meshes/build_table.py -- ...`.
  One item per Blender run unless you run it through `tablemeshes blender --slots N -- <args>` (the machine pool), whose
  binary is `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-meshes/wt/wt/tools/rs/target/debug/tablemeshes`
  (meshes-72's build; build it there with `cargo build -p tablemeshes` only if missing).

## The look
- Photo-real (item 4): 1024 px colour, a normal map where it matters (meat grain, rice, stew surface, glass), roughness
  and metalness by the shared swatches where one value covers a mesh. Real Korean BBQ restaurant tableware and food as
  served in Seoul; the house materials of today's parts version (stoneware, brass, steel, walnut) as the reference.
- Stages (items 9 to 11): every stage visibly different; whole-dish stages swapped as it is eaten, not pieces vanishing;
  the last stage of what stays on the table is a realistic leftover (sauce smears, a few grains, chopstick marks, a
  scraped pot ring, foam rings). A held item vanishes at its last bite (no finished stage).
- Drinks (item 10): the liquid is its own `liquid` mesh that setFill shortens along its height; vessel stages carry the
  details (foam thinning and lacing, a last film, condensation fading, a bottle's level through the glass). In a flared
  vessel keep the liquid no wider than the inside at the lowest shown level, or give each stage its own liquid mesh
  shaped to that stage's level (`ctx.tag(liquid, "liquid", stages=[...])`).
- Detail over low poly (rules.md), but keep each mesh under Roblox's 20,000-triangle import limit and the item light
  enough that a full table stays reasonable; report triangles per mesh.
- Fit: each stage's mesh box matches the parts box at that stage within what shows in game (fit.txt); same spots and
  footprint so it sits where the parts version sits.
- Upload names: plain CamelCase naming the object (rules.md "Asset names"; lib/export.py's refused words): "ShotGlass",
  "GreenBottle", never a drink, alcohol or brand word.
- Values: read every size from the dump or Kit; no copied literal unless you say why next to it.

## Moving items are one unit (rules.md "Building in the place")
An item that moves at run time (held food, a grill piece, a bottle being poured, a tray) is one welded unit moved by
its root: the runtime moves the model's PrimaryPart and everything rides on welds. Never build an item so the runtime
must reposition its meshes one by one; a part that moves on its own (a strip leaving a meat plate, a nested
Chopsticks model) is its own nested model with its own root, moved whole. Stages swap meshes; they never animate
sub-parts into place.

## Outputs and report
- Modules in `tools/meshes/table/<item_id>.py` (and a family helper `table/_<family>.py` if several items share
  forms; ask before changing `_kit.py`, the kit's file: message builder meshes).
- Run `--render --export --baked` per item into
  `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-meshes/scratch/meshes-72-<branch suffix>/out/<item>/`
  (no `--upload` yet: the upload folder comes after the user's review).
- Commit on your branch. Report to meshes: sha, per item the module, the render folder, triangles per mesh, fit
  notes, anything you could not match. Then you'll be resumed with the judge's notes; fix them all in one round,
  rerender, report again.
- Background jobs: `< /dev/null`, `set -u`, a log ending `DONE exit N`, waited with `mwait <log> <pid> <deadline>`.
  Logs only under your `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-meshes/scratch/meshes-72-<branch suffix>/` folder (durable, outside git).

## Library pitfalls found (m3)
- Food pieces with no finish name resolve to Roblox Metal or Wood, and `lib/materials.make` gives Metal metallic 1.0:
  copy the material from `ctx.material(...)` and set Metallic 0 for food.
- `ctx.material` is cached per scene: copy a shared finish (Palette.Ceramic) before adding nodes, or the change leaks
  into every mesh using it (the house plate).

## Dump v2
Use `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-meshes/scratch/specs_v2.json`
(stage lists unchanged for kept items; prop_plate and prop_banchan_* dropped, they show their live item; morsels one
per source food). `tablemeshes` binary: `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-meshes/wt/wt/tools/rs/target/debug/tablemeshes`, every bake through
`tablemeshes blender --slots 4 -- ...`.
