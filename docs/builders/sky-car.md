# sky-car: the sky car (briefs 68 and 69)

Live state only. TestPlace2 (placeId 72231162201649, port 34873) is sky-car's test place; the director moves it.

## Pause record (2026-11-18, closeout, session dir5)
- Landed on main this session: 6b4409d5e (item 73 caveats 1+3, brief 75, brief 80, Kit batch C0d/values2/arch/C10/C6c/
  Shops strict), 830139da1 (Context split C6b: ContextOwnTower, ContextJunction and 16 more siblings), 0f29d31e4 (Shops
  split, 13 siblings in SHOPS_MODULES). Plays passed in TestPlace2 for each runtime change. Nothing runs; no helpers.
- C7 (Kit sections into siblings), landed (dir6):
  rebased onto main 20ae7a8ea with the baseline commit dropped (2aa92b6ef retired it) and food's 2a28a715b Kit edits carried
  into KitProfile, KitStore, KitFood and the sections that stayed in Kit.luau. Values dump identical to main (24711 lines),
  kit_fresh 7/7, mock_snapshot 5 same 0 diff, folder check empty, gate ALL PASS (the 24 siblings new, strict, every count
  0), which_suites' 339 suites: 338 pass, prepared_freshness fails as on main (lasers' regen, Kit.LaserEngine). No Play:
  only where values live changed since the e2bb8dbe5 Play.
  - 24 sections moved, Palette layout: values in studio/services/ReplicatedStorage/DalbitShared/Kit<X>.luau, forwarders
    studio/build/Kit<X>.luau over KitForward, PlaceNames entries, SHARED_COPIES in sky_car_assembly.luau,
    studio/gates/kit_modules.txt lists them. 13 factories (`return function() ... end`, `Kit.X = makeX()`) and 11 builders
    (`return function(Kit: Kit, ...)`). Stayed in Kit.luau: ClubLife, Light, Finish, Palette, ShowVenues, Detail,
    SeoulTowerKit, Updraft, parts of Kit.Food (Hand, Tools, SeatTools, Setting) and the sections frozen Python reads.
  - On main (c1c70a6f6). MOONLIGHT turn 2026-11-19 (dir6 release): Building trial diff empty (58559 / 306959542, live
    rows equal building.sums, no swap, stamp unchanged); mb3's cosmetic templates built (44 items, 75 meshes, 57
    SurfaceAppearances, 0 failed). Context not rebuilt (its C7 diff proven empty offline).
- Test budget (boutique.sh) and the quiet grant (ProfileApi.grantPlay's `quiet`) are on main (790f5339c, e98b4253b);
  worktrees k-bbq-roblox-sky-car-budget and -profile may be removed.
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

