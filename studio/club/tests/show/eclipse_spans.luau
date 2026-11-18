--!strict
-- The lasers' aim spans on the live input path (brief 55 items 5, 12, 21, 28, 29, 30 and 31): each venue's engine record
-- as the game builds it (LaserVenueInput.eclipse on the real Plan and Kit, the record EclipseRoom's LaserHost runs;
-- LaserVenueInput.stadium on the real SeoulShowPlan and Kit), every track of the venue's lists (TrackData) compiled on
-- it, each sampled a step of Kit's fast chase step (Kit.LaserEngine.Score.ChaseStep.Fast of a bar) apart from its first
-- downbeat to its end. One check per venue and aim class (ECLIPSE's Booth, Sheet and Stack; the stadium's Towers classes
-- and its Centre deck): no beam the engine draws lit is refused by its laser's aim span on any side (items 30 and 31:
-- the shapes hold a target to its window's nearest edge, Low, High and Pan, so LaserDraw.aim never refuses one), and
-- per venue no beam is left dark because its target can't keep both the clearance and its window (item 31: a stadium
-- deck target no height holds moves along its line to where its window's edge meets the ring rig's underside;
-- LaserField.Reason's warnings, counted every time), and per venue no frame of any track is a dark stretch: a layer
-- whose shape lights no beam with no earlier shape that does (LaserFrame.Reason.Dark, counted every time; brief 55's
-- "no dark stretches", none allowed), but for a room shape's own dark by design (brief 76 item 14: the shockwave past
-- its opening, the strobe lattice between flashes; designedDark). The failures they catch: a drawn beam outside its window, which stays dark and
-- warns "a drawn beam's target is outside its laser's aim span" in game (seen on ECLIPSE's Stacks and Walls and the
-- stadium's Centre deck); and a layer whose lit lasers can't draw its shape at a track's opening, so the venue goes
-- dark (seen on StadiumDreamySynthHouse's opening halo, a Centre deck laser behind its halo point). Each class's
-- INFO lines give its lowest and highest drawn elevation beside Kit's window and the lasers and shapes refused, under
-- Low and otherwise (above High or past the pan); each venue's INFO line names the tracks and shapes that went dark.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/eclipse_spans.luau kit studio/npc/tests/kit.luau
-- It prints INFO lines per class, one line per check and the totals; it exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local LaserAimWorld = require("../../client/Show/Laser/LaserAimWorld")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserFrame = require("../../client/Show/Laser/LaserFrame")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local RigTypes = require("../../client/RigTypes")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local TrackData = require("../../client/Show/TrackData")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type Span = LaserAimWorld.Span
type Tally = {
	lit: number,
	under: number,
	other: number,
	low: number,
	high: number,
	underIds: { [string]: boolean },
	otherIds: { [string]: boolean },
}
-- a Kit.ShowVenues entry's fields read here
type KitVenue = { Id: string, Lists: { Club: string, Hard: string } }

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

-- each warning once (the game's ClubWarn says each reason once per detail); every clearance dark counted (put's and
-- putPair's reasons) and every dark stretch frame (LaserFrame's), the latter by track and shape, reset per venue
local warned: { [string]: boolean } = {}
local darks, stretches = 0, 0
-- the shapes LaserFrame warned dark in the frame being evaluated, judged after it (designedDark)
local darkShapes: { string } = {}
local stretchIds: { [string]: boolean } = {}
local trackKey = ""
local function warn(reason: string, detail: string?)
	if reason == LaserField.Reason.Dark or reason == LaserField.Reason.PairDark then
		darks += 1
	elseif reason == LaserFrame.Reason.Dark then
		table.insert(darkShapes, detail or "")
	end
	local line = `{reason} {detail or ""}`
	if not warned[line] then
		warned[line] = true
		print("INFO warned: " .. line)
	end
end

local names = Kit.LaserRigNames
local SNAP = Kit.LaserEngine.Shapes.Room.Snap

-- whether a room shape is dark by its own design at the frame (brief 76 item 14 and Kit.LaserEngine.Shapes.Room.Snap):
-- the shockwave past its OpenBeats into the bar (dark for the rest of the bar), the strobe lattice between its flashes
-- (on for Lattice.OnBeats at the start of every Lattice.EveryBeats). Only these are exempt from the dark-stretch count
local function designedDark(shape: string, frame: LaserField.Frame): boolean
	if shape == LaserNames.Shape.Shockwave then
		return frame.beat > SNAP.Shockwave.OpenBeats
	elseif shape == LaserNames.Shape.StrobeLattice then
		local into = math.floor(frame.bar) * frame.barBeats + frame.beat
		return into % SNAP.Lattice.EveryBeats >= SNAP.Lattice.OnBeats
	end
	return false
end

-- counts the frame's dark-stretch warnings but those its shapes' design makes (designedDark)
local function judgeDark(frame: LaserField.Frame)
	for _, shape in darkShapes do
		if not designedDark(shape, frame) then
			stretches += 1
			stretchIds[`{trackKey} {shape}`] = true
		end
	end
	table.clear(darkShapes)
end
local ctx: LaserEngine.Context = { beat = 0, songTime = 0, reduceMotion = false, force = nil }
local step = Kit.LaserEngine.Score.ChaseStep.Fast * Kit.LaserEngine.Sections.BarBeats

-- every track of the venue's lists with analysis, each once, in list order
local function tracksOf(venue: KitVenue): { string }
	local keys, seen = {}, {}
	for _, list in { Kit.Sound.Playlists[venue.Lists.Club], Kit.Sound.Party[venue.Lists.Hard] } do
		for _, key in list do
			if TrackData[key] ~= nil and not seen[key] then
				seen[key] = true
				table.insert(keys, key)
			end
		end
	end
	return keys
end

-- whether an aim dips under the span's Low: the span's own solve with no pan or High bound, so only the Low clamps
local function underLow(span: Span, from: RigTypes.Point, x: number, y: number, z: number): boolean
	local _, _, clamped =
		LaserAimWorld.solve({ centre = span.centre, pan = math.pi, low = span.low, high = math.huge }, from, x, y, z)
	return clamped
end

local function tally(t: Tally, span: Span, e: RigTypes.Emitter, x: number, y: number, z: number, shape: string)
	local p = e.position
	local elevation = math.deg(math.atan2(z - p.z, math.sqrt((x - p.x) ^ 2 + (y - p.y) ^ 2)))
	t.lit += 1
	t.low, t.high = math.min(t.low, elevation), math.max(t.high, elevation)
	local _, _, clamped = LaserAimWorld.solve(span, p, x, y, z)
	if not clamped then
		return
	end
	if underLow(span, p, x, y, z) then
		t.under += 1
		t.underIds[`{e.id} {shape}`] = true
	else
		t.other += 1
		t.otherIds[`{e.id} {shape}`] = true
	end
end

local function measure(rig: LaserEngine.Rig, engine: LaserEngine.Engine, tallies: { [string]: Tally })
	local layout = rig.layout
	for _, i in layout.order do
		local e = layout.emitters[i]
		local span = rig.spans[i]
		local layer = engine.owner[i]
		local shape = if layer ~= nil then layer.shape else "none"
		for _, b in layout.beams[i] do
			if b.lit and span ~= nil then
				tally(tallies[e.aim], span, e, b.x, b.y, b.z, shape)
			end
		end
	end
end

local function listOf(ids: { [string]: boolean }): string
	local out = {}
	for id in ids do
		table.insert(out, id)
	end
	table.sort(out)
	return table.concat(out, ", ")
end

local function run(label: string, input: LaserEngine.RigInput, venue: KitVenue & { Rig: RigTypes.KitRig })
	local made = LaserEngine.rig(input)
	assert(made.ok, "eclipse_spans: the engine declines " .. label)
	local rig = made.value
	local tallies: { [string]: Tally } = {}
	for _, aim in names.Aim do
		tallies[aim] =
			{ lit = 0, under = 0, other = 0, low = math.huge, high = -math.huge, underIds = {}, otherIds = {} }
	end
	darks, stretches = 0, 0
	table.clear(stretchIds)
	local tracks = tracksOf(venue)
	check(#tracks > 0, `{label}: the venue's lists have tracks with analysis`)
	for _, key in tracks do
		trackKey = key
		local compileInput = LaserVenueInput.track(rig, TrackData[key], Kit)
		assert(compileInput ~= nil, "eclipse_spans: no beat map for " .. key)
		local outcome = LaserEngine.compile(compileInput)
		assert(outcome.ok, "eclipse_spans: the engine refuses " .. key)
		local engine = outcome.value
		local beat = engine.barStarts[1]
		while beat < engine.endBeat do
			ctx.beat = beat
			LaserEngine.evaluate(engine, ctx, nil)
			judgeDark(engine.frame)
			measure(rig, engine, tallies)
			beat += step
		end
	end
	for aim, t in tallies do
		local window = venue.Rig.Aims[aim]
		if window ~= nil and t.lit > 0 then
			print(
				`INFO {label} {aim}: {t.lit} lit beams over {#tracks} tracks; elevation `
					.. `{string.format("%.6f", t.low)} to {string.format("%.6f", t.high)}, Kit's window Low `
					.. `{if window.Low ~= nil then tostring(window.Low) else tostring(window.LowRule)} High {window.High}`
			)
			print(`INFO {label} {aim}: {t.other} refused above High or past the pan: {listOf(t.otherIds)}`)
			print(`INFO {label} {aim}: {t.under} refused under Low: {listOf(t.underIds)}`)
			check(
				t.under == 0 and t.other == 0,
				`{label} {aim}: no lit beam is outside its laser's window on any side (held to its edge)`
			)
		end
	end
	check(
		darks == 0,
		`{label}: no beam is left dark by the clearance against its window ({darks} warned; a deck target no height holds moves to the rig)`
	)
	print(`INFO {label}: {stretches} dark stretch frames: {listOf(stretchIds)}`)
	check(
		stretches == 0,
		`{label}: no frame is a dark stretch, a layer and every earlier shape lighting nothing ({stretches} warned over {#tracks} tracks)`
	)
end

local eclipse, stadium = Kit.ShowVenues.eclipse, Kit.ShowVenues.hanmadang
local eInput = LaserVenueInput.eclipse(Plan, Kit, eclipse.Id, warn)
assert(eInput ~= nil, "eclipse_spans: ECLIPSE's plan has no laser anchors")
run("ECLIPSE", eInput, eclipse)
run("stadium", LaserVenueInput.stadium(SeoulShowPlan, Kit, stadium.Id, warn), stadium)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`eclipse_spans: {failed} check(s) failed`)
end
