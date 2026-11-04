--!strict
-- ECLIPSE's light rig: the LED parts, each shown by the rig's LED rule (Transparency = Dim * (1 - glow)).
--   ClubRigLed.walls(s)   -- the LED wall and the console's LED face run their patterns in turn, LedMode seconds each
--       (level bars, a wave crossing the wall, the whole wall breathing); they sit at LedBase and rise toward LedPeak
--       only as the walls' level (s.ledLvl, the music over LedSmooth) passes LedKnee (a peak); steady at LedPeak under
--       "Hold" and "Scan", dark under "Off". The backing's light follows. The bus's led levels (RaveBus.led, by the
--       walls' model names) take a panel's place while set; a panel it leaves out keeps the wall's own pattern and lift.
--   ClubRigLed.glass(s)   -- the north glass: a wave chasing along its lines (GlassChase seconds a lap) with the glow; the
--       bus's glass levels (by line Order) take a line's place while set
--   ClubRigLed.leak(s, door)  -- the light under the flush door (the ObjectValue door names it; it streams in with HWA,
--       so it may not be here yet) pulses with the glow, its light at LeakBrightness; the bus's leak level while set
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigLed. Mirror of studio/club/client/ClubRigLed.luau in the project
-- folder.
local ClubRigFixtures = require("./ClubRigFixtures")
local ClubRigState = require("./ClubRigState")

type State = ClubRigState.State
type Wall = ClubRigFixtures.Wall

local TURN = 2 * math.pi -- a full turn, in radians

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

function ClubRigLed.walls(s: State)
	local c, t, off, steady = s.cfg, s.t, s.off, s.steady
	local pattern = PATTERNS[math.floor(t / c.ledMode) % #PATTERNS + 1]
	-- the walls sit at LedBase and rise toward LedPeak only as the level passes LedKnee (a peak)
	local ledGlow = if off then 0 elseif steady then 1 else s.ledLvl
	local lift = if steady
		then c.ledPeak
		else c.ledBase + (c.ledPeak - c.ledBase) * math.clamp((ledGlow - c.ledKnee) / (1 - c.ledKnee), 0, 1)
	local room = s.room
	local led = if room ~= nil then room.led else nil
	for _, w in s.fx.walls do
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
