--!strict
-- The coordinated-firing play recipes' judgements (brief 85, PlayKitRecipesCoord): what a client's samples of the rig must
-- show for each checklist row to pass, as pure functions over plain tables, so an offline test drives each one. A sample is
-- what PlayKitRecipeCoordClient writes each frame the rig's state changed (it keeps no unchanged frame): the song second
-- the lights follow, the rig's coordination attributes and, per fixture family, how many fixtures are lit, how many show
-- white, and which. Samples are in time order; a sample holds until the next. Every judgement is a Verdict, a status and the
-- evidence a report prints; a check the live state could not answer (no fixture of a family found, a window that never lit
-- one) is NotRun, never Fail.
--   Sample    { t, pattern?, stage, lead?, variant?, lasers, heads, strobes, led, whiteLasers, whiteHeads, whiteStrobes,
--               whiteLed, edges (strobe on-edges since the last sample), sigLasers, sigHeads, sigStrobes (a character a
--               fixture, 1 lit, 0 dark), sigHeadPeaks (a character a head: 0 dark, 1 lit at the heads' lowest lit level, 2
--               lit brighter, Rules.peakSignature), aimMoved (lit beams whose end moved since they lit), lights (landing lights on),
--               pools (drawn pools visible), cones (heads lit that can draw a pool: the stadium's lit cones),
--               owned (heads whose own lens light is off with the head lit) }
--   Census    { lasers, heads, strobes, led, pools }: how many fixtures of each family the client found
--   Rules.Status.<s>                       Pass, Fail, NotRun
--   Rules.pattern(samples, want, from, to) the CoordPattern (and variant) the rig showed in [from, to): `want`'s pattern seen,
--                                          and its variant on every sample showing that pattern; with want.thenPattern
--                                          the then pattern seen after it
--   Rules.Family.<f>, Rules.Signature.<f>  Lasers, Heads and Strobes: a family's readings (name, lit, white, found) and the
--                                          signature of the fixtures it has lit, for moves; Signature.HeadPeaks the heads
--                                          lit brighter than the rest (a pointer that walks by level, every head lit)
--   Rules.peakSignature(lit, levels)       one character a fixture: 0 dark, 1 lit at the lowest level any lit one shows, 2
--                                          lit brighter; all lit at one level reads all 1, so a held level never moves
--   Rules.litIn(samples, census, family, from, to)   the family's fixtures lit in [from, to): its count's most, NotRun when
--                                          the census found none
--   Rules.rises(samples, census, family, from, to)   the family's lit count in [from, to) goes up from its fewest (rows laid)
--   Rules.follows(samples, census, family, after, from, to)  the family first lights no earlier than `after`'s first light
--   Rules.moves(samples, signature, from, to)  the signature (Rules.Signature.Lasers ...) takes two or more values in [from, to)
--   Rules.aimsStill(samples, from, to)     no lit laser's end moved in [from, to) inside a pattern: a sample showing another
--                                          pattern than the one before it is the handover between patterns (one look
--                                          replacing another on the phrase line), and its moves are not the pattern's
--   Rules.blackBeat(samples, from, to)     lasers, heads and strobes are all dark in the last beat [from, to): every sample in
--                                          it, and the state just before `to`
--   Rules.whiteHit(samples, census, from, to)  lasers, heads and strobes each show white in [from, to), the one beat
--   Rules.calm(samples, from, to)          no strobe on-edge, no strobe lit and no white of any family in [from, to), the REDUCE
--                                          MOTION form; NotRun when no pattern was seen
--   Rules.landing(samples, census, budget, from, to)  landing lights on never above `budget`, some on in [from, to), and
--                                          the drawn pools and the lens lights consistent with them (below); NotRun
--                                          with none on, naming the most heads lit in the window (none lit: no spot to
--                                          land; some lit: the lights themselves stayed dark)
--   Rules.console(errors, fragments)       the errors whose text holds one of the fragments (PlayKitNoise's error entries)
-- Landing, by venue: with drawn pools (`pools` in the census) a lit head has a real light or a pool, never both, so
-- pools + lights is at most the heads lit (`cones`); without drawn pools (ECLIPSE) a real light takes the head's own
-- lens light, so the heads lit with theirs off (`owned`) equal the lights.
-- Pure Luau: no Roblox API, no Kit (values passed in). Test: tests/playkit_recipe_coord_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipeCoordRules. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules.luau.

export type Sample = {
	t: number,
	pattern: string?,
	stage: number,
	lead: string?,
	variant: string?,
	lasers: number,
	heads: number,
	strobes: number,
	led: number,
	whiteLasers: number,
	whiteHeads: number,
	whiteStrobes: number,
	whiteLed: number,
	edges: number,
	sigLasers: string,
	sigHeads: string,
	sigStrobes: string,
	sigHeadPeaks: string,
	aimMoved: number,
	lights: number,
	pools: number,
	cones: number,
	owned: number,
}
export type Census = { lasers: number, heads: number, strobes: number, led: number, pools: number }
export type Want = { pattern: string, variant: string?, thenPattern: string? }
-- a fixture family's readings: its name, how many of it are lit and show white on a sample, and how many the census found
export type Family = {
	name: string,
	lit: (s: Sample) -> number,
	white: (s: Sample) -> number,
	found: (c: Census) -> number,
}
export type Signature = (s: Sample) -> string
export type Verdict = { status: string, evidence: string }
export type ErrorEntry = { message: string, count: number? }

local STATUS = table.freeze({ Pass = "pass", Fail = "fail", NotRun = "notrun" })
-- each family's readings
local FAMILY = table.freeze({
	Lasers = table.freeze({
		name = "lasers",
		lit = function(s: Sample): number
			return s.lasers
		end,
		white = function(s: Sample): number
			return s.whiteLasers
		end,
		found = function(c: Census): number
			return c.lasers
		end,
	}),
	Heads = table.freeze({
		name = "heads",
		lit = function(s: Sample): number
			return s.heads
		end,
		white = function(s: Sample): number
			return s.whiteHeads
		end,
		found = function(c: Census): number
			return c.heads
		end,
	}),
	Strobes = table.freeze({
		name = "strobes",
		lit = function(s: Sample): number
			return s.strobes
		end,
		white = function(s: Sample): number
			return s.whiteStrobes
		end,
		found = function(c: Census): number
			return c.strobes
		end,
	}),
})
-- the signatures a family's lit fixtures make, for moves
local SIGNATURE = table.freeze({
	Lasers = function(s: Sample): string
		return s.sigLasers
	end,
	Heads = function(s: Sample): string
		return s.sigHeads
	end,
	Strobes = function(s: Sample): string
		return s.sigStrobes
	end,
	HeadPeaks = function(s: Sample): string
		return s.sigHeadPeaks
	end,
})
-- peakSignature's characters
local PEAK = table.freeze({ Dark = "0", Low = "1", High = "2" })

local Rules = {}
Rules.Status = STATUS
Rules.Family = FAMILY
Rules.Signature = SIGNATURE

local function verdict(ok: boolean, evidence: string): Verdict
	return { status = if ok then STATUS.Pass else STATUS.Fail, evidence = evidence }
end

local function notRun(evidence: string): Verdict
	return { status = STATUS.NotRun, evidence = evidence }
end

-- the samples that fall in [from, to): their own time inside it
local function within(samples: { Sample }, from: number, to: number): { Sample }
	local out: { Sample } = {}
	for _, s in samples do
		if s.t >= from and s.t < to then
			table.insert(out, s)
		end
	end
	return out
end

-- the sample in force at time t: the last one at or before it
local function stateAt(samples: { Sample }, t: number): Sample?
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

-- every state seen in [from, to): the one in force at `from`, then the samples inside
local function statesIn(samples: { Sample }, from: number, to: number): { Sample }
	local out = within(samples, from, to)
	local first = stateAt(samples, from)
	if first ~= nil and first.t < from then
		table.insert(out, 1, first)
	end
	return out
end

local function window(from: number, to: number): string
	return string.format("%.3f to %.3f s", from, to)
end

function Rules.pattern(samples: { Sample }, want: Want, from: number, to: number): Verdict
	local states = statesIn(samples, from, to)
	local firstAt: number? = nil
	local thenAt: number? = nil
	local variants: { [string]: boolean } = {}
	local NONE = "none"
	for _, s in states do
		if s.pattern == want.pattern then
			if firstAt == nil then
				firstAt = s.t
			end
			variants[s.variant or NONE] = true
		elseif want.thenPattern ~= nil and s.pattern == want.thenPattern and firstAt ~= nil and thenAt == nil then
			thenAt = s.t
		end
	end
	local seen: { string } = {}
	for _, s in states do
		table.insert(seen, string.format("%s@%.2f(stage %d)", tostring(s.pattern), s.t, s.stage))
	end
	local listed = table.concat(seen, ", ")
	if firstAt == nil then
		return verdict(false, string.format("%s never showed in %s; saw: %s", want.pattern, window(from, to), listed))
	end
	local wantVariant = want.variant or NONE
	local clean = true
	for name in variants do
		if name ~= wantVariant then
			clean = false
		end
	end
	if not clean then
		local names: { string } = {}
		for name in variants do
			table.insert(names, name)
		end
		table.sort(names)
		return verdict(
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
		return verdict(
			false,
			string.format(
				"%s never followed %s in %s; saw: %s",
				want.thenPattern,
				want.pattern,
				window(from, to),
				listed
			)
		)
	end
	return verdict(
		true,
		string.format("%s variant %s in %s; saw: %s", want.pattern, wantVariant, window(from, to), listed)
	)
end

function Rules.litIn(samples: { Sample }, census: Census, family: Family, from: number, to: number): Verdict
	local found = family.found(census)
	if found == 0 then
		return notRun(string.format("no %s fixture was found on the client", family.name))
	end
	local most = 0
	for _, s in statesIn(samples, from, to) do
		most = math.max(most, family.lit(s))
	end
	return verdict(most > 0, string.format("most %s lit of %d in %s: %d", family.name, found, window(from, to), most))
end

function Rules.rises(samples: { Sample }, census: Census, family: Family, from: number, to: number): Verdict
	local found = family.found(census)
	if found == 0 then
		return notRun(string.format("no %s fixture was found on the client", family.name))
	end
	local fewest, most = math.huge, 0
	for _, s in statesIn(samples, from, to) do
		fewest = math.min(fewest, family.lit(s))
		most = math.max(most, family.lit(s))
	end
	return verdict(
		most > fewest,
		string.format("%s lit across %s: fewest %s, most %d", family.name, window(from, to), tostring(fewest), most)
	)
end

local function firstLit(samples: { Sample }, litOf: (s: Sample) -> number, from: number, to: number): number?
	for _, s in statesIn(samples, from, to) do
		if litOf(s) > 0 then
			return math.max(s.t, from)
		end
	end
	return nil
end

function Rules.follows(
	samples: { Sample },
	census: Census,
	family: Family,
	after: Family,
	from: number,
	to: number
): Verdict
	if family.found(census) == 0 or after.found(census) == 0 then
		return notRun(string.format("no %s or %s fixture was found on the client", family.name, after.name))
	end
	local lead = firstLit(samples, after.lit, from, to)
	local own = firstLit(samples, family.lit, from, to)
	if lead == nil then
		return notRun(string.format("no %s lit in %s, so none to follow", after.name, window(from, to)))
	elseif own == nil then
		return notRun(
			string.format("no %s lit in %s (the %s lit at %.3f s)", family.name, window(from, to), after.name, lead)
		)
	end
	return verdict(own >= lead, string.format("%s first lit %.3f s, %s %.3f s", family.name, own, after.name, lead))
end

function Rules.moves(samples: { Sample }, signature: Signature, from: number, to: number): Verdict
	local seen: { [string]: boolean } = {}
	local count = 0
	for _, s in statesIn(samples, from, to) do
		local sig = signature(s)
		if seen[sig] == nil then
			seen[sig] = true
			count += 1
		end
	end
	return verdict(count >= 2, string.format("the lit fixtures took %d patterns in %s", count, window(from, to)))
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

function Rules.aimsStill(samples: { Sample }, from: number, to: number): Verdict
	local moved, handover = 0, 0
	local before: Sample? = nil
	for _, s in samples do
		if s.t >= from and s.t < to then
			if before ~= nil and before.pattern ~= s.pattern then
				handover += s.aimMoved
			else
				moved += s.aimMoved
			end
		end
		before = s
	end
	return verdict(
		moved == 0,
		string.format(
			"%d lit beam ends moved inside a pattern in %s (%d at a pattern handover, not the pattern's)",
			moved,
			window(from, to),
			handover
		)
	)
end

function Rules.blackBeat(samples: { Sample }, from: number, to: number): Verdict
	local inside = within(samples, from, to)
	local last: Sample? = nil
	for _, s in samples do
		if s.t < to then
			last = s
		end
	end
	local lit = 0
	for _, s in inside do
		lit = math.max(lit, s.lasers + s.heads + s.strobes)
	end
	local before = if last ~= nil then last.lasers + last.heads + last.strobes else 0
	if last == nil then
		return notRun("no sample before the drop")
	end
	return verdict(
		lit == 0 and before == 0,
		string.format(
			"most fixtures lit (lasers, heads and strobes) in the last beat %s: %d, just before the downbeat: %d",
			window(from, to),
			lit,
			before
		)
	)
end

function Rules.whiteHit(samples: { Sample }, census: Census, from: number, to: number): Verdict
	local families = { FAMILY.Lasers, FAMILY.Heads, FAMILY.Strobes }
	local parts: { string } = {}
	local missing: { string } = {}
	for _, family in families do
		if family.found(census) == 0 then
			return notRun(string.format("no %s fixture was found on the client", family.name))
		end
		local first: number? = nil
		for _, s in statesIn(samples, from, to) do
			if first == nil and family.white(s) > 0 then
				first = math.max(s.t, from)
			end
		end
		if first == nil then
			table.insert(missing, family.name)
		else
			table.insert(parts, string.format("%s %.3f s", family.name, first))
		end
	end
	if #missing > 0 then
		return verdict(
			false,
			string.format("no white from %s in the beat %s", table.concat(missing, ", "), window(from, to))
		)
	end
	return verdict(
		true,
		string.format("white first seen, one beat %s: %s", window(from, to), table.concat(parts, ", "))
	)
end

function Rules.calm(samples: { Sample }, from: number, to: number): Verdict
	local shown = false
	local edges, strobes, white = 0, 0, 0
	for _, s in within(samples, from, to) do
		edges += s.edges
	end
	for _, s in statesIn(samples, from, to) do
		shown = shown or s.pattern ~= nil
		strobes = math.max(strobes, s.strobes)
		white = math.max(white, s.whiteLasers + s.whiteHeads + s.whiteStrobes + s.whiteLed)
	end
	if not shown then
		return notRun(
			string.format("no pattern showed in %s, so there is no REDUCE MOTION form to read", window(from, to))
		)
	end
	return verdict(
		edges == 0 and strobes == 0 and white == 0,
		string.format(
			"%s: strobe on-edges %d, most strobes lit %d, most white fixtures %d",
			window(from, to),
			edges,
			strobes,
			white
		)
	)
end

function Rules.landing(samples: { Sample }, census: Census, budget: number, from: number, to: number): Verdict
	local drawn = census.pools > 0
	local most, held, headsLit = 0, 0, 0
	local broken: string? = nil
	for _, s in statesIn(samples, from, to) do
		most = math.max(most, s.lights)
		headsLit = math.max(headsLit, s.heads)
		if s.lights > budget then
			broken = broken
				or string.format("%d landing lights on at %.3f s, over the budget %d", s.lights, s.t, budget)
		end
		if s.lights > 0 then
			held += 1
			if drawn and s.pools + s.lights > s.cones then
				broken = broken
					or string.format(
						"%d pools and %d lights for %d heads lit with a pool at %.3f s: a pool is drawn under a real light",
						s.pools,
						s.lights,
						s.cones,
						s.t
					)
			elseif not drawn and s.owned ~= s.lights then
				broken = broken
					or string.format(
						"%d lights on, %d lit heads with their own lens light off at %.3f s",
						s.lights,
						s.owned,
						s.t
					)
			end
		end
	end
	if most == 0 then
		return notRun(
			string.format(
				"no landing light was on in %s; most heads lit %d of %d",
				window(from, to),
				headsLit,
				census.heads
			)
		)
	end
	if broken ~= nil then
		return verdict(false, broken)
	end
	return verdict(
		true,
		string.format("most landing lights %d of budget %d over %d states in %s", most, budget, held, window(from, to))
	)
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
		return verdict(
			false,
			string.format("%d errors from the coordination scripts: %s", #ours, table.concat(ours, " | "))
		)
	end
	return verdict(true, string.format("%d errors in all, none from %s", #errors, table.concat(fragments, ", ")))
end

return table.freeze(Rules)
