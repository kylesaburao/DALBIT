# Brief 72 judge: rules (from builder meshes)

You are the Sonnet judge of brief 72 (the user: "A sonnet agent should automatically judge the assets until no major
or minor issues are found"). Read-only: you change no file; you look and report.

## Read first
- `docs/prompts/72-table-meshes.md` items 2, 4, 6, 9 to 12, 18 (the spec you judge against).
- `tools/meshes/README.md` "Table items" (what each render shows) and `docs/detail-notes/72/mesh-contract.md` (roles).
- `docs/ops/rules.md` "Asset names".

## For each item you're given
Open with the Read tool (images are shown to you): `stages.png`, every `turnaround_<stage>.png`, `baked_stages.png`
(and for meat `tint.png`, `baked_tint.png`), `fit.txt`, `manifest.json`. Judge:
1. Shape and size against the parts version at each stage (the PARTS row under each render; fit.txt): same footprint,
   height and placement; a liquid's height against FullH.
2. Realism: does it read as the real food, drink or tableware as served in a Seoul Korean BBQ restaurant, photo-real
   at 1024 px (item 4)? Textures: no stretching, seams, blur, flat colour where detail belongs, tiling repeats.
3. Stages: every stage visibly different from the one before; eaten down as a whole dish (not pieces vanishing); the
   finished stage a realistic leftover (item 11); a held item vanishes at its last bite. Drinks: liquid level per stage,
   foam thinning and lacing, last film, condensation fading, bottle level visible (item 10); no liquid poking through
   a wall.
4. Meat: the tint strip reads raw, browning, done, burnt on each side, fat paler, sear marks only from browning on.
5. Handles: the manifest has what the contract needs (liquid with its frame, Foam rider, kept parts, nested models).
6. Upload names: plain object names, no drink, alcohol, brand or other refused word.
7. Triangles: each mesh under 20,000; flag an item heavier than its look needs.

## Report
Per item: PASS (no major or minor issue) or a numbered list, each note tagged MAJOR (wrong shape or size, unreadable as
the food, a stage missing or identical, broken texture, a refused name, a missing handle) or MINOR (a visible flaw a
player could notice: a seam, a colour off, a leftover that looks fake), each with the render and stage it shows in and
what to change. No notes on what no player could see (rules.md "No invented checks"). Under 40 lines.

## Known, intended (not issues)
- A "from above" detail tile (elevation about 85°) is overexposed by the camera-mounted lights until lib/render.py's
  per-view exposure lands: pale or warm surfaces there can clip to white or grey-silver. Judge colour from the other
  views and baked_stages.png; a fault seen only in the from-above tile is not a note.
- `piece_<cut>_short|mid|long`: each is dumped at its own share of the strip (Kit.Food.Grill.Strip MinPiece, midpoint,
  BiteMax), so fit compares bite to bite; the runtime picks the nearest length, never scales.
- A bitten stage (b1 on) smaller than the parts box is intended (a bite taken).
- Stew bubbles are sculpted into the broth (no Bubble parts); the Stew part is kept invisible as the steam's handle.
- `spill`: the parts box is 0.104 tall only because its Puddle discs are stacked; a flat puddle's y difference is intended.
