# Handoff: start here

This file lets a new session (human or Claude) pick up Moonlight (달빛) with no
memory of the sessions that produced it. Read it first, then open what your
task needs.

## What the project is

A Roblox experience: a Korean BBQ restaurant on a two-floor structural "sky
junction" about 600 m up a ~1,200 m Seoul megatall, in the year 2100, with a
"quiet future" tone. Players hang out, do light roleplay, and sit at grill
tables they can order from. The design language is settled and lives in the
place's `Workspace.README`.

## Current state

- Built: the whole shell from a locked, data-driven kit; both floors fitted
  out and detailed (the main floor, HWA's bars, rooms and lounge, the ECLIPSE
  club and the UMBRA speakeasy); the context (a ring of signature towers,
  Moonlight's own tower, air taxis); lighting, zoned sound, the sky's day cycle
  and weather (5d); ECLIPSE's life (16 NPC dancers and Hina the NPC DJ, the
  dance HUD; published). Every linear member meets flush (5j). The ECLIPSE
  dances (brief 18 item 16, branch `dance`, built, not yet on main): ten new moves
  in three sets, every dance at the track's tempo and on its beat, crowd moments,
  Jumpstyle pairs, glowsticks as gear, faster on hard tracks and in events
  (DECISIONS 16-1 to 16-17; [`detail-notes/item16-dances.md`](detail-notes/item16-dances.md)).
- Live since 2026-10-30: 5o (the ground city, the lifts and the Sky Garden;
  in MOONLIGHT from main 5dd9c9e, 147,590 parts of the 250,000 cap), awaiting
  the director's review; and the Sky Garden's lit ceiling art (5g item 1,
  in MOONLIGHT from main c90ee1e; DECISIONS 5g-a to 5g-n, README §27), the place
  at 155,350 parts; and 5g, the ground level's polish (in MOONLIGHT from main
  f5de827; DECISIONS 5g-1 to 5g-25); and the moons' bezel (brief 15 item 35,
  in MOONLIGHT from main 30deb39; DECISIONS mb-1) and the DJ booth's south entry (brief 18 item
  26, in MOONLIGHT from main 989f84a with walk-room-2; DECISIONS hz-1), the place at 194,873 parts.
  Seen in Play (brief 19, builder1, TestPlace): the dance HUD, slider, JOIN, speed sharing, cones and DJ front light pass;
  the beat bounce (it never found an AnimationConstraint Root joint) and the pair's jump rule fixed (DECISIONS b19-p1 to p4).
  Live since 2026-10-31 (brief 19, builder2): the L5 lantern lettered "MOON" over "LIGHT" and the
  lobby directories in two columns sized from their plates, each with its own spot (in MOONLIGHT from
  main 7341094; DECISIONS b19-t1 to t4). Live since 2026-10-31 (brief 21, builder1): HWA lower's decor in
  its empty spots (column wraps with benches, ledges and ink scrolls; the tea alcove; the art screen; the west
  nook with its library; A1's lounge pair) and the glass bar in smoked bronze with a lit brass door portal (in
  MOONLIGHT from main 9367c83 and 7267170; DECISIONS b21-1 to b21-13), the place at 198,521 parts. Live since 2026-10-31 (brief 23, builder4): 6b2's
  celebrity visits, the terrace drinks cart, the lower bars' tablet places, the Sky Garden's 181
  service stop and jeongja, and ECLIPSE's champagne tower (in MOONLIGHT from main cc788f10;
  DECISIONS b23-1 to b23-23; STATE "6b2"). Still to
  come: 6a NPCs, then the gameplay phases. The phase order and each phase's status:
  [`ROADMAP.md`](ROADMAP.md). The place order, who holds the place and the
  live coordination state: [`DIRECTOR-HANDOFF.md`](DIRECTOR-HANDOFF.md),
  "Live state".
- What each phase built, the live snapshot numbers and the open items:
  [`STATE.md`](STATE.md).
- Palette and Lighting are frozen: ask the user before changing them.

## How to work

- Your role's entry doc: [`BUILDER.md`](BUILDER.md) or
  [`DIRECTOR.md`](DIRECTOR.md).
- The binding build rules (plan first, clearances, values, materials, players
  may climb, no middle dot): [`ops/rules.md`](ops/rules.md).
- Procedures by topic, each opened when a task needs it:
  [`ops/README.md`](ops/README.md).

## Where everything lives

| What | Where | Notes |
|---|---|---|
| Design language (canonical, inside the place) | Roblox Studio place **MOONLIGHT**, placeId `104997607967276`, script `Workspace.README` | Disabled, comment-only Script. Read it by section before touching the place (CLAUDE.md: the opening, sections 1 to 4 and 17, and the sections the task touches). |
| Same README, verbatim copy | [`studio/Workspace.README.lua`](../studio/Workspace.README.lua) | Rojo pushes it (through `studio/readme/README.server.lua`, a symlink). |
| Plan coordinates (source of truth) | [`plans/render_plan.py`](../plans/render_plan.py) | Every coordinate, the drawing, and the clearance and walkability checks ([`ops/plan.md`](ops/plan.md)). |
| Plan sheet | [`plans/sky-junction-c3.png`](../plans/sky-junction-c3.png) / `.svg` | Main floor, lower floor, section A–A, legend, key decisions. Regenerate, never hand-edit. |
| Plan data for Studio | [`plans/export_luau.py`](../plans/export_luau.py) → [`studio/build/Plan.luau`](../studio/build/Plan.luau) | Generated mirror of `ServerStorage.DalbitBuild.Plan`. |
| Build kit | [`studio/build/`](../studio/build/) | Mirrors of `ServerStorage.DalbitBuild` ([`ops/build.md`](ops/build.md)). Pushed into the place by Rojo (`default.project.json` at the repo root, [`ops/rojo.md`](ops/rojo.md)). |
| Context kit | [`studio/context/`](../studio/context/) | Mirrors of `ServerStorage.DalbitContext`, `context_plan.py` and `render_elevations.py`. README §16, §20. |
| ECLIPSE life (6e) | [`studio/club/`](../studio/club/), [`studio/anim/`](../studio/anim/) | Runtime scripts outside the Building; the dances' draw and tempo are `ClubDance` and `client/DanceTempo`, the players' side `studio/player/` (`DanceSession`, `client/DancePlay`). Records: [`detail-notes/6e.md`](detail-notes/6e.md), [`detail-notes/item16-dances.md`](detail-notes/item16-dances.md); README §14 "ECLIPSE LIFE". |
| Sound runtime (5d) | [`studio/sound/`](../studio/sound/) | Record: [`detail-notes/5d/`](detail-notes/5d/); README §14. |
| Sky runtime (5d) | [`studio/sky/`](../studio/sky/) | README §9, §13, §15. |
| Lifts runtime (5o) | [`studio/lifts/`](../studio/lifts/) | `Lifts`, `Dispatch`, `LiftBuild`, `LiftServer`, `LiftClient` and `Rumble`; offline tests in `tests/`. Values in `Kit.Lifts`. Design: [`detail-notes/5o/lifts.md`](detail-notes/5o/lifts.md); README §22, §25. |
| Ground district and Sky Garden (5o, 5g) | [`studio/context/`](../studio/context/) | `district_plan.py` → `DistrictPlan.luau` and `skygarden_plan.py` → `SkyGardenPlan.luau` (sources of truth with their checks, [`ops/plan.md`](ops/plan.md)), their constructors and `Build5o` ([`ops/build.md`](ops/build.md)); offline tests in `tests/`. README §23, §24; its lit ceiling art (5g): `SkyCeilingPlan` generated by `skyceiling_plan.py`, `SkyCeiling` and the client template `SkyCeilingGlow`, values in `Kit.SkyArt`, README §27; the place steps: [`detail-notes/5o/place-runbook.md`](detail-notes/5o/place-runbook.md). |
| Street pieces (5g) | [`studio/context/StreetKit.luau`](../studio/context/StreetKit.luau) | The one constructor of each street piece (lamps, seokdeung, benches, bins, bollards, planters, grates, trees, maples, the street life); sizes from `DistrictPlan.GROUND.street`. README §23. |
| Kit resolver for context builds | [`studio/context/BuildRoot.luau`](../studio/context/BuildRoot.luau) | Names the `DalbitBuild` every context constructor builds with (the one beside its `DalbitContext`, else ServerStorage's), so a fresh tree builds with its own clone ([`ops/build.md`](ops/build.md)). |
| The house maple | [`studio/context/maple_plan.py`](../studio/context/maple_plan.py) | Generates the Korean maple for `skygarden_plan.py` and `district_plan.py` (loaded with runpy); `Context.maple` draws it. |
| Gate scripts | [`studio/gates/`](../studio/gates/) | Pathfinding, clearances, locks, joints; offline tests in `tests/` ([`ops/gates.md`](ops/gates.md)). |
| Snapshots | [`studio/snapshots/`](../studio/snapshots/) | `building.sums`, `context.sums`, `vertical-slice.sums`, each byte for byte the return of `Snapshot.rows` ([`ops/gates.md`](ops/gates.md)). |
| Captures | `docs/*-captures/` | Per phase, local only: capture images are gitignored and may be missing ([`ops/captures.md`](ops/captures.md)). |
| Phase working notes | [`detail-notes/`](detail-notes/), [`lighting-sound-notes.md`](lighting-sound-notes.md), [`context-notes.md`](context-notes.md), [`structural-lock-notes.md`](structural-lock-notes.md) | Per phase: records (`5c1.md` with every value, `6e.md`, `5d/`), the writers' reports and briefs (`5c1-briefs/`), test tools and data (`5c1-tools/`), surveys (`surveys/`, `layout-survey/`), tools (`tools/`), the Rojo setup (`detail-notes/rojo-setup.md`). Superseded proposals in them are history. |
| Phase prompts and the director | [`prompts/`](prompts/), [`DIRECTOR.md`](DIRECTOR.md), [`DIRECTOR-HANDOFF.md`](DIRECTOR-HANDOFF.md) | The director's brief for each phase, its role and its live state. |
| Plan reviews | [`reviews/`](reviews/) | The first Fable review ([`reviews/2026-10-27-fable-plan-review.md`](reviews/2026-10-27-fable-plan-review.md), verbatim findings and how each was fixed) and the re-review (READY WITH FIXES, resolved in phase 2). |
| Deferred patches | [`patches/`](patches/) | `lower-floor-underlay.md`: the approved dark-underlay fix for the pale floor joints, not applied (README §19). |
| Roadmap | [`ROADMAP.md`](ROADMAP.md) | The phases and the director review loop. |
| Brand identity (MOONLIGHT: HWA, UMBRA, ECLIPSE) | [`BRAND.md`](BRAND.md) | The user's brand document; how it maps onto the plan is DECISIONS "Brand". |
| Every decision with its answer | [`DECISIONS.md`](DECISIONS.md) | Every interview round and correction, with what superseded what. |
| Chronological record to 5c2 | [`SESSION-LOG.md`](SESSION-LOG.md) | Every user request, in order, and what was done; camera positions of the early captures. No longer kept. |
| How the plan evolved | [`PLAN-EVOLUTION.md`](PLAN-EVOLUTION.md) | The five early layout options, C2, C3, and each later revision. |
| Tools and commands | [`ops/README.md`](ops/README.md) | Topic docs; [`TOOLING.md`](TOOLING.md) maps its old sections to them. |
| Phase dashboard | https://claude.ai/artifact/6bVrYoKWYz5KAkD19gppX6 | Sources and update recipe in [`dashboard/`](dashboard/README.md). |
| Reference photos | [`reference-images/`](../reference-images/) | Below. |
| User's correction screenshots | `feedback-screenshots/` | Crops the user sent when pointing at problems in the plan; local only, gitignored and may be missing. |
| Agent instructions | [`CLAUDE.md`](../CLAUDE.md) | Loaded automatically by Claude Code in this folder. |

### Reference images

| File | Source | Used for |
|---|---|---|
| `concrete-nook.jpg`, `enclosed-room.jpeg`, `kitchen-zone.jpg`, `open-lounge.jpg`, `wall-lounge.jpeg` | Placed in the folder by the user | Interior design language (materials, hidden light, built-in furniture, rafts, hoods) |
| `pan-pacific-orchard-sky-garden.png` | Pasted by the user (Pan Pacific Orchard, Singapore) | The open-air "wind portal" sky garden |
| `transfer-slab-tower-construction.png` | Pasted by the user (tower under construction) | Transfer slabs + massively sized round columns |
| `nightclub-concentric-layout.png` | Pasted by the user ("Concentrics" club map, © 2006 Fabled Environments) | Club organisation: entry sequence, dance floor as the focus. Adapted to square geometry. |
| `umbra-dense-speakeasy.jpg` | Saved from the user's reference | UMBRA's dense speakeasy layout |
