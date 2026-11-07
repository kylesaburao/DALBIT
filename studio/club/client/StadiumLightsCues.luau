--!strict
-- The stadium's staff LIGHTS cues on each client (brief 46 item 38): RigStadium's receiver for the cue ClubLights
-- publishes on the venue's Configuration (ClubLightsNames.Attr: Kind, At, Until). Thin runtime glue over StadiumLightsRules,
-- which says what each kind shows; the session shows it on its own rig. CONFETTI and FOG BLAST are StadiumBlasts'.
--   StadiumLightsCues.start(deps) -> Handle?
--     deps.venueId, deps.entry (the venue's Kit.ShowVenues entry: its Names.Config, Show.Flash.MaxRate and Rave.NominalBeat),
--     deps.projectors (the room's laser projectors, nil with no room: no sweep), deps.warn. An entry naming no Config warns
--     and returns nil.
--     It yields nothing: the Config is taken as it arrives, its cue read then (a client arriving mid-cue takes it on the
--     next frame) and followed by its attribute signal. The values: the flash gap 1 / Show.Flash.MaxRate, a flash's length
--     Kit.Detail.FLASH_ON, the sweep's ECLIPSE's published rave values (ClubRave.params of Kit.ClubLife.Client) and, for a
--     track with no tempo, Rave.NominalBeat
--   StadiumLightsCues.step(h, key, pos, calm) -> StadiumLightsRules.Over?
--     one frame with music (key the track's, pos its TimePosition, calm the player's reduce motion): what to show on top of
--     the frame. It sets the local player's ClubLightsNames.Player.Running to the kind running, as ClubLightsRig does, so the
--     STAFF panel lights what this client's rig shows; with no cue it costs one check. No Config warns once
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
local ClubRave = require("./ClubRave")
local ClubWarn = require("./ClubWarn")
local RoomTypes = require("./Show/RoomTypes")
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
	Rave: { NominalBeat: number },
}
export type Deps = {
	venueId: string,
	entry: Entry,
	projectors: { RoomTypes.Projector }?,
	warn: (message: string) -> (),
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
	end)
	StadiumLightsRules.read(h.rules, h.read)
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
			flashOn = Kit.Detail.FLASH_ON,
			beat = deps.entry.Rave.NominalBeat,
			params = ClubRave.params(Kit.ClubLife.Client),
			projectors = deps.projectors,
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
	local over, kind = StadiumLightsRules.step(h.rules, key, pos, calm, workspace:GetServerTimeNow(), h.read)
	running(h, kind)
	return over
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
