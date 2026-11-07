--!strict
-- The stadium's strobes (brief 46 item 51): the SurfaceLight on each LED bar's lens, on the bus's strobe field and, where
-- that is nil, ECLIPSE's own flashes, for the rig session. Thin Roblox glue, with no state beyond each handle's. A bar's
-- lens is the part named BuildNames.Rig.Lens whose parent's name is in deps.bars' samples, found through the session's
-- RigWatch as bars stream in and out; its light is built off, at Kit.Light.ClubStrobe's Brightness and Color, and this
-- writes only its Enabled. The lens itself is StadiumStrips'.
--   StadiumStrobes.new(deps) -> Strobes
--     deps.venueId  the venue's id; deps.bars its lit bars (RoomBus.Bars); deps.watch the session's RigWatch; deps.warn
--     Roblox's warn. Warned once: no light bound at the first write (not streamed in, or built with none)
--   StadiumStrobes.own(s, wanted, gap, flashOn, dt) -> boolean
--     whether ECLIPSE's own flash shows this frame (ClubRigLook.flashes' strobes), with dt seconds on the handle's clock.
--     wanted: a drop's flashing or a level's beat flash stands now. A flash starts when the last one to light the lights
--     (the room's and a cue's count: one gate, as ECLIPSE's s.lastFlash) is gap seconds back, and holds flashOn seconds while
--     wanted, so one the gap holds back is left out. Call it once a frame. Allocation: none
--   StadiumStrobes.lit(strobe, over, calm, own) -> boolean
--     whether the lights are on this frame. strobe is the bus's field (RoomStrobe's: past the room's flash guard, and nil
--     under reduce motion, on BASELINE and with the Strobes switch off): true or false decides, as ECLIPSE's room.strobe
--     does; nil leaves own (nil: false), this frame's StadiumStrobes.own, but under reduce motion or a staff cue. A staff cue
--     with a lit (over, StadiumLightsRules.Over) stands in place of both, as ECLIPSE's Strobe and Off cues do: a dark cue's
--     false holds them off, STROBE BURST's follows the cue's own flash gate, and under reduce motion, where that lit holds
--     steady, they stay off. A cue with no lit (LASER SWEEP) leaves the bus's. Pure: no Roblox API
--   StadiumStrobes.write(s, on): every bound light to on, written only on a change. A light binding later takes the
--     current state, mid-flash too. A light that leaves is turned off first. Allocation: none
--   StadiumStrobes.rest(s): every bound light off (no music, the session's release)
--   StadiumStrobes.count(s) -> number: the lights bound
-- State: each handle's own; the module holds none. Nothing it sets replicates. ModuleScript at
-- ReplicatedStorage.DalbitClub.StadiumStrobes. Mirror of studio/club/client/StadiumStrobes.luau.
-- Test: python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_fixtures.luau (its header has the sources).
local ClubWarn = require("./ClubWarn")
local RigWatch = require("./RigWatch")
local RoomBus = require("./RoomBus")
local BuildNames = require("../DalbitShared/BuildNames")

local MODULE = "StadiumStrobes"
local LENS = BuildNames.Rig.Lens

export type Deps = {
	venueId: string,
	bars: RoomBus.Bars,
	watch: RigWatch.Watch,
	warn: (message: string) -> (),
}
-- the field of a staff cue's record read here (StadiumLightsRules.Over)
export type Over = { lit: boolean? }
export type Strobes = {
	deps: Deps,
	lights: { [SurfaceLight]: boolean },
	on: boolean,
	-- the frames' seconds, and when on last turned true on them
	clock: number,
	lastFlash: number,
	warnOnce: ClubWarn.Warner,
	written: boolean,
}

local StadiumStrobes = {}

-- whether the part is a bar's lens
local function isLens(s: Strobes, part: BasePart): boolean
	local parent = part.Parent
	return part.Name == LENS and parent ~= nil and s.deps.bars.samples[parent.Name] ~= nil
end

local function bind(s: Strobes, light: SurfaceLight)
	if s.lights[light] == nil then
		s.lights[light] = true
		light.Enabled = s.on
	end
end

-- the instance as a bar's light, or as a bar's lens with its lights
local function take(s: Strobes, inst: Instance)
	if inst:IsA("SurfaceLight") then
		local lens = inst.Parent
		if lens ~= nil and lens:IsA("BasePart") and isLens(s, lens) then
			bind(s, inst)
		end
	elseif inst:IsA("BasePart") and isLens(s, inst) then
		for _, child in inst:GetChildren() do
			if child:IsA("SurfaceLight") then
				bind(s, child)
			end
		end
	end
end

local function unbind(s: Strobes, light: SurfaceLight)
	s.lights[light] = nil
	light.Enabled = false
end

-- the instance leaving: a bound light, or a lens or a bar with its lights
local function drop(s: Strobes, inst: Instance)
	if inst:IsA("SurfaceLight") then
		if s.lights[inst] ~= nil then
			unbind(s, inst)
		end
	elseif inst.Name == LENS or s.deps.bars.samples[inst.Name] ~= nil then
		for light in s.lights do
			if light:IsDescendantOf(inst) then
				unbind(s, light)
			end
		end
	end
end

function StadiumStrobes.new(deps: Deps): Strobes
	local s: Strobes = {
		deps = deps,
		lights = {},
		on = false,
		clock = 0,
		lastFlash = -math.huge,
		warnOnce = ClubWarn.new(MODULE, deps.warn),
		written = false,
	}
	RigWatch.add(deps.watch, function(inst: Instance)
		take(s, inst)
	end, function(inst: Instance)
		drop(s, inst)
	end)
	return s
end

function StadiumStrobes.own(s: Strobes, wanted: boolean, gap: number, flashOn: number, dt: number): boolean
	s.clock += dt
	local since = s.clock - s.lastFlash
	return wanted and (if s.on then since < flashOn else since >= gap)
end

function StadiumStrobes.lit(strobe: boolean?, over: Over?, calm: boolean, own: boolean?): boolean
	local cue = if over ~= nil then over.lit else nil
	if cue ~= nil then
		return cue and not calm
	end
	if strobe == true then
		return true
	end
	return own == true and over == nil and not calm
end

local function set(s: Strobes, on: boolean)
	if on == s.on then
		return
	end
	s.on = on
	if on then
		s.lastFlash = s.clock
	end
	for light in s.lights do
		light.Enabled = on
	end
end

function StadiumStrobes.write(s: Strobes, on: boolean)
	if not s.written then
		s.written = true
		if next(s.lights) == nil then
			s.warnOnce("no bar's strobe light yet (not streamed in, or built with none)", s.deps.venueId)
		end
	end
	set(s, on)
end

function StadiumStrobes.rest(s: Strobes)
	set(s, false)
end

function StadiumStrobes.count(s: Strobes): number
	local n = 0
	for _ in s.lights do
		n += 1
	end
	return n
end

return table.freeze(StadiumStrobes)
