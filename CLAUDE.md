# Moonlight (Roblox)

Moonlight (달빛), a Korean BBQ restaurant on a two-floor "sky junction" ~600 m up a
Seoul megatall in the year 2100, built in Roblox from parts and built-in
materials.

## Read by role

- **Director** (asked to be, or continue as, the entry point that directs the
  phases and delegates them to builders): `docs/DIRECTOR.md`, then
  `docs/DIRECTOR-HANDOFF.md` (the live state). Update the latter when asked
  to stop or before compacting.
- **Builder** (given a phase brief): `docs/HANDOFF.md`, then
  `docs/BUILDER.md`, then your brief.
- **Anyone else**: `docs/HANDOFF.md`.

Then open a topic doc only when your task needs it:
`docs/ops/README.md` lists each one with when to open it.

## For everyone

- The game is the Roblox Studio place **MOONLIGHT** (placeId `104997607967276`),
  reached through the `Roblox_Studio` MCP server: call `list_roblox_studios`
  and pick the instance by placeId (`docs/ops/studio-mcp.md`).
- Confirm with the user before modifying the place; an answered brief is a
  standing yes within its scope (the process rules in the role docs).
- Read `Workspace.README` (mirror `studio/Workspace.README.lua`) in full
  before exploring or changing the place, and keep it current.
- Layout changes go through `plans/render_plan.py` first, with both checks
  passing (`docs/ops/plan.md`).
- Palette and Lighting are frozen: ask the user before changing them.
- Things only the user can do (asset uploads, Roblox badges, ids to pass back) live in
  `USER_REQUIRED_ACTIONS.md`, which the director keeps current; builders report items to the
  director as they become ready.
- Decisions: `docs/DECISIONS.md`. Phase order: `docs/ROADMAP.md`.
  References: `reference-images/`.
