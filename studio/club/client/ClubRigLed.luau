--!strict
-- ECLIPSE's light rig: the LED parts, each shown by the rig's LED rule (Transparency = Dim * (1 - glow)).
--   ClubRigLed.walls(s)   -- the LED wall and the console's LED face: ClubRigLed.show over the rig's walls, config, time,
--       level (s.ledLvl, the music over LedSmooth), "Off" and steady ("Hold" and "Scan") and the bus's led levels
--       (RaveBus.led, by the walls' model names); while the pattern slot's Led layer plays (s.lamps, CoordVenueLamps), the
--       LED wall (the bus's LED.Wall) shows its Wall element's level on every panel (s.lampLed: the bus's levels with
--       the wall's) in the element's role's colour (the lasers', s.lampAccents and s.lampWhite: each panel's Color,
--       written on a change and back to its built colour when the pattern lets go, s.lampWallColour and s.lampWallBuilt)
--   ClubRigLed.show(walls, look, t, off, steady, level, led)  -- every venue's walls (StadiumStrips' too), with no rig
--       state: they run their patterns in turn, look.ledMode seconds each (level bars, a wave crossing the wall, the whole
--       wall breathing); they sit at look.ledBase and rise toward look.ledPeak only as level passes look.ledKnee (a peak);
--       the lift holds at ledPeak and the glow at full under steady, dark under off. A wall's light follows. led's levels (by
--       wall key; nil: none) take a panel's place while set; a panel it leaves out keeps the wall's own pattern and lift.
--   ClubRigLed.glass(s)   -- the north glass: a wave chasing along its lines (GlassChase seconds a lap) with the glow; the
--       bus's glass levels (by line Order) take a line's place while set
--   ClubRigLed.leak(s, door)  -- the light under the flush door (the ObjectValue door names it; it streams in with HWA,
--       so it may not be here yet) pulses with the glow, its light at LeakBrightness; the bus's leak level while set
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigLed. Mirror of studio/club/client/ClubRigLed.luau in the project
-- folder.
local ClubRigFixtures = require("./ClubRigFixtures")
local ClubRigState = require("./ClubRigState")
local CoordNames = require("./Show/Coord/CoordNames")
local CoordSites = require("./Show/Coord/CoordSites")
local CoordVenueLamps = require("./CoordVenueLamps")

type State = ClubRigState.State
export type Wall = ClubRigFixtures.Wall
-- the values ClubRigLed.show reads (ClubRigConfig.Config's, for ECLIPSE)
export type Look = {
	dim: number,
	ledMode: number,
	ledWave: number,
	ledBright: number,
	ledBase: number,
	ledPeak: number,
	ledKnee: number,
}

local TURN = 2 * math.pi -- a full turn, in radians
local LED = CoordNames.Layer.Led
-- the LED wall's element in ECLIPSE's Led layer
local WALL_LAMP = CoordVenueLamps.EclipseLed[CoordSites.LedId.Wall]

local ClubRigLed = {}

-- an LED wall pattern: how on (0..1) the panel at column col, row row of wall w is at time t
type Pattern = (wave: number, t: number, col: number, row: number, w: Wall, glow: number) -> number

local PATTERNS: { Pattern } = {
	function(wave, t, col, row, w, glow) -- level bars, each column rising and falling in its own phase
		return if (row - 1) / w.rows < glow * (1 + math.sin(TURN * t / wave + col)) / 2 then 1 else 0
	end,
	function(wave, t, col, _, w, glow) -- a wave crossing the wall
		return glow * (1 + math.cos(TURN * (t / wave - col / w.cols))) / 2
	end,
	function(_, _, _, _, _, glow) -- the whole wall breathing with the music
		return glow
	end,
}
table.freeze(PATTERNS)

function ClubRigLed.show(
	walls: { Wall },
	c: Look,
	t: number,
	off: boolean,
	steady: boolean,
	level: number,
	led: { [string]: { number } }?
)
	local pattern = PATTERNS[math.floor(t / c.ledMode) % #PATTERNS + 1]
	-- the walls sit at LedBase and rise toward LedPeak only as the level passes LedKnee (a peak)
	local ledGlow = if off then 0 elseif steady then 1 else level
	local lift = if steady
		then c.ledPeak
		else c.ledBase + (c.ledPeak - c.ledBase) * math.clamp((ledGlow - c.ledKnee) / (1 - c.ledKnee), 0, 1)
	for _, w in walls do
		local levels = if led ~= nil then led[w.key] else nil
		for _, q in w.panels do
			-- the bus's level for the panel, else the wall's own pattern and lift
			local bus = if levels ~= nil then levels[(q.row - 1) * w.cols + q.col] else nil
			local on = if bus ~= nil then bus else pattern(c.ledWave, t, q.col, q.row, w, ledGlow) * lift
			q.part.Transparency = c.dim * (1 - on)
		end
		local light = w.light
		if light ~= nil then
			light.Brightness = c.ledBright * ledGlow * lift
		end
	end
end

-- the walls' levels: the bus's, with the pattern slot's Wall element on the LED wall while its Led layer plays
local function wallLevels(s: State): { [string]: { number } }?
	local room = s.room
	local led = if room ~= nil then room.led else nil
	local layer = CoordVenueLamps.layerOf(s.lamps, LED)
	local level = if layer ~= nil then CoordVenueLamps.level(layer, WALL_LAMP) else nil
	if level == nil then
		return led
	end
	local key, out = s.bus.LED.Wall, s.lampLed
	for k in out do
		if k ~= key then
			out[k] = nil
		end
	end
	if led ~= nil then
		for k, list in led do
			if k ~= key then
				out[k] = list
			end
		end
	end
	local list = out[key]
	if list == nil then
		list = {}
		out[key] = list
	end
	for _, w in s.fx.walls do
		if w.key == key then
			for i = 1, w.cols * w.rows do
				list[i] = level
			end
		end
	end
	return out
end

-- the LED wall's panels in colour (nil: their built colours), written only on a change
local function wallColours(s: State, colour: Color3?)
	if rawequal(colour, s.lampWallColour) then
		return
	end
	s.lampWallColour = colour
	local key, built = s.bus.LED.Wall, s.lampWallBuilt
	for _, w in s.fx.walls do
		if w.key == key then
			for _, q in w.panels do
				local kept: Color3? = built[q.part]
				local own = if kept ~= nil then kept else q.part.Color
				built[q.part] = own
				q.part.Color = if colour ~= nil then colour else own
			end
		end
	end
end

-- the Wall element's colour while the pattern slot's Led layer addresses it, else nil
local function wallColour(s: State): Color3?
	local lamps = s.lamps
	local layer = CoordVenueLamps.layerOf(lamps, LED)
	if lamps == nil or layer == nil or CoordVenueLamps.level(layer, WALL_LAMP) == nil then
		return nil
	end
	return CoordVenueLamps.colourOf(lamps, layer.colour[WALL_LAMP], s.lampAccents, s.lampWhite)
end

function ClubRigLed.walls(s: State)
	ClubRigLed.show(s.fx.walls, s.cfg, s.t, s.off, s.steady, s.ledLvl, wallLevels(s))
	wallColours(s, wallColour(s))
end

function ClubRigLed.glass(s: State)
	local c, t, glow, fx = s.cfg, s.t, s.glow, s.fx
	local room = s.room
	local led = if room ~= nil then room.led else nil
	local glassLevels = if led ~= nil then led[s.bus.LED.Glass] else nil
	for _, q in fx.lines do
		local on = glow * (1 + math.cos(TURN * (t / c.glassChase - q.order / fx.lineCount))) / 2
		if glassLevels ~= nil and glassLevels[q.order] ~= nil then
			on = glassLevels[q.order]
		end
		q.part.Transparency = c.dim * (1 - on)
	end
end

function ClubRigLed.leak(s: State, door: ObjectValue?)
	local c, glow = s.cfg, s.glow
	local room = s.room
	local led = if room ~= nil then room.led else nil
	local leakLevels = if led ~= nil then led[s.bus.LED.Leak] else nil
	if leakLevels ~= nil and leakLevels[1] ~= nil then
		glow = leakLevels[1]
	end
	local leak = if door ~= nil then door.Value else nil
	if leak ~= nil and leak:IsA("BasePart") then
		leak.Transparency = c.dim * (1 - glow)
		local light = leak:FindFirstChildWhichIsA("Light")
		if light ~= nil then
			light.Brightness = c.leakBright * glow
		end
	end
end

return table.freeze(ClubRigLed)
