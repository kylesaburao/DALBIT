# Dalbit (Roblox)

Dalbit (달빛), a Korean BBQ restaurant on a two-floor "sky junction" ~600 m up a Seoul
megatall in the year 2100, built in Roblox from parts and built-in materials.

**Read `docs/HANDOFF.md` first.** It covers current state, where everything
lives, next steps, the binding rules and how the user works.

**If you are asked to be (or continue as) the director**, the entry point
that directs the work across phases and delegates each phase to builder
sessions, read `docs/DIRECTOR.md` (the role) and `docs/DIRECTOR-HANDOFF.md`
(its live state), and update the latter when asked to stop.

**If you are a builder session** given a phase brief, read `docs/BUILDER.md`
(the builder role) after `docs/HANDOFF.md`.

## Where the work lives

- The game lives in the Roblox Studio place **DALBIT**
  (placeId `104997607967276`). Reach it through the `Roblox_Studio` MCP server.
  Studio instance ids change between sessions, so call `list_roblox_studios`
  first and pick the instance by placeId. Confirm with the user before
  modifying it.
- Place context (design language, plan, binding decisions, workflow, open
  items) lives in `Workspace.README`, a disabled comment-only Script. Read it
  in full before exploring or changing the place, and keep it current.
  `studio/Workspace.README.lua` is a byte-identical copy that Rojo pushes into
  the place (with the modules); confirm by checksum (`docs/TOOLING.md`).
- `plans/render_plan.py` is the source of truth for plan coordinates. It
  renders `plans/sky-junction-c3.png` and prints the column-clearance and
  walkability checks. Change the layout there first, make both checks pass,
  re-render, then build.
- Decisions and their history: `docs/DECISIONS.md`. Full session record:
  `docs/SESSION-LOG.md`.

## Current state

- The full shell is built under `Workspace.Dalbit.Building` (README §18) by
  `Build.building` from the kit in `ServerStorage.DalbitBuild` (Plan, Kit,
  Snapshot, Build), mirrored in `studio/build/`; `Build.slice` still rebuilds
  the vertical slice unparented as the regression gate. The phase order is in
  `docs/ROADMAP.md`; phases 0–2 are done.
- Palette and Lighting are frozen: ask the user before changing them.
- `reference-images/` holds the architectural references the design is based
  on.

## Working with Studio via MCP

- `execute_luau` runs at a restricted capability level, so some properties
  can't be read from it (e.g. `Lighting.Technology` raises "lacking capability
  RobloxScript"). Use `inspect_instance` or ask the user for those properties.
- For bulk instance creation, follow the tool's chunking guidance: build each
  chunk outside the DataModel, parent it, then `task.wait()` before the next.
