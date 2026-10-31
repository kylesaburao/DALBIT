-- ECLIPSE's B2B schedule (brief 18 item 14): when the primary DJ hands over and who is primary at each moment. Pure
-- Luau, plain numbers and tables, so ClubLife runs it on the server and the offline tests (studio/club/tests/b2b.luau)
-- drive it. cfg is Kit.ClubLife.B2B (PhraseBeats, HandoverPhrases, TempoRange, NominalBpm).
--
-- A phrase is PhraseBeats beats (8 bars of 4/4) at the track's tempo. The tempo, in order of preference:
--   1. a beat period passed in (seconds a beat), when one is known;
--   2. from the track's cue map (ClubCues.parse's cues): the median spacing of its consecutive drop entries is taken
--      as a whole phrase count, so PhraseBeats * 60 / spacing is doubled or halved into TempoRange (one octave, so the
--      fold is unique); a map needs two drops for it;
--   3. NominalBpm.
-- The phrase grid: with drop entries, every drop is a phrase boundary, and the grid runs a phrase at a time from
-- each drop to the next (a grid point under half a phrase before the next drop gives way to it, so each drop
-- re-aligns the grid) and back from the first drop toward the start (none under half a phrase from the start); a drop
-- under half a phrase after the one before is the same boundary. Without drops the grid runs from the track's start.
-- Break, burst and build entries mark energy within a phrase and leave the grid alone.
-- The handovers in a track: every HandoverPhrases-th boundary from its start, except one with under a phrase of the
-- track left (the track change hands over then). A track change is itself a handover, so the count starts again.
-- The rotation: round-robin in a fixed order (Hina, then the B2B DJs as listed): the next primary is the one who has
-- waited longest, so nobody is primary twice running while two or more DJs are in the booth; alone, a DJ stays.
--
--   B2B.drops(cues)                               -- the drop entries' times, sorted
--   B2B.tempo(cues, cfg)                          -- BPM from the map's drop spacing, or nil (fewer than two drops)
--   B2B.phrase(bpm, cfg)                          -- seconds a phrase lasts at bpm
--   B2B.boundaries(length, drops, phrase)         -- the phrase boundaries inside (0, length), sorted
--   B2B.handovers(length, cues, beat, cfg)        -- the handover times in one track (seconds of its position), and
--                                                 -- the phrase used; cues and beat may be nil
--   B2B.schedule(tracks, cfg)                     -- tracks { { start, length, cues?, beat? } } in play order: every
--                                                 -- handover, absolute (each later track's start included), sorted
--   B2B.passed(times, t)                          -- how many of the sorted times are at or before t
--   B2B.nextPrimary(current, n)                   -- the DJ after current of n
--   B2B.primaryAt(times, t, first, n)             -- the primary at t, given first was primary before times[1]
-- ModuleScript at ServerScriptService.DalbitClub.B2B. Mirror of studio/club/B2B.luau in the project folder.
local B2B = {}

export type Cue = { t: number, kind: string }
export type Track = { start: number, length: number, cues: { Cue }?, beat: number? }

local SECONDS = 60 -- seconds a minute, for BPM

function B2B.drops(cues: { Cue }?): { number }
	local out = {}
	for _, c in cues or {} do
		if c.kind == "drop" then
			table.insert(out, c.t)
		end
	end
	table.sort(out)
	return out
end

function B2B.tempo(cues: { Cue }?, cfg): number?
	local d = B2B.drops(cues)
	if #d < 2 then
		return nil
	end
	local gaps = {}
	for i = 2, #d do
		table.insert(gaps, d[i] - d[i - 1])
	end
	table.sort(gaps)
	local mid = (#gaps + 1) / 2
	local gap = (gaps[math.floor(mid)] + gaps[math.ceil(mid)]) / 2
	if gap <= 0 then
		return nil
	end
	local lo, hi = cfg.TempoRange[1], cfg.TempoRange[2]
	local bpm = cfg.PhraseBeats * SECONDS / gap
	while bpm < lo do
		bpm *= 2
	end
	while bpm >= hi do
		bpm /= 2
	end
	return bpm
end

function B2B.phrase(bpm: number, cfg): number
	return cfg.PhraseBeats * SECONDS / bpm
end

function B2B.boundaries(length: number, drops: { number }, phrase: number): { number }
	local half = phrase / 2
	-- the drops that anchor the grid: inside the track, at least half a phrase from the start and from the one before
	local anchors = {}
	for _, t in drops do
		local last = anchors[#anchors] or 0
		if t < length and t - last >= half then
			table.insert(anchors, t)
		end
	end
	local out = {}
	if #anchors == 0 then
		local t = phrase
		while t < length do
			table.insert(out, t)
			t += phrase
		end
		return out
	end
	-- back from the first drop toward the start
	local before = {}
	local t = anchors[1] - phrase
	while t >= half do
		table.insert(before, 1, t)
		t -= phrase
	end
	table.move(before, 1, #before, 1, out)
	for i, a in anchors do
		table.insert(out, a)
		local nxt = anchors[i + 1] or math.huge
		t = a + phrase
		while t < length and nxt - t >= half do
			table.insert(out, t)
			t += phrase
		end
	end
	return out
end

function B2B.handovers(length: number, cues: { Cue }?, beat: number?, cfg): ({ number }, number)
	local bpm = if beat and beat > 0 then SECONDS / beat else (B2B.tempo(cues, cfg) or cfg.NominalBpm)
	local phrase = B2B.phrase(bpm, cfg)
	local b = B2B.boundaries(length, B2B.drops(cues), phrase)
	local out = {}
	for i = cfg.HandoverPhrases, #b, cfg.HandoverPhrases do
		if length - b[i] >= phrase then
			table.insert(out, b[i])
		end
	end
	return out, phrase
end

function B2B.schedule(tracks: { Track }, cfg): { number }
	local out = {}
	for i, tr in tracks do
		if i > 1 then
			table.insert(out, tr.start)
		end
		for _, t in (B2B.handovers(tr.length, tr.cues, tr.beat, cfg)) do
			table.insert(out, tr.start + t)
		end
	end
	table.sort(out)
	return out
end

function B2B.passed(times: { number }, t: number): number
	local n = 0
	for _, x in times do
		if x <= t then
			n += 1
		end
	end
	return n
end

function B2B.nextPrimary(current: number, n: number): number
	return current % n + 1
end

function B2B.primaryAt(times: { number }, t: number, first: number, n: number): number
	return (first - 1 + B2B.passed(times, t)) % n + 1
end

return table.freeze(B2B)
