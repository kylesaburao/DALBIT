--!strict
-- CoordHarnessStadiumSamples: the stadium harness's frames as the coordinated-firing recipes' samples (brief 85 round 2;
-- not a suite), so the recipes' judgements (PlayKitRecipeCoordJudge) are calibrated on the stadium's flags-on harness. It
-- maps CoordHarnessStadiumRead's census and frames into PlayKitRecipeCoordRules' Census and Sample, as the recipe sampler
-- (PlayKitRecipeCoordClient) writes them in Studio:
--   - fixtures: per family one character a census fixture, in census order: Rules.Char's Dark, Lit or White (the
--     reader's lit and white lists);
--   - peaks: Rules.peakSignature over the heads lit and each head's lens opacity (1 less its lens part's Transparency,
--     the head model's Pan.Tilt.Lens: StadiumHeads writes it from the level alone, where the cone's beams also dim by a
--     viewer's closeness, StadiumCones.dim), as the sampler reads it;
--   - aims: a lit laser beam's direction in its lens's frame, by its census index, written when it lit or turned past
--     Rules.AimRecordDeg from its last written direction; heading the same for each lit head's world direction;
--   - lights, pools, cones, owned as the reader gives them; t and at the frame's song time; reduce the world's setting.
--   CoordHarnessStadiumSamples.census(c) -> Rules.Census
--   CoordHarnessStadiumSamples.play(h, fromS, toS) -> ({ Sample }, { string })   the world seeked to fromS, then one
--     frame every CoordHarnessStadiumChecks.FRAME_DT while t < toS, each frame read and mapped (every frame kept: a sample
--     holds until the next, so a repeated state judges as one); with them, by sample, the same frames' peaks read from
--     the cones' core beam opacity instead (Read's opacity, the reading a viewer near a beam's axis lowers), for the
--     calibration's viewer case (World.viewer)
--   CoordHarnessStadiumSamples.repeaked(samples, peaks) -> { Sample }   copies with sample i's peaks peaks[i]
-- The calibration suites' tally (DalbitPlayKit tests/playkit_recipe_coord_calib_*.luau, both venues), lasers' contract
-- for calibrating a recipe check (PlayKitRecipeCoordJudge.Item) against the harness's own check (either harness's Check:
-- its name, ok and detail):
--   CoordHarnessStadiumSamples.tally(suite) -> Tally
--     Tally.agree(item, check)    the same observable: the rule PASSes exactly when the harness check passes
--     Tally.oneWay(item, check)   the rule coarser than the harness: a harness PASS needs a rule PASS; a harness FAIL with
--                                 a rule PASS is printed (COARSER) and holds
--     Tally.known(item)           no harness counterpart, on a window the harness shows right: the rule PASSes
--     Tally.planted(label, item, has)   a planted fault: the rule FAILs and its evidence holds `has`
--     Tally.finish()              prints the totals; errors when a line failed
-- Planted faults, on copies of the samples (pure):
--   CoordHarnessStadiumSamples.dropOne(samples, fam) -> { Sample }   every state one fewer of fam lit (its first lit)
--   CoordHarnessStadiumSamples.freeze(samples, fam) -> { Sample }    every state showing fam as the first sample does
--   CoordHarnessStadiumSamples.freezePeaks(samples) -> { Sample }   every state's heads lit brighter as the first's (no
--     pointer walking)
--   CoordHarnessStadiumSamples.fewerLights(samples) -> { Sample }    every state one landing light fewer
--   CoordHarnessStadiumSamples.renamed(samples, pattern) -> { Sample }   every state showing pattern instead
--   CoordHarnessStadiumSamples.recolour(samples, fam, index, char, from, to) -> { Sample }   fixture index of fam shown as
--     char on every sample stamped in [from, to) and on the state held at from
--   CoordHarnessStadiumSamples.plant(samples, t, fam, index, char, holdS) -> { Sample }   one sample stamped t, the state
--     held there with fixture index of fam shown as char (Rules.Char), and the state back at t + holdS
local Checks = require("./CoordHarnessStadiumChecks")
local Read = require("./CoordHarnessStadiumRead")
local Judge = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordJudge")
local Rules = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules")
local BuildNames = require("../../../build/BuildNames")

type Sample = Rules.Sample
type Census = Rules.Census
type Dir = Rules.Dir

local R = BuildNames.Rig
local CHAR = Rules.Char
local FAM = Rules.Fam
local RECORD_COS = math.cos(math.rad(Rules.AimRecordDeg))
local FAMILIES = { FAM.Lasers, FAM.Heads, FAM.Strobes, FAM.Led }

local CoordHarnessStadiumSamples = {}

function CoordHarnessStadiumSamples.census(c: Read.Census): Census
	local ids: { [string]: { string } } = {}
	for _, fam in FAMILIES do
		ids[fam] = c.ids[fam] or {}
	end
	return { venue = c.venue, ids = ids }
end

local function chars(lit: { boolean }, white: { boolean }): string
	local out = table.create(#lit)
	for i, on in lit do
		out[i] = if not on then CHAR.Dark elseif white[i] then CHAR.White else CHAR.Lit
	end
	return table.concat(out)
end

-- the directions to write: each lit fixture's that lit since the last frame or turned past the record angle
local function directions(lit: { boolean }, dirs: { [number]: Dir }, last: { [number]: Dir }): { [string]: Dir }
	local out: { [string]: Dir } = {}
	for i, on in lit do
		local d = dirs[i]
		if not on then
			last[i] = nil
		elseif d ~= nil then
			local was = last[i]
			if was == nil or was[1] * d[1] + was[2] * d[2] + was[3] * d[3] < RECORD_COS then
				last[i] = d
				out[tostring(i)] = d
			end
		end
	end
	return out
end

function CoordHarnessStadiumSamples.play(h: Checks.H, fromS: number, toS: number): ({ Sample }, { string })
	local w, census = h.world, h.census
	local dt = Checks.FRAME_DT
	local lastAim: { [number]: Dir } = {}
	local lastHead: { [number]: Dir } = {}
	local out: { Sample } = {}
	local beamPeaks: { string } = {}
	local lenses: { [number]: any } = {}
	for i, head in census.heads do
		local model = w.rig.heads[head.id]
		local pan = if model ~= nil then model:FindFirstChild(R.Pan) else nil
		local tilt = if pan ~= nil then pan:FindFirstChild(R.Tilt) else nil
		lenses[i] = if tilt ~= nil then tilt:FindFirstChild(R.Lens) else nil
	end
	w.seek(fromS - dt)
	local t = fromS
	while t < toS do
		w.frame(t, dt)
		local f = Read.frame(census, w, t)
		local fixtures: { [string]: string } = {}
		for _, fam in FAMILIES do
			fixtures[fam] = chars(f.lit[fam] or {}, f.white[fam] or {})
		end
		local headLit: { boolean } = f.lit[FAM.Heads] or {}
		local levels, opacities = table.create(#headLit, 0), table.create(#headLit, 0)
		for i in headLit do
			local lens = lenses[i]
			levels[i] = if lens ~= nil then 1 - lens.Transparency else 0
			opacities[i] = f.opacity[i] or 0
		end
		table.insert(beamPeaks, Rules.peakSignature(headLit, opacities))
		table.insert(out, {
			t = t,
			at = t,
			pattern = f.pattern,
			stage = f.stage,
			lead = f.lead,
			variant = f.variant,
			reduce = f.reduce,
			fixtures = fixtures,
			peaks = Rules.peakSignature(headLit, levels),
			aims = directions(f.lit[FAM.Lasers] or {}, f.aims, lastAim),
			heading = directions(headLit, f.heading, lastHead),
			lights = f.lights,
			pools = f.pools,
			cones = f.cones,
			owned = f.owned,
		})
		t += dt
	end
	return out, beamPeaks
end

-- either harness's check, as the tally reads it
export type HarnessCheck = { name: string, ok: boolean, detail: string? }
export type Tally = {
	agree: (item: Judge.Item, check: HarnessCheck) -> (),
	oneWay: (item: Judge.Item, check: HarnessCheck) -> (),
	known: (item: Judge.Item) -> (),
	planted: (label: string, item: Judge.Item, has: string) -> (),
	finish: () -> (),
}

local PASS = Rules.Status.Pass
local FAIL = Rules.Status.Fail

function CoordHarnessStadiumSamples.tally(suite: string): Tally
	local passed, failed = 0, 0
	local function line(ok: boolean, label: string, evidence: string)
		passed += if ok then 1 else 0
		failed += if ok then 0 else 1
		print(string.format("%s %s: %s", if ok then "PASS" else "FAIL", label, evidence))
	end
	local function both(item: Judge.Item, check: HarnessCheck): string
		return string.format(
			"rule %s (%s); harness %s %s (%s)",
			item.verdict.status,
			item.verdict.evidence,
			check.name,
			if check.ok then "PASS" else "FAIL",
			check.detail or ""
		)
	end
	return {
		agree = function(item, check)
			local ruled = item.verdict.status == PASS
			line(
				ruled == check.ok and item.verdict.status ~= Rules.Status.NotRun,
				"agree " .. item.check,
				both(item, check)
			)
		end,
		oneWay = function(item, check)
			local ruled = item.verdict.status == PASS
			if check.ok then
				line(ruled, "one way " .. item.check, both(item, check))
			else
				line(true, (if ruled then "COARSER " else "one way ") .. item.check, both(item, check))
			end
		end,
		known = function(item)
			line(item.verdict.status == PASS, "known good " .. item.check, item.verdict.evidence)
		end,
		planted = function(label, item, has)
			local ok = item.verdict.status == FAIL and string.find(item.verdict.evidence, has, 1, true) ~= nil
			line(ok, "planted " .. label .. " " .. item.check, item.verdict.evidence)
		end,
		finish = function()
			print(string.format("%d passed, %d failed", passed, failed))
			if failed > 0 then
				error(suite .. ": " .. failed .. " checks failed")
			end
		end,
	}
end

local function copied(samples: { Sample }, edit: (s: Sample) -> ()): { Sample }
	local out: { Sample } = table.create(#samples)
	for i, s in samples do
		local c = table.clone(s)
		c.fixtures = table.clone(s.fixtures)
		edit(c)
		out[i] = c
	end
	return out
end

function CoordHarnessStadiumSamples.dropOne(samples: { Sample }, fam: string): { Sample }
	return copied(samples, function(s)
		local sig = s.fixtures[fam] or ""
		local at = string.find(sig, "[^" .. CHAR.Dark .. "]")
		if at ~= nil then
			s.fixtures[fam] = string.sub(sig, 1, at - 1) .. CHAR.Dark .. string.sub(sig, at + 1)
		end
	end)
end

function CoordHarnessStadiumSamples.freeze(samples: { Sample }, fam: string): { Sample }
	local first: string = if samples[1] ~= nil then samples[1].fixtures[fam] or "" else ""
	return copied(samples, function(s)
		s.fixtures[fam] = first
	end)
end

function CoordHarnessStadiumSamples.freezePeaks(samples: { Sample }): { Sample }
	local first = if samples[1] ~= nil then samples[1].peaks else ""
	return copied(samples, function(s)
		s.peaks = first
	end)
end

function CoordHarnessStadiumSamples.repeaked(samples: { Sample }, peaks: { string }): { Sample }
	local out: { Sample } = table.create(#samples)
	for i, s in samples do
		local c = table.clone(s)
		c.peaks = peaks[i]
		out[i] = c
	end
	return out
end

function CoordHarnessStadiumSamples.fewerLights(samples: { Sample }): { Sample }
	return copied(samples, function(s)
		s.lights = math.max(s.lights - 1, 0)
	end)
end

function CoordHarnessStadiumSamples.renamed(samples: { Sample }, pattern: string): { Sample }
	return copied(samples, function(s)
		s.pattern = pattern
	end)
end

local function sorted(samples: { Sample }): { Sample }
	table.sort(samples, function(a, b)
		return a.t < b.t
	end)
	return samples
end

function CoordHarnessStadiumSamples.recolour(
	samples: { Sample },
	fam: string,
	index: number,
	char: string,
	from: number,
	to: number
): { Sample }
	local held = Rules.stateAt(samples, from)
	return copied(samples, function(s)
		if (s.t >= from and s.t < to) or (held ~= nil and s.t == held.t) then
			local sig = s.fixtures[fam] or ""
			s.fixtures[fam] = string.sub(sig, 1, index - 1) .. char .. string.sub(sig, index + 1)
		end
	end)
end

function CoordHarnessStadiumSamples.plant(
	samples: { Sample },
	t: number,
	fam: string,
	index: number,
	char: string,
	holdS: number
): { Sample }
	local base = assert(Rules.stateAt(samples, t), "CoordHarnessStadiumSamples.plant: a state at the planted time")
	local one = table.clone(base)
	one.fixtures = table.clone(base.fixtures)
	one.t, one.at = t, t
	local sig = one.fixtures[fam] or ""
	one.fixtures[fam] = string.sub(sig, 1, index - 1) .. char .. string.sub(sig, index + 1)
	local back = table.clone(base)
	back.t, back.at = t + holdS, t + holdS
	local out: { Sample } = table.clone(samples)
	table.insert(out, one)
	table.insert(out, back)
	return sorted(out)
end

return table.freeze(CoordHarnessStadiumSamples)
