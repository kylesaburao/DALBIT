# Prompt 01: vertical slice

The prompt the director session wrote for the vertical-slice builder session (run 2026-10-27). Saved verbatim; outcomes are in SESSION-LOG §13 and DECISIONS "Vertical slice".

````text
We're starting construction of Glorious K-BBQ in Roblox Studio. The design phase is finished; your job in this session is to build the vertical slice and nothing more.

## 1. Get oriented (read fully before doing anything)
1. docs/HANDOFF.md — current state, binding rules, how I work.
2. The place's Workspace.README in full (via the Roblox_Studio MCP; call list_roblox_studios first and pick "Glorious K-BBQ (placeId: 104997607967276)"). studio/Workspace.README.lua is a byte-identical copy; confirm they still match with the checksum recipe in docs/TOOLING.md.
3. docs/DECISIONS.md, docs/TOOLING.md, and plans/render_plan.py (the source of truth for every coordinate — read the geometry constants and the grill_table / raft / columns / core / facade_fins / stair_plan functions so the build matches the plan exactly).
4. Look at plans/sky-junction-c3.png and the photos in reference-images/.
Then run `python3 plans/render_plan.py /tmp/check.svg` and confirm both checks pass before you start.

## 2. Settle what the slice needs, then stop and ask me
Before placing any part, propose and get my confirmation on:
- World placement: plate world origin and plan→world mapping. Default proposal: plan x → world +X, plan y (north) → world −Z, plan z → world +Y, plate south-west corner at world (0, Y0, 0) with the lower finished floor (z = 0) at world Y = Y0. Recommend a Y0 and explain the trade-off (skyline/altitude feel vs. simplicity).
- Which bay the slice occupies. Default proposal: plan x 104–200, y 0–80, which contains mega-column B1, the south façade glass + kinetic fins, two 6-seat south-dining grill tables under one oak raft at +44, the 14-wide sliding opening at x 144, a stretch of the wind portal with terrace grills, lawn and the y 66 cabana, and the mega-deck above (+68 to +80) and below (−12 to 0). The lower floor under the bay is out of scope.
- A first-pass palette: specific built-in Materials + Color3 values for warm stone, oak, walnut, raw board-formed concrete, black stone, brass, stainless, glass and the fins, and Lighting/Atmosphere/Sky settings for fixed golden hour into dusk. These are README open items; you are proposing, I'm deciding.
Do not delete the template Baseplate/SpawnLocation without asking.

## 3. Build the slice
Constraints (binding): Parts and unions only — no meshes, no MaterialVariants, no uploaded textures. Built-in materials only. Dimensions in studs exactly as in render_plan.py and the README (single height datum: lower floor ±0, main floor +20, rafts +44, soffit +68, deck top +80, deck bottom −12). Curves only for the mega-column and the hoods. All architectural light hidden (SurfaceLight/SpotLight behind trim, glowing panels); the only visible fixtures are the hoods (each hood is the table's pendant light). No neon look, no saturated colour.
Organisation: one Folder per system under Workspace.KBBQ.VerticalSlice (Structure, Facade, Interior, Furniture, Portal, Lighting), parts anchored, sensible names, CanCollide off on purely decorative pieces. Write geometry through execute_luau in small chunks: build each chunk outside the DataModel, parent it, then task.wait() before the next.
Elements: mega-column B1 (Ø16, board-formed concrete, thin brass rings at base and capital); mega-deck slabs above and below with the board-formed edge band and recessed brass line; main floor slab; south façade glass between kinetic fins (static for now, angled toward the sun); two main-floor grill tables (12 × 6 dark stone top, central grill with ember glow, 6 oak chairs, matte black cylindrical hood with brass ring hanging on a rod from the raft); the oak-slat raft at +44 with hidden light; the portal glass with its sliding opening; the portal's oak-slat soffit with recessed linear light, paving, a terrace grill with its horizontal vent, the lawn and one oak-frame cabana with cream fabric.
Interaction is out of scope except, optionally, the "responds when you sit" behaviour on one table (hood lowers slightly and its light warms on Seat occupied) if everything else is done.

## 4. Verify
Use screen_capture (and character_navigation / start_stop_play if useful) to view the slice from: the hall looking south through the fins, seated at a grill table, standing in the portal looking up at the soffit and out the open end. Check scale against an R15 avatar (≈5.5 studs). Check play mode spawns correctly and nothing in the slice traps or blocks a player. Show me the captures and tell me what doesn't match the design language yet, including what you couldn't verify.

## 5. Record
Update Workspace.README (open items you closed, palette and lighting values chosen, world mapping, what exists in the place), re-export it to studio/Workspace.README.lua and confirm the checksum matches, add an entry to docs/SESSION-LOG.md and any new decisions to docs/DECISIONS.md, update docs/HANDOFF.md's "Current state" and "Next steps". Ask me before committing.

Work with me in steps: orient → propose (stop for my answers) → build → show captures → record.
````
