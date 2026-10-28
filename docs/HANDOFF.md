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
roadmap), the main floor, portal and east wing are fitted out (phase 3), and
so is the lower floor: HWA's bars, rooms and lounge, the ECLIPSE club and the
UMBRA speakeasy (phase 4, pending the director's review).

## Where everything lives

| What | Where | Notes |
|---|---|---|
| Design language (canonical, inside the place) | Roblox Studio place **DALBIT**, placeId `104997607967276`, script `Workspace.README` | Disabled, comment-only Script. Read it in full before touching the place (user's global rule). |
| Same README, verbatim copy | [`studio/Workspace.README.lua`](../studio/Workspace.README.lua) | Byte-identical to the place copy. If either copy changes, update the other. |
| Plan coordinates (source of truth) | [`plans/render_plan.py`](../plans/render_plan.py) | Every coordinate, the drawing, and the clearance and walkability checks. |
| Plan sheet | [`plans/sky-junction-c3.png`](../plans/sky-junction-c3.png) / `.svg` | Main floor, lower floor, section A–A, legend, key decisions. Regenerate, never hand-edit. |
| Plan data for Studio | [`plans/export_luau.py`](../plans/export_luau.py) → [`studio/build/Plan.luau`](../studio/build/Plan.luau) | Generated mirror of `ServerStorage.DalbitBuild.Plan`. |
| Build kit | [`studio/build/`](../studio/build/) | Mirrors of `ServerStorage.DalbitBuild`: `Kit.luau` (mapping, palette, details, helpers), `Snapshot.luau`, `Build.luau` + `Build/*.luau` (constructors incl. `Fitout` and `Props`, the Script templates `SeatResponse`, `DoorSwing` and `StripMotion`, `Build.building`, `Build.zone`, `Build.props`, `Build.slice`). |
| Gate scripts | [`studio/gates/`](../studio/gates/) | `pathfinding.luau` (Play mode, every exported target; hold the swing doors open with `HoldOpen` first), `clearances.luau` (built clearances, Edit mode). |
| Snapshots | [`studio/snapshots/`](../studio/snapshots/) | `building.txt` (the building after phase 3, 5552 / 164796100; it takes phase 4's baseline, 7613 / 600961001, after the director's review), `vertical-slice.txt` (what `Build.slice` must reproduce), `vertical-slice-gate-a.txt` (before kit lock's changes). |
| Captures | [`docs/slice-captures/`](slice-captures/), [`docs/kit-lock-captures/`](kit-lock-captures/), [`docs/shell-captures/`](shell-captures/), [`docs/fitout-main-captures/`](fitout-main-captures/), [`docs/fitout-lower-captures/`](fitout-lower-captures/) | Verification views of the slice (before and after kit lock), the full shell, the main-floor fit-out and the lower-floor fit-out (plan crops in each fit-out folder's `plan/`; the facade tint test in `fitout-lower-captures/tint/`). Camera positions are in SESSION-LOG. |
| Phase prompts and the director | [`docs/prompts/`](prompts/), [`docs/DIRECTOR.md`](DIRECTOR.md), [`docs/DIRECTOR-HANDOFF.md`](DIRECTOR-HANDOFF.md) | The director's brief for each phase, its role and its live state. |
| Plan reviews | [`docs/reviews/`](reviews/) | The first Fable review and the re-review (READY WITH FIXES, resolved in phase 2). |
| Deferred patches | [`docs/patches/`](patches/) | `lower-floor-underlay.md`: the approved dark-underlay fix for the pale floor joints, not applied (README §19). |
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

## Current state (end of the lower-floor fit-out, phase 4, 2026-10-28)

Phase 4 is built and pending the director's review.

- **Studio place:** `Workspace.Dalbit.Building` holds the shell on both
  floors and the fit-out of both (README §5, §6, §18), built by
  `Build.building` (systems → zones → props): 7,603 anchored parts and 10
  lights, snapshot 7,613 lines, checksum 600961001. Phase 4 adds 2,061 parts
  (target ≤ 2,400; UMBRA 830 plus 209 props). The lower floor: the glass bar,
  the 6-deep communal trench grill, the bar lounge, the eight private rooms
  with screens and ceiling-hung hoods, the HWA coves; ECLIPSE (polished black
  pit, nine white LED strips with the StripMotion loop, the DJ to the glass,
  VIP booths, service bar); UMBRA (dense, teal and gold: nine organic
  clusters of 4 × 4 lounge chairs, banquettes, booths on the glass, the bar,
  coffers and ten chandeliers, rugs, two potted trees). ECLIPSE's north and
  east and UMBRA's east and south facades are black-tinted EclipseGlass with
  no wall behind; HWA's walls stay solid. Three swing doors (the ECLIPSE
  flush door, the two UMBRA bookcases) open by ProximityPrompt and close
  themselves (DoorSwing). No new lights (phase 5); all 48 grill tables have
  the seating response. Backups in ServerStorage until the director's review
  and the user's yes: `Building_PreLower` (5552 / 164796100) and
  `Building_Phase4v1` (6948 / 817924739). BA1's phase 5a context lives in
  `ServerStorage/Workspace.DalbitContext`. `Build.slice` reproduces
  `vertical-slice.txt` unparented (489 / 546628619). Spawn: the main-floor
  lift lobby, plan (68, 138), facing south.
- **Kit** (`ServerStorage.DalbitBuild`, mirrored in `studio/build/`): Plan
  (generated, with `TARGETS`), Kit, Snapshot, Build (+ Structure, Facade,
  Surfaces, Raft, Furniture, Walls, Core, Stair, Fitout, Props, and the
  Script templates SeatResponse, DoorSwing, StripMotion). README §17.
- **Plan checks:** 0 of 1242 column pairs below 6; walkability (exact
  Euclidean, per seated side) main 102/102, lower 77/77.
- **Gates (phase 4, round 2):** Play-mode pathfinding 179 targets, 7 NoPath,
  all navmesh limits the user accepted (the 6 of phase 3 and the north-rooms
  lane at (74, 198)); every UMBRA seat reached at width 3; built clearances at
  their plan values except predicted and by-design offsets; the three swing
  doors and the strip loop work in Play; an avatar walk of 19 legs
  (SESSION-LOG §18, TOOLING).
- **Frozen:** `Kit.Palette` (with phase 4's approved Oxblood (unused),
  LedWhite, PolishedBlack, TealVelvet, Lacquer, Crystal, Gold and
  EclipseGlass), `Kit.Finish` and the Lighting values (README §7, §9).
- **World mapping:** plan x → world +X, plan y → world −Z, plan z → world +Y,
  plate SW corner at world (0, 0, 0). Lighting Technology Future,
  GeographicLatitude 37.5.
- **Open items** (README §19): lighting (phase 5) and its inputs; the strips'
  music sync; the navmesh limits (cross-floor, main floor, the north-rooms
  lane); the UMBRA aisle exception (radius ≤ 1.5); the deferred nits (pale
  floor joints, with the fix in `docs/patches/lower-floor-underlay.md`;
  hands in the chair arms; UMBRA's Charcoal ceiling between the coffers;
  pale columns in the fog; VIP-table props behind the rail glass); the two
  backups.

## Next steps

The phase order and the review loop are in [`docs/ROADMAP.md`](ROADMAP.md).
The director reviews phase 4 (BA2's report, the snapshots, the mirrors and
the captures); after it passes and the user approves, the README is pushed to
the place, `building.txt` takes the new baseline (7613 / 600961001), BA2
commits after the user saves the place, and the two backups are deleted only
with the user's yes. Phase 5a (context: skyline, own tower, air taxis) runs
in BA1's lane; phase 5b (lighting and sound) follows phase 4, with the
lighting inputs in README §19. The deferred nits wait for the user.

## Rules that bind future work

- **Layout changes go through `plans/render_plan.py` first**: edit it, run it
  (it prints the checks), make both checks pass, re-render the PNG, then build.
  See TOOLING.md for commands.
- **Clearance standard:** primary routes ≥ 12 studs, aisles ≥ 6, furniture and
  room walls ≥ 6 from any column, every seat/room/door/zone reachable. The
  one exception: UMBRA's aisles between seat groups are 3 (README §4, U10).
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
