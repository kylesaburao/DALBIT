# Handoff: start here

This file lets a new session (human or Claude) pick up Moonlight (달빛) with no
memory of the sessions that produced it. Read it first, then open what your
task needs.

New to the project? Start with [`ops/onboarding.md`](ops/onboarding.md).

## What the project is

A Roblox experience: a Korean BBQ restaurant on a two-floor structural "sky
junction" about 600 m up a ~1,200 m Seoul megatall, in the year 2100, with a
"quiet future" tone. Players hang out, do light roleplay, and sit at grill
tables they can order from. The design language is settled and lives in the
place's `Workspace.README`.

## Current state

- **Pending — [apartment blackout curtains](DIRECTOR-HANDOFF.md#apartment-blackout-curtains).**
  Place the blackout curtain **behind the black sheer**, between the sheer and the glass, at every exterior apartment window.

- **Pending — [apartment playback defaults](DIRECTOR-HANDOFF.md#apartment-playback-defaults).**
  The piano and listening room vinyl player should both start on.

- **Open issue — [apartment mirrors](DIRECTOR-HANDOFF.md#apartment-mirrors).**
  The owner reports no visible reflections. Check the player’s view in Play.

- **Open issue — [manual door opening](DIRECTOR-HANDOFF.md#manual-door-opening).**
  The owner reports that doors jump straight to full speed when opened
  with the prompt. They should ease into motion.

- **Open issue — apartment door sounds (Brief 93, item 65).** The owner
  can hear the effects only at maximum OS volume. See the [next Play check](DIRECTOR-HANDOFF.md#apartment-door-audio).

- [Brief 93](prompts/93-residence-detail.md#latest-owner-direction)
  continues with the [residence follow-up](builders/b1.md#residence-follow-up).
  The writer installed all sixteen [focused exchanges](builders/b1.md#installation-and-recovery-for-the-follow-up)
  and the [room and service changes](builders/b1.md#changes-after-the-sixteen-exchanges).
  MOONLIGHT Edit reached 88,143 world snapshot rows with checksum
  858873125 at close. Keep all 35 journals, matched
  floors, installed lighting and pickup removal. The six house lifts
  serve **167 Private Residence 1**. Never repeat the
  [initial installation](detail-notes/93/install.md).
  The first Play and 108 original threshold views predate these changes.
  Check the [game-wide walk-on change](DECISIONS.md) on desktop and
  mobile as well as the apartment's two-sided private door controls.
  The owner confirmed saving and publishing. Play was deferred to a later session.
- [Brief 91](prompts/91-data-centre.md) adds the GUST data centre as a
  Building system. The [builder record](builders/b1.md) tracks the candidate
  and verification. The [passenger checklist](detail-notes/91-lifts-play.md)
  covers 152 NARAE, the local shuttle, stairs and five lounges in TestPlace2.
- What each phase built, the live numbers and the open items: [`STATE.md`](STATE.md). The phase order and each
  phase's status: [`ROADMAP.md`](ROADMAP.md).
- Who holds the place, the test places and the work in flight: [`DIRECTOR-HANDOFF.md`](DIRECTOR-HANDOFF.md) (the
  director) and [`M1-HANDOFF.md`](M1-HANDOFF.md) (the gameplay director). Each builder's area and file:
  [`builders/README.md`](builders/README.md).
- The part cap: [`ops/rules.md`](ops/rules.md) "The part cap".
- Palette and Lighting are frozen: ask the user before changing them.

## How to work

- Your role's entry doc: [`BUILDER.md`](BUILDER.md) or
  [`DIRECTOR.md`](DIRECTOR.md).
- The binding build rules (plan first, clearances, values, materials, players
  may climb, no middle dot): [`ops/rules.md`](ops/rules.md).
- Procedures by topic, each opened when a task needs it:
  [`ops/README.md`](ops/README.md).

## Where everything lives

CLAUDE.md's "Architecture map" lists the code folders, the gates, the plan source and the docs. Beyond it:

| What | Where | Notes |
|---|---|---|
| Plan sheet | [`plans/sky-junction-c3.png`](../plans/sky-junction-c3.png) / `.svg` | Main floor, lower floor, section A–A, legend, key decisions. Regenerate, never hand-edit. |
| Street pieces (5g) | [`studio/context/StreetKit.luau`](../studio/context/StreetKit.luau) | The one constructor of each street piece (lamps, seokdeung, benches, bins, bollards, planters, grates, trees, maples, the street life); sizes from `DistrictPlan.GROUND.street`. README §23. |
| Kit resolver for context builds | [`studio/context/BuildRoot.luau`](../studio/context/BuildRoot.luau) | Names the `DalbitBuild` every context constructor builds with (the one beside its `DalbitContext`, else ServerStorage's), so a fresh tree builds with its own clone ([`ops/build.md`](ops/build.md)). |
| The house maple | [`studio/context/maple_plan.py`](../studio/context/maple_plan.py) | Generates the Korean maple for `skygarden_plan.py` and `district_plan.py` (loaded with runpy); `Context.maple` draws it. |
| Snapshots | [`studio/snapshots/`](../studio/snapshots/) | `building.sums`, `context.sums`, `vertical-slice.sums`, each byte for byte the return of `Snapshot.rows` ([`ops/gates.md`](ops/gates.md)). |
| Phase working notes | [`detail-notes/`](detail-notes/), [`lighting-sound-notes.md`](lighting-sound-notes.md), [`context-notes.md`](context-notes.md), [`structural-lock-notes.md`](structural-lock-notes.md) | Per phase: records (`5c1.md` with every value, `6e.md`, `5d/`), the writers' reports and briefs (`5c1-briefs/`), test tools and data (`5c1-tools/`), surveys (`surveys/`, `layout-survey/`), tools (`tools/`), the Rojo setup (`detail-notes/rojo-setup.md`). Superseded proposals in them are history. |
| Deferred patches | [`patches/`](patches/) | `lower-floor-underlay.md`: the approved dark-underlay fix for the pale floor joints, not applied (README §19). |
| Brand identity (MOONLIGHT: HWA, UMBRA, ECLIPSE) | [`BRAND.md`](BRAND.md) | The user's brand document; how it maps onto the plan is DECISIONS "Brand". |
| 나래 NARAE and the GUST data centre | [Design record](detail-notes/narae-data-centre-design.md) | Future destination. Owner decisions, facility studies, visitor experience and runtime reporting concept. |
| Chronological record to 5c2 | [`SESSION-LOG.md`](SESSION-LOG.md) | Every user request, in order, and what was done; camera positions of the early captures. No longer kept. |
| How the plan evolved | [`PLAN-EVOLUTION.md`](PLAN-EVOLUTION.md) | The five early layout options, C2, C3, and each later revision. |
| Phase dashboard | https://claude.ai/artifact/6bVrYoKWYz5KAkD19gppX6 | Sources and update recipe in [`dashboard/`](dashboard/README.md). |
| Reference photos | [`reference-images/`](../reference-images/) | Below. |
| User's correction screenshots | `feedback-screenshots/` | Crops the user sent when pointing at problems in the plan; local only, gitignored and may be missing. |

### Reference images

| File | Source | Used for |
|---|---|---|
| `concrete-nook.jpg`, `enclosed-room.jpeg`, `kitchen-zone.jpg`, `open-lounge.jpg`, `wall-lounge.jpeg` | Placed in the folder by the user | Interior design language (materials, hidden light, built-in furniture, rafts, hoods) |
| `pan-pacific-orchard-sky-garden.png` | Pasted by the user (Pan Pacific Orchard, Singapore) | The open-air "wind portal" sky garden |
| `transfer-slab-tower-construction.png` | Pasted by the user (tower under construction) | Transfer slabs + massively sized round columns |
| `nightclub-concentric-layout.png` | Pasted by the user ("Concentrics" club map, © 2006 Fabled Environments) | Club organisation: entry sequence, dance floor as the focus. Adapted to square geometry. |
| `umbra-dense-speakeasy.jpg` | Saved from the user's reference | UMBRA's dense speakeasy layout |
