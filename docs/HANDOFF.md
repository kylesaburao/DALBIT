# Handoff: start here

This file lets a new session (human or Claude) pick up Dalbit (달빛) with no
memory of the session that produced it (2026-10-27). Read it first, then the
files it points to.

## What the project is

A Roblox experience: a Korean BBQ restaurant on a two-floor structural "sky
junction" about 600 m up a ~1,200 m Seoul megatall, in the year 2100, with a
"quiet future" tone. Players hang out, do light roleplay, and sit at grill
tables they can order from. The full design language is settled; nothing is
built in Studio yet.

## Where everything lives

| What | Where | Notes |
|---|---|---|
| Design language (canonical, inside the place) | Roblox Studio place **Glorious K-BBQ**, placeId `104997607967276`, script `Workspace.README` | Disabled, comment-only Script. Read it in full before touching the place (user's global rule). |
| Same README, verbatim copy | [`studio/Workspace.README.lua`](../studio/Workspace.README.lua) | Byte-identical export taken 2026-10-27 (16,035 bytes). If either copy changes, update the other. |
| Plan coordinates (source of truth) | [`plans/render_plan.py`](../plans/render_plan.py) | Every coordinate, the drawing, and the clearance and walkability checks. |
| Plan sheet | [`plans/sky-junction-c3.png`](../plans/sky-junction-c3.png) / `.svg` | Main floor, lower floor, section A–A, legend, key decisions. Regenerate, never hand-edit. |
| Plan data for Studio | [`plans/export_luau.py`](../plans/export_luau.py) → [`studio/build/Plan.luau`](../studio/build/Plan.luau) | Generated mirror of `ServerStorage.KBBQBuild.Plan`. |
| Build kit | [`studio/build/Kit.luau`](../studio/build/Kit.luau) | Mirror of `ServerStorage.KBBQBuild.Kit`: world mapping, palette, slice extents, part helpers. |
| Slice captures | [`docs/slice-captures/`](slice-captures/) | Verification views of the vertical slice. |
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

## Current state (end of the vertical-slice session, 2026-10-27)

- **Studio place:** the vertical slice is built (README §18): 485 anchored
  parts under `Workspace.KBBQ.VerticalSlice` (Structure, Facade, Interior,
  Furniture, Portal, Lighting, SliceBounds), bay x 104–200 × y 0–104 with the
  portal strip to y 112. Build modules in `ServerStorage.KBBQBuild` (Plan,
  Kit). One runtime script: `GrillTable_118_44.SeatResponse`. The template
  Baseplate, SpawnLocation and default Lighting effects are deleted; Lighting
  holds the slice's Sky, Atmosphere, Bloom, SunRays and ColorCorrection.
- **World mapping:** plan x → world +X, plan y → world −Z, plan z → world +Y,
  plate SW corner at world (0, 0, 0) (Y0 = 0). Lighting Technology Future,
  GeographicLatitude 37.5.
- **Plan:** `render_plan.py` gained named constants for the slice values
  (no layout change: SVG byte-identical, both checks unchanged: 0 of 792
  pairs below 6; 54/54 main, 31/31 lower). `plans/export_luau.py` writes
  `studio/build/Plan.luau`.
- **Captures** of the slice: `docs/slice-captures/`.
- **Known problems** (README §19): table/seat heights are too high for a
  default R15; the portal's north end has no balustrade yet (out of the bay).
- **Independent review:** the fixed plan has **not** been re-reviewed.
- **Review:** the director session passed the slice; the user accepted the
  lighting tuning (S7) and the west-turned fins, and saved the place.
- **Git:** the slice is committed (see `git log`).

## Next steps

The phase order and the review loop are in [`docs/ROADMAP.md`](ROADMAP.md)
(written by the director session). Next is phase 1, kit lock, started from
the director's prompt in `docs/prompts/`:

1. Decide table and seat heights for an R15 (README §19) in `render_plan.py`
   before more tables are built.
2. Promote approved slice-only values (SESSION-LOG §13) into
   `render_plan.py`, draw the fins as built (turned west), settle the
   mullion-depth and carrier-thickness mismatches, and turn the slice pieces
   into templates.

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
  identical to it. The same goes for `ServerStorage.KBBQBuild.Plan` / `Kit`
  and `studio/build/Plan.luau` / `Kit.luau`.
- **Build code reads coordinates from `Plan` and finishes from `Kit`**; it
  never types plan coordinates. `Plan.luau` is generated: re-run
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
