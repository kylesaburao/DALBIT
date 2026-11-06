--!strict
-- ECLIPSE's light rig: the VIP dance inlay, on its own frame handler after ClubRig's.
--   ClubRigInlay.new(ref) -> Inlay  -- the inlay's state for the ObjectValue ref (the script's VipDance), each field
--       written by step only: its flash (0..1), its clock, its last flash (its clock), the Drop count and Burst it last
--       saw, when a burst's start is due to flash (nil for none), the bus's tile levels as last shown with the bus's
--       last flash, and each tile part's number (InlayTiles.index), kept while the part is in the inlay
--   ClubRigInlay.step(inlay, s, dt)  -- one frame of the inlay
-- The inlay's tiles (the DanceTile parts of the model ref names; they stream in with the lower floor, so they may not be
-- here yet) pulse on the club signal ClubRig sets on the rig: each drop's start (Drop counting up) flashes them to
-- VipDanceFlash at once, and each burst's start (Burst turning on) CueLead seconds later, so a burst cue's flash lands
-- on its time and a mapped drop's early rise (its burst starts CueLead ahead) gives way to the drop's own flash on its
-- time; at most one a flash gap (cfg.flashGap, cfg.rampGap with reduce motion on), each falling away over VipDanceDecay
-- seconds (exponentially); between
-- flashes they breathe at VipDanceBase, lifted by VipDanceSwell of the swell (Swell) and VipDanceBeat of the bass beat
-- (Beat). The track's cue map and the loudness detector both act through that signal, so on a track with no map the
-- detector's drops and peaks flash them. Under the cue "Off" they are dark, under "Hold" steady at the top of their
-- breath. While the local player has reduce motion on (the player attribute ClubLife's ReduceMotion names) they glow
-- steady at VipDanceStill instead of pulsing. A glow g shows as Transparency Dim * (1 - g), as the rig's other LED
-- parts. The values come from ReplicatedStorage.ClubLife (Kit.ClubLife.Client); until they are here the tiles stay as
-- built. The bus's tile levels (RaveBus.vip, ClubRigHook's s.vipLevels, by the Build's tile number: InlayTiles.index on
-- the part's position over Plan.CLUB_VIP_DANCE's grid, worked out once per part, so the parts' child order and the
-- tiles not streamed in don't matter) take a tile's place through the inlay's own gate: a rise steeper than a
-- cfg.rampGap's ramp (the floor, whatever the cap) is a flash, at most one a flash gap across the inlay; a rise it holds
-- back ramps over a rampGap instead. A tile whose position is off the grid takes no bus level (it keeps the inlay's own glow), warned once.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigInlay. Mirror of studio/club/client/ClubRigInlay.luau in the
-- project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubNames = require("./ClubNames")
local ClubRigHook = require("./ClubRigHook")
local ClubRigNames = require("./ClubRigNames")
local ClubRigState = require("./ClubRigState")
local InlayTiles = require("./InlayTiles")
local BuildNames = require("../DalbitShared/BuildNames")
local Plan = require("../DalbitShared/Plan")

type State = ClubRigState.State

local L = ClubRigNames.Life
local SIGNAL = ClubNames.Signal

export type Inlay = {
	ref: ObjectValue?,
	flash: number,
	clock: number,
	lastFlash: number,
	drops: number?,
	burst: boolean?,
	pending: number?,
	shown: { [number]: number },
	busFlash: number,
	tiles: { [BasePart]: number | false },
}

local ClubRigInlay = {}

-- an attribute's value: any, as each holds its own kind
local function attr(x: Instance, name: string): any
	return x:GetAttribute(name)
end

function ClubRigInlay.new(ref: ObjectValue?): Inlay
	return {
		ref = ref,
		flash = 0,
		clock = 0,
		lastFlash = -math.huge,
		drops = nil,
		burst = nil,
		pending = nil,
		shown = {},
		busFlash = -math.huge,
		tiles = {},
	}
end

-- a bus tile level through the gate: (the level shown, whether the inlay flashed)
local function gate(
	inlay: Inlay,
	rampGap: number,
	tile: number,
	level: number,
	ownGlow: number,
	dt: number,
	gateOpen: boolean,
	flashed: boolean
): (number, boolean)
	local was = inlay.shown[tile] or ownGlow
	local ramp = dt / rampGap
	local shown = level
	if level - was > ramp then
		if gateOpen then
			flashed = true
		else
			shown = was + ramp
		end
	end
	inlay.shown[tile] = shown
	return shown, flashed
end

-- a tile part's Build number (nil: off the grid, warned once), worked out on its first frame in the inlay
local function tileOf(inlay: Inlay, s: State, p: BasePart): number?
	local known = inlay.tiles[p]
	if type(known) == "number" then
		return known
	elseif known == false then
		return nil
	end
	local at = p.Position
	local tile = InlayTiles.index(Plan, at.X, at.Z)
	if tile ~= nil then
		inlay.tiles[p] = tile
	else
		inlay.tiles[p] = false
		ClubRigHook.warnOnce(s, "a VIP DanceTile off Plan.CLUB_VIP_DANCE's grid takes no bus level, its own glow")
	end
	return tile
end

-- the inlay's own flash this frame, from the club signal's drops and bursts
local function flashes(inlay: Inlay, s: State, life: Instance, dt: number)
	local rig = s.rig
	local dropCount, bursting = attr(rig, SIGNAL.Drop) or 0, rig:GetAttribute(SIGNAL.Burst) == true
	local drops = inlay.drops
	local dropStarts = drops ~= nil and dropCount > drops
	if inlay.burst == false and bursting and not dropStarts then
		inlay.pending = inlay.clock + (attr(life, ClubNames.Config.CueLead) or 0)
	end
	local pending = inlay.pending
	if dropStarts or (pending ~= nil and inlay.clock >= pending) then
		inlay.pending = nil
		if inlay.clock - inlay.lastFlash >= (if s.calm then s.cfg.rampGap else s.cfg.flashGap) then
			inlay.flash, inlay.lastFlash = 1, inlay.clock
		end
	end
	inlay.drops, inlay.burst = dropCount, bursting
	inlay.flash *= math.exp(-dt / attr(life, L.VipDanceDecay))
end

-- the inlay's own glow this frame
local function glowOf(inlay: Inlay, s: State, life: Instance): number
	local rig = s.rig
	local cue = rig:GetAttribute(BuildNames.Rig.Cue) or BuildNames.Rig.CueDefault
	local calmName = life:GetAttribute(ClubNames.Config.ReduceMotion)
	local still = type(calmName) == "string" and Players.LocalPlayer:GetAttribute(calmName) == true
	local base, swellShare, beatShare =
		attr(life, L.VipDanceBase), attr(life, L.VipDanceSwell), attr(life, L.VipDanceBeat)
	if cue == ClubNames.Cue.Off then
		return 0
	elseif still then
		return attr(life, L.VipDanceStill)
	elseif cue == ClubNames.Cue.Hold then
		return base + swellShare + beatShare
	end
	local breath = base + swellShare * (attr(rig, SIGNAL.Swell) or 0) + beatShare * (attr(rig, SIGNAL.Beat) or 0)
	return breath + (attr(life, L.VipDanceFlash) - breath) * inlay.flash
end

function ClubRigInlay.step(inlay: Inlay, s: State, dt: number)
	inlay.clock += dt
	local ref = inlay.ref
	local floor = if ref ~= nil then ref.Value else nil
	local life = ReplicatedStorage:FindFirstChild(ClubNames.Inst.ClubLife)
	if floor == nil or life == nil or not life:GetAttribute(L.VipDanceBase) then
		return
	end
	flashes(inlay, s, life, dt)
	local ownGlow = glowOf(inlay, s, life)
	local rampGap, dim, vipLevels = s.cfg.rampGap, s.cfg.dim, s.vipLevels
	local flashGap = if s.calm then rampGap else s.cfg.flashGap
	local gateOpen, flashed = inlay.clock - inlay.busFlash >= flashGap, false
	if vipLevels == nil and next(inlay.shown) ~= nil then
		table.clear(inlay.shown)
	end
	for _, p in floor:GetChildren() do
		if p:IsA("BasePart") and p.Name == ClubRigNames.Rig.DanceTile then
			local danceGlow = ownGlow
			local tile = if vipLevels ~= nil then tileOf(inlay, s, p) else nil
			local level = if vipLevels ~= nil and tile ~= nil then vipLevels[tile] else nil
			if tile ~= nil and level ~= nil then
				danceGlow, flashed = gate(inlay, rampGap, tile, level, ownGlow, dt, gateOpen, flashed)
			end
			p.Transparency = dim * (1 - danceGlow)
		end
	end
	if flashed then
		inlay.busFlash = inlay.clock
	end
	-- a part that left the inlay (streamed out, or the inlay itself replaced) drops its number
	for p in inlay.tiles do
		if p.Parent ~= floor then
			inlay.tiles[p] = nil
		end
	end
end

return table.freeze(ClubRigInlay)
