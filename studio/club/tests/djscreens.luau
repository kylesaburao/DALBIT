--!strict
-- Offline tests for the DJ screens' rules (studio/club/client/DjScreenLevels.luau, brief 46 item 55), on the real Kit and
-- the stadium's plan. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/djscreens.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau in as `...`. It checks:
--   - the names: the stadium's are SeoulNames' and its plan's, the kinds and faces each screen takes;
--   - the flash limit: at any tempo the meter rises at most FLASH_CALM_RATE times a second, only falls within a pulse,
--     never fills its row, and the waveform's total lit area barely moves as it scrolls;
--   - the level: energy lifts the peak, the meter is symmetric and lit out from its centre;
--   - the waveform: its pattern moves one bar along each column and is the same on every client;
--   - reduce motion: no pulse and no scroll; idle: dark and low, and the next pulse takes the energy again;
--   - the layout: margin and padding clear on every side, one row, on each real screen's shape.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local DjScreenLevels = require("../client/DjScreenLevels")
local SeoulNames = require("../../context/SeoulNames")
local SeoulPlanStadium = require("../../context/SeoulPlanStadium")
local StadiumRigNames = require("../client/StadiumRigNames")

local CFG: DjScreenLevels.Cfg = Kit.DjScreens
local MAX_RATE: number = Kit.Detail.FLASH_CALM_RATE
local KIND, NAMES = DjScreenLevels.Kind, DjScreenLevels.Names
local KEY = "track"
-- the tempos checked: well under, at and well over FLASH_CALM_RATE beats a second
local BPMS = { 60, 120, 151, 60 * MAX_RATE, 200, 300 }
local FRAME = 1 / 60
-- the row's total lit area may swing by at most this share of the row as it scrolls at steady energy: slow, not a flash
local WAVE_SWING = 0.2

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function holds(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function hasString(t: any, want: string): boolean
	for _, v in t do
		if v == want or (type(v) == "table" and hasString(v, want)) then
			return true
		end
	end
	return false
end

-- one frame at beats, the energy taken as a new pulse starts
local function frame(sig: DjScreenLevels.Signal, beats: number, pulse: number, energy: number, calm: boolean)
	if DjScreenLevels.newPulse(sig, KEY, beats, pulse) then
		sig.energy = energy
	end
	DjScreenLevels.step(sig, CFG, beats, pulse, calm)
end

test("the stadium's names are SeoulNames' and its plan's, the path's too", function()
	eq(NAMES.ComponentType, SeoulNames.Attr.ComponentType, "ComponentType")
	eq(Kit.Atmosphere.Client.SeoulRoot, SeoulNames.Root, "the Seoul root")
	eq(StadiumRigNames.StadiumSection, SeoulNames.Models.Stadium, "the stadium section")
	holds(hasString(SeoulPlanStadium, NAMES.Component.PlayerScreen), "no player_screen in the plan")
	holds(hasString(SeoulPlanStadium, NAMES.Component.MixerScreen), "no mixer level meter in the plan")
	holds(hasString(SeoulPlanStadium, NAMES.Component.LaptopScreen), "no laptop_screen in the plan")
	eq(Kit.DjScreens.Stadium, Kit.ShowVenues.hanmadang.Id, "the stadium's venue")
end)

test("each screen takes its kind and face; other parts take none", function()
	local P, C = NAMES.Part, NAMES.Component
	local function kindOf(s: DjScreenLevels.Screen?): string?
		return if s ~= nil then s.kind else nil
	end
	eq(kindOf(DjScreenLevels.eclipseScreen(P.Screen, NAMES.Chunk)), KIND.Wave, "ECLIPSE's player")
	eq(kindOf(DjScreenLevels.eclipseScreen(P.LevelMeter, NAMES.Chunk)), KIND.Meter, "ECLIPSE's mixer")
	local laptop = DjScreenLevels.eclipseScreen(P.LaptopScreen, NAMES.Chunk)
	eq(kindOf(laptop), KIND.Meter, "ECLIPSE's laptop")
	eq(laptop ~= nil and laptop.under, true, "the laptop's screen hangs under its lid")
	eq(DjScreenLevels.eclipseScreen(P.Screen, "Elsewhere"), nil, "a Screen outside the gear's chunk")
	eq(DjScreenLevels.eclipseScreen("Jog", NAMES.Chunk), nil, "other gear")
	eq(kindOf(DjScreenLevels.stadiumScreen(C.PlayerScreen)), KIND.Wave, "the stadium's player")
	eq(kindOf(DjScreenLevels.stadiumScreen(C.MixerScreen)), KIND.Meter, "the stadium's mixer")
	local stadiumLaptop = DjScreenLevels.stadiumScreen(C.LaptopScreen)
	eq(kindOf(stadiumLaptop), KIND.Meter, "the stadium's laptop")
	eq(stadiumLaptop ~= nil and stadiumLaptop.under, true, "the stadium laptop's screen hangs under its lid")
	eq(DjScreenLevels.stadiumScreen("hub"), nil, "other stadium gear")
	eq(DjScreenLevels.stadiumScreen(nil), nil, "a part with no ComponentType")
end)

test("the meter rises at most FLASH_CALM_RATE times a second and only falls within a pulse", function()
	for _, bpm in BPMS do
		local pulse = DjScreenLevels.pulseBeats(bpm, MAX_RATE)
		holds(60 / bpm * pulse >= 1 / MAX_RATE - 1e-9, "a pulse is shorter than a flash gap at " .. bpm)
		local sig = DjScreenLevels.newSignal()
		local seconds, rises, last, lastPulse = 0, 0, nil :: number?, nil :: number?
		local LONG = 30
		while seconds < LONG do
			local beats = seconds * bpm / 60
			frame(sig, beats, pulse, 1, false)
			local index = math.floor(beats / pulse)
			if last ~= nil and sig.litHalf > last then
				rises += 1
				holds(index ~= lastPulse, "the meter rose inside a pulse at " .. bpm)
			end
			last, lastPulse = sig.litHalf, index
			seconds += FRAME
		end
		holds(rises > 0, "the meter never rose at " .. bpm)
		holds(rises <= MAX_RATE * LONG, "the meter rose " .. rises .. " times in " .. LONG .. "s at " .. bpm)
	end
end)

test("the meter never fills its row, and falls to its rest", function()
	local half = CFG.MeterBars / 2
	local sig = DjScreenLevels.newSignal()
	local pulse = DjScreenLevels.pulseBeats(120, MAX_RATE)
	local high, low = 0, half
	for i = 0, 400 do
		frame(sig, i / 100, pulse, 1, false)
		high, low = math.max(high, sig.litHalf), math.min(low, sig.litHalf)
	end
	holds(high < half, "the meter filled its row")
	holds(low >= 1 and low <= math.ceil(CFG.Rest * half) + 1, "the meter didn't fall to rest: " .. low)
end)

test("energy lifts the meter's peak, and is held through a pulse", function()
	local function peak(energy: number): number
		local sig = DjScreenLevels.newSignal()
		frame(sig, 0, 1, energy, false)
		return sig.litHalf
	end
	holds(peak(1) > peak(0), "energy doesn't lift the peak")
	local sig = DjScreenLevels.newSignal()
	frame(sig, 0, 1, 0.2, false)
	frame(sig, 0.5, 1, 1, false)
	eq(sig.energy, 0.2, "the energy within a pulse")
	frame(sig, 1, 1, 1, false)
	eq(sig.energy, 1, "the energy at the next pulse")
end)

test("the meter is symmetric and lit out from its centre", function()
	local bars = CFG.MeterBars
	for litHalf = 0, bars // 2 do
		local count = 0
		for i = 1, bars do
			local lit = DjScreenLevels.barLit(i, bars, litHalf)
			eq(lit, DjScreenLevels.barLit(bars + 1 - i, bars, litHalf), "bar " .. i .. "'s mirror")
			count += if lit then 1 else 0
		end
		eq(count, 2 * litHalf, "the lit bars")
	end
	holds(DjScreenLevels.barLit(bars // 2, bars, 1), "the centre lights first")
	holds(not DjScreenLevels.barLit(1, bars, 1), "the end lights last")
end)

test("the waveform scrolls one bar a column, the same on every client", function()
	local a, b = DjScreenLevels.newSignal(), DjScreenLevels.newSignal()
	local column = 1 / CFG.ColumnsPerBeat
	frame(a, 16, 1, 0.6, false)
	frame(b, 16 + column, 1, 0.6, false)
	for i = 1, CFG.WaveBars - 1 do
		eq(DjScreenLevels.waveStep(b, CFG, i + 1), DjScreenLevels.waveStep(a, CFG, i), "bar " .. i)
	end
	local again = DjScreenLevels.newSignal()
	frame(again, 16, 1, 0.6, false)
	for i = 1, CFG.WaveBars do
		local step = DjScreenLevels.waveStep(a, CFG, i)
		eq(DjScreenLevels.waveStep(again, CFG, i), step, "the same bar on a second client")
		holds(step >= 1 and step <= CFG.WaveSteps, "bar height out of range: " .. step)
	end
end)

test("the waveform's total lit area barely moves as it scrolls", function()
	local sig = DjScreenLevels.newSignal()
	local low, high = math.huge, 0
	for c = 0, 64 * CFG.ColumnsPerBeat do
		frame(sig, c / CFG.ColumnsPerBeat, 1, 1, false)
		local area = 0
		for i = 1, CFG.WaveBars do
			area += DjScreenLevels.waveStep(sig, CFG, i)
		end
		low, high = math.min(low, area), math.max(high, area)
	end
	local row = CFG.WaveBars * CFG.WaveSteps
	holds((high - low) / row <= WAVE_SWING, "the area swings by " .. (high - low) / row .. " of the row")
end)

test("reduce motion has no pulse and no scroll", function()
	local sig = DjScreenLevels.newSignal()
	frame(sig, 0, 1, 0.8, true)
	local lit, stampM, stampW = sig.litHalf, sig.meterStamp, sig.waveStamp
	holds(lit > 0, "the steady meter is dark")
	for i = 1, 400 do
		frame(sig, i / 100, 1, 0.8, true)
		eq(sig.litHalf, lit, "the steady level")
		eq(sig.column, 0, "the still waveform")
	end
	eq(sig.meterStamp, stampM, "nothing redraws the meter")
	eq(sig.waveStamp, stampW, "nothing redraws the waveform")
end)

test("idle is dark and low, and the next pulse takes the energy again", function()
	local sig = DjScreenLevels.newSignal()
	frame(sig, 0.1, 1, 0.8, false)
	local stamp = sig.meterStamp
	DjScreenLevels.idle(sig)
	eq(sig.litHalf, 0, "the meter")
	holds(sig.meterStamp ~= stamp, "idle redraws the meter")
	for i = 1, CFG.WaveBars do
		eq(DjScreenLevels.waveStep(sig, CFG, i), 1, "waveform bar " .. i)
	end
	holds(DjScreenLevels.newPulse(sig, KEY, 0.1, 1), "the same pulse after idle takes the energy")
end)

test("the row stands inside margin and padding on every real screen's shape", function()
	local D = Kit.Detail
	-- Kit.Detail's player, mixer meter and laptop screens, which ECLIPSE's gear and the stadium's
	-- (seoul_stadium_djgear.py's _player, _mixer and _laptop) share, then two narrower shapes (only the shape matters)
	local shapes = {
		{ D.CDJ_SCREEN_W, D.CDJ_SCREEN_D, CFG.WaveBars },
		{ D.MIXER_W - 2 * D.EQUIP_INSET, D.CLUB_LINE, CFG.MeterBars },
		{ D.LAPTOP_W - 2 * D.SEAM_W, D.LAPTOP_D - 2 * D.SEAM_W, CFG.MeterBars },
		{ 0.3, 0.1, CFG.WaveBars },
		{ 0.3, 0.06, CFG.MeterBars },
	}
	local inset = CFG.Margin + CFG.Padding
	for _, s in shapes do
		local bars = s[3]
		local layout = DjScreenLevels.layout(s[1], s[2], bars, CFG)
		if layout == nil then
			error("no row on " .. s[1] .. " by " .. s[2])
		end
		eq(layout.canvasH, CFG.CanvasHeight, "the canvas's height")
		holds(layout.x0 >= inset, "the row touches the left")
		holds(
			layout.x0 + (bars - 1) * layout.stride + layout.barW <= layout.canvasW - inset,
			"the row touches the right"
		)
		eq(layout.y0, inset, "the row's top")
		eq(layout.y0 + layout.rowH, layout.canvasH - inset, "the row's foot")
		holds(layout.barW >= 1, "a bar has no width")
	end
	eq(DjScreenLevels.layout(1, 1, 1000, CFG), nil, "too many bars for the row")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("djscreens: " .. table.concat(failed, ", "))
end
