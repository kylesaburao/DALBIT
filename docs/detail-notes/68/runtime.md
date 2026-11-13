# Brief 68: the sky car's runtime

sky-car's design for the runtime of brief 68's sky car. The spec is the brief's numbered answers
(`docs/prompts/68-sky-car.md`). The changes it needs in other areas are in `proposals.md`. The two bays' sites and the
route check are in `site-and-route.md`. Geometry (the car, the bays and the lobby) waits for the user to accept the
designs. The runtime finds that geometry by the names below, so the build only has to match those names.

## Where it lives

The runtime takes the directories already mapped for services (`docs/ops/rojo.md`), so it needs no project change:

| Directory | Instance | Holds |
|---|---|---|
| `studio/services/ReplicatedStorage/DalbitSkyCar/` | ReplicatedStorage.DalbitSkyCar | the names and types, the pure modules (path, car machine, pads, poses, rider flow), and the client: motion, camera, sound and HUD |
| `studio/services/ServerScriptService/DalbitSkyCar/` | ServerScriptService.DalbitSkyCar | the server glue: the world scan, the cars' build, the fleet, the remotes, and the trips API for Life |

Each directory has a `tests/` folder beside it; Rojo ignores it. Values live in `Kit.SkyCar`. It is additive and no
constructor reads it, so it lands after the hold clears. Until then the pure modules take their values as arguments.

## Pads (brief 68 items 45, 46)

A pad is an Attachment tagged `Kit.SkyCar.Names.PadTag`. Each bay's build places three: two Home pads and one
Arrival pad (item 46).

| On the pad | Meaning |
|---|---|
| WorldPosition | the touchdown point: the car's floor centre when it sits on the pad |
| WorldCFrame.LookVector, made flat | the pad's out direction toward open sky. A parked car faces it; departures leave along it and arrivals come in against it |
| `Bay` (string) | the bay key; every pad with the same key is one bay |
| `BayName` (string, upper case) | the bay's name in the prompt and the HUD: `MOONLIGHT`, `SKY GARDEN`. All of a bay's pads must agree |
| `Role` | `Home` (a car lives here) or `Arrival` (kept free for visiting cars) |
| `Climb` (number, optional) | the height of the vertical leg above the pad. When missing it is `Kit.SkyCar.Climb`. It is the only per-pad route value; today's pads need none (`site-and-route.md` section 3) |

There is no route table and no build step (item 45): adding a bay means placing three pads. The server reads the pads
once at start (`SkyCarWorld`). With no pad in the place, the runtime stays off and says nothing, as the park lift
does. If some pads are found but a bay is malformed (no Home pad, two Arrival pads, BayNames that disagree), the
runtime warns once naming the bay, and that bay stays off.

## The cars (answers 2, 6, 25 to 30)

- One car per Home pad (answer 2: two per bay). Cars are built at server start into
  `Workspace[Kit.SkyCar.Names.CarFolder]`, as the lifts' cars are into `Workspace.DalbitLifts`. They stand outside
  the Building and outside every `Kit.Seats` root, so no snapshot sees them move and SeatPrompts and NPC seating
  ignore their seats. Each car is a Persistent model, so every client always holds every car.
- The build comes from the accepted car design's part list, through a constructor `SkyCarBuild`. Until the design is
  accepted, a stand-in made of named parts does the job, so the tests and the runtime work against the names alone.
- **The car's names** (in `SkyCarNames.Part`, frozen): `Root` (the PrimaryPart, invisible, at the floor centre facing
  the nose), `Seat1` to `Seat6` (Seats tagged `SeatTag`; 1 to 3 on the left bench and 4 to 6 on the right, answer 21),
  `Belt1` to `Belt6`, `Door1` to `DoorN` (found by name; items 59-62), `Leg1` to `Leg4`, `Nozzle1` to `Nozzle4` (the swivelling vectoring nozzles flush in
  the underside, items 55-56), `Thruster1` and `Thruster2` (the rear cruise thrusters), each nozzle and thruster with
  its `Glow` child (the blue-white exhaust glow, which may hold a Light), `RideAt` (the Attachment carrying the RIDE
  prompt, at the sill) and `ThrustAt` (the thruster sound's emitter). The pad's lights belong to the bay, not the car
  (below).
- **Animated parts are generic.** Every belt, door and leg carries two CFrame attributes relative to
  `Root`: `PoseOff` and `PoseOn`. The client sets each one to `PoseOff:Lerp(PoseOn, p)`, where `p` comes from
  `SkyCarPose` for the car's state and time:
  - a belt is On while its seat holds a rider, with a buckle time `Kit.SkyCar.BeltTime`;
  - a door is On (closed) while the car is Holding, Flying or Returning, and open while Docked, Boarding or Landed
    (items 59-62: the enclosed car's doors close for flight), over `Kit.SkyCar.DoorTime`;
  - the legs are On while the car is within `Kit.SkyCar.LegsBelow` of its pad (answer 29).

  Each nozzle swivels about its `SwivelAxis` attribute by `SkyCarPose.swivel`, signed and up to
  `Kit.SkyCar.SwivelMax`. The swivel follows the path's turn and its acceleration or braking, and is straight down
  in the vertical legs. Each `Glow` takes a level from 0 to 1 from `SkyCarPose.glow` for the nozzles (`GlowIdle`
  while docked, `GlowSwell` at lift-off and touchdown, `GlowCruise` between) and `SkyCarPose.thrust` for the rear
  thrusters (`ThrustIdle`, `ThrustSwell`, `ThrustCruise`). The level sets the glow's transparency and its Light's
  brightness. Only clients animate these, since they are cosmetic; the server's car carries only `Root`'s path.

## The car's states (`SkyCarMachine`, pure)

The states are Docked, Boarding, Holding, Flying, Landed and Returning, each with a typed transition table. The glue
only feeds it events and applies its outputs (`docs/ops/rules.md` "States ... are explicit").

| State | Meaning | Leaves on |
|---|---|---|
| Docked | at a pad, hovering at `Kit.SkyCar.HoverHigh`; it sinks to `HoverLow` while a player is within `BoardReach` (answer 15) | Ride(dest) -> Boarding |
| Boarding | the countdown, `Kit.SkyCar.Countdown` = 5 s (answer 23); seats are free and riders may stand | Go (any seated rider: RIDE NOW), countdown end -> Holding or Flying; everyone stood up -> Docked at home, Landed (its dwell restarted) at an Arrival pad |
| Holding | the destination's Arrival pad is reserved by another car; seats are locked | the pad freed -> Flying |
| Flying | seats locked (answer 11), doors closed, belts on; the path runs from `Start` | the path's end -> Landed |
| Landed | on the destination's Arrival pad; seats unlocked, doors open, belts off; the prompt reads RIDE TO <home bay> | Ride -> Boarding (a ride home); empty for `Kit.SkyCar.Dwell` -> Returning; riders still seated after `Kit.SkyCar.StrandTimeout` are set out on the deck, then Returning |
| Returning | flying home empty (answer 7) on the same path rule, to its own Home pad | the path's end -> Docked |

One rule covers every resting car: Docked on its Home pad, or Landed on an Arrival pad with a timer. A ride home (its
destination is the car's home bay) lands on the car's own Home pad and ends Docked, with no reservation and never
Holding.

A car's own Home pad is never taken, because visitors land only on Arrival pads. The destination's Arrival pad is
reserved when the countdown ends and freed when the visitor leaves it. Players come before NPC trips: an NPC trip
never takes a car while a player is within `BoardReach` of it.

## The path (`SkyCarPath`, pure: item 45, answers 10, 15, 41)

The path takes only the two pads (position, out direction, climb) and `Kit.SkyCar` values. The server and every client evaluate
the same function from the same `Start`, so every player sees the same flight.

1. **Lift:** from `HoverLow` straight up to the climb top `T_A = P_A + Climb_A`, eased.
2. **Glide** (item 58, the user: "Steady descent, about 40°"): the horizontal track is the cubic Bezier `T_A,
   T_A + k F_A, T_B + k F_B, T_B`, where `k = Kit.SkyCar.TangentShare x |T_B - T_A|`, timed on arc length at
   `Kit.SkyCar.Cruise` average speed with a minimum-jerk ease. The height follows the distance flown, not the Bezier:
   a constant descent, eased over the first and last `Kit.SkyCar.EaseShare` of the length. For today's pair that
   gives a steepest descent of 41 to 42 degrees and turns of at most 22 deg/s (`site-and-route.md` 3c). The heading
   follows the track's tangent. The body stays level apart from the bank: the lateral acceleration times `BankGain`,
   capped at `BankMax` (answer 10), with no pitch: it never
   follows the slope or noses down (item 58).
3. **Descent:** straight down from `T_B` to `HoverLow` over pad B, from above (answer 41). The glide always arrives
   along `-F_B`, so the car makes a half turn to its parked heading (`F_B`) on the way down, always to the left.

The API: `SkyCarPath.plan(from, to, cfg) -> Plan`, made once per flight; `SkyCarPath.pose(plan, t) -> (Pose, Motion)`;
`duration(plan)`; and `length(plan)`. Motion holds the phase, the share of it flown, the speed, the turn, the
along-path acceleration and the height, and it drives `SkyCarPose`. Pure means plain numbers: a Pose is a position
plus the look and up vectors as `{x, y, z}` records, and the glue turns it into a CFrame.

**On the server**, a flying car is pivoted to its pose every Heartbeat. A rider's character is welded to an anchored
seat, so it moves with the car on the server too, and streaming follows the rider. **On each client**, the car is
pivoted from the same pose every RenderStepped, so the motion is smooth whatever the replication rate. The flight's
inputs are attributes on the car, set at departure: `From` and `To` (the pads' CFrames), `FromClimb`, `ToClimb` and
`Start` (`workspace:GetServerTimeNow()`). A client therefore never needs the far pad streamed in.

## The rider (`SkyCarRide`, pure, answers 1, 3, 11, 13, 23; item 45)

- **RIDE.** A ProximityPrompt on the car's `RideAt` while the car is Docked, Boarding or Landed and has a free seat.
  Its text is `Kit.SkyCar.Words`, in upper case:
  - with one destination, `RIDE TO SKY GARDEN` or `RIDE TO MOONLIGHT` (answer 13);
  - with several, `RIDE`, and the press opens a pick card listing the destinations (item 45);
  - while Boarding, the countdown's destination, so a newcomer joins that flight;
  - at an Arrival pad, the car's home bay.

  The press seats the player in the free seat nearest them. The server first frees them from any seat they are in.
  The first press starts the countdown, and the RIDE chime plays.
- **Seated.** The HUD shows LEAVING IN N and RIDE NOW, and any seated rider's RIDE NOW goes at once (answer 23).
  The belt buckles as the rider sits. A rider may stand up until the countdown ends.
- **Flying.** The seat is locked: the client turns off Jumping on its own Humanoid and swallows the jump input. If a
  rider still ends up unseated in flight, the server seats them again. The HUD shows the destination and SKIP.
- **SKIP** moves just that rider (answer 1). The server asks the destination to stream around them
  (`Player:RequestStreamAroundAsync`, under pcall with a bounded wait). It then frees them from the seat and moves
  them to a free exit point on the destination's deck, facing the lobby: the deck spot nearest the destination's
  Arrival pad that is clear of every pad's car. The car flies on without them.
- **Landed.** The seats unlock, the belts unbuckle, the doors open and the docking chime plays.
- **The remote.** There is one RemoteEvent, `SkyCarNames.Remote`, with the verbs Pick(bayKey), Go and Skip. The
  server checks each verb against `SkyCarNames.Verb`, rate-limits it per player through `DalbitShared.Limiter`,
  checks that the sender sits in that car (or, for Pick, stands within prompt reach of it), and checks that the bay
  is a destination. It trusts nothing from the client.

## The camera (the user: "rotates and moves with the car's rotation (first person and third person)"; item 48: "Full rotation, bank included")

The camera takes the car's full rotation, its heading, bank and pitch, in first and third person. While the local
Humanoid's `SeatPart` carries `SeatTag`, the client keeps the house camera working in the car's own frame:
- a step bound just before the camera's render step takes the car's rotation at the last frame back off the camera,
  about its focus, so the house camera sees an upright camera;
- the house camera then applies the player's own orbit, zoom and first-person look as usual;
- a step bound just after puts the car's rotation at this frame back on, about the focus.

The player's input therefore stays relative to the car, and the view rolls and pitches with it. Movement needs no help,
since the character rides the car. When the rider stands up or lands, the car's last rotation is taken off once, and
the camera returns to upright as the house camera's own. This is client glue on CFrames; the Play run checks it.

## Sound (answer 37) and lights (answers 16, 34)

- **The thruster sound** follows the style of `Kit.Sound.TaxiHum`: a looping AudioPlayer on the car's `ThrustAt`,
  wired to an emitter. It reuses the TaxiHum takes, the air taxis' drive sound, so the city's flying craft sound
  alike and nothing new is uploaded (this reuse is proposed to dir1). `SkyCarPose.thrustSound` gives its volume and
  pitch, which rise with the glow at lift-off and touchdown.
- **The wind** plays in flight, for riders only, from an existing wind take in `Kit.Sound.Assets`.
- **The chime** plays at RIDE and at docking, from an existing soft chime in `Kit.Sound.Assets`. All of them are
  character sounds under the Mixer's Effects.
- **The door's slide** belongs to the bay's sliding door. Its geometry and its runtime come with the bay design: the
  house's sliding doors, open on approach (answer 14).
- **The pads' edge lights** brighten while a car lands on that pad (answer 34). The bay build tags them; each light
  carries its pad's `Bay` and `Role` plus a `Pad` index. The client sets their brightness from `SkyCarPose.padGlow`
  over the descent.
- **The car's running lights and warm cabin glow** are part of the car's build (answer 16).

## NPC parties and the bay's staff (answers 4, 12, 19, 22, 39)

These go through gust-sky's changes in `proposals.md`:
- (a) the bay desk;
- (b) the posts, and Life's trips through `SkyCarTrips`, whose API is there;
- (c) the updraft's exemption for riders and the deck's stand box;
- (d) the SkyBar tablet place, drinks only (item 47).

`SkyCarTrips` runs NPC trips on the same machine as players' trips: Ride with no countdown, the same path, Landed,
then the car goes home empty.

## Offline tests (`tests/` beside each folder)

Each pure module gets one test, and the test states the failure it catches:
- **path:** the path is continuous in position and heading at every phase seam; it starts and ends on the pads; it
  stays above both climb tops in the glide; it banks toward the turn; reversing the pads reverses the path; and a
  third pad gives a valid path with no table;
- **machine:** every state and event once, from the table;
- **pads:** the bays from pad records; a malformed bay left out with its reason; each car's destinations; the prompt's
  words for one destination and for several; Arrival reservations;
- **pose:** the belts, doors, legs, nozzle swivel and glow levels per state;
- **rider flow:** prompt, countdown, RIDE NOW, the lock, SKIP and landing, with an injected clock.

The glue is checked by one Play run on the main path, once the geometry exists.

## The user's answers since the first draft

- Item 48: the camera takes the full rotation, bank included (above).
- Items 49 to 53: the car is being redrawn as a "Sleek concept car": one smooth body, brass accent lines only, no exposed
  arms (it replaces answer 25's fan arms). The named parts (legs, belts) still apply; only their
  shapes change.
- Items 55 and 56: the fans are replaced by thrusters: four swivelling vectoring nozzles flush in the underside, two
  rear cruise thrusters and a blue-white exhaust glow that brightens at take-off and landing (the car's names, the
  pose and the sound above).
- The HUD (LEAVING IN N, RIDE NOW, SKIP and the destination pick card) goes through `docs/ops/ui-loop.md`, whose
  stages the director started. Meanwhile the rider flow's view model is built and tested offline.
- Items 59 to 62: the car is enclosed, with a roof and side glass, and its doors close for flight; they replace the open
  top and the sill gate. The four lift thrusters are wheel-scale pods in the four wheel positions (still `Nozzle1` to
  `Nozzle4`), plus the two rear cruise thrusters.
