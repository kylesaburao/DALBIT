--!strict
-- ECLIPSE's lasers on the live input path (brief 55 items 5, 12, 21, 28 and 29): the engine's record as the game builds
-- it (LaserVenueInput.eclipse on the real Plan and Kit, the record EclipseRoom's LaserHost runs), every track of the
-- venue's lists (TrackData) compiled on it, each sampled a step of Kit's fast chase step (Kit.LaserEngine.Score
-- .ChaseStep.Fast of a bar) apart from its first downbeat to its end. One check per aim class (Booth, Sheet, Stack): every
-- beam the engine draws lit has its target inside its laser's aim span (LaserAimWorld.solve unclamped against the span
-- LaserVenueInput built from the class's Kit Rig.Aims window). The failure it catches: a drawn beam LaserDraw.aim
-- refuses, which stays dark and warns "a drawn beam's target is outside its laser's aim span" in game (the live
-- defect on main 67a2d173: Stacks1, Stacks2, Walls4, Walls5 and Walls6). The shape suites run the lasershapes fixture's
-- ECLIPSE geometry, not the real Plan's, and assert no clamp count, so they don't catch it. Each class's INFO line gives
-- its lowest and highest drawn elevation beside Kit's window, and the lasers and shapes that left it.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/eclipse_spans.luau kit studio/npc/tests/kit.luau
-- It prints one INFO line per class, one line per check and the totals; it exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local LaserAimWorld = require("../../client/Show/Laser/LaserAimWorld")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local TrackData = require("../../client/Show/TrackData")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type Tally = { lit: number, out: number, low: number, high: number, ids: { [string]: boolean } }

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

-- each warning once (the game's ClubWarn says each reason once per detail)
local warned: { [string]: boolean } = {}
local function warn(reason: string, detail: string?)
	local line = `{reason} {detail or ""}`
	if not warned[line] then
		warned[line] = true
		print("INFO warned: " .. line)
	end
end

local VENUE = Kit.ShowVenues.eclipse
local names = Kit.LaserRigNames
local input = LaserVenueInput.eclipse(Plan, Kit, VENUE.Id, warn)
assert(input ~= nil, "eclipse_spans: ECLIPSE's plan has no laser anchors")
local made = LaserEngine.rig(input)
assert(made.ok, "eclipse_spans: the engine declines ECLIPSE")
local rig = made.value

-- every track of the venue's lists with analysis, each once, in list order
local function tracksOf(): { string }
	local keys, seen = {}, {}
	for _, list in { Kit.Sound.Playlists[VENUE.Lists.Club], Kit.Sound.Party[VENUE.Lists.Hard] } do
		for _, key in list do
			if TrackData[key] ~= nil and not seen[key] then
				seen[key] = true
				table.insert(keys, key)
			end
		end
	end
	return keys
end

-- each aim class's tally, and the laser and shape of each refused beam
local tallies: { [string]: Tally } = {}
for _, aim in names.Aim do
	tallies[aim] = { lit = 0, out = 0, low = math.huge, high = -math.huge, ids = {} }
end

local function measure(engine: LaserEngine.Engine)
	local layout = rig.layout
	for _, i in layout.order do
		local e = layout.emitters[i]
		local span = rig.spans[i]
		local t = tallies[e.aim]
		for _, b in layout.beams[i] do
			if b.lit and span ~= nil then
				local p = e.position
				local _, _, clamped = LaserAimWorld.solve(span, p, b.x, b.y, b.z)
				local elevation = math.deg(math.atan2(b.z - p.z, math.sqrt((b.x - p.x) ^ 2 + (b.y - p.y) ^ 2)))
				t.lit += 1
				t.low, t.high = math.min(t.low, elevation), math.max(t.high, elevation)
				if clamped then
					t.out += 1
					local layer = engine.owner[i]
					t.ids[`{e.id} {if layer ~= nil then layer.shape else "?"}`] = true
				end
			end
		end
	end
end

local tracks = tracksOf()
check(#tracks > 0, "ECLIPSE's lists have tracks with analysis")
local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
local step = Kit.LaserEngine.Score.ChaseStep.Fast * Kit.LaserEngine.Sections.BarBeats
for _, key in tracks do
	local compileInput = LaserVenueInput.track(rig, TrackData[key], Kit)
	assert(compileInput ~= nil, "eclipse_spans: no beat map for " .. key)
	local outcome = LaserEngine.compile(compileInput)
	assert(outcome.ok, "eclipse_spans: the engine refuses " .. key)
	local engine = outcome.value
	local beat = engine.barStarts[1]
	while beat < engine.endBeat do
		ctx.beat = beat
		LaserEngine.evaluate(engine, ctx, nil)
		measure(engine)
		beat += step
	end
end

local rigAims = VENUE.Rig.Aims
for aim, t in tallies do
	local window = rigAims[aim]
	if window ~= nil and t.lit > 0 then
		local ids = {}
		for id in t.ids do
			table.insert(ids, id)
		end
		table.sort(ids)
		print(
			`INFO {aim}: {t.lit} lit beams over {#tracks} tracks, {t.out} outside the span; elevation `
				.. `{string.format("%.6f", t.low)} to {string.format("%.6f", t.high)}, Kit's window Low `
				.. `{if window.Low ~= nil then tostring(window.Low) else tostring(window.LowRule)} High {window.High}; `
				.. `refused: {table.concat(ids, ", ")}`
		)
		check(t.out == 0, `ECLIPSE {aim}: every lit beam's target is inside its laser's aim span`)
	end
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`eclipse_spans: {failed} check(s) failed`)
end
