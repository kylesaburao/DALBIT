--!strict
-- The sky car's riders on the server (brief 68 answers 1, 3, 11, 13, 23 and item 45; docs/detail-notes/68/runtime.md
-- "The rider"): the RIDE prompt, the seats' occupancy and each player's SkyCarRide flow, wired to the car through the
-- fleet's fire. SkyCarRide decides; this module feeds it events and applies its outputs.
--   SkyCarRiders.new(state, deps) -> Riders       deps: fire (SkyCarFleet's: an event to a car's machine, with its
--                                                 dest, -> whether it was taken), failed(player, verb) (the remote's
--                                                 Failed to that client, for a SKIP that fails after the handler has
--                                                 returned) and now (the server clock)
--   riders.attach(car, scope)   makes the car's RIDE prompts, one on each boarding point (Door1.RideAt and Door2.RideAt,
--                               so either side boards: ProximityPrompts reaching car.reach, a press with no hold, one per
--                               button, so a player in reach of both is shown the nearer), and listens to their Triggered
--                               and every seat's Occupant (the connections in scope). car.reach is SkyCarSpots.reach over
--                               the built car's seats and boarding points with Kit.SkyCar.PromptMargin, never under
--                               Kit.SkyCar.PromptDistance, so a rider in any seat reaches its nearer prompt
--   riders.prompt(car)          the prompts' text and visibility from SkyCarRide.prompt with Kit.SkyCar.Words, written
--                               when they change; a car held for an NPC trip (car.held) offers no seat to players
--   riders.event(car, player, event) -> boolean   one SkyCarRide event for that player's rider in that car (the
--                               remote's Picked, Go and Skip), its outputs applied; true when it did its work: an event
--                               that gave no work (SeatMe, Seat, SendGo, SkipTo, Reseat) or whose work was refused (the
--                               machine refused the ride or the go, no free seat, no Arrival pad to skip to) is false
--   riders.carState(car)        the car's state change, fed to every player aboard, then the prompt
--   riders.setOut(car)          every occupant stood up and moved to the exit spots by the pad the car stands on
--   riders.clearCabin(car)      item 98, at a departure: every character (a player's or an NPC's: a Model with a
--                               Humanoid) whose root stands in the cabin and that is not seated in this car is moved
--                               to the exit spots by the pad the car stands on (SkyCarSpots.setOutSpots, reusing the
--                               spots in order once all are crowded). The cabin is SkyCarSpots.cabin of the car's own
--                               Part.Body.Floor and Part.Body.Dome, each part's box taken in Root's frame; the roots in
--                               it are found by LiftBodies.rootsIn. A car lacking either part is not cleared, warned
--   riders.forget(player)       a leaving player's riders dropped
-- The general rules:
--   - occupancy is the truth: a seat's Occupant sets car.occupants and satAt (and SkyCarCar.guardSeats runs again);
--     choosing a seat reads Seat.Occupant itself; a player's Sat and LeftSeat come only
--     from it, however they sat or got up; when the last occupant of a Boarding or Landed car leaves, the car's machine
--     gets Emptied;
--   - a press: a player seated in another sky car whose seats are locked is refused; otherwise SkyCarRide's Prompt;
--   - Seat (a press with several destinations) seats the player with no ride: their panel is the pick view;
--   - SeatMe fires Ride first and seats the player only when Ride was taken: in the free seat nearest them
--     (SkyCarSpots.nearestSeat), whichever boarding point they pressed at, freed first from any seat they are in (Humanoid.Sit off, then the sit a frame
--     later); a player already in this car stays where they are;
--   - Reseat (the seat lock: a Locked rider found out of the seat) sits them again a frame later, in the seat they
--     had (enabled first: guardSeats disables a locked car's free seats), while they are alive and the seat is free;
--     otherwise the rider is dropped;
--   - SkipTo and SetOut take the leaver out of the flow before they are unseated, so the lock never reseats them. The
--     move is DalbitLifts' LiftBodies.place (freed first from the seat, then stood); SKIP first asks the destination to
--     stream in around the rider (RequestStreamAroundAsync under pcall, at most Kit.SkyCar.StreamWait), in its own
--     thread, and answers Failed (deps.failed) when the player has no character left to move. SKIP's Arrival pad is
--     found before the rider leaves the flow, so a SKIP with none is refused and the rider stays Locked to try again.
--     The spot: SkyCarPads.exitPoints by the Arrival pad, the first with no body within half of Kit.SkyCar.ExitGap
--     (SkyCarSpots.freeExit);
--   - LockJump, UnlockJump and ShowHud are the client's own (its SkyCarRide), so the server applies none.
-- Riders holds no state of its own: car.prompts, reach, occupants, satAt, riders and promptDest are its fields in the
-- car (SkyCarCar).
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarRiders. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarRiders.luau.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarPads = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPads")
local SkyCarRide = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarRide")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarCar = require("./SkyCarCar")
local SkyCarSpots = require("./SkyCarSpots")
local LiftBodies = require(ServerScriptService.DalbitLifts.LiftBodies)

type Car = SkyCarCar.Car
type State = SkyCarCar.State
type Pad = SkyCarTypes.Pad
type Rider = SkyCarRide.Rider
type CarEvent = SkyCarTypes.CarEvent

export type Deps = {
	fire: (car: Car, event: CarEvent, dest: string?) -> boolean,
	failed: (player: Player, verb: SkyCarTypes.Verb) -> (),
	now: () -> number,
}
export type Riders = {
	attach: (car: Car, scope: Scope.Scope) -> (),
	prompt: (car: Car) -> (),
	event: (car: Car, player: Player, event: SkyCarRide.Event) -> boolean,
	carState: (car: Car) -> (),
	setOut: (car: Car) -> (),
	clearCabin: (car: Car) -> (),
	forget: (player: Player) -> (),
}

local C = Kit.SkyCar
local CAR, EVENT, VERB, PART = SkyCarNames.State, SkyCarNames.Event, SkyCarNames.Verb, SkyCarNames.Part
local RE, RO = SkyCarRide.Event, SkyCarRide.Output
local MODULE = "DalbitSkyCar.SkyCarRiders: "
-- the Roblox names the riders read: the prompt's class and the property a seat's occupancy changes
local CLASS = table.freeze({ Humanoid = "Humanoid", BasePart = "BasePart" })
local PROP = table.freeze({ Occupant = "Occupant" })
-- a press is a press: no hold (as the house's doors and lift calls)
local PRESS = 0
-- an exit spot is free with no body nearer than half the row's spacing
local EXIT_CLEAR = C.ExitGap / 2

local say = SayOnce.new(warn)

local SkyCarRiders = {}

local function vec(v: Vector3): SkyCarTypes.Vec
	return SkyCarVec.new(v.X, v.Y, v.Z)
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(CLASS.Humanoid) else nil
	return if humanoid ~= nil and humanoid:IsA("Humanoid") then humanoid else nil
end

local function alive(humanoid: Humanoid?): boolean
	return humanoid ~= nil and humanoid.Parent ~= nil and humanoid.Health > 0
end

local function rideCtx(car: Car): SkyCarRide.Ctx
	return { car = car.machine.state, dest = car.machine.dest }
end

-- the players' bodies, by their root parts' positions
local function bodies(): { SkyCarTypes.Vec }
	local out: { SkyCarTypes.Vec } = {}
	for _, p in Players:GetPlayers() do
		local character = p.Character
		local root = if character ~= nil then character.PrimaryPart else nil
		if root ~= nil then
			table.insert(out, vec(root.Position))
		end
	end
	return out
end

-- a free exit spot by the pad (one row of a car's worth of spots), as a CFrame on the deck facing the lobby; the spot
-- is added to taken, so the next leaver gets another
local function exitFrame(pad: Pad, taken: { SkyCarTypes.Vec }): CFrame
	local spots = SkyCarPads.exitPoints(pad, C.Seats, C)
	local spot = spots[SkyCarSpots.freeExit(spots, taken, EXIT_CLEAR)]
	table.insert(taken, spot.pos)
	return SkyCarCar.frame(spot)
end

-- the part's box in Root's frame (root at rootCf): its centre there, each half extent the part's half size along
-- Root's axis through the part's turn
local function boxIn(rootCf: CFrame, part: BasePart): SkyCarSpots.Box
	local rel = rootCf:ToObjectSpace(part.CFrame)
	local h = part.Size / 2
	local x, y, z = rel.XVector, rel.YVector, rel.ZVector
	local ex = math.abs(x.X) * h.X + math.abs(y.X) * h.Y + math.abs(z.X) * h.Z
	local ey = math.abs(x.Y) * h.X + math.abs(y.Y) * h.Y + math.abs(z.Y) * h.Z
	local ez = math.abs(x.Z) * h.X + math.abs(y.Z) * h.Y + math.abs(z.Z) * h.Z
	local c = rel.Position
	return { min = SkyCarVec.new(c.X - ex, c.Y - ey, c.Z - ez), max = SkyCarVec.new(c.X + ex, c.Y + ey, c.Z + ez) }
end

-- whether the humanoid sits in one of the car's seats (occupancy is the truth: the seat's Occupant)
local function seatedIn(car: Car, humanoid: Humanoid): boolean
	for _, seat in car.seats do
		if seat.Occupant == humanoid then
			return true
		end
	end
	return false
end

-- the car's body part named name, or nil (warned)
local function bodyPart(car: Car, name: string): BasePart?
	local found = car.model:FindFirstChild(name, true)
	if found == nil or not found:IsA(CLASS.BasePart) then
		say(car.id .. name, MODULE .. car.id .. " has no " .. name .. "; its cabin is not cleared before lift-off")
		return nil
	end
	return found :: BasePart
end

-- SKIP: the destination streams in around the rider (bounded), then the rider is freed from the seat and stood there;
-- a player with no character left to move is answered Failed
local function skipTo(player: Player, pad: Pad, failed: (Player, SkyCarTypes.Verb) -> ())
	local at = exitFrame(pad, bodies())
	local ok, err = pcall(player.RequestStreamAroundAsync, player, at.Position, C.StreamWait)
	if not ok then
		say(tostring(err), MODULE .. "a SKIP's streaming request failed: " .. tostring(err))
	end
	if player.Parent == nil then
		return
	elseif player.Character == nil then
		say(VERB.Skip, MODULE .. "a SKIP found no character to move")
		failed(player, VERB.Skip)
		return
	end
	LiftBodies.place(player, at)
end

function SkyCarRiders.new(state: State, deps: Deps): Riders
	local self = {} :: Riders

	-- seats the player in the car; false when there is no one alive to seat or no free seat
	local function seatIn(car: Car, player: Player): boolean
		local humanoid = humanoidOf(player)
		if not alive(humanoid) then
			say(car.id .. "dead", MODULE .. car.id .. ": a RIDE press from a player with no living character")
			return false
		end
		local h = humanoid :: Humanoid
		if SkyCarCar.seatAt(car, h) ~= nil then
			return true -- already aboard this car
		end
		local root = h.RootPart
		local taken: { [number]: boolean } = {}
		local spots: { SkyCarTypes.Vec } = {}
		for i, seat in car.seats do
			local occupant: Humanoid? = seat.Occupant
			taken[i] = occupant ~= nil
			spots[i] = vec(seat.Position)
		end
		local i = if root ~= nil then SkyCarSpots.nearestSeat(spots, taken, vec(root.Position)) else nil
		if i == nil then
			say(car.id .. "full", MODULE .. car.id .. ": a RIDE press found no free seat")
			return false
		end
		local seat = car.seats[i]
		local function sit()
			if alive(h) and seat.Occupant == nil then
				seat:Sit(h)
			end
		end
		if h.SeatPart ~= nil then
			h.Sit = false
			RunService.Heartbeat:Once(sit)
		else
			sit()
		end
		return true
	end

	-- the outputs applied in order; true when there was work and every piece of it was done
	local function apply(car: Car, player: Player, rider: Rider, outs: { SkyCarRide.Output }): boolean
		local worked, done = false, true
		local function did(ok: boolean)
			worked = true
			done = done and ok
		end
		for _, o in outs do
			if o.kind == RO.SeatMe then
				did(deps.fire(car, EVENT.Ride, o.dest) and seatIn(car, player))
			elseif o.kind == RO.Seat then
				did(seatIn(car, player))
			elseif o.kind == RO.SendGo then
				did(deps.fire(car, EVENT.Go, nil))
			elseif o.kind == RO.Reseat then
				did(true)
				local humanoid = humanoidOf(player)
				local seat: Seat? = nil
				for _, s in car.seats do
					if s.Name == rider.seat then
						seat = s
					end
				end
				if alive(humanoid) and seat ~= nil then
					local h, again = humanoid :: Humanoid, seat :: Seat
					RunService.Heartbeat:Once(function()
						if alive(h) and again.Occupant == nil then
							again.Disabled = false
							again:Sit(h)
						end
					end)
				else
					car.riders[player] = nil
				end
			elseif o.kind == RO.SkipTo then
				-- the pad was found before the rider left the flow (self.event)
				local pad = if o.dest ~= nil then SkyCarPads.arrival(state.bays, o.dest) else nil
				car.riders[player] = nil
				if pad ~= nil then
					task.spawn(skipTo, player, pad, deps.failed)
				end
				did(pad ~= nil)
			end
		end
		if rider.state == SkyCarRide.State.Outside and car.riders[player] == rider then
			car.riders[player] = nil
		end
		return worked and done
	end

	local function fireRider(car: Car, player: Player, rider: Rider, event: SkyCarRide.Event): boolean
		car.riders[player] = rider
		return apply(car, player, rider, SkyCarRide.fire(rider, event, rideCtx(car), deps.now()))
	end

	function self.event(car: Car, player: Player, event: SkyCarRide.Event): boolean
		local dest = car.machine.dest
		if event.kind == RE.Skip and (dest == nil or SkyCarPads.arrival(state.bays, dest) == nil) then
			say(car.id .. "nopad", MODULE .. car.id .. ": a SKIP found no Arrival pad at its destination")
			return false
		end
		local rider = car.riders[player]
		return fireRider(car, player, if rider ~= nil then rider else SkyCarRide.new(), event)
	end

	function self.prompt(car: Car)
		if #car.prompts == 0 then
			return
		end
		local m = car.machine
		local free = if car.held then 0 else C.Seats - SkyCarCar.riders(car)
		local view = SkyCarRide.prompt({
			state = m.state,
			dest = m.dest,
			free = free,
			atArrival = SkyCarCar.atArrival(car),
			homeBay = m.homeBay,
		}, SkyCarCar.dests(state, car), C.Words)
		car.promptDest = view.dest
		for _, prompt in car.prompts do
			if prompt.ActionText ~= view.text then
				prompt.ActionText = view.text
			end
			if prompt.Enabled ~= view.visible then
				prompt.Enabled = view.visible
			end
		end
	end

	local function press(car: Car, player: Player)
		for _, other in state.cars do
			if other ~= car and other.locked and other.riders[player] ~= nil then
				say(car.id .. "locked", MODULE .. "a RIDE press from a rider held in another car is refused")
				return
			end
		end
		self.event(car, player, { kind = RE.Prompt, dest = car.promptDest })
	end

	local function occupancy(car: Car, i: number)
		local seat = car.seats[i]
		local was: Humanoid?, now: Humanoid? = car.occupants[i], seat.Occupant
		if was == now then
			return
		end
		if was ~= nil then
			car.occupants[i], car.satAt[i] = nil, nil
			local player = Players:GetPlayerFromCharacter(was.Parent)
			local rider = if player ~= nil then car.riders[player] else nil
			if player ~= nil and rider ~= nil then
				fireRider(car, player, rider, { kind = RE.LeftSeat })
			end
		end
		if now ~= nil then
			car.occupants[i], car.satAt[i] = now, deps.now()
			local player = Players:GetPlayerFromCharacter(now.Parent)
			if player ~= nil then
				self.event(car, player, { kind = RE.Sat, seat = seat.Name })
			end
		end
		SkyCarCar.guardSeats(car)
		local s = car.machine.state
		if SkyCarCar.riders(car) == 0 and (s == CAR.Boarding or s == CAR.Landed) then
			deps.fire(car, EVENT.Emptied, nil)
		end
		self.prompt(car)
	end

	function self.attach(car: Car, scope: Scope.Scope)
		local seats, points = {}, {}
		for _, seat in car.seats do
			table.insert(seats, vec(seat.Position))
		end
		for _, rideAt in car.rideAts do
			table.insert(points, vec(rideAt.WorldPosition))
		end
		car.reach = SkyCarSpots.reach(seats, points, C.PromptDistance, C.PromptMargin)
		for _, rideAt in car.rideAts do
			local prompt = Instance.new("ProximityPrompt")
			prompt.MaxActivationDistance = car.reach
			prompt.HoldDuration = PRESS
			prompt.RequiresLineOfSight = false
			prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
			prompt.Enabled = false
			prompt.Parent = rideAt
			table.insert(car.prompts, prompt)
			scope:add(prompt.Triggered:Connect(function(player: Player)
				press(car, player)
			end))
		end
		for i, seat in car.seats do
			scope:add(seat:GetPropertyChangedSignal(PROP.Occupant):Connect(function()
				occupancy(car, i)
			end))
		end
		self.prompt(car)
	end

	function self.carState(car: Car)
		for player, rider in table.clone(car.riders) do
			fireRider(car, player, rider, { kind = RE.CarState, state = car.machine.state })
		end
		self.prompt(car)
	end

	function self.setOut(car: Car)
		local taken = bodies()
		for _, humanoid in table.clone(car.occupants) do
			local player = Players:GetPlayerFromCharacter(humanoid.Parent)
			if player ~= nil then
				car.riders[player] = nil
			end
			local model = humanoid.Parent
			if model ~= nil and model:IsA("Model") then
				LiftBodies.place(model :: Model, exitFrame(car.rest, taken))
			end
		end
	end

	function self.clearCabin(car: Car)
		local floor, dome = bodyPart(car, PART.Body.Floor), bodyPart(car, PART.Body.Dome)
		if floor == nil or dome == nil then
			return
		end
		local rootCf = car.root.CFrame
		local cabin = SkyCarSpots.cabin(boxIn(rootCf, floor), boxIn(rootCf, dome))
		local lo, hi = cabin.min, cabin.max
		local centre = Vector3.new((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2)
		local size = Vector3.new(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
		local found = LiftBodies.rootsIn(rootCf * CFrame.new(centre), size)
		local models: { Model } = {}
		for model in found do
			table.insert(models, model)
		end
		-- in a fixed order, so the spots go the same way each time
		table.sort(models, function(a: Model, b: Model): boolean
			return a:GetFullName() < b:GetFullName()
		end)
		local list: { SkyCarSpots.Body } = {}
		for _, model in models do
			local humanoid = model:FindFirstChildOfClass(CLASS.Humanoid) :: Humanoid?
			table.insert(list, {
				at = vec(rootCf:PointToObjectSpace(found[model].Position)),
				seated = humanoid ~= nil and seatedIn(car, humanoid),
			})
		end
		local standers = SkyCarSpots.standers(cabin, list)
		if #standers == 0 then
			return
		end
		local spots = SkyCarPads.exitPoints(car.rest, C.Seats, C)
		for k, i in SkyCarSpots.setOutSpots(spots, bodies(), EXIT_CLEAR, #standers) do
			LiftBodies.place(models[standers[k]], SkyCarCar.frame(spots[i]))
		end
	end

	function self.forget(player: Player)
		for _, car in state.cars do
			car.riders[player] = nil
		end
	end

	return self
end

return table.freeze(SkyCarRiders)
