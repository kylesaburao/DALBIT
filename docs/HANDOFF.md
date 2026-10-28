# Handoff: start here

This file lets a new session (human or Claude) pick up Dalbit (달빛) with no
memory of the session that produced it (2026-10-27). Read it first, then the
files it points to.

## What the project is

A Roblox experience: a Korean BBQ restaurant on a two-floor structural "sky
junction" about 600 m up a ~1,200 m Seoul megatall, in the year 2100, with a
"quiet future" tone. Players hang out, do light roleplay, and sit at grill
tables they can order from. The full design language is settled; the whole
physical shell is built from a locked, data-driven kit (phase 2 of the roadmap).

## Where everything lives

| What | Where | Notes |
|---|---|---|
| Design language (canonical, inside the place) | Roblox Studio place **DALBIT**, placeId `104997607967276`, script `Workspace.README` | Disabled, comment-only Script. Read it in full before touching the place (user's global rule). |
| Same README, verbatim copy | [`studio/Workspace.README.lua`](../studio/Workspace.README.lua) | Byte-identical to the place copy. If either copy changes, update the other. |
| Plan coordinates (source of truth) | [`plans/render_plan.py`](../plans/render_plan.py) | Every coordinate, the drawing, and the clearance and walkability checks. |
| Plan sheet | [`plans/sky-junction-c3.png`](../plans/sky-junction-c3.png) / `.svg` | Main floor, lower floor, section A–A, legend, key decisions. Regenerate, never hand-edit. |
| Plan data for Studio | [`plans/export_luau.py`](../plans/export_luau.py) → [`studio/build/Plan.luau`](../studio/build/Plan.luau) | Generated mirror of `ServerStorage.DalbitBuild.Plan`. |
| Build kit | [`studio/build/`](../studio/build/) | Mirrors of `ServerStorage.DalbitBuild`: `Kit.luau` (mapping, palette, details, helpers), `Snapshot.luau`, `Build.luau` + `Build/*.luau` (constructors, `Build.building`, `Build.slice`). |
| Snapshots | [`studio/snapshots/`](../studio/snapshots/) | `building.txt` (the shell in the place), `vertical-slice.txt` (what `Build.slice` must reproduce), `vertical-slice-gate-a.txt` (before kit lock's changes). |
| Captures | [`docs/slice-captures/`](slice-captures/), [`docs/kit-lock-captures/`](kit-lock-captures/), [`docs/shell-captures/`](shell-captures/) | Verification views of the slice (before and after kit lock) and of the full shell. |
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

## Current state (end of the full-shell session, 2026-10-27)

- **Studio place:** `Workspace.Dalbit.Building` holds the whole shell on both
  floors (README §18), built by `Build.building`: ten system folders
  (Structure, Core, Stair, Envelope, Main, Portal, EastWing, Lower, Lighting,
  Spawn), 2,705 anchored parts and 10 lights. Snapshot 2,715 lines, checksum
  770339054 (`studio/snapshots/building.txt`). The slice's tables, raft,
  terrace grill and cabana are kept unchanged inside it. `VerticalSlice` is
  deleted; `Build.slice` still reproduces it unparented (489 / 661747837).
  Spawn: the main-floor lift lobby, plan (68, 138), facing south.
- **Kit** (`ServerStorage.DalbitBuild`, mirrored in `studio/build/`): Plan
  (generated, with `TARGETS`), Kit, Snapshot, Build (+ Structure, Facade,
  Surfaces, Raft, Furniture, Walls, Core, Stair, SeatResponse). README §17.
- **Plan checks:** 0 of 774 column pairs below 6; walkability (exact
  Euclidean, per seated side) main 90/90, lower 42/42. The Fable re-review's
  fixes are applied (`docs/reviews/2026-10-27-fable-plan-rereview.md`).
- **Gates passed:** slice regression; Play-mode pathfinding to all 132
  targets; avatar walk of the key routes and edge pushes; built clearances as
  planned (SESSION-LOG §16).
- **Frozen:** `Kit.Palette` (now with Charcoal and Black, both approved),
  `Kit.Finish` (the light-shaft lantern is the approved exception) and the
  Lighting values (README §7, §9).
- **World mapping:** plan x → world +X, plan y → world −Z, plan z → world +Y,
  plate SW corner at world (0, 0, 0). Lighting Technology Future,
  GeographicLatitude 37.5.
- **Open items** (README §19): fit-out (phases 3–4, DECISIONS F1–F21);
  lighting for the lower floor, lobby and light shaft (phase 5); VIP booth 2
  overhang; north room 4's 3.2 to its west wall.

## Next steps

The phase order and the review loop are in [`docs/ROADMAP.md`](ROADMAP.md).
Next is phase 3, main-floor fit-out, from the director's prompt in
`docs/prompts/`, using the fit-out decisions (DECISIONS "Fit-out design"
F1–F12). Phase 3/4 add their furniture to `render_plan.py` first and build it
inside the existing system folders (or new ones) through `Build.building`.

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
- The user's global instructions (in `~/.claude/CLAUDE.md` / `~/.llm/AGENTS.md`)
  apply: read `Workspace.README` in full before exploring or changing the
  place; confirm before modifying the user's game; no magic values in code;
  current-state comments only.

## How the user works (observed this session)

- Prefers structured interviews with `AskUserQuestion`, numbered questions and
  a recommended option; usually takes the recommendation but overrides with
  specific ideas (e.g. the terrace vent that rises when someone sits).
- Asks to see plans rendered in chat first (ASCII), then as high-fidelity
  images.
- Reviews plans closely and sends cropped screenshots of problems. Circulation
  and spacing are what they check most: anywhere a player can't walk, two
  things collide, or a column blocks a route. Verify walkability before
  presenting a plan.
- Thinks in terms of real architecture (transfer slabs, mega-columns, 2-stage
  club entries) and wants the result to read as a coherent building, not
  scattered furniture ("this is not a bar, it is a club").
