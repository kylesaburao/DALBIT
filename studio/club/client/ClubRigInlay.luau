--!strict
-- ECLIPSE's light rig: the VIP dance inlay, on its own frame handler after ClubRig's.
--   ClubRigInlay.new(ref) -> Inlay  -- the inlay's state for the ObjectValue ref (the script's VipDance), each field
--       written by step only: the off-grid tiles' own flash (0..1), its clock, the Drop count and Burst it last saw,
--       when a burst's start is due to flash (nil for none), the bus's tile levels as last shown, each numbered tile's
--       own flash (0..1) and limiter key, and each tile part's number (InlayTiles.index), kept while the part is in
--       the inlay
--   ClubRigInlay.step(inlay, s, dt)  -- one frame of the inlay
-- The inlay's tiles (the DanceTile parts of the model ref names; they stream in with the lower floor, so they may not be
-- here yet) pulse on the club signal ClubRig sets on the rig: each drop's start (Drop counting up) flashes them to
-- VipDanceFlash at once, and each burst's start (Burst turning on) CueLead seconds later, so a burst cue's flash lands
-- on its time and a mapped drop's early rise (its burst starts CueLead ahead) gives way to the drop's own flash on its
-- time; each falling away over VipDanceDecay seconds (exponentially); between flashes they breathe at VipDanceBase,
-- lifted by VipDanceSwell of the swell (Swell) and VipDanceBeat of the bass beat (Beat). The track's cue map and the
-- loudness detector both act through that signal, so on a track with no map the detector's drops and peaks flash them.
-- Under the cue "Off" they are dark, under "Hold" steady at the top of their breath. While the local player has reduce
-- motion on (the player attribute ClubLife's ReduceMotion names) they glow steady at VipDanceStill instead of pulsing.
-- A glow g shows as Transparency Dim * (1 - g), as the rig's other LED parts. The values come from
-- ReplicatedStorage.ClubLife (Kit.ClubLife.Client); until they are here the tiles stay as built. The bus's tile levels
-- (RaveBus.vip, ClubRigHook's s.vipLevels, by the Build's tile number: InlayTiles.index on the part's position, taken
-- into the plate through the building frame (BuildingFrame.toPlate with Kit.Building), over Plan.CLUB_VIP_DANCE's grid,
-- worked out once per part, so the parts' child order and the tiles not streamed in don't matter) take a tile's place:
-- a rise steeper than a cfg.rampGap's ramp (the floor, whatever the cap) is a flash; a rise the tile's limit holds back
-- ramps over a rampGap instead. A tile the bus drives asks for no own flash. A tile
-- whose position is off the grid takes no bus level (it keeps the inlay's own glow), warned once.
-- Each tile is one lamp with its own flash limit (brief 55 items 6, 7 and 23): FlashGuard.emitter on ClubRig's
-- s.emitters under the tile's key (RoomFamily.Architecture, Rig.DanceTile and its number; the off-grid tiles share
-- one key) at cfg.flashRate, or cfg.calmRate with reduce motion on, a strict gap from the tile's last accepted flash;
-- its own flashes and its bus flashes share it, and no tile's flash takes another's turn.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigInlay. Mirror of studio/club/client/ClubRigInlay.luau in the
-- project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubNames = require("./ClubNames")
local ClubRigHook = require("./ClubRigHook")
local ClubRigNames = require("./ClubRigNames")
local ClubRigState = require("./ClubRigState")
local InlayTiles = require("./InlayTiles")
local FlashGuard = require("./Show/FlashGuard")
local RoomNames = require("./Show/RoomNames")
local BuildNames = require("../DalbitShared/BuildNames")
local BuildingFrame = require("../DalbitShared/BuildingFrame")
local Kit = require("../DalbitShared/Kit")
local Plan = require("../DalbitShared/Plan")

type State = ClubRigState.State

local L = ClubRigNames.Life
local SIGNAL = ClubNames.Signal

export type Inlay = {
	ref: ObjectValue?,
	flash: number,
	clock: number,
	drops: number?,
	burst: boolean?,
	pending: number?,
	shown: { [number]: number },
	tileFlash: { [number]: number },
	keys: { [number]: string },
	tiles: { [BasePart]: number | false },
}

-- the off-grid tiles' one limiter key, as they have no number of their own
local OFF_GRID_KEY = FlashGuard.emitterKey(RoomNames.RoomFamily.Architecture, ClubRigNames.Rig.DanceTile)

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
		drops = nil,
		burst = nil,
		pending = nil,
		shown = {},
		tileFlash = {},
		keys = {},
		tiles = {},
	}
end

-- tile's limiter key (nil: off the grid, the off-grid tiles' one key), built once per tile number
local function keyOf(inlay: Inlay, tile: number?): string
	if tile == nil then
		return OFF_GRID_KEY
	end
	local key = inlay.keys[tile]
	if key == nil then
		key = FlashGuard.emitterKey(RoomNames.RoomFamily.Architecture, ClubRigNames.Rig.DanceTile .. tile)
		inlay.keys[tile] = key
	end
	return key
end

-- whether the tile's limiter lets a flash start now (recorded if so): at the cap, or the floor's rate with reduce
-- motion on
local function tileFlashes(inlay: Inlay, s: State, key: string): boolean
	local rate = if s.calm then s.cfg.calmRate else s.cfg.flashRate
	return FlashGuard.emitter(s.emitters, key, inlay.clock, rate)
end

-- a bus tile level through the tile's limiter: a rise steeper than a rampGap's ramp is a flash when the limiter lets
-- it start, else it ramps
local function gate(inlay: Inlay, s: State, tile: number, level: number, ownGlow: number, dt: number): number
	local was = inlay.shown[tile] or ownGlow
	local ramp = dt / s.cfg.rampGap
	local shown = level
	if level - was > ramp and not tileFlashes(inlay, s, keyOf(inlay, tile)) then
		shown = was + ramp
	end
	inlay.shown[tile] = shown
	return shown
end

-- a tile part's Build number (nil: off the grid, warned once), worked out on its first frame in the inlay
local function tileOf(inlay: Inlay, s: State, p: BasePart): number?
	local known = inlay.tiles[p]
	if type(known) == "number" then
		return known
	elseif known == false then
		return nil
	end
	local x, y = BuildingFrame.toPlate(Kit.Building, p.Position)
	local tile = InlayTiles.index(Plan, x, y)
	if tile ~= nil then
		inlay.tiles[p] = tile
	else
		inlay.tiles[p] = false
		ClubRigHook.warnOnce(s, "a VIP DanceTile off Plan.CLUB_VIP_DANCE's grid takes no bus level, its own glow")
	end
	return tile
end

-- whether the inlay's own flash starts this frame, from the club signal's drops and bursts
local function flashStarts(inlay: Inlay, s: State, life: Instance): boolean
	local rig = s.rig
	local dropCount, bursting = attr(rig, SIGNAL.Drop) or 0, rig:GetAttribute(SIGNAL.Burst) == true
	local drops = inlay.drops
	local dropStarts = drops ~= nil and dropCount > drops
	if inlay.burst == false and bursting and not dropStarts then
		inlay.pending = inlay.clock + (attr(life, ClubNames.Config.CueLead) or 0)
	end
	local pending = inlay.pending
	local starts = dropStarts or (pending ~= nil and inlay.clock >= pending)
	if starts then
		inlay.pending = nil
	end
	inlay.drops, inlay.burst = dropCount, bursting
	return starts
end

-- the tile's own flash this frame (0..1): 1 on a start its limiter lets through, falling by fall each frame
local function ownFlash(inlay: Inlay, s: State, tile: number?, starts: boolean, fall: number): number
	local was = if tile ~= nil then inlay.tileFlash[tile] or 0 else inlay.flash
	local flash = was
	if starts and tileFlashes(inlay, s, keyOf(inlay, tile)) then
		flash = 1
	end
	flash *= fall
	if tile ~= nil then
		inlay.tileFlash[tile] = flash
	else
		inlay.flash = flash
	end
	return flash
end

-- the inlay's own glow this frame without its flash, the glow at a full flash, and whether it pulses
local function glowOf(s: State, life: Instance): (number, number, boolean)
	local rig = s.rig
	local cue = rig:GetAttribute(BuildNames.Rig.Cue) or BuildNames.Rig.CueDefault
	local calmName = life:GetAttribute(ClubNames.Config.ReduceMotion)
	local still = type(calmName) == "string" and Players.LocalPlayer:GetAttribute(calmName) == true
	local base, swellShare, beatShare =
		attr(life, L.VipDanceBase), attr(life, L.VipDanceSwell), attr(life, L.VipDanceBeat)
	if cue == ClubNames.Cue.Off then
		return 0, 0, false
	elseif still then
		local stillGlow = attr(life, L.VipDanceStill)
		return stillGlow, stillGlow, false
	elseif cue == ClubNames.Cue.Hold then
		local top = base + swellShare + beatShare
		return top, top, false
	end
	local breath = base + swellShare * (attr(rig, SIGNAL.Swell) or 0) + beatShare * (attr(rig, SIGNAL.Beat) or 0)
	return breath, attr(life, L.VipDanceFlash), true
end

-- a part that left the inlay (streamed out, or the inlay itself replaced) drops its number and its own flash
local function dropLeft(inlay: Inlay, floor: Instance)
	for p, tile in inlay.tiles do
		if p.Parent ~= floor then
			inlay.tiles[p] = nil
			if type(tile) == "number" then
				inlay.tileFlash[tile] = nil
			end
		end
	end
end

function ClubRigInlay.step(inlay: Inlay, s: State, dt: number)
	inlay.clock += dt
	local ref = inlay.ref
	local floor = if ref ~= nil then ref.Value else nil
	local life = ReplicatedStorage:FindFirstChild(ClubNames.Inst.ClubLife)
	if floor == nil or life == nil or not life:GetAttribute(L.VipDanceBase) then
		return
	end
	local starts = flashStarts(inlay, s, life)
	local fall = math.exp(-dt / attr(life, L.VipDanceDecay))
	local breath, top, pulses = glowOf(s, life)
	local dim, vipLevels = s.cfg.dim, s.vipLevels
	if vipLevels == nil and next(inlay.shown) ~= nil then
		table.clear(inlay.shown)
	end
	-- the off-grid tiles' one own flash, moved on once a frame
	local offGrid = ownFlash(inlay, s, nil, starts, fall)
	for _, p in floor:GetChildren() do
		if p:IsA("BasePart") and p.Name == ClubRigNames.Rig.DanceTile then
			local tile = tileOf(inlay, s, p)
			local level = if vipLevels ~= nil and tile ~= nil then vipLevels[tile] else nil
			-- a tile the bus drives asks for no own flash, which it would not show
			local flash = if tile ~= nil then ownFlash(inlay, s, tile, starts and level == nil, fall) else offGrid
			local danceGlow = if pulses then breath + (top - breath) * flash else breath
			if tile ~= nil and level ~= nil then
				danceGlow = gate(inlay, s, tile, level, danceGlow, dt)
			end
			p.Transparency = dim * (1 - danceGlow)
		end
	end
	dropLeft(inlay, floor)
end

return table.freeze(ClubRigInlay)
