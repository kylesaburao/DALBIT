--!strict
-- Flight readout and seat watchers for the shared transit slot. PilotTravel
-- owns buttons and touch holds. Scheduled passengers use SkyCarHud instead.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Fusion = require("../Packages/Fusion")
local HousePromptRules = require("../DalbitPlayer/HousePromptRules")
local HudProps = require("../DalbitPlayer/HudProps")
local HudViewport = require("../DalbitPlayer/HudViewport")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local SkyCarFlightNames = require("./SkyCarFlightNames")
local SkyCarProbe = require("./SkyCarProbe")
local SkyCarInputKind = require("./SkyCarInputKind")
local SkyCarNames = require("./SkyCarNames")
local SkyCarPassenger = require("./SkyCarPassenger")
local SkyCarPilotHudView = require("./SkyCarPilotHudView")
local SkyCarPilotNames = require("./SkyCarPilotNames")
local SkyCarPilotState = require("./SkyCarPilotState")
local SkyCarSeatWatch = require("./SkyCarSeatWatch")

local PilotTravel = require("./PilotTravel")
local Mode = PilotTravel.Mode
local peek = Fusion.peek
local SCREEN = Kit.SkyCar.Screen
local WORDS = SCREEN.Words
local FLIGHT = Kit.SkyCar.Flight
local MPS = SCREEN.MetersPerStud
local REACH = SCREEN.ClearanceReach
local STREET = SkyCarFlightNames.Attr.Street
local MODULE = "SkyCarPilotHud: "
local OWNER, PILOTED = SkyCarPilotNames.Attr.Owner, SkyCarNames.Attr.Piloted
local player = Players.LocalPlayer
local life = Scope.new()
local scope: HudProps.Scope = Fusion.scoped(Fusion)

local mode = scope:Value(Mode.None)
local input: Fusion.Value<SkyCarPilotHudView.Input> =
	scope:Value(SkyCarInputKind.of(UserInputService:GetLastInputType()))
local readout = scope:Value(SkyCarPassenger.readout(0, FLIGHT.HeightProbe, nil, 0, FLIGHT)) -- the readout the screens show
local pilotName = scope:Value("")
local tooHigh = scope:Value(false)
local function readoutNow(): SkyCarPilotHudView.Readout
	local r = SkyCarPilotState.readout
	return {
		speed = r.speed,
		height = r.height,
		altitude = r.altitude,
		clearance = r.clearance,
		limit = r.limit,
		low = r.low,
		stopped = r.stopped,
		locked = r.locked,
		up = r.up,
		down = r.down,
		boost = r.boost,
	}
end

local function sameReadout(a: SkyCarPilotHudView.Readout, b: SkyCarPilotHudView.Readout): boolean
	return math.floor(a.speed * MPS + 0.5) == math.floor(b.speed * MPS + 0.5)
		and math.floor(a.altitude * MPS + 0.5) == math.floor(b.altitude * MPS + 0.5)
		and SkyCarPilotHudView.clearance(a.clearance, WORDS, MPS, REACH) == SkyCarPilotHudView.clearance(
			b.clearance,
			WORDS,
			MPS,
			REACH
		)
		and a.limit == b.limit
		and a.low == b.low
		and a.stopped == b.stopped
		and a.locked == b.locked
		and a.up == b.up
		and a.down == b.down
		and a.boost == b.boost
end

-- the readout shown: only a change of the words or a flag sets the state, so the HUD never rebuilds on a fraction
local function show(r: SkyCarPilotHudView.Readout)
	if not sameReadout(peek(readout), r) then
		readout:set(r)
	end
end

-- the words of each part, from the readout
local stateWord = scope:Computed(function(use): string
	return SkyCarPilotHudView.state(use(readout), WORDS)
end)
local speedWords = scope:Computed(function(use): string
	return SkyCarPilotHudView.speed(use(readout).speed, WORDS, MPS)
end)
local heightWords = scope:Computed(function(use): string
	return SkyCarPilotHudView.height(use(readout).altitude, WORDS, MPS)
end)
local clearanceWords = scope:Computed(function(use): string
	return SkyCarPilotHudView.clearance(use(readout).clearance, WORDS, MPS, REACH)
end)
local controls = scope:Computed(function(use): SkyCarPilotHudView.Controls
	local kind = use(input)
	local caps = SkyCarPilotHudView.caps(Kit.SkyCar.Flight.Keys, kind, HousePromptRules.Name.GamepadPrefix)
	return SkyCarPilotHudView.controls(use(readout), kind, WORDS, caps)
end)
local toastWords = scope:Computed(function(use): string?
	return SkyCarPilotHudView.toast(use(readout).limit and use(mode) == Mode.Pilot, use(tooHigh), WORDS)
end)

PilotTravel.new(scope, {
	mode = mode,
	controls = controls,
	pilotName = pilotName,
	state = stateWord,
	speed = speedWords,
	height = heightWords,
	clearance = clearanceWords,
	alert = toastWords,
})
local tooHighTurn = 0 -- the latest EXIT-up-high answer; an older one's end clears nothing
life:add(SkyCarPilotState.onTooHigh(function()
	tooHighTurn += 1
	local turn = tooHighTurn
	tooHigh:set(true)
	task.delay(SCREEN.TooHighHold, function()
		if tooHighTurn == turn then
			tooHigh:set(false)
		end
	end)
end))

-- ---------------------------------------------------------------- who the screens are for

local watch = SkyCarSeatWatch.new(player, Kit.SkyCar.Names)
life:add(watch.destroy)
local carScope = Scope.new() -- the passenger car's connections
local sampler = Scope.new() -- the passenger's per-frame sampling
life:add(function()
	sampler:clean()
	carScope:clean()
end)
local ground = SkyCarProbe.params()

-- a player's display name from a UserId attribute, "" when none is here
local function nameOf(id: unknown): string
	local who = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	return if who ~= nil then who.DisplayName else ""
end

-- the pilot's name on the passenger panel: the pilot's, else the owner's while nobody flies
local function renamePilot(car: Model)
	local name = nameOf(car:GetAttribute(PILOTED))
	if name == "" then
		name = nameOf(car:GetAttribute(OWNER))
	end
	pilotName:set(name)
end

local sampled = "" -- the words last sampled
local warnedStreet = false -- the missing street height is warned once
local function sample(car: Model)
	local root = car.PrimaryPart
	if root == nil then
		return
	end
	local character = player.Character
	ground.FilterDescendantsInstances = if character ~= nil then { car, character } else { car }
	local clearance = SkyCarProbe.clearance(ground, root, FLIGHT)
	-- the street's height is on the cars' folder; the world's zero plane while it is not
	local folder = car.Parent
	local street = if folder ~= nil then folder:GetAttribute(STREET) else nil
	local streetY = if type(street) == "number" then street else nil
	if streetY == nil and not warnedStreet then
		warnedStreet = true
		warn(MODULE .. "no " .. STREET .. " on the cars' folder; HEIGHT reads over the world's zero plane")
	end
	local altitude = SkyCarPilotHudView.altitude(root.Position.Y, streetY)
	local speed = root.AssemblyLinearVelocity.Magnitude
	local height = if clearance ~= nil then clearance else SkyCarProbe.missHeight(root.Position.Y, streetY, FLIGHT)
	local reading = SkyCarPassenger.readout(speed, height, clearance, altitude, FLIGHT)
	-- nothing is made unless a shown whole metre or a flag changed
	local key = SkyCarPilotHudView.speed(speed, WORDS, MPS)
		.. SkyCarPilotHudView.height(altitude, WORDS, MPS)
		.. SkyCarPilotHudView.clearance(clearance, WORDS, MPS, REACH)
		.. tostring(reading.low)
		.. tostring(reading.stopped)
	if key ~= sampled then
		sampled = key
		show(reading)
	end
end

local function setMode(now: string)
	if now ~= Mode.Pilot then
		tooHighTurn += 1
		tooHigh:set(false)
	end
	mode:set(now)
end
local function settle()
	carScope:clean()
	sampler:clean()
	local car = watch.car()
	local mine = SkyCarPilotState.readout.piloting
	if mine then
		setMode(Mode.Pilot)
		show(readoutNow())
		return
	end
	-- a passenger of a player's car; the scheduled ride's riders have no Owner and keep SkyCarHud's panel
	if car ~= nil and car:GetAttribute(OWNER) ~= nil then
		setMode(Mode.Passenger)
		renamePilot(car)
		carScope:add(car:GetAttributeChangedSignal(PILOTED):Connect(function()
			renamePilot(car)
		end))
		sampler:add(RunService.Heartbeat:Connect(function()
			sample(car)
		end))
		return
	end
	setMode(Mode.None)
end

life:add(watch.onChanged(settle))
life:add(SkyCarPilotState.onChanged(function()
	if SkyCarPilotState.readout.piloting then
		if peek(mode) ~= Mode.Pilot then
			settle()
		else
			show(readoutNow())
		end
	elseif peek(mode) == Mode.Pilot then
		settle()
	end
end))

-- ---------------------------------------------------------------- the watches

life:add(UserInputService.LastInputTypeChanged:Connect(function(kind: Enum.UserInputType)
	local now = SkyCarInputKind.of(kind)
	if now ~= peek(input) then
		input:set(now)
	end
end))

for _, connection in
	HudViewport.watch(function()
		input:set(SkyCarInputKind.of(UserInputService:GetLastInputType()))
	end)
do
	life:add(connection)
end
settle()
life:add(script.Destroying:Connect(function()
	tooHighTurn += 1
	life:clean()
	Fusion.doCleanup(scope)
end))
