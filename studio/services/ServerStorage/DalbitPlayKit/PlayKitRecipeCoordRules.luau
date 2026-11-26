--!strict
-- The coordinated-firing play recipes' sample shape and their count judgements (brief 85, PlayKitRecipesCoord), as pure
-- functions over plain tables, so an offline test drives each one on hand-built samples and on the flags-on harnesses'
-- exports (which write this same shape). A sample is what PlayKitRecipeCoordClient writes each frame the rig's state
-- changed (it keeps no unchanged frame); samples are in time order and a sample holds until the next. Every judgement is
-- a Verdict, a status and the evidence a report prints; a check the live state could not answer (a family's census short
-- of its expected fixtures, a window that never lit one) is NotRun, never Fail.
--   Sample    { t (the song second the rig read this frame), at (the same clock read when sampled; t on a harness),
--               pattern?, stage, lead?, variant? (the rig's coordination attributes), reduce? (the client's REDUCE MOTION
--               setting this frame), fixtures (by family: one character a census fixture, in census order, Char's Dark,
--               Lit or White), peaks (one character a head, Rules.peakSignature), aims (a laser beam's unit direction
--               { x, y, z } in the frame of the part carrying it, by its census index as a decimal string: written when it
--               lit, or turned more than Rules.AimRecordDeg from its last written direction), heading (the same for each
--               head's beam, in the world: heads hang on fixed mounts or rings that only drop), lights, pools, cones, owned
--               (the landing light, PlayKitRecipeCoordLanding's) }
--   Census    { venue, ids (by family: each fixture's id, in signature order) }
--   Rules.Status.<s>      Pass, Fail, NotRun
--   Rules.Fam.<f>         the family keys: Lasers, Heads, Strobes, Led, Pars
--   Rules.Char.<c>        a fixture's character: Dark, Lit, White
--   Rules.AimRecordDeg    the turn past which the sampler writes a beam's direction again
--   Rules.AimToleranceDeg the most a still aim may turn (PlayKitRecipeCoordAims)
-- Helpers the other judgement modules share:
--   Rules.verdict(ok, evidence), Rules.notRun(evidence) -> Verdict
--   Rules.within(samples, from, to), Rules.statesIn(samples, from, to), Rules.stateAt(samples, t)
--   Rules.window(from, to) -> string; Rules.lit(s, fam) and Rules.white(s, fam) -> number; Rules.found(census, fam)
--   Rules.idsOf(census, fam, sig, char?) -> string   the ids of the fixtures lit (or of char) in sig, comma separated
--   Rules.span(samples, fam, from, to) -> (first?, last?)   the first and last song second the family showed lit;
--   Rules.spanText the same as evidence
--   Rules.census(census, fam, want, name) -> Verdict?   NotRun when the family's census is short of want, else nil
--   Rules.angleDeg(a, b) -> number   the angle between two unit directions
--   Rules.carried(from, to, axes) -> Dir?   the unit direction from `from` to `to` (world points) in a carrier's frame whose
--       world axes are axes = { right, up, back } (a CFrame's RightVector, UpVector and -LookVector: its
--       VectorToObjectSpace); nil when the two points meet. The sampler's aim: a beam's start and end, its lens's axes
-- Judgements:
--   Rules.pattern(samples, want, from, to)   the CoordPattern (and variant) the rig showed in [from, to): want's pattern
--       seen and its variant on every sample showing it; with want.thenPattern that pattern seen after it
--   Rules.most(samples, census, fam, want, from, to)   the family's most lit in [from, to) equals want (the pattern's
--       count), naming the first and last lit second and, on a FAIL, the ids lit at the most
--   Rules.rises(samples, census, fam, want, from, to)   the family's lit count goes from its fewest up to want
--   Rules.opens(samples, census, fam, openS, beatS, from, to)   the family first lights within one beat of openS
--   Rules.moves(samples, signature, want, from, to)   the signature takes at least want distinct lit values
--   Rules.peakSignature(lit, levels) -> string   one character a fixture: 0 dark, 1 lit at the lowest level any lit one
--       shows, 2 lit brighter; all lit at one level reads all 1, so a held level never moves
--   Rules.pointer(s) -> string   the heads' peaks while one is lit brighter than the rest, else "" (a held level is no
--       pointer); Rules.family(fam) -> Signature   a family's fixture signature, for moves
--   Rules.console(errors, fragments)   the errors whose text holds one of the fragments
-- Pure Luau: no Roblox API, no Kit (values passed in). Test: tests/playkit_recipe_coord_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipeCoordRules (staged to the client with it). Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules.luau.

export type Dir = { number }
export type Sample = {
	t: number,
	at: number,
	pattern: string?,
	stage: number,
	lead: string?,
	variant: string?,
	reduce: boolean?,
	fixtures: { [string]: string },
	peaks: string,
	aims: { [string]: Dir },
	heading: { [string]: Dir },
	lights: number,
	pools: number,
	cones: number,
	owned: number,
}
export type Census = { venue: string, ids: { [string]: { string } } }
export type Want = { pattern: string, variant: string?, thenPattern: string? }
export type Signature = (s: Sample) -> string
export type Verdict = { status: string, evidence: string }
export type ErrorEntry = { message: string, count: number? }

local STATUS = table.freeze({ Pass = "pass", Fail = "fail", NotRun = "notrun" })
local FAM = table.freeze({ Lasers = "lasers", Heads = "heads", Strobes = "strobes", Led = "led", Pars = "pars" })
local CHAR = table.freeze({ Dark = "0", Lit = "1", White = "2" })
-- peakSignature's characters
local PEAK = table.freeze({ Dark = "0", Low = "1", High = "2" })
local NONE = "none"
local LIST_SEP = ", "
-- the most ids an evidence line names before it counts the rest
local MAX_IDS = 12

local Rules = {}
Rules.Status = STATUS
Rules.Fam = FAM
Rules.Char = CHAR
-- a sampled beam's direction is written again once it turns this far: a fifth of the tolerance, so a slow drift is
-- seen well before it could pass as still
Rules.AimRecordDeg = 0.1
-- a still aim turns no more than this: far above the float noise of a lens frame read each frame (well under 0.001
-- degrees) and a quarter of the smallest turn the calibration plants (2 degrees)
Rules.AimToleranceDeg = 0.5

function Rules.verdict(ok: boolean, evidence: string): Verdict
	return { status = if ok then STATUS.Pass else STATUS.Fail, evidence = evidence }
end

function Rules.notRun(evidence: string): Verdict
	return { status = STATUS.NotRun, evidence = evidence }
end

function Rules.within(samples: { Sample }, from: number, to: number): { Sample }
	local out: { Sample } = {}
	for _, s in samples do
		if s.t >= from and s.t < to then
			table.insert(out, s)
		end
	end
	return out
end

function Rules.stateAt(samples: { Sample }, t: number): Sample?
	local found: Sample? = nil
	for _, s in samples do
		if s.t <= t then
			found = s
		else
			break
		end
	end
	return found
end

function Rules.statesIn(samples: { Sample }, from: number, to: number): { Sample }
	local out = Rules.within(samples, from, to)
	local first = Rules.stateAt(samples, from)
	if first ~= nil and first.t < from then
		table.insert(out, 1, first)
	end
	return out
end

function Rules.window(from: number, to: number): string
	return string.format("%.3f to %.3f s", from, to)
end

local function countOf(sig: string?, lit: boolean, char: string?): number
	if sig == nil then
		return 0
	end
	local n = 0
	for i = 1, #sig do
		local c = string.sub(sig, i, i)
		if (lit and c ~= CHAR.Dark) or c == char then
			n += 1
		end
	end
	return n
end

function Rules.lit(s: Sample, fam: string): number
	return countOf(s.fixtures[fam], true, nil)
end

function Rules.white(s: Sample, fam: string): number
	return countOf(s.fixtures[fam], false, CHAR.White)
end

function Rules.found(census: Census, fam: string): number
	local ids = census.ids[fam]
	return if ids ~= nil then #ids else 0
end

function Rules.idsOf(census: Census, fam: string, sig: string?, char: string?): string
	local ids = census.ids[fam] or {}
	local named: { string } = {}
	local more = 0
	if sig ~= nil then
		for i = 1, #sig do
			local c = string.sub(sig, i, i)
			if (char == nil and c ~= CHAR.Dark) or c == char then
				if #named < MAX_IDS then
					table.insert(named, ids[i] or tostring(i))
				else
					more += 1
				end
			end
		end
	end
	if #named == 0 then
		return NONE
	end
	return table.concat(named, LIST_SEP) .. (if more > 0 then string.format(" and %d more", more) else "")
end

function Rules.span(samples: { Sample }, fam: string, from: number, to: number): (number?, number?)
	local first: number?, last: number? = nil, nil
	for _, s in Rules.statesIn(samples, from, to) do
		if Rules.lit(s, fam) > 0 then
			local at = math.max(s.t, from)
			first = first or at
			last = at
		end
	end
	return first, last
end

local function seconds(t: number?): string
	return if t ~= nil then string.format("%.3f s", t) else NONE
end

function Rules.spanText(samples: { Sample }, fam: string, from: number, to: number): string
	local first, last = Rules.span(samples, fam, from, to)
	return string.format("first lit %s, last lit %s", seconds(first), seconds(last))
end

function Rules.census(census: Census, fam: string, want: number, name: string): Verdict?
	local found = Rules.found(census, fam)
	if found < want or found == 0 then
		return Rules.notRun(
			string.format("%s: the client found %d %s of the %d expected (not streamed in?)", name, found, fam, want)
		)
	end
	return nil
end

function Rules.angleDeg(a: Dir, b: Dir): number
	local dot = a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
	return math.deg(math.acos(math.clamp(dot, -1, 1)))
end

function Rules.carried(from: Dir, to: Dir, axes: { Dir }): Dir?
	local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
	local length = math.sqrt(dx * dx + dy * dy + dz * dz)
	if length == 0 then
		return nil
	end
	dx, dy, dz = dx / length, dy / length, dz / length
	local out: Dir = table.create(3)
	for i, axis in axes do
		out[i] = dx * axis[1] + dy * axis[2] + dz * axis[3]
	end
	return out
end

function Rules.pattern(samples: { Sample }, want: Want, from: number, to: number): Verdict
	local states = Rules.statesIn(samples, from, to)
	local firstAt: number? = nil
	local thenAt: number? = nil
	local variants: { [string]: boolean } = {}
	local seen: { string } = {}
	local lastLabel = ""
	for _, s in states do
		if s.pattern == want.pattern then
			firstAt = firstAt or s.t
			variants[s.variant or NONE] = true
		elseif want.thenPattern ~= nil and s.pattern == want.thenPattern and firstAt ~= nil and thenAt == nil then
			thenAt = s.t
		end
		local label = string.format("%s(stage %d)", tostring(s.pattern), s.stage)
		if label ~= lastLabel then
			table.insert(seen, label .. string.format("@%.2f", s.t))
			lastLabel = label
		end
	end
	local listed = table.concat(seen, LIST_SEP)
	if firstAt == nil then
		return Rules.verdict(
			false,
			string.format("%s never showed in %s; saw: %s", want.pattern, Rules.window(from, to), listed)
		)
	end
	local wantVariant = want.variant or NONE
	local names: { string } = {}
	for name in variants do
		table.insert(names, name)
	end
	table.sort(names)
	if #names ~= 1 or names[1] ~= wantVariant then
		return Rules.verdict(
			false,
			string.format(
				"%s showed variant %s, not %s (%s)",
				want.pattern,
				table.concat(names, "/"),
				wantVariant,
				listed
			)
		)
	end
	if want.thenPattern ~= nil and thenAt == nil then
		return Rules.verdict(
			false,
			string.format(
				"%s never followed %s in %s; saw: %s",
				want.thenPattern,
				want.pattern,
				Rules.window(from, to),
				listed
			)
		)
	end
	return Rules.verdict(
		true,
		string.format("%s variant %s in %s; saw: %s", want.pattern, wantVariant, Rules.window(from, to), listed)
	)
end

function Rules.most(samples: { Sample }, census: Census, fam: string, want: number, from: number, to: number): Verdict
	local short = Rules.census(census, fam, want, fam)
	if short ~= nil then
		return short
	end
	local most: number, at: Sample? = 0, nil
	for _, s in Rules.statesIn(samples, from, to) do
		local n = Rules.lit(s, fam)
		if n > most then
			most, at = n, s
		end
	end
	local evidence = string.format(
		"%s: most lit %d (the pattern's %d) of %d found in %s; %s",
		fam,
		most,
		want,
		Rules.found(census, fam),
		Rules.window(from, to),
		Rules.spanText(samples, fam, from, to)
	)
	if most ~= want and at ~= nil then
		evidence ..= string.format("; lit at the most (%.3f s): %s", at.t, Rules.idsOf(census, fam, at.fixtures[fam]))
	end
	return Rules.verdict(most == want, evidence)
end

function Rules.rises(samples: { Sample }, census: Census, fam: string, want: number, from: number, to: number): Verdict
	local short = Rules.census(census, fam, want, fam)
	if short ~= nil then
		return short
	end
	local fewest, most, mostAt = math.huge, 0, from
	for _, s in Rules.statesIn(samples, from, to) do
		local n = Rules.lit(s, fam)
		fewest = math.min(fewest, n)
		if n > most then
			most, mostAt = n, math.max(s.t, from)
		end
	end
	return Rules.verdict(
		most > fewest and most == want,
		string.format(
			"%s lit across %s: fewest %s, most %d at %.3f s (the pattern's %d of %d found)",
			fam,
			Rules.window(from, to),
			tostring(fewest),
			most,
			mostAt,
			want,
			Rules.found(census, fam)
		)
	)
end

function Rules.opens(
	samples: { Sample },
	census: Census,
	fam: string,
	openS: number,
	beatS: number,
	from: number,
	to: number
): Verdict
	if Rules.found(census, fam) == 0 then
		return Rules.notRun(string.format("no %s fixture was found on the client", fam))
	end
	local first = Rules.span(samples, fam, from, to)
	if first == nil then
		return Rules.verdict(
			false,
			string.format("no %s lit in %s; the pattern opens them at %.3f s", fam, Rules.window(from, to), openS)
		)
	end
	return Rules.verdict(
		math.abs(first - openS) <= beatS,
		string.format(
			"%s first lit %.3f s; the pattern opens them at %.3f s (one beat %.3f s)",
			fam,
			first,
			openS,
			beatS
		)
	)
end

function Rules.moves(samples: { Sample }, signature: Signature, want: number, from: number, to: number): Verdict
	local seen: { [string]: boolean } = {}
	local count = 0
	for _, s in Rules.statesIn(samples, from, to) do
		local sig = signature(s)
		if seen[sig] == nil and countOf(sig, true, nil) > 0 then
			seen[sig] = true
			count += 1
		end
	end
	return Rules.verdict(
		count >= want,
		string.format(
			"the lit fixtures took %d distinct sets (the pattern's %d) in %s",
			count,
			want,
			Rules.window(from, to)
		)
	)
end

function Rules.peakSignature(lit: { boolean }, levels: { number }): string
	local lowest = math.huge
	for i, on in lit do
		if on then
			lowest = math.min(lowest, levels[i])
		end
	end
	local out = table.create(#lit)
	for i, on in lit do
		out[i] = if not on then PEAK.Dark elseif levels[i] > lowest then PEAK.High else PEAK.Low
	end
	return table.concat(out)
end

function Rules.pointer(s: Sample): string
	return if string.find(s.peaks, PEAK.High, 1, true) ~= nil then s.peaks else ""
end

function Rules.family(fam: string): Signature
	return function(s: Sample): string
		return s.fixtures[fam] or ""
	end
end

function Rules.console(errors: { ErrorEntry }, fragments: { string }): Verdict
	local ours: { string } = {}
	for _, e in errors do
		for _, fragment in fragments do
			if string.find(e.message, fragment, 1, true) ~= nil then
				table.insert(ours, e.message)
				break
			end
		end
	end
	if #ours > 0 then
		return Rules.verdict(
			false,
			string.format("%d errors from the coordination scripts: %s", #ours, table.concat(ours, " | "))
		)
	end
	return Rules.verdict(
		true,
		string.format("%d errors in all, none from %s", #errors, table.concat(fragments, LIST_SEP))
	)
end

return table.freeze(Rules)
