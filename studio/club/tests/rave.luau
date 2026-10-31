-- Offline tests for ECLIPSE's rave (README "ECLIPSE rave"): the pure module studio/club/client/ClubRave.luau (the
-- levels, the ownership, the beat clock, the sections, the laser patterns), the values Kit publishes for it
-- (Kit.ClubLife.Rave), and the scripts on a mock rig: ClubRig (studio/build/Build/ClubRig.client.luau, with its rave
-- hook) and RaveRig (studio/club/client/RaveRig.client.luau, with ClubRave, HaloShow and ClubCues) run frame by frame
-- against today's ClubRig (the template before the hook, at BASE), every property and attribute write logged. Run
-- from the repo root:
--     sh studio/club/tests/rave.sh
-- (it passes the sources of Plan, Kit, both ClubRigs and RaveRig in, as the luau CLI has no file IO). It prints one line
-- per test and ends with the totals; it exits with an error when a test fails. The pure tests use their own values
-- (Kit's shape, not its numbers); the mock runs use Kit's published client values with the test's own tracks, cue
-- maps and rig. The mock rig has no moving heads (their CFrame maths is not mocked): the head and strobe flashes are
-- checked on the strobes, which share them.
local ClubRave = require("../client/ClubRave")
local ClubCues = require("../client/ClubCues")
local HaloShow = require("../client/HaloShow")

local planSrc, kitSrc, rigSrc, baseSrc, raveSrc = ...
assert(planSrc and kitSrc and rigSrc and baseSrc and raveSrc, "run through studio/club/tests/rave.sh (see the header)")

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

-- ---------------------------------------------------------------- the pure module, on the test's own values
local LEVEL = {
	Rave = {
		LaserWidth = 1.5, LaserT = 0.1, LaserBrightness = 1.5, SweepScale = 1.5, SweepBeats = 8, TiltBeats = 16,
		ChaseSteps = 1, PulseBeats = 0.5, LowFireBeats = 0, DropFanBeats = 4, FlashEvery = 2, FlashBeats = 16,
		RampDoublings = 2, FlashBoost = 1.15,
	},
	Event = {
		LaserWidth = 2, LaserT = 0.05, LaserBrightness = 2, SweepScale = 2, SweepBeats = 4, TiltBeats = 8,
		ChaseSteps = 2, PulseBeats = 0.35, LowFireBeats = 4, DropFanBeats = 8, FlashEvery = 1, FlashBeats = 32,
		RampDoublings = 2, FlashBoost = 1.3,
	},
}
local SHARED = {
	Hard = "HardA,HardB", Own = "RaveOwn", Yield = "RaveYield", Flash = "RaveFlash", PhraseBeats = 32, RampBeats = 16,
	HookWait = 1, OnsetSlowest = 1, NominalBeat = 0.5,
}
local function attrsOf(): { [string]: any }
	local attrs = {}
	for k, v in SHARED do
		attrs[ClubRave.PREFIX .. k] = v
	end
	for level, L in LEVEL do
		for k, v in L do
			attrs[ClubRave.PREFIX .. level .. "_" .. k] = v
		end
	end
	return attrs
end
local P = assert(ClubRave.params(attrsOf()))
local BPM = 120
local BEAT = 60 / BPM
local MAP = "10 drop, 30 break, 40 build, 46 drop, 60 break, 76 drop"
local CUES = ClubCues.parse(MAP)

-- the state at pos on the tempo grid of MAP at BPM, at `level`
local function stateAt(pos: number, level: string?, cues: { any }?): ({ [string]: any }, any)
	local c = cues or CUES
	local sec = ClubRave.newSection()
	ClubRave.section(sec, c, pos, BEAT, P.RampBeats)
	local s = {}
	ClubRave.frame(s, P, level or ClubRave.RAVE, (pos - ClubRave.anchor(c)) / BEAT, BEAT, sec, 0.5, 0, 0)
	return s, sec
end

test("params: nil until every value is there, then each level's values and the hard set", function()
	local attrs = attrsOf()
	attrs[ClubRave.PREFIX .. "Event_FlashBeats"] = nil
	truthy(ClubRave.params(attrs) == nil, "params with a level value missing")
	attrs = attrsOf()
	attrs[ClubRave.PREFIX .. "HookWait"] = nil
	truthy(ClubRave.params(attrs) == nil, "params with a shared value missing")
	truthy(P.levels.Event.ChaseSteps == 2 and P.levels.Rave.ChaseSteps == 1, "level values")
	truthy(P.hard.HardA and P.hard.HardB and not P.hard.ClubA, "hard set")
end)

test("levels: club tracks Normal, hard tracks Rave, the event Event; other cues and reduce motion Normal", function()
	local L = ClubRave.level
	truthy(L("ClubA", P.hard, false, nil, false) == "Normal", "club track")
	truthy(L("ClubA", P.hard, false, "Music", false) == "Normal", "club track, Music")
	truthy(L(nil, P.hard, false, nil, false) == "Normal", "no track")
	truthy(L("HardA", P.hard, false, nil, false) == "Rave", "hard track")
	truthy(L("HardA", P.hard, true, nil, false) == "Event", "hard track, event")
	truthy(L("ClubA", P.hard, true, "Music", false) == "Event", "club track, event")
	for _, cue in { "Scan", "Strobe", "Hold", "Off" } do
		truthy(L("HardA", P.hard, true, cue, false) == "Normal", "cue " .. cue)
	end
	truthy(L("HardA", P.hard, false, nil, true) == "Normal", "reduce motion, hard track")
	truthy(L("HardA", P.hard, true, nil, true) == "Normal", "reduce motion, event")
end)

test("ownership: Normal never asks; the rig is written only once ClubRig yields, or over it after HookWait", function()
	local ask, mode = ClubRave.drive("Normal", true, 5, 1)
	truthy(not ask and mode == "none", "Normal: " .. mode)
	ask, mode = ClubRave.drive("Rave", false, 0.5, 1)
	truthy(ask and mode == "wait", "asked, no answer: " .. mode)
	ask, mode = ClubRave.drive("Event", true, 0, 1)
	truthy(ask and mode == "own", "yielded: " .. mode)
	ask, mode = ClubRave.drive("Rave", false, 1, 1)
	truthy(ask and mode == "over", "no hook: " .. mode)
end)

test("phrases: 32 beats on the tempo grid from the first drop, negative before it", function()
	truthy(ClubRave.anchor(CUES) == 10, "anchor " .. ClubRave.anchor(CUES))
	truthy(ClubRave.anchor(ClubCues.parse("5 break, 8 burst")) == 0, "no drop: the track's start")
	local phrase = P.PhraseBeats * BEAT
	local s = stateAt(10)
	truthy(s.phrase == 0 and s.beat == 0 and s.beatsPerPhrase == 32, "on the first drop")
	s = stateAt(10 + phrase - 0.01)
	truthy(s.phrase == 0 and s.beat > 31.9, "end of the first phrase")
	s = stateAt(10 + phrase)
	truthy(s.phrase == 1 and s.beat < 1e-9, "the second phrase")
	s = stateAt(9.99)
	truthy(s.phrase == -1 and s.beat > 31.9, "before the first drop")
end)

test("direction reverses each phrase: the laser chase runs one way, then the other", function()
	-- the chase is LASER_PATTERNS' second: phrases 1 and 6 (dir -1 and +1); a drop section through both
	local cues = ClubCues.parse("10 drop")
	local function litBeams(pos)
		local s = stateAt(pos, nil, cues)
		truthy(s.laserPattern == "chase", "pattern " .. s.laserPattern .. " at " .. pos)
		local out = {}
		for k = 1, 7 do
			if ClubRave.beam(s, 1, k, 7) > 0 then
				table.insert(out, k)
			end
		end
		truthy(#out == 1, "one beam lit at " .. pos .. ": " .. #out)
		return out[1], s.dir
	end
	local phrase = P.PhraseBeats * BEAT
	for _, p in { 1, 6 } do
		local start = 10 + p * phrase + BEAT / 4
		local k1, dir = litBeams(start)
		local k2 = litBeams(start + BEAT)
		truthy(dir == (p % 2 == 0 and 1 or -1), "phrase " .. p .. " dir " .. dir)
		truthy((k2 - k1) % 7 == (dir > 0 and 1 or 6), "phrase " .. p .. ": beam " .. k1 .. " then " .. k2)
		-- the second laser mirrors the first
		local s = stateAt(start, nil, cues)
		truthy(ClubRave.beam(s, 2, 8 - k1, 7) > 0, "laser 2 mirrors")
	end
end)

test("sections: drop to break, break, the build cue's ramp landing at 1 on the drop, the default ramp", function()
	local _, sec = stateAt(20)
	truthy(sec.section == "drop" and math.abs(sec.dropAge - 20) < 1e-9, "drop section, " .. sec.dropAge .. " beats in")
	_, sec = stateAt(35)
	truthy(sec.section == "break" and math.abs(sec.breakAge - 10) < 1e-9, "break, " .. sec.breakAge .. " beats in")
	-- the build cue at 40 runs the ramp to the drop at 46
	_, sec = stateAt(39.9)
	truthy(sec.section == "break", "before the build cue: " .. sec.section)
	local last = -1
	for pos = 40, 45.99, 0.25 do
		_, sec = stateAt(pos)
		truthy(sec.section == "build", "build at " .. pos .. ": " .. sec.section)
		truthy(sec.buildProgress > last, "the ramp rises at " .. pos)
		last = sec.buildProgress
	end
	near(select(2, stateAt(40)).buildProgress, 0, "the ramp starts at 0")
	_, sec = stateAt(46 - 1e-6)
	truthy(sec.buildProgress > 0.9999, "the ramp lands at 1: " .. sec.buildProgress)
	_, sec = stateAt(46)
	truthy(sec.section == "drop" and sec.dropAge == 0, "the drop on its time")
	-- no build cue before 76: the ramp is RampBeats before it (68 at 120 BPM), after the break at 60
	_, sec = stateAt(67.9)
	truthy(sec.section == "break", "before the default ramp: " .. sec.section)
	_, sec = stateAt(68)
	truthy(sec.section == "build" and sec.buildProgress == 0, "the default ramp starts RampBeats ahead")
	_, sec = stateAt(72)
	near(sec.buildProgress, 0.5, "half way")
	-- a ramp never reaches back past the break before it
	_, sec = stateAt(9, nil, ClubCues.parse("8 break, 10 drop"))
	truthy(sec.section == "build" and sec.buildProgress == 0.5, "short ramp " .. sec.buildProgress)
	-- bursts: inside a drop section one starts it again; in a break it is left out, so the build into the drop runs
	local bursts = ClubCues.parse("10 drop, 20 burst, 30 break, 33 burst, 36 burst, 40 drop")
	_, sec = stateAt(21, nil, bursts)
	truthy(sec.section == "drop" and math.abs(sec.dropAge - 2) < 1e-9, "a burst in a drop: " .. sec.dropAge)
	_, sec = stateAt(33.5, nil, bursts)
	truthy(sec.section == "build", "a burst in a break: " .. sec.section)
	_, sec = stateAt(32.5, nil, bursts)
	truthy(sec.section == "build" and math.abs(sec.buildProgress - 0.5 / 8) < 1e-9, "the ramp before the bursts")
	_, sec = stateAt(31, nil, bursts)
	truthy(sec.section == "break", "the break before the ramp: " .. sec.section)
	-- the intro, with no cue passed and the drop far ahead
	_, sec = stateAt(1)
	truthy(sec.section == "main" and sec.dropAge == math.huge, "intro: " .. sec.section)
end)

test("flashes: on the drop, every FlashEvery beats through FlashBeats, none in a break", function()
	local s = stateAt(10)
	truthy(s.flashKey == 0, "on the drop")
	truthy(stateAt(10 + BEAT).flashKey == nil, "beat 1 (FlashEvery 2)")
	truthy(stateAt(10 + 2 * BEAT).flashKey == 2, "beat 2")
	truthy(stateAt(10 + 16 * BEAT).flashKey == nil, "past FlashBeats")
	truthy(stateAt(10 + 2 * BEAT, "Event").flashKey == 2 and stateAt(10 + 3 * BEAT, "Event").flashKey == 3,
		"Event: every beat")
	truthy(stateAt(30.5).flashKey == nil, "a break")
end)

test("a peak drop runs at the Event level's values through its section", function()
	local peak = { { t = 10, kind = "drop", peak = true }, { t = 30, kind = "break", peak = false } }
	local s = stateAt(12, "Rave", peak)
	truthy(s.L == P.levels.Event and s.peak, "peak drop at Rave")
	s = stateAt(31, "Rave", peak)
	truthy(s.L == P.levels.Rave, "the break after it")
	truthy(stateAt(12, "Rave").L == P.levels.Rave, "a plain drop")
end)

test("lasers: the whole fan on the drop, dark in a Rave break, Event's singles, the build's ramp", function()
	local s = stateAt(10)
	for i = 1, 2 do
		for k = 1, 7 do
			truthy(ClubRave.beam(s, i, k, 7) == 1, "drop fan " .. i .. "," .. k)
		end
	end
	s = stateAt(35)
	for k = 1, 7 do
		truthy(ClubRave.beam(s, 1, k, 7) == 0, "Rave break " .. k)
	end
	for _, pos in { 32, 34, 36 } do
		s = stateAt(pos, "Event")
		for i = 1, 2 do
			local lit = 0
			for k = 1, 7 do
				lit += ClubRave.beam(s, i, k, 7) > 0 and 1 or 0
			end
			truthy(lit == 1, "Event break: one single per laser at " .. pos .. ", got " .. lit)
		end
	end
	local before = 0
	for _, pos in { 41, 43, 45.9 } do
		s = stateAt(pos)
		local lit, top = 0, 0
		for k = 1, 7 do
			local g = ClubRave.beam(s, 1, k, 7)
			lit += g > 0 and 1 or 0
			top = math.max(top, g)
		end
		truthy(lit == 1, "build: one beam lit at " .. pos)
		truthy(top <= s.buildProgress + 1e-9 and s.buildProgress > before, "build brightens at " .. pos)
		before = s.buildProgress
	end
end)

test("the flash cap: a beat faster than maxRate is counted half time, on the grid and on onsets", function()
	near(ClubRave.tempoBeat(120, 3), 0.5, "120 BPM")
	near(ClubRave.tempoBeat(180, 3), 1 / 3, "180 BPM, at the cap")
	near(ClubRave.tempoBeat(200, 3), 0.6, "200 BPM, half time")
	near(ClubRave.tempoBeat(400, 3), 0.6, "400 BPM, quarter time")
	local c = ClubRave.newOnsets(0.5)
	for k = 0, 20 do
		ClubRave.onset(c, k * 0.25, 1, 1 / 3)
	end
	truthy(c.count == 11, "every other onset counted: " .. c.count)
	near(c.len, 0.5, "half time beat")
end)

test("the onset clock: beats from onsets, the gap as the beat's length, a drop starts a phrase", function()
	local c = ClubRave.newOnsets(0.5)
	near(ClubRave.onsetBeats(c, 3), 0, "no onset yet")
	for k = 0, 9 do
		ClubRave.onset(c, 1 + k * 0.4, 1, 0.3)
	end
	near(c.len, 0.4, "beat length")
	near(ClubRave.onsetBeats(c, 4.6 + 0.2), 10.5, "half way through the next")
	near(ClubRave.onsetBeats(c, 9), 11, "held at the next beat")
	ClubRave.onset(c, 9, 1, 0.3)
	near(c.len, 0.4, "a pause is not a beat length")
	local b = ClubRave.onsetBeats(c, 9)
	ClubRave.reanchor(c, 9, 32)
	truthy(c.phrases == 1 and c.base == b, "re-anchored: phrase " .. c.phrases)
end)

-- ---------------------------------------------------------------- Kit
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local kitModules = {}
local function loadKit(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(kitModules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = {
			new = function(x, y, z)
				return { X = x or 0, Y = y or 0, Z = z or 0 }
			end,
		},
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
kitModules.Plan = loadKit(planSrc, "Plan")
local Kit = loadKit(kitSrc, "Kit")
local CLIENT = Kit.ClubLife.Client

test("Kit: the published values read as the rave's and the loop's, the hard tracks are the party list", function()
	local KP = ClubRave.params(CLIENT)
	truthy(KP ~= nil, "ClubRave.params on Kit.ClubLife.Client")
	truthy(HaloShow.params(CLIENT) ~= nil, "HaloShow.params on Kit.ClubLife.Client")
	truthy(KP.Hard == table.concat(Kit.Sound.Party.Eclipse, ","), "Rave_Hard")
	for _, key in Kit.Sound.Playlists.Eclipse do
		truthy(not KP.hard[key], key .. ": a club track is hard")
	end
	for name, v in CLIENT do
		local t = type(v)
		truthy(t == "number" or t == "string" or t == "boolean" or t == "table", name .. ": not attribute-typed")
	end
	for _, level in { "Rave", "Event" } do
		truthy(KP.levels[level].LaserT < Kit.Detail.LASER_T, level .. ": not stronger")
		truthy(KP.levels[level].FlashEvery >= 1, level .. ": flashes")
	end
	truthy(KP.levels.Event.SweepBeats <= KP.levels.Rave.SweepBeats and KP.levels.Event.ChaseSteps
		>= KP.levels.Rave.ChaseSteps, "Event at least Rave")
	truthy(KP.levels.Rave.FlashBoost > 1 and KP.levels.Event.FlashBoost >= KP.levels.Rave.FlashBoost,
		"FlashBoost: Rave over 1, Event at least Rave")
end)

test("Kit's maps: every break runs into a build before its next drop, bursts in a break included", function()
	local checked = 0
	for name, map in CLIENT do
		if string.sub(name, 1, 7) == "CueMap_" and map ~= "" then
			local cues = ClubCues.parse(map)
			local sec = ClubRave.newSection()
			for i, c in cues do
				local nextDrop = nil
				for j = i + 1, #cues do
					if cues[j].kind == "drop" then
						nextDrop = cues[j]
						break
					end
				end
				if c.kind == "break" and nextDrop then
					-- just before the next drop, with no drop between: a build
					local between = false
					for j = i + 1, #cues do
						between = between or (cues[j].t < nextDrop.t and cues[j].kind == "break")
					end
					if not between then
						ClubRave.section(sec, cues, nextDrop.t - 1e-3, BEAT, P.RampBeats)
						truthy(sec.section == "build", name .. ": " .. sec.section .. " before the drop at " .. nextDrop.t)
						checked += 1
					end
				end
			end
		end
	end
	truthy(checked > 0, "no break checked")
end)

-- ---------------------------------------------------------------- the scripts on a mock rig
-- A small Roblox: instances with properties, children and attributes; every property and attribute write is logged as
-- "<frame> <writer> <path>.<name>=<value>" while a log is open; the writer is the script whose handler is running.
local log, writer, frame = nil, "-", 0
local data = setmetatable({}, { __mode = "k" })
local Inst = {}
local ISA = {
	Part = { BasePart = true }, SpotLight = { Light = true }, SurfaceLight = { Light = true },
	Script = { BaseScript = true }, ModuleScript = {}, Model = {}, Folder = {}, Configuration = {},
}

local function fmt(v): string
	if type(v) == "number" then
		return string.format("%.17g", v)
	elseif type(v) == "table" and data[v] then
		return "@" .. data[v].name
	end
	return tostring(v)
end

local function signal()
	local s = { handlers = {} }
	function s:Connect(fn)
		table.insert(s.handlers, { fn = fn, writer = writer })
		return { Disconnect = function() end }
	end
	return s
end

local methods = {}
local function new(class: string, name: string, parent: any?, props: { [string]: any }?)
	local o = setmetatable({}, Inst)
	data[o] = { class = class, name = name, parent = nil, children = {}, attrs = {}, props = props or {} }
	data[o].AttributeChanged = signal()
	data[o].DescendantAdded = signal()
	if parent then
		o.Parent = parent
	end
	return o
end
local function path(o): string
	local d = data[o]
	return d.parent and path(d.parent) .. "." .. d.name or d.name
end
local function record(o, k, v)
	if log then
		table.insert(log, frame .. " " .. writer .. " " .. path(o) .. "." .. k .. "=" .. fmt(v))
	end
end
Inst.__index = function(o, k)
	local d = data[o]
	if methods[k] then
		return methods[k]
	elseif k == "Name" then
		return d.name
	elseif k == "ClassName" then
		return d.class
	elseif k == "Parent" then
		return d.parent
	elseif k == "AttributeChanged" or k == "DescendantAdded" then
		return d[k]
	elseif d.props[k] ~= nil then
		return d.props[k]
	end
	for _, c in d.children do
		if data[c].name == k then
			return c
		end
	end
	return nil
end
Inst.__newindex = function(o, k, v)
	local d = data[o]
	if k == "Parent" then
		if d.parent then
			local sib = data[d.parent].children
			table.remove(sib, table.find(sib, o))
		end
		d.parent = v
		if v then
			table.insert(data[v].children, o)
		end
		return
	end
	d.props[k] = v
	record(o, k, v)
end
Inst.__tostring = function(o)
	return path(o)
end
function methods.FindFirstChild(o, name)
	for _, c in data[o].children do
		if data[c].name == name then
			return c
		end
	end
	return nil
end
function methods.WaitForChild(o, name)
	return assert(methods.FindFirstChild(o, name), "WaitForChild: no " .. name .. " in " .. path(o))
end
function methods.GetChildren(o)
	return table.clone(data[o].children)
end
function methods.GetDescendants(o)
	local out = {}
	local function walk(x)
		for _, c in data[x].children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(o)
	return out
end
function methods.IsA(o, class)
	local c = data[o].class
	return c == class or (ISA[c] and ISA[c][class]) == true or class == "Instance"
end
function methods.IsDescendantOf(o, a)
	local p = data[o].parent
	while p do
		if p == a then
			return true
		end
		p = data[p].parent
	end
	return false
end
function methods.FindFirstChildOfClass(o, class)
	for _, c in data[o].children do
		if data[c].class == class then
			return c
		end
	end
	return nil
end
function methods.FindFirstChildWhichIsA(o, class)
	for _, c in data[o].children do
		if methods.IsA(c, class) then
			return c
		end
	end
	return nil
end
function methods.GetAttribute(o, name)
	return data[o].attrs[name]
end
function methods.GetAttributes(o)
	return table.clone(data[o].attrs)
end
function methods.SetAttribute(o, name, v)
	data[o].attrs[name] = v
	if log then
		table.insert(log, frame .. " " .. writer .. " " .. path(o) .. "@" .. name .. "=" .. fmt(v))
	end
end
function methods.Emit() end
function methods.Clear() end
function methods.GetSpectrum()
	return {}
end
-- an attribute or property set by the harness itself: not logged
local function put(o, k, v)
	data[o].props[k] = v
end

-- the datatypes the scripts use
local V3 = {}
V3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return setmetatable({ X = v.X / m, Y = v.Y / m, Z = v.Z / m }, V3)
	end
	return nil
end
local function v3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
V3.__add = function(a, b)
	return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V3.__sub = function(a, b)
	return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V3.__mul = function(a, b)
	if type(a) == "number" then
		a, b = b, a
	end
	return v3(a.X * b, a.Y * b, a.Z * b)
end
V3.__div = function(a, b)
	return v3(a.X / b, a.Y / b, a.Z / b)
end
V3.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
V3.__tostring = function(v)
	return string.format("(%.17g,%.17g,%.17g)", v.X, v.Y, v.Z)
end
local Vector3 = { new = v3, zero = v3(0, 0, 0) }
-- a CFrame with no turn (the mock's lenses face +X): enough for the lasers
local CF = {}
CF.__index = {
	VectorToWorldSpace = function(_, v)
		return v
	end,
}
CF.__mul = function(cf, v)
	return cf.Position + v
end
CF.__tostring = function(cf)
	return "CF" .. tostring(cf.Position)
end
local function cframe(p)
	return setmetatable({ Position = p }, CF)
end
local C3 = {}
C3.__index = {
	Lerp = function(a, b, t)
		return setmetatable({ R = a.R + (b.R - a.R) * t, G = a.G + (b.G - a.G) * t, B = a.B + (b.B - a.B) * t }, C3)
	end,
}
C3.__eq = function(a, b)
	return a.R == b.R and a.G == b.G and a.B == b.B
end
C3.__tostring = function(c)
	return string.format("RGB(%.17g,%.17g,%.17g)", c.R, c.G, c.B)
end
local function color(r, g, b)
	return setmetatable({ R = r, G = g, B = b }, C3)
end
local seqMeta = {
	__tostring = function(s)
		return s.text
	end,
}
local NumberSequence = {
	new = function(a, b)
		return setmetatable({ text = "NS(" .. fmt(a) .. "," .. fmt(b or a) .. ")" }, seqMeta)
	end,
}
local ColorSequence = {
	new = function(c)
		return setmetatable({ text = "CS" .. tostring(c) }, seqMeta)
	end,
}

-- one world: workspace's Dalbit.Building with the Rig (its ClubRig script and parts), ReplicatedStorage (ClubLife with
-- Kit's client values, SkySync, DalbitClub with the modules and RaveRig), the local player
local TRACK_CLUB = Kit.Sound.Playlists.Eclipse[1]
local TRACK_HARD = Kit.Sound.Party.Eclipse[1]
local TEST_MAP = "4 drop, 14 break, 18 build, 22 drop, 32 break"
local RIG_ATTRS = {
	PanSpeed = 90, TiltSpeed = 90, SpeedMin = 0.3, TiltMax = 60, ScanPeriod = 7, ScanRatio = 1.3, SpreadMin = 0.4,
	VipPeriod = 20, HeadMin = 0.2, HeadFlash = 1, HeadBrightness = 3, White = color(1, 1, 1),
	LensWhite = color(1, 1, 1), WashA = color(0.5, 0, 1), WashB = color(0, 0, 1), LensA = color(0.6, 0.1, 1),
	LensB = color(0.1, 0.1, 1), WashAngle = 90, WashRange = 20, WashLevel = 0.3, WashLens = 0.2, BurstAngle = 30,
	CoreTurn = 6, CoreSharp = 4, PhraseMin = 16, PhraseMax = 32, WashFade = 2, BeamT = 0.6, BeamGlowT = 0.8,
	BeamGlowW = 2, BeamClear = 6, LensR = 0.3, HazeBrightness = 1, BeamCoreW = 1, HazeBurst = 0.5, BeamSoft = 0.3,
	BeamSwell = 0.6, BeamEase = 1, ParBrightness = 2, BeamCapLength = 20, BeamFadeSteps = 8,
	FlashMaxRate = Kit.Detail.FLASH_MAX_RATE, FlashOn = Kit.Detail.FLASH_ON, StrobeBrightness = 5, LevelSmooth = 0.1,
	PeakFall = 0.1, Quiet = 0.01, DropFast = 0.2, DropSlow = 3, DropRatio = 1.6, DropTime = 1, DropCooldown = 8,
	Dim = Kit.Detail.LED_DIM, LedMode = 8, LedWave = 2, LedBrightness = 1, LaserFan = Kit.Detail.LASER_FAN,
	LaserTilt = Kit.Detail.LASER_TILT, LaserTiltPeriod = 9, LaserRise = 2, LaserMax = 60, LaserMinY = 5,
	LaserSweep = Kit.Detail.LASER_SWEEP, LaserPeriod = 5, GlassChase = 3, MotionSmooth = 2, LedSmooth = 0.5,
	HeadEase = 0.2, ClockResync = 5, LedBase = 0.15, LedKnee = 0.6, LedPeak = 0.5, HeadRange = 30,
	LeakBrightness = 1, PitMin = v3(-19, -2, -36), PitMax = v3(19, -2, 36), GlowMin = Kit.Detail.HALO_GLOW_MIN,
	LevelLo = 0.05, LevelHi = 0.2, SwellTau = 4, CoronaGlow = Kit.Detail.CORONA_GLOW, CoronaBrightness = 1,
	LaserFade = 1, LaserT = Kit.Detail.LASER_T, BurstRatio = 1.3, BurstSwell = 0.5, BurstHold = 4, BurstCool = 8,
}

local function world(opts)
	local w = { handlers = {}, deferred = {}, time = 0 }
	local game = new("DataModel", "game")
	local ws = new("Workspace", "Workspace", game)
	function methods.GetServerTimeNow()
		return w.time
	end
	function methods.Raycast()
		return nil
	end
	function methods.BulkMoveTo() end
	function methods.GetPlayers()
		return {}
	end
	local rs = new("ReplicatedStorage", "ReplicatedStorage", game)
	local players = new("Players", "Players", game)
	local lp = new("Player", "LocalPlayer", players)
	put(players, "LocalPlayer", lp)
	local runService = new("RunService", "RunService", game)
	local rendered = signal()
	put(runService, "RenderStepped", rendered)
	w.rendered = rendered
	local services = { RunService = runService, ReplicatedStorage = rs, Players = players }
	function methods.GetService(_, name)
		return assert(services[name], "GetService " .. name)
	end
	-- ClubLife: Kit's client values, the test's maps and tempo
	local life = new("Configuration", "ClubLife", rs)
	for k, v in CLIENT do
		data[life].attrs[k] = v
	end
	data[life].attrs["CueMap_" .. TRACK_CLUB] = TEST_MAP
	data[life].attrs["CueMap_" .. TRACK_HARD] = TEST_MAP
	if opts.tempo then
		data[life].attrs["Tempo_" .. TRACK_HARD] = opts.tempo
		data[life].attrs["Tempo_" .. TRACK_CLUB] = opts.tempo
	end
	local sky = new("Configuration", "SkySync", rs)
	data[sky].attrs.Event = opts.event == true
	data[lp].attrs[CLIENT.ReduceMotion] = opts.calm == true
	local club = new("Folder", "DalbitClub", rs)
	for name, m in { ClubCues = ClubCues, ClubRave = ClubRave, HaloShow = HaloShow } do
		local ms = new("ModuleScript", name, club)
		data[ms].module = m
	end
	-- the rig
	local building = new("Folder", "Building", new("Folder", "Dalbit", ws))
	local rig = new("Model", "Rig", new("Folder", "Eclipse", building))
	new("Folder", "Heads", rig)
	local strobes = new("Model", "Strobes", rig)
	for i = 1, 2 do
		local lens = new("Part", "Lens", new("Model", "Strobe_" .. i, strobes), { Transparency = 0.85 })
		new("SpotLight", "SpotLight", lens, { Brightness = 0 })
	end
	local lasers = new("Model", "Lasers", rig)
	for i = 1, 2 do
		local lens = new("Part", "Lens", new("Model", "Laser_" .. i, lasers), { CFrame = cframe(v3(10 * i, 8, 0)) })
		local origin = new("Attachment", "Origin", lens, { Position = v3(0.05, 0, 0) })
		for k = 1, 7 do
			local target = new("Attachment", "Target", lens, { Position = v3(10, 1, 0) })
			data[target].attrs.Index = k
			new("Beam", "Beam", lens, { Attachment0 = origin, Attachment1 = target, Width0 = 0.05, Width1 = 0.05,
				Enabled = false, Brightness = 1 })
		end
	end
	local wall = new("Model", "LedWall", rig)
	data[wall].attrs.Cols, data[wall].attrs.Rows = 2, 1
	for col = 1, 2 do
		local p = new("Part", "Panel", wall)
		data[p].attrs.Col, data[p].attrs.Row = col, 1
	end
	new("SurfaceLight", "Light", new("Part", "LedBacking", wall))
	local glassLines = new("Model", "GlassLines", rig)
	for k = 1, 2 do
		data[new("Part", "Line", glassLines)].attrs.Order = k
	end
	local halo = new("Model", "Halo", rig)
	for r, radius in { 15, 8 } do
		local ring = new("Model", "Ring_" .. r, halo)
		for k = 0, 7 do
			local a = k * math.pi / 4
			new("Part", "Glow", ring, { Position = v3(radius * math.cos(a), 13, -radius * math.sin(a)) })
			new("Part", "Band", ring, { Position = v3(radius * math.cos(a), 13, -radius * math.sin(a)) })
		end
	end
	local corona = new("Model", "Corona", rig)
	for k = 0, 7 do
		local a = k * math.pi / 4
		new("Part", "Glow", corona, { Position = v3(19 * math.cos(a), 16, -19 * math.sin(a)) })
	end
	for k = 0, 1 do
		local carrier = new("Part", "Carrier", corona, { Position = v3(19 * math.cos(k * math.pi), 16, 0) })
		new("SurfaceLight", "Light", carrier)
	end
	local washModel = new("Model", "Wash", rig)
	new("ParticleEmitter", "Haze", washModel, { Rate = 4, Lifetime = { Max = 6 }, Enabled = false })
	local pars = new("Model", "Pars", rig)
	new("SpotLight", "SpotLight", new("Part", "Lens", new("Model", "Par_1", pars)))
	-- the ClubRig script and the set's player
	local cs = new("Script", "ClubRig", rig)
	for k, v in RIG_ATTRS do
		data[cs].attrs[k] = v
	end
	local music = new("AudioPlayer", "Music", nil, { TimePosition = 0, PlaybackSpeed = 1 })
	data[music].attrs.Track = opts.track
	new("ObjectValue", "Music", cs, { Value = music })
	new("ObjectValue", "Door", cs, { Value = nil })
	local raveScript = new("Script", "RaveRig", club)
	w.game, w.ws, w.rig, w.music, w.life, w.sky, w.lp, w.club = game, ws, rig, music, life, sky, lp, club
	w.scripts = { ClubRig = cs, RaveRig = raveScript }
	w.analyzers = {}
	return w
end

-- a script's source run in world w as `name`, its handlers labelled with it
local function run(w, name: string, src: string)
	local s = w.scripts[name]
	local env = setmetatable({
		game = w.game, workspace = w.ws, script = s,
		require = function(m)
			return assert(data[m] and data[m].module, "require " .. tostring(m))
		end,
		Instance = {
			new = function(class)
				local o = new(class, class)
				if class == "AudioAnalyzer" then
					put(o, "RmsLevel", 0)
					table.insert(w.analyzers, o)
				end
				return o
			end,
		},
		Vector3 = Vector3, Color3 = { new = color }, NumberSequence = NumberSequence, ColorSequence = ColorSequence,
		RaycastParams = {
			new = function()
				return {}
			end,
		},
		Enum = enumProxy("Enum"),
		task = {
			defer = function(fn)
				table.insert(w.deferred, { fn = fn, writer = writer })
			end,
		},
		warn = function() end,
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	writer = name
	f()
	writer = "-"
end

-- the music's level at time t: a kick each beat at 120 BPM over a slow swell, the same in every run
local function level(t: number): number
	local kick = (t * 2) % 1 < 0.08 and 0.25 or 0
	return 0.08 + 0.06 * (1 + math.sin(t / 3)) + kick
end

-- plays world w for `seconds` at 60 frames a second from frame `from` (the music's TimePosition with it), the handlers
-- in their connection order (or reversed), then the deferred work; `each(frame)` runs before each frame if given
local DT = 1 / 60
local function play(w, from: number, frames: number, reversed: boolean?, each: ((number) -> ())?)
	for f = from, from + frames - 1 do
		frame = f
		w.time = f * DT
		put(w.music, "TimePosition", f * DT)
		for _, a in w.analyzers do
			put(a, "RmsLevel", level(f * DT))
		end
		if each then
			each(f)
		end
		local hs = w.rendered.handlers
		local n = #hs
		for k = 1, n do
			local h = hs[reversed and n + 1 - k or k]
			writer = h.writer
			h.fn(DT)
		end
		local queue = w.deferred
		w.deferred = {}
		for _, d in queue do
			writer = d.writer
			d.fn()
		end
		writer = "-"
	end
end

local FRAMES = 40 * 60

-- every write of a run: today's ClubRig alone, or the hooked ClubRig with RaveRig
local function writes(opts, scripts: { string }, reversed: boolean?)
	local w = world(opts)
	for _, name in scripts do
		-- today's ClubRig runs as the ClubRig script
		run(w, name == "Base" and "ClubRig" or name, name == "Base" and baseSrc or name == "ClubRig" and rigSrc or raveSrc)
	end
	log = {}
	play(w, 0, FRAMES, reversed)
	local out = log
	log = nil
	return out, w
end
-- today's ClubRig alone, under ClubRig's name, so its log lines read the same
local function baseWrites(opts)
	local w = world(opts)
	run(w, "ClubRig", baseSrc)
	log = {}
	play(w, 0, FRAMES)
	local out = log
	log = nil
	return out
end

local function sameLogs(a: { string }, b: { string }, what: string)
	for i = 1, math.max(#a, #b) do
		if a[i] ~= b[i] then
			error(what .. ": first difference at write " .. i .. ": '" .. tostring(a[i]) .. "' vs '" .. tostring(b[i])
				.. "'", 2)
		end
	end
end

test("the hook: ClubRig without its rave hook lines is today's ClubRig, byte for byte", function()
	local stripped = string.gsub(rigSrc, "\t%-%- %-%-%-%- rave hook %(begin%) %-%-%-%-\n.-\t%-%- %-%-%-%- rave hook %(end%) %-%-%-%-\n", "")
	local lines = {}
	for line in string.gmatch(stripped .. "\n", "(.-)\n") do
		if not string.find(line, "%-%- rave hook$") then
			table.insert(lines, line)
		end
	end
	local base = {}
	for line in string.gmatch(baseSrc .. "\n", "(.-)\n") do
		table.insert(base, line)
	end
	sameLogs(lines, base, "stripped ClubRig vs today's")
end)

test("Normal: club tracks write exactly what today's ClubRig writes, with RaveRig running", function()
	for _, opts in {
		{ track = TRACK_CLUB },
		{ track = TRACK_CLUB, tempo = 128 },
		{ track = TRACK_HARD, calm = true },
		{ track = TRACK_CLUB, event = true, calm = true },
	} do
		local what = (opts.track or "-") .. (opts.tempo and " tempo" or "") .. (opts.event and " event" or "")
			.. (opts.calm and " calm" or "")
		local base = baseWrites(opts)
		truthy(#base > 0, "the base wrote nothing")
		sameLogs(writes(opts, { "ClubRig", "RaveRig" }), base, what)
		sameLogs(writes(opts, { "ClubRig", "RaveRig" }, true), base, what .. ", handlers reversed")
	end
end)

-- per frame, the properties each writer set (attributes aside)
local function byFrame(lines: { string })
	local frames = {}
	for _, line in lines do
		local f, who, target = string.match(line, "^(%d+) (%S+) ([^=]+)=")
		if not string.find(target, "@") then
			frames[f] = frames[f] or {}
			frames[f][target] = frames[f][target] or {}
			frames[f][target][who] = true
		end
	end
	return frames
end

test("Rave with the hook: RaveRig drives the lasers and the loop once ClubRig yields; never both in a frame", function()
	for _, reversed in { false, true } do
		for _, opts in { { track = TRACK_HARD }, { track = TRACK_HARD, tempo = 120 }, { track = TRACK_CLUB, event = true } } do
			local lines, w = writes(opts, { "ClubRig", "RaveRig" }, reversed)
			local raveLoop, raveBeam = 0, 0
			for f, targets in byFrame(lines) do
				for target, who in targets do
					truthy(not (who.ClubRig and who.RaveRig), "frame " .. f .. ": both wrote " .. target)
					if who.RaveRig and string.find(target, "Halo") then
						raveLoop += 1
					elseif who.RaveRig and string.find(target, "Beam") then
						raveBeam += 1
					end
					if who.ClubRig and tonumber(f) > 2 * 60 then
						truthy(not string.find(target, "Ring_") and not string.find(target, "Corona")
							and not string.find(target, "Lasers"), "ClubRig wrote " .. target .. " in frame " .. f)
					end
				end
			end
			truthy(raveLoop > 0 and raveBeam > 0, "RaveRig drove the loop " .. raveLoop .. ", beams " .. raveBeam)
			truthy(data[w.rig].attrs[CLIENT.Rave_Yield] == true, "ClubRig yields")
		end
	end
end)

test("Rave with the hook: the strobes flash on the beats after a drop, never faster than FlashMaxRate", function()
	local function flashes(lines, prefix)
		local starts, lit = {}, {}
		for _, line in lines do
			local f, v = string.match(line, "^(%d+) %S+ " .. prefix .. "Strobe_1%.Lens%.SpotLight%.Brightness=(%S+)")
			if f then
				local on = tonumber(v) > 0
				if on and not lit.on then
					table.insert(starts, tonumber(f))
				end
				lit.on = on
			end
		end
		return starts
	end
	local prefix = "game%.Workspace%.Dalbit%.Building%.Eclipse%.Rig%.Strobes%."
	local base = flashes(baseWrites({ track = TRACK_HARD }), prefix)
	local rave = flashes(writes({ track = TRACK_HARD, tempo = 120 }, { "ClubRig", "RaveRig" }), prefix)
	truthy(#rave > #base, "flashes: rave " .. #rave .. ", today " .. #base)
	for k = 2, #rave do
		truthy((rave[k] - rave[k - 1]) * DT >= 1 / RIG_ATTRS.FlashMaxRate - 1e-9, "flashes at frames " .. rave[k - 1]
			.. " and " .. rave[k])
	end
end)

test("FlashBoost: the beat flashes RaveRig starts are brighter; a drop's own flashes and Normal's are not", function()
	local strobe = "game%.Workspace%.Dalbit%.Building%.Eclipse%.Rig%.Strobes%.Strobe_1%.Lens%.SpotLight%.Brightness=(%S+)"
	local base = RIG_ATTRS.StrobeBrightness
	local boost = CLIENT.Rave_Rave_FlashBoost
	-- the test map's first drop is at 4 s: ClubRig's own drop flashes run DropTime from it, RaveRig's beat flashes on
	-- through FlashBeats beats at the 120 BPM grid
	local ownTo = (4 + RIG_ATTRS.DropTime) * 60
	local raveTo = (4 + CLIENT.Rave_Rave_FlashBeats * 60 / 120) * 60
	local own, rave = 0, 0
	for _, line in writes({ track = TRACK_HARD, tempo = 120 }, { "ClubRig", "RaveRig" }) do
		local f, v = string.match(line, "^(%d+) %S+ " .. strobe)
		f, v = tonumber(f), tonumber(v)
		if f and v > 0 and f >= 4 * 60 then
			if f < ownTo then
				near(v, base, "a drop's own flash at frame " .. f)
				own += 1
			elseif f < raveTo then
				near(v, base * boost, "a beat flash at frame " .. f)
				rave += 1
			end
		end
	end
	truthy(own > 0 and rave > 0, "flash frames: own " .. own .. ", rave " .. rave)
	-- at Normal every flash stays at the strobes' own brightness
	for _, line in baseWrites({ track = TRACK_CLUB }) do
		local v = tonumber(string.match(line, strobe))
		truthy(not v or v == 0 or v == base, "Normal flash " .. tostring(v))
	end
end)

test("no hook: RaveRig writes the lasers and the loop after today's ClubRig each frame, past HookWait", function()
	for _, reversed in { false, true } do
		local lines = writes({ track = TRACK_HARD }, { "Base", "RaveRig" }, reversed)
		-- the last writer of each loop and beam property in each frame past HookWait is RaveRig
		local last = {}
		for _, line in lines do
			local f, who, target = string.match(line, "^(%d+) (%S+) ([^=]+)=")
			if not string.find(target, "@") and (string.find(target, "Halo") or string.find(target, "Corona")) then
				last[f .. " " .. target] = who
			end
		end
		local after = math.ceil(CLIENT.Rave_HookWait / DT) + 2
		local raveLast = 0
		for key, who in last do
			if tonumber(string.match(key, "^%d+")) > after then
				truthy(who == "RaveRig", key .. " last written by " .. who)
				raveLast += 1
			end
		end
		truthy(raveLast > 0, "RaveRig wrote the loop")
	end
end)

test("back to Normal: the beams get their built widths and ClubRig takes the lasers and loop again", function()
	local w = world({ track = TRACK_HARD })
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	play(w, 0, 10 * 60)
	-- the next track is a club track
	data[w.music].attrs.Track = TRACK_CLUB
	log = {}
	play(w, 10 * 60, 10 * 60)
	local lines = log
	log = nil
	local clubLoop = false
	for _, line in lines do
		local f, who, target = string.match(line, "^(%d+) (%S+) ([^=]+)=")
		if who == "RaveRig" and tonumber(f) > 10 * 60 then
			truthy(string.find(target, "@") ~= nil, "RaveRig wrote " .. target .. " in frame " .. f)
		end
		clubLoop = clubLoop or (who == "ClubRig" and string.find(target, "Ring_") ~= nil)
	end
	truthy(clubLoop, "ClubRig lit the loop again")
	for _, l in w.rig.Lasers:GetChildren() do
		for _, b in l.Lens:GetChildren() do
			if b.ClassName == "Beam" then
				truthy(b.Width0 == 0.05 and b.Width1 == 0.05, "beam width " .. b.Width0)
			end
		end
	end
	truthy(data[w.rig].attrs[CLIENT.Rave_Own] == false, "RaveRig stopped asking")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
