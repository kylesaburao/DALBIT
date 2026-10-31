-- Offline tests for the player settings (phase 5q: the pure modules studio/player/client/SettingsRules.luau and
-- studio/player/client/MixerGraph.luau). Run from the repo root:
--     luau studio/player/tests/settings.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The settings'
-- values below are the tests' own (Kit.Settings.Client's shape, not its numbers), except the HUD geometry, which takes
-- the dance HUD's and the topbar's sizes as published, so the clearance checks follow Kit.
local SettingsRules = require("../client/SettingsRules")
local MixerGraph = require("../client/MixerGraph")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local CLIENT = {
	Sliders = "Music,Ambience,Effects",
	Toggles = "ReduceMotion",
	Default_Music = 1,
	Default_Ambience = 1,
	Default_Effects = 1,
	Default_ReduceMotion = false,
	Min = 0,
	Max = 1,
	Step = 0.05,
}
local R = SettingsRules.fromConfig(function(name)
	return CLIENT[name]
end)
local VERSION = 1

-- ---------------------------------------------------------------- the rules
test("rules: the names, kinds and order from the config", function()
	truthy(R.kinds.Music == "number" and R.kinds.Effects == "number", "sliders are numbers")
	truthy(R.kinds.ReduceMotion == "boolean", "toggles are booleans")
	truthy(table.concat(R.order, ",") == "Music,Ambience,Effects,ReduceMotion", "sliders then toggles")
	truthy(R.defaults.Music == 1 and R.defaults.ReduceMotion == false, "defaults")
end)

test("check: whitelist and types", function()
	truthy(not SettingsRules.check(R, "Volume", 0.5), "an unknown name")
	truthy(not SettingsRules.check(R, nil, 0.5), "no name")
	truthy(not SettingsRules.check(R, 5, 0.5), "a number for a name")
	truthy(not SettingsRules.check(R, "Music", "0.5"), "a string for a volume")
	truthy(not SettingsRules.check(R, "Music", true), "a boolean for a volume")
	truthy(not SettingsRules.check(R, "ReduceMotion", 1), "a number for a toggle")
	truthy(not SettingsRules.check(R, "Music", 0 / 0), "NaN")
	truthy(not SettingsRules.check(R, "Music", math.huge), "infinity")
	truthy(not SettingsRules.check(R, "Music", {}), "a table")
	local ok, v = SettingsRules.check(R, "ReduceMotion", true)
	truthy(ok and v == true, "a toggle passes as it is")
end)

test("check: clamps and rounds to the step", function()
	local function value(x)
		local ok, v = SettingsRules.check(R, "Ambience", x)
		truthy(ok, "passes")
		return v
	end
	near(value(-3), 0, "below the range")
	near(value(7), 1, "above the range")
	near(value(0.52), 0.5, "down to a step")
	near(value(0.53), 0.55, "up to a step")
	near(value(1), 1, "the top")
	for i = 0, 20 do
		local v = value(i * 0.05 + 0.01)
		near(SettingsRules.snap(R, v), v, "a snapped value is stable")
	end
end)

test("store: encode, decode and their guards", function()
	local values = { Music = 0.25, Ambience = 0.5, Effects = 0, ReduceMotion = true }
	local stored = SettingsRules.encode(R, values, VERSION)
	truthy(stored.v == VERSION and stored.music == 0.25 and stored.reduceMotion == true, "the stored keys")
	local back = SettingsRules.decode(R, stored, VERSION)
	for name, v in values do
		truthy(back[name] == v, "round trip " .. name)
	end
	local fresh = SettingsRules.decode(R, nil, VERSION)
	truthy(fresh.Music == 1 and fresh.ReduceMotion == false, "nothing stored: the defaults")
	local other = SettingsRules.decode(R, { v = VERSION + 1, music = 0 }, VERSION)
	truthy(other.Music == 1, "another format: the defaults")
	local bad = SettingsRules.decode(R, { v = VERSION, music = "loud", effects = 9, reduceMotion = 1 }, VERSION)
	truthy(bad.Music == 1 and bad.Effects == 1 and bad.ReduceMotion == false, "bad entries: defaults or clamped")
	truthy(SettingsRules.decode(R, "junk", VERSION).Ambience == 1, "not a table")
	truthy(fresh ~= R.defaults, "decode never hands out the defaults table itself")
end)

test("labels", function()
	truthy(SettingsRules.label("Music") == "MUSIC", "one word")
	truthy(SettingsRules.label("ReduceMotion") == "REDUCE MOTION", "two words")
	truthy(SettingsRules.storeKey("ReduceMotion") == "reduceMotion", "the store key")
end)

-- ---------------------------------------------------------------- the slider
test("slider: pointer to value and back", function()
	near(SettingsRules.fromPointer(R, 100, 100, 200), 0, "at the rail's left end")
	near(SettingsRules.fromPointer(R, 300, 100, 200), 1, "at its right end")
	near(SettingsRules.fromPointer(R, 50, 100, 200), 0, "left of the rail")
	near(SettingsRules.fromPointer(R, 999, 100, 200), 1, "right of the rail")
	near(SettingsRules.fromPointer(R, 200, 100, 200), 0.5, "the middle")
	near(SettingsRules.fromPointer(R, 204, 100, 200), 0.5, "snaps to the nearest step")
	near(SettingsRules.fromPointer(R, 150, 100, 0), 1, "a rail not laid out yet stays finite")
	for i = 0, 20 do
		local v = i * 0.05
		local x = 100 + SettingsRules.share(R, v) * 200
		near(SettingsRules.fromPointer(R, x, 100, 200), SettingsRules.snap(R, v), "the fill's end maps back")
	end
	truthy(SettingsRules.percent(R, SettingsRules.snap(R, 0.35)) == 35, "the readout")
end)

test("the change gap", function()
	truthy(SettingsRules.wait(0, 10, 0.25) == 0, "long after: now")
	near(SettingsRules.wait(10, 10.1, 0.25), 0.15, "inside the gap: its rest")
	truthy(SettingsRules.wait(-math.huge, 0, 0.25) == 0, "never applied: now")
end)

-- ---------------------------------------------------------------- the gear's place
-- the dance HUD's sizes (Kit.ClubLife.Client) and the edge discs' order (Kit.Display.EdgeButtons)
local P = { ReferenceHeight = 720, MinScale = 0.7, MaxScale = 1.4, ScreenMargin = 16, ButtonSize = 64, ButtonGap = 16 }
local EDGE = "Staff,Emote,Settings"
local function staffOrNot(staff: boolean)
	return function(name: string): boolean
		return name ~= "Staff" or staff
	end
end
-- screens: width, height and the topbar's inset (landscape phones and tablets, desktops)
local SCREENS = { { 667, 375, 58 }, { 640, 360, 58 }, { 844, 390, 58 }, { 1024, 768, 58 }, { 1920, 1080, 58 },
	{ 1366, 768, 36 } }

test("gear: its step among the discs the player has", function()
	truthy(SettingsRules.edgeStep(EDGE, "Settings", staffOrNot(true)) == 3, "staff: three steps up")
	truthy(SettingsRules.edgeStep(EDGE, "Settings", staffOrNot(false)) == 2, "everyone else: two")
	truthy(SettingsRules.edgeStep(EDGE, "Staff", staffOrNot(true)) == 1, "the STAFF disc's own: one, as SkyPanel's")
	truthy(not pcall(SettingsRules.edgeStep, EDGE, "Gear", staffOrNot(true)), "a name not in the list")
end)

test("gear: on screen, in reach, clear of every other edge disc", function()
	for _, screen in SCREENS do
		local w, h = screen[1], screen[2] - screen[3]
		local s = SettingsRules.scale(screen[2], P)
		for _, staff in { true, false } do
			local step = SettingsRules.edgeStep(EDGE, "Settings", staffOrNot(staff))
			local right, centre, size = SettingsRules.gear(w, h, step, s, P)
			local where = w .. "x" .. screen[2] .. (if staff then " staff" else "")
			near(size, P.ButtonSize * s, "the dance disc's size")
			truthy(centre - size / 2 >= P.ScreenMargin * s - 1e-9 and centre + size / 2 <= h, "on screen at " .. where)
			truthy(right <= w and right - size >= 0, "inside the width at " .. where)
			-- every other disc in the column (the dance disc's spot and the steps under the gear's): no overlap
			for k = 0, step - 1 do
				local other = h / 2 - k * (P.ButtonSize + P.ButtonGap) * s
				local column = w - P.ScreenMargin * s
				local apartY = math.abs(other - centre) >= size
				local apartX = column - size >= right or right - size >= column
				truthy(apartY or apartX, "clear of disc " .. k .. " at " .. where)
			end
			local pRight, top, ph = SettingsRules.panel(right, centre, size, 400 * s, h, s, P)
			truthy(pRight <= right - size and top >= 0 and top + ph <= h, "the panel beside it, on screen at " .. where)
		end
	end
end)

test("gear: the rule's place where the screen allows it", function()
	local w, h, s = 1920, 1080 - 58, SettingsRules.scale(1080, P)
	local right, centre = SettingsRules.gear(w, h, 3, s, P)
	near(right, w - P.ScreenMargin * s, "the right edge")
	near(centre, h / 2 - 3 * (P.ButtonSize + P.ButtonGap) * s, "three steps up")
end)

test("gear: its dots", function()
	local rows, columns, lit = SettingsRules.dots(
		"....###....,.##.###.##.,.#########.,..#######..,####...####,####...####,####...####,"
			.. "..#######..,.#########.,.##.###.##.,....###....")
	truthy(rows == 11 and columns == 11, "11 by 11")
	local set = {}
	for _, d in lit do
		set[d[1] .. "," .. d[2]] = true
	end
	for _, d in lit do
		truthy(set[d[2] .. "," .. d[1]], "symmetric about the diagonal")
		truthy(set[(12 - d[1]) .. "," .. d[2]], "symmetric top to bottom")
	end
	truthy(not set["6,6"], "a hole in the hub")
end)

-- ---------------------------------------------------------------- the Mixer's grouping
local MAP = { MusicGroup = "Music", CharacterGroup = "Effects", DefaultGroup = "Ambience" }

test("classify: the tag, a character, the asset, the default", function()
	local tagged = { tagged = true, character = true, assetGroup = "Effects" }
	truthy(MixerGraph.classify(tagged, MAP) == "Music", "the tag first")
	truthy(MixerGraph.classify({ character = true, assetGroup = "Music" }, MAP) == "Effects", "a character's footsteps")
	truthy(MixerGraph.classify({ assetGroup = "Effects" }, MAP) == "Effects", "by asset")
	truthy(MixerGraph.classify({ assetGroup = "Music" }, MAP) == "Music", "a playlist track by asset")
	truthy(MixerGraph.classify({}, MAP) == "Ambience", "the rest")
end)

-- a mock audio tree: instances are tables { class, name, group (a player's) }; Wires { class = "Wire", from, to }
local function mock()
	local made = { faders = {}, wires = {} }
	local KIND = { AudioPlayer = "player", AudioEmitter = "output", AudioDeviceOutput = "output",
		AudioFader = "node", AudioFilter = "node" }
	local api = {
		kind = function(inst)
			return KIND[inst.class] or "other"
		end,
		source = function(w)
			return w.from
		end,
		target = function(w)
			return w.to
		end,
		setSource = function(w, inst)
			w.from = inst
		end,
		classify = function(player)
			return player.group
		end,
		fader = function(source, group)
			local f = { class = "AudioFader", name = "Mixer" .. group, volume = 1, local_ = true, parent = source }
			local w = { class = "Wire", from = source, to = f, local_ = true }
			table.insert(made.faders, f)
			table.insert(made.wires, w)
			return f, w
		end,
		volume = function(f, v)
			f.volume = v
		end,
	}
	local function inst(class, fields)
		local t = fields or {}
		t.class = class
		return t
	end
	local function wire(from, to)
		return { class = "Wire", from = from, to = to }
	end
	return api, made, inst, wire
end

-- What reaches an output: each Wire's chain back to its players, as "player>...>output" paths through the faders.
local function reaches(wires, output)
	local out = {}
	for _, w in wires do
		if w.to == output then
			table.insert(out, w.from)
		end
	end
	return out
end

test("mixer: a zone chain (player, filter, fader, many emitters) gets one fader after its last node", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api)
	local p = inst("AudioPlayer", { group = "Music" })
	local filter, fader = inst("AudioFilter"), inst("AudioFader")
	local e1, e2, e3 = inst("AudioEmitter"), inst("AudioEmitter"), inst("AudioEmitter")
	local analyzer = inst("AudioAnalyzer")
	-- the emitter wires arrive first (the order streaming may give), then the chain
	local ws = { wire(fader, e1), wire(fader, e2), wire(p, analyzer), wire(p, filter), wire(filter, fader),
		wire(fader, e3) }
	for _, w in ws do
		g:consider(w)
	end
	g:retry()
	truthy(#made.faders == 1, "one group fader for the source, made " .. #made.faders)
	local gf = made.faders[1]
	truthy(gf.parent == fader and made.wires[1].from == fader and made.wires[1].to == gf, "fed by the source")
	for _, e in { e1, e2, e3 } do
		local from = reaches(ws, e)
		truthy(#from == 1 and from[1] == gf, "each emitter hears the group fader only")
	end
	truthy(ws[3].from == p and ws[3].to == analyzer, "the analyzer stays on the player")
	truthy(ws[4].from == p and ws[5].from == filter, "the chain's own wires stay")
end)

test("mixer: idempotent", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api)
	local p, e = inst("AudioPlayer", { group = "Effects" }), inst("AudioEmitter")
	local w = wire(p, e)
	truthy(g:consider(w) == "done", "inserted")
	truthy(g:consider(w) == "done", "again: nothing to do")
	g:consider(made.wires[1])
	g:retry()
	truthy(#made.faders == 1 and w.from == made.faders[1], "still one fader, still in place")
	-- a second emitter wired from the same player later (an emitter streamed in) shares the fader
	local e2 = inst("AudioEmitter")
	local w2 = wire(p, e2)
	g:consider(w2)
	truthy(#made.faders == 1 and w2.from == made.faders[1], "shared")
	-- a fresh copy of the same wire (streamed out and in) with its original source
	local w3 = wire(p, e)
	g:consider(w3)
	truthy(#made.faders == 1 and w3.from == made.faders[1], "a re-streamed wire joins the fader")
end)

test("mixer: shared emitters keep each sound's group (music and walla on one emitter)", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api)
	local music, walla = inst("AudioPlayer", { group = "Music" }), inst("AudioPlayer", { group = "Ambience" })
	local wallaFader = inst("AudioFader")
	local e = inst("AudioEmitter")
	local ws = { wire(music, e), wire(walla, wallaFader), wire(wallaFader, e) }
	for _, w in ws do
		g:consider(w)
	end
	truthy(#made.faders == 2, "a fader per source")
	local groups = {}
	for _, f in made.faders do
		groups[f.name] = f
	end
	truthy(groups.MixerMusic and groups.MixerAmbience, "one of each group")
	g:setVolume("Music", 0.3)
	g:setVolume("Ambience", 0.7)
	near(groups.MixerMusic.volume, 0.3, "music's volume")
	near(groups.MixerAmbience.volume, 0.7, "ambience's volume")
	-- a fader made after the volume is set starts at it
	local late = inst("AudioPlayer", { group = "Music" })
	g:consider(wire(late, inst("AudioEmitter")))
	near(made.faders[3].volume, 0.3, "a new fader takes its group's volume")
end)

test("mixer: waits for streamed ends and chains, leaves foreign chains and other targets", function()
	local api, made, inst, wire = mock()
	local g = MixerGraph.new(api)
	local p, e = inst("AudioPlayer", { group = "Effects" }), inst("AudioEmitter")
	local w = wire(nil, e)
	truthy(g:consider(w) == "pending", "no source yet")
	w.from = p
	g:retry()
	truthy(w.from == made.faders[1], "inserted once the source resolved")
	-- a sizzle-style chain whose input wire comes later
	local tableFader, e2 = inst("AudioFader"), inst("AudioEmitter")
	local w2 = wire(tableFader, e2)
	truthy(g:consider(w2) == "pending", "the chain is incomplete")
	g:consider(wire(p, tableFader))
	g:retry()
	truthy(w2.from == made.faders[2] and made.faders[2].parent == tableFader, "inserted once the chain arrived")
	-- voice chat: a microphone's chain is not the Mixer's
	local mic = inst("AudioDeviceInput")
	local w3 = wire(mic, inst("AudioEmitter"))
	truthy(g:consider(w3) == "skip" and w3.from == mic, "a microphone's wire is left")
	-- the listener's output stays
	local listener, out = inst("AudioListener"), inst("AudioDeviceOutput")
	local w4 = wire(listener, out)
	truthy(g:consider(w4) == "skip" and w4.from == listener, "the listener's output is left")
	-- a player wired straight to a device output (a UI sound) is grouped
	local ui = inst("AudioPlayer", { group = "Effects" })
	local w5 = wire(ui, out)
	truthy(g:consider(w5) == "done" and w5.from ~= ui, "a non-spatial player is grouped")
	-- a loop of wires between processors ends
	local a, b = inst("AudioFader"), inst("AudioFader")
	g:consider(wire(a, b))
	g:consider(wire(b, a))
	truthy(g:consider(wire(a, inst("AudioEmitter"))) == "skip", "a loop with no player ends, left alone")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
