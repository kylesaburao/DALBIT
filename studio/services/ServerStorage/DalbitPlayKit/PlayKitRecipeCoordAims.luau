--!strict
-- The coordinated-firing play recipes' aim judgements (brief 85 items 18 and 28, PlayKitRecipesCoord), over
-- PlayKitRecipeCoordRules' samples. A laser beam's aim is its direction in the frame of the part that carries it (its
-- lens: a ring laser's rides with its ring), so a ring's ride, or a beam end moved along the same line (an occlusion's
-- stop, a recast), is no turn; only a change of direction is. Angles against Rules.AimToleranceDeg.
--   Aims.still(samples, census, from, to) -> Verdict
--     no lit laser beam turns more than the tolerance from the direction it showed first in the same pattern and stage
--     (a sample showing another pattern or stage starts every beam's reference again: the handover between figures is
--     not a turn). Evidence: the beams read, the most turn and, on a FAIL, the beams that turned (id, degrees, second)
--   Aims.heads(samples, census, from, to) -> Verdict
--     today's head motion (no pattern playing): some head turns more than the tolerance, and no head read in [from, to)
--     holds one direction for the whole window. Evidence: heads read, heads moved, the most turn, the still ones' ids
--   Aims.slotOff(samples, from, to) -> Verdict
--     no sample in [from, to) shows a pattern (the rig's CoordPattern stays unset)
-- Test: tests/playkit_recipe_coord_aims.luau. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeCoordAims. Mirror
-- of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordAims.luau.
local Rules = require("./PlayKitRecipeCoordRules")

type Sample = Rules.Sample
type Census = Rules.Census
type Verdict = Rules.Verdict
type Dir = Rules.Dir

local FAM = Rules.Fam
local LIST_SEP = ", "
-- the most turned beams an evidence line names
local MAX_NAMED = 12

local Aims = {}

local function idOf(census: Census, fam: string, key: string): string
	local ids = census.ids[fam]
	local i = tonumber(key)
	return if ids ~= nil and i ~= nil and ids[i] ~= nil then ids[i] else key
end

type Turn = { id: string, deg: number, t: number }

-- each key's largest turn from its reference over the samples in [from, to); refs reset when `segment` changes
local function turns(
	samples: { Sample },
	field: (s: Sample) -> { [string]: Dir },
	segmentOf: (s: Sample) -> string,
	from: number,
	to: number
): ({ [string]: Turn }, number)
	local refs: { [string]: Dir } = {}
	local most: { [string]: Turn } = {}
	local segment: string? = nil
	local resets = 0
	for _, s in Rules.within(samples, from, to) do
		local seg = segmentOf(s)
		if seg ~= segment then
			if segment ~= nil then
				resets += 1
			end
			segment = seg
			table.clear(refs)
		end
		for key, dir in field(s) do
			local ref = refs[key]
			if ref == nil then
				refs[key] = dir
				if most[key] == nil then
					most[key] = { id = key, deg = 0, t = s.t }
				end
			else
				local deg = Rules.angleDeg(ref, dir)
				if deg > most[key].deg then
					most[key] = { id = key, deg = deg, t = s.t }
				end
			end
		end
	end
	return most, resets
end

local function aimsOf(s: Sample): { [string]: Dir }
	return s.aims
end

local function headingOf(s: Sample): { [string]: Dir }
	return s.heading
end

local function patternStage(s: Sample): string
	return string.format("%s#%d", tostring(s.pattern), s.stage)
end

local function oneSegment(_: Sample): string
	return ""
end

local function sorted(list: { Turn }): { Turn }
	table.sort(list, function(a: Turn, b: Turn): boolean
		return a.deg > b.deg
	end)
	return list
end

local function named(census: Census, fam: string, list: { Turn }): string
	local out: { string } = {}
	for i, turn in list do
		if i > MAX_NAMED then
			table.insert(out, string.format("and %d more", #list - MAX_NAMED))
			break
		end
		table.insert(out, string.format("%s %.2f deg at %.3f s", idOf(census, fam, turn.id), turn.deg, turn.t))
	end
	return table.concat(out, LIST_SEP)
end

function Aims.still(samples: { Sample }, census: Census, from: number, to: number): Verdict
	if Rules.found(census, FAM.Lasers) == 0 then
		return Rules.notRun("no laser beam was found on the client")
	end
	local most, resets = turns(samples, aimsOf, patternStage, from, to)
	local read, worst = 0, 0
	local over: { Turn } = {}
	for _, turn in most do
		read += 1
		worst = math.max(worst, turn.deg)
		if turn.deg > Rules.AimToleranceDeg then
			table.insert(over, turn)
		end
	end
	if read == 0 then
		return Rules.notRun(string.format("no lit laser beam's aim was read in %s", Rules.window(from, to)))
	end
	local evidence = string.format(
		"%d lit beams read in %s, in their carriers' frames: %d turned past %.2f deg, the most %.3f deg (%d pattern or stage handovers start the references again)",
		read,
		Rules.window(from, to),
		#over,
		Rules.AimToleranceDeg,
		worst,
		resets
	)
	if #over > 0 then
		evidence ..= ": " .. named(census, FAM.Lasers, sorted(over))
	end
	return Rules.verdict(#over == 0, evidence)
end

function Aims.heads(samples: { Sample }, census: Census, from: number, to: number): Verdict
	if Rules.found(census, FAM.Heads) == 0 then
		return Rules.notRun("no head was found on the client")
	end
	local most = turns(samples, headingOf, oneSegment, from, to)
	local read, worst = 0, 0
	local still: { Turn } = {}
	for _, turn in most do
		read += 1
		worst = math.max(worst, turn.deg)
		if turn.deg <= Rules.AimToleranceDeg then
			table.insert(still, turn)
		end
	end
	if read == 0 then
		return Rules.notRun(string.format("no lit head's direction was read in %s", Rules.window(from, to)))
	end
	local moved = read - #still
	local evidence = string.format(
		"%d lit heads read in %s: %d turned past %.2f deg, the most %.1f deg; %d held one direction throughout",
		read,
		Rules.window(from, to),
		moved,
		Rules.AimToleranceDeg,
		worst,
		#still
	)
	if #still > 0 then
		evidence ..= ": " .. named(census, FAM.Heads, still)
	end
	return Rules.verdict(moved > 0 and #still == 0, evidence)
end

function Aims.slotOff(samples: { Sample }, from: number, to: number): Verdict
	for _, s in Rules.statesIn(samples, from, to) do
		if s.pattern ~= nil then
			return Rules.verdict(
				false,
				string.format("the rig showed pattern %s at %.3f s in %s", s.pattern, s.t, Rules.window(from, to))
			)
		end
	end
	return Rules.verdict(true, string.format("no pattern on any sample in %s", Rules.window(from, to)))
end

return table.freeze(Aims)
