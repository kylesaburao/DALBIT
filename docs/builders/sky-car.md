# sky-car: the sky car (briefs 68 and 69)

Live state only. TestPlace2 (placeId 72231162201649, port 34873) is sky-car's test place; the director moves it.

## State (2026-11-14, session b10)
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
- Items 68 and 69 (fix rounds from the MOONLIGHT Play at c62701365) are on main: the phone UI (23635ae06), the deck
  edge footing (f9f8486da), summon spot, replacement corridor and goal-event queue (6d79f0e0d, f7d0b5f10, 4936c8234),
  the belly rays and chase camera (506030ef4).
- Last Play: session b10's read-only MOONLIGHT Play at f78c3d576 (Sonnet playtest, 2026-11-14; nothing saved). The size
  compare matched (DalbitSkyCar 26 + 51 scripts). PASS: the replacement waits for its whole corridor and pauses
  mid-flight, never pushing the piloted car (item 68); summon on the deck lands 16.9 studs away level with the deck,
  and from the lobby at the nearest open spot outside (item 69); the chase camera sits above and behind the hull
  (hull-local (0, 18.7, 31)); a Guard rail under the hull centre eases the car about 14 studs onto deck (item 69
  follow-up). FAIL (item 68 deck edge): with the front legs over the outer Guard line, the car rests on the Guard's
  Metal top rail (y 36.10, BellyShell touching), legs 2.3 above deck, no ease; at the side Guard it eases 3.1 studs
  then rests on the rail with leg pad LegAL on it. NOT RUN or unproven: the FLY/RIDE stack on screen (arithmetic only:
  FLY UIOffset -51.97, pills 40.2 px, about 11.8 px gap; no capture showed the pills), the camera's occlusion (a) and
  findings (b) and (c), the indoor failure toast with no cooldown, goal delivery (no "too soon" lines, delivery not
  observed), the whole phone layout, the VIP, toast and staff captures. Captures: docs/sky-car-captures/play69b10-*.jpg
  (local). Review (docs/reviews/69-play-b10-captures.md): the pilot
  HUD captures match the Pilot board (panel, padding, rows, LOCK/EXIT pair, EXIT dim up high and live low); no fix.
- Session dir2 (2026-11-14; brief 69 items 70-72, the user's release with no end time), closed at the user's
  shutdown before anything landed. Pushed, unmerged branches (worktrees in session dir2's scratchpad, which may be cleared; check out
  the branches fresh):
  - sky-car-edge 5f1d0fd3d (item 68's deck-edge FAIL; implementer opus): cause, from skycar_pieces.json, is that the
    point rays miss the Guard's 0.4-wide Metal top rail (top 36.10, deck 32.6, 0.3 inside the slab edge) between the
    1.5-wide pads and the three hull-centre points. Fix: SkyCarProbe.footprint (a level downward Blockcast) under each
    pad and under 6 cells tiling the 11 x 27 hull (SkyCarFlight.cells, thirds along, halves across); Leg gains mid;
    the deck is the level nearest Root's surface (ties to more legs); the kept-spot code is gone. Tests replay poses A
    and B, the line, 0.3 and 1.8 past, the corner and the hull-centre rail on the real Guard boxes; 8 suites pass and
    the gate is ALL PASS. Open: with all four pads past the Guard it eases outward (the "away from the others" rule)
    and DOWN keeps descending, so decide whether it should steer back toward deck; ACROSS, ALONG = 2, 3 are literals
    with their reason (rule on Kit); Blockcast's start-overlap miss, hit height and distance cap are from memory, not
    verified; anything under the hull (a player, an NPC, a prop) now holds the car off; Kit.SkyCar.Flight's footing
    comment and item 69's "ray at the hull centre" wording describe the old probe.
  - sky-car-speed 0fb53385b (item 70; implementer sonnet): Kit.SkyCar.Flight.CruiseShare = 1.5, applied once in
    SkyCarLimits.publishCruise (the pilot client is the Cruise attribute's only reader, so the fleet is unchanged; boost
    stays Boost x). Tests and gate pass; no suite covers publishCruise itself.
  - sky-car-plate 0e690ffde (item 64/72): no code yet. The design (Fable pass plus the template implementer's
    corrections and the landing light) is docs/detail-notes/68/item64-design.md; item 72 holds the user's answers.
## Open items (next session)
- First action: merge sky-car-edge and sky-car-speed to main together (items 68 and 70; neither reads the other; no
  studio/build except Kit's runtime-only CruiseShare, which merges with its script). Run the Rojo folder check first.
- Then item 64/72 on sky-car-plate from docs/detail-notes/68/item64-design.md: a template implementer (opus), deciding
  its point 8 (a recommended) first, then a runtime implementer (sonnet): a server Tail attribute (the pilot's bench
  end, written in SkyCarPilotBoard), the clients' lamp, plate and landing-light levels in SkyCarMotion, the plate's Word
  from the Plate attribute and Pilot from the Owner's DisplayName. Then ask the director for the template rebuild turn
  (moonlight-writer, opus).
- Then ONE MOONLIGHT Play (playtest sonnet) for item 71: the edge landings (a cast over the rail reads 36.10; pose A
  eases about 8 or more studs, pose B about 5 or more; the corner and the hull-centre rail; at rest Root Y, a sole Y and
  the BellyShell underside Y; a plain pad landing and an open-ground landing still touch down), both speeds from the
  attribute and Kit (cruise = attribute, boost = Boost x, the fleet's trip time unchanged), and one capture of the plate
  and lamps for the user's acceptance (item 72). Tell the director before the turn and when the Play passes.
- Not rerun from the b10 Play (only if the director adds them): the prompt stack on screen, the indoor failure toast
  with no cooldown, goal delivery, camera (a), findings (b) and (c), the phone 844 x 390 checks and the VIP, toast and
  staff captures. The key caps' 6 vs 8 px side padding (item 66) is to be checked at the next capture.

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

