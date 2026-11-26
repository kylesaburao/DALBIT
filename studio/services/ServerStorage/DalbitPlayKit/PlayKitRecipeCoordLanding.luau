--!strict
-- The coordinated-firing play recipes' landing light judgement (brief 85 item 12, PlayKitRecipesCoord's landing recipe),
-- over PlayKitRecipeCoordRules' samples of one venue (the sampler reads only that venue's rig, its landing Folder and,
-- at the stadium, its own drawn pools). Pure.
--   Landing.Form   { angle (the least Angle: Kit.ShowCoord.Landing.Angle; LandingLights.stand may open one wider),
--                  shadows (Kit.ShowCoord.Landing.Shadows) }
--   Landing.form(landing) -> Form   from Kit.ShowCoord.Landing (the docs/detail-notes/85-coordinated-firing INDEX.md
--                  "Landing light" form; the same form the ECLIPSE harness counts)
--   Landing.Light  { lit, angle, shadows }: one SpotLight the sampler found in the venue, whatever its parent
--   Landing.formed(light, form) -> string?   nil when the light is a landing light: lit, Angle at least form.angle,
--                  shadowed when form.shadows; else why not. The sampler counts the lights so formed as a sample's
--                  lights
--   Landing.Spec   { budget (the most landing lights a player gets), drawsPools (the venue draws a pool where a lit spot
--                  has no light: the stadium), peak? (the spec's landing lights at the window's peak, the head spots and
--                  the pars': ECLIPSE's, PlayKitRecipeCoordData's want.landing) }
--   Landing.judge(samples, census, spec, from, to) -> Verdict
--     on every state in [from, to) with a landing light on: at most budget lights; the lights equal the fixtures lit that
--     take one, up to budget (LandingLights lights the spots nearest the player): the heads lit, and with peak the pars
--     lit too; with drawsPools a lit head has a real light or a drawn pool, never both, so pools + lights is at most the
--     heads lit (cones); without (ECLIPSE) a light takes its fixture's own light (a head's lens light,
--     a par's: one light a spot), so the fixtures lit with theirs off (owned) equal the fixtures that take a light. With peak: the lights never exceed it on any state and reach it on one.
--     NotRun with no light on, naming the most heads lit, or (with peak) when the heads and pars found are short of it.
--     Evidence: the states held, the most lights and the most pars lit, and on a FAIL the first broken state, how many
--     broke and the longest run of broken states in seconds
-- Test: tests/playkit_recipe_coord_landing.luau. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeCoordLanding.
-- Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordLanding.luau.
local Rules = require("./PlayKitRecipeCoordRules")

type Sample = Rules.Sample
type Census = Rules.Census
type Verdict = Rules.Verdict

export type Spec = { budget: number, drawsPools: boolean, peak: number? }
export type Form = { angle: number, shadows: boolean }
export type Light = { lit: boolean, angle: number, shadows: boolean }

local FAM = Rules.Fam

local Landing = {}

function Landing.form(landing: { Angle: number, Shadows: boolean }): Form
	return { angle = landing.Angle, shadows = landing.Shadows }
end

function Landing.formed(light: Light, form: Form): string?
	if not light.lit then
		return "dark"
	elseif light.angle < form.angle then
		return string.format("Angle %g, under %g", light.angle, form.angle)
	elseif form.shadows and not light.shadows then
		return "unshadowed"
	end
	return nil
end

-- the fixtures lit in a state that take a landing light: the heads, and at a venue with a peak the pars
local function takers(s: Sample, spec: Spec): number
	return Rules.lit(s, FAM.Heads) + if spec.peak ~= nil then Rules.lit(s, FAM.Pars) else 0
end

-- why one state breaks the rule, or nil
local function broken(s: Sample, spec: Spec): string?
	local heads = Rules.lit(s, FAM.Heads)
	local pars = Rules.lit(s, FAM.Pars)
	local want = math.min(takers(s, spec), spec.budget)
	local peak = spec.peak
	if s.lights > spec.budget then
		return string.format("%d lights over the budget %d", s.lights, spec.budget)
	elseif peak ~= nil and s.lights > peak then
		return string.format("%d landing lights over the spec's %d", s.lights, peak)
	elseif s.lights ~= want then
		return if peak ~= nil
			then string.format("%d landing lights for %d heads and %d pars lit (want %d)", s.lights, heads, pars, want)
			else string.format("%d lights for %d heads lit (want %d)", s.lights, heads, want)
	elseif spec.drawsPools and s.pools + s.lights > s.cones then
		return string.format(
			"%d pools and %d lights for %d cones lit: a pool under a real light",
			s.pools,
			s.lights,
			s.cones
		)
	elseif not spec.drawsPools and s.owned ~= want then
		return string.format("%d fixtures lit take a light (want %d), %d with their own light off", want, want, s.owned)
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
	local most, held, headsLit, parsLit, bad = 0, 0, 0, 0, 0
	local first: string? = nil
	local runFrom: number? = nil
	local longest = 0
	for i, s in states do
		most = math.max(most, s.lights)
		headsLit = math.max(headsLit, Rules.lit(s, FAM.Heads))
		parsLit = math.max(parsLit, Rules.lit(s, FAM.Pars))
		local why = if s.lights > 0 then broken(s, spec) else nil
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
	if peak ~= nil and most ~= peak then
		return Rules.verdict(
			false,
			string.format(
				"most landing lights %d of the spec's %d (most heads lit %d, pars lit %d), on %d lit states in %s",
				most,
				peak,
				headsLit,
				parsLit,
				held,
				Rules.window(from, to)
			)
		)
	end
	return Rules.verdict(
		true,
		string.format(
			"most landing lights %d of budget %d%s, equal to the fixtures lit that take one on all %d lit states in %s",
			most,
			spec.budget,
			if peak ~= nil then string.format(" and the spec's %d", peak) else "",
			held,
			Rules.window(from, to)
		)
	)
end

return table.freeze(Landing)
