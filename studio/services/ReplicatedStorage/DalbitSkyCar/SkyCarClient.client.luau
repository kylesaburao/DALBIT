--!strict
-- The sky car on each client (brief 68; docs/detail-notes/68/runtime.md), thin wiring over the client modules. Script
-- (RunContext Client by its meta file) at ReplicatedStorage.DalbitSkyCar.SkyCarClient.
--   The cars: every Model in Workspace[Kit.SkyCar.Names.CarFolder] (Persistent, so every client holds every car), as
--   the folder and its cars arrive, gets its SkyCarMotion and SkyCarSound; one render step (SkyCarNames.Bind.Motion,
--   just before the camera's undo step) poses them all on the server clock. With no folder (no pads in the place) the
--   client waits for one and says nothing.
--   The rider: the local character's Humanoid.SeatPart, when it is a Seat tagged Kit.SkyCar.Names.SeatTag in a car,
--   feeds SkyCarRide (Sat, LeftSeat, CarState); SkyCarCamera keeps the camera in that car's frame; the wind plays in
--   flight (SkyCarSound.wind). The holds (SkyCarRiderLock) are settled by one rule and ended by one path on every
--   exit (the car unlocking or a SKIP, leaving the seat, Humanoid.Died, CharacterRemoving and this script's end): while
--   the rider sits in a car's seat the house prompt gate's SkyCar reason is held (ReplicatedStorage.DalbitPlayer.
--   PromptGate), so no world prompt shows to a seated rider (the boards' R2); while the rider is also Locked the
--   Humanoid's Jumping state is off (which hides the touch jump button, R9) and the jump action
--   (Enum.PlayerActions.CharacterJump, at ContextActionPriority High) is swallowed. Ending a hold undoes it.
--   The pilot (brief 69): while the local character sits in a car whose Piloted attribute (SkyCarNames.Attr.Piloted)
--   holds the local player's UserId, SkyCarPilot flies it from that seat (started and stopped by one rule, settlePilot,
--   on every seat change, the car's Piloted changing and every exit), and the jump hold below is held as for a Locked
--   rider, so the seat's jump never fires (Space and B are the pilot's EXIT, SkyCarPilotInput); the same rule sets
--   SkyCarCamera's chase view for the car flown, and ends it when flying stops.
--   The HUD: SkyCarHudState.model, set from SkyCarRide.view (none for a player's car, whose Owner attribute
--   SkyCarPilotNames.Attr.Owner marks it: its pilot and passengers have SkyCarPilotHud's screens) whenever the rider's or the car's state changes, the car's
--   names, destinations, countdown or flight change, and each new second of its clock (the countdown's, or the time to
--   touchdown: SkyCarMotion.arrivesAt). Its presses send the remote's verbs (SkyCarNames.Remote, FireServer(verb,
--   arg)): Go (RIDE NOW), Skip, and Pick with a bay key, from the pick view or the landed panel's RIDE TO; the landed
--   panel's RIDE (several destinations) opens the pick view. The server's FireClient(player, SkyCarNames.Reply.Failed,
--   verb) is the model's fail. The server handles every RIDE press.
-- Every connection is in this script's scope, a car's or the character's, and ends with it.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local whenChild = require("../DalbitPlayer/LineWhenChild")
local JumpHold = require("../DalbitPlayer/JumpHold")
local PromptGate = require("../DalbitPlayer/PromptGate")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local SkyCarCamera = require("./SkyCarCamera")
local SkyCarDests = require("./SkyCarDests")
local SkyCarHudModel = require("./SkyCarHudModel")
local SkyCarHudState = require("./SkyCarHudState")
local SkyCarMotion = require("./SkyCarMotion")
local SkyCarNames = require("./SkyCarNames")
local SkyCarPadLights = require("./SkyCarPadLights")
local SkyCarPilot = require("./SkyCarPilot")
local SkyCarPilotNames = require("./SkyCarPilotNames")
local SkyCarRide = require("./SkyCarRide")
local SkyCarRiderLock = require("./SkyCarRiderLock")
local SkyCarSound = require("./SkyCarSound")
local SkyCarTypes = require("./SkyCarTypes")

type CarState = SkyCarTypes.CarState
type Dest = SkyCarRide.Dest
type Entry = { car: SkyCarMotion.Car, sound: SkyCarSound.CarSound, state: CarState, scope: Scope.Scope }

local MODULE = "SkyCarClient"
local CFG = Kit.SkyCar
local ATTR, BIND, CLASS, STATE, VERB =
	SkyCarNames.Attr, SkyCarNames.Bind, SkyCarNames.Class, SkyCarNames.State, SkyCarNames.Verb
local EVENT, RIDER = SkyCarRide.Event, SkyCarRide.State
local PILOT_OWNER = SkyCarPilotNames.Attr.Owner
local EXIT = SkyCarRiderLock.Exit
local SEAT_PART = "SeatPart" -- the Humanoid property followed
local KNOWN: { [string]: CarState } = {
	[STATE.Docked] = STATE.Docked,
	[STATE.Boarding] = STATE.Boarding,
	[STATE.Holding] = STATE.Holding,
	[STATE.Flying] = STATE.Flying,
	[STATE.Landed] = STATE.Landed,
	[STATE.Returning] = STATE.Returning,
}
-- the car attributes the HUD's view reads
local VIEWED: { [string]: boolean } = {
	[ATTR.CountdownEnds] = true,
	[ATTR.DestName] = true,
	[ATTR.AtName] = true,
	[ATTR.Dests] = true,
	[ATTR.Start] = true,
}
-- the remote's verbs by their own name, for the server's answers
local VERBS: { [string]: SkyCarTypes.Verb } = { [VERB.Pick] = VERB.Pick, [VERB.Go] = VERB.Go, [VERB.Skip] = VERB.Skip }

local folder = script.Parent
local player = Players.LocalPlayer
local hud = SkyCarHudState.model
local scope = Scope.new()
local lights = SkyCarPadLights.new(CFG)
local camera = SkyCarCamera.new(CFG, player)
local pilot = SkyCarPilot.new(CFG, player)

local cars: { [Model]: Entry } = {}
local carFolder: Instance? = nil
local slots = 0
local remote: RemoteEvent? = nil

-- the local rider: SkyCarRide's record, the car whose seat holds the character, the Humanoid and the wind
local rider = SkyCarRide.new()
local riding: Entry? = nil
local humanoid: Humanoid? = nil
local lockedHumanoid: Humanoid? = nil
local stopWind: (() -> ())? = nil
-- the HUD's clock: the second shown, the clock it counts to and its least (1 for the countdown, 0 to touchdown)
local shownSecond: number? = nil
local shownLeast = 0

local warned: { [string]: boolean } = {}
local function warnOnce(what: string)
	if not warned[what] then
		warned[what] = true
		warn(MODULE .. ": " .. what)
	end
end

local function attr(entry: Entry, name: string): any
	return entry.car.model:GetAttribute(name)
end

local function stringAttr(entry: Entry, name: string): string?
	local v = attr(entry, name)
	return if type(v) == "string" then v else nil
end

local function destsOf(entry: Entry): { Dest }
	local dests, bad = SkyCarDests.decode(stringAttr(entry, ATTR.Dests) or "")
	if bad > 0 then
		warnOnce(entry.car.model:GetFullName() .. "'s " .. ATTR.Dests .. " has " .. bad .. " malformed entries")
	end
	return dests
end

-- ---------------------------------------------------------------- the remote

local function send(verb: SkyCarTypes.Verb, arg: string?)
	local r = remote
	if r == nil then
		warnOnce("no " .. SkyCarNames.Remote .. " remote yet; a press is not sent")
		return
	end
	r:FireServer(verb, arg)
end

-- the server's answer: a verb of ours it refused or could not do, checked
local function answered(kind: unknown, verb: unknown)
	local known = if kind == SkyCarNames.Reply.Failed and type(verb) == "string" then VERBS[verb] else nil
	if known == nil then
		warnOnce("an answer from the server that is no " .. SkyCarNames.Reply.Failed .. " of a verb; ignored")
		return
	end
	SkyCarHudModel.fail(hud, known)
end

local function watchRemote(inst: Instance)
	if inst.Name ~= SkyCarNames.Remote or not inst:IsA(CLASS.RemoteEvent) then
		return
	end
	local r = inst :: RemoteEvent
	remote = r
	scope:add(r.OnClientEvent:Connect(answered))
end

-- ---------------------------------------------------------------- the lock

local lock = SkyCarRiderLock.new({
	seat = {
		hold = function()
			PromptGate.hold(PromptGate.Reason.SkyCar)
		end,
		release = function()
			PromptGate.release(PromptGate.Reason.SkyCar)
		end,
	},
	lock = {
		hold = function()
			local h = humanoid
			if h ~= nil then
				JumpHold.set(h, JumpHold.Reason.Ride, true)
			end
			lockedHumanoid = h
			ContextActionService:BindActionAtPriority(BIND.NoJump, function(): Enum.ContextActionResult
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value, Enum.PlayerActions.CharacterJump)
		end,
		release = function()
			local h = lockedHumanoid
			if h ~= nil then
				JumpHold.set(h, JumpHold.Reason.Ride, false)
			end
			lockedHumanoid = nil
			ContextActionService:UnbindAction(BIND.NoJump)
		end,
	},
})

-- the one rule: the prompt gate held exactly while the rider sits in the car, the jump lock while also Locked or
-- piloting
local function settleLock(exit: SkyCarRiderLock.Exit)
	local entry = riding
	local held = rider.state == RIDER.Locked
		or SkyCarPilot.piloting(pilot) ~= nil
		or (entry ~= nil and attr(entry, SkyCarPilotNames.Attr.Recovering) == true)
	SkyCarRiderLock.settle(lock, riding ~= nil, held, exit)
end

-- the pilot's one rule: flying exactly while the local character sits in a car piloted by the local player
local function settlePilot()
	local entry, h = riding, humanoid
	local seat = if h ~= nil then h.SeatPart else nil
	local mine = entry ~= nil and attr(entry, ATTR.Piloted) == player.UserId
	if entry ~= nil and mine and seat ~= nil and seat:IsA(CLASS.Seat) then
		SkyCarPilot.start(pilot, entry.car.model, seat :: Seat)
	else
		SkyCarPilot.stop(pilot)
	end
	SkyCarCamera.chase(camera, SkyCarPilot.piloting(pilot), SkyCarPilot.bench(pilot))
end

-- ---------------------------------------------------------------- the HUD

-- the clock the HUD's view counts to, and its least second: the countdown's end while Boarding, the touchdown while
-- Flying (the views with a clock, SkyCarRide.clock), none otherwise
local function clockOf(entry: Entry): (number?, number)
	if entry.state == STATE.Boarding then
		local ends = attr(entry, ATTR.CountdownEnds)
		return if type(ends) == "number" then ends else nil, 1
	elseif entry.state == STATE.Flying then
		return SkyCarMotion.arrivesAt(entry.car), 0
	end
	return nil, 0
end

local function refreshHud()
	local entry = riding
	if entry == nil then
		shownSecond = nil
		SkyCarHudModel.setView(hud, nil)
		return
	end
	local ends = attr(entry, ATTR.CountdownEnds)
	local atName = stringAttr(entry, ATTR.AtName) or ""
	local arrives = SkyCarMotion.arrivesAt(entry.car)
	local view = SkyCarRide.view(rider, {
		state = entry.state,
		countdownEnds = if type(ends) == "number" then ends else nil,
		arrivesAt = arrives,
		destName = stringAttr(entry, ATTR.DestName) or "",
		atName = atName,
		dests = destsOf(entry),
		owned = entry.car.model:GetAttribute(PILOT_OWNER) ~= nil,
	}, workspace:GetServerTimeNow(), CFG.Words)
	local _, least = clockOf(entry)
	shownSecond, shownLeast = if view ~= nil then SkyCarRide.clock(view) else nil, least
	SkyCarHudModel.setView(hud, view, atName, if arrives ~= nil then arrives - entry.car.start else nil)
end

-- each frame: a new second of the clock, or a clock that came or went, redraws the HUD (no table is made otherwise)
local function tickHud(now: number)
	local entry = riding
	if entry == nil then
		return
	end
	local at, least = clockOf(entry)
	local second = if at ~= nil then math.max(least, math.ceil(at - now)) else nil
	if second ~= shownSecond or least ~= shownLeast then
		refreshHud()
	end
end

hud.actions = {
	go = function()
		send(VERB.Go)
	end,
	skip = function()
		send(VERB.Skip)
	end,
	ride = function()
		local view = hud.view
		if view == nil or view.kind ~= SkyCarRide.Kind.Landed then
			warnOnce("a RIDE press with no landed panel; not sent")
		elseif view.dest ~= nil then
			send(VERB.Pick, view.dest)
		else
			SkyCarHudModel.openPick(hud, view.dests)
		end
	end,
	choose = function(key: string)
		send(VERB.Pick, key)
	end,
}

-- ---------------------------------------------------------------- the rider

local function updateWind()
	local entry, h = riding, humanoid
	local root = if h ~= nil then h.RootPart else nil
	local wants = entry ~= nil and entry.state == STATE.Flying and root ~= nil
	if wants and stopWind == nil and root ~= nil then
		stopWind = SkyCarSound.wind(root, CFG)
	elseif not wants and stopWind ~= nil then
		local stop = stopWind
		stopWind = nil
		stop()
	end
end

-- feeds the rider an event; the outputs that are the client's are the HUD's (the server seats, reseats and skips)
local function fire(event: SkyCarRide.Event, exit: SkyCarRiderLock.Exit)
	local entry = riding
	local ctx: SkyCarRide.Ctx = if entry ~= nil
		then { car = entry.state, dest = stringAttr(entry, ATTR.Dest) }
		else { car = STATE.Docked, dest = nil }
	SkyCarRide.fire(rider, event, ctx, workspace:GetServerTimeNow())
	settleLock(exit)
	updateWind()
	refreshHud()
end

-- the rider is out of the car, however it happened: the lock ended, the camera upright, the wind and the HUD gone
local function leaveCar(exit: SkyCarRiderLock.Exit)
	riding = nil
	rider = SkyCarRide.new()
	SkyCarPilot.stop(pilot)
	SkyCarRiderLock.release(lock, exit)
	SkyCarCamera.leave(camera)
	updateWind()
	SkyCarHudModel.closePick(hud)
	refreshHud()
end

-- the car a seat belongs to: its ancestor directly in the cars' folder
local function entryOf(seat: BasePart): Entry?
	local at: Instance? = seat
	while at ~= nil and at.Parent ~= carFolder do
		at = at.Parent
	end
	return if at ~= nil and at:IsA(CLASS.Model) then cars[at :: Model] else nil
end

local function onSeat()
	local h = humanoid
	local seat = if h ~= nil then h.SeatPart else nil
	local entry = if seat ~= nil and CollectionService:HasTag(seat, CFG.Names.SeatTag) then entryOf(seat) else nil
	if riding ~= nil and entry ~= riding then
		fire({ kind = EVENT.LeftSeat }, EXIT.LeftSeat)
		-- out of the seat ends the holds, and the camera's frame; a Locked rider stays Locked in SkyCarRide until the
		-- server seats them again
		SkyCarPilot.stop(pilot)
		SkyCarRiderLock.release(lock, EXIT.LeftSeat)
		SkyCarCamera.leave(camera)
		local wasLocked = rider.state == RIDER.Locked
		riding = nil
		if not wasLocked then
			rider = SkyCarRide.new()
		end
		updateWind()
		refreshHud()
	end
	if entry ~= nil and entry ~= riding and seat ~= nil then
		riding = entry
		settlePilot()
		fire({ kind = EVENT.Sat, seat = seat.Name }, EXIT.Unlocked)
		SkyCarCamera.ride(camera, entry.car.cframe)
	end
end

local function watchCharacter(character: Model, characterScope: Scope.Scope)
	characterScope:clean()
	whenChild(character, CLASS.Humanoid, characterScope, function(found)
		if not found:IsA(CLASS.Humanoid) or character.Parent == nil or player.Character ~= character then
			return
		end
		local h = found :: Humanoid
		humanoid = h
		characterScope:add(h:GetPropertyChangedSignal(SEAT_PART):Connect(onSeat))
		characterScope:add(h.Died:Connect(function()
			leaveCar(EXIT.Died)
		end))
		onSeat()
	end)
end

-- ---------------------------------------------------------------- the cars

local function onCarState(entry: Entry)
	local v = attr(entry, ATTR.State)
	-- an unknown state is SkyCarMotion's to warn about; the entry keeps its last
	local to: CarState? = if type(v) == "string" then KNOWN[v] else nil
	if to == nil or to == entry.state then
		return
	end
	local from: CarState = entry.state
	entry.state = to
	SkyCarSound.state(entry.sound, from, to)
	if riding == entry then
		fire({ kind = EVENT.CarState, state = to }, EXIT.Unlocked)
	end
end

local function addCar(inst: Instance)
	if not inst:IsA(CLASS.Model) or cars[inst :: Model] ~= nil then
		return
	end
	local model = inst :: Model
	local car = SkyCarMotion.track(model, CFG, lights, workspace:GetServerTimeNow())
	if car == nil then
		return
	end
	slots += 1
	local entry: Entry =
		{ car = car, sound = SkyCarSound.car(model, slots, CFG), state = car.look.state, scope = Scope.new() }
	cars[model] = entry
	-- SkyCarMotion follows the same attribute for the pose; this connection is the chime's and the rider's
	entry.scope:add(model.AttributeChanged:Connect(function(name: string)
		if name == ATTR.State then
			onCarState(entry)
		elseif name == SkyCarPilotNames.Attr.Recovering and riding == entry then
			settleLock(EXIT.Unlocked)
		elseif name == ATTR.Piloted and riding == entry then
			settlePilot()
			settleLock(EXIT.Unlocked)
		elseif VIEWED[name] and riding == entry then
			refreshHud()
		end
	end))
	onSeat()
end

local function removeCar(inst: Instance)
	local entry = if inst:IsA(CLASS.Model) then cars[inst :: Model] else nil
	if entry == nil then
		return
	end
	if riding == entry then
		leaveCar(EXIT.LeftSeat)
	end
	cars[inst :: Model] = nil
	entry.scope:clean()
	SkyCarSound.destroy(entry.sound)
	SkyCarMotion.destroy(entry.car)
end

local function watchFolder(inst: Instance)
	if carFolder ~= nil or inst.Name ~= CFG.Names.CarFolder then
		return
	end
	carFolder = inst
	scope:add(inst.ChildAdded:Connect(addCar))
	scope:add(inst.ChildRemoved:Connect(removeCar))
	for _, child in inst:GetChildren() do
		addCar(child)
	end
end

-- ---------------------------------------------------------------- the frame

local function frame()
	local now = workspace:GetServerTimeNow()
	for _, entry in cars do
		SkyCarMotion.step(entry.car, now)
		SkyCarSound.update(entry.sound, entry.car.levels)
	end
	local entry = riding
	if entry ~= nil then
		SkyCarCamera.car(camera, entry.car.cframe)
	end
	tickHud(now)
end

-- before the camera's undo step, so the camera's own update follows this frame's car
RunService:BindToRenderStep(BIND.Motion, Enum.RenderPriority.Camera.Value - CFG.CameraUndo - 1, frame)
scope:add(function()
	RunService:UnbindFromRenderStep(BIND.Motion)
end)

local characterScope = Scope.new()
scope:add(function()
	characterScope:clean()
end)
scope:add(player.CharacterAdded:Connect(function(character: Model)
	watchCharacter(character, characterScope)
end))
scope:add(player.CharacterRemoving:Connect(function()
	leaveCar(EXIT.CharacterRemoving)
	humanoid = nil
	characterScope:clean()
end))
scope:add(folder.ChildAdded:Connect(watchRemote))
for _, child in folder:GetChildren() do
	watchRemote(child)
end
scope:add(workspace.ChildAdded:Connect(watchFolder))
local existing = workspace:FindFirstChild(CFG.Names.CarFolder)
if existing ~= nil then
	watchFolder(existing)
end
if player.Character ~= nil then
	watchCharacter(player.Character, characterScope)
end

scope:add(script.Destroying:Connect(function()
	leaveCar(EXIT.Cleanup)
	SkyCarCamera.destroy(camera)
	for model in cars do
		removeCar(model)
	end
	SkyCarPadLights.destroy(lights)
	scope:clean()
end))
