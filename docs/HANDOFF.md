# Handoff: start here

This file lets a new session (human or Claude) pick up Dalbit (달빛) with no
memory of the sessions that produced it (2026-10-27 and 2026-10-28). Read it
first, then the files it points to.

## What the project is

A Roblox experience: a Korean BBQ restaurant on a two-floor structural "sky
junction" about 600 m up a ~1,200 m Seoul megatall, in the year 2100, with a
"quiet future" tone. Players hang out, do light roleplay, and sit at grill
tables they can order from. The full design language is settled; the whole
physical shell is built from a locked, data-driven kit (phase 2 of the
roadmap), and the main floor, portal and east wing are fitted out (phase 3).

## Where everything lives

| What | Where | Notes |
|---|---|---|
| Design language (canonical, inside the place) | Roblox Studio place **DALBIT**, placeId `104997607967276`, script `Workspace.README` | Disabled, comment-only Script. Read it in full before touching the place (user's global rule). |
| Same README, verbatim copy | [`studio/Workspace.README.lua`](../studio/Workspace.README.lua) | Byte-identical to the place copy. If either copy changes, update the other. |
| Plan coordinates (source of truth) | [`plans/render_plan.py`](../plans/render_plan.py) | Every coordinate, the drawing, and the clearance and walkability checks. |
| Plan sheet | [`plans/sky-junction-c3.png`](../plans/sky-junction-c3.png) / `.svg` | Main floor, lower floor, section A–A, legend, key decisions. Regenerate, never hand-edit. |
| Plan data for Studio | [`plans/export_luau.py`](../plans/export_luau.py) → [`studio/build/Plan.luau`](../studio/build/Plan.luau) | Generated mirror of `ServerStorage.DalbitBuild.Plan`. |
| Build kit | [`studio/build/`](../studio/build/) | Mirrors of `ServerStorage.DalbitBuild`: `Kit.luau` (mapping, palette, details, helpers), `Snapshot.luau`, `Build.luau` + `Build/*.luau` (constructors incl. `Fitout` and `Props`, `Build.building`, `Build.zone`, `Build.props`, `Build.slice`). |
| Gate scripts | [`studio/gates/`](../studio/gates/) | `pathfinding.luau` (Play mode, every exported target), `clearances.luau` (built clearances, Edit mode). |
| Snapshots | [`studio/snapshots/`](../studio/snapshots/) | `building.txt` (the full shell before the fit-out; it takes the furnished building's baseline after the phase 3 review), `vertical-slice.txt` (what `Build.slice` must reproduce), `vertical-slice-gate-a.txt` (before kit lock's changes). |
| Captures | [`docs/slice-captures/`](slice-captures/), [`docs/kit-lock-captures/`](kit-lock-captures/), [`docs/shell-captures/`](shell-captures/), [`docs/fitout-main-captures/`](fitout-main-captures/) | Verification views of the slice (before and after kit lock), the full shell and the main-floor fit-out (plan crops in `fitout-main-captures/plan/`). Camera positions are in SESSION-LOG. |
| Phase prompts and the director | [`docs/prompts/`](prompts/), [`docs/DIRECTOR.md`](DIRECTOR.md), [`docs/DIRECTOR-HANDOFF.md`](DIRECTOR-HANDOFF.md) | The director's brief for each phase, its role and its live state. |
| Plan reviews | [`docs/reviews/`](reviews/) | The first Fable review and the re-review (READY WITH FIXES, resolved in phase 2). |
| Roadmap | [`docs/ROADMAP.md`](ROADMAP.md) | Phases 0–7 and the director review loop. |
| Brand identity (DALBIT: HWA, UMBRA, ECLIPSE) | [`docs/BRAND.md`](BRAND.md) | The user's brand document, verbatim; how it maps onto the plan is DECISIONS "Brand". |
| Every decision with its answer | [`docs/DECISIONS.md`](DECISIONS.md) | Interview rounds Q1–Q52 plus every later correction, with what superseded what. |
| Chronological record of the session | [`docs/SESSION-LOG.md`](SESSION-LOG.md) | Every user request, in order, and what was done. |
| How the plan evolved | [`docs/PLAN-EVOLUTION.md`](PLAN-EVOLUTION.md) | The five early layout options, C2, C3, and each later revision. |
| Independent review + resolution | [`docs/reviews/2026-10-27-fable-plan-review.md`](reviews/2026-10-27-fable-plan-review.md) | Verbatim findings and how each was fixed. |
| Tools and commands | [`docs/TOOLING.md`](TOOLING.md) | Studio MCP usage and quirks, render pipeline, checks. |
| Reference photos | [`reference-images/`](../reference-images/) | 5 interior photos from the user + 3 images the user pasted in chat (see below). |
| User's correction screenshots | [`docs/feedback-screenshots/`](feedback-screenshots/) | Crops the user sent when pointing at problems in the plan. |
| Agent instructions | [`CLAUDE.md`](../CLAUDE.md) | Loaded automatically by Claude Code in this folder. |

### Reference images

| File | Source | Used for |
|---|---|---|
| `concrete-nook.jpg`, `enclosed-room.jpeg`, `kitchen-zone.jpg`, `open-lounge.jpg`, `wall-lounge.jpeg` | Placed in the folder by the user | Interior design language (materials, hidden light, built-in furniture, rafts, hoods) |
| `pan-pacific-orchard-sky-garden.png` | Pasted by the user (Pan Pacific Orchard, Singapore) | The open-air "wind portal" sky garden |
| `transfer-slab-tower-construction.png` | Pasted by the user (tower under construction) | Transfer slabs + massively sized round columns |
| `nightclub-concentric-layout.png` | Pasted by the user ("Concentrics" club map, © 2006 Fabled Environments) | Club organisation: entry sequence, dance floor as the focus. Adapted to square geometry. |

## Current state (end of the main-floor fit-out, phase 3, 2026-10-28)

Phase 3 is built and pending the director's review.

- **Studio place:** `Workspace.Dalbit.Building` holds the shell on both
  floors plus the fit-out of the main floor, portal and east wing (README §5,
  §18), built by `Build.building` (systems → zones → props): 5,542 anchored
  parts and 10 lights, snapshot 5,552 lines, checksum 164796100; the fit-out
  is 2,826 parts over the shell (phase target ≤ 2,900). The new grill tables
  and rafts have no lights yet (phase 5); every one of the 40 grill tables
  has the seating response. `ServerStorage.Building_PreFitout` holds the
  shell before the fit-out (2,715 / 770339054) until the director's review
  and the user's approval to delete it. `Build.slice` reproduces
  `vertical-slice.txt` unparented (489 / 546628619, re-baselined for the
  lower terrace vent). Spawn: the main-floor lift lobby, plan (68, 138),
  facing south.
- **Kit** (`ServerStorage.DalbitBuild`, mirrored in `studio/build/`): Plan
  (generated, with `TARGETS`), Kit, Snapshot, Build (+ Structure, Facade,
  Surfaces, Raft, Furniture, Walls, Core, Stair, Fitout, Props,
  SeatResponse). README §17.
- **Plan checks:** 0 of 873 column pairs below 6; walkability (exact
  Euclidean, per seated side) main 102/102, lower 42/42.
- **Gates:** slice regression; Play-mode pathfinding 138 of 144 targets, the
  six NoPath accepted by the user as navmesh limits (README §19); seat
  response 5 of 5 (vent rise, hood drop with and without a light, banquette
  Seat); built clearances at their plan values; an avatar walk of 22 legs
  from spawn to the east wing (SESSION-LOG §17).
- **Frozen:** `Kit.Palette` (with the 10 entries the user approved in phase
  3: Water, Bark, Foliage, Ceramic, Beef, Pork, Greens, Kimchi, SojuGlass,
  BrownGlass), `Kit.Finish` (with Upholstery) and the Lighting values
  (README §7, §9).
- **World mapping:** plan x → world +X, plan y → world −Z, plan z → world +Y,
  plate SW corner at world (0, 0, 0). Lighting Technology Future,
  GeographicLatitude 37.5.
- **Open items** (README §19): the lower-floor fit-out (phase 4, DECISIONS
  F13–F21); lighting (phase 5), whose inputs include the two wordmarks
  (illegible until lit), the black-reading channel water and the unlit new
  tables and rafts; the main-floor navmesh limits; VIP booth 2 overhang;
  north room 4's 3.2 to its west wall; the backup until it is deleted.

## Next steps

The phase order and the review loop are in [`docs/ROADMAP.md`](ROADMAP.md).
The director reviews phase 3 (BA1's report, the snapshots, the mirrors and
the captures); after it passes and the user approves, BA1 commits and
`building.txt` takes the new baseline. Next is phase 4, the lower-floor
fit-out, built by BA2 from the director's prompt in `docs/prompts/`, using
DECISIONS "Fit-out design" F13–F21. Phase 4 adds its furniture to
`render_plan.py` first and builds it as zone folders through `Build.zone` /
`Build.props`, the same way phase 3 did.

## Rules that bind future work

- **Layout changes go through `plans/render_plan.py` first**: edit it, run it
  (it prints the checks), make both checks pass, re-render the PNG, then build.
  See TOOLING.md for commands.
- **Clearance standard:** primary routes ≥ 12 studs, aisles ≥ 6, furniture and
  room walls ≥ 6 from any column, every seat/room/door/zone reachable.
- **Built-in Roblox materials only, Parts/unions only** (no custom meshes, no
  MaterialVariants, no uploaded textures).
- **Single height datum:** lower finished floor = ±0. Main floor +20, rafts
  +44, soffit +68, deck top +80, deck bottom −12, dance pit −2, VIP ledge +1.
- **Keep `Workspace.README` current**, and keep `studio/Workspace.README.lua`
  identical to it. The same goes for every module in `ServerStorage.DalbitBuild`
  and its mirror in `studio/build/`.
- **Palette and Lighting are frozen** (README §7, §9): ask the user before
  changing `Kit.Palette`, `Kit.Finish` or any Lighting value.
- **Build code reads coordinates from `Plan` and finishes from `Kit`**; it
  never types plan coordinates or finish values (README §17). `Plan.luau` is generated: re-run
  `plans/export_luau.py` after changing `render_plan.py`, never hand-edit it.
- **Players may climb** (the user, 2026-10-28): "Please don't over engineer
  anti jump. Let players stand on tables." and "This is a game, keep it fun.
  Preventing standing on tables is restrictive." Build no anti-climb or
  anti-jump measures; barriers only where the plan needs them (envelope,
  edges, room and back-of-house access such as the kitchen's west upstand);
  ask the director before any other restriction (README §17).
- **Builders use subagents** wherever possible, Sonnet ones for mechanical
  tasks, with one writer at a time to the place, `render_plan.py`, the README
  and the Build modules (DECISIONS D1–D3).
- The user's global instructions (in `~/.claude/CLAUDE.md` / `~/.llm/AGENTS.md`)
  apply: read `Workspace.README` in full before exploring or changing the
  place; confirm before modifying the user's game; no magic values in code;
  current-state comments only.

## How the user works (observed so far)

- Prefers structured interviews with `AskUserQuestion`, numbered questions and
  a recommended option; usually takes the recommendation but overrides with
  specific ideas (e.g. the terrace vent that rises when someone sits).
- Asks to see plans rendered in chat first (ASCII), then as high-fidelity
  images.
- Reviews plans closely and sends cropped screenshots of problems. Circulation
  and spacing are what they check most: anywhere a player can't walk, two
  things collide, or a column blocks a route. Verify walkability before
  presenting a plan.
- Wants to see screenshots as the work goes: captures and plan crops go to
  the director as soon as they are taken, with their camera positions.
- Puts play first: "This is a game, keep it fun." Players may climb and
  stand on furniture.
- Thinks in terms of real architecture (transfer slabs, mega-columns, 2-stage
  club entries) and wants the result to read as a coherent building, not
  scattered furniture ("this is not a bar, it is a club").
