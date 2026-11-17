# sky-car: the sky car (briefs 68 and 69)

Live state only. TestPlace2 (placeId 72231162201649, port 34873) is sky-car's test place; the director moves it.

## State (2026-11-14, session dir3)
- MOONLIGHT turn turn69-74 (released by the user, brief 69 item 74) swapped the car template and the Towers page
  (moonlight-writer opus; nothing saved, the user saves):
  - the template: 129 to 177 descendants, adding the plates, end lamps and landing light, built dark;
  - Towers: seat-fix's 4 armchair Seats in Gust detail-23-5-0, BuildVersion_Towers 4ba9a42047eb;
  - the sky mask, rebuilt (rows equal skymask.sums);
  - part cap 408,332 of 750,000.
  The next turn's expected diff starts from main 89c317282.
- On main:
  - items 68 and 70 at 39f58a568 (deck-edge footprint casts; player cruise at Kit.SkyCar.Flight.CruiseShare 1.5x);
  - items 64, 72 and 73 plus item 36's landing light at 48ae771fd:
    - SkyCarAdditions;
    - the Tail attribute;
    - SkyCarPose.lampTargets and tailEndOf (the headlights lead an unpiloted flight);
    - the footing eases toward the deck-level side, and open air descends freely;
    - every cast looks past Humanoid models (Kit.SkyCar.Flight.ProbePeople).
  The user's answers are items 72 to 74.
- Play after the turn (playtest sonnet, MOONLIGHT, main 89c317282):
  - PASS: edge poses A (eased 8.8), B (5.9) and the corner; all four pads past the Guard ease back in; mid-deck, roof
    and ground landings; descent past a person (an anchored dummy held the belly up physically); cruise 49.4 and
    boost 98.8, with the fleet trips unchanged; the armchairs face their chairs; no script errors.
  - FAIL, item 72: the lamps, plates and landing light stay dark. Cause (read, not yet fixed): SkyCarMotion (about
    lines 385-389) gates the lamp and plate code on `find(model, PART.Landing.name)`, an instance named
    "LandingLight". The built trim is flat parts named "LandingLight.Lens" and so on, so the gate never passes. The
    offline harness did not catch it.
  - Captures (local, daytime, lamps dark, so not usable for acceptance): docs/sky-car-captures/turn69-74-a-tail-end-day.jpg,
    -b-head-end.jpg and -c-belly-low.jpg.
- The session stopped at the user's usage limit; the director asked for no new fixes.

## Open items (session dir4, 2026-11-16)
- Item 72: the lamp gate fix 1e031c2dc passed its MOONLIGHT Play (brief 69 item 75, playtest sonnet, 2026-11-16):
  head and tail ends with the bench swap, the plate text, the landing light (on at 10 studs, off at 20), dark parked
  empty and on the fleet, the heads lead a send-away; no script errors. An empty parked player car keeps its plate
  lit (lampTargets lights the plate for any player's car). Night capture (local): docs/sky-car-captures/item72-night.jpg,
  the tail end at night with "STAFF" and the pilot name lit on the plate and two red tail lamps. Night is the SkySync Cue "Night", not Lighting.ClockTime.
  DONE: the user accepted item 72 (brief 69 item 76). A player's car keeps its plate lit when parked (item 72's answer).
- seat-fix-armchairs (979f9b607, b8675bb62, f8fc79590) is on main and live in MOONLIGHT since turn69-74.
- Item 73 caveats and the cleanup list below stay unstarted until the user picks them; TestPlace2 is idle.
- Item 73 caveats for later Plays:
  - a deck smaller than the hull keeps the car hovering;
  - physics can rest the car on a person;
  - the server's SkyCarPilotProbe.below (set-down and exit) doesn't look past people;
  - the Play saw two hovers stuck at Y 41-50 after pivots (maybe from the pivot).
- Cleanup:
  - skycar_names doesn't cover the Plates, Lamps or Landing names;
  - sky_car_harness.luau (941 lines) needs a split;
  - the harness's Font.new mock accepts a third argument.
- Worktrees: session dir3's scratchpad sky-car/area (this file); land, plate, plate-rt and plate73 removed (dir4).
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

