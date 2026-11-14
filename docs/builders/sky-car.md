# sky-car: the sky car (briefs 68 and 69)

Live state only. TestPlace2 (placeId 72231162201649, port 34873) is sky-car's test place; the director moves it.

## State (2026-11-14)
- MOONLIGHT is live with items 93 (stools; Towers Gust detail.23.6.0, 95,557 parts) and 97 (template, 13 precise hull
  unions), from turn turn68-93-97; the post-turn Play passed and the user saved.
- Brief 69's code is all on main (0ac712264): assembly, flight, rules, streets (595d8fbdc); motion, i.e. the fleet
  steer-round (item 17) and a piloted car's legs, doors and glows on every client (item 14) (381b55f8a); the server glue
  and follow-ups, i.e. the remote "SkyCarPilotEvent" (protocol in SkyCarPilotRemotes' header), prompts, summon, take plus
  fly-in replacement, reserve, send-away, owner leaves, item 59, goals, SkyCarCabin and the FlightTime attribute
  (08ff75f7d); the screens (07499c2a8); the staff rows, item 60, plus the toast-stack Pilot claim (0ac712264). The
  user's rulings on the board differences are brief 69 items 60-63.
- Fixes since the first MOONLIGHT Play, all on main: the remote renamed SkyCarPilotEvent (e97ab50a5); the
  replacement waits for a clear pad and FLY/RIDE return after a sink (32ea06462); pilot input without PlayerModule,
  i.e. keys and stick through CAS and touch through Humanoid.MoveDirection (6b2a9f0b4); the reviewer's 17 board
  differences (8dcbc649e, review docs/reviews/69-screens-vs-boards.md, rulings items 65-67); EdgeSlot specs (0bd2d25e3).
- In progress: the last MOONLIGHT Play. At 0bd2d25e3 the size compare and FLY visibility passed. Still to run (a
  locked screen blocked it): flight, the roof wedge (drive out of the covered bay), the replacement, item 59, summon,
  send-away, the staff guard, TOO HIGH with the toast, touch, desktop and phone captures; then the reviewer judges
  the captures against the boards.
- Not started: item 24's tail plate and items 36-37's lamps (a separate later turn with its own note).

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

