--!strict
-- What the DJ screens show (brief 46 item 55), pure: no Roblox API, every value passed in, so the offline test
-- (studio/club/tests/djscreens.luau) drives it; DjScreens.client.luau is the glue. Which screen is which, the level
-- meter and the scrolling waveform from the shared beat grid and the track's energy, and a screen's one row of bars.
--   DjScreenLevels.Names                 -- the parts' names: ECLIPSE's (Build.Club.djGear's in its DjGear chunk), the
--                                        -- stadium's (seoul_stadium_djgear.py's C_PLAYER_SCREEN, C_METER and
--                                        -- C_LAPTOP_SCREEN ComponentType values, on SeoulNames.Attr.ComponentType,
--                                        -- which a client can't require)
--   DjScreenLevels.Kind                  -- what a screen shows: Meter or Wave
--   DjScreenLevels.eclipseScreen(name, parentName) -> Screen?   -- an ECLIPSE part's screen, nil for any other part
--   DjScreenLevels.stadiumScreen(component) -> Screen?          -- a stadium part's screen by its ComponentType
--       -- Screen: kind, and under (true: the part's Bottom face shows, else its Top)
--   DjScreenLevels.pulseBeats(bpm, maxRate) -> number
--       -- beats between the meter's pulses: 1, doubled (RaveShared.capStep) until at most maxRate pulses fit a second
--   DjScreenLevels.newSignal() -> Signal -- a venue's signal, idle
--   DjScreenLevels.newPulse(sig, key, beats, pulse) -> boolean
--       -- whether beats starts a new pulse (or a new track, or the first after idle); the caller then sets sig.energy
--       -- to the track's energy now, so the energy is held through a pulse and the level can rise only as one starts
--   DjScreenLevels.step(sig, cfg, beats, pulse, calm)
--       -- the frame's litHalf and column. The level falls from its pulse's peak by e every cfg.Decay of the pulse; calm
--       -- (reduce motion) has no pulse and no scroll: a steady level from the energy and a still waveform
--   DjScreenLevels.idle(sig)             -- nothing playing: the meter dark, the waveform at its lowest
--   sig.litHalf, sig.column, sig.resting -- what to draw; sig.meterStamp and sig.waveStamp change as those do
--   DjScreenLevels.barLit(i, bars, litHalf) -> boolean   -- whether meter bar i is lit: litHalf out from the row's centre
--   DjScreenLevels.waveStep(sig, cfg, i) -> number       -- waveform bar i's height step, 1 .. cfg.WaveSteps, moving one
--                                                        -- bar along each column
--   DjScreenLevels.layout(partW, partD, bars, cfg) -> Layout?
--       -- one row of bars on a face partW by partD studs, in a canvas cfg.CanvasHeight px high: cfg.Margin then
--       -- cfg.Padding clear on every side, the bars' spare px split either end. nil when the bars can't fit
-- The flash limit: the bars keep one colour and the backing never changes, so only bar lengths move. The meter rises at
-- most maxRate times a second, then only falls, and never fills its row (cfg.Top < 1). The waveform's row spans several
-- beats, so its total lit area barely moves as it scrolls.
-- State: each Signal's own; the module holds none.
-- ModuleScript at ReplicatedStorage.DalbitClub.DjScreenLevels. Mirror of studio/club/client/DjScreenLevels.luau in the
-- project folder.
local RaveShared = require("./RaveShared")
local ShakeMath = require("./ShakeMath")

local KIND = table.freeze({ Meter = "Meter", Wave = "Wave" })

export type Screen = { kind: string, under: boolean }
-- Kit.DjScreens' values these rules read
export type Cfg = {
	MeterBars: number,
	WaveBars: number,
	WaveSteps: number,
	ColumnsPerBeat: number,
	Rest: number,
	Top: number,
	EnergyBase: number,
	Decay: number,
	Steady: number,
	WaveJitter: number,
	CanvasHeight: number,
	Margin: number,
	Padding: number,
	BarGap: number,
}
export type Signal = {
	key: string?,
	pulse: number?,
	energy: number,
	drawnEnergy: number,
	litHalf: number,
	column: number,
	resting: boolean,
	meterStamp: number,
	waveStamp: number,
}
export type Layout = {
	canvasW: number,
	canvasH: number,
	x0: number,
	y0: number,
	barW: number,
	stride: number,
	rowH: number,
}

local NAMES = table.freeze({
	Chunk = "DjGear",
	Part = table.freeze({ Screen = "Screen", LevelMeter = "LevelMeter", LaptopScreen = "LaptopScreen" }),
	ComponentType = "ComponentType",
	Component = table.freeze({
		PlayerScreen = "player_screen",
		MixerScreen = "level_meter",
		LaptopScreen = "laptop_screen",
	}),
})

local ECLIPSE: { [string]: Screen } = table.freeze({
	[NAMES.Part.Screen] = table.freeze({ kind = KIND.Wave, under = false }),
	[NAMES.Part.LevelMeter] = table.freeze({ kind = KIND.Meter, under = false }),
	-- the lid hangs its screen under itself, toward the DJ
	[NAMES.Part.LaptopScreen] = table.freeze({ kind = KIND.Meter, under = true }),
})
local STADIUM: { [string]: Screen } = table.freeze({
	[NAMES.Component.PlayerScreen] = table.freeze({ kind = KIND.Wave, under = false }),
	[NAMES.Component.MixerScreen] = table.freeze({ kind = KIND.Meter, under = false }),
	-- as ECLIPSE's: the lid hangs its screen under itself, toward the DJ
	[NAMES.Component.LaptopScreen] = table.freeze({ kind = KIND.Meter, under = true }),
})
-- a hash's range (RaveShared.hash), for a draw in 0 .. 1
local HASH_RANGE = 2 ^ 31
-- the waveform's second hash input: its one stream
local WAVE_STREAM = 0

local DjScreenLevels = {}

DjScreenLevels.Names = NAMES
DjScreenLevels.Kind = KIND

function DjScreenLevels.eclipseScreen(name: string, parentName: string): Screen?
	return if parentName == NAMES.Chunk then ECLIPSE[name] else nil
end

function DjScreenLevels.stadiumScreen(component: unknown): Screen?
	return if type(component) == "string" then STADIUM[component] else nil
end

function DjScreenLevels.pulseBeats(bpm: number, maxRate: number): number
	return RaveShared.capStep(1, 60 / bpm, 1 / maxRate)
end

function DjScreenLevels.newSignal(): Signal
	return {
		key = nil,
		pulse = nil,
		energy = 0,
		drawnEnergy = 0,
		litHalf = 0,
		column = 0,
		resting = true,
		meterStamp = 0,
		waveStamp = 0,
	}
end

function DjScreenLevels.newPulse(sig: Signal, key: string, beats: number, pulse: number): boolean
	local index = math.floor(beats / pulse)
	if sig.key == key and sig.pulse == index then
		return false
	end
	sig.key, sig.pulse = key, index
	return true
end

-- the share of the row the energy gives: EnergyBase at none, 1 at full
local function scaleOf(energy: number, cfg: Cfg): number
	return cfg.EnergyBase + (1 - cfg.EnergyBase) * math.clamp(energy, 0, 1)
end

-- the meter's level, a share of its row: within, how far through its pulse the beat is (0 .. 1)
local function levelOf(within: number, energy: number, cfg: Cfg, calm: boolean): number
	local peak = cfg.Rest + (cfg.Top - cfg.Rest) * scaleOf(energy, cfg)
	local fall = if calm then cfg.Steady else ShakeMath.gridBeat(within, cfg.Decay)
	return cfg.Rest + (peak - cfg.Rest) * fall
end

-- takes what to draw now, each stamp moving as what it draws changes
local function setDrawn(sig: Signal, litHalf: number, column: number, resting: boolean)
	if litHalf ~= sig.litHalf or resting ~= sig.resting then
		sig.meterStamp += 1
	end
	if column ~= sig.column or sig.energy ~= sig.drawnEnergy or resting ~= sig.resting then
		sig.waveStamp += 1
	end
	sig.litHalf, sig.column, sig.resting, sig.drawnEnergy = litHalf, column, resting, sig.energy
end

function DjScreenLevels.step(sig: Signal, cfg: Cfg, beats: number, pulse: number, calm: boolean)
	local level = levelOf((beats / pulse) % 1, sig.energy, cfg, calm)
	local litHalf = math.round(level * cfg.MeterBars / 2)
	local column = if calm then 0 else math.floor(beats * cfg.ColumnsPerBeat)
	setDrawn(sig, litHalf, column, false)
end

function DjScreenLevels.idle(sig: Signal)
	sig.key, sig.pulse = nil, nil
	setDrawn(sig, 0, sig.column, true)
end

function DjScreenLevels.barLit(i: number, bars: number, litHalf: number): boolean
	return math.abs(2 * i - bars - 1) / 2 < litHalf
end

function DjScreenLevels.waveStep(sig: Signal, cfg: Cfg, i: number): number
	if sig.resting then
		return 1
	end
	local column = sig.column - (i - 1)
	local envelope = ShakeMath.gridBeat((column % cfg.ColumnsPerBeat) / cfg.ColumnsPerBeat, cfg.Decay)
	local draw = RaveShared.hash(column, WAVE_STREAM) / HASH_RANGE
	local share = scaleOf(sig.energy, cfg) * (cfg.WaveJitter * draw + (1 - cfg.WaveJitter) * envelope)
	return 1 + math.round(share * (cfg.WaveSteps - 1))
end

function DjScreenLevels.layout(partW: number, partD: number, bars: number, cfg: Cfg): Layout?
	local canvasH = cfg.CanvasHeight
	local canvasW = math.round(partW / partD * canvasH)
	local inset = cfg.Margin + cfg.Padding
	local inner, gaps = canvasW - 2 * inset, (bars - 1) * cfg.BarGap
	local barW = math.floor((inner - gaps) / bars)
	local rowH = canvasH - 2 * inset
	if barW < 1 or rowH < 1 then
		return nil
	end
	return {
		canvasW = canvasW,
		canvasH = canvasH,
		x0 = inset + math.floor((inner - gaps - bars * barW) / 2),
		y0 = inset,
		barW = barW,
		stride = barW + cfg.BarGap,
		rowH = rowH,
	}
end

return table.freeze(DjScreenLevels)
