--!strict
-- The coordinated-firing play recipes' beat judgements (brief 85, PlayKitRecipesCoord): the black beat before a drop, the
-- white hit on its downbeat and the REDUCE MOTION form, each judged per fixture family over PlayKitRecipeCoordRules'
-- samples, so a FAIL names the family, how many of it, which fixtures and when. Pure functions over plain tables.
--   Beat.blackBeat(samples, census, fams, from, to) -> Verdict
--     every family in fams dark on every sample written in [from, to) and on the state in force just before `to`;
--     evidence per family: the most lit, the first and last lit second, and the ids lit at the most; then each sample's
--     song second in the beat (t, and at, the same clock when sampled)
--   Beat.whiteHit(samples, census, want, from, to) -> Verdict
--     each family of want ({ [fam]: count }, the pattern's white count) shows that many white in [from, to), the one beat;
--     NotRun when a family's census is short of its count
--   Beat.noWhite(samples, census, fam, from, to, excused?) -> Verdict
--     no fixture of fam shows white on any state in [from, to) (BURST after its hit: the heads bump in the track's colours,
--     so a white head there is a second show's drop flash, ClubRig's), judged on the samples stamped in the window (a
--     sample stamped before from is the hit's, even a frame before; one stamped in it is a flash, even a frame late),
--     or the state held from before when none is stamped there; excused ({ [index]: true }, nil: none) the fixtures
--     not judged (a special moment's heads, Beat.momentHeads); evidence: the most white, when and which, and with
--     excused "moment heads excluded: N" and their ids
--   Beat.momentHeads(samples, census, fam, from, want) -> ({ [index]: true }?, Verdict?)
--     the fixtures of fam lit on the first sample stamped at or after from (the stadium's BURST: a peak drop's special
--     moment takes the heads from the stage after the hit, brief 85 item 24, lighting its MomentPools heads and darkening
--     the rest); nil and a Fail verdict when that sample lights other than want of them, or NotRun with none stamped
--   Beat.calm(samples, census, fams, from, to) -> Verdict
--     the REDUCE MOTION form: no strobe on-edge (a strobe dark on one sample and lit on the next), no strobe lit and no
--     white of any family in fams; Fail when no pattern showed (the recipe runs it with the pattern flag on, over a window
--     the data plays a pattern in, so the slot's reduced form never played); NotRun with no sample, or when the client
--     read REDUCE MOTION off on any sample
-- Test: tests/playkit_recipe_coord_beat.luau. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitRecipeCoordBeat. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordBeat.luau.
local Rules = require("./PlayKitRecipeCoordRules")

type Sample = Rules.Sample
type Census = Rules.Census
type Verdict = Rules.Verdict

local FAM = Rules.Fam
local CHAR = Rules.Char
local PART_SEP = "; "

local Beat = {}

-- each sample's song second in [from, to), and the clock read when sampled
local function times(samples: { Sample }, from: number, to: number): string
	local out: { string } = {}
	for _, s in Rules.within(samples, from, to) do
		table.insert(out, string.format("%.3f/%.3f", s.t, s.at))
	end
	return "samples (t/at): " .. (if #out > 0 then table.concat(out, " ") else "none")
end

function Beat.blackBeat(samples: { Sample }, census: Census, fams: { string }, from: number, to: number): Verdict
	local last: Sample? = nil
	for _, s in samples do
		if s.t < to then
			last = s
		end
	end
	if last == nil then
		return Rules.notRun("no sample before the drop")
	end
	local inside = Rules.within(samples, from, to)
	table.insert(inside, last)
	local parts: { string } = {}
	local clean = true
	for _, fam in fams do
		local most: number, at: Sample? = 0, nil
		local first: number?, final: number? = nil, nil
		for _, s in inside do
			local n = Rules.lit(s, fam)
			if n > 0 then
				first = if first == nil then s.t else math.min(first, s.t)
				final = if final == nil then s.t else math.max(final, s.t)
			end
			if n > most then
				most, at = n, s
			end
		end
		clean = clean and most == 0
		local part = string.format("%s %d lit of %d", fam, most, Rules.found(census, fam))
		if at ~= nil and first ~= nil and final ~= nil then
			part ..= string.format(
				" (first %.3f s, last %.3f s: %s)",
				first,
				final,
				Rules.idsOf(census, fam, at.fixtures[fam])
			)
		end
		table.insert(parts, part)
	end
	return Rules.verdict(
		clean,
		string.format(
			"the last beat %s: %s; %s",
			Rules.window(from, to),
			table.concat(parts, PART_SEP),
			times(samples, from, to)
		)
	)
end

function Beat.whiteHit(
	samples: { Sample },
	census: Census,
	want: { [string]: number },
	from: number,
	to: number
): Verdict
	local parts: { string } = {}
	local ok = true
	local fams: { string } = {}
	for fam in want do
		table.insert(fams, fam)
	end
	table.sort(fams)
	for _, fam in fams do
		local short = Rules.census(census, fam, want[fam], fam)
		if short ~= nil then
			return short
		end
		local most, first = 0, nil :: number?
		local mostAt: Sample? = nil
		for _, s in Rules.within(samples, from, to) do
			local n = Rules.white(s, fam)
			if n > 0 and first == nil then
				first = s.t
			end
			if n > most then
				most, mostAt = n, s
			end
		end
		ok = ok and most == want[fam]
		local part = string.format(
			"%s %d white (the pattern's %d of %d found), first %s",
			fam,
			most,
			want[fam],
			Rules.found(census, fam),
			if first ~= nil then string.format("%.3f s", first) else "never"
		)
		if most ~= want[fam] and mostAt ~= nil then
			part ..= ", not white at the most: " .. Rules.idsOf(census, fam, mostAt.fixtures[fam], CHAR.Lit)
		end
		table.insert(parts, part)
	end
	return Rules.verdict(
		ok,
		string.format(
			"the hit's beat %s: %s; %s",
			Rules.window(from, to),
			table.concat(parts, PART_SEP),
			times(samples, from, to)
		)
	)
end

-- sig with the excused fixtures shown dark
local function unexcused(sig: string?, excused: { [number]: boolean }?): string?
	if sig == nil or excused == nil then
		return sig
	end
	local out = table.create(#sig)
	for i = 1, #sig do
		out[i] = if excused[i] then CHAR.Dark else string.sub(sig, i, i)
	end
	return table.concat(out)
end

function Beat.momentHeads(
	samples: { Sample },
	census: Census,
	fam: string,
	from: number,
	want: number
): ({ [number]: boolean }?, Verdict?)
	local first: Sample? = nil
	for _, s in samples do
		if s.t >= from and (first == nil or s.t < first.t) then
			first = s
		end
	end
	if first == nil then
		return nil, Rules.notRun(string.format("no sample at or after %.3f s to find the moment's %s", from, fam))
	end
	local sig = first.fixtures[fam] or ""
	local lit: { [number]: boolean } = {}
	local n = 0
	for i = 1, #sig do
		if string.sub(sig, i, i) ~= CHAR.Dark then
			lit[i] = true
			n += 1
		end
	end
	if n ~= want then
		return nil,
			Rules.verdict(
				false,
				string.format(
					"the moment's %s at %.3f s: %d lit (its MomentPools %d): %s",
					fam,
					first.t,
					n,
					want,
					Rules.idsOf(census, fam, sig)
				)
			)
	end
	return lit, nil
end

function Beat.noWhite(
	samples: { Sample },
	census: Census,
	fam: string,
	from: number,
	to: number,
	excused: { [number]: boolean }?
): Verdict
	if Rules.found(census, fam) == 0 then
		return Rules.notRun(string.format("no %s fixture was found on the client", fam))
	end
	local most, first, last = 0, nil :: number?, nil :: number?
	local states = Rules.within(samples, from, to)
	local held = Rules.stateAt(samples, from)
	if #states == 0 and held ~= nil then
		states = { held }
	end
	local atSig: string? = nil
	for _, s in states do
		local sig = unexcused(s.fixtures[fam], excused)
		local n = 0
		if sig ~= nil then
			for i = 1, #sig do
				n += if string.sub(sig, i, i) == CHAR.White then 1 else 0
			end
		end
		if n > 0 then
			local t = math.max(s.t, from)
			first = first or t
			last = t
		end
		if n > most then
			most, atSig = n, sig
		end
	end
	local evidence =
		string.format("%s white in %s: most %d of %d", fam, Rules.window(from, to), most, Rules.found(census, fam))
	if atSig ~= nil and first ~= nil and last ~= nil then
		evidence ..= string.format(
			", first %.3f s, last %.3f s: %s",
			first,
			last,
			Rules.idsOf(census, fam, atSig, CHAR.White)
		)
	end
	if excused ~= nil then
		local names: { string } = {}
		local ids = census.ids[fam] or {}
		for i in excused do
			table.insert(names, ids[i] or tostring(i))
		end
		table.sort(names)
		evidence ..= string.format("; moment heads excluded: %d (%s)", #names, table.concat(names, ", "))
	end
	return Rules.verdict(most == 0, evidence .. "; " .. times(samples, from, to))
end

-- the strobes' on-edges over consecutive states: a strobe dark on one and lit on the next
local function edges(states: { Sample }): (number, string?)
	local count, first = 0, nil :: string?
	for i = 2, #states do
		local was, now = states[i - 1].fixtures[FAM.Strobes], states[i].fixtures[FAM.Strobes]
		if was ~= nil and now ~= nil then
			for k = 1, #now do
				if string.sub(was, k, k) == CHAR.Dark and string.sub(now, k, k) ~= CHAR.Dark then
					count += 1
					first = first or string.format("%.3f s", states[i].t)
				end
			end
		end
	end
	return count, first
end

function Beat.calm(samples: { Sample }, census: Census, fams: { string }, from: number, to: number): Verdict
	local states = Rules.statesIn(samples, from, to)
	if #states == 0 then
		return Rules.notRun(string.format("no sample in %s", Rules.window(from, to)))
	end
	local shown = false
	for _, s in states do
		shown = shown or s.pattern ~= nil
		if s.reduce ~= true then
			return Rules.notRun(
				string.format("the client read REDUCE MOTION %s at %.3f s, not on", tostring(s.reduce), s.t)
			)
		end
	end
	if not shown then
		return Rules.verdict(
			false,
			string.format(
				"REDUCE MOTION on and no pattern showed in %s: the slot's reduced form never played",
				Rules.window(from, to)
			)
		)
	end
	local onEdges, firstEdge = edges(states)
	local strobes = 0
	local parts: { string } = {}
	local whiteAll = 0
	for _, fam in fams do
		local most = 0
		local at: Sample? = nil
		for _, s in states do
			local n = Rules.white(s, fam)
			if n > most then
				most, at = n, s
			end
			if fam == FAM.Strobes then
				strobes = math.max(strobes, Rules.lit(s, fam))
			end
		end
		whiteAll += most
		local part = string.format("%s white %d", fam, most)
		if at ~= nil then
			part ..= string.format(" at %.3f s (%s)", at.t, Rules.idsOf(census, fam, at.fixtures[fam], CHAR.White))
		end
		table.insert(parts, part)
	end
	return Rules.verdict(
		onEdges == 0 and strobes == 0 and whiteAll == 0,
		string.format(
			"%s, REDUCE MOTION read on at every sample: strobe on-edges %d (first %s), most strobes lit %d; %s",
			Rules.window(from, to),
			onEdges,
			firstEdge or "none",
			strobes,
			table.concat(parts, PART_SEP)
		)
	)
end

return table.freeze(Beat)
