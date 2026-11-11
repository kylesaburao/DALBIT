# mb3: cosmetics as meshes (brief 61 item 50)

**Area:** every cosmetic (about 60 MOON shop items, the VIP set, the 9 part-built premium items, the 4 NEW IN SHOP
items) remodelled as a textured mesh in Blender, sized and placed as its parts version. Reports to m1 (the monetization
director), never to the user. Every helper runs on Sonnet. No Studio writes, no test place.

**Files owned:**
- `tools/meshes/`: the Blender scripts (spec dump, shared library, item modules, build driver, `ids.json`).
- `studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau` (generated, once the first ids exist): per
  item its meshes `{ name, mesh, maps, size, centre, glow }`, box size and centre in the item's frame and unit.
- Upload folders `/Users/kyle/Documents/MOONLIGHT/uploads/cosmetics-<batch>/` (outside git), each with a list file.

**Seam with mb1** (agreed 2026-11-10): mb1 owns ProfileParts and the displays and writes the runtime switch against
CatalogueMeshes (`complete(id)`, else the parts). Glowing or animated pieces are their own untextured mesh with `glow`;
a cup's Liquid and the NECK stand stay parts. How the meshes reach the game (Studio 3D Importer into a ServerStorage
folder, or ids and runtime creation) is asked of the user through m1.

**Batches:** (1) VIP set: gold_moon_chopsticks, gold_moon_cup, vip_crescent_pin, midnight_velvet_scarf; (2) the 9
premium items; (3) mb2's 4 NEW IN SHOP items (specs from mb2); (4) the MOON shop by slot. Each batch: turnarounds to m1
for the user's look answer, then bake and export to its upload folder.

**Worktree:** session scratchpad `mb3/wt` on `mb3-meshes`.

**Live:** nothing yet.

**In flight:** the shared pipeline; batch 1.

**Open items:** the upload route (m1); the VIP and premium specs reach main after mb1's store core (size reference
until then: mb1-parts 7948869c).
