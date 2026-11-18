# sky-car: the sky car (briefs 68 and 69)

Live state only. TestPlace2 (placeId 72231162201649, port 34873) is sky-car's test place; the director moves it.

## Live state (2026-11-17, session dir5)
- Landed on main 6b4409d5e (sky-car-70-batch, one land.sh): item 73 caveats 1 and 3, brief 75 (walk out of a seat:
  Kit.SkyCar.Bodies groups, SkyCarBodies the one owner, SkyCarLeavers, studio/player/BodyGroups.server.luau), brief 80
  (HEIGHT over the street, clearance line on its own line, house metre scale, missHeight), and the Kit batch C0d, values2,
  ArchitectureSpec split, C10 (Build/init split into 14 strict modules), C6c (GroundParts; District and Shophouse
  siblings), Shops strict, ShophouseShells typing. Suites 246/0, gate ALL PASS (baseline 925f112b7).
- Play for it (TestPlace2, d509e6437, playtest sonnet): caveats, 75 and 80 PASS; capture review 4/4 PASS. TestPlace2 had to
  have the Seoul Towers section grafted first (its saved DalbitSeoul predated the bays). TestPlace2 is closed.
- The Build modules changed by C0d/C10/arch (mock_snapshot proved identical) wait for an empty-diff MOONLIGHT rebuild,
  which needs the director's release.
- In flight:
  - sky-car-70-shopsplit (worktree k-bbq-roblox-sky-car-shopsplit): Shops split into 13 strict siblings, SHOPS_MODULES
    extended; boutique.sh identical, mock 0 diff, check.sh PASS. Blocked: the frozen studio/context/tests/boutique.py
    suite fails on it; its retirement (boutique.py, its suite entry, the parity test
    the_bundle_is_the_pythons_byte_for_byte) was sent to the director for d2's rust owner. Rebase on that sha and land.
  - sky-car-70-profile 22a807147: ProfileApi.grantPlay(player, id, points, word, quiet: boolean?) for food's brief 74
    PERFECT bites (no toast). It lands after food's brief 74 Play checks it (item sent to food's implementer). The full
    Profile.server split is the next pass (the director, dir5).
- Next pass (fix list): a player-car summon can land overlapping a docked fleet car (probe.open ignores the cars'
  folder); the phone's UP/DOWN/BOOST touch column renders blank under a viewport override with keyboard input; the
  Profile.server split; MixPanelInput and Sky.server splits; C7 when the Production Kit guard lands (d2's rust).
- Kit map blockers as before: C3/C4 on circulation_build_test's port; C7/C1 on KIT_MODULES and the Production guard;
  C6b and the Context split on quality's q70-dupes (gust's brief 81 rebases on the Context split); S4b, C8, C9 last.
- npc-clock has the SkyCarBodies.join spec for NPC bodies (resent this session, after the landing).
- Worktrees live beside the repo: k-bbq-roblox-sky-car-<name> (height, train, c10, c6c, shops, arch, values2, tp2test,
  batch, profile, shopsplit, area); the ones landed may be removed once checked clean.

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

