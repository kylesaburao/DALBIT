--!strict
-- The coordinated-firing play recipes' landing light judgement (brief 85 item 12, PlayKitRecipesCoord's landing recipe),
-- over PlayKitRecipeCoordRules' samples of one venue (the sampler reads only that venue's landing Folder and, at the
-- stadium, its own drawn pools). Pure.
--   Landing.judge(samples, census, drawsPools, budget, from, to) -> Verdict
--     on every state in [from, to) with a landing light on: at most budget lights; the lights equal the heads lit, up to
--     budget (LandingLights lights the spots nearest the player); with drawsPools (the stadium) a lit head has a real
--     light or a drawn pool, never both, so pools + lights is at most the heads lit (cones); without (ECLIPSE) a light
--     takes its head's own lens light, so the heads lit with theirs off (owned) equal the lights. NotRun with no light
--     on, naming the most heads lit. Evidence: the states held, the most lights, and on a FAIL the first broken state,
--     how many broke and the longest run of broken states in seconds
-- Test: tests/playkit_recipe_coord_landing.luau. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeCoordLanding.
-- Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordLanding.luau.
local Rules = require("./PlayKitRecipeCoordRules")

type Sample = Rules.Sample
type Census = Rules.Census
type Verdict = Rules.Verdict

local FAM = Rules.Fam

local Landing = {}

-- why one state breaks the rule, or nil
local function broken(s: Sample, drawsPools: boolean, budget: number): string?
	local heads = Rules.lit(s, FAM.Heads)
	local want = math.min(heads, budget)
	if s.lights > budget then
		return string.format("%d lights over the budget %d", s.lights, budget)
	elseif s.lights ~= want then
		return string.format("%d lights for %d heads lit (want %d)", s.lights, heads, want)
	elseif drawsPools and s.pools + s.lights > s.cones then
		return string.format(
			"%d pools and %d lights for %d cones lit: a pool under a real light",
			s.pools,
			s.lights,
			s.cones
		)
	elseif not drawsPools and s.owned ~= s.lights then
		return string.format("%d lights, %d lit heads with their own lens light off", s.lights, s.owned)
	end
	return nil
end

function Landing.judge(
	samples: { Sample },
	census: Census,
	drawsPools: boolean,
	budget: number,
	from: number,
	to: number
): Verdict
	local states = Rules.statesIn(samples, from, to)
	local most, held, headsLit, bad = 0, 0, 0, 0
	local first: string? = nil
	local runFrom: number? = nil
	local longest = 0
	for i, s in states do
		most = math.max(most, s.lights)
		headsLit = math.max(headsLit, Rules.lit(s, FAM.Heads))
		local why = if s.lights > 0 then broken(s, drawsPools, budget) else nil
		local untilT = if states[i + 1] ~= nil then states[i + 1].t else to
		if s.lights > 0 then
			held += 1
		end
		if why ~= nil then
			bad += 1
			first = first or string.format("%s at %.3f s", why, s.t)
			runFrom = runFrom or math.max(s.t, from)
			longest = math.max(longest, untilT - (runFrom :: number))
		else
			runFrom = nil
		end
	end
	if most == 0 then
		return Rules.notRun(
			string.format(
				"no landing light was on in %s; most heads lit %d of %d",
				Rules.window(from, to),
				headsLit,
				Rules.found(census, FAM.Heads)
			)
		)
	end
	if first ~= nil then
		return Rules.verdict(
			false,
			string.format(
				"%s; %d of %d lit states broke the rule, the longest run %.3f s, in %s",
				first,
				bad,
				held,
				longest,
				Rules.window(from, to)
			)
		)
	end
	return Rules.verdict(
		true,
		string.format(
			"most landing lights %d of budget %d, equal to the heads lit on all %d lit states in %s",
			most,
			budget,
			held,
			Rules.window(from, to)
		)
	)
end

return table.freeze(Landing)
