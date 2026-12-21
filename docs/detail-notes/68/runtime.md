# Brief 68: the sky car's runtime

sky-car's design for the runtime of brief 68's sky car. The spec is the brief's numbered answers
(`docs/prompts/68-sky-car.md`). The changes it needs in other areas are in `proposals.md`. The two bays' sites and the
route check are in `site-and-route.md`. Geometry (the car, the bays and the lobby) waits for the user to accept the
designs. The runtime finds that geometry by the names below, so the build only has to match those names. Each module's
header comment is its contract; this note is the map.

## Where it lives

The runtime takes the directories already mapped for services (`docs/ops/rojo.md`), so it needs no project change:

| Directory | Instance | Holds |
|---|---|---|
| `studio/services/ReplicatedStorage/DalbitSkyCar/` | ReplicatedStorage.DalbitSkyCar | the names and types, the pure modules and the client |
| `studio/services/ServerScriptService/DalbitSkyCar/` | ServerScriptService.DalbitSkyCar | the server glue and its pure parts |

ReplicatedStorage.DalbitSkyCar:
- names and types: `SkyCarNames` (every name the sky car owns), `SkyCarTypes` (the shared records and `Config`);
- pure (no Roblox API, tested offline): `SkyCarVec` (vector helpers), `SkyCarPath` (the flight), `SkyCarMachine` (a
  car's states), `SkyCarPads` (bays, destinations, reservations, exit spots), `SkyCarPose` (the cosmetic levels),
  `SkyCarRide` (the rider flow, the prompt, the HUD's view and the remote's check), `SkyCarDests` (the Dests
  attribute's reading), `SkyCarCameraMath` (the camera's rotation), `SkyCarHudModel` (the HUD's model),
  `SkyCarRiderLock` (the rider's two holds, one exit path), `SkyCarRig` (the rigs' point maths: a turn, a slide, a
  gas strut's span);
- client glue: `SkyCarClient.client` (the wiring, RunContext Client by its meta file), `SkyCarMotion` (a car's pose
  and moving parts), `SkyCarCamera` (the camera in the car's frame), `SkyCarSound` (thruster loop, chime, wind),
  `SkyCarPadLights` (the pads' edge lights), `SkyCarHudState` (the client's one HUD model, owned by SkyCarClient).

ServerScriptService.DalbitSkyCar:
- `SkyCar.server` (the wiring), `SkyCarWorld` (the pads read once), `SkyCarModel` (the tests' stand-in part list and the recipe frame map),
  `SkyCarBuild` (clones ServerStorage.DalbitSkyCarTemplate per Home pad; the template is built at edit time by
  ServerStorage.DalbitBuild.Build.SkyCar from SkyCarRecipes), `SkyCarCar` (a car's record, the fleet's shared state and the seat guard),
  `SkyCarFleet` (the machines, the flights, the hover and the car attributes), `SkyCarRiders` (the RIDE prompt, the
  seats and each player's rider flow), `SkyCarRemotes` (the remote and its handler), `SkyCarTrips` (the NPC trips' API
  for Life);
- pure: `SkyCarSpots` (the rest pose, the seat a press takes, the RIDE prompt's reach, the free exit spot, an NPC's board
  point, the Dests text).

Brief 69's player-flown car, each module's header its contract:
- ReplicatedStorage.DalbitSkyCar, pure: `SkyCarFlight` (one step from the pilot's input and the car's state to the
  drive's targets, every number from `Kit.SkyCar.Flight`), `SkyCarPilotState` (the pilot's one shared client state:
  the readout and the flight's edges, owned by SkyCarPilot), `SkyCarPilotRules` (the stateless checks: who may fly,
  the plate, the prompts, seats, stepping out, the send-away kind, the MOON menu's VIP section), `SkyCarPilots` (the
  player cars' state machine: owners, states, reserve timers and summons, events in and effects out);
- ReplicatedStorage.DalbitSkyCar, client glue: `SkyCarPilotInput` (the pilot's controls read into SkyCarFlight's
  input each frame while piloting), `SkyCarPilot` (the flight on the pilot's own client: runs SkyCarFlight and sets
  the drive on Root);
- ServerScriptService.DalbitSkyCar: `SkyCarCity` (pure: the built city's footprints and tops from the context's
  plans), `SkyCarLimits` (the ceiling, the city's edge, the street height and the fleet's cruise speed, published on
  the cars' folder once at server start).
- the player cars' server glue, one line each (each header its contract; `SkyCarPilotServer` wires the rest):
  - `SkyCarPilotNames` (ReplicatedStorage, pure): the pilot remote, its verbs, replies, reasons, the car attributes and
    the prompts' names, so no module writes one as a literal;
  - `SkyCarPilotCheck` (pure): the remote's requests read into typed values or refused, and the server's own truth
    about a car that the pilot's reports are checked against;
  - `SkyCarPilotEffects` (pure): one event fired, its effects applied in the machine's order, and the follow-up events
    queued until the list is done;
  - `SkyCarPilotPlace` (pure): the spots a summoned car may settle on, the sky point, the pilot's and passengers' seats,
    the exit spots, and the config a scripted move is planned with (`moveConfig`);
  - `SkyCarPilotCars`: the player cars' shared state, each car's record and the glue context's type;
  - `SkyCarPilotProbe`: the questions to the world (ground, ceiling, low, open spots), answered from the server's physics;
  - `SkyCarPilotFlights`: a player car's rest and its scripted flights (drop-in, set-down, sink, fly-off) as ordinary
    SkyCarPath flights written in the attributes clients pose from, with the move's own FlightTime;
  - `SkyCarPilotSeats`: the FLY and RIDE prompts, each seat's occupancy and the one seating rule;
  - `SkyCarPilotBoard`: the FLY and RIDE presses, the pilot's seat, each seat's change and the pilot's EXIT;
  - `SkyCarPilotApply`: SkyCarPilots' effects applied in the world (spawn, adopt, set-down, sink, fly-off, locks, goals);
  - `SkyCarPilotRemotes`: the one pilot RemoteEvent, its handler, per-player limits and replies;
  - `SkyCarPilotServer`: the wiring: the shared state, the glue context, the remote's verbs, the tick and the players'
    comings and goings;
  - `SkyCarPilotLink.client` (ReplicatedStorage): the pilot's link to the server on each client (LOCK, EXIT, flew and
    touchdown to the remote; FLY shown only to those who may fly);
  - `SkyCarCabin` (shared by the fleet's departures and the player cars' moves): sets out whoever stands in a car's cabin
    onto the exit spots.
- the streets (`studio/streets/`, ServerScriptService.DalbitStreets; item 15): `StreetDodge` (pure: which street
  bodies step aside from a low moving sky car and where to, and the way round a still one, by
  `Kit.Streets.SkyCarDodge`), `StreetDodgePass` (the Streets script's glue that reads the cars each tick and sets
  each body's order).

Each directory has a `tests/` folder beside it; Rojo ignores it. Values live in `Kit.SkyCar`; no Build or context
constructor reads it. The pure modules take it whole as their `cfg` (typed `SkyCarTypes.Config`) and read every value
from it by name; none requires Kit, so the offline tests load the real Kit as source and pass `Kit.SkyCar` in.

## Pads (brief 68 items 45, 46)

A pad is an Attachment tagged `Kit.SkyCar.Names.PadTag`. Each bay's build places three: two Home pads and one
Arrival pad (item 46).

| On the pad | Meaning |
|---|---|
| WorldPosition | the touchdown point: the car's Root (its ground under its centre, the leg pads' soles) when it sits on the pad |
| WorldCFrame.LookVector, made flat | the pad's out direction toward open sky. A parked car faces it; departures leave along it and arrivals come in against it |
| `Bay` (string, `Kit.SkyCar.Names.BayAttribute`) | the bay key; every pad with the same key is one bay |
| `BayName` (string, upper case, `SkyCarNames.Attr.BayName`) | the bay's name in the prompt and the HUD: `MOONLIGHT`, `SKY GARDEN`. All of a bay's pads must agree |
| `Role` (`Kit.SkyCar.Names.RoleAttribute`) | `Home` (a car lives here) or `Arrival` (kept free for visiting cars) |
| `Climb` (number, optional, `SkyCarNames.Attr.Climb`) | the height of the vertical leg above the pad. When missing it is `Kit.SkyCar.Climb`. It is the only per-pad route value; today's pads need none (`site-and-route.md` section 3) |

There is no route table and no build step (item 45): adding a bay means placing three pads. The server reads the pads
once at start (`SkyCarWorld`). With no pad in the place, the runtime stays off and says nothing, as the park lift
does. If some pads are found but a bay is malformed (no Home pad, two Arrival pads, BayNames that disagree), the
runtime warns once naming the bay, and that bay stays off.

**The pads' edge lights** (answer 34) belong to the bay. The bay build must tag each with `Kit.SkyCar.PadLightTag`:
a Light carrying its pad's `Bay` and `Role` (the attribute names above) and a `Pad` index (`SkyCarNames.Attr.Pad`), so
`SkyCarPadLights` groups the lights by pad. A light's built Brightness is its rest; a landing brightens its pad's
lights up to `Kit.SkyCar.PadLightPeak` times that. A tagged instance that is no Light is left out, warned once.

## The cars (answers 2, 6, 25 to 30)

- One car per Home pad (answer 2: two per bay), named `Kit.SkyCar.CarName` and its number. Cars are placed at server
  start into `Workspace[Kit.SkyCar.Names.CarFolder]`, as the lifts' cars are into `Workspace.DalbitLifts`. They stand
  outside the Building and outside every `Kit.Seats` root, so no snapshot sees them move and SeatPrompts and NPC
  seating ignore their seats. Each car is a Persistent model, so every client always holds every car.
- Each car is a clone of the car's template. The constructor `Build/SkyCar` (ServerStorage.DalbitBuild.Build.SkyCar)
  builds the accepted Lens car from its recipes (brief 68 item 76, `sky-car-lens-recipes.json`, which
  `SkyCarRecipes` carries verbatim) at edit time into `ServerStorage[Kit.SkyCar.Names.Template]`, each element
  stamped with its `Fingerprint`. At server start `SkyCarWorld` finds it (`SkyCarBuild.template`; the sky car stays
  off, warned, when it is missing or `SkyCarBuild.missing` names a part it lacks) and `SkyCarBuild.car` clones it per
  Home pad, pivoted on its Root to the pad's rest. `SkyCarModel` keeps the recipes-to-Root map, the sign rule's
  `turnFromRecipe` and a stand-in part list of boxes named, placed and rigged with the recipes' numbers, which the
  offline tests use; `studio/build/tests/sky_car.luau` checks that the template passes `SkyCarModel.missing` and
  carries the stand-in's rig values.
- **The car is one assembly** (item 92). The template's parts are all anchored and unjoined; at spawn
  `SkyCarBuild.assemble` (in `SkyCarBuild.car`, after the clone and before the pivot and the parent, so the joints
  take the template's pose) joins the clone on `Root`, its joints in the car's Folder `SkyCarNames.Joint.Folder`:
  - every body part (the shell, the seats and their pieces, the cruise thrusters) on a `Weld` from `Root`, C0 its built
    pose in Root's frame (a Weld rather than a WeldConstraint, so the offset is the C0 written, never one captured
    when the constraint becomes active);
  - each rig's parts welded to one base part of the rig, and the base on a Motor6D from `Root` named
    `SkyCarNames.joint(rig)`: C0 `CFrame.new(RigPoint)` for a hinge or swivel (the identity for a slide), C1 set so the
    built pose holds at that C0;
  - each door's gas strut on its own Motor6D from `Root`, `SkyCarNames.joint(strut)`, C0 its built pose;
  - every part but `Root` unanchored, and `Root` anchored by the mode (below). Seats stay Seats, and a rider's
    SeatWeld joins the assembly.
  - the collision hull collides (item 96: "the car bodies are no-collide. They should be collidable"):
    `SkyCarNames.Hull`, the one list of its pieces by recipe name (the belly shell with its tub, sills and fairings, the
    glass dome, its spine and hoops, the cabin floor, each door's panel and glass, each pod's and cruise thruster's
    nozzle, each leg's strut and pad), read by `SkyCarBuild.hull`. The trim (lines, lights, glows, hinges, gas
    struts, belts, stitching, rails, the console and benches) keeps the template's no-collide finish, and the Seats are
    solid as built. A seated rider is in the car's assembly, so it never collides with its own car. The template's
    build (`Build/SkyCar`) makes each union of the same list with `CollisionFidelity` PreciseConvexDecomposition
    (item 97: "ensure the collision hitbox matches the actual final union shape"), passed to the CSG calls that make
    it, since a union keeps the fidelity it was made with and a later write to the property does not stick; the
    other unions are made with Default, and the plain parts collide as their own shapes.
  - the hull and `Root` carry the car's whole mass, `Kit.SkyCar.Piloted.Mass` (brief 69 item 92's note): each has
    mass, at one `CustomPhysicalProperties` density (`SkyCarMass.density`: the mass over their volumes, each its
    `Mass` over its `CurrentPhysicalProperties.Density`; friction and elasticity kept; a density outside the engine's
    range is warned). `Root`'s small box takes a negligible share. Every other part is `Massless`. `Root` is the
    assembly's root part in both modes: its `RootPriority` is the engine's ceiling, and the engine picks, after an
    anchored part, a massive part with the highest `RootPriority`, so a hull piece in a rig (a door panel, nozzle or
    leg pad) never becomes the root and a client's rig C0 write moves the rig, not the body. The car's mass and centre
    of mass are `Root.AssemblyMass` and `Root.AssemblyCenterOfMass`; the centre shifts a little as those rigs move.
    The mass is the same in both modes.

  So the server moves `Root` and the welded assembly follows it rigidly, and no client draws the body split from
  `Root` by a partial update. Whether the server's `Model:PivotTo` also sends every other part's CFrame is for Play
  to confirm; the car holds together either way.
- **The modes** (`SkyCarBuild.Mode`). `Anchored` is the sky car's: `Root` anchored, moved by the server on its exact
  path. `Piloted` is brief 69's player-flown car: the same assembly with nothing anchored, moved by physics, its
  network owner the pilot.
  - `SkyCarBuild.setMode(built, mode)` switches a built car (brief 69 item 5: a parked, empty fleet car taken) in its
    current pose: it sets `Root.Anchored` and zeroes `Root`'s assembly velocities, so the car starts or stops at rest,
    and going to `Anchored` first hands the car back to the server. The joints and the mass stay as built. A car whose
    pilot leaves is held where it is by `setMode(built, Anchored)`; clearing the pilot alone leaves it unanchored.
  - `SkyCarBuild.setPilot(built, player?)` sets `Root:SetNetworkOwner(player)` (nil for the server) and the car's
    `Piloted` attribute (`SkyCarNames.Attr.Piloted`) to the pilot's UserId, removed for nil. Every client leaves a car
    with `Piloted` to physics (no Root write), and the pilot's client finds its car by its own UserId, since a client
    can't read network ownership. It needs `Piloted` mode and the car in Workspace (`Root:CanSetNetworkOwnership`);
    otherwise it warns and sets no owner. It may be called again with the same pilot, for when a rider joins.
  - **Riders' mass.** A seated character joins the assembly by its SeatWeld, so its mass would add to the car's and
    tip it toward the rider's seat. `SkyCarBuild.riderMass(character, seated)` makes a seated rider's parts `Massless`
    and marks each it changed (`SkyCarNames.Attr.RiderMassless`); on leaving it gives exactly those their mass back,
    so a part massless before (an accessory's handle) stays so. With it called on each seat's `Occupant` change, the
    car's assembly mass is `Kit.SkyCar.Piloted.Mass` whoever rides, and the flight needs no rider compensation. The
    piloted car's seat glue calls it.
- **The car's names** are the recipes' (`SkyCarNames.Part`, frozen; every other module reads them from there):
  - `Root`, the PrimaryPart, an invisible helper on the car's ground under its centre (the leg pads' soles), facing
    its +look end; the car has no front (item 70), so either end may lead. `ThrustAt`, the thruster sound's
    Attachment in `Root`.
  - `Part.Seats`: `SeatA1` to `SeatA3` (bench A, at CruiseA's end) then `SeatB1` to `SeatB3`, Seats tagged
    `Kit.SkyCar.Names.SeatTag`, the benches facing each other (answer 21); each with its `.Belt` and `.Buckle`. The
    Seat is invisible, on its recipe union's first block, and holds that union as its `.Shell` (the leather the rider
    sees). A seat's index in this list is its index everywhere in the runtime.
  - `Part.Doors`: `Door1` and `Door2`, hinge rigs (items 59-62), each with its boarding point outside it,
    `Door1.RideAt` and `Door2.RideAt` (the RIDE prompts and the chime), its lower `Door1.Panel` (in the rig) and its two
    gas struts, `Door1.StrutA` and `Door1.StrutB`, outside the rig.
  - `Part.Pods`: `PodAL`, `PodAR`, `PodBL`, `PodBR`, swivel rigs (the lift thrusters, items 55-56, 62 and 76), each
    with its `.Nozzle` (the swivelling ball), `.Glow` (the blue-white exhaust glow, which may hold a Light) and `.Line`.
  - `Part.Legs`: `LegAL`, `LegAR`, `LegBL`, `LegBR`, slide rigs (answer 29), each with its `.Pad` and `.Strut`.
  - `Part.Cruise`: `CruiseA` and `CruiseB`, the cruise thrusters, one at each end, each with its `.Nozzle`, `.Glow`
    and `.Line`. CruiseA sits at the recipes' +x, the +look end (lead +1 by `SkyCarNames.thrusterEnd`), CruiseB at
    the -look end.

  How a name maps to instances: a recipe name `Group.Piece` is the instance's whole Name, dot included
  (`SkyCarNames.piece`), so every name is unique in a car and is found anywhere in it by that Name. A rig is a Model
  named `Group`, a child of the car, holding exactly the pieces whose recipe `rig` is that rig and carrying its rig
  attributes; a piece with the prefix and no rig (the doors' gas struts, `Door1.StrutA`) stands outside it. A seat is
  the Seat named `Group`, holding its pieces. The boarding points are Attachments in `Root`. The pad's lights belong
  to the bay, not the car (above).

  **Root's frame** is the recipes' turned a quarter about up (`SkyCarModel.fromRecipe`, which the car build applies
  too): Root faces the recipes' +x, its right is their +z (Door1's side), its up is theirs and its origin is their
  `ground` under the centre, so a recipes' point (x, y, z) is (z, y - ground, -x) in Root's frame and a direction
  (x, y, z) is (z, y, -x).
- **Animated parts are rigs.** The car build writes each rig's values from the recipes as attributes on its Model, in
  Root's frame (`SkyCarNames.Attr`): a hinge (the doors) `RigPoint`, `RigAxis` and `RigOpenDeg`; a swivel (the pods)
  `RigPoint`, `RigAxis` and `RigRangeDeg`; a slide (the legs) `RigAxis` and `RigTravel`. The runtime reads them from
  the model and never reads the recipes. **The sign rule** (`SkyCarNames`' header, one rule for every rig):
  `RigOpenDeg` and `RigRangeDeg` are the right-handed turns the motion applies about `RigAxis` (as
  `CFrame.fromAxisAngle`), as they are. The accepted artifact poses a hinge by -openDeg and a swivel by -rangeDeg times
  its share about the recipe's axis, so the car build writes -openDeg and -rangeDeg (`SkyCarModel.turnFromRecipe`,
  after `SkyCarModel.fromRecipe`'s axis map): Door1's +72 opens up and out. A slide moves +travel along its axis, so
  the legs go up in flight. A rig's level from `SkyCarPose` is 0 at its built pose (the recipes build the doors shut
  and the legs down), and the client (`SkyCarMotion`) moves the rig by its Motor6D: C0 is the joint's built C0 (read
  from the joint when the car is first tracked; the server never changes it) times the level's turn about `RigAxis`
  or slide along it, written only when the level changes. C0 rather than Transform: it is the joint's own pose,
  nothing resets it, and it is what the server's joint holds. A car missing a rig's joint is warned once and that rig
  stays put:
  - a door turns about its hinge (`RigPoint`, `RigAxis`) by `doorOpen` x `RigOpenDeg`: open while
    Docked, Boarding or Landed, shut while the seats are locked (Holding, Flying and Returning; item 59), over
    `Kit.SkyCar.DoorTime`;
  - each door's gas strut runs from its fixed end `StrutFrom` (a Vector3 in Root's frame) to its door end `StrutTo` (in
    Root's frame at the door's level 0, turned with the door), as the recipe's `strut: { a, b, door }` says: re-sized
    (its length along X) and re-aimed between them (`SkyCarRig.span`, its joint's C0) only when its door's level
    differs from the one it was last aimed at (once when the car is first seen, then each frame the door moves), never
    on a parked car;
  - a pod's nozzle swivels about its `RigPoint` and `RigAxis` by its signed `swivels[i]` (-1 to 1) x `RigRangeDeg`
    (`SkyCarPose` divides the lean by the signed range, so the turn leans the same way whichever sign the build wrote).
    In the glide the exhaust leans against the car's turn and its acceleration or braking, whichever end leads (the
    sign comes from the path's `lead`), `Kit.SkyCar.SwivelGain` degrees per stud/s/s up to the pod's range, slewed
    over `Kit.SkyCar.SwivelTime`; it is straight down in the vertical legs;
  - a leg slides along its `RigAxis` by `legsUp` x `RigTravel`: folded once the car is more than `Kit.SkyCar.LegsBelow`
    over the nearer pad (answer 29), over `Kit.SkyCar.LegTime`.

  The recipes give the belts no rig (only a note: they buckle when the rider sits), so each seat's `.Belt` and
  `.Buckle` show buckled while the seat holds a rider, except Landed, and hide otherwise, fading over
  `Kit.SkyCar.BeltTime`. Each `Glow` takes a level from 0 to 1: the pods' glow (`GlowIdle` parked, `GlowSwell` in the
  lift and the descent, `GlowCruise` in the glide) and each cruise thruster's thrust (`ThrustIdle` parked,
  `ThrustSwell` at both ends in the lift and the descent, and in the glide `ThrustCruise` at the trailing end, which
  pushes, and `ThrustIdle` at the leading end). A fading part's level sets its transparency (its built look at 1) and
  its Light's brightness. Every level follows its target over its time, so nothing jumps. Only clients animate these,
  since they are cosmetic; the server's car carries only `Root`'s pose.

## The car's states (`SkyCarMachine`, pure)

The states are Docked, Boarding, Holding, Flying, Landed and Returning, each with a typed transition table. The glue
only feeds it events and applies its outputs (`docs/ops/rules.md` "States ... are explicit").

| State | Meaning | Leaves on |
|---|---|---|
| Docked | at its Home pad, resting on it (below) | Ride(dest) -> Boarding |
| Boarding | the countdown, `Kit.SkyCar.Countdown` (answer 23); seats are free and riders may stand | Go (any seated rider: RIDE NOW), countdown end -> Holding or Flying; everyone stood up -> Docked at home, Landed (its dwell restarted) at an Arrival pad. A countdown that ends with nobody seated is Emptied, so a car never flies off empty |
| Holding | the destination's Arrival pad is reserved by another car; seats are locked | the pad freed -> Flying |
| Flying | seats locked (answer 11), doors closed, belts on; the path runs from `Start` | the path's end -> Landed |
| Landed | on the destination's Arrival pad; seats unlocked, doors open, belts off; the prompt reads RIDE TO <home bay> | Ride -> Boarding (a ride home); touch seating starts the occupied timeout; empty for `Kit.SkyCar.Dwell` -> Returning; riders still seated after `Kit.SkyCar.StrandTimeout` are set out on the deck, then Returning |
| Returning | flying home empty (answer 7) on the same path rule, to its own Home pad | the path's end -> Docked |

One rule covers every resting car: Docked on its Home pad, or Landed on an Arrival pad with a timer. A ride home (its
destination is the car's home bay) lands on the car's own Home pad and ends Docked, with no reservation and never
Holding.

A car's own Home pad is never taken, because visitors land only on Arrival pads. The destination's Arrival pad is
reserved when the countdown ends and freed when the visitor leaves it; a freed pad gives PadFreed to each car Holding
for that bay, in id order. Players come before NPC trips: an NPC trip never takes a car while a player is within
`Kit.SkyCar.BoardReach` of it.

## The path (`SkyCarPath`, pure: item 45, answers 10, 15, 41)

The path takes only the two pads (position, out direction, climb), the heading the car is parked with and
`Kit.SkyCar`. The server and every client evaluate the same function from the same `Start`, so every player sees the
same flight. Every flight lasts `Kit.SkyCar.FlightTime`, whatever its pads.

The car has no front (item 70): its look follows the track's tangent line, not its direction. Of the tangent and its
reverse it takes the one nearer its heading, starting from the heading it was parked with, so it never turns round to
point an end forward. The flat tangent turns continuously, so the choice holds for the whole flight: the plan makes it
once, as `lead` (+1 when the car's +look end leads, -1 when its -look end does).

1. **Lift:** from `HoverLow` straight up to the climb top `T_A = P_A + Climb_A`, over `LiftTime` with a minimum-jerk
   ease. The look turns from the parked heading to `lead x F_A` with the climb: no turn for a car parked along its
   pad's line, as every parked car is, and never more than a quarter turn.
2. **Glide** (item 58, the user: "Steady descent, about 40°"), over `FlightTime - LiftTime - DescentTime`: the
   horizontal track is the cubic Bezier `T_A, T_A + k F_A, T_B + k F_B, T_B`, where `k = Kit.SkyCar.TangentShare x
   |T_B - T_A|`, run along its 3D arc length with a minimum-jerk ease. The height follows the plan distance flown, not
   the Bezier: a constant descent, eased over the first and last `Kit.SkyCar.EaseShare` of the plan length. For
   today's pair that gives a steepest descent of 41 to 42 degrees (`site-and-route.md` 3c). The look is `lead` times
   the track's tangent. The body stays level apart from the bank: the lateral acceleration times `BankGain`, capped
   at `BankMax` (answer 10), leaning into the turn whichever end leads, with no pitch: it never follows the slope or
   tips an end down (item 58).
3. **Descent:** straight down from `T_B` to `HoverLow` over pad B, from above (answer 41), over `DescentTime`. The
   glide arrives along `-F_B`, and the car keeps its heading on the way down: it rests with the heading it arrived
   with (`lead x -F_B`), and the next flight starts from it.

Position, heading and bank are continuous at both seams, and the speed is zero there. The API:
`SkyCarPath.plan(from, to, cfg, startLook) -> Plan`, made once per flight from the parked heading;
`SkyCarPath.pose(plan, t) -> (Pose, Motion)`; `duration(plan)` (`FlightTime`); `length(plan)`; `restLook(plan)` (the
heading the car rests with); `sweep(from, to)`; and the `Phase` names. Motion holds the phase, the `lead`, the share
of it flown, the speed, the turn, the along-path acceleration and the height, and it drives `SkyCarPose`.
Pure means plain numbers: a Pose is a position plus the look and up vectors as `{x, y, z}` records, and the glue turns
it into a CFrame.

**On the server** (`SkyCarFleet`), each Heartbeat a flying car is pivoted to its pose and the path's end fires
PathEnd; the pivot moves the anchored `Root` and the welded assembly with it. A rider's character is welded to a seat
in that assembly, so it moves with the car on the server too. **On each client** (`SkyCarMotion`), every car's `Root`
is set from the same pose every RenderStepped (the one part the client writes; the rest follow their joints), so the
motion is smooth whatever the replication rate. The flight's inputs are attributes on the car, set at departure: `From` and `To` (the
pads' CFrames), `FromClimb`, `ToClimb` and `Start` (the server clock, `workspace:GetServerTimeNow()`), with `RestAt`,
whose look is the start heading. `RestAt` is the car's rest: its pad's touchdown point, facing the heading the car
rests with. The server writes it at the build (facing the pad's out) and at each touchdown (facing the arrival
heading, `SkyCarPath.restLook`), so it holds through each flight, and the server plans from the look it wrote, read
back from that CFrame, so server and clients share the input. A client therefore never needs the far pad streamed in.

**The hover** (item 94: "I expected them to be touch down when not operating"). A car that is not operating rests on
its pad on its four legs, legs down: Docked, Holding and Landed put Root (its ground, the leg pads' soles) on the pad's
touchdown point. While Boarding it rises to `Kit.SkyCar.HoverLow` (answer 15: settled just over the deck to board),
and in Flying and Returning before `Start` it rises there too, since the path's lift starts at `HoverLow`. It eases
between the two over `Kit.SkyCar.SinkTime`, and only the state sets it. The server computes the hover itself with
`SkyCarPose` and pivots the car to its rest pad plus the hover whenever it moves, so the server's car is where seated
riders sit and where clients draw it. Near is a player's root within `Kit.SkyCar.BoardReach` of the car's Root, or an
NPC trip's hold; the server writes it to the car's `Near` attribute when it changes.

**Start ahead of the clock.** A flight never lifts off from its pad: `Start` is when the parked car will have risen
to `HoverLow`, at most `SinkTime` ahead of the departure (`SkyCarPose.readyIn`). Until then
the server keeps the car parked and each client keeps its rest pose; `SkyCarPath.pose` clamps `t`, holding the lift's
start.

**Streaming at departure.** Each player aboard asks for the destination to stream in around its pad
(`RequestStreamAroundAsync` under pcall, in its own thread, bounded by the time till touchdown), so it is in before
touchdown opens the doors.

**Nobody stands aboard at departure** (item 98: "Set them out first (Rec)"). The car is anchored, so it carries only
the characters welded into it, its seated riders; anyone standing in the cabin would be shoved out as it lifts off. At
the departure (the Depart output, before the first in-flight pose) `SkyCarRiders.clearCabin` finds every character, a
player's or an NPC's, whose root is in the cabin and who is not seated in this car, and moves each to the exit spots by
the pad the car stands on, as riders are set out (`SkyCarPads.exitPoints`, `LiftBodies.place`): the free spots first,
then the spots again in order once all are crowded (`SkyCarSpots.setOutSpots`). The cabin is derived from the car's
own parts (`SkyCarSpots.cabin`): the cabin floor's box (`Part.Body.Floor`) in Root's frame for the footprint, from the
floor's bottom up to the dome's top (`Part.Body.Dome`).

## The rider (`SkyCarRide`, pure, answers 1, 3, 11, 13, 23; item 45)

- **RIDE.** A ProximityPrompt on each of the car's boarding points, `Door1.RideAt` and `Door2.RideAt`, so either side
  boards (one per button, so a player in reach of both sees the nearer), while the car is Docked, Boarding or Landed
  and has a free seat. Its reach is the car's own (`SkyCarSpots.reach`): the farthest any built seat stands from its
  nearer RideAt plus `Kit.SkyCar.PromptMargin`, never under `Kit.SkyCar.PromptDistance`, so the middle seats, past
  PromptDistance from either RideAt, are inside it too. Its text is `Kit.SkyCar.Words`, in upper case:
  - with one destination, `RIDE TO SKY GARDEN` or `RIDE TO MOONLIGHT` (answer 13);
  - with several, `RIDE`, and the press seats the rider, whose panel is the pick view listing the destinations (item
    45; the boards' R1: the panel never shows to a player who isn't seated);
  - while Boarding, the countdown's destination, so a newcomer joins that flight;
  - at an Arrival pad, the car's home bay.

  The press seats the player in the free seat nearest them (`SkyCarSpots.nearestSeat`); the server first frees them
  from any seat they are in. The first press starts the countdown, and the RIDE chime plays.
- **Seated.** The panel (the boards `docs/ui-spec/sky-car-hud/`) shows the destination, LEAVING IN and the countdown's
  clock, and RIDE NOW; the status line reads BOARDING until the countdown starts (item 84). Any seated rider's RIDE NOW goes at once (answer 23), from the button or the prompt's own key,
  which the panel binds while it shows (R3). The belt buckles as the rider sits. A rider may stand up until the
  countdown ends. While the rider sits in any sky car seat `SkyCarRiderLock`'s seat hold keeps the house prompt gate's
  SkyCar reason (ReplicatedStorage.DalbitPlayer.PromptGate), so no world prompt shows to a seated rider (R2).
- **Flying.** The seat is locked: `SkyCarRiderLock`'s lock hold is kept while the rider is Locked and seated. It turns
  off Jumping on the rider's own Humanoid (which hides the touch jump button, R9) and swallows the jump action. One path
  ends both holds on every exit (the car unlocking or a SKIP, leaving the seat, Died, CharacterRemoving, the client
  script's end), each exactly once. If a rider still ends up unseated in flight, the server seats them again a frame
  later in the seat they had. The panel shows the destination with WAITING FOR PAD while Holding, ARRIVING IN and the
  time to touchdown while Flying (the car's `Start` plus the plan's duration, `SkyCarMotion.arrivesAt`), and SKIP.
- **The seat guard** (`SkyCarCar.guardSeats`): a free seat is Disabled while its car is locked or held for an NPC
  trip, so nobody sits there by touch or press; an occupied seat is never Disabled. Whoever seats someone on purpose
  (a reseat, a trip's guest) enables that seat just before the sit.
- **SKIP** moves just that rider (answer 1); the car flies on without them. The rider stays locked while the server
  asks the destination to stream in around them in its own thread
  (`Player:RequestStreamAroundAsync` under pcall, at most `Kit.SkyCar.StreamWait`). Touchdown or a seat change cancels the request.
  The server takes the rider out of the flow immediately before moving them so the lock never reseats them.
  The move is DalbitLifts'
  `LiftBodies.place`, which frees them from the seat and stands them. The spot is the first of `SkyCarPads.exitPoints`
  by the destination's Arrival pad (a row `Kit.SkyCar.ExitBack` toward the lobby, `ExitGap` apart, facing the lobby)
  with no body within half of `ExitGap` (`SkyCarSpots.freeExit`).
- **Landed.** The seats unlock, the belts unbuckle, the doors open and the docking chime plays. A seated rider's panel
  shows the bay the car stands at (the car's `AtName`), LANDED and RIDE TO the home bay. A ride home ends Docked on the
  home pad, and the rider still seated there is Landed too: the same panel, RIDE TO the other bay (RIDE, which opens
  the pick view, with several). Riders still seated at the strand timeout are set out the same way as SKIP
  (`LiftBodies.place` at the free exit spots by the pad the car stands on), with no countdown shown.
- **The remote.** One RemoteEvent, `SkyCarNames.Remote`, made by the server in ReplicatedStorage.DalbitSkyCar. Its
  protocol (the verbs Pick, Go and Skip from the client; `SkyCarNames.Reply.Failed` and the verb from the server to that
  one player, for a verb refused or not done) and every check are in `SkyCarRemotes`' header: `SkyCarRide.admit`, then
  `DalbitShared.Limiter` with `Kit.SkyCar.Limits`, then the rider's event, which reports whether it did its work. It
  trusts nothing from the client and never echoes the client's value in a warning. The panel shows a refused SKIP as
  SKIP FAILED and a refused RIDE TO as RIDE FAILED in the label's place for `Kit.SkyCar.Hud.SkipFailHold`, a refused
  pick row as a Notice in its place, and a refused RIDE NOW as its pending outline stopping (R12).

## The camera (item 54: "Full rotation, bank included"; item 57: "Yes, level with REDUCE MOTION")

While the local Humanoid sits in a car's seat, `SkyCarCamera` keeps the house camera working in the car's frame, in
first and third person:
- a step bound just before the camera's render step (`Kit.SkyCar.CameraUndo`) takes the rotation laid on at the last
  frame back off, about the point it was laid on about, so the house camera sees its own upright camera;
- the house camera then applies the player's own orbit, zoom and first-person look as usual;
- a step bound just after (`Kit.SkyCar.CameraApply`) lays this frame's rotation on, about the camera's focus.

The rotation is the car's turn since the rider sat (`SkyCarCameraMath.relative`), so nothing jumps at the sit: in
full, with the car's bank (item 54); under REDUCE MOTION (the LocalPlayer attribute `Kit.House.ReduceMotion`, followed
as it changes) its heading alone (`SkyCarCameraMath.level`), so the horizon stays level and the camera still turns and
moves with the car (item 57). The player's input therefore stays relative to the car. The steps sit outside the tipsy
sway's, the lift rumble's and ECLIPSE's shake's, so every offset nests and undoes exactly, and they write nothing while
the camera is Scriptable (photo mode). On leaving the seat the last rotation comes off once and its heading is laid
back on, so the horizon levels and the view keeps facing where it faced; the house camera then holds the camera alone.

## Sound (answer 37) and lights (answers 16, 34)

`SkyCarSound` makes each sound the house way (Kit.Audio's player, emitter and wire), local to each client. The Mixer
puts each in its group by its own rule:
- **The thruster loop**: a looping AudioPlayer of one of `Kit.SkyCar.Thrust`'s takes (the air taxis' hum, so the
  city's flying craft sound alike and nothing new is uploaded; the cars take them in turn) on an emitter at the car's
  `ThrustAt`, rolling off as `Kit.SkyCar.ThrustRoll`. `SkyCarPose`'s sound levels set its volume and pitch each frame,
  swelling with the glow at lift-off and touchdown. It is a world sound, in the Mixer's Ambience group as the taxis'
  hum is (sky-car's decision).
- **The chime**: a one-shot of `Kit.SkyCar.Chime` (the lifts' chime) on an emitter at each boarding point, rolling
  off as `Kit.SkyCar.ChimeRoll`, played at RIDE (the car turns Boarding) and at docking (a flight ends Landed or
  Docked). Its group is Effects.
- **The wind**: `Kit.SkyCar.Wind` looping for the local rider in flight, on their own root part. It sits in the
  character, so the Mixer gives it Effects.
- **The door's slide** belongs to the bay's sliding door. Its geometry and its runtime come with the bay design: the
  house's sliding doors, open on approach (answer 14).
- **The pads' edge lights** brighten while a car lands on that pad (answer 34), by `SkyCarPose`'s padGlow over the
  descent. Each client chooses the landing pad's lights in the descent (the group nearest `To`, taken only when its
  centre is nearer `To` than `From`, so lights not yet streamed in never light the pad the car left) and lets them go
  once the glow is back at 0 after touchdown.
- **The car's running lights and warm cabin glow** are part of the car's build (answer 16).

## NPC parties and the bay's staff (answers 4, 12, 19, 22, 39)

These go through gust-sky's changes in `proposals.md`:
- (a) the bay desk;
- (b) the posts, and Life's trips through `SkyCarTrips`, whose API is there and in its header;
- (c) the updraft's exemption for riders and the deck's stand box;
- (d) the SkyBar tablet place, drinks only (item 47).

`SkyCarTrips` runs NPC trips on the same machine as players' trips: Ride with no countdown, the same path, Landed,
then the car goes home empty. A booked car is held: it counts as near (it sinks for boarding) and offers players no
seat. Its guests are stood at their exit points with `LiftBodies.place`.

## Offline tests (`tests/` beside each folder)

Each pure module has a test, whose header states the failure it catches and its run command:
- ReplicatedStorage.DalbitSkyCar: `skycar_vec`, `skycar_path` (continuity at the seams, the pads at both ends, above
  both climb tops in the glide, the bank toward the turn, reversal, a third pad with no table, either end leading
  with no more yaw than the track's, no turn in the descent, the next flight from the last rest, server and client
  plans agreeing), `skycar_machine` (every state and event once, from the table), `skycar_pads` (bays, malformed
  bays, destinations, reservations, exit spots), `skycar_pose` (belts, doors, legs, the hover per state, swivels for either lead, glows per
  state, the trailing thruster pushing), `skycar_ride` (the prompt and its words,
  countdown, RIDE NOW, the lock, SKIP and landing, with an injected clock), `skycar_dests`, `skycar_camera_math`,
  `skycar_hud_model`, `skycar_hud_view`, `skycar_hud_layout`,
  `skycar_rider_lock` (each exit ends both holds exactly once), `skycar_rig` (the turn is right-handed, a strut spans
  its ends), `skycar_names` (the names and Kit.SkyCar in the real Kit) and `skycar_trip` (the modules together over a
  whole trip);
- ServerScriptService.DalbitSkyCar: `skycar_model` (the part list whole; Door1 opens up and out, each strut spans its
  ends at levels 0 and 1, the legs rise in flight, each by the sign rule) and `skycar_spots` (the cabin and who is set out of it at departure, with the prompt's reach
  over the stand-in's seats). studio/build/tests/sky_car.luau builds the template on a mock: the recipe's
  counts, every runtime name, the rig signs, the template passing SkyCarModel.missing, and Door1 opening outward; then
  a car `SkyCarBuild.car` assembles (only Root anchored, every part on one joint reaching Root, each rig and strut on
  its Motor6D, the joints solved from Root giving the built pose) and `SkyCarMotion` posing it (one CFrame write,
  Root's; each rig's C0 placing its parts where the rig maths puts them; a missing joint warned), then its mass and
  modes (the hull and Root carrying `Kit.SkyCar.Piloted.Mass`, every other part Massless and Root's RootPriority the
  engine's ceiling; a car assembled `Piloted` with
  nothing anchored; `setMode` both ways keeping every part's pose, Root at rest; `setPilot` setting and clearing the
  owner and `Piloted`, and warning on an anchored car; `riderMass` restoring exactly what it changed), in the
  harness's chunk `sky_car_assembly.luau`. The mock solves no joints, so the harness solves them itself; Play
  confirms the engine's. `skycar_mass` checks the density maths and the engine's range.

The glue is checked by one Play run (below), once the geometry exists.

## Play checklist (one run, once the geometry exists)

One Play run covers the glue on the main path; each item says what to see. Watch the output throughout.
1. **RIDE at MOONLIGHT.** A docked car rests on its pad, legs down, and rises just over it once boarding starts. The prompt reads RIDE TO SKY GARDEN; the
   press seats you, the belt buckles, the chime plays and the HUD shows LEAVING IN N counting down with RIDE NOW.
2. **The countdown and RIDE NOW.** Standing up during the countdown empties the car: the countdown stops and the car
   rests Docked. Pressing RIDE again starts a new countdown and chime. Pressing the prompt's key while seated departs
   at once, as the HUD's RIDE NOW does.
3. **The flight.** The doors close and the gas struts follow them; jumping does nothing and no house prompt shows (none
   shows from the moment the rider sits). The car lifts,
   glides with a gentle bank and descends without turning; the flight home leads with the other end, and only the
   trailing end's cruise thruster glows in the glide. The thruster loop swells at lift-off and touchdown; the
   wind plays. In first and in third person the camera turns, rolls and pitches with the car, with no jump at the sit;
   the player's own look stays relative to the car. With REDUCE MOTION on, the horizon stays level and the view still
   turns with the car.
4. **Landing.** The landing pad's edge lights brighten in the descent and fall after; the departure pad's stay dark.
   The legs come down; the chime plays; the doors open and the belts unbuckle. Standing up puts the camera back
   upright, facing where it faced. House prompts show again.
5. **SKIP.** On another flight, SKIP puts that rider on the destination's deck at an exit spot, facing the lobby, with
   the area streamed in; the car flies on with the others.
6. **The ride home from Landed.** Seated at the Arrival pad, the HUD offers RIDE TO MOONLIGHT; it flies home and ends
   Docked on its own Home pad.
7. **The empty return.** Leaving a landed car empty, it flies home after the dwell and docks.
8. **Die mid-flight.** Resetting in flight: after respawn the house prompts show again and jumping works (g2's
   must-do).
9. **An NPC trip.** A party boards a held car at the bay, flies, lands and steps off at the exit spots; the car goes
   home empty. Players saw no prompt on the held car.
10. **No script errors** from DalbitSkyCar, DalbitPlayer's PromptGate or the Mixer, on the server or the client.

## The user's answers since the first draft

- Items 54 and 57: the camera takes the full rotation, bank included, and stays level under REDUCE MOTION (above).
- Items 49 to 53: the car is being redrawn as a "Sleek concept car": one smooth body, brass accent lines only, no exposed
  arms (it replaces answer 25's fan arms). The named parts (legs, belts) still apply; only their
  shapes change.
- Items 55 and 56: the fans are replaced by thrusters: four swivelling vectoring nozzles flush in the underside, two
  cruise thrusters and a blue-white exhaust glow that brightens at take-off and landing (the car's names, the
  pose and the sound above).
- The HUD goes through `docs/ops/ui-loop.md`; the user accepted its boards (`docs/ui-spec/sky-car-hud/`, item 73), whose
  rules R1 to R12 and states are its spec. Its model is `SkyCarHudModel`, the client's one instance is
  `SkyCarHudState`, the panel `SkyCarHud.client` (`SkyCarHudView`, `SkyCarHudLayout`, `SkyCarHudPanel`), all tested
  offline but the glue.
- Items 59 to 62: the car is enclosed, with a roof and side glass, and its doors close for flight; they replace the open
  top and the sill gate. The four lift thrusters are wheel-scale pods in the four wheel positions (`PodAL` to
  `PodBR`), plus the two cruise thrusters.
- Items 70 to 72: the car is "C: Lens", a symmetric shallow glass dome over a deep belly with no front: the cruise
  thrusters sit one at each end, either end leads, the descent keeps its heading and the car rests as it arrived (the
  path, the names and the pose above). For the geometry stage only: the car is built from unions (CSG) with each
  moving piece separate, so its build needs UnionAsync at edit time.
