# NPC code efficiency review (2026-11-01)

Read-only static review of the NPC server code, requested by the user ("Run code review for the NPC code - I
suspect its inefficient"). Scope: `studio/npc` (Life.server and the Life* modules, the controller's pass,
LifeState, Machine, Seating/SeatGroups/Claims, Service/Staff/Kitchen, LifeJobs, NpcWalk and its split modules
NpcCast/NpcSense/NpcApproach/NpcParty/NpcManners, NpcBody, looks), the pedestrians in `studio/streets`, the club's
dancers in `studio/club`, and DalbitCeleb where it drives bodies. No Play, no Studio calls, no measurements.
Network ownership is builder b1's check; it appears below only as a passing note.

Context from the brief: in the published game every NPC walks very slowly while its walk animation plays at normal
speed; in Studio Play the walk measured normal (WalkSpeed 8, displacement/velocity 0.99, physics about 60 FPS, 34
NPCs).

## Verdict

No single runaway loop, O(n^2) scan or leak. Every server NPC loop is bounded per NPC, and the controller's
1-second pass is linear in seats and parties. What the code does have is several per-NPC, per-0.2-second costs that
grow with the number of bodies and with the number of players, and none of them shows in a one-player Studio run.
The symptom (bodies cover less ground while the walk animation keeps its normal rate) fits a server that is behind
wall-clock time. `NpcBody.animate` sets the walk's rate from the server's own `AssemblyLinearVelocity`
(`studio/npc/NpcBody.luau:229-239`). When physics steps late, that velocity still reads WalkSpeed, so the animation
plays at its normal rate while each real second covers fewer studs. A server that falls behind is a matter of total
load, which is where the findings below are ranked. The alternative cause, a client owning the body, is b1's check.

Findings: 2 High, 4 Medium, 4 Low. They are split into likely contributors to the live slowdown (A) and general
inefficiency (B).

## A. Likely contributors to the live slowdown

### A1. High: at live crowd levels the server simulates about four times Studio's bodies, most of them unanchored all the time

- Body count, from Kit (arithmetic in "Verified" below):
  - house customers: up to about 66 at Busy (`Cap = 47` × `CrowdScale.Busy = 1.4`), less the per-player thinning;
  - 24 staff;
  - ClubLife's 16 pit and 5 VIP dancers;
  - during the event, 16 more pit dancers and 3 more VIP dancers, plus 3 DJs.
- That is about 130 bodies at peak, against the 34 measured in Studio.
- Bodies left unanchored (a full Humanoid controller every physics step):
  - every dancer for its whole stint: `studio/club/ClubLifeDancer.luau:151` (`NpcBody.hold(npc, false)`) and
    `studio/npc/LifeClub.luau:93` (`hold(npc, false)`);
  - each dancer also keeps an AlignOrientation with `MaxTorque = math.huge` enabled (`studio/npc/NpcBody.luau:322`,
    enabled at `ClubLifeDancer.luau:155` and `LifeClub.luau:100`);
  - every walker, and every guest standing in a lift lobby or at the host desk.
- Bodies anchored: seated guests (welded to anchored seats) and posted staff (`LifeStaff.luau:392, 455`).
- Cost and scaling: physics cost per unanchored Humanoid every step. It grows with the crowd level, with the club
  event, and with the house filling up over the first minutes of uptime. The thinning per player
  (`Kit.Npc.ThinPerPlayer = 1`) pulls the other way only slowly.
- Scenario: a live server at Busy during the club event has roughly 50 to 60 dancers and walkers simulated at once
  on server hardware slower than the Mac running Studio. Physics steps fall behind and every body moves slowly while
  its animation rate stays normal.
- Direction: cut the bodies the server simulates when they don't need to move, for example a dancer between drifts.
  Anchoring dancers would stop players pushing them off their spots, so that trade is the user's call (keep it fun).

### A2. High: replicated writes from every walker 5 times a second, unguarded

Every NPC thread calls `NpcBody.animate` every Tick (0.2 s). `animate` calls `t:AdjustSpeed(rate)` on every call,
with no check that the rate changed:

```
-- studio/npc/NpcBody.luau:235-239
		NpcBody.setBase(npc, name)
		local t = npc.baseTracks[name]
		if t ~= nil then
			t:AdjustSpeed(rate)
		end
```

- For a walker, `rate` comes from the root's velocity, so it differs every Tick. A track played on the server's
  Animator replicates its speed to every client.
- The club's own tempo code guards the same call: `studio/club/client/DanceTempo.luau:328`
  (`if track.Speed ~= rate then`).
- Callers every Tick:
  - `LifeWalkers.luau:248` (every guest's idle, seated or not) and `:252` (servers);
  - `NpcWalk.luau:757` (every walk update) and `NpcParty.luau:323` (every formation member update);
  - `ClubLifeDancer.luau:144` (every dancer) and `:348` (every sitting dancer);
  - `Streets.server.luau:347` and `:432` (watching the busker, waiting at a curb).
- Unguarded per-Tick writes in the walk itself:
  - `h.WalkSpeed = speed` (`NpcWalk.luau:754`, `NpcParty.luau:321`). It changes whenever the manners' slow share
    changes (`NpcManners.luau:142`, `ospeed / me.speed`, a continuous value).
  - `h:MoveTo(...)` with a steered target that moves every update (`NpcWalk.luau:756`, `NpcParty.luau:322`; the
    walk's header says it re-issues MoveTo every update).
- Cost and scaling: walkers × 5 a second × every client. That's zero extra in one-player Studio and grows with the
  player count live.
- Scenario: about 40 walking or drifting bodies × 5 Hz is about 200 speed changes a second sent to each client,
  plus WalkSpeed and MoveTo churn, on top of the bodies' own position data. This adds to the server's per-frame
  replication work.
- Direction: write a track's speed, WalkSpeed and the MoveTo target only when they change past a small tolerance, as
  `DanceTempo.steer` does. MoveTo needs re-issuing only for a real target change or before its 8-second timeout.

### A3. Medium: per walker, per Tick work that scales with the player count

- Each walk update calls `NpcWalk.sidestep` (`NpcWalk.luau:756` → `:319-348`). That calls `NpcCast.playerRoots()`
  (`NpcCast.luau:47-57`): `GetPlayers()` plus a `FindFirstChild` per player, and a new table.
- Every `castFixed`/`castBlock` (sight rays, side probes, clear-line checks) goes through `castPast`
  (`NpcCast.luau:102-117`). That calls `pastPlayers` (`:90-98`): `table.clone(cfg.FloorExclude)`, `GetPlayers()`, an
  append per character and a new `RaycastParams`, for every cast.
- When a player stands within `AvoidRadius` (4 studs) ahead, `sidestep` adds `fits()`: one raycast and one
  `GetPartBoundsInBox` (`NpcCast.luau:157-163`).
- Cost and scaling: O(walkers × players) per 0.2 s, plus allocations per cast.
- Scenario: 40 walkers with 30 players is about 6,000 `FindFirstChild` calls a second for `sidestep` alone. Several
  casts per walker per update each rebuild a filter list of 30+ characters, and in a busy venue some player is
  usually within 4 studs ahead of some walker, so the `fits()` queries run all the time.
- Direction: take one snapshot of player roots and characters per SenseTick, beside NpcSense's body cells
  (`NpcSense.luau:126-145`, which already does this for bodies), and reuse one filter list per snapshot.

### A4. Medium: `castPast` re-casts once per body it meets, and the club's cfg doesn't exclude the house's bodies

```
-- studio/npc/NpcCast.luau:107-116
	while true do
		params.FilterDescendantsInstances = skip
		WalkStats.stats.raycasts += 1
		local hit = cast(params)
		local body = if hit ~= nil then bodyOf(hit.Instance) else nil
		if body == nil then
			return hit
		end
		table.insert(skip, body)
	end
```

- Life's cfg excludes its own folder and the crowd folder (`LifeSetup.luau:81`, `LifeController.luau:146`).
- The club's excludes only the crowd folder (`studio/club/ClubLifeSetup.luau:84`), and the streets' only its own
  (`Streets.server.luau:157`).
- So a club dancer's sight ray or side probe in the pit hits each house clubber dancing there (Life's ECLIPSE
  parties live in `DalbitHouse`). Each hit costs one more cast and another copy of a growing filter.
- `bodyOf` (`:78-87`) also walks up the ancestors calling `FindFirstChildOfClass` on each.
- Cost and scaling: casts per query grow with the bodies in the line, worst in the packed pit at the event, which is
  also where A1's load peaks.
- Scenario: in a pit holding 16 pit dancers, 16 event dancers and the house's club parties, one dancer's 6-stud side
  probe through the crowd can take several casts instead of one.
- Direction: exclude every NPC folder up front in every cfg (or make body parts non-queryable), so one cast answers.
  Nothing in scope wants a cast to hit a body: `castPast` exists to skip them.

## B. General inefficiency

### B1. Medium: `SeatGroups.bench` redoes every seat's approaches, with fresh box queries, several times per sitting

```
-- studio/npc/SeatGroups.luau:698-704
	if near(seat, approaches(seat, cfg, row[j].extra), cfg) then
		return nil
	end
	for _, e in row do
		e.points = if e.seat == seat then {} else approaches(e.seat, cfg, e.extra)
		e.near = e.seat ~= seat and near(e.seat, e.points, cfg)
	end
```

- `NpcApproach.approaches` (`NpcApproach.luau:120-153`) keeps its floor points but checks room on every call: one
  or two `GetPartBoundsInBox` per candidate (`:124-129`). It falls back to rings of `StandDirs = 16` points, up to
  `StandRings = 4` rings, when no side has room.
- One guest's sitting calls `bench` three times for the same seat:
  1. `seatWant` (`LifeSeek.luau:146`);
  2. `takeSeat` (`LifeWalk.luau:300`);
  3. `standUp` (`LifeWalk.luau:246`).
- Other callers: club dancers (`ClubLifeDancer.luau:263, 352`) and every player's seat prompt
  (`SeatPrompts.server.luau:187`).
- A server's table want runs `approaches` plus one or two `clear` per point for every seat of the group
  (`LifeStaff.luau:133-171`), for each job.
- Cost and scaling: about 50 or more box queries per `bench` call on a 6-seat bench, in one frame. That's per
  sitting and per job, not per Tick, so it comes in bursts that scale with arrivals and service.
- Scenario: a party of 6 seating at a booth runs 6 × 3 `bench` calls of ~50 queries, about 900 box queries, in a few
  frames.
- Direction: compute the bench once per want and carry it on the want or the guest; keep room answers for a short
  window.

### B2. Medium: every house walk plans afresh and runs a pocket scan per waypoint

- A house walk with no kept points runs `ComputeAsync` (`NpcWalk.luau:646-650`).
- With manners on, `NpcWalk.pocket` then calls `fits` (one raycast plus one box query) for each waypoint past the
  lookahead (`:653-657`). A pocket hit plans a second time with a wider agent (`:659-665`).
- A re-plan comes every `BlockedTime` (2.5 s) without progress, up to `StuckTime` (8 s).
- The streets keep each piece's path and reuse it (`Streets.server.luau:465-467`, `StreetRoute.kept`). The house
  keeps none, though its common legs are fixed: the lift to the host desk, and a lift hall's waiting spots.
- Cost and scaling: one path plus about 2 queries per 4 studs walked, per walk start and per re-plan, per walker. A
  200-stud walk costs about 100 queries in one frame.
- Direction: keep paths for the house's fixed legs as the streets do. The pocket scan then runs once per kept path.

### B3. Low: about 130 polling threads at peak, each waking every 0.2 s even when seated

- Each house NPC's `walkerLoop` (`LifeWalkers.luau:191-210`) wakes every Tick to run its idle, even for a seated
  guest who changes activity every 4 to 10 s (`ActivityGap`).
- Dancers' `sit` (`ClubLifeDancer.luau:346-349`) and the streets' curb and busker waits (`Streets.server.luau:346-349,
  428-434`) do the same.
- Each wake is cheap, but each one calls `animate` (A2's write).
- Scaling: bodies × 5 Hz, about 650 resumes a second at peak.
- Direction: a body that is seated or posted can wait for its next activity time or an event instead of every Tick.

### B4. Low: state that grows with uptime

- `S.ticketGroup` (`LifeState.luau:117`) is set for each player ticket (`LifeFood.luau:176, 192, 207`) and cleared
  only on delivery (`LifeFood.luau:257`) or a new Building (`LifeController.luau:96`). A player meal dropped through
  `Kitchen.drop` (`services/ServerScriptService/DalbitFood/FoodMeals.luau:192`) leaves its entries for the life of
  the server. Each entry holds a seat-group reference.
- `HostDesk.friendsCache` (`HostDesk.luau:116, 786-789`) keeps one entry per pair of players ever compared, never
  pruned.
- Both are small: hundreds of entries over a long session, not a slowdown.
- Direction: clear the entry wherever a ticket leaves the kitchen, and prune the cache when a player leaves.

### B5. Low: per-pass attribute writes on every server

- `LifeStaff.luau:324-327` sets `CarryAttribute` and `BusyAttribute` on each of the 24 staff every controller pass,
  changed or not.
- Roblox likely drops a write of an equal value, so this probably costs nothing on the wire. I couldn't confirm that.
- Direction: write on change, as `LifeController.luau:171-173` already does for the event count.

### B6. Low (informational): street bodies cost nothing while players stay upstairs, about 32 walkers once one goes down

- The pedestrians gain bodies within `StreamRadius + InMargin` = 1,056 studs (3D) of a player
  (`Kit.luau:9499-9503`, `StreetStream.luau:15-22`). The ground is at `GROUND_Z = -2000`
  (`studio/context/DistrictPlan.luau:15`).
- So with every player in the restaurant there are none. One player at the street floor brings in up to 32 walking
  bodies (8 routes × `per_route = 4`) plus the keepers and performers, each walking with manners (A2 to A4 apply).
- Scaling: whether anyone is downstairs, not how many.

## Passing note for b1 (ownership)

`NpcBody.own` (`NpcBody.luau:263-267`) runs at `enter` and in `hold`, and `walk()` re-owns at each start
(`NpcWalk.luau:570`). Parts are welded onto an unanchored body mid-stint without calling `own` again:

- held props: `LifeJobs.luau:341`;
- glowsticks re-drawn mid-stint: `ClubDance.luau:163`, through `DanceCrowd` restick;
- the celebrity card: `Celeb.luau:159`;
- food in hand: `DalbitFood/EatHeldModel.luau:46`, `FoodTray.luau:94`.

The seat weld's removal in `unseat` (`NpcBody.luau:285-295`) also changes the assembly. b1 can check whether such an
assembly change hands the body back to automatic ownership.

## What is fine (verified by reading)

- The controller pass runs once a second (`ControlTick = 1`). It is linear in seats and players
  (`SeatGroups.view`, `SeatGroups.luau:546-596`) and in parties, and runs each step in a pcall.
- Bodies near walkers are bucketed once per SenseTick for all walkers, then read from 9 cells
  (`NpcSense.luau:126-168`). There is no per-walker scan of all bodies. Crowd zones are re-read every 10 s
  (`:227-242`).
- No server Heartbeat or Stepped handler in scope except the bounded bench slide (`NpcWalk.luau:259-275`) and a
  route's scripted hop (`LifeWalk.luau:404-416`).
- The path `Blocked` connection is disconnected on every exit (`NpcWalk.luau:697, 710-712, 773, 784`).
- LifeBodies' connections go with the model (`LifeBodies.luau:168-183`).
- `WalkFail`'s limiter and `SeatMemo` are weak-keyed (`WalkFail.luau:89-92`, `SeatMemo.luau:17`).
- Animation tracks are loaded once per body and name, then cached: overlays, whole tracks and walks
  (`LifeBodies.luau:210-218, 291-298`, `NpcBody.luau:176-198`).
- Unneeded Humanoid states are disabled at spawn (`NpcBody.luau:345-356`).
- Remote fires are event-driven: the host's line and staff speech only.
- The event count is written only on change (`LifeController.luau:171`). The walla level goes through
  `Ambience.walla` (`studio/sound/Ambience.luau:227`) every pass, once per zone a second: small, and an equal value
  is likely dropped (see "Couldn't check").

## Verified myself

- Read in full: `LifeController`, `Life.server`, `NpcWalk`, `NpcBody`, `NpcSense`, `NpcCast`, `LifeWalkers`,
  `LifeBodies`, `LifeWalk`, `LifePartyStep`, `LifeVisits`, `ClubLifeDancer`, `Streets.server` and `StreetStream`.
- Read in part: `NpcParty`, `NpcManners`, `NpcApproach`, `SeatGroups`, `LifeStaff`, `LifeClub`, `LifeParties`,
  `LifeFood`, `Kitchen`, `HostDesk`, `ClubDance`/`DanceCrowd`, `ClubLifeTrip`, `DanceTempo`, `Claims` and `LifeState`.
- Searched with `grep` across `studio/npc`, `studio/club`, `studio/streets` and `DalbitCeleb` for:
  - per-frame handlers;
  - `task.wait` loops, about 70 in scope;
  - `GetDescendants`, `GetTagged`, raycasts, box queries, `ComputeAsync` and `LoadAnimation`;
  - welds and anchoring, `FloorExclude`, `FireAllClients`, `.Touched` (none in scope);
  - module-level tables.
- Numbers from `studio/build/Kit.luau`:
  - timing: `Kit.ClubLife.Tick = 0.2` (Kit.Npc's Tick), `Manners.SenseTick = 2 * Tick = 0.4`, `ControlTick = 1`,
    `BlockedTime = 2.5`, `StuckTime = 8`;
  - crowd: `Cap = 47`, `CrowdScale.Busy = 1.4`, 24 staff entries (`Kit.Npc.Staff`);
  - club: `Dancers = 16`, `VipDancers = 5`, `EventDancers = Dancers = 16`, `VipEventDancers = 3`, `Djs = 3`;
  - streets: `StreamRadius = 1024`, `InMargin = 32`, `per_route = 4` over 8 routes (counted from
    `DistrictPlan.luau`), `GROUND_Z = -2000`.
- Peak body count: 66 + 24 + 16 + 5 + 16 + 3 + 3 ≈ 133, against Studio's 34. Peak thread wakes: about 133 × 5 ≈ 650
  a second.

## Couldn't check

- No runtime measurement. The brief asked for a static review, so whether the live server is in fact behind
  wall-clock time (A1) is an inference from the symptom and the code, not a measurement.
- Ownership is b1's check (passing note only).
- Whether Roblox replicates an AnimationTrack speed, a WalkSpeed or a MoveTo target written with an equal or
  near-equal value, and how much each costs per client (A2, B5). The A2 scaling holds for the writes that do change
  value.
- Pathfinding's navmesh rebuild cost around moving lift cars and swinging doors, which is engine-side and outside
  the code.
- Lifts, traffic and other systems that share the same server budget weren't reviewed.
