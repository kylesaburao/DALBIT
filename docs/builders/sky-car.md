# sky-car: the sky car (briefs 68 and 69)

Live state only. TestPlace2 (placeId 72231162201649, port 34873) is sky-car's test place; the director moves it.

## State (2026-11-14)
- Main hold: the director holds main until item 93 lands with `--director` (branch `sky-car-93-stools` 2842d3554,
  rebased on 1382cd908, page commit b73955f53; if main moves first, rerun the sha recipe in BUILDER.md).
- Then, in order: land `sky-car-97-fidelity` (7a16c4b85; rebase over item 98's SkyCarNames edit); hand the released
  MOONLIGHT turn (Towers for 93, the car template for 97) to a `moonlight-writer` from main; then the post-turn Sonnet
  Play in MOONLIGHT (stools face the counter and the bar delivers; the car welded, idle on its pad, colliding, one
  flight with 0 tears; item 98's set-out; item 85's bay checks, REDUCE MOTION, the Holding, pick card, SKIP FAILED and
  RIDE FAILED states); tell the director the moment it passes (the user saves).
- Expected diffs: Towers, Gust detail.23.6.0 only (+3 Seats, 15 parts moved 0.65, 3 leather tops no longer Seats;
  95,554 to 95,557, regenerate expected-Towers.json with `--diff <pre-landing main>`); template, the 13 hull unions'
  CollisionFidelity Default to PreciseConvexDecomposition, counts unchanged (36 unions, 116 parts).

## Live on main (this session)
- Item 95 (one greeting per bubble): d26163152. Items 92, 94, 96 (welded car, idle touchdown, colliding hull):
  f192d03a0. Item 98 (set standers out at Depart): da2ae9d3d; its second clear at Start: 7d958f20f.
- Verified in TestPlace2: tearing gone (0 body deviation over two flights), welded rider, idle touchdown, collisions,
  HUD captures with the FIRST NIGHT pill (docs/sky-car-captures/play92-*.jpg, local), item 97's fidelity (13 precise)
  and the walk-in (doors open, ends block, nothing sealed).

## Brief 69 in flight (worktrees off main; land after the main hold)
- `sky-car-69-assembly` c4c83032e, ready: `SkyCarBuild` Mode {Anchored, Piloted}, `setMode`, `setPilot` (Piloted
  attribute = the pilot's UserId), `riderMass`; mass `Kit.SkyCar.Piloted.Mass` on the hull plus Root; Root massive with
  RootPriority 127 so it stays the assembly root. Lands first.
- `sky-car-69-flight` 59b4b00b8, ready (assembly merged in; lands after assembly): pure `SkyCarFlight`,
  `SkyCarPilotState` (the HUD's API: readout, press, lock, exit with onTooHigh), `SkyCarPilotInput`, `SkyCarPilot`
  (LinearVelocity plus AlignOrientation at the centre of mass), `SkyCarCity` and `SkyCarLimits` (folder attributes),
  `Kit.SkyCar.Flight`. Open: no camera code (SkyCarCamera turns with the car; a chase start belongs there if Play needs
  it); EXIT's B outranks MoonInput's B while the MOON panel is open; runtime.md's module map lacks the new files.
- `sky-car-69-rules` 3d434ead7, ready: `SkyCarPilotRules` (stateless) and `SkyCarPilots` (state, events, effects incl.
  goal effects FirstFlight, RooftopLanding, CarriedFive); Fleet input has `booked`; `Kit.SkyCar.Pilot`.
- `sky-car-69-streets` a9b7b0325, ready: item 15, pedestrians step aside from a moving low car and route round a still
  one (`studio/streets/StreetDodge*`, `Kit.Streets.SkyCarDodge`). README section 23 needs a line when it lands.
- Goals (items 38, 41): mb2's branch `mb2-skygoals` adds `Kit.Profile.SkyCounters`; the glue calls
  `ProfileApi.bump(player, Kit.Profile.SkyCounters[effect.kind], 1)` on every qualifying event.
- Next: the server glue (Opus): summon and arrival (9, 23), landing on flat ground off the roads (14), fleet
  replacement (6), send-away, owner leaves (31), reserve (11), FLY and RIDE prompts (35), step-out (18), fleet steering
  round (17), remotes, goal bumps. Before clearing a pilot the glue writes RestAt to the car's pose and a resting State
  (else it snaps to its pad); a piloted car's legs, doors and glows must follow the flight's landed, low and speed
  readout (item 14's legs fold on landing). Then the screens on Sonnet against the boards (fix the stale Parts KeyCap
  line first), then one TestPlace2 Play with a scripted passenger. Item 24's plate and items 36-37's lamps: a separate
  later turn with its own note.

## Follow-ups
- Known older issue, no work unless the user asks (the user, 2026-11-14: "Yejin always had problems walking"): the
  sky car lobby bartender (Yejin, post SkyCarBartender) gets NoPath from her post; drinks arrive through the
  set-onto-place fallback. Cause (from skycar_pieces.json): her post sits in a slot about 1.7 studs wide between the
  counter's back (x 172.1) and the fridge glass (x 173.84), and the path agent needs 4 (Kit.House.AgentRadius 2). Item 93
  narrowed the stool-to-counter gap from 1.45 to 0.8 studs; neither was ever passable.
- `SkyCarPilotInput` reads PlayerModule's ControlModule for the stick; mb2 found PlayerModule absent in a TestPlace
  Play (2026-11-14). Check it in brief 69's Play; if absent, read the stick another way (mb2's DJ hold uses a
  ContextActionService sink).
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

