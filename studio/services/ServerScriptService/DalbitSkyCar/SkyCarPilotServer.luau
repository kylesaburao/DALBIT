--!strict
-- The player-flown sky cars on the server (brief 69): the wiring of the pilot glue. It makes the shared state
-- (SkyCarPilotCars) and the glue context, the remote (SkyCarPilotRemotes) and its verbs, the fleet cars' FLY prompts, the
-- tick and the players' comings and goings. SkyCarPilots decides everything; SkyCarPilotApply and SkyCarPilotBoard do it.
--   SkyCarPilotServer.start(fleet, remoteFolder) -> () -> ()   started after the fleet (SkyCar.server); the returned
--                                       function cleans every connection
-- Who may fly (items 1, 25): SkyCarPilotRules.access over the Player's attributes named by
-- SkyCarPilotRules.accessNames(Kit.Store, Kit.Atmosphere.Staff): brief 61's VIP pass (published by the profile server)
-- and the staff flag (set by DalbitSky's SkyStaff), read fresh at every press.
-- The verbs (SkyCarPilotRemotes' header is the protocol):
--   Summon     refused at once without VIP or staff (NoAccess) or while the cooldown runs (Cooldown); else the spot is
--              found first (findSpot) and, with none, Failed NoSpot; else Summon fires with indoors from
--              SkyCarPilotProbe.indoors (item 9's marker)
--   SendAway   the named car or the sender's own; a staff's send of another's car is answered with Rows too
--   Lock, Unlock   the sender's own car; Exit SkyCarPilotBoard.exit
--   Flew, Touchdown   optional sample hints. Server motion edges fire synchronously while the pilot is seated.
--              Only a stopped landing within LandHeight after travel can give rooftop credit.
--   Section, Rows   answered (Rows only for staff: else Failed NoAccess)
-- findSpot (items 9 and 69): SkyCarPilotPlace.pick over SkyCarPilotPlace.candidates round the player's root (beside
-- first, Kit.SkyCar.Pilot.BesideMargin past the car's half width): each candidate's flat ground (SkyCarPilotProbe.below
-- from the car's height over the band's top) within Kit.SkyCar.Flight.ExitDrop of the floor under the player (SkyCarPilotProbe.below from the root, any slope, to HeightProbe), room for the car on
-- it (SkyCarPilotProbe.open's box), and the first of its Kit.SkyCar.Pilot.SkyBearings sky-point bearings whose drop-in
-- (SkyCarPilotPlace.dropIn) sweeps clear (SkyCarPilotProbe.sweep over SkyCarPilotPlace.corridor), so a canopy over the
-- deck turns the dive, never sends it to a roof far below. Indoors the box or the sweep fails under the ceiling, so the
-- same search finds the nearest open spot outside on the player's level. A Summon always answers: a search that finds
-- nothing, or throws (warned), is Failed NoSpot.
-- The tick (RunService.Heartbeat): ReserveEnd for each car SkyCarPilots.due names, then each scripted flight
-- (SkyCarPilotFlights.tick), then each fleet replacement (glue.replacing, items 6 and 68) against the player cars'
-- Roots and the template's extents (a car gone is no longer there): one waiting to start is handed to
-- SkyCarFleet.replace, the new car given its FLY prompts, once its whole approach is clear
-- (SkyCarPilotPlace.pathClear over its corridor with Kit.SkyCar.Pilot.ApproachMargin); one flying is paused (SkyCarFleet.pause) while a player car is on the rest of its flight from where it is
-- now, resumed once clear, and dropped once it has landed or left the fleet. A leaving player fires OwnerLeft (item 31)
-- and is forgotten by the probe; a VIP or staff attribute change pushes their Section. A goal's stat goes to ProfileApi.bump (the DalbitProfile owner API).
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotServer. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")
local SkyCarPilotNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames")
local SkyCarPilotRules = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotRules")
local SkyCarPilots = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilots")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local ProfileApi = require("../DalbitProfile/ProfileApi")
local SkyCarBuild = require("./SkyCarBuild")
local SkyCarFleet = require("./SkyCarFleet")
local SkyCarRecovery = require("./SkyCarRecovery")
local SkyCarPilotApply = require("./SkyCarPilotApply")
local SkyCarPilotBoard = require("./SkyCarPilotBoard")
local SkyCarPilotCars = require("./SkyCarPilotCars")
local SkyCarPilotCheck = require("./SkyCarPilotCheck")
local SkyCarPilotEffects = require("./SkyCarPilotEffects")
local SkyCarPilotFlights = require("./SkyCarPilotFlights")
local SkyCarPilotPlace = require("./SkyCarPilotPlace")
local SkyCarPilotProbe = require("./SkyCarPilotProbe")
local SkyCarPilotRemotes = require("./SkyCarPilotRemotes")

type Glue = SkyCarPilotCars.Glue
type Request = SkyCarPilotCheck.Request
type Vec = SkyCarTypes.Vec

local P, F = Kit.SkyCar.Pilot, Kit.SkyCar.Flight
local VERB, REPLY, REASON = SkyCarPilotNames.Verb, SkyCarPilotNames.Reply, SkyCarPilotNames.Reason
local EVENT = SkyCarPilots.Event
local NAMES = SkyCarPilotRules.accessNames(Kit.Store, Kit.Atmosphere.Staff)
local MODULE = "DalbitSkyCar.SkyCarPilotServer: "

local say = SayOnce.new(warn)

local SkyCarPilotServer = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function access(player: Player): SkyCarPilotRules.Access
	return SkyCarPilotRules.access(NAMES, function(name: string): unknown
		return player:GetAttribute(name)
	end)
end

local function vec(v: Vector3): Vec
	return SkyCarVec.new(v.X, v.Y, v.Z)
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0 then f.Unit else nil
end

local function findSpot(glue: Glue, root: BasePart): SkyCarPilotCars.Spot?
	-- the car's footprint squared to its longer side, so the box fits it whichever way it faces
	local size = glue.state.size
	local across = math.max(size.X, size.Z)
	local box = Vector3.new(across, size.Y, across)
	local gap = across / 2 + P.BesideMargin
	local at = root.Position
	local floor = glue.probe.below(at, F.HeightProbe, true)
	if floor == nil then
		return nil
	end
	local side = flat(root.CFrame.RightVector)
	local candidates = SkyCarPilotPlace.candidates(vec(at), vec(side or Vector3.xAxis), gap, P)
	local ground, away = SkyCarPilotPlace.pick(candidates, vec(at), vec(floor), F.ExitDrop, P.SkyBearings, {
		ground = function(c: Vec): Vec?
			-- from a car's height over the band's top down past its bottom: every flat surface in the band
			local top = floor.Y + F.ExitDrop + size.Y
			local hit = glue.probe.below(Vector3.new(c.x, top, c.z), size.Y + 2 * F.ExitDrop)
			return if hit ~= nil then vec(hit) else nil
		end,
		fits = function(g: Vec): boolean
			return glue.probe.open(Vector3.new(g.x, g.y, g.z), box)
		end,
		clear = function(g: Vec, out: Vec): boolean
			local plan = SkyCarPilotPlace.dropIn(g, out, Kit.SkyCar, P.DropTime)
			return glue.probe.sweep(SkyCarPilotPlace.corridor(plan, 0, vec(size)), size)
		end,
		forward = vec(flat(root.CFrame.LookVector) or Vector3.zAxis),
	})
	if ground == nil or away == nil then
		return nil
	end
	return { ground = Vector3.new(ground.x, ground.y, ground.z), away = Vector3.new(away.x, away.y, away.z) }
end

local function section(glue: Glue, player: Player): { [string]: unknown }
	local t = now()
	local left = SkyCarPilots.cooldownLeft(glue.state.reg, player.UserId, t)
	local car = SkyCarPilots.carOf(glue.state.reg, player.UserId)
	local s = SkyCarPilotRules.section(access(player), left, car ~= nil)
	return {
		summon = s.summon,
		wait = s.wait,
		readyAt = if s.summon == SkyCarPilotRules.Summon.Wait then t + left else 0,
		getVip = s.getVip,
		sendAway = s.sendAway,
		car = car,
	}
end

local function rows(glue: Glue): { SkyCarPilots.Row }
	local aboard: { [number]: number } = {}
	for id, car in glue.state.cars do
		aboard[id] = SkyCarPilotCars.passengers(car)
	end
	local names: { [number]: string } = {}
	for _, p in Players:GetPlayers() do
		names[p.UserId] = p.DisplayName
	end
	return SkyCarPilots.rows(glue.state.reg, aboard, names)
end

-- the remote's verbs, each on one checked, rate-limited request
-- Sample independently of packet order. A start requires both travel and
-- speed. Parking high leaves a landing pending until the car reaches a surface.
local function observe(glue: Glue, car: SkyCarPilotCars.PilotCar)
	local motion, pilot, i = car.motion, car.pilot, car.pilotSeat
	if
		motion == nil
		or pilot == nil
		or i == nil
		or car.seats[i].Occupant ~= pilot
		or car.flight ~= nil
		or car.recovery ~= nil
		or car.root.Anchored
	then
		return
	end
	local record = SkyCarPilots.car(glue.state.reg, car.id)
	local player = Players:GetPlayerByUserId(car.owner)
	if
		record == nil
		or record.state ~= SkyCarPilots.State.Piloted
		or player == nil
		or pilot.Parent ~= player.Character
		or pilot.Health <= 0
	then
		return
	end
	local moving = not glue.probe.stopped(car.root)
	local height = if motion.travelling and not moving then glue.probe.height(car.root) else F.HeightProbe
	local position = car.root.Position
	local start, land = SkyCarPilotCheck.observe(motion, moving, position ~= car.restPosition, height, F)
	if not moving then
		car.restPosition = position
	end
	if start then
		glue.fire(EVENT.Flew, { player = car.owner, car = car.id, riders = SkyCarPilotCars.passengers(car) })
	elseif land then
		glue.fire(EVENT.Touchdown, { player = car.owner, car = car.id, roof = glue.probe.roof(car.root) })
	end
end

local function verbs(glue: Glue, remote: RemoteEvent): SkyCarPilotRemotes.Verbs
	local function sample(player: Player, _r: Request)
		local car = SkyCarPilotBoard.pilotCar(glue, player)
		if car ~= nil then
			observe(glue, car)
		end
	end
	local function refused(player: Player, verb: string, refusal: string?)
		if refusal ~= nil then
			glue.failed(player, verb, SkyCarPilotCheck.reason(refusal))
		end
	end
	local function own(player: Player, event: SkyCarPilots.PilotEvent, verb: string)
		local id = SkyCarPilots.carOf(glue.state.reg, player.UserId)
		refused(player, verb, glue.fire(event, { player = player.UserId, access = access(player), car = id }))
	end
	return {
		[VERB.Summon] = function(player: Player, _r: Request)
			local a = access(player)
			local mayFly = SkyCarPilotRules.mayFly(a)
			local waitLeft = SkyCarPilots.cooldownLeft(glue.state.reg, player.UserId, now())
			local early: SkyCarPilotNames.Reason? = SkyCarPilotCheck.summon(mayFly, waitLeft, true)
			if early ~= nil then
				return glue.failed(player, VERB.Summon, early)
			end
			local character = player.Character
			local root = if character ~= nil then character.PrimaryPart else nil
			local spot: SkyCarPilotCars.Spot? = nil
			if root ~= nil then
				local ok, found = pcall(findSpot, glue, root)
				if ok then
					spot = found
				else
					say(VERB.Summon, MODULE .. "the summon's spot search failed (" .. tostring(found) .. "); NoSpot")
				end
			end
			local refusal: SkyCarPilotNames.Reason? =
				SkyCarPilotCheck.summon(mayFly, waitLeft, character ~= nil and spot ~= nil)
			if refusal ~= nil or character == nil or spot == nil then
				return glue.failed(player, VERB.Summon, refusal or REASON.NoSpot)
			end
			glue.spots[player.UserId] = spot
			local ctx = { player = player.UserId, access = a, indoors = glue.probe.indoors(character) }
			refused(player, VERB.Summon, glue.fire(EVENT.Summon, ctx))
			glue.spots[player.UserId] = nil
		end,
		[VERB.SendAway] = function(player: Player, r: Request)
			local id = if r.car ~= nil then r.car else SkyCarPilots.carOf(glue.state.reg, player.UserId)
			local refusal = glue.fire(EVENT.SendAway, { player = player.UserId, access = access(player), car = id })
			refused(player, VERB.SendAway, refusal)
			if refusal == nil and r.car ~= nil then
				SkyCarPilotRemotes.send(remote, player, REPLY.Rows, rows(glue))
			end
		end,
		[VERB.Lock] = function(player: Player, _r: Request)
			own(player, EVENT.Lock, VERB.Lock)
		end,
		[VERB.Unlock] = function(player: Player, _r: Request)
			own(player, EVENT.Unlock, VERB.Unlock)
		end,
		[VERB.Flew] = sample,
		[VERB.Touchdown] = sample,
		[VERB.Exit] = function(player: Player, _r: Request)
			sample(player, _r)
			SkyCarPilotBoard.exit(glue, player)
		end,
		[VERB.Section] = function(player: Player, _r: Request)
			SkyCarPilotRemotes.send(remote, player, REPLY.Section, section(glue, player))
		end,
		[VERB.Rows] = function(player: Player, _r: Request)
			if not access(player).staff then
				return glue.failed(player, VERB.Rows, REASON.NoAccess)
			end
			SkyCarPilotRemotes.send(remote, player, REPLY.Rows, rows(glue))
		end,
	}
end

local function newGlue(fleet: SkyCarFleet.Fleet, remote: RemoteEvent, folder: Instance, template: Model): Glue
	local glue = {} :: Glue
	glue.state = SkyCarPilotCars.new(folder, template)
	glue.fleet = fleet
	glue.probe = SkyCarPilotProbe.new(folder)
	glue.now = now
	glue.dirty = {}
	glue.spots = {}
	glue.fleetPrompts = {}
	glue.replacing = {}
	glue.access = access
	function glue.failed(player: Player, what: string, reason: SkyCarPilotNames.Reason)
		SkyCarPilotRemotes.failed(remote, player, what, reason)
	end
	function glue.bump(userId: number, stat: string)
		local player = Players:GetPlayerByUserId(userId)
		if player == nil or not ProfileApi.bump(player, stat, 1) then
			say(stat, MODULE .. "a goal's " .. stat .. " could not be counted (the pilot left, or no profile)")
		end
	end
	function glue.attach(car: SkyCarPilotCars.PilotCar)
		SkyCarPilotBoard.attach(glue, car)
	end
	function glue.fleetFly(fleetCar)
		SkyCarPilotBoard.fleetFly(glue, fleetCar)
	end
	function glue.fire(event: SkyCarPilots.PilotEvent, ctx: SkyCarPilots.Ctx): string?
		local refusal = SkyCarPilotEffects.drive(glue.state.reg, { event = event, ctx = ctx }, now(), function(e)
			return SkyCarPilotApply.apply(glue, e)
		end, function(f, reason: string)
			say(f.event .. reason, MODULE .. "a follow-up " .. f.event .. " was refused: " .. reason)
		end)
		for userId in glue.dirty do
			local player = Players:GetPlayerByUserId(userId)
			if player ~= nil then
				SkyCarPilotRemotes.send(remote, player, REPLY.Section, section(glue, player))
			end
		end
		table.clear(glue.dirty)
		return refusal
	end
	return glue
end

-- items 6 and 68: each replacement starts once no player car is on its approach, and holds while one is on the rest
local function replaceWhenClear(glue: Glue)
	local held = glue.replacing
	if #held == 0 then
		return
	end
	local cars: { Vec } = {}
	for _, car in glue.state.cars do
		table.insert(cars, vec(car.root.Position))
	end
	local size = vec(glue.state.size)
	local margin = P.ApproachMargin
	local fleet = glue.fleet
	local t = now()
	for i = #held, 1, -1 do
		local r = held[i]
		local fleetCar = r.car
		if fleetCar == nil then
			if SkyCarPilotPlace.pathClear(r.path, cars, size, margin) then
				local fresh = fleet.replace(r.bay, r.pad)
				r.car = fresh
				if fresh == nil then
					table.remove(held, i)
				else
					glue.fleetFly(fresh)
				end
			end
		elseif fleet.state.byId[fleetCar.id] ~= fleetCar or fleetCar.plan == nil then
			table.remove(held, i)
		else
			local since = math.max(0, t - fleetCar.start)
			local rest = SkyCarPilotPlace.corridor(fleetCar.plan, since, size)
			fleet.pause(fleetCar, not SkyCarPilotPlace.pathClear(rest, cars, size, margin))
		end
	end
end

local function tick(glue: Glue)
	local t = now()
	local reg = glue.state.reg
	for _, id in SkyCarPilots.due(reg, t) do
		local record = SkyCarPilots.car(reg, id)
		local car = glue.state.cars[id]
		if record ~= nil and (car == nil or car.recovery == nil) then
			glue.fire(EVENT.ReserveEnd, { player = record.owner, car = id })
		end
	end
	for _, car in glue.state.cars do
		observe(glue, car)
		SkyCarPilotFlights.tick(car, t)
		SkyCarRecovery.tick(glue, car)
	end
	replaceWhenClear(glue)
end

function SkyCarPilotServer.start(fleet: SkyCarFleet.Fleet, remoteFolder: Instance): () -> ()
	local scope = Scope.new()
	local template = SkyCarBuild.template()
	local folder = workspace:FindFirstChild(Kit.SkyCar.Names.CarFolder)
	if template == nil or folder == nil then
		warn(MODULE .. "no car template or no cars' folder; the player-flown cars stay off")
		return function() end
	end
	local remote = SkyCarPilotRemotes.make(remoteFolder)
	local glue = newGlue(fleet, remote, folder, template)
	local listening = SkyCarPilotRemotes.listen(remote, verbs(glue, remote), now)
	scope:add(function()
		listening:clean()
	end)
	for _, fleetCar in fleet.state.cars do
		glue.fleetFly(fleetCar)
	end
	scope:add(fleet.watch(function(fleetCar)
		SkyCarPilotBoard.docked(glue, fleetCar)
	end))
	local playerCleans: { [Player]: () -> () } = {}
	local function joined(player: Player)
		local push = function()
			SkyCarPilotRemotes.send(remote, player, REPLY.Section, section(glue, player))
		end
		local a = player:GetAttributeChangedSignal(NAMES.vip):Connect(push)
		local b = player:GetAttributeChangedSignal(NAMES.staff):Connect(push)
		playerCleans[player] = function()
			a:Disconnect()
			b:Disconnect()
		end
	end
	for _, player in Players:GetPlayers() do
		joined(player)
	end
	scope:add(Players.PlayerAdded:Connect(joined))
	scope:add(Players.PlayerRemoving:Connect(function(player: Player)
		local clean = playerCleans[player]
		playerCleans[player] = nil
		if clean ~= nil then
			clean()
		end
		glue.probe.forget(player)
		glue.fire(EVENT.OwnerLeft, { player = player.UserId })
	end))
	scope:add(RunService.Heartbeat:Connect(function()
		tick(glue)
	end))
	scope:add(function()
		for _, clean in playerCleans do
			clean()
		end
		for _, entry in glue.fleetPrompts do
			entry.clean()
		end
		for _, car in glue.state.cars do
			car.recovery = nil
			car.seating = nil
			car.clean()
		end
		table.clear(glue.state.cars)
	end)
	return function()
		scope:clean()
	end
end

return table.freeze(SkyCarPilotServer)
