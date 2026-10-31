-- The lifts (phase 5o; docs/detail-notes/5o/lifts.md): six passenger cars in two banks of three behind the lift
-- lobbies' doors, and the service lift (brief 22 B1: one car of its own bank in the core's SVC_LIFT, Kit.Lifts.Service);
-- one Dispatch per bank, the seamless ride, the call panels, the cars' HUD requests and the house NPCs' tickets. Every
-- lift interaction of the house's NPCs (ServerScriptService.DalbitNpcs.Life) goes through this module and only through
-- the contract below; the kitchen's trays go through ServiceLift (its own contract), which reaches the service car
-- through Lifts.service. Values come from Kit.Lifts (the floors with their levels and lobbies, the ride and door times,
-- the spots' spacing, the service lift's floors, doors and look), the doors and shafts from Plan.
--
-- The banks (Lifts.banks): each bank is its cars, the live floors it serves (lowest first), its own Dispatch on those
-- floors, a call panel on each of them, and whether 6a's tickets ride it (arrive, and depart without a bank, choose
-- among those). The passenger banks (West, East) serve every live floor and take tickets; the service bank serves
-- Kit.Lifts.Service.Floors that are live (150, 151 and 181) and takes only the rider tickets depart names it for. A
-- car meets each of its floors' landings through a door: a passenger car through its one door
-- (Lifts.doors) on every floor, the service car through the core face's service door its floor's landing names
-- (Lifts.serviceDoors: 150's north face, 151's and 181's west), a door wall of its own for each face.
--
-- The contract (agreed with phase 6a):
--   - floors are strings, the keys of Kit.Lifts.Floors: "151" is the main floor (the spawn floor), "150" the lower
--     floor; "G" and "181" once their lobbies are built;
--   - Lifts.arrive(floor, n, timeout, from?) -> ticket (or nil on timeout). Takes an idle empty car of either passenger
--     bank (Dispatch summon: moved to floor at once, unseen, its doors shut, reserved). With from (a live floor other than
--     floor: the street, where the party came in), the car is summoned to from instead and given a car call to floor,
--     so it rides up shut, its displays counting, and lands shut at floor (a reserved car does: Dispatch). Either way
--     the car then stands at floor with its doors shut, held there for the party: it never opens by itself.
--     ticket.ready() yields until the car so stands (at most timeout) and returns whether it does; ticket.spots = up to
--     n CFrames inside the car, on floor, facing its doors, clear of anyone in the car (Lifts.board; fewer when there is
--     no room), valid from then on (empty when ready fails: the car is then let go). The caller sets its guests at the
--     spots, in the shut car, then calls ticket.open(): the doors stay shut SettleHold from the call (the bodies reach
--     every client and settle), then open; it yields until they are open at floor (at most timeout) and returns
--     whether they opened, ticket.spots then empty if not. open() without ready() first calls ready() itself. The car
--     held shut opens anyway timeout and SettleHold after it stood ready (as if open were called then), or as the
--     ticket ends (done, its reservation's time, a rider's overrule), so no one is left shut in. The car stays open
--     while reserved. ticket.aboard(p) says whether a world point is in the car (as depart's). ticket.done() is called
--     when the party is out (none of its guests aboard): the car is released, dwells and closes.
--   - Lifts.depart(floor, n, timeout, to?, bank?) -> ticket (or nil on timeout). Without bank: a hall call at floor
--     on one passenger bank, its way (Lifts.way) toward to when given, else down (the street), or up on the lowest
--     floor. Every party departing one floor one way shares one call on one bank (a new one goes to the bank whose
--     lamp that way is lit, else one with a car free there, else either), so they wait for one car: the car Dispatch
--     locks the call to. It yields until that car has served the call and stands there with its doors open (not
--     another car of the bank opening there); when it served the call but left, shut its doors there or is kept for a
--     player, the call is pressed again. ticket.spots = up to n CFrames inside the car, past the door line, facing in,
--     clear of every body in the cab and every other party's spots there (Lifts.board; fewer
--     when there is no room). The ticket holds the doors open for the party's step in, BoardHold s at most:
--     ticket.holding() says whether it still does; ticket.aboard(p) whether a world point is in the car (rides with
--     it). ticket.close() ends the hold, shuts the doors with whoever is aboard and yields until they are shut (at most
--     timeout); ticket.inDoor(root) whether a body (its root part) holds the car's doors open (the door line,
--     Lifts.holdsDoor); ticket.release() ends the hold with nobody riding (no call; the doors close as their dwell
--     allows); ticket.gone() says whether the car has left the floor or shut its doors there. With to (a live floor
--     other than floor: the street), close() first gives the car a car call to to, so it rides down with the party's
--     call lit, as theirs, and the party rides in it, landing with its doors shut SettleHold past the ride's move (a
--     car carrying an NPC rides so: RideStart below); ticket.landed(timeout) then yields until the car's doors open at
--     to (true; false when they did not within timeout, or there is no ride) and holds them open until no NPC is left
--     in the cab (at most ExitHold s), or until ticket.out(), called when no one is stepping out; ticket.exiting() says
--     whether the car still stands open at to, and ticket.exits = n CFrames on to's floor in front of its doors
--     (Lifts.front), facing out, where the caller sets any guest still in the car once it no longer is. The car then
--     serves its car calls, any player's included, or stays idle.
--     With bank = Kit.Lifts.Service.Bank (a rider ticket: a server riding the service car, 6b2's 181), floor and to
--     must both be Kit.Lifts.Service.Floors (else an error; nil when either is not live): the call is the service
--     bank's, way toward to, every rider leaving floor that way sharing it, and the ticket is the same, its spots
--     inside the service car behind its landing door at floor (that floor's face: Lifts.serviceDoors) and its exits
--     in front of the door at to. The kitchen's trays (ServiceLift) ride the same car meanwhile: a tray's car call and
--     the rider's go to the one car, and a load during the boarding hold leaves the hold as it is.
--   - A rider's floor or close request (LiftRequest) ends every NPC ticket's hold on that car at once, an arrival's
--     reservation included (Dispatch.overrule), and the car takes none again till its doors shut: a player is never
--     kept waiting on NPCs.
--   - Someone in the doorway of open or closing doors keeps them open (Dispatch.blocked; Lifts.holdsDoor); a rider
--     whose root is in the Cab, its body over the door line at the cab's front edge, does not. A player may hold the
--     doors so; an NPC never past its party's boarding hold (Life sets any in the doorway off it as the hold ends).
--   - Every wait honours its timeout, so nothing strands. A ticket nobody hands back lets its car go: a boarding hold
--     after BoardHold, a landed one after ExitHold, an arrival after timeout + OpenHold (opening it first if it was
--     still held shut).
--   - No rider appears in an open car: the arrivals' guests stand in the shut car before ticket.open, and a ride
--     carrying any NPC body or cargo lands shut SettleHold past its move (RideStart below).
--   - A car kept for a player (Dispatch's rider keep: it arrived with them aboard and no car call or locked hall call
--     left, StrandTimeout s at most) gives no ticket: Lifts.depart presses its call again for another car.
--   - Lifts.assignedCar(floor, dir) -> string? the number (Kit.Lifts.Numbers) of the car the NPC parties' own call at
--     floor way dir is locked to (or served by, while a party still waits for its doors to open), nil while no party's
--     call waits there or it has no car yet. A passenger car's number is its door's index in Lifts.doors; never the
--     service lift's: it reads the passenger banks' party calls only, never a rider ticket's. A party waits by that
--     car's door (HouseRules.lobbySpots).
--
-- The cars. Lifts.doors(Plan) lists the six doors in Build/Core.luau's order (the west bank from the south, then the
-- east); car i (Kit.Lifts.CarName .. i) stands behind door i in its shaft (Lifts.shaft), built by LiftBuild into
-- Workspace.<Kit.Lifts.Folder> at Lifts.start with the call panels and landing displays of every floor whose lobby
-- (Kit.Lifts.Floors[key].lobby: a path under Workspace.Dalbit.Building, else under Workspace) is built; the other
-- floors are left out. The service car (Kit.Lifts.Service.CarName) fills SVC_LIFT (Lifts.serviceShaft), built there too
-- with a call panel beside its door on each of its floors. Every car starts at Kit.Lifts.MAIN. A car's floor is flush
-- with its landing's; it moves only by PivotTo, never visibly: at a ride's end with everyone inside (the stationary
-- ride), and empty when summoned. Whatever is parented under a car's model (the service car's trays) moves with it.
--
-- Each Heartbeat the dispatches step (time is workspace:GetServerTimeNow(), the clients' clock too) and their events
-- act:
--   DoorsOpening / DoorsClosed   the car's leaves onto that floor and its landing's leaves there stop and start
--                                colliding (they never move on the server: each client slides or raises them,
--                                LiftClient); DoorsOpening ends the last ride's arrival wait (a later Loaded for it
--                                is ignored)
--   DoorsOpen                    the service bank's opened signal fires (Lifts.service: ServiceLift's Arrived)
--   RideStart                    the hum plays; the players aboard are noted with their places in the cab (moveTo
--                                carries them even if the server no longer sees them aboard at RideEnd: a lagging
--                                client); the destination streams to every player inside while the ride runs (the
--                                car's landing there an added replication focus, and a RequestStreamAroundAsync),
--                                the car loading (Dispatch.loading) until each of them still in the game, alive, has
--                                reported it streamed in (LiftRequest's Loaded for this ride, the car state's Ride)
--                                and, when it carries an NPC (its root in the Cab) or cargo (a tray under its model),
--                                until SettleHold past RideEnd's move (loadRide, arrive): it lands with its doors shut
--                                till then, ArrivalLoadMax at most from RideEnd
--   RideEnd                      the car and everyone aboard move by the ride's height (the settle's SettleHold starts);
--                                the riders' added focus comes off (their characters stand there now); the hum
--                                stops; the chime plays. Each player carried is remembered with their place in the cab
--                                until the car next leaves or they step out
--   Strand                       the rider keep ran out: every player still aboard is set out in front of the
--                                car's landing door (Lifts.front), facing into the hall
--   HallServed                   an NPC party call's car, when the call was locked and served in one input
-- Aboard: a player any part of whom is in the car's Cab, or whose root is over the cab's floor within AboardReach
-- (mid-jump; Lifts.aboard); an NPC whose root is in the Cab. Every Scan s: who is aboard each car (occupied; whether a
-- player is: Dispatch.aboard; each player's LiftCar attribute; whether any NPC is) and who stands in each open or closing doorway, root outside the Cab (blocked); then the NPC
-- tickets whose holds have ended are let go. A body in a doorway holds the doors DoorHoldMax s at most from entering
-- it (Lifts.doorBlocks: it counts till Dwell short of that, and the dwell it last restarted runs out at DoorHoldMax),
-- then no more until it has left the doorway and come back, whatever the doors do meanwhile; nobody is pushed. The void net, in the same Scan: a player whose root is in a shaft
-- (Lifts.void: in its footprint at a landing, VoidDepth under a live floor to AboardReach over it, and not within
-- AboardReach over its car's floor) is set back in the cab that
-- carried them while it still stands at that floor (a lagging client's stale position after the ride's move), else in
-- front of that car's landing door on the nearest of its bank's floors (Lifts.nearest).
-- The buttons (LiftBuild's panels) are lit here, on the server, which replicates, by LiftBuild.light: a call panel's
-- button per way while its bank's hall call that way waits at its floor; a car panel's floor button while that floor
-- is one of the car's calls (a player's or an NPC ticket's), its open button while the doors open and its close button
-- while they close. Each call panel has a ProximityPrompt per way (LiftBuild's panel.prompts[way]): Dispatch.hall that
-- way.
--
-- To the clients (ReplicatedStorage.DalbitLifts; the cars stream, so their state is not on their models):
--   Config (Configuration): Floors (the live floor keys, lowest first, comma-separated), N_<key>, Ko_<key>, En_<key>
--     per floor; LeafTag, DisplayTag, CallTag, PlayerAttribute, RideFar, HeldAttribute, HeldTag, HeldPulse,
--     InvertStates, LoadQuiet, LoadQuietMost; every Kit.Lifts.Hud and Kit.Lifts.Rumble entry; HeldOff and HeldLit (the held strips' colours,
--     Kit.Finish.LiftHeldOff and LiftHeldLit). The HUD's look is the house UI kit's (ReplicatedStorage.DalbitDisplay,
--     Kit.Display).
--   Cars.<car> (Configuration per car): Bank; Number (its car number, Kit.Lifts.Numbers); Floors (its bank's floors,
--     lowest first, comma-separated: the HUD's floor buttons); Floor (where it stands; a ride's start floor while
--     riding), Dir (1, -1, 0), Riding, RideFrom, RideTo, RideT0, RideDuration (riding only); Ride (the ride's number,
--     from its start while its arrival waits: loadRide); Loading (landed, the doors shut till the ride's arrival is
--     ready); DoorState (Closed, Opening, Open, Closing),
--     DoorT0, DoorFrom (the fraction open at DoorT0), DoorDuration (Opening and Closing); Calls (its lit car calls,
--     comma-separated); <Kit.Lifts.HeldAttribute> (Config's HeldAttribute names it): true while the doors are held
--     open (Dispatch.state's held: an NPC party's hold, a reserved car, a reopen, or open past the plain dwell), false
--     once they start to close.
--   <Kit.Lifts.HallsName> (Configuration): every bank's hall lamps, attribute <bank>_<floor>_<Kit.Lifts.Ways[dir]>
--     (West_150_Up): the name of the car the call is locked to (it never changes while lit) or that served it, till
--     that car's doors begin to close there (Dispatch.shown: a call a car standing open takes at once names it too),
--     "" while lit and unassigned, absent otherwise. The call buttons go out as the call is served (Dispatch.lit).
--   LiftRequest (RemoteEvent): client -> server (car, action, floor), action "Floor" (with floor, one of its bank's),
--     "Open" or "Close", honoured only while the player is aboard that car; or (car, "Loaded", ride): the player's
--     client has that ride's destination streamed in (LiftClient), taken only while the car's arrival waits on that
--     ride and that player.
--   Leaves and their seam strips (tagged LeafTag): LiftCar, LiftSlide (the world offset fully open: sideways for the
--     passenger leaves, straight up for the service lift's, LiftBuild.rise), and LiftFloor (a landing's) or LiftShut (a
--     car's: its shut CFrame in its Cab's frame); a service car gate and its stiffeners also LiftServes (the floors
--     whose landing door its wall meets, comma-separated). Displays (tagged DisplayTag): LiftCar, and
--     LiftFloor (a landing's). Held strips (tagged HeldTag): LiftCar, and LiftFloor (a landing's). Call panels (tagged
--     CallTag): Lit (either way's hall call waits there).
--   Players: the LiftCar attribute (Kit.Lifts.PlayerAttribute) while they are aboard a car (the Scan).
--     A player with it set is a rider: their client turns every call panel's prompt off, and the server ignores a call
--     panel triggered by them. The NPCs' tickets call through Dispatch, not the prompts, so riders' calls alone are
--     ignored.
-- Mirror of studio/lifts/Lifts.luau in the project folder (ServerScriptService.DalbitLifts.Lifts).
local Lifts = {}

-- ---------------------------------------------------------------- pure
-- (plain numbers, so the offline tests drive them)

-- A lift door, landing and car: { axis ("x": its wall's normal runs along plan x, the door along y; "y": the normal
-- along y, the door along x), face (the landing wall's hall face, along the normal), inward (+1 or -1 along the normal,
-- into the hall), a0, a1 (its span along the wall), mid }. The passenger doors also carry index and x (their wall's
-- middle). Lifts.at turns a door's (u, v) (u along its normal, v along the wall) into a plan point.
function Lifts.at(door, u: number, v: number): { number }
	if door.axis == "y" then
		return { v, u }
	end
	return { u, v }
end

-- the six lift doors (the passenger banks'), each across plan x
function Lifts.doors(plan): { any }
	local lx0, ly0, lx1 = plan.LOBBY[1], plan.LOBBY[2], plan.LOBBY[3]
	local lw = plan.LOBBY_WALL
	local jamb = (plan.LIFT_SIZE - plan.LIFT_DOOR) / 2
	local out = {}
	for _, wall in { { x = lx0 - lw / 2, face = lx0, inward = 1 }, { x = lx1 + lw / 2, face = lx1, inward = -1 } } do
		for i = 0, plan.LIFTS_PER_BANK - 1 do
			local a0 = ly0 + i * plan.LIFT_PITCH + jamb
			table.insert(out, {
				index = #out + 1,
				axis = "x",
				x = wall.x,
				face = wall.face,
				inward = wall.inward,
				a0 = a0,
				a1 = a0 + plan.LIFT_DOOR,
				mid = a0 + plan.LIFT_DOOR / 2,
			})
		end
	end
	return out
end

-- a door index: a random shut one (openUntil[i] <= now), else the one shutting soonest (phase 6a's door choice)
function Lifts.pick(openUntil: { number }, now: number, rng): number
	local shut, soonest, soonestAt = {}, 1, math.huge
	for i, t in openUntil do
		if t <= now then
			table.insert(shut, i)
		elseif t < soonestAt then
			soonest, soonestAt = i, t
		end
	end
	if #shut > 0 then
		return shut[rng:NextInteger(1, #shut)]
	end
	return soonest
end

-- n plan points in front of door in its hall (cfg: FrontStep, SpotGap, SpotRow): rows across the door (along its
-- wall), the first FrontStep from the landing wall's face, each next row SpotGap further into the hall
function Lifts.front(door, n: number, cfg): { { number } }
	local out = {}
	for i = 1, n do
		local row = (i - 1) // cfg.SpotRow
		local inRow = math.min(cfg.SpotRow, n - row * cfg.SpotRow)
		local col = (i - 1) % cfg.SpotRow
		local u = door.face + door.inward * (cfg.FrontStep + row * cfg.SpotGap)
		-- across, inward turned a quarter: the west bank's first spot is its southmost, the east bank's its northmost
		local v = door.mid + door.inward * (col - (inRow - 1) / 2) * cfg.SpotGap
		table.insert(out, Lifts.at(door, u, v))
	end
	return out
end

-- the plan direction out of door's landing into its hall: { x, y }
function Lifts.outward(door): { number }
	return Lifts.at(door, door.inward, 0)
end

-- The car behind door, in plan x and y (cfg: CarGap, CarWall, CarFront). Its shaft runs from the lobby wall's back face
-- to the core wall's inner face, LIFT_SIZE wide about the door's middle; the car fills it less CarGap front and back.
--   out            the plan x direction from the lobby into the car (-door.inward)
--   front, back    the car's outer faces (x); frontIn: the front wall's inner face, the door line; backIn: the back
--                  wall's inner face
--   y0, y1         the car's sides (y), yIn0 and yIn1 the side walls' inner faces
--   leaves         the spans of the car's two door leaves along y, { {a0, mid}, {mid, a1} }: meeting at the door's
--                  middle, so the shut doors leave no sightline out of the cab (LiftBuild stops the first leaf
--                  Kit.Lifts.Seam's w short of it and fills the gap with the seam strip); each as wide as the jamb
--                  beside it (open, it parks in that jamb, COPLANAR_SET past it: LiftBuild.slide)
--   outer, inner   the car's plan rect {x0, y0, x1, y1} (its outer faces) and its cab's (the walls' inner faces), as
--                  every car's (Lifts.serviceShaft): what Lifts.inShaft, Lifts.aboard and Lifts.depth read
function Lifts.shaft(plan, door, cfg)
	local out = -door.inward
	local front = door.face + out * (plan.LOBBY_WALL + cfg.CarGap)
	local core = if out < 0 then plan.CORE[1] + plan.CORE_WALL else plan.CORE[3] - plan.CORE_WALL
	local back = core - out * cfg.CarGap
	local y0, y1 = door.mid - plan.LIFT_SIZE / 2, door.mid + plan.LIFT_SIZE / 2
	local frontIn, backIn = front + out * cfg.CarFront, back - out * cfg.CarWall
	return {
		outer = { math.min(front, back), y0, math.max(front, back), y1 },
		inner = { math.min(frontIn, backIn), y0 + cfg.CarWall, math.max(frontIn, backIn), y1 - cfg.CarWall },
		out = out,
		front = front,
		frontIn = front + out * cfg.CarFront,
		back = back,
		backIn = back - out * cfg.CarWall,
		y0 = y0,
		y1 = y1,
		yIn0 = y0 + cfg.CarWall,
		yIn1 = y1 - cfg.CarWall,
		leaves = { { door.a0, door.mid }, { door.mid, door.a1 } },
	}
end

-- The cab of the car s (Lifts.shaft's or Lifts.serviceShaft's: its inner rect) seen through door, one of its landing
-- doors, along the door's normal (u, as Lifts.at's): out (+1 or -1, from the landing into the car: -door.inward),
-- frontIn (the door wall's inner face, the door line) and backIn (the opposite wall's inner face)
function Lifts.depth(door, s): (number, number, number)
	-- the inner rect's low and high edges along the normal: {x0, y0, x1, y1}
	local edge = if door.axis == "y" then 2 else 1
	local lo, hi = s.inner[edge], s.inner[edge + 2]
	if door.inward > 0 then
		return -1, hi, lo
	end
	return 1, lo, hi
end

-- Up to n plan points inside the car s behind door (cfg: Step, SpotGap, SpotRow): rows across the car (along the
-- door's wall), the first Step in from the door line, each next row SpotGap further in, as many rows as stand Step
-- clear of the back wall; across, SpotGap apart about the door's middle.
function Lifts.cab(door, s, n: number, cfg): { { number } }
	local out, frontIn, backIn = Lifts.depth(door, s)
	local depth = math.abs(backIn - frontIn)
	local rows = math.max(1, (depth - 2 * cfg.Step) // cfg.SpotGap + 1)
	n = math.min(n, rows * cfg.SpotRow)
	local list = {}
	for i = 1, n do
		local row = (i - 1) // cfg.SpotRow
		local inRow = math.min(cfg.SpotRow, n - row * cfg.SpotRow)
		local col = (i - 1) % cfg.SpotRow
		local u = frontIn + out * (cfg.Step + row * cfg.SpotGap)
		local v = door.mid + out * (col - (inRow - 1) / 2) * cfg.SpotGap
		table.insert(list, Lifts.at(door, u, v))
	end
	return list
end

-- Up to n boarding spots (plan points) inside the car s behind door, each SpotGap clear of every body already there
-- (taken: plan points, the cab's riders and other parties' spots) and of the spots chosen before it, as the party's
-- own spots stand apart (cfg: Step, SpotGap, SpotRow, BoardPitch). The party's own spots (Lifts.cab, in order) are kept
-- where they are clear; each that is not gives way to the nearest clear point of the cab's floor grid (BoardPitch
-- apart, from the first spot row to Step short of the back wall, and across between the outermost spots); with no
-- clear point left a spot is dropped, so there are fewer than n.
function Lifts.board(door, s, n: number, taken: { { number } }, cfg): { { number } }
	local own = Lifts.cab(door, s, n, cfg)
	local chosen = {}
	-- floating-point slack only: points exactly SpotGap apart (the party's own spots) count as clear
	local least = cfg.SpotGap - 1e-6
	local function clear(p): boolean
		for _, list in { taken, chosen } do
			for _, q in list do
				if math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2) < least then
					return false
				end
			end
		end
		return true
	end
	local given = {}
	for i, p in own do
		if clear(p) then
			given[i] = p
			table.insert(chosen, p)
		end
	end
	local out, frontIn, backIn = Lifts.depth(door, s)
	local depth = math.abs(backIn - frontIn)
	local half = (cfg.SpotRow - 1) / 2 * cfg.SpotGap
	local grid = {}
	for row = 0, math.max(0, (depth - 2 * cfg.Step) // cfg.BoardPitch) do
		local u = frontIn + out * (cfg.Step + row * cfg.BoardPitch)
		for col = 0, 2 * half // cfg.BoardPitch do
			table.insert(grid, Lifts.at(door, u, door.mid - half + col * cfg.BoardPitch))
		end
	end
	for i, p in own do
		if not given[i] then
			local best, bestD = nil, math.huge
			for _, g in grid do
				local d = math.sqrt((g[1] - p[1]) ^ 2 + (g[2] - p[2]) ^ 2)
				if d < bestD and clear(g) then
					best, bestD = g, d
				end
			end
			if best then
				given[i] = best
				table.insert(chosen, best)
			end
		end
	end
	local list = {}
	for i = 1, #own do
		if given[i] then
			table.insert(list, given[i])
		end
	end
	return list
end

-- whether a body holds a car's doors open (the door line): its root's bounds touch the doorway and its root's centre
-- is not in the Cab (a rider at the cab's front edge, its body over the door line, does not)
function Lifts.holdsDoor(touchesDoorway: boolean, centreInCab: boolean): boolean
	return touchesDoorway and not centreInCab
end

-- whether the bodies in a doorway hold its doors (the door hold cap): each body (a key in present) holds them for max
-- seconds from when it entered the doorway, then no more until it has left it and come back. since (key -> when it
-- entered) is the doorway's memory: updated here, a body not present forgotten
function Lifts.doorHold(since: { [any]: number }, present: { any }, now: number, max: number): boolean
	local here = {}
	local holds = false
	for _, key in present do
		here[key] = true
		since[key] = since[key] or now
		if now - since[key] < max then
			holds = true
		end
	end
	for key in since do
		if not here[key] then
			since[key] = nil
		end
	end
	return holds
end

-- whether a Scan's doorway bodies (present) block car's doors (Dispatch.blocked), the doors in state doors (Dispatch's:
-- Closed, Opening, Open or Closing). Each body counts from stepping into the doorway (since: Lifts.doorHold's memory)
-- till a Dwell short of DoorHoldMax (cfg), so the dwell it last restarted ends DoorHoldMax after it stepped in. The
-- memory is kept whatever the doors do (a call or an NPC hold reopening them, the doors shutting on a body left in the
-- doorway): only a body leaving the doorway starts its count again
function Lifts.doorBlocks(since: { [any]: number }, present: { any }, doors: string, now: number, cfg): boolean
	local holds = Lifts.doorHold(since, present, now, cfg.DoorHoldMax - cfg.Dwell)
	return holds and (doors == "Open" or doors == "Closing")
end

-- seconds of the ride from floor a to floor b (cfg: Floors with n, NearFloors, RideNear, RideFar)
function Lifts.ride(cfg, a: string, b: string): number
	local near = math.abs(cfg.Floors[a].n - cfg.Floors[b].n) <= cfg.NearFloors
	return if near then cfg.RideNear else cfg.RideFar
end

-- whether plan point p is in plan rect r {x0, y0, x1, y1}, edges included
local function within(r: { number }, p: { number }): boolean
	return p[1] >= r[1] and p[1] <= r[3] and p[2] >= r[2] and p[2] <= r[4]
end

-- whether a body is aboard the car in shaft s: any part of it touches the Cab (touches), or its root is over the cab's
-- floor (s.inner) at plan point p, h over it, from 0 to reach (mid-jump: its root's place alone, the body above the Cab)
function Lifts.aboard(s, touches: boolean, p: { number }, h: number, reach: number): boolean
	if touches then
		return true
	end
	return within(s.inner, p) and h >= 0 and h <= reach
end

-- whether plan point p is in shaft s's footprint (s.outer: the car's outer faces). Where the car is not, this is the
-- shaft's void
function Lifts.inShaft(s, p: { number }): boolean
	return within(s.outer, p)
end

-- whether a root at plan point p, level z, is in shaft s's void: in its footprint, at a landing (from depth under a live
-- floor's level, levels: key -> level, to reach over it), and not within reach over the floor of its car (at level
-- carZ): where a cab has gone, or under its floor. Elsewhere up the column (a roof between floors) is not the shaft's
function Lifts.void(s, p: { number }, z: number, carZ: number, reach: number, levels: { [string]: number },
	depth: number): boolean
	if not Lifts.inShaft(s, p) or (z >= carZ and z <= carZ + reach) then
		return false
	end
	for _, level in levels do
		if z >= level - depth and z <= level + reach then
			return true
		end
	end
	return false
end

-- the key of the floor nearest level z (levels: floor key -> its level), the lower on a tie
function Lifts.nearest(levels: { [string]: number }, z: number): string?
	local best, bestD = nil, math.huge
	for key, level in levels do
		local d = math.abs(z - level)
		if d < bestD or (d == bestD and best and level < levels[best]) then
			best, bestD = key, d
		end
	end
	return best
end

-- the core's outer faces (Core.floor's names): the axis of the face's normal, which way is out of the core along it,
-- and which of plan.CORE's edges it is
local CORE_FACES = table.freeze({
	west = { axis = "x", inward = -1, edge = 1 },
	south = { axis = "y", inward = -1, edge = 2 },
	east = { axis = "x", inward = 1, edge = 3 },
	north = { axis = "y", inward = 1, edge = 4 },
})

-- The service lift's landing doors (cfg.Service; Kit.Lifts), one per floor it stops at: floor key -> a lift door (as
-- Lifts.doors') in the core's outer face that floor's landing names, its span that face's (Service.Doors), its hall
-- outside the core; core: the face's name
function Lifts.serviceDoors(plan, cfg): { [string]: any }
	local sv = cfg.Service
	local out = {}
	for _, key in sv.Floors do
		local face = sv.Landings[key].face
		local f, span = CORE_FACES[face], sv.Doors[face]
		out[key] = { axis = f.axis, face = plan.CORE[f.edge], inward = f.inward, a0 = span[1], a1 = span[2],
			mid = (span[1] + span[2]) / 2, core = face }
	end
	return out
end

-- The service car (cfg: CarGap, CarFront, CarWall, Service): plan.SVC_LIFT less CarGap all round (outer, its outer
-- faces); its cab (inner) inside its walls, CarFront thick on each face with a landing door on one of its floors (the
-- door's gate rises in it), CarWall on the others; fronts: those faces' names -> true. A door face stands CarGap off
-- the core wall's inner face, so each doorway crosses only the core wall and the gap.
function Lifts.serviceShaft(plan, cfg)
	local r, g = plan.SVC_LIFT, cfg.CarGap
	local fronts = {}
	for _, key in cfg.Service.Floors do
		fronts[cfg.Service.Landings[key].face] = true
	end
	local outer = { r[1] + g, r[2] + g, r[3] - g, r[4] - g }
	local function wall(face: string): number
		return if fronts[face] then cfg.CarFront else cfg.CarWall
	end
	for face in fronts do
		local f = CORE_FACES[face]
		local inside = plan.CORE[f.edge] - f.inward * plan.CORE_WALL -- the core wall's inner face
		assert(math.abs(outer[f.edge] + f.inward * g - inside) < 1e-6,
			"Lifts.serviceShaft: SVC_LIFT's " .. face .. " side is not on the core wall")
	end
	local inner = { outer[1] + wall("west"), outer[2] + wall("south"), outer[3] - wall("east"), outer[4] - wall("north") }
	return { outer = outer, inner = inner, fronts = fronts }
end

-- The banks Lifts.start runs on the live floors (keys, lowest first): each { name, cars (its car names, in order),
-- floors (the live floors it serves, lowest first), tickets (6a's NPC party tickets, arrive and a passenger depart,
-- choose among it), home (where its cars start, cfg.MAIN), doors (a passenger bank's: its cars' Lifts.doors indices),
-- service (the service bank) }. The passenger banks (cfg.Banks, plan.LIFTS_PER_BANK cars each, cfg.CarName .. i behind
-- door i) serve every live floor and take tickets; the service bank (cfg.Service: one car) serves its own floors that
-- are live, takes only the rider tickets depart names it for, and is left out while fewer than two of them are live.
function Lifts.banks(plan, cfg, live: { string }): { any }
	local out = {}
	for b, name in cfg.Banks do
		local cars, doors = {}, {}
		for k = 1, plan.LIFTS_PER_BANK do
			local i = (b - 1) * plan.LIFTS_PER_BANK + k
			table.insert(cars, cfg.CarName .. i)
			table.insert(doors, i)
		end
		table.insert(out, { name = name, cars = cars, doors = doors, floors = table.clone(live), tickets = true,
			home = cfg.MAIN })
	end
	local sv = cfg.Service
	local floors = {}
	for _, key in live do
		if table.find(sv.Floors, key) then
			table.insert(floors, key)
		end
	end
	if #floors >= 2 then
		assert(table.find(floors, cfg.MAIN), "Lifts.banks: the service lift does not stop at its home floor")
		table.insert(out, { name = sv.Bank, cars = { sv.CarName }, floors = floors, tickets = false, home = cfg.MAIN,
			service = true })
	end
	return out
end

-- A departing party's hall call way at floor (one of floors, a bank's live floor keys, lowest first): toward to when it
-- is another of floors, else down (the street), or up on the lowest floor
function Lifts.way(floors: { string }, floor: string, to: string?): number
	local at = table.find(floors, floor)
	assert(at, "Lifts.way: " .. tostring(floor) .. " is not one of the bank's floors")
	local t = if to then table.find(floors, to) else nil
	if t and t ~= at then
		return if t > at then 1 else -1
	end
	return if at > 1 then -1 else 1
end

-- The way a call at floor (one of floors, lowest first) is made to fetch a car standing at (or riding to) at: toward
-- it; when it is at floor, either way the floor's panel offers (up, else down on the top floor)
function Lifts.toward(floors: { string }, floor: string, at: string): number
	local f, c = table.find(floors, floor), table.find(floors, at)
	assert(f and c, "Lifts.toward: " .. tostring(floor) .. " or " .. tostring(at) .. " is not one of the bank's floors")
	if c ~= f then
		return if c > f then 1 else -1
	end
	return if f < #floors then 1 else -1
end

-- ---------------------------------------------------------------- the runtime
if not script then
	return Lifts -- the offline tests: the pure part only
end

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local Dispatch = require(script.Parent:WaitForChild("Dispatch"))
local LiftBuild = require(script.Parent:WaitForChild("LiftBuild"))

local Plan = Kit.Plan
local L = Kit.Lifts
local DOORS = Lifts.doors(Plan)

-- LiftRequest's actions and the door states (Dispatch's), shared with LiftClient
local ACTION_FLOOR, ACTION_OPEN, ACTION_CLOSE, ACTION_LOADED = "Floor", "Open", "Close", "Loaded"
local OPEN, OPENING, CLOSING, CLOSED = "Open", "Opening", "Closing", "Closed"
-- the car state attributes LiftClient reads, in Dispatch.state's terms
local STATE_KEYS = {
	Floor = "floor", Dir = "dir", Riding = "riding", RideFrom = "from", RideTo = "to", RideT0 = "t0",
	RideDuration = "duration", DoorState = "doors", DoorT0 = "doorT0", DoorFrom = "doorFrom",
	DoorDuration = "doorDuration", Loading = "loading",
}
STATE_KEYS[L.HeldAttribute] = "held"
-- plan x and y of a world point (Kit.world's inverse on the ground plane)
local ORIGIN = Kit.world(0, 0, 0)
local EAST, NORTH = Kit.world(1, 0, 0) - ORIGIN, Kit.world(0, 1, 0) - ORIGIN
local function planXY(v: Vector3): { number }
	local d = v - ORIGIN
	return { d:Dot(EAST), d:Dot(NORTH) }
end
local UP = Kit.world(0, 0, 1) - ORIGIN
local function planZ(v: Vector3): number
	return (v - ORIGIN):Dot(UP)
end

local started, ready = false, false
local live = {} -- floor key -> true for the floors the lifts serve
-- { name, d (Dispatch), cars, panels (floor -> panel record), floors (its live floors, lowest first), serves (floor ->
-- true for those), levels (floor -> its level, for Lifts.void and Lifts.nearest), tickets (arrive and a passenger depart
-- choose among it), service (the service bank), opened (the service bank's BindableEvent: (floor) as its car's doors
-- finish opening) }
local banks = {}
-- car name -> record (LiftBuild's car plus bank, doors (floor -> its landing door, Lifts.doors' or Lifts.serviceDoors'),
-- shaft, state, shown, at, landing, fixtures (carriesCargo), loads, arrival and focus (loadRide))
local cars = {}
local tickets = {} -- NPC ticket record -> true
-- the NPC parties' hall calls, callKey -> { key, bank, floor, dir, car (its name, once known), t0 (when it was last
-- pressed), parties (how many parties wait on it) }: every party departing one floor one way shares one call, on one
-- passenger bank, or on the service bank for its riders (Lifts.depart)
local partyCalls = {}

-- a party call's key: "<floor>_<Ways[dir]>" on the passenger banks (one call across both, Lifts.assignedCar's), the
-- service bank's lamp name (Kit.Lifts.hallName) for its riders, which Lifts.assignedCar never reads
local function callKey(service, floor: string, dir: number): string
	return if service then L.hallName(service.name, floor, dir) else floor .. "_" .. L.Ways[dir]
end
local halls = nil -- ReplicatedStorage.DalbitLifts' HallsName Configuration (clientSide)
local carried = {} -- player -> { car, floor, offset (their root in the Cab's frame) }: carried by a ride's move
local clock = 0 -- the last time handed to the dispatches

-- the server clock, never going backwards (Dispatch asserts it). Every Dispatch call reads it at the call: a time read
-- earlier is never passed on, since any call in between (a ticket's finish) may have handed the dispatch a later one
local function now(): number
	clock = math.max(clock, workspace:GetServerTimeNow())
	return clock
end

-- an instance under root by a dotted path, or nil
local function find(root: Instance, path: string): Instance?
	local node = root
	for _, name in string.split(path, ".") do
		node = node and node:FindFirstChild(name)
	end
	return node
end

-- waits until done() or the os.clock deadline, polling every Scan; whether done() came true
local function waitFor(done: () -> boolean, deadline: number): boolean
	while not done() do
		if os.clock() >= deadline then
			return false
		end
		task.wait(L.Scan)
	end
	return true
end

-- the root parts of characters (players and NPCs: any model with a Humanoid) in the box cf, size; model -> root
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = false
local function rootsIn(cf: CFrame, size: Vector3): { [Model]: BasePart }
	local out = {}
	for _, part in workspace:GetPartBoundsInBox(cf, size, overlap) do
		local model = part.Parent
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.RootPart == part then
			out[model] = part
		end
	end
	return out
end

-- whether world point p is inside part's box
local function inside(part: BasePart, p: Vector3): boolean
	local q = part.CFrame:PointToObjectSpace(p)
	local h = part.Size / 2
	return math.abs(q.X) <= h.X and math.abs(q.Y) <= h.Y and math.abs(q.Z) <= h.Z
end

-- the characters (models with a Humanoid) any of whose parts are in the box cf, size (an accessory's handle included):
-- model -> its root
local function bodiesIn(cf: CFrame, size: Vector3): { [Model]: BasePart }
	local out = {}
	for _, part in workspace:GetPartBoundsInBox(cf, size, overlap) do
		local model = part:FindFirstAncestorWhichIsA("Model")
		while model and not model:FindFirstChildOfClass("Humanoid") do
			model = model:FindFirstAncestorWhichIsA("Model")
		end
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if model and humanoid and humanoid.RootPart then
			out[model] = humanoid.RootPart
		end
	end
	return out
end

-- everyone aboard car: model -> root. A player by Lifts.aboard (any part of them in the Cab, or their root over its
-- floor within AboardReach: mid-jump); an NPC by its root in the Cab
local function aboardIn(car): { [Model]: BasePart }
	local out = {}
	for model, root in rootsIn(car.cab.CFrame, car.cab.Size) do
		if not Players:GetPlayerFromCharacter(model) then
			out[model] = root
		end
	end
	local touching = bodiesIn(car.cab.CFrame, car.cab.Size)
	local carZ = L.Floors[car.at].z
	for _, player in Players:GetPlayers() do
		local model = player.Character
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		local root = humanoid and humanoid.RootPart
		if model and root and Lifts.aboard(car.shaft, touching[model] ~= nil, planXY(root.Position),
			planZ(root.Position) - carZ, L.AboardReach) then
			out[model] = root
		end
	end
	return out
end

local function stateOf(car)
	return Dispatch.state(car.bank.d, car.name)
end

-- car's doorway onto floor's landing (LiftBuild's: { leaves, zone, zoneSize, serves }): a passenger car's one, the
-- service car's in the wall whose door meets floor's
local function doorwayAt(car, floor: string)
	for _, way in car.doorways do
		if not way.serves or way.serves[floor] then
			return way
		end
	end
	error("Lifts: " .. car.name .. " has no doorway onto " .. floor)
end

-- the roots whose bounds touch car's doorway where it stands (the door line's box: model -> root)
local function inDoorway(car): { [Model]: BasePart }
	local way = doorwayAt(car, car.at)
	return rootsIn(car.cab.CFrame * way.zone, way.zoneSize)
end

-- whether a body (its root) holds car's doors open (Lifts.holdsDoor)
local function inDoor(car, root: BasePart): boolean
	local model = root.Parent
	local touches = model ~= nil and inDoorway(car)[model :: Model] == root
	return Lifts.holdsDoor(touches, inside(car.cab, root.Position))
end

-- the car's leaves onto floor and its landing's leaves there collide (doors shut) or not (open, opening or closing)
local function collide(car, floor: string, on: boolean)
	for _, leaf in doorwayAt(car, floor).leaves do
		leaf.CanCollide = on
	end
	for _, leaf in car.landing[floor] or {} do
		leaf.CanCollide = on
	end
end

-- the players among riders (aboardIn(car)) with their roots' places in car's Cab's frame: model -> offset (RideStart's
-- record)
local function boardedIn(riders: { [Model]: BasePart }, car): { [Model]: CFrame }
	local out = {}
	for model, root in riders do
		if Players:GetPlayerFromCharacter(model) then
			out[model] = car.cab.CFrame:ToObjectSpace(root.CFrame)
		end
	end
	return out
end

-- moves the car to floor by PivotTo, and everyone aboard (aboardIn) by the same height, keeping their place in the car.
-- A player aboard as the ride started (car.boarded) whom the server no longer sees aboard (a lagging client's stale
-- position: the doors were shut all ride) is set at their place in the cab as it started, so they ride with it
local function moveTo(car, floor: string)
	if car.at == floor then
		return
	end
	local rise = Vector3.new(0, L.Floors[floor].z - L.Floors[car.at].z, 0)
	local riders = aboardIn(car)
	car.model:PivotTo(car.model:GetPivot() + rise)
	for model, root in riders do
		model:PivotTo(model:GetPivot() + rise)
	end
	for model, offset in car.boarded or {} do
		local humanoid = model.Parent and model:FindFirstChildOfClass("Humanoid")
		local root = humanoid and humanoid.Health > 0 and humanoid.RootPart
		if not riders[model] and root then
			model:PivotTo(car.cab.CFrame * offset * root.CFrame:ToObjectSpace(model:GetPivot()))
			root.AssemblyLinearVelocity = Vector3.zero
			riders[model] = root
		end
	end
	car.boarded = nil
	for model, root in riders do
		local player = Players:GetPlayerFromCharacter(model)
		if player then
			carried[player] = { car = car, floor = floor, offset = car.cab.CFrame:ToObjectSpace(root.CFrame) }
		end
	end
	car.at = floor
end

-- stands a character (model, root) at cf, a CFrame on a floor: its root HipHeight and half its height over it (as the
-- staff teleport stands it), still; and streams the place in for its player
local function stand(model: Model, root: BasePart, cf: CFrame)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local lift = (if humanoid then humanoid.HipHeight else 0) + root.Size.Y / 2
	model:PivotTo((cf + Vector3.new(0, lift, 0)) * root.CFrame:ToObjectSpace(model:GetPivot()))
	root.AssemblyLinearVelocity = Vector3.zero
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		task.spawn(pcall, player.RequestStreamAroundAsync, player, cf.Position)
	end
end

-- n CFrames on floor in front of car's landing door there (Lifts.front), facing into the hall
local function exitsAt(car, floor: string, n: number): { CFrame }
	local z = L.Floors[floor].z
	local door = car.doors[floor]
	local o = Lifts.outward(door)
	local out = {}
	for k, p in Lifts.front(door, n, L) do
		out[k] = CFrame.lookAt(Kit.world(p[1], p[2], z), Kit.world(p[1] + o[1], p[2] + o[2], z))
	end
	return out
end

-- the players' characters aboard car (aboardIn): model -> root
local function playersIn(car): { [Model]: BasePart }
	local out = {}
	for model, root in aboardIn(car) do
		if Players:GetPlayerFromCharacter(model) then
			out[model] = root
		end
	end
	return out
end

-- every player in car's Cab set out in front of its doors on floor (the rider keep ran out)
local function setOut(car, floor: string)
	local list = {}
	for model, root in playersIn(car) do
		table.insert(list, { model, root })
	end
	local exits = exitsAt(car, floor, #list)
	for k, pair in list do
		carried[Players:GetPlayerFromCharacter(pair[1]) :: Player] = nil
		stand(pair[1], pair[2], exits[k])
	end
end

-- whether car carries cargo: anything parented under its model that LiftBuild did not build (the service car's trays)
local function carriesCargo(car): boolean
	for _, child in car.model:GetChildren() do
		if not car.fixtures[child] then
			return true
		end
	end
	return false
end

-- The ride starting now (RideStart, riders = aboardIn(car)): the car is loading (Dispatch.loading: it lands with its
-- doors shut, ArrivalLoadMax at most from the ride's end) until its arrival is ready (car.arrival, this ride's wait,
-- ride = car.loads, published as the car state's Ride). That waits on each player aboard until their client reports
-- the destination streamed in (LiftRequest's Loaded with this ride's number: LiftClient) and, when the car carries an
-- NPC rider or cargo, on the settle: SettleHold from the ride's move (RideEnd arms it), so every carried body and tray
-- stands in the cab before the doors open. The destination streams in while the ride runs: each player gets the car's
-- landing at the destination as an added replication focus (Player:AddReplicationFocus; their character stays one)
-- till RideEnd's move, and a RequestStreamAroundAsync there. A player who leaves, dies or respawns meanwhile is waited
-- on no more (arrive). A later ride's wait replaces an earlier one's
local function loadRide(car, to: string, duration: number, riders: { [Model]: BasePart })
	local destination = car.cab.Position + Vector3.new(0, L.Floors[to].z - L.Floors[car.at].z, 0)
	car.loads = (car.loads or 0) + 1
	local wait = { ride = car.loads, players = {}, settling = carriesCargo(car), settleAt = nil }
	local focus = car.landing[to] and car.landing[to][1]
	car.focus = { part = focus, players = {} }
	for model in riders do
		local player = Players:GetPlayerFromCharacter(model)
		if player then
			wait.players[player] = model
			if focus then
				car.focus.players[player] = true
				local ok, err = pcall(player.AddReplicationFocus, player, focus)
				if not ok then
					warn("Lifts: AddReplicationFocus failed for " .. player.Name .. ": " .. tostring(err))
				end
			end
			task.spawn(pcall, player.RequestStreamAroundAsync, player, destination, duration + L.ArrivalLoadMax)
		else
			wait.settling = true
		end
	end
	car.arrival = wait
	Dispatch.loading(car.bank.d, car.name, next(wait.players) ~= nil or wait.settling, now())
end

-- the ride's destination focus taken off player, or off every player it was added for (player nil)
local function unfocus(car, player: Player?)
	local f = car.focus
	if not f then
		return
	end
	for p in if player then { [player] = true } else table.clone(f.players) do
		if f.players[p] then
			f.players[p] = nil
			pcall(p.RemoveReplicationFocus, p, f.part)
		end
	end
end

-- car's arrival wait (loadRide), each Heartbeat and on a Loaded: the settle released SettleHold after the ride's move
-- (server clock); a player gone, dead or on a new character waited on no more; the car loaded once nothing is left
local function arrive(car)
	local w = car.arrival
	if not w then
		return
	end
	if w.settleAt and now() >= w.settleAt then
		w.settling = false
	end
	for player, model in w.players do
		local humanoid = player.Character == model and model:FindFirstChildOfClass("Humanoid")
		if not player.Parent or not humanoid or humanoid.Health <= 0 then
			w.players[player] = nil
			unfocus(car, player)
		end
	end
	if next(w.players) == nil and not w.settling then
		car.arrival = nil
		Dispatch.loading(car.bank.d, car.name, false, now())
	end
end

local function onEvent(e)
	local car = cars[e.car]
	if e.kind == "DoorsOpening" then
		collide(car, e.floor, false)
		car.arrival = nil -- loaded, or ArrivalLoadMax passed: a later Loaded for this ride is ignored
	elseif e.kind == "DoorsClosed" then
		collide(car, e.floor, true)
	elseif e.kind == "RideStart" then
		car.hum:Play()
		local riders = aboardIn(car)
		car.boarded = boardedIn(riders, car)
		loadRide(car, e.to, e.duration, riders)
		for player, rec in carried do
			if rec.car == car then
				carried[player] = nil
			end
		end
	elseif e.kind == "DoorsOpen" then
		if car.bank.opened then
			car.bank.opened:Fire(e.floor)
		end
	elseif e.kind == "RideEnd" then
		moveTo(car, e.at)
		unfocus(car) -- the riders' characters stand at the destination now: their own focus covers it
		if car.arrival and car.arrival.settling then
			car.arrival.settleAt = now() + L.SettleHold -- the carried riders stand in the cab from the move
		end
		car.hum:Stop()
		if car.chime then
			car.chime:Play()
		end
	elseif e.kind == "Strand" then
		setOut(car, e.floor)
	elseif e.kind == "HallServed" then
		-- a party call's car, when it was locked and served in one input (the lamp never named it)
		local rec = partyCalls[callKey(if car.bank.service then car.bank else nil, e.floor, e.dir)]
		if rec and rec.bank == car.bank and rec.car == nil and e.t >= rec.t0 then
			rec.car = e.car
		end
	end
end

-- the car panel's buttons from its state s: a floor's lit while it is one of the car's calls, open while the doors
-- open, close while they close; each set only when it changes
local function carButtons(car, s)
	local calls = {}
	for _, key in s.calls do
		calls[key] = true
	end
	local want = { [car.buttons.open] = s.doors == OPENING, [car.buttons.close] = s.doors == CLOSING }
	for key, button in car.buttons.floors do
		want[button] = calls[key] == true
	end
	for button, lit in want do
		if (car.lit[button] or false) ~= lit then
			car.lit[button] = lit
			LiftBuild.light(button, lit)
		end
	end
end

-- the car's state attributes, each set only when it changes, and its panel's buttons with them; an empty car standing at
-- another floor (summoned) is moved there first
local function publish(car)
	local s = stateOf(car)
	if not s.riding and s.floor ~= car.at then
		moveTo(car, s.floor)
	end
	local values = {}
	for attr, key in STATE_KEYS do
		values[attr] = s[key]
	end
	values.Calls = table.concat(s.calls, ",")
	values.Ride = car.arrival and car.arrival.ride
	if values.Calls ~= car.shown.Calls or values.DoorState ~= car.shown.DoorState then
		carButtons(car, s)
	end
	for attr, value in values do
		if car.shown[attr] ~= value then
			car.shown[attr] = value
			car.state:SetAttribute(attr, value)
		end
	end
	-- the keys absent from values (a standing car's ride, a shut car's door times) are cleared
	for attr in car.shown do
		if values[attr] == nil then
			car.shown[attr] = nil
			car.state:SetAttribute(attr, nil)
		end
	end
end

-- the call panels' buttons, each lit while its bank's hall call its way waits at their floor (the panel's Lit while
-- either does); and the bank's calls on the Halls Configuration, <bank>_<floor>_<Ways[way]> (Dispatch.shown): the car
-- the call is locked to, or that served it while its doors are open there for it (brief 26 item 10: a call taken at
-- once by a car standing open shows it too), "" lit and unassigned, absent otherwise. Each set only when it changes.
-- The buttons go out as the call is served (lit); the LEDs and the coming car's pulse read Halls
local function callButtons(bank)
	for floor, panel in bank.panels do
		for way, button in panel.buttons do
			local lit = Dispatch.lit(bank.d, floor, way)
			if (panel.lit[way] or false) ~= lit then
				panel.lit[way] = lit
				LiftBuild.light(button, lit)
			end
		end
		local any = Dispatch.lit(bank.d, floor)
		if panel.any ~= any then
			panel.any = any
			panel.part:SetAttribute("Lit", any)
		end
	end
	for _, floor in bank.floors do
		for way in L.Ways do
			local attr = L.hallName(bank.name, floor, way)
			local lamp = Dispatch.shown(bank.d, floor, way)
			if bank.halls[attr] ~= lamp then
				bank.halls[attr] = lamp
				halls:SetAttribute(attr, lamp)
			end
		end
	end
end

-- the void net for a player in no Cab: a root in a shaft's void (Lifts.void, at its bank's floors) is set back in the
-- cab that carried it while that car stands at the floor it carried them to, else in front of the shaft's door on the
-- nearest of its bank's floors
local function rescue(player: Player)
	local model = player.Character
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not (model and root) then
		carried[player] = nil
		return
	end
	local p, z = planXY(root.Position), planZ(root.Position)
	for _, car in cars do
		local levels = car.bank.levels
		if Lifts.void(car.shaft, p, z, L.Floors[car.at].z, L.AboardReach, levels, L.VoidDepth) then
			local rec = carried[player]
			if rec and rec.car.at == rec.floor then
				local cf = rec.car.cab.CFrame * rec.offset
				model:PivotTo(cf * root.CFrame:ToObjectSpace(model:GetPivot()))
				root.AssemblyLinearVelocity = Vector3.zero
			else
				carried[player] = nil
				local floor = Lifts.nearest(levels, z) :: string
				stand(model, root, exitsAt(car, floor, 1)[1])
			end
			return
		end
	end
	carried[player] = nil -- out of every cab and every shaft: stepped out
end

-- who is in each Cab (occupied, the players' LiftCar, and whether any NPC is: car.npcs) and who stands in each open or
-- closing doorway (blocked: a body in the doorway whose root is not in the Cab)
local function scan()
	local inCar = {}
	for _, car in cars do
		local riders = aboardIn(car)
		Dispatch.occupied(car.bank.d, car.name, next(riders) ~= nil)
		car.npcs = false
		local players = false
		for model in riders do
			local player = Players:GetPlayerFromCharacter(model)
			if player then
				inCar[player] = car.name
				players = true
			else
				car.npcs = true
			end
		end
		Dispatch.aboard(car.bank.d, car.name, players, now())
		-- the doorway's bodies whatever the doors do, so a reopen or a shutting never restarts a body's count
		local present = {}
		for model, root in inDoorway(car) do
			if Lifts.holdsDoor(true, inside(car.cab, root.Position)) then
				table.insert(present, model)
			end
		end
		car.doorSince = car.doorSince or {}
		if Lifts.doorBlocks(car.doorSince, present, stateOf(car).doors, now(), L) then
			Dispatch.blocked(car.bank.d, car.name, now())
		end
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(L.PlayerAttribute) ~= inCar[player] then
			player:SetAttribute(L.PlayerAttribute, inCar[player])
		end
		if not inCar[player] then
			rescue(player)
		end
	end
end

-- the NPC tickets: an arrival's reservation ends at its time, and its car held shut at the floor opens at its shut
-- time (rec.shutUntil: SettleHold from ticket.open, at the latest the ticket's timeout and SettleHold past standing
-- ready); a hold (Dispatch.hold: a boarding party's, BoardHold at most, or a landed party's, ExitHold at most) ends with
-- Dispatch's (its time, or a rider's overrule), or once no NPC is left in the cab for a hold till the party is out
local function tend()
	local clockNow = os.clock()
	for rec in tickets do
		if rec.expires and clockNow >= rec.expires then
			rec.finish()
		elseif rec.shutUntil and clockNow >= rec.shutUntil then
			rec.unshut()
		elseif rec.hold and not Dispatch.holding(rec.car.bank.d, rec.car.name, rec) then
			rec.finish()
		elseif rec.untilEmpty and not rec.car.npcs then
			-- the party has stepped out (the Scan's NPC riders): the doors may close
			rec.finish()
		end
	end
end

-- a rider's request (a floor, or close): every NPC ticket's hold on the car ends now, an arrival's reservation too
local function overrule(car)
	for rec in tickets do
		if rec.car == car then
			rec.finish()
		end
	end
	Dispatch.overrule(car.bank.d, car.name, now())
end

-- up to n CFrames inside car on floor, behind its landing door there (Lifts.board: clear of every body in its cab and
-- of the spots other live tickets gave out there), facing that door (out) or into the car; and the plan points they
-- stand on
local function spots(car, floor: string, n: number, out: boolean): ({ CFrame }, { { number } })
	local taken = {}
	for _, root in rootsIn(car.cab.CFrame, car.cab.Size) do
		table.insert(taken, planXY(root.Position))
	end
	for rec in tickets do
		if rec.car == car and rec.floor == floor and rec.spots then
			table.move(rec.spots, 1, #rec.spots, #taken + 1, taken)
		end
	end
	local z = L.Floors[floor].z
	local door = car.doors[floor]
	local o = Lifts.outward(door)
	local toward = if out then 1 else -1
	local points = Lifts.board(door, car.shaft, n, taken, L)
	local list = {}
	for k, p in points do
		list[k] = CFrame.lookAt(Kit.world(p[1], p[2], z), Kit.world(p[1] + toward * o[1], p[2] + toward * o[2], z))
	end
	return list, points
end

-- the banks 6a's tickets ride, in a random order
local function shuffled(): { any }
	local list = {}
	for _, bank in banks do
		if bank.tickets then
			table.insert(list, bank)
		end
	end
	for i = #list, 2, -1 do
		local j = math.random(i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

-- publishes the client values (ReplicatedStorage.DalbitLifts.Config) and returns the folder, the cars' state folder
-- and the request remote
local function clientSide(floors: { string })
	local folder = ReplicatedStorage:FindFirstChild(L.Folder)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = L.Folder
		folder.Parent = ReplicatedStorage
	end
	for _, name in { "Config", "Cars", "LiftRequest", L.HallsName } do
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local config = Instance.new("Configuration")
	config.Name = "Config"
	config:SetAttribute("Floors", table.concat(floors, ","))
	for _, key in floors do
		local f = L.Floors[key]
		config:SetAttribute("N_" .. key, f.n)
		config:SetAttribute("Ko_" .. key, f.ko)
		config:SetAttribute("En_" .. key, f.en)
	end
	for _, name in {
		"LeafTag", "DisplayTag", "CallTag", "PlayerAttribute", "RideFar", "HeldAttribute", "HeldTag", "HeldPulse",
		"InvertStates", "CallLedTag", "HallsName", "LoadQuiet", "LoadQuietMost",
	} do
		config:SetAttribute(name, L[name])
	end
	-- the held strips' colours, dark and amber (their Neon is LiftBuild's)
	config:SetAttribute("HeldOff", Kit.Finish.LiftHeldOff[2])
	config:SetAttribute("HeldLit", Kit.Finish.LiftHeldLit[2])
	for _, entries in { L.Hud, L.Rumble } do
		for name, value in entries do
			config:SetAttribute(name, value)
		end
	end
	local states = Instance.new("Folder")
	states.Name = "Cars"
	local remote = Instance.new("RemoteEvent")
	remote.Name = "LiftRequest"
	local lamps = Instance.new("Configuration")
	lamps.Name = L.HallsName
	-- the cars' state, the hall lamps and the remote first, so a client that sees Config finds them
	states.Parent = folder
	lamps.Parent = folder
	remote.Parent = folder
	config.Parent = folder
	return states, remote, lamps
end

-- a client's request. Loaded (with a ride's number): the player's client has the ride's destination streamed in, taken
-- while the car's arrival wait is that ride's and waits on them (loadRide; a lagging client's position does not
-- matter). The HUD's, honoured while the player is aboard the car (aboardIn), a floor only when the car's bank serves
-- it; a floor or close request overrules every NPC hold on the car first
local function onRequest(player: Player, carName: any, action: any, floor: any)
	local car = type(carName) == "string" and cars[carName]
	if car and action == ACTION_LOADED then
		local w = car.arrival
		if w and w.ride == floor and w.players[player] then
			w.players[player] = nil
			arrive(car)
		end
		return
	end
	local character = player.Character
	if not car or not character or not aboardIn(car)[character] then
		return
	end
	local d = car.bank.d
	if action == ACTION_FLOOR and type(floor) == "string" and car.bank.serves[floor] then
		overrule(car)
		Dispatch.car(d, car.name, floor, now())
	elseif action == ACTION_OPEN then
		Dispatch.doorOpen(d, car.name, now())
	elseif action == ACTION_CLOSE then
		overrule(car)
		Dispatch.doorClose(d, car.name, now())
	end
end

-- Builds the cars and landings, starts the dispatches and the Heartbeat loop. Called once by LiftServer; later calls do
-- nothing.
function Lifts.start()
	if started then
		return
	end
	started = true
	assert(L.SettleHold < L.ArrivalLoadMax, "Lifts: SettleHold must stay below ArrivalLoadMax, which caps a landing")
	assert(L.LoadQuiet < L.RideNear, "Lifts: LoadQuiet must stay below RideNear, so a loaded destination reports in a ride")
	local building = workspace:WaitForChild("Dalbit"):WaitForChild("Building")
	local lobbies, floors = {}, {}
	for key, f in L.Floors do
		local lobby = f.lobby and (find(building, f.lobby) or find(workspace, f.lobby))
		if lobby then
			lobbies[key] = lobby
			live[key] = true
			table.insert(floors, key)
		end
	end
	table.sort(floors, function(a, b)
		return L.Floors[a].z < L.Floors[b].z
	end)
	assert(#floors >= 2, "Lifts: fewer than two lift lobbies are built")

	local shafts = {}
	for i, door in DOORS do
		shafts[i] = Lifts.shaft(Plan, door, L)
	end
	-- the banks (Lifts.banks): the passenger banks, and the service lift's while two of its floors are live
	local specs = Lifts.banks(Plan, L, floors)
	local serviceSpec = nil
	for _, spec in specs do
		if spec.service then
			serviceSpec = spec
		end
	end
	local serviceDoors = Lifts.serviceDoors(Plan, L)
	local service = serviceSpec
		and { floors = serviceSpec.floors, doors = serviceDoors, shaft = Lifts.serviceShaft(Plan, L) }
	local old = workspace:FindFirstChild(L.Folder)
	if old then
		old:Destroy()
	end
	local built = LiftBuild.build(workspace, floors, DOORS, shafts, service)
	local states, remote, lamps = clientSide(floors)
	halls = lamps

	for b, spec in specs do
		local cfg = {
			floors = spec.floors,
			ride = function(from, to)
				return Lifts.ride(L, from, to)
			end,
			dwell = L.Dwell,
			doorTime = L.SlideTime,
			reopenLimit = L.ReopenLimit,
			strandTimeout = L.StrandTimeout,
			arrivalLoadMax = L.ArrivalLoadMax,
		}
		local bank = { name = spec.name, cars = {}, panels = {}, floors = spec.floors, serves = {}, levels = {},
			tickets = spec.tickets, service = spec.service == true, halls = {} }
		for _, key in spec.floors do
			bank.serves[key] = true
			bank.levels[key] = L.Floors[key].z
		end
		-- the bank's cars with their landing doors: a passenger car's one door at every floor, the service car's door
		-- on each of its floors
		local records = {}
		if spec.service then
			local car = built.service.car
			car.doors, car.shaft = {}, service.shaft
			for _, key in spec.floors do
				car.doors[key] = serviceDoors[key]
			end
			table.insert(records, car)
			bank.opened = Instance.new("BindableEvent")
		else
			for k, i in spec.doors do
				local car = built.cars[i]
				assert(car.name == spec.cars[k], "Lifts: car " .. car.name .. " is not its bank's " .. spec.cars[k])
				car.doors, car.shaft = {}, shafts[i]
				for _, key in spec.floors do
					car.doors[key] = DOORS[i]
				end
				table.insert(records, car)
			end
		end
		local ids, homes = {}, {}
		for _, car in records do
			car.bank = bank
			car.at, car.shown, car.landing, car.lit = spec.home, {}, {}, {}
			-- what LiftBuild built under the car's model: anything else parented there later is cargo (carriesCargo)
			car.fixtures = {}
			for _, child in car.model:GetChildren() do
				car.fixtures[child] = true
			end
			car.state = Instance.new("Configuration")
			car.state.Name = car.name
			car.state:SetAttribute("Bank", spec.name)
			car.state:SetAttribute("Number", L.Numbers[car.name])
			car.state:SetAttribute("Floors", table.concat(spec.floors, ","))
			car.state.Parent = states
			cars[car.name] = car
			table.insert(bank.cars, car)
			table.insert(ids, car.name)
			homes[car.name] = spec.home
		end
		bank.d = Dispatch.new(cfg, ids, homes)
		for _, floor in spec.floors do
			local panel = if spec.service then built.service.landings[floor].panel else built.landings[floor].panels[b]
			bank.panels[floor] = { part = panel.part, buttons = panel.buttons, lit = {}, any = false }
			-- a hall call its way, unless the player is a rider (no calls from inside a car)
			for way, prompt in panel.prompts do
				prompt.Triggered:Connect(function(player: Player)
					if player:GetAttribute(L.PlayerAttribute) == nil then
						Dispatch.hall(bank.d, floor, way, now())
					end
				end)
			end
		end
		banks[b] = bank
	end

	-- the landing leaves and their seam strips: each lobby's DoorName and Seam.name parts, each to the door whose
	-- middle is nearest, tagged for the clients, each sliding the half of the door its leaf shuts; the leaves collide
	-- while the doors are shut (the strips are decor)
	local axis = Kit.world(0, 1, 0) - Kit.world(0, 0, 0)
	for floor, lobby in lobbies do
		local z = L.Floors[floor].z
		for _, leaf in lobby:GetDescendants() do
			local isLeaf = leaf.Name == L.DoorName
			if (isLeaf or leaf.Name == L.Seam.name) and leaf:IsA("BasePart") then
				local best, bestD = nil, math.huge
				for i, door in DOORS do
					local d = (leaf.Position - Kit.world(door.x, door.mid, z)).Magnitude
					if d < bestD then
						best, bestD = i, d
					end
				end
				local car, door = cars[built.cars[best].name], DOORS[best]
				car.landing[floor] = car.landing[floor] or {}
				if isLeaf then
					table.insert(car.landing[floor], leaf)
				end
				leaf:SetAttribute("LiftCar", car.name)
				leaf:SetAttribute("LiftFloor", floor)
				leaf:SetAttribute("LiftSlide", LiftBuild.slide(leaf, Kit.world(door.x, door.mid, z), axis,
					(door.a1 - door.a0) / 2))
				CollectionService:AddTag(leaf, L.LeafTag)
			end
		end
	end
	-- the service lift's landing leaves on each of its floors: the Service.DoorName parts in the Doors model beside the
	-- floor's lobby (Core.floor's), tagged for the clients, rising with the car's gate (LiftBuild.rise) and colliding
	-- while the doors are shut
	if serviceSpec then
		local car = cars[serviceSpec.cars[1]]
		local rise = LiftBuild.rise(L.Service.DoorH)
		for _, floor in serviceSpec.floors do
			local doorsModel = lobbies[floor].Parent and lobbies[floor].Parent:FindFirstChild("Doors")
			local leaves = {}
			for _, leaf in if doorsModel then doorsModel:GetChildren() else {} do
				if leaf.Name == L.Service.DoorName and leaf:IsA("BasePart") then
					table.insert(leaves, leaf)
					leaf:SetAttribute("LiftCar", car.name)
					leaf:SetAttribute("LiftFloor", floor)
					leaf:SetAttribute("LiftSlide", rise)
					CollectionService:AddTag(leaf, L.LeafTag)
				end
			end
			if #leaves == 0 then
				warn("Lifts: no " .. L.Service.DoorName .. " leaves beside the " .. floor .. " lobby")
			end
			car.landing[floor] = leaves
		end
	end
	overlap.FilterDescendantsInstances = { built.folder }

	remote.OnServerEvent:Connect(onRequest)
	local nextScan = 0
	RunService.Heartbeat:Connect(function()
		local t = now()
		if t >= nextScan then
			nextScan = t + L.Scan
			scan()
			tend()
		end
		for _, bank in banks do
			for _, car in bank.cars do
				arrive(car)
			end
			for _, e in Dispatch.step(bank.d, now()) do
				onEvent(e)
			end
			for _, car in bank.cars do
				publish(car)
			end
			callButtons(bank)
		end
	end)
	ready = true
end

-- The service lift's handle for ServiceLift (the kitchen's trays), or nil until Lifts.start has built its car: floors
-- (its live floors, lowest first); model (its car's Model: whatever is parented under it rides with it); slots (its
-- rack's places, LiftBuild.service's: { part, at }); state() (its car's Dispatch.state); call(floor, dir?) (a hall call
-- there way dir, as its call panel's button; with no dir, the way toward the car, Lifts.toward, from where it stands or
-- the end of its ride); send(floor) (a car call, as its panel's floor button); opened (an RBXScriptSignal: (floor) each
-- time its doors finish opening). call and send ignore a floor it does not serve.
local serviceHandle = nil
function Lifts.service()
	if not ready or serviceHandle then
		return serviceHandle
	end
	for _, bank in banks do
		if bank.opened then
			local car = bank.cars[1]
			serviceHandle = {
				floors = bank.floors,
				model = car.model,
				slots = car.slots,
				state = function()
					return stateOf(car)
				end,
				call = function(floor: string, dir: number?)
					if bank.serves[floor] then
						local s = stateOf(car)
						local way = dir or Lifts.toward(bank.floors, floor, if s.riding then s.to else s.floor)
						Dispatch.hall(bank.d, floor, way, now())
					end
				end,
				send = function(floor: string)
					if bank.serves[floor] then
						Dispatch.car(bank.d, car.name, floor, now())
					end
				end,
				opened = bank.opened.Event,
			}
		end
	end
	return serviceHandle
end

-- ---------------------------------------------------------------- 6a's tickets

function Lifts.arrive(floor: string, n: number, timeout: number, from: string?)
	local deadline = os.clock() + timeout
	if not waitFor(function()
		return ready
	end, deadline) or not live[floor] then
		return nil
	end
	-- where the car is summoned: from, when it is another live floor (the car then rides up), else floor
	local start = if from and from ~= floor and live[from] then from else floor
	local car = nil
	waitFor(function()
		for _, bank in shuffled() do
			local id = Dispatch.summon(bank.d, start, now())
			if id then
				car = cars[id]
				return true
			end
		end
		return false
	end, deadline)
	if not car then
		return nil
	end
	publish(car) -- moved to start at once, behind its shut doors
	if start ~= floor then
		Dispatch.car(car.bank.d, car.name, floor, now()) -- the ride up, shut; reserved, it lands shut at floor
	end
	-- the reservation; shutUntil, once the car stands ready, when it opens (tend); unshut opens it
	local rec = { car = car, floor = floor, expires = os.clock() + timeout + L.OpenHold, shutUntil = nil }
	function rec.unshut()
		rec.shutUntil = nil
		Dispatch.open(car.bank.d, car.name, now())
	end
	function rec.finish()
		if tickets[rec] then
			tickets[rec] = nil
			if rec.shutUntil then
				rec.unshut() -- a car held shut for its party never ends shut with it
			end
			Dispatch.release(car.bank.d, car.name, now())
		end
	end
	tickets[rec] = true
	local ticket = { floor = floor, car = car.name, spots = spots(car, floor, n, true) }
	local isReady = false
	function ticket.ready(): boolean
		if isReady then
			return true
		end
		isReady = waitFor(function()
			local s = stateOf(car)
			return tickets[rec] == nil or (not s.riding and s.floor == floor and s.doors == CLOSED)
		end, os.clock() + timeout) and tickets[rec] ~= nil
		if not isReady then
			-- the car never stood at floor for the party (or the ticket ended first): no spots, and the car is let go
			ticket.spots = {}
			rec.finish()
			return false
		end
		-- held shut till open, the ticket's timeout at most (then it opens as if open were called)
		rec.shutUntil = os.clock() + timeout + L.SettleHold
		ticket.spots = spots(car, floor, n, true)
		return true
	end
	function ticket.open(): boolean
		if not ticket.ready() then
			return false
		end
		if rec.shutUntil then
			rec.shutUntil = math.min(rec.shutUntil, os.clock() + L.SettleHold)
		end
		local opened = waitFor(function()
			local s = stateOf(car)
			return s.floor == floor and s.doors == OPEN
		end, os.clock() + timeout)
		if not opened then
			ticket.spots = {}
		end
		return opened
	end
	function ticket.aboard(p: Vector3): boolean
		return inside(car.cab, p)
	end
	function ticket.done()
		rec.finish()
	end
	return ticket
end

-- presses a party call's hall button on its bank, learning its car when the press locks it to one or a car takes it
-- at once
local function press(call)
	call.t0 = now()
	local id = Dispatch.hall(call.bank.d, call.floor, call.dir, call.t0)
	call.car = if id ~= "" then id else nil
end

-- the party call at floor way dir, joined: the one parties already wait on, else a new one, pressed: on the service
-- bank when given, else on the passenger bank whose lamp that way is lit (a player's call), else one with a car free
-- there (not riding, reserved or kept), else either (of the banks the tickets ride)
local function joinCall(floor: string, dir: number, service)
	local key = callKey(service, floor, dir)
	local call = partyCalls[key]
	if call then
		call.parties += 1
		return call
	end
	local bank = service
	if not bank then
		local choices = shuffled()
		bank = choices[1]
		for _, b in choices do
			for _, c in b.cars do
				local s = stateOf(c)
				if not s.reserved and not s.kept and not s.riding and s.floor == floor then
					bank = b
				end
			end
		end
		for _, b in choices do
			if Dispatch.lit(b.d, floor, dir) then
				bank = b
			end
		end
	end
	call = { key = key, bank = bank, floor = floor, dir = dir, car = nil, t0 = 0, parties = 1 }
	partyCalls[key] = call
	press(call)
	return call
end

-- a party stops waiting on its call; the call is forgotten once no party waits on it
local function leaveCall(call)
	call.parties -= 1
	if call.parties == 0 then
		partyCalls[call.key] = nil
	end
end

-- the car a party waiting on call boards, or nil while there is none to board: once its locked car has served the
-- call (the lamp no longer names it), that car standing open at the call's floor, not reserved or kept. Its car known
-- from the lamp; one that has served the call but left, shut its doors there or is kept for a player has the call
-- pressed again (that car again, or another).
local function boardable(call)
	local lamp = Dispatch.lamp(call.bank.d, call.floor, call.dir)
	if call.car == nil and lamp ~= nil and lamp ~= "" then
		call.car = lamp
	end
	if call.car == nil or lamp == call.car then
		return nil
	end
	local car = cars[call.car]
	local s = stateOf(car)
	local there = not s.riding and s.floor == call.floor and not s.reserved and not s.kept
	if there and s.doors == OPEN then
		return car
	elseif not (there and s.doors == OPENING) then
		press(call)
	end
	return nil
end

-- The number (Kit.Lifts.Numbers) of the car the NPC parties' call at floor way dir is locked to (or was served by,
-- while a party still waits for it to open), nil while no party's call waits there or it has no car yet
function Lifts.assignedCar(floor: string, dir: number): string?
	local name = L.Ways[dir]
	local call = name and partyCalls[floor .. "_" .. name]
	if not call then
		return nil
	end
	local lamp = Dispatch.lamp(call.bank.d, floor, dir)
	if call.car == nil and lamp ~= nil and lamp ~= "" then
		call.car = lamp
	end
	return if call.car then L.Numbers[call.car] else nil
end

function Lifts.depart(floor: string, n: number, timeout: number, to: string?, bankName: string?)
	assert(bankName == nil or bankName == L.Service.Bank, "Lifts.depart: bank is nil or " .. L.Service.Bank)
	assert(bankName == nil or (table.find(L.Service.Floors, floor) and to and to ~= floor
		and table.find(L.Service.Floors, to)), "Lifts.depart: a service ride is between two of Kit.Lifts.Service.Floors")
	local deadline = os.clock() + timeout
	if not waitFor(function()
		return ready
	end, deadline) or not live[floor] then
		return nil
	end
	local call
	if bankName then
		-- the service car's riders: its bank's own call, toward to (both of its live floors)
		local service = nil
		for _, bank in banks do
			if bank.service then
				service = bank
			end
		end
		if not (service and service.serves[floor] and service.serves[to :: string]) then
			return nil
		end
		call = joinCall(floor, Lifts.way(service.floors, floor, to), service)
	else
		-- every passenger bank serves the same live floors
		call = joinCall(floor, Lifts.way(shuffled()[1].floors, floor, to))
	end
	local car = nil
	waitFor(function()
		car = boardable(call)
		return car ~= nil
	end, deadline)
	leaveCall(call)
	if not car then
		return nil
	end
	-- the party's spots, clear of everyone in the car and of the spots of any other party boarding it; then its hold,
	-- BoardHold at most (none when a rider has just overruled the car's holds: the party boards as the dwell allows)
	local list, points = spots(car, floor, n, false)
	local rec = { car = car, floor = floor, hold = true, spots = points }
	function rec.finish()
		if tickets[rec] then
			tickets[rec] = nil
			Dispatch.unhold(car.bank.d, car.name, rec, now())
		end
	end
	local t = now()
	if Dispatch.hold(car.bank.d, car.name, rec, t + L.BoardHold, t) then
		tickets[rec] = true
	end
	local ticket = { floor = floor, car = car.name, spots = list, exits = {} }
	function ticket.holding(): boolean
		return tickets[rec] ~= nil and Dispatch.holding(car.bank.d, car.name, rec)
	end
	function ticket.aboard(p: Vector3): boolean
		return inside(car.cab, p)
	end
	function ticket.inDoor(root: BasePart): boolean
		return inDoor(car, root)
	end
	function ticket.release()
		rec.finish()
	end
	function ticket.gone(): boolean
		local s = stateOf(car)
		return s.riding or s.floor ~= floor or s.doors == CLOSED
	end
	function ticket.close()
		rec.finish()
		if to and to ~= floor and live[to] then
			Dispatch.car(car.bank.d, car.name, to, now()) -- the party's ride down, lit as theirs
		end
		local until_ = os.clock() + timeout
		Dispatch.doorClose(car.bank.d, car.name, now())
		waitFor(function()
			local s = stateOf(car)
			return s.riding or s.floor ~= floor or s.doors == CLOSED
		end, until_)
	end
	local held = nil
	function ticket.landed(limit: number): boolean
		if not (to and to ~= floor and live[to]) then
			return false
		end
		local at = waitFor(function()
			local s = stateOf(car)
			return not s.riding and s.floor == to and (s.doors == OPENING or s.doors == OPEN)
		end, os.clock() + limit)
		if not at then
			return false
		end
		-- held open till no NPC is left in the cab, ExitHold at most; the landing points in front of the doors for any
		-- guest still in the car once they stop standing open (ticket.exiting)
		held = { car = car, floor = to, hold = true, untilEmpty = true }
		ticket.exits = exitsAt(car, to, n)
		function held.finish()
			if tickets[held] then
				tickets[held] = nil
				Dispatch.unhold(car.bank.d, car.name, held, now())
			end
		end
		local t = now()
		if Dispatch.hold(car.bank.d, car.name, held, t + L.ExitHold, t) then
			tickets[held] = true
		end
		return true
	end
	function ticket.exiting(): boolean
		local s = stateOf(car)
		return held ~= nil and not s.riding and s.floor == to and (s.doors == OPENING or s.doors == OPEN)
	end
	function ticket.out()
		if held then
			held.finish()
		end
	end
	return ticket
end

return Lifts
