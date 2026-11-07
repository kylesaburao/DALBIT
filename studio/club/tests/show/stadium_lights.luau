--!strict
-- Offline tests for the stadium's staff LIGHTS cues (brief 46 item 38): the receiver's decisions
-- (studio/club/client/StadiumLightsRules.luau) on ClubLightsRules' timing and the real Kit's values, and the server's routing
-- (studio/club/ClubLights.luau under the Seoul mock): every kind goes to the Configuration of the venue pressed in, ClubLife
-- with none. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/stadium_lights.luau kit studio/club/ClubLights.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ClubClientNames = require("../../client/ClubClientNames")
local ClubCues = require("../../client/ClubCues")
local ClubLightsConfig = require("../../client/ClubLightsConfig")
local ClubLightsNames = require("../../client/ClubLightsNames")
local ClubNames = require("../../client/ClubNames")
local ClubRave = require("../../client/ClubRave")
local RaveLasers = require("../../client/RaveLasers")
local RaveNames = require("../../client/RaveNames")
local RaveRigNames = require("../../client/RaveRigNames")
local Rules = require("../../client/StadiumLightsRules")
local RoomNames = require("../../client/Show/RoomNames")
local VenueAt = require("../../client/VenueAt")
local LifeNames = require("../../ClubLifeNames")
local Mock = require("../../../context/tests/seoul_mock")

local kitSrc: string, clubLightsSrc: string = ...
assert(clubLightsSrc ~= nil, "pass the sources the header lists")
local Kit: any = Mock.kit(kitSrc)
local K, A = ClubLightsNames.Kind, ClubLightsNames.Attr

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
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
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local VENUE = Kit.ShowVenues.hanmadang
local FLASH_GAP = 1 / VENUE.Show.Flash.MaxRate
local FLASH_ON = Kit.Detail.FLASH_ON
local TRACK = "TestTrack"
local LEAD, BPM, BAR = 0.5, 120, 4
local DROP = 40
local MARGIN = ClubLightsConfig.DropMargin
local AT = 1000 -- the cue's server time; the track stands at pos when now is AT + (pos - START)
local START = 10

-- a Configuration's attributes as a table, with the track's cue map and tempo
local function attrs(kind: string?, at: number?, untilAt: number?): { [string]: any }
	return {
		[A.Kind] = kind,
		[A.At] = at,
		[A.Until] = untilAt,
		[ClubLightsNames.Life.CueLead] = LEAD,
		[ClubClientNames.Config.BarBeats] = BAR,
		[RaveRigNames.Life.CueMapPrefix .. TRACK] = DROP .. " " .. ClubCues.KIND.drop,
		[RaveRigNames.Life.TempoPrefix .. TRACK] = BPM,
	}
end
local function reader(t: { [string]: any }): Rules.Read
	return function(name: string): unknown
		return t[name]
	end
end

local PROJECTORS = {
	{ id = "L1", rayCount = 5, coordinate = 0, side = -1 },
	{ id = "L2", rayCount = 5, coordinate = 0.5, side = 1 },
	{ id = "L3", rayCount = 3, coordinate = 1, side = 1 },
}
local warned: { string } = {}
local function new(over: { [string]: any }?): Rules.State
	local values: any = {
		flashGap = FLASH_GAP,
		flashOn = FLASH_ON,
		beat = VENUE.Rave.NominalBeat,
		params = ClubRave.params(Kit.ClubLife.Client),
		projectors = PROJECTORS,
		warn = function(reason: string, _: string?)
			table.insert(warned, reason)
		end,
	}
	if over ~= nil then
		for key, value in over do
			values[key] = if value == "none" then nil else value
		end
	end
	return Rules.new(values)
end
-- a state with kind pressed at AT, its Until as ClubLights writes it, and its reader
local function pressed(kind: string, over: { [string]: any }?): (Rules.State, Rules.Read)
	local s = new(over)
	local read = reader(attrs(kind, AT, AT + ClubLightsConfig.Span[kind]))
	Rules.read(s, read)
	return s, read
end
local function stepAt(s: Rules.State, read: Rules.Read, now: number, calm: boolean?): (Rules.Over?, string?)
	return Rules.step(s, TRACK, START + (now - AT), calm == true, now, read)
end

test("no cue shows nothing and runs nothing, and AUTO's cleared cue ends what ran", function()
	local s = new()
	local read = reader(attrs(nil, nil, nil))
	Rules.read(s, read)
	local over, kind = stepAt(s, read, AT)
	eq(over, nil, "nothing on top")
	eq(kind, nil, "nothing running")
	local running, runRead = pressed(K.Strobe)
	local _, was = stepAt(running, runRead, AT)
	eq(was, K.Strobe, "the cue runs")
	Rules.read(running, read)
	local after, gone = stepAt(running, read, AT + 1)
	eq(after, nil, "AUTO: nothing on top")
	eq(gone, nil, "AUTO: nothing running")
end)

test("attributes of the wrong type are no cue", function()
	local s = new()
	Rules.read(s, reader({ [A.Kind] = 7, [A.At] = "x", [A.Until] = true }))
	eq(s.published.kind, nil, "kind")
	eq(s.published.at, nil, "at")
	eq(s.published.untilAt, nil, "until")
end)

test("BLACKOUT DROP: dark from its At until the next drop's lead, then everything back at once", function()
	local s, read = pressed(K.Blackout)
	local handBack = AT + (DROP - LEAD - MARGIN - START)
	local over, kind = stepAt(s, read, AT)
	assert(over ~= nil and over.dark and over.lit == false and over.lasers == nil, "dark, with the strips")
	assert(not over.hold, "BLACKOUT DROP holds nothing")
	eq(kind, K.Blackout, "running")
	over = stepAt(s, read, handBack - 0.01)
	assert(over ~= nil and over.dark, "dark to just before the lead")
	local back, ended = stepAt(s, read, handBack + 0.01)
	eq(back, nil, "all back in one frame")
	eq(ended, nil, "over")
	back = stepAt(s, read, handBack + 5)
	eq(back, nil, "once handed back it stays handed back")
end)

test("BLACKOUT DROP gives up at its Until with no drop ahead, or no Configuration values", function()
	local t = attrs(K.Blackout, AT, AT + ClubLightsConfig.Span[K.Blackout])
	t[RaveRigNames.Life.CueMapPrefix .. TRACK] = nil
	local s = new()
	local read = reader(t)
	Rules.read(s, read)
	local over = stepAt(s, read, AT + ClubLightsConfig.Span[K.Blackout] - 0.01)
	assert(over ~= nil and over.dark, "dark to its give-up")
	over = stepAt(s, read, AT + ClubLightsConfig.Span[K.Blackout])
	eq(over, nil, "back at its Until")

	table.clear(warned)
	t[ClubLightsNames.Life.CueLead] = nil
	local bare = new()
	Rules.read(bare, read)
	over = stepAt(bare, read, AT + 1)
	assert(over ~= nil and over.dark, "no values: still dark")
	assert(#warned >= 1, "no values warns")
	over = stepAt(bare, read, AT + ClubLightsConfig.Span[K.Blackout])
	eq(over, nil, "no values: back at its Until")
end)

test("a client arriving mid-cue takes it on its next frame", function()
	local s, read = pressed(K.Blackout)
	local over = stepAt(s, read, AT + 5)
	assert(over ~= nil and over.dark, "a late BLACKOUT DROP is dark")
	s, read = pressed(K.Strobe)
	local _, kind = stepAt(s, read, AT + 2)
	eq(kind, K.Strobe, "a late STROBE BURST runs")
	local late
	s, read = pressed(K.Sweep)
	late, kind = stepAt(s, read, AT + 3)
	assert(late ~= nil and late.lasers ~= nil, "a late LASER SWEEP sweeps")
	eq(kind, K.Sweep, "a late LASER SWEEP runs")
end)

-- the flashes (rising edges) a strobe shows stepped every dt, and how many frames were lit
local function flashes(dt: number): (number, number)
	local s, read = pressed(K.Strobe)
	local count, litFrames, was = 0, 0, false
	local now = AT
	while now < AT + ClubLightsConfig.Span[K.Strobe] do
		local over = stepAt(s, read, now)
		assert(over ~= nil and not over.dark and over.lasers == nil, "only the strips")
		assert(over.hold, "the heads, cones and lasers held for the whole burst")
		local lit = over.lit == true
		if lit and not was then
			count += 1
		end
		litFrames += if lit then 1 else 0
		was = lit
		now += dt
	end
	return count, litFrames
end

-- the frames a STROBE BURST is stepped on: a frame time, or a repeating list of them
local SIXTIETH = 1 / 60
local UNEVEN: { { number } } = {
	{ SIXTIETH, SIXTIETH, 4 * SIXTIETH },
	{ SIXTIETH, 5 * SIXTIETH },
	{ SIXTIETH, SIXTIETH, SIXTIETH, 5 * SIXTIETH },
	{
		SIXTIETH,
		2 * SIXTIETH,
		SIXTIETH,
		3 * SIXTIETH,
		2 * SIXTIETH,
		2 * SIXTIETH,
		4 * SIXTIETH,
		SIXTIETH,
		3 * SIXTIETH,
	},
}

-- the rises of lit a STROBE BURST shows on the repeating frame times, its first frame phase after At, how many frames it took,
-- and each rise's flash gap period held to one flash
local function burstRises(frames: { number }, phase: number): (number, number)
	local s, read = pressed(K.Strobe)
	local seen: { [number]: boolean } = {}
	local rises, was, count, k = 0, false, 0, 1
	local now = AT + phase
	while now < AT + ClubLightsConfig.Span[K.Strobe] do
		local over = stepAt(s, read, now)
		assert(over ~= nil and over.hold, "the burst runs")
		local lit = over.lit == true
		if lit and not was then
			rises += 1
			local period = math.floor((now - AT) / FLASH_GAP)
			assert(seen[period] == nil, "two flashes in period " .. period)
			seen[period] = true
		end
		was = lit
		count += 1
		now += frames[k]
		k = k % #frames + 1
	end
	return rises, count
end

test(
	"STROBE BURST: one flash a period at the cap, at any frame rate that leaves a dark frame, uneven frames too",
	function()
		local want = VENUE.Show.Flash.MaxRate * ClubLightsConfig.Span[K.Strobe]
		local sets: { { number } } = table.clone(UNEVEN)
		for _, dt in { 1 / 60, 1 / 30, 1 / 24 } do
			table.insert(sets, { dt })
		end
		for i, frames in sets do
			for _, phase in { 0, SIXTIETH / 2 } do
				local rises = burstRises(frames, phase)
				print(string.format("      burst, frames %d, phase %.3f: %d flashes of %d", i, phase, rises, want))
				assert(math.abs(rises - want) <= 1, "set " .. i .. ": " .. rises .. " flashes")
			end
		end
	end
)

test("STROBE BURST: frames too long for a dark frame between flashes flash every other frame, under the cap", function()
	local want = VENUE.Show.Flash.MaxRate * ClubLightsConfig.Span[K.Strobe]
	local dt = 1 / 15
	assert(
		dt > FLASH_GAP - FLASH_ON and dt > FLASH_GAP / 2,
		"a frame this long has no room for a dark frame in each period"
	)
	local rises, count = burstRises({ dt }, 0)
	print(string.format("      burst at 15: %d flashes in %d frames", rises, count))
	assert(math.abs(rises - count / 2) <= 1, rises .. " flashes in " .. count .. " frames")
	assert(rises <= want, rises .. " flashes")
end)

test("STROBE BURST: a new press starts its own periods, and reduce motion's held steady hands back a flash", function()
	local s, read = pressed(K.Strobe)
	local first = stepAt(s, read, AT)
	assert(first ~= nil and first.lit == true, "the press's first frame lights")
	local later = AT + 1
	local attrsLater = reader(attrs(K.Strobe, later, later + ClubLightsConfig.Span[K.Strobe]))
	Rules.read(s, attrsLater)
	local again = stepAt(s, attrsLater, later)
	assert(again ~= nil and again.lit == true, "the new press's first frame lights")
	local held = stepAt(s, attrsLater, later + FLASH_GAP / 2 + FLASH_ON / 2, true)
	assert(held ~= nil and held.lit == true, "held under reduce motion")
	local back = stepAt(s, attrsLater, later + FLASH_GAP / 2 + FLASH_ON, false)
	assert(back ~= nil and back.lit == true, "flashing again")
end)

test("STROBE BURST: the strips flash within the cap for its span, then stop", function()
	local cap = VENUE.Show.Flash.MaxRate
	eq(cap, Kit.Detail.FLASH_CAP_RATE, "the venue's cap is ClubRig's")
	local span = ClubLightsConfig.Span[K.Strobe]
	for _, dt in { 1 / 240, 1 / 60, 1 / 30 } do
		local count, litFrames = flashes(dt)
		assert(count <= cap * span, "at most the cap: " .. count)
		assert(count >= cap * span - 1, "at the cap: " .. count)
		assert(litFrames > 0, "lit frames")
	end
	local s, read = pressed(K.Strobe)
	local over, kind = stepAt(s, read, AT + span)
	eq(over, nil, "nothing at its Until")
	eq(kind, nil, "over at its Until")
end)

test("STROBE BURST under reduce motion: steady, no flash", function()
	local s, read = pressed(K.Strobe)
	local now = AT
	while now < AT + ClubLightsConfig.Span[K.Strobe] do
		local over, kind = stepAt(s, read, now, true)
		assert(over ~= nil and over.lit == true and over.hold, "held lit, the heads and lasers held")
		eq(kind, K.Strobe, "running")
		now += 1 / 60
	end
end)

test("LASER SWEEP: every laser lit, in unison, as ECLIPSE's lasers in unison at the Rave level", function()
	local s, read = pressed(K.Sweep)
	local P = assert(ClubRave.params(Kit.ClubLife.Client))
	local moved = false
	local lastX: number? = nil
	for i = 0, 40 do
		local now = AT + i * 0.1
		local over, kind = stepAt(s, read, now)
		assert(over ~= nil and not over.dark and over.lit == nil and not over.hold, "only the lasers")
		eq(kind, K.Sweep, "running")
		local list = assert(over.lasers, "frames")
		eq(#list, #PROJECTORS, "one frame per projector")
		-- ECLIPSE's own: a unison state on the same beat
		local b = (START + (now - AT)) * BPM / 60
		local phrase = math.floor(b / P.PhraseBeats)
		local ref: any = {
			unison = true,
			allRed = false,
			lsection = RaveNames.MAIN,
			lbuildProgress = 0,
			L = P.levels[RaveNames.RAVE],
			b = b,
			phrase = phrase,
			dir = if phrase % 2 == 0 then 1 else -1,
		}
		for j, f in list do
			eq(f.projectorId, PROJECTORS[j].id, "the projector's id")
			eq(f.width, 1, "as built width")
			eq(f.brightness, 1, "as built brightness")
			local n = PROJECTORS[j].rayCount
			eq(#f.rays, n, "its rays")
			RaveLasers.lasers(ref, P, n)
			for k, ray in f.rays do
				local level, yaw, tilt, accent = RaveLasers.beam(ref, 1, k, n)
				eq(level, 1, "ECLIPSE's unison lights every beam")
				eq(ray.intensity, 1, "lit")
				eq(ray.valid, true, "valid")
				eq(ray.x, yaw, "ECLIPSE's swing")
				eq(ray.y, tilt, "ECLIPSE's tilt")
				eq(ray.role, if accent then RoomNames.ColourRole.Accent else RoomNames.ColourRole.Base, "colour")
			end
		end
		-- the same ray count: the same rays
		eq(list[1].rays, list[2].rays, "one swing for every laser of a ray count")
		local x = list[1].rays[1].x
		moved = moved or (lastX ~= nil and x ~= lastX)
		lastX = x
	end
	assert(moved, "it sweeps")
end)

test("LASER SWEEP's length: 8 bars at the track's tempo, its span with none", function()
	local s, read = pressed(K.Sweep)
	local ends = AT + ClubLightsConfig.SweepBars * BAR * 60 / BPM
	local over, kind = stepAt(s, read, ends - 0.01)
	assert(over ~= nil and over.lasers ~= nil, "sweeping")
	eq(kind, K.Sweep, "to its bars' end")
	over, kind = stepAt(s, read, ends)
	eq(over, nil, "over after its bars")
	eq(kind, nil, "over after its bars")

	local t = attrs(K.Sweep, AT, AT + ClubLightsConfig.Span[K.Sweep])
	t[RaveRigNames.Life.TempoPrefix .. TRACK] = nil
	local noTempo = new()
	local noRead = reader(t)
	Rules.read(noTempo, noRead)
	over = stepAt(noTempo, noRead, AT + ClubLightsConfig.Span[K.Sweep] - 0.01)
	assert(over ~= nil and over.lasers ~= nil, "sweeps its span on the nominal beat")
	over = stepAt(noTempo, noRead, AT + ClubLightsConfig.Span[K.Sweep])
	eq(over, nil, "over at its span")
end)

test("LASER SWEEP under reduce motion: nothing on top, still running", function()
	local s, read = pressed(K.Sweep)
	local over, kind = stepAt(s, read, AT + 1, true)
	eq(over, nil, "nothing")
	eq(kind, K.Sweep, "running, as ECLIPSE's")
end)

test("LASER SWEEP with no rave values or no projectors warns and shows nothing", function()
	table.clear(warned)
	local s, read = pressed(K.Sweep, { params = "none" })
	local over, kind = stepAt(s, read, AT + 1)
	eq(over, nil, "no params")
	eq(kind, K.Sweep, "running")
	assert(#warned >= 1, "warned")
	table.clear(warned)
	s, read = pressed(K.Sweep, { projectors = "none" })
	over = stepAt(s, read, AT + 1)
	eq(over, nil, "no projectors")
	assert(#warned >= 1, "warned")
end)

-- ---------------------------------------------------------------- ClubLights.request's routing, under the mock
local function withFind(inst: any): any
	rawset(inst, "WaitForChild", function(self: any, name: string): any
		return assert(self:FindFirstChild(name), name)
	end)
	return inst
end
local function child(parent: any, name: string, class: string): any
	local inst = withFind(Mock.new(class))
	inst.Name = name
	inst.Parent = parent
	return inst
end
local M = LifeNames.Module
local replicated = child(Mock.game, "ReplicatedStorage", "ReplicatedStorage")
withFind(Mock.ServerStorage)
local shared = child(replicated, M.DalbitClub, "Folder")
local build = child(Mock.ServerStorage, M.DalbitBuild, "Folder")
local modules: { [any]: any } = {
	ClubLifeNames = LifeNames,
	[child(shared, M.ClubNames, "ModuleScript")] = ClubNames,
	[child(shared, M.ClubLightsNames, "ModuleScript")] = ClubLightsNames,
	[child(shared, M.ClubLightsConfig, "ModuleScript")] = ClubLightsConfig,
	[child(shared, ClubLightsNames.Module.VenueAt, "ModuleScript")] = VenueAt,
	[child(shared, ClubLightsNames.Module.VenuePlans, "ModuleScript")] = {},
	[child(shared, ClubLightsNames.Module.ClubClientNames, "ModuleScript")] = ClubClientNames,
	[child(build, M.Kit, "ModuleScript")] = Kit,
}
local NOW = 5000
rawset(Mock.workspace, "GetServerTimeNow", function(): number
	return NOW
end)
local ClubLights: any = Mock.load(clubLightsSrc, "ClubLights", modules :: any)
local clubLife = child(replicated, ClubNames.Inst.ClubLife, "Configuration")
local stadium = child(replicated, VENUE.Names.Config, "Configuration")

test("a press in the stadium stamps its Configuration, anywhere else ClubLife, every kind", function()
	for _, kind in { K.Blackout, K.Strobe, K.Sweep } do
		for _, life in { clubLife, stadium } do
			life:SetAttribute(A.Kind, nil)
			life:SetAttribute(A.At, nil)
			life:SetAttribute(A.Until, nil)
		end
		eq(ClubLights.request(kind, VENUE.Id), true, "stadium press")
		eq(stadium:GetAttribute(A.Kind), kind, "stadium's kind")
		eq(stadium:GetAttribute(A.At), NOW, "stadium's At")
		eq(stadium:GetAttribute(A.Until), NOW + ClubLightsConfig.Span[kind], "stadium's Until")
		eq(clubLife:GetAttribute(A.Kind), nil, "ClubLife untouched by a stadium press")

		eq(ClubLights.request(kind, nil), true, "a press outside both")
		eq(clubLife:GetAttribute(A.Kind), kind, "ClubLife's kind")
		stadium:SetAttribute(A.Kind, nil)
		clubLife:SetAttribute(A.Kind, nil)
		eq(ClubLights.request(kind, Kit.ShowVenues.eclipse.Id), true, "a press in ECLIPSE")
		eq(clubLife:GetAttribute(A.Kind), kind, "ECLIPSE's is ClubLife")
		eq(stadium:GetAttribute(A.Kind), nil, "the stadium untouched by ECLIPSE's press")
	end
end)

test("AUTO clears only the venue pressed in; a stadium's channels keep their own stamps", function()
	ClubLights.request(K.Strobe, VENUE.Id)
	ClubLights.request(K.Strobe, nil)
	eq(ClubLights.request(K.Auto, VENUE.Id), true, "AUTO")
	eq(stadium:GetAttribute(A.Kind), nil, "the stadium's kind cleared")
	eq(stadium:GetAttribute(A.At), nil, "the stadium's At cleared")
	eq(stadium:GetAttribute(A.Until), nil, "the stadium's Until cleared")
	eq(clubLife:GetAttribute(A.Kind), K.Strobe, "ClubLife's goes on")
	ClubLights.request(K.Auto, nil)
	eq(clubLife:GetAttribute(A.Kind), nil, "ClubLife's cleared by a press outside")

	ClubLights.request(K.Sweep, VENUE.Id)
	eq(ClubLights.request(K.Confetti, VENUE.Id), true, "CONFETTI")
	eq(stadium:GetAttribute(A.ConfettiAt), NOW, "its own channel")
	eq(stadium:GetAttribute(A.Kind), K.Sweep, "the running cue goes on")
	eq(ClubLights.request("Disco", VENUE.Id), false, "not a kind")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, "; "))
end
