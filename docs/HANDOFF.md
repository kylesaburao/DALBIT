# Handoff: start here

This file lets a new session (human or Claude) pick up Dalbit (달빛) with no
memory of the session that produced it (2026-10-27). Read it first, then the
files it points to.

## What the project is

A Roblox experience: a Korean BBQ restaurant on a two-floor structural "sky
junction" about 600 m up a ~1,200 m Seoul megatall, in the year 2100, with a
"quiet future" tone. Players hang out, do light roleplay, and sit at grill
tables they can order from. The full design language is settled; the
vertical slice is built from a locked, data-driven kit (phase 1 of the roadmap).

## Where everything lives

| What | Where | Notes |
|---|---|---|
| Design language (canonical, inside the place) | Roblox Studio place **DALBIT**, placeId `104997607967276`, script `Workspace.README` | Disabled, comment-only Script. Read it in full before touching the place (user's global rule). |
| Same README, verbatim copy | [`studio/Workspace.README.lua`](../studio/Workspace.README.lua) | Byte-identical to the place copy. If either copy changes, update the other. |
| Plan coordinates (source of truth) | [`plans/render_plan.py`](../plans/render_plan.py) | Every coordinate, the drawing, and the clearance and walkability checks. |
| Plan sheet | [`plans/sky-junction-c3.png`](../plans/sky-junction-c3.png) / `.svg` | Main floor, lower floor, section A–A, legend, key decisions. Regenerate, never hand-edit. |
| Plan data for Studio | [`plans/export_luau.py`](../plans/export_luau.py) → [`studio/build/Plan.luau`](../studio/build/Plan.luau) | Generated mirror of `ServerStorage.DalbitBuild.Plan`. |
| Build kit | [`studio/build/`](../studio/build/) | Mirrors of `ServerStorage.DalbitBuild`: `Kit.luau` (mapping, palette, details, helpers), `Snapshot.luau`, `Build.luau` + `Build/*.luau` (constructors, `Build.slice`). |
| Snapshots | [`studio/snapshots/`](../studio/snapshots/) | `vertical-slice.txt` (current), `vertical-slice-gate-a.txt` (before kit lock's changes). |
| Slice captures | [`docs/slice-captures/`](slice-captures/), [`docs/kit-lock-captures/`](kit-lock-captures/) | Verification views of the vertical slice, before and after kit lock. |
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

## Current state (end of the kit-lock session, 2026-10-27)

- **Studio place:** the vertical slice (README §18) is built by
  `Build.slice` from the kit, under `Workspace.Dalbit.VerticalSlice`
  (Structure, Facade, Interior, Furniture, Portal, Lighting, SliceBounds):
  479 anchored parts and 10 lights, bay x 104–200 × y 0–104 with the portal
  strip to y 112. Snapshot 489 lines, checksum 661747837
  (`studio/snapshots/vertical-slice.txt`). One runtime script:
  `GrillTable_118_44.SeatResponse`. Lighting holds Sky, Atmosphere, Bloom,
  SunRays and ColorCorrection.
- **Kit** (`ServerStorage.DalbitBuild`, mirrored in `studio/build/`): Plan
  (generated), Kit (mapping, frozen palette, `Kit.Finish`, `Kit.Detail`,
  helpers), Snapshot, Build (`Build.slice` + Structure, Facade, Surfaces,
  Raft, Furniture, SeatResponse template). Constructors and value homes:
  README §17, TOOLING "Build kit".
- **Kit lock:** Gate A rebuilt the hand-built slice exactly (495 lines,
  checksum 844959408, kept as `studio/snapshots/vertical-slice-gate-a.txt`).
  Gate B applied the user's decisions K1–K8 (DECISIONS "Kit lock"): seat
  +1.2 / table top +2.6 / 0.5 slab, brass grill rim, pale oak, Ø4.8 hood,
  mullion 2 × glass, carrier 0.1, fins drawn west in the plan. Every
  snapshot change traced to a changed constant (SESSION-LOG §15).
- **Frozen:** `Kit.Palette`, `Kit.Finish` and the Lighting values (README §7,
  §9). Changing them needs the user's approval.
- **World mapping:** plan x → world +X, plan y → world −Z, plan z → world +Y,
  plate SW corner at world (0, 0, 0) (Y0 = 0). Lighting Technology Future,
  GeographicLatitude 37.5.
- **Plan checks:** 0 of 792 column pairs below 6; walkability main 54/54,
  lower 33/33.
- **Captures:** `docs/slice-captures/` (slice) and `docs/kit-lock-captures/`
  (after kit lock).
- **Open items** (README §19): portal north end (constructor ready, place in
  phase 2), planters (phase 3), ordering and staff mechanics.
- **Independent review:** the fixed plan has **not** been re-reviewed.

## Next steps

The phase order and the review loop are in [`docs/ROADMAP.md`](ROADMAP.md).
Next:

1. The independent Fable re-review of the plan (ROADMAP "Between phases"),
   before phase 2 locks the geometry.
2. Phase 2, full shell, from the director's prompt in `docs/prompts/`: extend
   the constructors to the whole plate (all four façades, both floors, all
   columns), place the portal's north end, and remove `SliceBounds`.
   Tested beyond the slice (unparented builds): 4-seat tables both ways,
   one-sided tables, glass lines with several openings or along x, the north
   portal end, façade bays on an east façade, a north deck edge. Not yet
   parametric: the deck edge band runs along plan x only, soffit slats run
   north-south only, cabana drapes go on W/E sides only.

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
