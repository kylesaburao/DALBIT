# 5o lifts: design (b1)

Brief `docs/prompts/15-outdoors.md` §1 answers 2, 8, 9, 10 and 11, and §1a (floors G, 150, 151, 181). The interface
with 6a is agreed with b4 (below).

## What the player sees
- **Lobbies.**
  - Each lift lobby (150, 151, the street lobby at G and the Sky Garden's at 181) has two banks of three brass
    doors, as built now.
  - Over every door, and inside each car over its doors, is an LED display (DECISIONS 5o-35): black glass in a brass
    bezel, the car's floor number and direction arrow in cool white dot-matrix digits (the arrow marching while the
    car rides), and the floor's Korean and English name smaller below.
  - Each bank has one call panel with a ProximityPrompt, "Call lift": black glass in a brass bezel, with round
    up and down buttons (no up on the top floor, no down on the bottom). Their rings stay lit until a car of that
    bank opens there (DECISIONS 5o-34). Its prompt is off for a player inside a car, and the server ignores a call from one
    (DECISIONS 5o-33).
- **The ride.**
  1. The doors close, then the car hums.
  2. The floor counter inside runs from the start floor's number to the destination's: about 9 s for the long
     rides, about 4 s for 150↔151.
  3. A chime, and the doors open on the destination floor.
  - Everyone inside rides together.
- **The HUD.** A black-glass panel in the house UI kit's look (Kit.Display: LED type, flush ringed buttons) at the screen's left (Kit.Lifts.Hud.Side), centred, 0.45 of the screen's
  usable height (under Roblox's topbar inset), shown only while your character is inside a car. It has:
  - a button per floor (the number, plus the Korean and English names), in one column, the highest first;
  - door open and door close;
  - the current floor and the direction.
  - The floor you chose stays lit until the car stops there.
  - On a small screen (usable height under Kit.Lifts.Hud.SmallBelow, 420 px: a phone), the floor buttons go in a
    2x2 grid (the highest floor first, row by row), the panel is 0.55 of the height and stands 0.35 of it up from
    the bottom, clear of the default thumbstick's ring (93 px up from the bottom on a phone). A floor button is
    0.0951 of the usable height there (31 px at 324 px, a 360-px phone less its inset), against 0.0532 (32 px at
    600 px) in the desktop layout. The layout is re-chosen while the HUD is open. The arithmetic is in the comment
    on Kit.Lifts.Hud.
- **Floors and names** (Kit.Lifts, extended from 6a's keys; the names are a round 2 question):
  - G: 거리 STREET
  - 150: 아래층 LOWER, the UMBRA and ECLIPSE floor
  - 151: 달빛 DALBIT
  - 181: 하늘정원 SKY GARDEN

## How it works
- **Cars.**
  - The 6 passenger cars are Models in `Workspace.DalbitLifts`, outside `Workspace.Dalbit.Building`, so the
    Building snapshot never sees them move.
  - Each car is built at its shaft (Plan LOBBY, LIFT_PITCH, LIFT_SIZE, LIFT_DOOR) on its home floor. It has a floor
    flush with the lobby floor, walls, a ceiling light, brass trim, two car door leaves and a non-colliding Cab
    region (the volume that counts as "inside").
  - ModelStreamingMode is Persistent: every client always has every car, so the cab a rider stands in is there
    wherever the server moves it, before the floor round it has streamed in.
- **The seamless ride.**
  - Moving 2,700 studs in 9 s is about 300 studs/s, too fast for characters riding a moving platform. So the car
    does not travel.
  - With the doors closed, the car and everyone in its Cab stay where they are while the hum and the counter run.
  - Meanwhile the server calls `Player:RequestStreamAroundAsync` at the destination for every rider.
  - At the end, the server moves the car by `PivotTo`, and everyone aboard by the same vertical offset, to the
    destination landing. A player aboard as the ride started whom the server no longer sees aboard (a lagging
    client's stale position) is set at their place in the cab as it started.
  - The doors stay shut until every rider's streaming request has completed, `Kit.Lifts.ArrivalLoadMax` (10 s) at
    most (Dispatch's Landing state); the HUD reads LOADING meanwhile. Then they open.
  - Inside the closed car nothing changes, so it reads as one ride.
- **Doors.**
  - Landing doors (the Building's LiftDoor leaves) and car doors open centre-out.
  - **Clients animate them** from the car's attributes (DoorState, DoorT on the server clock), so they slide
    smoothly.
  - **The server only switches the leaves' CanCollide** while the doors are open, so server-simulated NPCs can walk
    through.
  - The leaves' CFrames never change on the server, so the Building's Edit-mode snapshot is unchanged.
  - The Core constructor's lift leaves stop being structural (they now open). They get a tag and attributes naming
    their car and floor.
- **Dispatch.** A pure Luau module (`studio/lifts/Dispatch.luau`), tested offline (`luau studio/lifts/tests/run.luau`).
  - Each bank dispatches its own three cars.
  - **Hall call** (the bank's panel; no direction, since one button serves both): the cheapest car takes it.
    - The cost is the estimated time to reach the floor: idle cars by ride time; moving cars by their remaining
      stops in their direction, plus the reversal if the floor is behind them.
  - **Car call** (the HUD): adds a stop.
  - **Collective control:** a car serves every stop ahead in its direction, then reverses; when nothing is left it
    is idle.
  - **Dwell:** the doors stay open for DWELL s and reopen while someone stands in the door line, each body for
    `DoorHoldMax` (30 s) at most from stepping in (it counts till a Dwell short of that, so the doors close at
    DoorHoldMax; then not until it leaves and comes back; nobody is pushed). Door
    open and door close on the HUD hold or cut the dwell.
  - **Rider keep** (brief 18 item 43): a car that opens at the end of a ride with a player still aboard and no car
    call left keeps its doors open for them, taking no hall call or NPC ticket, until they step out, a rider's floor
    or close request, or `StrandTimeout` (20 s) from the opening; then the server sets every player still aboard
    in front of the doors (`Lifts.front`) and the car is free. A player riding on to a floor still called is never
    kept for.
  - **Empty repositioning is instant:** an idle car with nobody in its Cab and its doors closed can be moved to any
    floor at once, unseen behind the landing doors.
- **6a's interface** (agreed with b4; `studio/lifts/Lifts.luau`, `ServerScriptService.DalbitLifts.Lifts`; every
  call takes a timeout and never strands a party):
  - `Lifts.arrive(floor, n) -> ticket`.
    - Takes an idle empty car of the floor's nearer bank, moved there instantly with its doors closed.
    - `ticket.spots`: up to n CFrames inside the car, facing the doors.
    - `ticket.open()` yields until the doors are fully open. `ticket.done()` releases the car.
  - `Lifts.depart(floor, n) -> ticket`.
    - A hall call at that floor; it yields until a car of the bank is there with its doors open.
    - `ticket.spots`: CFrames inside, past the door line.
    - `ticket.close()` yields until the doors are shut; the NPCs are then despawned by 6a.
    - The car takes any player car calls; otherwise it stays idle.
  - Players and NPC tickets share the cars.
  - 5o deletes b4's stub client piece (`studio/lifts/LiftStub.client.luau`, `ReplicatedStorage.DalbitLifts.LiftStub`,
    its project entry and the attributes it reads) and keeps 6a's call sites unchanged.
- **Aboard and the void net** (brief 18 items 43 and 44b).
  - A player is aboard when any part of them is in the Cab, or their root is over the cab's floor within
    `AboardReach` (mid-jump); an NPC by its root in the Cab (`Lifts.aboard`). No jump locks.
  - Every Scan, a player whose root is in a shaft's footprint at a landing (`VoidDepth` under a live floor to
    `AboardReach` over it) and not within reach over its car's floor is set back
    in the cab that carried them while it stands at that floor, else in front of that shaft's door on the nearest
    live floor (`Lifts.void`, `Lifts.nearest`).
- **The HUD and the displays.**
  - One client script (`StarterPlayerScripts`) builds the HUD.
  - The server sets the player attribute `LiftCar` while the player is aboard a car, so the client knows when to
    show the HUD.
  - Buttons fire one RemoteEvent (`LiftRequest`: car, action). The server checks the player is in that car.
  - The landing displays are SurfaceGuis whose client code reads the car attributes `Floor`, `Dir` and `RideT0`
    and runs the counter locally.
- **Sound.** One hum loop in each car while it rides, plus a chime on arrival, from the licensed library (as
  Kit.Sound.Assets entries; the choice goes to b3 first, since 5d owns sound).
- **Values.**
  - Ride and dwell times, door times, the HUD layout and the floor names go in Kit.Lifts.
  - Floor heights come from Plan and ContextPlan (Z_LOWER, Z_MAIN, GROUND_Z and the 181 lobby floor).
  - No literals in code beyond README §17's kinds.
- **Gates.**
  - The offline dispatch tests.
  - One short Play run on a Sonnet subagent: the ride G, 181, 150, 151 with the HUD and the camera rumble, and the
    console. The ride from every floor to every floor, shared rides, the doors' reopen and the HUD shown only
    inside are in `docs/ops/release-check.md` section 5.
  - The locks gate (the cars are not structural); the Building's joints gate (the lifts are not gated).
