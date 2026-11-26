--!strict
-- The stadium's strobes (brief 46 item 51): the SurfaceLight on each LED bar's lens, on the bus's strobe field and the
-- stadium's own flashes, for the rig session. A drop's own flash lights them with or without a room row, which differs from
-- ECLIPSE's ClubRigLook, where a room row's strobe overrides a drop's. Thin Roblox glue, with no state beyond each handle's. A bar's
-- lens is the part named BuildNames.Rig.Lens whose parent's name is in deps.bars' samples, found through the session's
-- RigWatch as bars stream in and out; its light is built off, at Kit.Light.ClubStrobe's Brightness and Color, and this
-- writes only its Enabled. The lens itself is StadiumStrips'.
--   StadiumStrobes.new(deps) -> Strobes
--     deps.venueId  the venue's id; deps.bars its lit bars (RoomBus.Bars); deps.watch the session's RigWatch; deps.warn
--     Roblox's warn. Warned once: no light bound at the first write (not streamed in, or built with none).
--     deps.emitters the venue session's flash limiter state (FlashGuard.emitters), deps.maxRate the venue's
--     Show.Flash.MaxRate and deps.flashOn the seconds an own flash holds (Kit.ClubLife.Show.Flash.OnSeconds). Each bar is its own
--     emitter (brief 55 items 6, 7 and 23): its key FlashGuard.emitterKey(the architecture family, the bar's name), made
--     once per bar; every on-edge of a bar's lights (the room's, a cue's or an own flash) goes through FlashGuard.emitter
--     at deps.maxRate on the handle's clock, and a bar refused stays off for that flash while the others light
--   StadiumStrobes.own(s, wanted, dt) -> boolean
--     this frame's own flash wish, wanted, for StadiumStrobes.lit, with dt seconds on the handle's clock. wanted: the
--     caller's, a drop's flashing under any bus strobe, or a level's beat flash where the bus's strobe is nil. An own
--     flash lights each bar its limiter accepts and holds deps.flashOn seconds from that bar's on-edge while wanted; the
--     bar asks again once off. Call it once a frame, before StadiumStrobes.write. Allocation: none
--   StadiumStrobes.lit(strobe, over, calm, own) -> boolean
--     whether the lights are wanted on this frame. strobe is the bus's field (RoomStrobe's: past the room's flash guard, and
--     nil under reduce motion, on BASELINE and with the Strobes switch off): true lights them; otherwise own (nil: false),
--     this frame's own flash wish, shows but under reduce motion or a staff cue. A staff cue with a lit (over,
--     StadiumLightsRules.Over) stands in place of both, as ECLIPSE's Strobe and Off cues do: a dark cue's false holds them
--     off, STROBE BURST's follows the cue's own flash pattern, and under reduce motion, where that lit holds steady, they
--     stay off. A cue with no lit (LASER SWEEP) leaves the bus's. Pure: no Roblox API
--   StadiumStrobes.held(strobe, over) -> boolean
--     whether this frame's lit stands as long as its source does (the bus's true, or a cue's lit), not an own flash timed
--     by deps.flashOn. Pure: no Roblox API
--   StadiumStrobes.write(s, on, held)
--     each bar's lights this frame: off where on is false; a bar lit stays lit while on (an own flash, held false, until
--     deps.flashOn after its on-edge); a dark bar lights when its limiter accepts the on-edge. A dark bar asks each frame
--     while on stands, so a flash its limiter refuses starts on the first frame its gap allows. Each light is written only on
--     its bar's change. A light binding later takes its bar's state, mid-flash too. A light that leaves is turned off first.
--     Allocation: none
--   StadiumStrobes.writeLamps(s, layer, index, calm)
--     each bar's lights this frame while the pattern slot fires the bars' strobes (layer and index from
--     CoordVenueLamps.barStrobes: the Strobes layer, else the LedBars layer, each bar's name to the layer's index), in
--     place of write: a dark bar whose fire asks to flash
--     (CoordVenueLamps.wish) lights when its limiter accepts the on-edge, the fire then recorded (CoordVenueLamps.flashed),
--     and stays lit deps.flashOn from it or for as long as the layer holds that fire lit, whichever is longer (BURST's
--     hit: its eighth note), with one limiter start per fire; a bar the layer doesn't address stays dark; under reduce
--     motion (calm) all dark.
--     Call StadiumStrobes.own first, as for write (its clock). Allocation: none
--   StadiumStrobes.rest(s): every bound light off (no music, the session's release)
--   StadiumStrobes.count(s) -> number: the lights bound
-- State: each handle's own; the module holds none. Nothing it sets replicates. ModuleScript at
-- ReplicatedStorage.DalbitClub.StadiumStrobes. Mirror of studio/club/client/StadiumStrobes.luau.
-- Tests: studio/club/tests/show/coord_lamps.luau, studio/club/tests/show/flash_cap.luau and
-- studio/club/tests/show/coord_harness_stadium_hit.luau (each header has its run command).
local ClubWarn = require("./ClubWarn")
local CoordVenueLamps = require("./CoordVenueLamps")
local FlashGuard = require("./Show/FlashGuard")
local RigWatch = require("./RigWatch")
local RoomBus = require("./RoomBus")
local RoomNames = require("./Show/RoomNames")
local BuildNames = require("../DalbitShared/BuildNames")

local MODULE = "StadiumStrobes"
local LENS = BuildNames.Rig.Lens
-- the bars' flash family: the strobes are the architecture tier's (RoomStrobe's)
local FAMILY: RoomNames.RoomFamily = RoomNames.RoomFamily.Architecture

export type Deps = {
	venueId: string,
	bars: RoomBus.Bars,
	watch: RigWatch.Watch,
	warn: (message: string) -> (),
	emitters: FlashGuard.EmitterState,
	maxRate: number,
	flashOn: number,
}
-- the field of a staff cue's record read here (StadiumLightsRules.Over)
export type Over = { lit: boolean? }
-- one bar: its limiter key, whether its lights are on, when they last turned on, and whether this frame changed it
type Bar = { key: string, on: boolean, edge: number, changed: boolean }
export type Strobes = {
	deps: Deps,
	-- each bound light's bar
	lights: { [SurfaceLight]: Bar },
	bars: { [string]: Bar },
	-- the frames' seconds
	clock: number,
	warnOnce: ClubWarn.Warner,
	written: boolean,
	-- the pattern slot's fire beat each lamp index last flashed (CoordVenueLamps.flashed)
	fired: { [number]: number },
}

local StadiumStrobes = {}

-- the bar whose lens the part is, or nil
local function barOf(s: Strobes, part: BasePart): Bar?
	local parent = part.Parent
	if part.Name ~= LENS or parent == nil then
		return nil
	end
	return s.bars[parent.Name]
end

local function bind(s: Strobes, light: SurfaceLight, bar: Bar)
	if s.lights[light] == nil then
		s.lights[light] = bar
		light.Enabled = bar.on
	end
end

-- the instance as a bar's light, or as a bar's lens with its lights
local function take(s: Strobes, inst: Instance)
	if inst:IsA("SurfaceLight") then
		local lens = inst.Parent
		local bar = if lens ~= nil and lens:IsA("BasePart") then barOf(s, lens) else nil
		if bar ~= nil then
			bind(s, inst, bar)
		end
	elseif inst:IsA("BasePart") then
		local bar = barOf(s, inst)
		if bar ~= nil then
			for _, child in inst:GetChildren() do
				if child:IsA("SurfaceLight") then
					bind(s, child, bar)
				end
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
	local bars: { [string]: Bar } = {}
	for name in deps.bars.samples do
		bars[name] = {
			key = FlashGuard.emitterKey(FAMILY, name),
			on = false,
			edge = -math.huge,
			changed = false,
		}
	end
	local s: Strobes = {
		deps = deps,
		lights = {},
		bars = bars,
		clock = 0,
		warnOnce = ClubWarn.new(MODULE, deps.warn),
		written = false,
		fired = {},
	}
	RigWatch.add(deps.watch, function(inst: Instance)
		take(s, inst)
	end, function(inst: Instance)
		drop(s, inst)
	end)
	return s
end

function StadiumStrobes.own(s: Strobes, wanted: boolean, dt: number): boolean
	s.clock += dt
	return wanted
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

function StadiumStrobes.held(strobe: boolean?, over: Over?): boolean
	local cue = if over ~= nil then over.lit else nil
	return cue ~= nil or strobe == true
end

-- the bar's state this frame for the frame's on and held (the header's write)
local function barNext(s: Strobes, bar: Bar, on: boolean, held: boolean): boolean
	if not on then
		return false
	elseif bar.on then
		return held or s.clock - bar.edge < s.deps.flashOn
	end
	local deps = s.deps
	if FlashGuard.emitter(deps.emitters, bar.key, s.clock, deps.maxRate) then
		bar.edge = s.clock
		return true
	end
	return false
end

-- the bar to on, marked changed for writeChanged
local function setBar(bar: Bar, on: boolean): boolean
	bar.changed = on ~= bar.on
	bar.on = on
	return bar.changed
end

-- each light whose bar changed this frame
local function writeChanged(s: Strobes)
	for light, bar in s.lights do
		if bar.changed then
			light.Enabled = bar.on
		end
	end
end

-- the first write's warning: no light bound yet
local function firstWrite(s: Strobes)
	if not s.written then
		s.written = true
		if next(s.lights) == nil then
			s.warnOnce("no bar's strobe light yet (not streamed in, or built with none)", s.deps.venueId)
		end
	end
end

function StadiumStrobes.write(s: Strobes, on: boolean, held: boolean)
	firstWrite(s)
	local any = false
	for _, bar in s.bars do
		any = setBar(bar, barNext(s, bar, on, held)) or any
	end
	if any then
		writeChanged(s)
	end
end

-- whether lamp n's fire is one its bar has flashed and the frame still holds lit (BURST's hit, an eighth note): one
-- limiter start per fire, so the flash cap holds
local function heldFire(s: Strobes, layer: CoordVenueLamps.LampLayer, n: number?): boolean
	local level = CoordVenueLamps.level(layer, n)
	if n == nil or level == nil or level <= 0 then
		return false
	end
	return layer.fire[n] == true and s.fired[n] == layer.fireBeat[n]
end

-- a bar's state this frame under the pattern slot (the header's writeLamps)
local function lampNext(s: Strobes, bar: Bar, layer: CoordVenueLamps.LampLayer, n: number?, calm: boolean): boolean
	if calm then
		return false
	elseif bar.on then
		return heldFire(s, layer, n) or s.clock - bar.edge < s.deps.flashOn
	elseif not CoordVenueLamps.wish(layer, n, s.fired) then
		return false
	end
	local deps = s.deps
	if FlashGuard.emitter(deps.emitters, bar.key, s.clock, deps.maxRate) then
		bar.edge = s.clock
		CoordVenueLamps.flashed(layer, n, s.fired)
		return true
	end
	return false
end

function StadiumStrobes.writeLamps(
	s: Strobes,
	layer: CoordVenueLamps.LampLayer,
	index: { [string]: number },
	calm: boolean
)
	firstWrite(s)
	local any = false
	for name, bar in s.bars do
		any = setBar(bar, lampNext(s, bar, layer, index[name], calm)) or any
	end
	if any then
		writeChanged(s)
	end
end

function StadiumStrobes.rest(s: Strobes)
	local any = false
	for _, bar in s.bars do
		any = setBar(bar, false) or any
	end
	if any then
		writeChanged(s)
	end
end

function StadiumStrobes.count(s: Strobes): number
	local n = 0
	for _ in s.lights do
		n += 1
	end
	return n
end

return table.freeze(StadiumStrobes)
