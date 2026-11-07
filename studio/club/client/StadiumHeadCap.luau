--!strict
-- At most a share of a venue's overhead ring heads lit at any instant (brief 46 item 63), the pure half for StadiumRig: which
-- heads stand down, and each head's gain this frame. Pure Luau, no Roblox API: the fixtures, the values and each frame's
-- intents, beat and flash boost are passed in. The pylon heads and any other head with no ring phase aren't counted.
-- The ring heads stand in columns (one azimuth, Fixture.coordinate.ringPhase) and rings (a column's heads from the bowl's
-- centre, Fixture.footprint.pivot, outward). Each has a phase at a selection step (phase, below): the lowest phases stand
-- down first, so each column holds one head standing down, a different ring from one column to the next: a spiral, never a
-- dark patch. A selection step is values.stepBeats whole beats of the song; at each step one of values.groups groups of
-- columns moves its standing-down head on one ring, so a column moves every groups steps and most of the ring stands still.
-- The rule each frame, for the heads the show has lit (a level above 0 at this frame's flash boost; a head that isn't valid is
-- dark):
--   - the show's lit heads in phase order, the first count (the share of the ring heads, rounded down) are wanted, so with
--     count or fewer lit nothing stands down and with more only the excess does, the lowest phases first, by column;
--   - a head the show just lit (dark last frame) that is wanted and fits comes on at its full level, as the show has it: its
--     onset is the show's own, never a new one;
--   - a wanted head with its light held back fades in, one a selection step stood down fades out, each over values.fade
--     seconds in the level's steps, so it never pops. It fades in only once a place is free, so no more than count show at any
--     instant, however a fade lands;
--   - a head at a hit stays lit: no fade-out moves while the frame has a flash boost or while that head's level is rising,
--     and a selection step waits for the flash boost to end.
--   StadiumHeadCap.phase(column, ring, step, rings, groups) -> number
--     a head's phase, 0 .. rings - 1, at a selection step: (ring + column + floor((step + (column - 1) % groups) / groups)) %
--     rings; 0 stands down first. A pure function of the song's beat and the head's place, the same on every client
--   StadiumHeadCap.stepOf(beat, stepBeats) -> number
--     the selection step of a whole beat
--   StadiumHeadCap.slots(fixtures) -> (slots, byId, rings)
--     the ring heads as slots in column order, each column from its innermost head (ring 1), with the most heads a column
--     holds; none with no ring heads
--   StadiumHeadCap.new(fixtures, values, steps) -> Cap?
--     the cap over a manifest's fixtures (index i is fixture i), steps the level's steps (FixturePose.level). nil with no
--     ring heads
--   StadiumHeadCap.step(cap, intents, count, beat, dt, boost)
--     this frame: the first count intents' levels read, the selection and each gain moved. beat is the heads' whole beat
--     (VenueHeadLevels.beat), nil holding the last selection (reduce motion or no grid: a fixed selection, no change), boost
--     the frame's flash boost (nil: none)
--   StadiumHeadCap.boost(cap, index, boost) -> number?
--     the boost for FixturePose.light of the fixture at index: boost times its gain, and boost itself for a head at full or
--     one the cap doesn't count, so a level lands in the level's own steps
--   StadiumHeadCap.reset(cap)
--     every head as dark, so the next frame's lit heads take their places at once (the rig dark, a staff cue's dark)
-- Allocation per frame: none (the order is rewritten in place on a selection's change). State: each cap's own; the module holds
-- none. Test: studio/club/tests/show/stadium_head_cap.luau. ModuleScript at ReplicatedStorage.DalbitClub.StadiumHeadCap. Mirror
-- of studio/club/client/StadiumHeadCap.luau.
local FixturePose = require("./FixturePose")
local ShowTypes = require("./Show/ShowTypes")

type Fixture = ShowTypes.Fixture
type FixtureIntent = ShowTypes.FixtureIntent

-- the venue's values (VenueBeams.headCap): share of the ring heads that may be lit, beats a selection step lasts, groups of
-- columns that step in turn, seconds a fade lasts
export type Values = { share: number, stepBeats: number, groups: number, fade: number }
-- one ring head: its fixture's index and its place, its gain and its level this frame and last
export type Slot = {
	index: number,
	column: number,
	ring: number,
	gain: number,
	level: number,
	last: number,
}
export type Cap = {
	values: Values,
	steps: number,
	count: number,
	rings: number,
	slots: { Slot },
	byId: { [string]: Slot },
	byIndex: { [number]: Slot },
	-- the slots in the order they're given places: the highest phase first
	order: { Slot },
	step: number,
}

-- slack when a share of the heads is rounded down, as a share such as 2 / 3 isn't exact
local COUNT_SLACK = 1e-9

local StadiumHeadCap = {}

function StadiumHeadCap.phase(column: number, ring: number, step: number, rings: number, groups: number): number
	return (ring + column + math.floor((step + (column - 1) % groups) / groups)) % rings
end

function StadiumHeadCap.stepOf(beat: number, stepBeats: number): number
	return math.floor(beat / stepBeats)
end

-- the order at the cap's step: each phase from the highest, in the slots' order
local function arrange(cap: Cap)
	local at = 0
	for phase = cap.rings - 1, 0, -1 do
		for _, slot in cap.slots do
			if StadiumHeadCap.phase(slot.column, slot.ring, cap.step, cap.rings, cap.values.groups) == phase then
				at += 1
				cap.order[at] = slot
			end
		end
	end
end

-- a ring head's distance from the bowl's centre on the plan, 0 with no footprint
local function radius(f: Fixture): number
	local footprint = f.footprint
	if footprint == nil then
		return 0
	end
	local dx, dz = f.position.x - footprint.pivot.x, f.position.z - footprint.pivot.z
	return math.sqrt(dx * dx + dz * dz)
end

function StadiumHeadCap.slots(fixtures: { Fixture }): ({ Slot }, { [string]: Slot }, number)
	local indices: { number } = {}
	for i, f in fixtures do
		if f.coordinate.ringPhase ~= nil then
			table.insert(indices, i)
		end
	end
	table.sort(indices, function(a: number, b: number): boolean
		local pa, pb = fixtures[a].coordinate.ringPhase :: number, fixtures[b].coordinate.ringPhase :: number
		if pa ~= pb then
			return pa < pb
		end
		return radius(fixtures[a]) < radius(fixtures[b])
	end)
	local slots: { Slot } = {}
	local byId: { [string]: Slot } = {}
	local rings, column, ring = 0, 0, 0
	local phase: number? = nil
	for _, i in indices do
		local p = fixtures[i].coordinate.ringPhase
		if p ~= phase then
			phase, column, ring = p, column + 1, 0
		end
		ring += 1
		rings = math.max(rings, ring)
		local slot: Slot = { index = i, column = column, ring = ring, gain = 0, level = 0, last = 0 }
		table.insert(slots, slot)
		byId[fixtures[i].id] = slot
	end
	return slots, byId, rings
end

function StadiumHeadCap.new(fixtures: { Fixture }, values: Values, steps: number): Cap?
	local slots, byId, rings = StadiumHeadCap.slots(fixtures)
	if #slots == 0 then
		return nil
	end
	local byIndex: { [number]: Slot } = {}
	for _, slot in slots do
		byIndex[slot.index] = slot
	end
	local cap: Cap = {
		values = values,
		steps = steps,
		count = math.floor(values.share * #slots + COUNT_SLACK),
		rings = rings,
		slots = slots,
		byId = byId,
		byIndex = byIndex,
		order = table.create(#slots),
		step = 0,
	}
	arrange(cap)
	return cap
end

-- this frame's selection from the beat, held by no beat and through a flash
local function follow(cap: Cap, beat: number?, hit: boolean)
	if beat == nil or hit then
		return
	end
	local step = StadiumHeadCap.stepOf(beat, cap.values.stepBeats)
	if step ~= cap.step then
		cap.step = step
		arrange(cap)
	end
end

-- each slot's level this frame; a head no intent names is dark
local function read(cap: Cap, intents: { FixtureIntent }, count: number, boost: number?)
	for _, slot in cap.slots do
		slot.level = 0
	end
	for i = 1, count do
		local intent = intents[i]
		local slot = cap.byId[intent.fixtureId]
		if slot ~= nil and intent.valid then
			slot.level = FixturePose.level(intent.intensity, cap.steps, boost)
		end
	end
end

-- the gains of the heads showing moved toward wanted or not; how many still show
local function settle(cap: Cap, delta: number, hit: boolean): number
	local shown, wanted = 0, 0
	for _, slot in cap.order do
		if slot.level == 0 then
			slot.gain = 0
		else
			wanted += 1
			if slot.gain > 0 and wanted <= cap.count then
				slot.gain = math.min(slot.gain + delta, 1)
			elseif slot.gain > 0 and not hit and slot.level <= slot.last then
				slot.gain = math.max(slot.gain - delta, 0)
			end
			shown += if slot.gain > 0 then 1 else 0
		end
	end
	return shown
end

-- the wanted heads held back take the free places: one just lit at full, the others from the fade's first step
local function admit(cap: Cap, shown: number, delta: number)
	local wanted = 0
	for _, slot in cap.order do
		if slot.level > 0 then
			wanted += 1
			if slot.gain == 0 and wanted <= cap.count and shown < cap.count then
				shown += 1
				slot.gain = if slot.last == 0 then 1 else math.min(delta, 1)
			end
		end
		slot.last = slot.level
	end
end

function StadiumHeadCap.step(
	cap: Cap,
	intents: { FixtureIntent },
	count: number,
	beat: number?,
	dt: number,
	boost: number?
)
	local hit = boost ~= nil
	follow(cap, beat, hit)
	read(cap, intents, count, boost)
	local delta = dt / cap.values.fade
	admit(cap, settle(cap, delta, hit), delta)
end

function StadiumHeadCap.boost(cap: Cap, index: number, boost: number?): number?
	local slot = cap.byIndex[index]
	if slot == nil or slot.gain == 1 then
		return boost
	end
	return (if boost ~= nil then boost else 1) * slot.gain
end

function StadiumHeadCap.reset(cap: Cap)
	for _, slot in cap.slots do
		slot.gain, slot.level, slot.last = 0, 0, 0
	end
end

return table.freeze(StadiumHeadCap)
