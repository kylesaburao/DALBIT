# Monetization director handoff (brief 61; paused 2026-11-11)

The session m1 directed brief 61 (`docs/prompts/61-monetization.md`, items 1 to 58: the user's answers, the work items
and m1's decisions) alongside director-1 (brief 60). The user paused everything on 2026-11-11. This file is the whole
state needed to resume brief 61 in a fresh session: start fresh builders by area (never by the names below, which are
ephemeral) from their area files.

## Areas and area files

| Area | Area file (main) | Owns |
|---|---|---|
| Store, MOON, shop, shifts and roles, DJ decks, front jobs, mesh runtime switch, profile hooks | `docs/builders/mb1.md` (64d6c7173) | `DalbitProfile`, `DalbitWork`, studio/player store and photo pieces, sky and club moment entries, VIP booth hold |
| Retention and goals, NEW IN SHOP, boutique spare anchors, MIX, THE LINE, TABLESIDE GRILL | `docs/builders/mb2.md` (838272326) | `DalbitGoals`, `DalbitMix`, Line and Tableside modules, brief 61's DalbitFood and studio/npc edits |
| Cosmetic meshes (Blender pipeline) | `docs/builders/mb3.md` (ae53ebc85) | `tools/meshes`, `CatalogueMeshes.luau` |

## Live on main (synced to MOONLIGHT by Rojo; nothing Play-tested yet, no test place was open)

- The store: passes, products, MOON packs and gifts, multipliers, moments queue, STORE tab, photo extras, VIP set and the
  premium line (696ed198 and follow-ups). Every Kit.Store id is nil, so Robux rows show unavailable.
- Player shifts with every role's jobs, the 2-minute front guest floor, ranks, TEAM, role locks, the hall and ECLIPSE
  decks with HYPE (3fc0bf73); the coat-rail fix (b04d2f3a); MIX seams (4dd0da09, e725df8d).
- Retention: FIRST NIGHT, GOALS, NIGHTS OUT, set rewards, WITH FRIENDS, INVITE, and the four NEW IN SHOP items
  (37d0a501c).
- TABLESIDE GRILL's offline part (30afb04d9), the GRILL MASTER producer (0d03f9c95), the district_plan.py sold-count and
  catalogue_field fixes (821e513de; DistrictPlan.luau unchanged).
- The mesh runtime switch (53e5e5f0) and CatalogueMeshes for all 57 cosmetics, ids null (3ea3fb607).

## Paused, not merged

- **MIX** (item 52, superseded in design by item 59): `origin/mb2-mix` at b4de46958, WIP; reuse what fits after the redesign. Remaining: the downward rebaseline for its 14 new files, one
  gate run, the which_suites list, the folder check, the merge; then mb1's area switches `FrontJobs.onPad` to
  `MixRules.landed`.
- **Boutique spare anchors** (item 53): `origin/mb2-boutique` c8e30dcef rides director-1's brief 60 District turn (b2's
  train). director-1 tells the monetization director when it is live.

## Next, in order

1. **The user's uploads** (`USER_REQUIRED_ACTIONS.md` "Ready now"): 7 passes, 17 products, 3 animations, 265 mesh files
   in `/Users/kyle/Documents/MOONLIGHT/uploads/cosmetics-*`. Relay the ids: passes and products to Kit.Store, animations
   to the SKY STEP and FLOAT catalogue and DanceBeats entries (mb1's area), mesh ids to `tools/meshes/ids.json` and a
   CatalogueMeshes regeneration (mb3's area; its file says how to rebuild the manifests if the scratchpad is gone).
2. **The player DJ redesign first** (brief 61 item 59, the user after the pause: a CDJ-style mixing tool, not a fixed
   timing game; good mixes are rewarded). Run its design round with the user before building; `origin/mb2-mix` is not
   merged as it is. Then THE LINE runtime and the tableside staff paths (seams agreed between the two areas, THE
   LINE first), then the hall band-log run in TestPlace2 on director-1's loan (HttpEnabled on for that run only).
3. **Item 37** when a test place opens: the icon renders for every pass and product, and one Play run on a fresh Sonnet
   playtest subagent from the checklists in mb1.md and mb2.md (test purchases, a scripted second participant for gifts,
   moments, booths, photo rows, a shift in each role, the decks and MIX, the meshes, the coat rail).
4. Monthly NEW IN SHOP batches (item 46): the monetization director briefs four items a month.
5. At brief close: the answer check table at the end of brief 61 (`docs/ops/briefs.md`).

## Decisions m1 made for the user to overrule (also in brief 61)

Multipliers on play only (halves up; DAILY, VISIT, TEAM count as play; never goals, rank-ups, milestones, packs, gifts);
PolicyService hides Robux gifting where paid trading isn't allowed; paid consumables never refused after the charge;
STAFF use every item and role; the ECLIPSE deck is taken back for events; the REQUEST GRILL chip in its own row;
tableside IdleSeconds 60; the GREAT SETS stats row; MIX pips in the house ring roles; the boutique wordmark plate
narrows to 7 studs and empty spare spots are hidden.

## Traps (learned the hard way)

- `Catalogue.Slots` must stay one statement and StyLua must never run over all of Catalogue.luau or Kit.luau
  (district_plan.py reads them; the regex is now line-break-proof at 821e513de, but keep the rule).
- The club's saved show data hashes 183 input files (NpcNames.luau, StaffLines.luau among them): never edit them.
- Show the user renders by opening them in Preview, once, when a job is fully rendered; one upload request per job.
