# sky-car: the sky car (briefs 68 and 69)

Live state only. TestPlace2 (placeId 72231162201649, port 34873) is sky-car's test place; the director moves it.

## Pause record (2026-11-17, form: pause; session dir4)
- Phase / step: brief 70 item 4 (all cleanups), brief 75 (walk out of a seat) and brief 80 (HEIGHT readout), all mid-flight.
  Nothing written to MOONLIGHT this session except the read-only item 72 Play.
- HEAD: origin/main f32407eed. Every branch below is pushed to origin; no uncommitted work.
- Place: MOONLIGHT untouched (its saved state from dir3 plus Rojo-served scripts). TestPlace2's checkout was moved to
  361bbd95b (sky-car-80-height before its WIP round); no Play run there, nothing written to it, no transient changes.
- Done this session, on main: item 72 accepted (brief 69 item 76); sky-car-70-tidy bef81fe05 (names coverage,
  harness split, Font.new mock); sky-car-70-gates 1071a7ecd (studio/gates and gear_points strict); sky-car-70-values
  27c6d11b0 (StreetProps finish type, LineConfig BarUnits/LiftStuds, Updraft literals, Rain Drop.run/Streak.out/depth);
  C6a b1e6c45db (BuildRoot strict, typed handles); C2 8f72fdd48 (Architecture, Walls, Hall strict; Dining, Snapshot
  literals). seat-fix-armchairs was already on main and live.
- Half done (branches, each in this session's scratchpad sc-<name>; worktrees may be gone, branches are on origin):
  - sky-car-70-train 67cff96c1: C0d, HallPave reads Hall.PaveT (0.1 = 0.1), mock_snapshot 0 diff. Ready; its landing was
    stopped at the pause.
  - sky-car-70-c10 d507fa0c0 (WIP, paused): Build/init split into 14 strict modules (Common, Systems, Sound, Zones*,
    HwaDetail, UmbraParts, PlaceSeats, PropZones*); proven before rebase (mock 0 diff, 78 suites, gate, rave golden SAME).
    After land.sh's rebase the gate failed (Systems analyze 1, Walls' WallFace type); fixed in d507fa0c0, not yet re-proven.
  - sky-car-70-c6c 20c0a0f83: GroundParts helper; District and Shophouse split into strict siblings; mock 0 diff, 54 suites,
    gate pass before main moved. Needs a rebase and re-proof.
  - sky-car-70-shops f8abdb838: Shops strict in place (no split: frozen boutique.py hard-lists Shops); mock 0 diff, 26 suites;
    gate not run. Shops is now about 2,334 lines after StyLua; its split waits for rust's boutique.py port.
  - sky-car-70-arch 47450d311: ArchitectureSpec split (Architecture 835, Spec 342); mock 0 diff; suites and gate not run.
  - sky-car-70-values2 0dbfdd24d: Kit.Atmosphere.Rain.Streak.run and .rate deleted (unread); suites and gate not run.
  - sky-car-70-caveats b2746619c: item 73 caveats 1 and 3 plus brief 75. Probes look past people (SkyCarProbe.ray/block/
    things, client and server); Kit.SkyCar.Bodies groups (Underside incl. the whole shell, the user's "Accept it",
    brief 75 item 5; Interior; Characters; Leaving), SkyCarBodies the one owner, studio/player/BodyGroups.server.luau joins
    players; SkyCarLeavers: leave a seat, Leaving group for LeaveWindow 2 s until clear. 6 suites and gate pass. Unplayed.
  - sky-car-80-height 527888fed (WIP, paused), on top of caveats: 361bbd95b is the tested commit (HEIGHT = Root over
    env.street, clearance line "%d M BELOW" on a probe hit within Screen.ClearanceReach 300, readouts at
    1/Kit.HallGear.StudsPerMetre, SkyCarProbe.missHeight caps a miss by the street; 8 suites and gate pass).
    527888fed moves the clearance onto its own line under HEIGHT (desktop panel and phone pill), per the director;
    its layout tests and gate are unrun.
- Decided this session (in briefs 69/75/80 and from the director): caveat 2 (narrow deck hover) not shipped, known: a
  deck narrower than the legs' stance keeps the car hovering; caveat 4 is the footing's hold over the Guard (one DOWN
  lands); open/sweep/indoors also look past people; ClearanceReach 300 stays (director's call); missHeight also in the
  passenger sampler. R3: steps proven identical by mock_snapshot land as they go, batched in one land.sh; Python stays
  frozen (R1, R2, R4); C8 moves go with their readers, no re-export; Celeb config is quality's; npc-clock gets its
  sections as specs.
- Kit migration map (opus mapper, main 707200be2): C0b, C5 and KitPalette done; C2, C6a done; C0d, C10, C6c in branches.
  Blocked: C3/C4 (Fitout, Furniture, Service, Circulation, Club splits) on rust's circulation_build_test port; C7/C1 (Kit
  siblings) on rust's KIT_MODULES (C0c, rust's) and the Production Kit guard; Shops split on boutique.py's port; C6b and
  the Context split on quality's q70-dupes (then gust's brief 81 rebases on the Context split); S4b, C8 per owner, C9
  last (about 650 diagnostics on a scratch flip). Build/SkyCar requires a runtime folder (SkyCarModel): fold into S4b.
- Sent and awaiting others: npc-clock has the SkyCarBodies.join spec (apply after caveats lands, I was to message it
  then); rust has the port list (KIT_MODULES, circulation_build_test, duplicate_kit_names, seoul_production*, boutique.py)
  and messages on each landing; lasers owns the LaserEngine/LaserTracks moves; quality holds DalbitCeleb/Profile
  (the Profile.server split and CelebRuntime selene error wait for its message); gust lands its Kit values first.
- Waiting on: nothing from the user.
- Resume:
  1. Finish sky-car-80-height: run skycar_pilot_hud_layout/view/state and the gate on 527888fed; then ask the director
     to move TestPlace2 to it, size compare, rebuild TestPlace2's car template, and run one playtest (sonnet) covering
     caveats 1 and 3, brief 75 (every seat, player and fleet car, walk into a parked car's lower side, six leavers) and
     brief 80 (HEIGHT smooth junction to street with streaming, clearance line hit/miss, desktop and phone captures
     for the reviewer); land caveats + height after it passes and message npc-clock.
  2. Rebase and re-prove the cleanup branches (train, c10, c6c, shops, arch, values2: mock_snapshot, which_suites suites,
     gate; rave golden for c10) and land them as one batch through one land.sh.
  3. Continue the Kit map as blockers clear (rust's messages), and the remaining runtime debt (DalbitCeleb, DalbitProfile
     when quality releases them; MixPanelInput and Sky.server splits).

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

