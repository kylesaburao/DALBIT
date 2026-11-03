--!strict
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
-- track left. A track change hands over after its mix (brief 18 item 55): the DJ at the decks mixes the new track in
-- for mixPhrases phrases (Kit.ClubLife.Gear.MixPhrases) from its start, and the swap falls on the first boundary at or
-- after that (swapAt); the track's later handovers (trackHandovers) are the HandoverPhrases ones after the swap.
-- The rotation: round-robin in a fixed order (Hina, then the B2B DJs as listed): the next primary is the one who has
-- waited longest, so nobody is primary twice running while two or more DJs are in the booth; alone, a DJ stays.
--
--   B2B.drops(cues)                               -- the drop entries' times, sorted
--   B2B.tempo(cues, cfg)                          -- BPM from the map's drop spacing, or nil (fewer than two drops)
--   B2B.phrase(bpm, cfg)                          -- seconds a phrase lasts at bpm
--   B2B.boundaries(length, drops, phrase)         -- the phrase boundaries inside (0, length), sorted
--   B2B.handovers(length, cues, beat, cfg)        -- the handover times in one track (seconds of its position), and
--                                                 -- the phrase used; cues and beat may be nil
--   B2B.swapAt(length, cues, beat, cfg, mixPhrases) -- the swap after a track change's mix (seconds of the track's
--                                                 -- position; nil when the track ends first), and the mix's end
--   B2B.trackHandovers(length, cues, beat, cfg, mixPhrases) -- a track's handovers: the swap, then the handovers
--                                                 -- after it
--   The beat-domain siblings (Kit.ClubLife.ShowBeat.Npcs: the show's beat grid, ClubBeat.phrases' phrase start times
--   in song seconds, instead of the drops and a tempo), with the same rules on that grid:
--   B2B.phraseGrid(length, starts, cfg)           -- the phrase boundaries inside (0, length), sorted: each start there
--                                                 -- but one under half a phrase from the track's start (the opening
--                                                 -- phrase); and the phrase, the starts' median spacing (NominalBpm's
--                                                 -- with fewer than two starts)
--   B2B.handoversOn(length, starts, cfg)          -- handovers on that grid, and the phrase used
--   B2B.swapOn(length, starts, cfg, mixPhrases)   -- swapAt on that grid
--   B2B.trackHandoversOn(length, starts, cfg, mixPhrases) -- trackHandovers on that grid
--   B2B.handoverSlots(slots, inc, out, upcoming, free, deck) -- the booth's slots after a handover from DJ out to DJ
--                                                 -- inc: inc at the deck; the upcoming DJ (the next in the rotation)
--                                                 -- on the waiting spot of side `free` (beside the player that is
--                                                 -- free, brief 18 items 12 and 14), trading with whoever stands
--                                                 -- there; out on the spot left
--   B2B.schedule(tracks, cfg)                     -- tracks { { start, length, cues?, beat? } } in play order: every
--                                                 -- handover, absolute (each later track's start included), sorted
--   B2B.passed(times, t)                          -- how many of the sorted times are at or before t
--   B2B.nextPrimary(current, n)                   -- the DJ after current of n
--   B2B.primaryAt(times, t, first, n)             -- the primary at t, given first was primary before times[1]
--   B2B.primaryFor(eventOn, scheduled, n, guest)  -- who is primary: a guest DJ's index (guest, never 1) while it
--                                                 -- holds the deck for its guest set (GuestSet), event or not; else
--                                                 -- Hina (1) whenever the event is off or she is alone, whatever the
--                                                 -- rotation was; else the schedule's (scheduled). guest may be nil
--   B2B.deckLoops(loops, anim, uploaded)         -- the DjLoops the DJ at the deck plays: none while the gear set is
--                                                 -- uploaded (anim[uploaded], an id, non-zero: the clients' gear
--                                                 -- layer covers it), else loops
--   B2B.upcoming(eventOn, primary, n, guest)     -- the upcoming DJ (the next in the rotation, who preps on the free
--                                                 -- gear), nil when solo: the event off or one DJ in the booth. With
--                                                 -- a guest DJ in the booth (guest, its index; may be nil): the guest
--                                                 -- until it has the deck, then who it hands back to (Hina off the
--                                                 -- event, the next in the rotation in it)
--   B2B.eventOff(slots, deck, keep)               -- the booth's slots once the event ends (slots[i] is DJ i's: deck,
--                                                 -- or a waiting spot's side; Hina first): Hina at the deck at once,
--                                                 -- whoever held it (mid-handover too) on the waiting spot she left;
--                                                 -- but a guest DJ holding the deck (keep, its index; may be nil)
--                                                 -- keeps it, its set running on past the event
--   B2B.leave(slots, primary, gone, deck)         -- the booth's slots and primary once DJ gone leaves it (slots[i] is
--                                                 -- DJ i's): its entry removed and the primary's index following the
--                                                 -- list; when gone was the primary, the DJ whose slot is the deck
--                                                 -- (a handover under way gave it), else Hina (1), at the deck at
--                                                 -- once, her waiting spot left free
--   B2B.route(start, side, plan, cfg)             -- a B2B DJ's way between the service lift and its waiting spot on
--                                                 -- side `side` (1 south, 2 north): plan points { x, y, walk, face },
--                                                 -- from start ({ x, y }: in front of the lower service lift's door)
--                                                 -- to the waiting spot; walk is how the leg TO that point goes: true
--                                                 -- on the navmesh (NpcWalk), false scripted (the booth is closed to
--                                                 -- guests: no path reaches it); face, the plan direction the body
--                                                 -- faces on that leg (nil: the way it goes)
--   B2B.leg(route, pos, inward)                   -- the next leg from route[pos]: the index it goes to (pos + 1 in,
--                                                 -- pos - 1 out), whether it walks and its face; nil at the end it
--                                                 -- heads for. Turning round is only flipping inward: the legs back
--                                                 -- are the same legs, each walked and faced as it was walked in.
--   B2B.inGap(route, from, to)                    -- whether the leg from -> to crosses the entry gap: between the last
--                                                 -- walked point and the gap's east mouth (a point's gap is its index
--                                                 -- in cfg.Gap: 1 the west mouth, 2 the console's centre, 3 the east
--                                                 -- mouth, 4 the lane)
--   B2B.gapBusy(legs)                             -- whether any of legs ({ route, from, to }: the other DJs' legs
--                                                 -- under way) is in the gap: a DJ holds before its own gap leg until
--                                                 -- none is, so two never share the gap
-- The route (the user's answer, brief 18 item 14): from the service lift (its door is a fixed closed door, so the DJs
-- appear and go in front of it, Life's ServiceLift pickup), through Plan's walk targets that the plan's walkability
-- check keeps reachable: the club's flush door (outside), the vestibule and the DJ's front, where the navmesh finds
-- the way across the club; then along the booth's front to the mouth of the gap at its entry end (cfg.EntrySide:
-- between the console's end and that end's speaker stack), coming to it from the DJ's front, so from inside the booth's
-- end. Scripted from there: both DJs sidestep through the gap (facing cfg.Inward, along the booth: a body is wider than
-- the gap) by its west mouth, the console's centre and its east mouth (cfg.Gap), on along the gap to the lane
-- (cfg.Lane, its last Gap point: behind the booth monitors and the DJs' line), up the lane facing the way it goes to
-- the waiting spot's y, and a step forward to the spot (cfg.Wait, at the console's edge) facing the crowd, either side.
-- ModuleScript at ServerScriptService.DalbitClub.B2B. Mirror of studio/club/B2B.luau in the project folder.
local B2B = {}

-- a parsed cue (ClubCues.Cue's shape, so ClubCues.parse's list passes as it is): B2B reads its t and kind, never peak
export type Cue = { t: number, kind: string, peak: boolean }
export type Track = { start: number, length: number, cues: { Cue }?, beat: number? }
-- Kit.ClubLife.B2B's phrasing values (tempo, phrase, handovers, swapAt, trackHandovers, schedule)
export type PhraseCfg = { PhraseBeats: number, HandoverPhrases: number, TempoRange: { number }, NominalBpm: number }
-- Kit.ClubLife.B2B's route values (route): Wait[side] and Facing and Inward are plan { x, y }; Gap is the gap's x points
export type RouteCfg = {
	Wait: { { number } },
	GapY: number,
	Inward: { number },
	Facing: { number },
	Gap: { number },
	Lane: number,
}
-- Plan's walk targets (route reads TARGETS: { name, points })
export type PlanTargets = { TARGETS: { { name: string, points: { { number } } } } }
export type Point = { x: number, y: number, walk: boolean, face: { number }?, gap: number? }
-- a leg under way (gapBusy): its route, and the points it walks from and to
export type Leg = { route: { Point }, from: number, to: number }

local SECONDS = 60 -- seconds a minute, for BPM
local TIE = 1e-9 -- a boundary this close to the mix's end is at it (float rounding of phrases added up)
local DROP = "drop" -- the drop cue's kind (one of ClubCues.KINDS)
-- the Plan walk targets a B2B DJ's route goes through
local TARGET = table.freeze({
	DOOR = "club flush door (outside)",
	VESTIBULE = "club vestibule",
	FRONT = "club DJ (front)",
})
local HINA = 1 -- djs[1]: the club's own DJ, never a guest
local EAST_MOUTH = 3 -- cfg.Gap's east mouth: a DJ there has cleared the gap

function B2B.drops(cues: { Cue }?): { number }
	local out = {}
	local list: { Cue } = if cues ~= nil then cues else {}
	for _, c in list do
		if c.kind == DROP then
			table.insert(out, c.t)
		end
	end
	table.sort(out)
	return out
end

-- the median of a sorted list's consecutive spacings (nil with fewer than two entries)
local function medianSpacing(sorted: { number }): number?
	if #sorted < 2 then
		return nil
	end
	local gaps = {}
	for i = 2, #sorted do
		table.insert(gaps, sorted[i] - sorted[i - 1])
	end
	table.sort(gaps)
	local mid = (#gaps + 1) / 2
	return (gaps[math.floor(mid)] + gaps[math.ceil(mid)]) / 2
end

function B2B.tempo(cues: { Cue }?, cfg: PhraseCfg): number?
	local gap = medianSpacing(B2B.drops(cues))
	if gap == nil or gap <= 0 then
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

function B2B.phrase(bpm: number, cfg: PhraseCfg): number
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

-- every HandoverPhrases-th boundary of b, but one with under a phrase of the track left
local function everyNth(length: number, b: { number }, phrase: number, cfg: PhraseCfg): { number }
	local out = {}
	for i = cfg.HandoverPhrases, #b, cfg.HandoverPhrases do
		if length - b[i] >= phrase then
			table.insert(out, b[i])
		end
	end
	return out
end

-- the first boundary of b at or after the mix's end (mixPhrases phrases from the start), and the mix's end
local function swapOf(length: number, b: { number }, phrase: number, mixPhrases: number): (number?, number)
	local mixEnd = mixPhrases * phrase
	for _, t in b do
		if t >= mixEnd - TIE then
			return t, mixEnd
		end
	end
	return if mixEnd < length then mixEnd else nil, mixEnd
end

-- the swap, then the handovers after it
local function swapThenHandovers(swap: number?, handovers: { number }): { number }
	local out = {}
	if swap ~= nil then
		table.insert(out, swap)
	end
	for _, t in handovers do
		if swap ~= nil and t > swap then
			table.insert(out, t)
		end
	end
	return out
end

function B2B.handovers(length: number, cues: { Cue }?, beat: number?, cfg: PhraseCfg): ({ number }, number)
	local bpm = if beat ~= nil and beat > 0 then SECONDS / beat else (B2B.tempo(cues, cfg) or cfg.NominalBpm)
	local phrase = B2B.phrase(bpm, cfg)
	return everyNth(length, B2B.boundaries(length, B2B.drops(cues), phrase), phrase, cfg), phrase
end

function B2B.swapAt(
	length: number,
	cues: { Cue }?,
	beat: number?,
	cfg: PhraseCfg,
	mixPhrases: number
): (number?, number)
	local _, phrase = B2B.handovers(length, cues, beat, cfg)
	return swapOf(length, B2B.boundaries(length, B2B.drops(cues), phrase), phrase, mixPhrases)
end

function B2B.trackHandovers(
	length: number,
	cues: { Cue }?,
	beat: number?,
	cfg: PhraseCfg,
	mixPhrases: number
): { number }
	local swap = B2B.swapAt(length, cues, beat, cfg, mixPhrases)
	return swapThenHandovers(swap, (B2B.handovers(length, cues, beat, cfg)))
end

function B2B.phraseGrid(length: number, starts: { number }, cfg: PhraseCfg): ({ number }, number)
	local sorted = table.clone(starts)
	table.sort(sorted)
	local spacing = medianSpacing(sorted)
	local phrase = if spacing ~= nil and spacing > 0 then spacing else B2B.phrase(cfg.NominalBpm, cfg)
	local half = phrase / 2
	local out = {}
	for _, t in sorted do
		if t >= half and t < length then
			table.insert(out, t)
		end
	end
	return out, phrase
end

function B2B.handoversOn(length: number, starts: { number }, cfg: PhraseCfg): ({ number }, number)
	local b, phrase = B2B.phraseGrid(length, starts, cfg)
	return everyNth(length, b, phrase, cfg), phrase
end

function B2B.swapOn(length: number, starts: { number }, cfg: PhraseCfg, mixPhrases: number): (number?, number)
	local b, phrase = B2B.phraseGrid(length, starts, cfg)
	return swapOf(length, b, phrase, mixPhrases)
end

function B2B.trackHandoversOn(length: number, starts: { number }, cfg: PhraseCfg, mixPhrases: number): { number }
	local swap = B2B.swapOn(length, starts, cfg, mixPhrases)
	return swapThenHandovers(swap, (B2B.handoversOn(length, starts, cfg)))
end

function B2B.handoverSlots<S>(slots: { S }, inc: number, out: number, upcoming: number, free: S, deck: S): { S }
	local after = table.clone(slots)
	local left = slots[inc]
	after[inc] = deck
	after[out] = left
	if upcoming ~= inc and after[upcoming] ~= free then
		local holder = table.find(after, free)
		local was = after[upcoming]
		after[upcoming] = free
		if holder ~= nil then
			after[holder] = was
		end
	end
	return after
end

function B2B.schedule(tracks: { Track }, cfg: PhraseCfg): { number }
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

function B2B.primaryFor(eventOn: boolean, scheduled: number, n: number, guest: number?): number
	if guest ~= nil then
		assert(guest ~= HINA and guest <= n, "B2B.primaryFor: a guest is never Hina and is in the booth")
		return guest
	end
	if not eventOn or n <= 1 then
		return 1
	end
	return scheduled
end

function B2B.leave<S>(slots: { S }, primary: number, gone: number, deck: S): ({ S }, number)
	local out = table.clone(slots)
	table.remove(out, gone)
	if primary > gone then
		return out, primary - 1
	elseif primary < gone then
		return out, primary
	end
	local holder = table.find(out, deck)
	if holder ~= nil then
		return out, holder
	end
	if out[HINA] ~= nil then
		out[HINA] = deck
	end
	return out, HINA
end

function B2B.deckLoops(loops: { string }, anim: { [string]: number }, uploaded: string): { string }
	if (anim[uploaded] or 0) ~= 0 then
		return {}
	end
	return loops
end

function B2B.upcoming(eventOn: boolean, primary: number, n: number, guest: number?): number?
	if guest ~= nil and guest ~= primary then
		return guest
	elseif guest ~= nil then
		return if eventOn then B2B.nextPrimary(guest, n) else HINA
	end
	if not eventOn or n <= 1 then
		return nil
	end
	return B2B.nextPrimary(primary, n)
end

function B2B.eventOff<S>(slots: { S }, deck: S, keep: number?): { S }
	local out = table.clone(slots)
	if keep ~= nil and keep ~= HINA and out[keep] == deck then
		return out
	end
	if out[1] ~= deck then
		local holder = table.find(out, deck)
		if holder ~= nil then
			out[holder] = out[1]
		end
		out[1] = deck
	end
	return out
end

local function target(plan: PlanTargets, name: string): { number }
	for _, t in plan.TARGETS do
		if t.name == name then
			return t.points[1]
		end
	end
	error("B2B.route: no plan target " .. name)
end

function B2B.route(start: { number }, side: number, plan: PlanTargets, cfg: RouteCfg): { Point }
	local wait, gapY, inward, crowd = cfg.Wait[side], cfg.GapY, cfg.Inward, cfg.Facing
	local door, vestibule = target(plan, TARGET.DOOR), target(plan, TARGET.VESTIBULE)
	local front = target(plan, TARGET.FRONT)
	local r: { Point } = {
		{ x = start[1], y = start[2], walk = true },
		{ x = door[1], y = door[2], walk = true },
		{ x = vestibule[1], y = vestibule[2], walk = true },
		{ x = front[1], y = front[2], walk = true },
		{ x = front[1], y = gapY, walk = true },
	}
	for i, gx in cfg.Gap do
		table.insert(r, { x = gx, y = gapY, walk = false, face = inward, gap = i })
	end
	table.insert(r, { x = cfg.Lane, y = wait[2], walk = false })
	table.insert(r, { x = wait[1], y = wait[2], walk = false, face = crowd })
	return r
end

function B2B.leg(route: { Point }, pos: number, inward: boolean): (number?, boolean?, { number }?)
	pos = math.clamp(pos, 1, #route) -- a position past a rebuilt route's end (the other side's) reads as its end
	if inward then
		if pos >= #route then
			return nil, nil, nil
		end
		return pos + 1, route[pos + 1].walk, route[pos + 1].face
	end
	if pos <= 1 then
		return nil, nil, nil
	end
	return pos - 1, route[pos].walk, route[pos].face
end

function B2B.inGap(route: { Point }, from: number, to: number): boolean
	local a, b = route[from], route[to]
	if a == nil or b == nil or (a.gap == nil and b.gap == nil) then
		return false
	end
	return (a.gap or 0) <= EAST_MOUTH and (b.gap or 0) <= EAST_MOUTH
end

function B2B.gapBusy(legs: { Leg }): boolean
	for _, leg in legs do
		if B2B.inGap(leg.route, leg.from, leg.to) then
			return true
		end
	end
	return false
end

return table.freeze(B2B)
