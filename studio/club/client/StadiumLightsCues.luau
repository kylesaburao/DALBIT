--!strict
-- The stadium's staff LIGHTS cues on each client (brief 46 item 38): RigStadium's receiver for the cue ClubLights
-- publishes on the venue's Configuration (ClubLightsNames.Attr: Kind, At, Until). Thin runtime glue over StadiumLightsRules,
-- which says what each kind shows; the session shows it on its own rig. CONFETTI and FOG BLAST are StadiumBlasts'.
--   StadiumLightsCues.start(deps) -> Handle?
--     deps.venueId, deps.entry (the venue's Kit.ShowVenues entry: its Names.Config and Show.Flash.MaxRate), deps.warn. An
--     entry naming no Config warns and returns nil.
--     It yields nothing: the Config is taken as it arrives, its cue read then (a client arriving mid-cue takes it on the
--     next frame) and followed by its attribute signal. The values: the burst's period 1 / Show.Flash.MaxRate and a
--     flash's length Kit.ClubLife.Show.Flash.OnSeconds; each lamp's own flash limit is the session's, where the lamp is
--     written
--   StadiumLightsCues.step(h, key, pos, calm) -> StadiumLightsRules.Over?
--     one frame with music (key the track's, pos its TimePosition, calm the player's reduce motion): what to show on top of
--     the frame. It sets the local player's ClubLightsNames.Player.Running to the kind running, as ClubLightsRig does, so the
--     STAFF panel lights what this client's rig shows; with no cue it costs one check. No Config warns once
--   StadiumLightsCues.laserForce(h, key, input) -> Force?
--     the staff's laser force on the laser engine (brief 51 items 39, 53 and 82): the Config's LaserLevel and LaserAt (the
--     STAFF LASERS row) and its LIGHTS cue Kind and At (LASER SWEEP) through Show/Laser/LaserForce.read, with input's
--     nowBeat, beatAt, downbeats, beatsPerBar and bars (LaserForce.Input's). Read again only when one of those attributes
--     changes or key changes; kept until nowBeat reaches its end. A press LaserForce reads as Invalid or NoDownbeat warns
--     once and plays nothing
--   StadiumLightsCues.clear(h): the cue shown no more: Running unset. A later step takes the cue again if it still runs
--   StadiumLightsCues.stop(h): its connections off and Running unset; later calls do nothing
-- Running has two writers, this and ClubLightsRig, each writing only when its own kind changes. This one unsets only what
-- it set; a cue running in both venues at once shows the last written until one ends.
-- ECLIPSE's Sweep flag isn't set here (RaveRig reads it). State: each handle's own; the module holds none. Nothing it sets
-- replicates. Test: the decisions are StadiumLightsRules' (studio/club/tests/show/stadium_lights.luau) and the session's
-- wiring studio/club/tests/stadium_render_leds.luau. ModuleScript at ReplicatedStorage.DalbitClub.StadiumLightsCues. Mirror of
-- studio/club/client/StadiumLightsCues.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubLightsNames = require("./ClubLightsNames")
local ClubWarn = require("./ClubWarn")
local ListenerClock = require("../DalbitMix/ListenerClock")
local LaserForce = require("./Show/Laser/LaserForce")
local LaserNames = require("./Show/Laser/LaserNames")
local StadiumLightsRules = require("./StadiumLightsRules")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

local MODULE = "StadiumLightsCues"
local A = ClubLightsNames.Attr
local RUNNING = ClubLightsNames.Player.Running

-- the fields of a venue entry read here
export type Entry = {
	Names: { Config: string? },
	Show: { Flash: { MaxRate: number } },
}
export type Deps = {
	venueId: string,
	entry: Entry,
	warn: (message: string) -> (),
}
-- what laserForce reads beside the Config: LaserForce.Input's song fields
export type ForceInput = {
	nowBeat: number,
	beatAt: (serverTime: number) -> number?,
	downbeats: { number },
	beatsPerBar: number,
	bars: (level: LaserNames.Level, shape: LaserNames.Shape?, atBeat: number) -> number?,
}
export type Handle = {
	rules: StadiumLightsRules.State,
	scope: Scope.Scope,
	warnOnce: ClubWarn.Warner,
	config: Instance?,
	configConn: RBXScriptConnection?,
	read: StadiumLightsRules.Read,
	-- the kind this set on the local player
	running: string?,
	stopped: boolean,
	-- the laser force read last, the track it was read for, and whether a press changed since
	force: LaserForce.Force?,
	forceKey: string?,
	forceDirty: boolean,
}

local StadiumLightsCues = {}

-- the kind running, on the local player when it changes (the header's)
local function running(h: Handle, kind: string?)
	if kind == h.running then
		return
	end
	local player = Players.LocalPlayer
	if player ~= nil and (kind ~= nil or player:GetAttribute(RUNNING) == h.running) then
		player:SetAttribute(RUNNING, kind)
	end
	h.running = kind
end

-- the venue's Config taken: its cue read now and at each change
local function hookConfig(h: Handle, config: Instance)
	h.config = config
	local old = h.configConn
	if old ~= nil then
		old:Disconnect()
	end
	h.configConn = config.AttributeChanged:Connect(function(name: string)
		if name == A.Kind or name == A.At or name == A.Until then
			StadiumLightsRules.read(h.rules, h.read)
		end
		if name == A.Kind or name == A.At or name == A.LaserLevel or name == A.LaserAt then
			h.forceDirty = true
		end
	end)
	StadiumLightsRules.read(h.rules, h.read)
	h.forceDirty = true
end

function StadiumLightsCues.start(deps: Deps): Handle?
	local configName = deps.entry.Names.Config
	if configName == nil then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): the venue names no Config; it takes no staff LIGHTS cues")
		return nil
	end
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local h: Handle
	h = {
		rules = StadiumLightsRules.new({
			flashGap = 1 / deps.entry.Show.Flash.MaxRate,
			flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
			warn = warnOnce,
		}),
		scope = Scope.new(),
		warnOnce = warnOnce,
		config = nil,
		configConn = nil,
		read = function(name: string): unknown
			local config = h.config
			return if config ~= nil then config:GetAttribute(name) else nil
		end,
		running = nil,
		stopped = false,
		force = nil,
		forceKey = nil,
		forceDirty = true,
	}
	local function take(inst: Instance)
		if inst ~= h.config and inst.Name == configName then
			hookConfig(h, inst)
		end
	end
	h.scope:add(ReplicatedStorage.ChildAdded:Connect(take))
	local found = ReplicatedStorage:FindFirstChild(configName)
	if found ~= nil then
		take(found)
	end
	return h
end

function StadiumLightsCues.step(h: Handle, key: string?, pos: number, calm: boolean): StadiumLightsRules.Over?
	if h.stopped then
		return nil
	end
	if h.config == nil then
		h.warnOnce("the venue's Config isn't there yet", "its staff LIGHTS cues wait for it")
		return nil
	end
	if h.rules.published.kind == nil and h.running == nil then
		return nil
	end
	local over, kind = StadiumLightsRules.step(h.rules, key, pos, calm, ListenerClock.now(), h.read)
	running(h, kind)
	return over
end

function StadiumLightsCues.laserForce(h: Handle, key: string?, input: ForceInput): LaserForce.Force?
	if h.stopped or h.config == nil then
		return nil
	end
	if key ~= h.forceKey then
		h.forceKey, h.forceDirty = key, true
	end
	if h.forceDirty then
		h.forceDirty = false
		local read = h.read
		local force, why = LaserForce.read({
			level = read(A.LaserLevel),
			pressedAt = read(A.LaserAt),
			kind = read(A.Kind),
			at = read(A.At),
			nowBeat = input.nowBeat,
			beatAt = input.beatAt,
			downbeats = input.downbeats,
			beatsPerBar = input.beatsPerBar,
			bars = input.bars,
		})
		h.force = force
		if why == LaserForce.Why.Invalid or why == LaserForce.Why.NoDownbeat then
			h.warnOnce("a staff laser press can't be placed on the track; it plays nothing", why)
		end
	end
	local force = h.force
	if force ~= nil and input.nowBeat >= force.untilBeat then
		h.force = nil
	end
	return h.force
end

function StadiumLightsCues.clear(h: Handle)
	if not h.stopped then
		running(h, nil)
	end
end

function StadiumLightsCues.stop(h: Handle)
	if h.stopped then
		return
	end
	running(h, nil)
	h.stopped = true
	h.scope:clean()
	local conn = h.configConn
	if conn ~= nil then
		conn:Disconnect()
		h.configConn = nil
	end
end

return table.freeze(StadiumLightsCues)
