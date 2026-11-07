--!strict
-- LaserSelect: which emitters throw each shape on a venue (brief 51 items 1, 6, 64 and 79), prepared once per venue
-- before any track compiles. For every shape at its level (LaserNames.LevelOf's, and the venue sweep of item 39), each live
-- emitter is tried on Tuning.Select's frames: every meeting point hop (item 35), per hop Turns turn phases, Progress
-- places through a shape's length, Beats places in a beat (on a hit and off it) and no energy and full. An emitter takes
-- the shape when at least Select.PassShare of the beams it lights over those frames pass LaserDraw.aim (inside its
-- span; its ray to its first hit an intended surface, clear of the crowd and the band); the frame leaves the rest dark,
-- warned, since LaserFrame checks every lit beam. Mirror partners take a shape together or not at all (item 6's
-- default: a pair is never half drawn); a failed emitter and its partner stop being drawn for the rest of the shape's
-- frames. A shape whose geometry depends on who draws it (the roof shapes number their
-- spokes round the drawing lasers) is tried again on the emitters that passed, until the set holds (at most
-- SETTLE_ROUNDS rounds; the last round's set is kept, warned when it still moved). A shape no emitter throws has an empty
-- pick; the plan falls back from it (LaserPlan).
--
-- API:
--   LaserSelect.prepare(input) -> Outcome<Rig>   the prepared venue (LaserDraw.Rig); Reason.InvalidInput when the venue
--                                                has no beam cap in Tuning.BeamCap or the spans don't match the emitters;
--                                                Reason.Infeasible, warned, when no live emitter throws any shape (item
--                                                83: ECLIPSE's stacks alone): the engine declines the venue, which keeps
--                                                its own looks until a set that throws goes Live
--   LaserSelect.job(input) -> Job                the same preparation spread over calls: each job.step() tries
--                                                Tuning.Select.StepFrames sampled frames and returns nil until the
--                                                outcome is ready, then the outcome on every call (a runtime glue
--                                                steps it once a frame; nothing here yields to Roblox)
--   LaserSelect.candidates() -> { { level: Level, shape: Shape } }   every shape tried, in a fixed order
-- Pure: no Roblox API, no Kit, no random source; the rig, its spans and ray obstacles, and Kit's tuning are passed in.
-- Allocation: prepare builds the rig; it runs once per venue. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserSelect. Mirror of studio/club/client/Show/Laser/LaserSelect.luau.
-- Test: studio/club/tests/show/laser_engine.luau.
local LaserAimWorld = require("./LaserAimWorld")
local LaserDraw = require("./LaserDraw")
local LaserField = require("./LaserField")
local LaserNames = require("./LaserNames")
local LaserRay = require("./LaserRay")
local LaserVenueShapes = require("./LaserVenueShapes")
local RigTypes = require("../../RigTypes")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Layout = LaserField.Layout
type Frame = LaserField.Frame
type Level = LaserNames.Level
type Shape = LaserNames.Shape
type Pick = LaserDraw.Pick

export type Input = {
	venue: string,
	emitters: { RigTypes.Emitter },
	anchors: RigTypes.Anchors,
	rig: RigTypes.KitRig,
	names: RigTypes.KitNames,
	-- each emitter's span by its index (LaserAimWorld.spans); windows without a Low are opened here (LaserDraw)
	spans: { LaserAimWorld.Span? },
	rays: LaserRay.Set,
	shapes: LaserField.Tuning,
	tuning: LaserDraw.Tuning,
	-- Kit.LaserEngine.Score.ShapeBars.Default: the length a shape is tried over
	shapeBars: number,
	barBeats: number,
	warn: LaserField.Warn,
}
export type Candidate = { level: Level, shape: Shape }
-- a preparation spread over frames: step runs Select.StepFrames sampled frames and returns the outcome once done
export type Job = { step: () -> ShowTypes.Outcome<LaserDraw.Rig>? }

local LEVEL = LaserNames.Level
-- rounds a shape whose geometry depends on its drawers is tried again on the ones that passed
local SETTLE_ROUNDS = 3

local LaserSelect = {}

-- every menu shape at its level, and the venue sweep (item 39), in key order
local CANDIDATES: { Candidate } = {}
for shape: Shape, level: Level in LaserNames.LevelOf do
	table.insert(CANDIDATES, table.freeze({ level = level, shape = shape }))
end
table.insert(CANDIDATES, table.freeze({ level = LEVEL.Venue, shape = LaserNames.Shape.Sweep }))
table.sort(CANDIDATES, function(a: Candidate, b: Candidate): boolean
	return LaserDraw.key(a.level, a.shape) < LaserDraw.key(b.level, b.shape)
end)
table.freeze(CANDIDATES)

function LaserSelect.candidates(): { Candidate }
	return CANDIDATES
end

-- the frames an emitter is tried on (the header)
local function frames(input: Input, layout: Layout): { Frame }
	local s, t = input.tuning.Select, input.shapes
	local length = input.shapeBars
	local out: { Frame } = {}
	for hop = 0, t.Meet.Spots + 1 do
		local x, y, z = LaserField.meetPoint(layout.anchors, t, hop, layout.meetZ)
		for p = 0, s.Progress - 1 do
			local progress = if s.Progress > 1 then p / (s.Progress - 1) else 0
			for k = 0, s.Turns - 1 do
				for b = 0, s.Beats - 1 do
					for _, energy in { 0, 1 } do
						table.insert(out, {
							bar = progress * (length - t.TurnBars.Drop) + t.TurnBars.Drop * k / s.Turns,
							length = length,
							beat = b / s.Beats,
							barBeats = input.barBeats,
							turnBars = t.TurnBars.Drop,
							chaseStep = 1 / (s.Turns * input.barBeats),
							meet = { x = x, y = y, z = z },
							energy = energy,
						})
					end
				end
			end
		end
	end
	return out
end

-- the members still passing, each with its partner (a failed partner fails its pair)
local function stillOn(layout: Layout, members: { number }, ok: { boolean }): { number }
	local out: { number } = {}
	for _, i in members do
		local j = layout.partner[i]
		if ok[i] and (j == nil or ok[j] ~= false) then
			table.insert(out, i)
		else
			ok[i] = false
		end
	end
	return out
end

-- one round: which of the members pass on every frame, and the most beams each lights. An emitter that fails stops
-- being drawn, with its mirror partner (the pair goes together, and a pair drawn whole keeps its joint height); a shape
-- whose geometry depends on its drawers (Roof) keeps drawing them all for the round
local function tryOn(
	rig: LaserDraw.Rig,
	c: Candidate,
	all: { Frame },
	members: { number },
	pause: () -> ()
): ({ boolean }, { number })
	local layout = rig.layout
	local ok: { boolean }, lit: { number } = {}, {}
	-- each member's beams tried and refused so far, and its beam count (the most it can light on a frame)
	local tried: { number }, refused: { number }, allowed: { number } = {}, {}, {}
	local share = 1 - rig.tuning.Select.PassShare
	for _, i in members do
		ok[i], lit[i], tried[i], refused[i] = true, 0, 0, 0
		allowed[i] = #layout.beams[i]
	end
	local fixed = c.level == LEVEL.Venue and LaserVenueShapes.Roof[c.shape] == true
	local active = members
	for n, frame in all do
		if n % rig.tuning.Select.StepFrames == 0 then
			pause()
		end
		LaserField.clear(layout)
		LaserDraw.draw(c.level, c.shape, layout, frame, active)
		local failed = false
		for _, i in active do
			if ok[i] then
				local count = 0
				for _, beam in layout.beams[i] do
					if beam.lit then
						count += 1
						tried[i] += 1
						refused[i] += if LaserDraw.aim(rig, i, beam) then 0 else 1
					end
				end
				lit[i] = math.max(lit[i], count)
				-- refused past what its share allows even if every beam it may still light passes: it can't pass
				ok[i] = refused[i] <= share * (tried[i] + (#all - n) * allowed[i])
				failed = failed or not ok[i]
			end
		end
		if failed and not fixed then
			active = stillOn(layout, active, ok)
			if #active == 0 then
				break
			end
		end
	end
	for _, i in members do
		ok[i] = ok[i] and refused[i] <= share * tried[i]
	end
	return ok, lit
end

-- the members that passed and lit a beam, their partners with them
local function passed(layout: Layout, members: { number }, ok: { boolean }, lit: { number }): { number }
	local out: { number } = {}
	for _, i in members do
		local j = layout.partner[i]
		local mine = ok[i] and lit[i] > 0
		local theirs = j == nil or ok[j] == nil or (ok[j] and lit[j] > 0)
		if mine and theirs then
			table.insert(out, i)
		end
	end
	return out
end

local function same(a: { number }, b: { number }): boolean
	if #a ~= #b then
		return false
	end
	for k = 1, #a do
		if a[k] ~= b[k] then
			return false
		end
	end
	return true
end

local function pickOf(rig: LaserDraw.Rig, c: Candidate, all: { Frame }, pause: () -> ()): Pick
	local members = table.clone(rig.layout.order)
	local most = 0
	local rounds = if c.level == LEVEL.Venue and LaserVenueShapes.Roof[c.shape] == true then SETTLE_ROUNDS else 1
	for round = 1, rounds do
		local ok, lit = tryOn(rig, c, all, members, pause)
		local kept = passed(rig.layout, members, ok, lit)
		most = 0
		for _, i in kept do
			most = math.max(most, lit[i])
		end
		local settled = same(kept, members)
		members = kept
		if settled then
			break
		elseif round == rounds and rounds > 1 then
			rig.warn("a shape's throwers didn't settle; the last round's are kept", LaserDraw.key(c.level, c.shape))
		end
	end
	local pick: Pick = { level = c.level, shape = c.shape, members = table.freeze(members), perEmitter = most }
	return table.freeze(pick)
end

local function run(input: Input, pause: () -> ()): ShowTypes.Outcome<LaserDraw.Rig>
	local cap = input.tuning.BeamCap[input.venue]
	if cap == nil or #input.spans > #input.emitters then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	local layout = LaserField.layout(input.emitters, input.anchors, input.rig, input.names, input.shapes, input.warn)
	local rig: LaserDraw.Rig = {
		venue = input.venue,
		layout = layout,
		spans = LaserDraw.openSpans(input.emitters, input.spans, input.rig),
		rays = input.rays,
		cap = cap,
		picks = {},
		tuning = input.tuning,
		barBeats = input.barBeats,
		warn = input.warn,
	}
	local all = frames(input, layout)
	local thrown = 0
	for _, c in CANDIDATES do
		local pick = pickOf(rig, c, all, pause)
		rig.picks[LaserDraw.key(c.level, c.shape)] = pick
		thrown += if #pick.members > 0 then 1 else 0
	end
	LaserField.clear(layout)
	if thrown == 0 then
		input.warn(
			"no live emitter throws any shape; the engine declines the venue, which keeps its own looks",
			input.venue
		)
		return { ok = false, reason = ShowNames.Reason.Infeasible }
	end
	return { ok = true, value = rig }
end

local function never() end

function LaserSelect.prepare(input: Input): ShowTypes.Outcome<LaserDraw.Rig>
	return run(input, never)
end

function LaserSelect.job(input: Input): Job
	local result: ShowTypes.Outcome<LaserDraw.Rig>? = nil
	local thread = coroutine.create(function()
		result = run(input, coroutine.yield)
	end)
	local function step(): ShowTypes.Outcome<LaserDraw.Rig>?
		if result == nil then
			local ok, err = coroutine.resume(thread)
			if not ok then
				input.warn("the venue's preparation failed; the engine declines the venue", tostring(err))
				result = { ok = false, reason = ShowNames.Reason.InvalidInput }
			end
		end
		return result
	end
	return table.freeze({ step = step })
end

return table.freeze(LaserSelect)
