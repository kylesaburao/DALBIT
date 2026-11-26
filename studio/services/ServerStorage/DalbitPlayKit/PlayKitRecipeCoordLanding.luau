--!strict
-- The coordinated-firing play recipes' landing light judgement (brief 85 item 12, PlayKitRecipesCoord's landing recipe),
-- over PlayKitRecipeCoordRules' samples of one venue (the sampler reads only that venue's landing Folder and, at the
-- stadium, its own drawn pools). Pure.
--   Landing.Spec   { budget (the most landing lights a player gets), drawsPools (the venue draws a pool where a lit spot
--                  has no light: the stadium), peak? (the spec's real landing lights at the window's peak, its head spots
--                  and the pars' own lights: ECLIPSE's, PlayKitRecipeCoordData's want.landing) }
--   Landing.judge(samples, census, spec, from, to) -> Verdict
--     on every state in [from, to) with a landing light on: at most budget lights; the lights equal the heads lit, up to
--     budget (LandingLights lights the spots nearest the player); with drawsPools a lit head has a real light or a drawn
--     pool, never both, so pools + lights is at most the heads lit (cones); without (ECLIPSE) a light takes its head's own
--     lens light, so the heads lit with theirs off (owned) equal the lights, and the venue's real landing lights are those
--     lights plus the pars lit (each par's own light). With peak: the real landing lights never exceed it on any state and
--     reach it on one. NotRun with no light on, naming the most heads lit, or (with peak) when the heads and pars found
--     are short of it. Evidence: the states held, the most lights (and real lights, with peak), and on a FAIL the first
--     broken state, how many broke and the longest run of broken states in seconds
-- Test: tests/playkit_recipe_coord_landing.luau. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeCoordLanding.
-- Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordLanding.luau.
local Rules = require("./PlayKitRecipeCoordRules")

type Sample = Rules.Sample
type Census = Rules.Census
type Verdict = Rules.Verdict

export type Spec = { budget: number, drawsPools: boolean, peak: number? }

local FAM = Rules.Fam

local Landing = {}

-- the venue's real landing lights in a state: its landing lights, and at a venue with a peak the pars lit
local function realOf(s: Sample, spec: Spec): number
	return s.lights + if spec.peak ~= nil then Rules.lit(s, FAM.Pars) else 0
end

-- why one state breaks the rule, or nil
local function broken(s: Sample, spec: Spec): string?
	local heads = Rules.lit(s, FAM.Heads)
	local want = math.min(heads, spec.budget)
	local peak = spec.peak
	if s.lights > spec.budget then
		return string.format("%d lights over the budget %d", s.lights, spec.budget)
	elseif s.lights ~= want then
		return string.format("%d lights for %d heads lit (want %d)", s.lights, heads, want)
	elseif spec.drawsPools and s.pools + s.lights > s.cones then
		return string.format(
			"%d pools and %d lights for %d cones lit: a pool under a real light",
			s.pools,
			s.lights,
			s.cones
		)
	elseif not spec.drawsPools and s.owned ~= s.lights then
		return string.format("%d lights, %d lit heads with their own lens light off", s.lights, s.owned)
	elseif peak ~= nil and realOf(s, spec) > peak then
		return string.format(
			"%d real landing lights (%d head spots, %d pars) over the spec's %d",
			realOf(s, spec),
			s.lights,
			Rules.lit(s, FAM.Pars),
			peak
		)
	end
	return nil
end

function Landing.judge(samples: { Sample }, census: Census, spec: Spec, from: number, to: number): Verdict
	local peak = spec.peak
	if peak ~= nil then
		local found = Rules.found(census, FAM.Heads) + Rules.found(census, FAM.Pars)
		if found < peak then
			return Rules.notRun(
				string.format(
					"the census found %d heads and %d pars, short of the spec's %d real landing lights",
					Rules.found(census, FAM.Heads),
					Rules.found(census, FAM.Pars),
					peak
				)
			)
		end
	end
	local states = Rules.statesIn(samples, from, to)
	local most, mostReal, held, headsLit, bad = 0, 0, 0, 0, 0
	local first: string? = nil
	local runFrom: number? = nil
	local longest = 0
	for i, s in states do
		most = math.max(most, s.lights)
		headsLit = math.max(headsLit, Rules.lit(s, FAM.Heads))
		local why = if s.lights > 0 then broken(s, spec) else nil
		local untilT = if states[i + 1] ~= nil then states[i + 1].t else to
		if s.lights > 0 then
			held += 1
			mostReal = math.max(mostReal, realOf(s, spec))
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
	if peak ~= nil and mostReal ~= peak then
		return Rules.verdict(
			false,
			string.format(
				"most real landing lights %d (head spots and pars lit) of the spec's %d, on %d lit states in %s",
				mostReal,
				peak,
				held,
				Rules.window(from, to)
			)
		)
	end
	return Rules.verdict(
		true,
		string.format(
			"most landing lights %d of budget %d, equal to the heads lit on all %d lit states%s in %s",
			most,
			spec.budget,
			held,
			if peak ~= nil then string.format(", most real landing lights %d of the spec's %d", mostReal, peak) else "",
			Rules.window(from, to)
		)
	)
end

return table.freeze(Landing)
