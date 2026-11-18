# sky-car: the sky car (briefs 68 and 69)

Live state only. TestPlace2 (placeId 72231162201649, port 34873) is sky-car's test place; the director moves it.

## Pause record (2026-11-18, closeout, session dir5)
- Landed on main this session: 6b4409d5e (item 73 caveats 1+3, brief 75, brief 80, Kit batch C0d/values2/arch/C10/C6c/
  Shops strict), 830139da1 (Context split C6b: ContextOwnTower, ContextJunction and 16 more siblings), 0f29d31e4 (Shops
  split, 13 siblings in SHOPS_MODULES). Plays passed in TestPlace2 for each runtime change. Nothing runs; no helpers.
- C7 (Kit sections into siblings), branch `sky-car-70-kit` 7a25af806 (worktree k-bbq-roblox-sky-car-kit), pushed.
  - 24 sections moved, Palette layout: values in studio/services/ReplicatedStorage/DalbitShared/Kit<X>.luau, forwarders
    studio/build/Kit<X>.luau over KitForward, PlaceNames entries, SHARED_COPIES in sky_car_assembly.luau. 13 factories
    (`return function() ... end`, `Kit.X = makeX()`) and 11 builders (`return function(Kit: Kit, ...)`, typed; called as
    `local applyX = require(...)` then `applyX(...)`). Stayed in Kit.luau: ClubLife, Light, Finish, Palette, ShowVenues,
    Detail, SeoulTowerKit, Updraft and the sections frozen Python reads as text.
  - Play PASSED on TestPlace2 at e2bb8dbe5 (Kit loads on server and client, MOON and menu panels, a party seated and
    served, a sky car summoned). e2bb8dbe5 fixed a Play-found bug: both Kit copies shared one cached sibling table, which
    Kit froze (test studio/build/tests/kit_fresh.luau evaluates Kit twice over one require cache).
  - 7a25af806 is rebased onto 5f0ed182b only (main's brief 74/76 Food, Npc and Settings edits carried into KitFood,
    KitNpc, KitSettings; values dump identical; kit_fresh passes). The runtime is unchanged since the Play.
- C7 NOW (dir5 closeout, supersedes the steps below where they differ): ready tips 9d89de234 / the director's d34d7e4ea were not pushed; rebase C7 onto main past fdb4f2f81 (food's brief 74 Kit edits move into the matching Kit<Section> siblings) and past the gate change that retires code_quality_baseline.json (drop C7's baseline commit), then kit_fresh, mock_snapshot, folder check, gate and the Kit-reading suites; prepared_freshness fails on main (lasers' regen), ignore it.
- Resume C7:
  1. In k-bbq-roblox-sky-car-kit: `git fetch origin`, rebase (or merge) onto origin/main (S1 is on main at d2b37f142:
     studio/gates/kit_modules.txt is the one Kit file list). Main's commits after 5f0ed182b touch tools/rs only: take main's
     side there. Carry any newer main Kit edit to a moved section into its sibling.
  2. Append these 24 lines to studio/gates/kit_modules.txt after the KitPalette line (DalbitShared value paths, the order
     Kit.luau requires them), commit:
     KitClientGate, KitPlayer, KitVenues, KitEmotes, KitDjScreens, KitPhotoMode, KitSettings, KitProfile, KitStore, KitNpc,
     KitStreets, KitCityScreen, KitGrills, KitVipBooths, KitSwingDoors, KitStadiumDoors, KitLoading, KitEvents,
     KitMoonPanel, KitFood, KitCeleb, KitParty, KitHallGear, KitHallLights (each
     `studio/services/ReplicatedStorage/DalbitShared/<Name>.luau`).
  3. Re-run the values dump (helper script in the old scratchpad may be gone: compare every evaluated Kit path against
     origin/main), kit_fresh and the Rojo folder check; then `python3 studio/gates/mock_snapshot.py --ref origin/main` (5
     same, 0 diff), the which_suites list via run_suites, and `code_quality --check-new`. Send the director the clean tip:
     builder pushes to main are denied; the director pushes with the user's approval. Then the empty-diff MOONLIGHT
     rebuild needs the user's release. If the runtime changed in the rebase, rerun the short Play.
  4. food-tools bumps Kit.Profile.Version 1 -> 2: whichever lands second carries it across (in C7 it lives in KitProfile).
- Test budget, branch `sky-car-budget` 6c87de369 (worktree k-bbq-roblox-sky-car-budget), pushed, not landed: boutique.sh
  14.4 s -> 1.15 s (build_mock_test.luau's opt-in EXTRA.build = false, set by tools/rs/luaubundle/src/mock.rs; check.sh
  PASS). skycar_city 3.96 s and sky_car.luau 4.34 s are under 5 s alone: unchanged. game_skycar_park_walk.rs about 4.9 s
  CPU (6.2-7.1 s wall under load): re-measure on a quiet machine. Resume: rebase, send the director the tip to push.
- sky-car-70-profile 22a807147 (ProfileApi.grantPlay's 5th arg `quiet`): lands after food's brief 74 Play checks it.
- Next pass (parked): a summoned player car can land overlapping a docked fleet car (probe.open ignores the cars'
  folder); the phone touch column renders blank under a viewport override; the Profile.server split; MixPanelInput and
  Sky.server splits; check no sky car piece moves part by part (rules.md "A moving object moves as one unit").
- Worktrees beside the repo: k-bbq-roblox-sky-car-<name>; landed ones (height, train, c10, c6c, shops, arch, values2,
  tp2test, batch, shopsplit, context, area) may be removed once checked clean.

## Open items
- Item 72 is done (accepted, brief 69 item 76). A player's car keeps its plate lit when parked.
- Known, not shipped: a deck narrower than the hull keeps the car hovering (item 73 caveat 2, the director's ruling).

## Live on main (brief 68)
- Items 92-98 are live, and item 97 has been rebuilt in MOONLIGHT.
- Bays page: a bays.js edit needs only `node tools/rs/seoul-facades/oracle/skycar_bays.js
  docs/detail-notes/68/bays/bays.js tools/rs/seoul-facades/data/skycar_pieces.json` (b6, b1ca5c8d2; no sha regeneration).

## Follow-ups
- Known older issue, no work unless the user asks (the user, 2026-11-14: "Yejin always had problems walking"): the
  sky car lobby bartender (Yejin, post SkyCarBartender) gets NoPath from her post; drinks arrive through the
  set-onto-place fallback. Cause (from skycar_pieces.json): her post sits in a slot about 1.7 studs wide between the
  counter's back (x 172.1) and the fridge glass (x 173.84), and the path agent needs 4 (Kit.House.AgentRadius 2). Item 93
  narrowed the stool-to-counter gap from 1.45 to 0.8 studs; neither was ever passable.
- Kit.SkyCar.HoverHigh is unused after item 94. Cut the server's per-frame writes in flight. The server's hover snaps
  at the first park after landing (levels aren't stepped in flight). Stale comments: SkyCarTrips header lines 16-17,
  Kit's SinkTime and BoardReach answer-15 notes. `docs/detail-notes/68/bays/check.js` uses the old stool edge 166.6
  (now 167.25; conservative, passes). Item 98: an NPC set out isn't told it moved (no npc placement API).

## Area

Brief 68 (`docs/prompts/68-sky-car.md`, items 1-90) covers the sky car's fast travel between MOONLIGHT's bay and the
Sky Garden bay on SKY GATE's park:
- the runtime;
- the car (the accepted Lens recipes, item 76);
- the two bays (the accepted bays page, items 77-80, 87, 88);
- the SKY CAR HUD (the accepted boards, item 73; items 82-84);
- the changes the sky car needs in other areas (`proposals.md` (a) to (d));
- brief 68 items 91-98 (the flight-tear fix and the user's MOONLIGHT findings).

Brief 69 (`docs/prompts/69-player-sky-car.md`, items 1-55): player-flown sky cars for VIP and staff. The flight
screens' spec is the accepted boards at `sky-car-69-boards` 78423e104 (item 55).

## Files owned

- `studio/services/ServerScriptService/DalbitSkyCar/` and `studio/services/ReplicatedStorage/DalbitSkyCar/`, with
  their `tests/`;
- `studio/build/Build/SkyCar.luau`, `studio/build/SkyCarRecipes.luau` and `studio/build/tests/sky_car*.luau`;
- `Kit.SkyCar` and `Kit.Palette.ThrusterGlow` (item 60);
- `tools/rs/seoul-facades/src/game/skycar*`, its `tests/game_skycar*.rs` and `data/skycar_pieces.json` (the bays
  package behind the `BAYS` switch; the crate is b6's);
- `docs/detail-notes/68/`;
- maintained until an owner exists: `studio/streets` (item 15's dodge) and `studio/npc/LifeSpeech.luau`'s greeting
  rule (item 95, `StaffLines.greetNear`).

