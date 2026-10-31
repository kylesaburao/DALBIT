-- The passenger lifts (phase 5o; docs/detail-notes/5o/lifts.md): six cars in two banks of three behind the lift
-- lobbies' doors, one Dispatch per bank, the seamless ride, the call panels, the cars' HUD requests and the house NPCs'
-- tickets. Every lift interaction of the house's NPCs (ServerScriptService.DalbitNpcs.Life) goes through this module
-- and only through the contract below. Values come from Kit.Lifts (the floors with their levels and lobbies, the ride
-- and door times, the spots' spacing), the doors and shafts from Plan.
--
-- The contract (agreed with phase 6a):
--   - floors are strings, the keys of Kit.Lifts.Floors: "151" is the main floor (the spawn floor), "150" the lower
--     floor; "G" and "181" once their lobbies are built;
--   - Lifts.arrive(floor, n, timeout, from?) -> ticket (or nil on timeout). Takes an idle empty car of either bank
--     (Dispatch summon: moved to floor at once, unseen, its doors shut, reserved). With from (a live floor other than
--     floor: the street, where the party came in), the car is summoned to from instead and given a car call to floor,
--     so it rides up shut, its displays counting, and opens at floor. ticket.spots = up to n CFrames inside the car, on
--     floor, facing its doors. ticket.open() yields until the doors are open at floor (at most timeout; the ride
--     included); the car stays open while reserved. ticket.done() is called when the party is out: the car is
--     released, dwells and closes.
--   - Lifts.depart(floor, n, timeout, to?) -> ticket (or nil on timeout). A hall call at floor on one bank; it yields
--     until a car of that bank stands there with its doors open. ticket.spots = up to n CFrames inside the car, past
--     the door line, facing in. The ticket holds the doors open (at most OpenHold s) until ticket.close(), which shuts
--     them and yields until they are shut (at most timeout); then Life despawns the party. With to (a live floor other
--     than floor: the street), close() first gives the car a car call to to, so it rides down with the party's call
--     lit, as theirs, and the party rides in it; ticket.landed(timeout) then yields until the car's doors open at to
--     (true; false when they did not within timeout, or there is no ride) and holds them open until nobody is left in
--     the cab (the Scan's riders; at most OpenHold s), or until ticket.out(), called when no one is stepping out. The car then serves its car calls, any player's
--     included, or stays idle.
--   - Every wait honours its timeout, so nothing strands. A ticket nobody hands back lets its car go after timeout +
--     OpenHold.
--
-- The cars. Lifts.doors(Plan) lists the six doors in Build/Core.luau's order (the west bank from the south, then the
-- east); car i (Kit.Lifts.CarName .. i) stands behind door i in its shaft (Lifts.shaft), built by LiftBuild into
-- Workspace.<Kit.Lifts.Folder> at Lifts.start with the call panels and landing displays of every floor whose lobby
-- (Kit.Lifts.Floors[key].lobby: a path under Workspace.Dalbit.Building, else under Workspace) is built; the other floors are left out. Every car
-- starts at Kit.Lifts.MAIN. A car's floor is flush with its landing's; it moves only by PivotTo, never visibly: at a
-- ride's end with everyone inside (the stationary ride), and empty when summoned.
--
-- Each Heartbeat the dispatches step (time is workspace:GetServerTimeNow(), the clients' clock too) and their events
-- act:
--   DoorsOpening / DoorsClosed   the car's leaves and its landing's leaves at that floor stop and start colliding (they
--                                never move on the server: each client slides them, LiftClient)
--   RideStart                    the hum plays; every player inside is streamed around the destination
--   RideEnd                      the car and everyone whose root is in its Cab move by the ride's height; the hum
--                                stops; the chime plays
-- Every Scan s: who is in each Cab (occupied; each player's LiftCar attribute) and who stands in each open or closing
-- doorway (blocked).
-- The buttons (LiftBuild's panels) are lit here, on the server, which replicates: the ring's finish
-- (Kit.Finish.LiftButtonLit, else LiftButtonRing) and the mark full Led (else dimmed by Kit.Display.LedDim). A call
-- panel's while its bank's hall call waits at its floor; a car panel's floor button while that floor is one of the
-- car's calls (a player's or an NPC ticket's), its open button while the doors open and its close button while they
-- close.
--
-- To the clients (ReplicatedStorage.DalbitLifts; the cars stream, so their state is not on their models):
--   Config (Configuration): Floors (the live floor keys, lowest first, comma-separated), N_<key>, Ko_<key>, En_<key>
--     per floor; LeafTag, DisplayTag, CallTag, PlayerAttribute, ArrowUp, ArrowDown, OpenText, CloseText, RideFar,
--     HeldAttribute, HeldTag, HeldPulse; every Kit.Lifts.Hud and Kit.Lifts.Rumble entry; Font, PanelColor (the
--     lobby's stone), TextColor (its brass), HeldOff and HeldLit (the held strips' colours, Kit.Finish.LiftHeldOff
--     and LiftHeldLit).
--   Cars.<car> (Configuration per car): Bank; Floor (where it stands; a ride's start floor while riding), Dir (1, -1,
--     0), Riding, RideFrom, RideTo, RideT0, RideDuration (riding only); DoorState (Closed, Opening, Open, Closing),
--     DoorT0, DoorFrom (the fraction open at DoorT0), DoorDuration (Opening and Closing); Calls (its lit car calls,
--     comma-separated); Kit.Lifts.HeldAttribute (true while its doors are held; set by the boarding hold).
--   LiftRequest (RemoteEvent): client -> server (car, action, floor), action "Floor" (with floor), "Open" or "Close";
--     honoured only while the player's root is inside that car's Cab.
--   Leaves and their seam strips (tagged LeafTag): LiftCar, LiftSlide (the world offset fully open), and LiftFloor (a
--     landing's) or LiftShut (a car's: its shut CFrame in its Cab's frame). Displays (tagged DisplayTag): LiftCar. Held
--     strips (tagged HeldTag): LiftCar, and LiftFloor (a landing's). Call panels (tagged CallTag): Lit.
--   Players: the LiftCar attribute (Kit.Lifts.PlayerAttribute) while their character's root is in a Cab (the Scan).
--     A player with it set is a rider: their client turns every call panel's prompt off, and the server ignores a call
--     panel triggered by them. The NPCs' tickets call through Dispatch, not the prompts, so riders' calls alone are
--     ignored.
-- Mirror of studio/lifts/Lifts.luau in the project folder (ServerScriptService.DalbitLifts.Lifts).
local Lifts = {}

-- ---------------------------------------------------------------- pure
-- (plain numbers, so the offline tests drive them)

-- the six lift doors: { index, x (its wall's middle), face (the wall's lobby face), inward (+1 or -1 along plan x, into
-- the lobby), a0, a1 (its span along y), mid }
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

-- n plan points in front of door inside the lobby (cfg: FrontStep, SpotGap, SpotRow): rows across the door (along y),
-- the first FrontStep from the lobby wall's face, each next row SpotGap further into the lobby
function Lifts.front(door, n: number, cfg): { { number } }
	local out = {}
	for i = 1, n do
		local row = (i - 1) // cfg.SpotRow
		local inRow = math.min(cfg.SpotRow, n - row * cfg.SpotRow)
		local col = (i - 1) % cfg.SpotRow
		local x = door.face + door.inward * (cfg.FrontStep + row * cfg.SpotGap)
		-- across, inward turned a quarter: the west bank's first spot is its southmost, the east bank's its northmost
		local y = door.mid + door.inward * (col - (inRow - 1) / 2) * cfg.SpotGap
		table.insert(out, { x, y })
	end
	return out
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
function Lifts.shaft(plan, door, cfg)
	local out = -door.inward
	local front = door.face + out * (plan.LOBBY_WALL + cfg.CarGap)
	local core = if out < 0 then plan.CORE[1] + plan.CORE_WALL else plan.CORE[3] - plan.CORE_WALL
	local back = core - out * cfg.CarGap
	local y0, y1 = door.mid - plan.LIFT_SIZE / 2, door.mid + plan.LIFT_SIZE / 2
	return {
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

-- Up to n plan points inside the car s behind door (cfg: Step, SpotGap, SpotRow): rows across the car (along y), the
-- first Step in from the door line, each next row SpotGap further in, as many rows as stand Step clear of the back
-- wall; across, SpotGap apart about the door's middle.
function Lifts.cab(door, s, n: number, cfg): { { number } }
	local depth = math.abs(s.backIn - s.frontIn)
	local rows = math.max(1, (depth - 2 * cfg.Step) // cfg.SpotGap + 1)
	n = math.min(n, rows * cfg.SpotRow)
	local out = {}
	for i = 1, n do
		local row = (i - 1) // cfg.SpotRow
		local inRow = math.min(cfg.SpotRow, n - row * cfg.SpotRow)
		local col = (i - 1) % cfg.SpotRow
		local x = s.frontIn + s.out * (cfg.Step + row * cfg.SpotGap)
		local y = door.mid + s.out * (col - (inRow - 1) / 2) * cfg.SpotGap
		table.insert(out, { x, y })
	end
	return out
end

-- seconds of the ride from floor a to floor b (cfg: Floors with n, NearFloors, RideNear, RideFar)
function Lifts.ride(cfg, a: string, b: string): number
	local near = math.abs(cfg.Floors[a].n - cfg.Floors[b].n) <= cfg.NearFloors
	return if near then cfg.RideNear else cfg.RideFar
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
local ACTION_FLOOR, ACTION_OPEN, ACTION_CLOSE = "Floor", "Open", "Close"
local OPEN, OPENING, CLOSING, CLOSED = "Open", "Opening", "Closing", "Closed"
-- the car state attributes LiftClient reads, in Dispatch.state's terms
local STATE_KEYS = {
	Floor = "floor", Dir = "dir", Riding = "riding", RideFrom = "from", RideTo = "to", RideT0 = "t0",
	RideDuration = "duration", DoorState = "doors", DoorT0 = "doorT0", DoorFrom = "doorFrom",
	DoorDuration = "doorDuration",
}

local started, ready = false, false
local live = {} -- floor key -> true for the floors the lifts serve
local banks = {} -- { name, d (Dispatch), cars, panels (floor -> panel record) }
local cars = {} -- car name -> record (LiftBuild's car plus bank, door, shaft, state, shown, at, landing)
local tickets = {} -- NPC ticket record -> true
local clock = 0 -- the last time handed to the dispatches

-- the server clock, never going backwards (Dispatch asserts it)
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

local function stateOf(car)
	return Dispatch.state(car.bank.d, car.name)
end

-- the car's leaves and its landing's leaves at floor collide (doors shut) or not (open, opening or closing)
local function collide(car, floor: string, on: boolean)
	for _, leaf in car.leaves do
		leaf.CanCollide = on
	end
	for _, leaf in car.landing[floor] or {} do
		leaf.CanCollide = on
	end
end

-- moves the car to floor by PivotTo, and everyone whose root is in its Cab by the same height, keeping their place in
-- the car
local function moveTo(car, floor: string)
	if car.at == floor then
		return
	end
	local rise = Vector3.new(0, L.Floors[floor].z - L.Floors[car.at].z, 0)
	local riders = rootsIn(car.cab.CFrame, car.cab.Size)
	car.model:PivotTo(car.model:GetPivot() + rise)
	for model in riders do
		model:PivotTo(model:GetPivot() + rise)
	end
	car.at = floor
end

-- streams the area round the ride's destination to every player in the car, while the ride runs
local function streamRiders(car, to: string)
	local destination = car.cab.Position + Vector3.new(0, L.Floors[to].z - L.Floors[car.at].z, 0)
	for model in rootsIn(car.cab.CFrame, car.cab.Size) do
		local player = Players:GetPlayerFromCharacter(model)
		if player then
			task.spawn(pcall, player.RequestStreamAroundAsync, player, destination)
		end
	end
end

local function onEvent(e)
	local car = cars[e.car]
	if e.kind == "DoorsOpening" then
		collide(car, e.floor, false)
	elseif e.kind == "DoorsClosed" then
		collide(car, e.floor, true)
	elseif e.kind == "RideStart" then
		car.hum:Play()
		streamRiders(car, e.to)
	elseif e.kind == "RideEnd" then
		moveTo(car, e.at)
		car.hum:Stop()
		if car.chime then
			car.chime:Play()
		end
	end
end

-- a button (LiftBuild's { ring, marks }) lit or at rest: its ring's finish, and its mark full Led or dimmed
local function light(button, lit: boolean)
	Kit.finish(button.ring, if lit then Kit.Finish.LiftButtonLit else Kit.Finish.LiftButtonRing)
	local dim = if lit then 0 else Kit.Display.LedDim
	for _, mark in button.marks do
		if mark:IsA("TextLabel") then
			mark.TextTransparency = dim
		else
			mark.BackgroundTransparency = dim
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
			light(button, lit)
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

-- the call panels' buttons: lit while their bank has a hall call waiting at their floor
local function callButtons(bank)
	for floor, panel in bank.panels do
		local lit = Dispatch.lit(bank.d, floor)
		if panel.lit ~= lit then
			panel.lit = lit
			panel.part:SetAttribute("Lit", lit)
			for _, button in panel.buttons do
				light(button, lit)
			end
		end
	end
end

-- who is in each Cab (occupied, the players' LiftCar) and who stands in each open or closing doorway (blocked)
local function scan(t: number)
	local inCar = {}
	for _, car in cars do
		local riders = rootsIn(car.cab.CFrame, car.cab.Size)
		Dispatch.occupied(car.bank.d, car.name, next(riders) ~= nil)
		for model in riders do
			local player = Players:GetPlayerFromCharacter(model)
			if player then
				inCar[player] = car.name
			end
		end
		local doors = stateOf(car).doors
		if doors == OPEN or doors == CLOSING then
			if next(rootsIn(car.cab.CFrame * car.zone, car.zoneSize)) then
				Dispatch.blocked(car.bank.d, car.name, t)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(L.PlayerAttribute) ~= inCar[player] then
			player:SetAttribute(L.PlayerAttribute, inCar[player])
		end
	end
end

-- the NPC tickets: a depart ticket holds its car's doors open at its floor; a ticket past its time lets its car go
local function tend(t: number)
	local clockNow = os.clock()
	for rec in tickets do
		if clockNow >= rec.expires then
			rec.finish()
		elseif rec.untilEmpty and not stateOf(rec.car).occupied then
			-- the party has stepped out (the Scan's riders): the doors may close
			rec.finish()
		elseif rec.hold then
			local s = stateOf(rec.car)
			if not s.riding and s.floor == rec.floor and s.doors ~= CLOSED then
				Dispatch.doorOpen(rec.car.bank.d, rec.car.name, t)
			end
		end
	end
end

-- n CFrames inside car on floor (Lifts.cab), facing its doors (out) or into the car
local function spots(car, floor: string, n: number, out: boolean): { CFrame }
	local z = L.Floors[floor].z
	local toward = if out then car.door.inward else car.shaft.out
	local list = {}
	for k, p in Lifts.cab(car.door, car.shaft, n, L) do
		list[k] = CFrame.lookAt(Kit.world(p[1], p[2], z), Kit.world(p[1] + toward, p[2], z))
	end
	return list
end

-- the banks in a random order
local function shuffled(): { any }
	local list = table.clone(banks)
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
	for _, name in { "Config", "Cars", "LiftRequest" } do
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
		"LeafTag", "DisplayTag", "CallTag", "PlayerAttribute", "ArrowUp", "ArrowDown", "OpenText", "CloseText",
		"RideFar", "HeldAttribute", "HeldTag", "HeldPulse",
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
	config:SetAttribute("Font", Kit.Detail.SIGN_FONT)
	config:SetAttribute("PanelColor", Kit.Finish.LobbyWall[2])
	config:SetAttribute("TextColor", Kit.Finish.LiftDoor[2])
	local states = Instance.new("Folder")
	states.Name = "Cars"
	local remote = Instance.new("RemoteEvent")
	remote.Name = "LiftRequest"
	-- the cars' state and the remote first, so a client that sees Config finds them
	states.Parent = folder
	remote.Parent = folder
	config.Parent = folder
	return states, remote
end

-- a client's HUD request, honoured while its root is in the car's Cab
local function onRequest(player: Player, carName: any, action: any, floor: any)
	local car = type(carName) == "string" and cars[carName]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not car or not root or not inside(car.cab, root.Position) then
		return
	end
	local d, t = car.bank.d, now()
	if action == ACTION_FLOOR and type(floor) == "string" and live[floor] then
		Dispatch.car(d, car.name, floor, t)
	elseif action == ACTION_OPEN then
		Dispatch.doorOpen(d, car.name, t)
	elseif action == ACTION_CLOSE then
		Dispatch.doorClose(d, car.name, t)
	end
end

-- Builds the cars and landings, starts the dispatches and the Heartbeat loop. Called once by LiftServer; later calls do
-- nothing.
function Lifts.start()
	if started then
		return
	end
	started = true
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
	local old = workspace:FindFirstChild(L.Folder)
	if old then
		old:Destroy()
	end
	local built = LiftBuild.build(workspace, floors, DOORS, shafts)
	local states, remote = clientSide(floors)

	local cfg = {
		floors = floors,
		ride = function(a, b)
			return Lifts.ride(L, a, b)
		end,
		dwell = L.Dwell,
		doorTime = L.SlideTime,
		reopenLimit = L.ReopenLimit,
	}
	for b, name in L.Banks do
		local ids, homes = {}, {}
		local bank = { name = name, cars = {}, panels = {} }
		for k = 1, Plan.LIFTS_PER_BANK do
			local i = (b - 1) * Plan.LIFTS_PER_BANK + k
			local car = built.cars[i]
			car.bank, car.door, car.shaft = bank, DOORS[i], shafts[i]
			car.at, car.shown, car.landing, car.lit = L.MAIN, {}, {}, {}
			car.state = Instance.new("Configuration")
			car.state.Name = car.name
			car.state:SetAttribute("Bank", name)
			car.state.Parent = states
			cars[car.name] = car
			table.insert(bank.cars, car)
			table.insert(ids, car.name)
			homes[car.name] = L.MAIN
		end
		bank.d = Dispatch.new(cfg, ids, homes)
		for _, floor in floors do
			local panel = built.landings[floor].panels[b]
			bank.panels[floor] = { part = panel.part, buttons = panel.buttons, lit = false }
			-- a hall call, unless the player is a rider (no calls from inside a car)
			panel.prompt.Triggered:Connect(function(player: Player)
				if player:GetAttribute(L.PlayerAttribute) == nil then
					Dispatch.hall(bank.d, floor, now())
				end
			end)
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
	overlap.FilterDescendantsInstances = { built.folder }

	remote.OnServerEvent:Connect(onRequest)
	local nextScan = 0
	RunService.Heartbeat:Connect(function()
		local t = now()
		if t >= nextScan then
			nextScan = t + L.Scan
			scan(t)
			tend(t)
		end
		for _, bank in banks do
			for _, e in Dispatch.step(bank.d, t) do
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
		Dispatch.car(car.bank.d, car.name, floor, now()) -- the ride up, shut; it opens at floor
	end
	local rec = { car = car, floor = floor, expires = os.clock() + timeout + L.OpenHold }
	function rec.finish()
		if tickets[rec] then
			tickets[rec] = nil
			Dispatch.release(car.bank.d, car.name, now())
		end
	end
	tickets[rec] = true
	local ticket = { floor = floor, car = car.name, spots = spots(car, floor, n, true) }
	function ticket.open()
		local until_ = os.clock() + timeout
		if start == floor then
			Dispatch.open(car.bank.d, car.name, now())
		end
		waitFor(function()
			local s = stateOf(car)
			return s.floor == floor and s.doors == OPEN
		end, until_)
	end
	function ticket.done()
		rec.finish()
	end
	return ticket
end

function Lifts.depart(floor: string, n: number, timeout: number, to: string?)
	local deadline = os.clock() + timeout
	if not waitFor(function()
		return ready
	end, deadline) or not live[floor] then
		return nil
	end
	-- a bank with a car already standing there, else either
	local bank = shuffled()[1]
	for _, b in banks do
		for _, c in b.cars do
			local s = stateOf(c)
			if not s.reserved and not s.riding and s.floor == floor then
				bank = b
			end
		end
	end
	Dispatch.hall(bank.d, floor, now())
	local car = nil
	waitFor(function()
		for _, c in bank.cars do
			local s = stateOf(c)
			if not s.reserved and not s.riding and s.floor == floor and s.doors == OPEN then
				car = c
				return true
			end
		end
		return false
	end, deadline)
	if not car then
		return nil
	end
	local rec = { car = car, floor = floor, hold = true, expires = os.clock() + L.OpenHold }
	function rec.finish()
		tickets[rec] = nil
	end
	tickets[rec] = true
	local ticket = { floor = floor, car = car.name, spots = spots(car, floor, n, false) }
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
		held = { car = car, floor = to, hold = true, untilEmpty = true, expires = os.clock() + L.OpenHold }
		function held.finish()
			tickets[held] = nil
		end
		tickets[held] = true
		return true
	end
	function ticket.out()
		if held then
			held.finish()
		end
	end
	return ticket
end

return Lifts
