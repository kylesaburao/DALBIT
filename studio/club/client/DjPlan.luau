-- The DJs' gear schedule (brief 18 items 52 to 57; the contract's mix sequence): pure Luau, plain numbers and tables,
-- so each client's DjGear plays it on the DJ models and the offline tests (studio/club/tests/djplan.luau) drive it.
-- Every time is a server time (workspace:GetServerTimeNow()); a step's contact lands on its event: a one-shot starts
-- at its event's time less its `hit` (DjGearTimes, seconds into the animation where the hand meets the control).
--
-- A step is { name, start, length, hit?, loop, prio, control }: the animation (its player's variant resolved), when it
-- starts and for how long, its contact, whether it loops, its priority among steps overlapping in time (DjPlan.PRIO)
-- and the control it holds (DjPlan.CONTROL: the laptop, player "A" or "B", the mixer, the desk headphones).
--
--   DjPlan.other(players, onAir)        -- the player not on air (the incoming one), players being { south, north }
--   DjPlan.variant(times, name, player) -- the animation for a player: name .. player when DjGearTimes has it (the A/B
--                                       -- variants), else name; nil when neither is listed
--   DjPlan.mix(nextStart, incoming, times, cfg) -- the deck DJ's mix: before the start a laptop load, the mixer cue
--                                       -- button for the incoming channel, headphones up for cfg.phonesHold, the jog to
--                                       -- find the cue, a CUE tap, PLAY with its hit exactly on nextStart, each
--                                       -- scheduled backward from the PLAY by the steps' lengths and cfg.stepGap; then a
--                                       -- jog nudge. A step DjGearTimes lacks is left out, the chain closing up
--   DjPlan.blend(from, mixEnd, incoming, times, cfg) -- after the start: fader moves and EQ swaps, alternating, from
--                                       -- `from`, each done by mixEnd (the mix complete)
--   DjPlan.dropAction(key, t, peak, cfg) -- the drop action's name: cfg.peakDrop on a peak, else one of
--                                       -- cfg.dropWeights by weight, drawn from a hash of the track key and the cue's
--                                       -- time, so every client draws the same
--   DjPlan.drop(key, t, peak, incoming, times, cfg) -- the drop action as a step, its hit on the drop's time t
--   DjPlan.builds(cues, trackStart, times) -- a filter twist (DjgFilter, looped) from each build cue to the next drop
--                                       -- (its own length with none after)
--   DjPlan.idle(s)                      -- the deck DJ's idle between the mix, builds and drops: a chain of steps
--                                       -- (PRIO.idle) from TrackStart to NextStart, each drawn from cfg.idle by its
--                                       -- weight (entry.hyped while s.hyped, else entry.club), never the entry before,
--                                       -- for a length drawn from its beats range in whole bars, ending on a bar line
--                                       -- from the first downbeat (the free deck's prep after its last step that
--                                       -- fits); each draw hashed from the track key and the slot's
--                                       -- server time, so every client draws the same. FREE_DECK (DjgJogFind) is the
--                                       -- free deck's prep: JogFind and CUE pairs on the player not on air, never
--                                       -- PLAY; an entry DjGearTimes lacks is a dance loop off the gear. With
--                                       -- s.company (another DJ in the booth: it preps the free deck, and the north
--                                       -- spot may be held) neither the free deck's prep nor the dig. s: trackStart,
--                                       -- nextStart, mixEnd, downbeat, bpm, key, cues, onAir, players, hyped, company,
--                                       -- times, cfg
--   DjPlan.dig(s)                       -- the crate dig (DjgLoad, PRIO.dig): once a track, on the bar line nearest its
--                                       -- middle where the load lies after the mix completes, before the next mix's
--                                       -- first step, outside every build and cfg.dropClear beats off every drop; nil
--                                       -- when none fits. s as idle's
--   DjPlan.deck(s)                      -- every step of the deck DJ's plan, from s: nextStart, trackStart, mixEnd,
--                                       -- (a drop action reaching the next mix's CUE or PLAY is cut at it: a skip's
--                                       -- PLAY always plays, on time)
--                                       -- onAir, into (the next mix's player, DjPlan.intoFor), key, cues (ClubCues.parse's), times, cfg; nil fields leave their part out
--   DjPlan.onAirFor(mixes, trackStart, onAir, tolerance) -- the player on air for a plan: the one a mix played into
--                                       -- (mixes: { { into, start } }, remembered from the plans made with each
--                                       -- NextStart) once the track that started then is playing (its TrackStart
--                                       -- within tolerance of it), so the plan holds across a change before DjOnAir
--                                       -- (another instance, a Tick later) catches up; else onAir
--   DjPlan.intoFor(mixes, nextStart, onAir, players) -- the player the next mix plays into: the one remembered for
--                                       -- this NextStart (mixes, as onAirFor's), else the player not on air
--   DjPlan.aside(nextStart, into, times, cfg, walk) -- when the north waiting DJ stands aside for the deck DJ's laptop
--                                       -- load (its side step carries the deck DJ north): from `walk` seconds (its
--                                       -- step back) before the load starts until the load ends; nil with no load
--   DjPlan.at(steps, now)               -- the step to show at now (the highest priority among those covering now,
--                                       -- the earliest start on a tie) and the seconds into it, or nil
--   DjPlan.late(step, elapsed, cfg)     -- whether a one-shot first reached `elapsed` seconds in is skipped: past its
--                                       -- hit, or with no hit past cfg.lateShare of its length; a loop never is, nor a
--                                       -- kept step (the mix's CUE and PLAY: they start that far in, never dropped)
--   DjPlan.busy(steps, control, now)    -- whether the deck DJ holds `control` at now
--   DjPlan.key(step)                    -- a step's identity across plans: its name and start
--   DjPlan.has(steps, key)              -- whether a plan still has the step `key` (a new plan after a track change,
--                                       -- a skip or a seek drops the old track's: DjGear fades out such a one-shot)
--   DjPlan.prep(s)                      -- the upcoming B2B DJ's prep at now from its side (1 south, 2 north): never
--                                       -- the on-air player nor any control the deck DJ holds; south: player A, else
--                                       -- the desk headphones (DjgPrepPhonesS); north: the laptop, else player B, else
--                                       -- its own headphone check (DjgPrepPhonesN); nil (hype) when none is free, and
--                                       -- from cfg.prepYield before each drop to cfg.hypeBeats after it. s: side, onAir,
--                                       -- players, deckSteps, drops (times), bpm, now, times, cfg
--
-- cfg: stepGap, phonesHold, mixPhrases, peakDrop, dropWeights ({ [name] = weight }), idle ({ [name] = { club, hyped,
-- beats = { lo, hi } } }), dropClear, phraseBeats, barBeats, prepYield, hypeBeats, lateShare (Kit.ClubLife.Gear,
-- PhraseBeats and BarBeats, published as ReplicatedStorage.ClubLife's Gear*
-- attributes). times: DjGearTimes ({ [name] = { length, hit?, loop, beats? } }).
-- ModuleScript at ReplicatedStorage.DalbitClub.DjPlan. Mirror of studio/club/client/DjPlan.luau in the project folder.
local DjPlan = {}

export type Time = { length: number, hit: number?, loop: boolean, beats: number? }
export type Times = { [string]: Time }
export type IdleEntry = { club: number, hyped: number, beats: { number } }
export type Step = {
	name: string,
	start: number,
	length: number,
	hit: number?,
	loop: boolean,
	prio: number,
	control: string?,
	entry: string?, -- an idle step's cfg.idle entry
	keep: boolean?, -- never skipped late (the mix's CUE and PLAY)
}
export type Cfg = {
	stepGap: number,
	phonesHold: number,
	mixPhrases: number,
	peakDrop: string,
	dropWeights: { [string]: number },
	idle: { [string]: IdleEntry },
	dropClear: number,
	phraseBeats: number,
	barBeats: number,
	prepYield: number,
	hypeBeats: number,
	lateShare: number,
}

local SECONDS_A_MINUTE = 60 -- a BPM's minute

-- the priority of overlapping steps: a drop action over the mix, the mix over a build's filter, that over the blend,
-- the blend over the crate dig, that over the idle
DjPlan.PRIO = { idle = -1, dig = 0, blend = 1, build = 2, mix = 3, drop = 4 }
-- the shared controls a step holds
DjPlan.LAPTOP, DjPlan.MIXER, DjPlan.PHONES = "laptop", "mixer", "phones"

-- the mix sequence's steps before PLAY, in order, and the control each holds (PLAYER: the incoming player)
local PLAYER = "player"
local BEFORE = {
	{ "DjgLoad", DjPlan.LAPTOP },
	{ "DjgMixCue", DjPlan.MIXER },
	{ "DjgPhonesUp", DjPlan.PHONES },
	{ "DjgJogFind", PLAYER },
	{ "DjgCue", PLAYER },
}
local PLAY, NUDGE = "DjgPlay", "DjgNudge"
local KEPT = { DjgCue = true, [PLAY] = true } -- the mix's steps never skipped late
local BLEND = { "DjgFader", "DjgEqSwap" }
local FILTER = "DjgFilter"
local SLAM = "DjgDropSlam" -- the drop action on PLAY, the incoming player's

function DjPlan.other(players: { string }, onAir: string): string
	return if onAir == players[1] then players[2] else players[1]
end

function DjPlan.variant(times: Times, name: string, player: string?): string?
	if player and times[name .. player] then
		return name .. player
	end
	return if times[name] then name else nil
end

local function step(times: Times, name: string, player: string?, start: number?, prio: number,
	control: string?, length: number?): Step?
	local v = DjPlan.variant(times, name, player)
	if not v then
		return nil
	end
	local t = times[v]
	return {
		name = v,
		start = start or 0,
		length = length or t.length,
		hit = t.hit,
		loop = t.loop,
		prio = prio,
		control = control,
	}
end

function DjPlan.mix(nextStart: number, incoming: string, times: Times, cfg: Cfg): { Step }
	local out = {}
	local play = step(times, PLAY, incoming, nil, DjPlan.PRIO.mix, incoming)
	if play then
		play.keep = true
	end
	-- the chain's next start: PLAY's, or the start itself when PLAY is missing
	local nextAt = nextStart
	if play then
		play.start = nextStart - (play.hit or 0)
		nextAt = play.start
	end
	for i = #BEFORE, 1, -1 do
		local name, control = BEFORE[i][1], BEFORE[i][2]
		local held = if name == "DjgPhonesUp" then cfg.phonesHold else nil
		local s = step(times, name, incoming, nil, DjPlan.PRIO.mix, if control == PLAYER then incoming else control,
			held)
		if s then
			s.start = nextAt - cfg.stepGap - s.length
			s.keep = KEPT[name]
			nextAt = s.start
			table.insert(out, 1, s)
		end
	end
	local after = nextStart
	if play then
		table.insert(out, play)
		after = play.start + play.length
	end
	local nudge = step(times, NUDGE, incoming, after + cfg.stepGap, DjPlan.PRIO.mix, incoming)
	if nudge then
		table.insert(out, nudge)
	end
	return out
end

function DjPlan.blend(from: number, mixEnd: number, incoming: string, times: Times, cfg: Cfg): { Step }
	local out = {}
	local at, i, missed = from, 0, 0
	while missed < #BLEND do
		local s = step(times, BLEND[i % #BLEND + 1], incoming, at, DjPlan.PRIO.blend, DjPlan.MIXER)
		i += 1
		if not s then
			missed += 1
		elseif at + s.length > mixEnd then
			break
		else
			missed = 0
			table.insert(out, s)
			at += s.length + cfg.stepGap
		end
	end
	return out
end

-- FNV-1a over the bytes of s: a 32-bit hash every client computes alike
local FNV_OFFSET, FNV_PRIME = 2166136261, 16777619
local TWO_32 = 2 ^ 32
local function hash(s: string): number
	local h = FNV_OFFSET
	for i = 1, #s do
		h = bit32.bxor(h, string.byte(s, i))
		h = (h * FNV_PRIME) % TWO_32
	end
	return h
end

function DjPlan.dropAction(key: string, t: number, peak: boolean, cfg: Cfg): string
	if peak then
		return cfg.peakDrop
	end
	local names, total = {}, 0
	for name, w in cfg.dropWeights do
		table.insert(names, name)
		total += w
	end
	table.sort(names) -- the same order on every client
	-- the cue's time as the map writes it (two decimals), so float noise never changes the draw
	local u = hash(key .. "@" .. string.format("%.2f", t)) / TWO_32 * total
	for _, name in names do
		u -= cfg.dropWeights[name]
		if u < 0 then
			return name
		end
	end
	return names[#names]
end

function DjPlan.drop(key: string, t: number, peak: boolean, incoming: string, times: Times, cfg: Cfg): Step?
	local name = DjPlan.dropAction(key, t, peak, cfg)
	local s = step(times, name, incoming, nil, DjPlan.PRIO.drop, if name == SLAM then incoming else DjPlan.MIXER)
	if s then
		s.start = t - (s.hit or 0)
	end
	return s
end

function DjPlan.builds(cues: { { t: number, kind: string } }, trackStart: number, times: Times): { Step }
	local out = {}
	for i, c in cues do
		if c.kind == "build" then
			local s = step(times, FILTER, nil, trackStart + c.t, DjPlan.PRIO.build, DjPlan.MIXER)
			if s then
				for j = i + 1, #cues do
					if cues[j].kind == "drop" then
						s.length = cues[j].t - c.t
						break
					end
				end
				table.insert(out, s)
			end
		end
	end
	return out
end

export type DeckState = {
	nextStart: number?,
	trackStart: number?,
	mixEnd: number?,
	onAir: string,
	into: string?,
	players: { string },
	key: string?,
	cues: { { t: number, kind: string, peak: boolean? } },
	times: Times,
	cfg: Cfg,
}

function DjPlan.deck(s: DeckState): { Step }
	local out = {}
	local function add(list)
		for _, x in list do
			table.insert(out, x)
		end
	end
	-- the mix after the last start: from the nudge's end (its player, now on air) until the mix completes
	if s.trackStart and s.mixEnd then
		local intoAir = s.onAir
		local before = DjPlan.mix(s.trackStart, intoAir, s.times, s.cfg)
		local last = before[#before]
		local from = if last and last.start + last.length > s.trackStart then last.start + last.length else s.trackStart
		add(before)
		add(DjPlan.blend(from + s.cfg.stepGap, s.mixEnd, intoAir, s.times, s.cfg))
	end
	-- the next mix, its PLAY on nextStart, into s.into (the player not on air when not given)
	-- the next mix's first kept step (CUE, else PLAY): no drop action reaches past it
	local guard = math.huge
	if s.nextStart then
		for _, x in DjPlan.mix(s.nextStart, s.into or DjPlan.other(s.players, s.onAir), s.times, s.cfg) do
			table.insert(out, x)
			if x.keep then
				guard = math.min(guard, x.start)
			end
		end
	end
	if s.trackStart and s.key then
		add(DjPlan.builds(s.cues, s.trackStart, s.times))
		for _, c in s.cues do
			if c.kind == "drop" then
				local d = DjPlan.drop(s.key, s.trackStart + c.t, c.peak == true, DjPlan.other(s.players, s.onAir),
					s.times, s.cfg)
				if d and d.start < guard then
					d.length = math.min(d.length, guard - d.start)
					table.insert(out, d)
				end
			end
		end
	end
	return out
end

export type IdleState = {
	trackStart: number?,
	nextStart: number?,
	mixEnd: number?,
	downbeat: number,
	bpm: number?,
	key: string?,
	cues: { { t: number, kind: string, peak: boolean? } },
	onAir: string,
	players: { string },
	hyped: boolean,
	company: boolean,
	times: Times,
	cfg: Cfg,
}

DjPlan.FREE_DECK = "DjgJogFind" -- the idle entry that preps the free deck: these steps on it, in turn
local FREE_STEPS = { "DjgJogFind", "DjgCue" }
local DIG = BEFORE[1][1] -- the crate dig: the mix's laptop load, mid-track
local function stamp(t: number): string
	return string.format("%.2f", t) -- a server time as every client writes it, so float noise never changes a draw
end

function DjPlan.dig(s: IdleState): Step?
	local cfg = s.cfg
	if s.company or not (s.trackStart and s.nextStart and s.bpm and s.bpm > 0) then
		return nil
	end
	local trackStart, nextStart = s.trackStart :: number, s.nextStart :: number
	local beat = SECONDS_A_MINUTE / (s.bpm :: number)
	local bar = cfg.barBeats * beat
	local origin = trackStart + s.downbeat
	local load = step(s.times, DIG, nil, nil, DjPlan.PRIO.dig, DjPlan.LAPTOP)
	if not load then
		return nil
	end
	-- after the mix completes, ending before the next mix's first step
	local from = s.mixEnd or (trackStart + cfg.mixPhrases * cfg.phraseBeats * beat)
	local to = nextStart
	local mix = DjPlan.mix(nextStart, DjPlan.other(s.players, s.onAir), s.times, cfg)
	if mix[1] then
		to = mix[1].start
	end
	local clear = cfg.dropClear * beat
	local blocked = {}
	for _, c in s.cues do
		if c.kind == "drop" then
			table.insert(blocked, { trackStart + c.t - clear, trackStart + c.t + clear })
		end
	end
	for _, b in DjPlan.builds(s.cues, trackStart, s.times) do
		table.insert(blocked, { b.start, b.start + b.length })
	end
	local function fits(at: number): boolean
		if at < from or at + load.length > to then
			return false
		end
		for _, w in blocked do
			if at < w[2] and at + load.length > w[1] then
				return false
			end
		end
		return true
	end
	local mid = math.floor(((trackStart + nextStart) / 2 - origin) / bar + 0.5)
	local reach = math.ceil((nextStart - trackStart) / bar)
	for d = 0, reach do
		for _, k in (if d == 0 then { mid } else { mid - d, mid + d }) do
			local at = origin + k * bar
			if fits(at) then
				load.start = at
				load.entry = DIG
				return load
			end
		end
	end
	return nil
end

function DjPlan.idle(s: IdleState): { Step }
	local cfg = s.cfg
	local out = {}
	if not (s.trackStart and s.nextStart and s.key and s.bpm and s.bpm > 0) then
		return out
	end
	local key, nextStart = s.key :: string, s.nextStart :: number
	local beat = SECONDS_A_MINUTE / (s.bpm :: number)
	local bar = cfg.barBeats * beat
	local origin = (s.trackStart :: number) + s.downbeat
	local free = DjPlan.other(s.players, s.onAir)
	local function listed(name: string): boolean
		if name == DjPlan.FREE_DECK then
			if s.company then
				return false
			end
			for _, n in FREE_STEPS do
				if not DjPlan.variant(s.times, n, free) then
					return false
				end
			end
		end
		return true
	end
	local names = {}
	for name, e in cfg.idle do
		if (if s.hyped then e.hyped else e.club) > 0 and listed(name) then
			table.insert(names, name)
		end
	end
	table.sort(names) -- the same order on every client
	if #names == 0 then
		return out
	end
	-- the entry for a slot at t, never `last` (unless it is the only one) nor `skip`
	local function draw(t: number, last: string?, skip: string?): string?
		local pick, total = {}, 0
		for _, name in names do
			if (name ~= last or #names == 1) and name ~= skip then
				local e = cfg.idle[name]
				table.insert(pick, name)
				total += if s.hyped then e.hyped else e.club
			end
		end
		local u = hash(key .. "@" .. stamp(t)) / TWO_32 * total
		for _, name in pick do
			local e = cfg.idle[name]
			u -= if s.hyped then e.hyped else e.club
			if u < 0 then
				return name
			end
		end
		return pick[#pick]
	end
	-- a slot's end: its drawn length in whole bars, on the next bar line from the first downbeat
	local function ending(t: number, name: string): number
		local lo, hi = cfg.idle[name].beats[1], cfg.idle[name].beats[2]
		local bars = math.floor(hash(key .. "#" .. stamp(t)) / TWO_32 * ((hi - lo) / cfg.barBeats + 1))
		local want = t + (lo + bars * cfg.barBeats) * beat
		return math.min(origin + math.ceil((want - origin) / bar) * bar, nextStart)
	end
	local dig = DjPlan.dig(s)
	local t, last = s.trackStart :: number, nil
	while t < nextStart do
		if dig and t >= dig.start then
			table.insert(out, dig)
			t = dig.start + dig.length
			dig = nil
			continue
		end
		local name = draw(t, last)
		if not name then
			break
		end
		local e = ending(t, name)
		if dig and dig.start < e then
			e = dig.start
		end
		if name == DjPlan.FREE_DECK then
			-- JogFind and CUE in turn on the free player, as many as fit; none fitting, another entry
			local steps, at, i = {}, t, 0
			while true do
				local x = step(s.times, FREE_STEPS[i % #FREE_STEPS + 1], free, at, DjPlan.PRIO.idle, free)
				if not x or at + x.length > e then
					break
				end
				x.entry = name
				table.insert(steps, x)
				at += x.length + cfg.stepGap
				i += 1
			end
			if #steps < #FREE_STEPS then
				name = draw(t, last, DjPlan.FREE_DECK) :: string
				e = math.min(ending(t, name), if dig then dig.start else nextStart)
			else
				for _, x in steps do
					table.insert(out, x)
				end
				last, t = name, at
				continue
			end
		end
		local times = s.times[name]
		local control = if name == "DjgPhonesUp" then DjPlan.PHONES elseif times then DjPlan.MIXER else nil
		table.insert(out, {
			name = name,
			start = t,
			length = e - t,
			loop = true, -- a gear loop, or a dance off the gear (no DjGearTimes entry)
			prio = DjPlan.PRIO.idle,
			control = control,
			entry = name,
		})
		last, t = name, e
	end
	return out
end

export type Mixed = { into: string, start: number }

function DjPlan.onAirFor(mixes: { Mixed }, trackStart: number?, onAir: string, tolerance: number): string
	for _, mixed in mixes do
		if trackStart and math.abs(trackStart - mixed.start) <= tolerance then
			return mixed.into
		end
	end
	return onAir
end

function DjPlan.intoFor(mixes: { Mixed }, nextStart: number?, onAir: string, players: { string }): string
	for _, mixed in mixes do
		if nextStart and mixed.start == nextStart then
			return mixed.into
		end
	end
	return DjPlan.other(players, onAir)
end

function DjPlan.aside(nextStart: number, into: string, times: Times, cfg: Cfg, walk: number): (number?, number?)
	for _, s in DjPlan.mix(nextStart, into, times, cfg) do
		if s.control == DjPlan.LAPTOP then
			return s.start - walk, s.start + s.length
		end
	end
	return nil, nil
end

function DjPlan.at(steps: { Step }, now: number): (Step?, number)
	local best = nil
	for _, x in steps do
		if now >= x.start and now < x.start + x.length then
			if not best or x.prio > best.prio or (x.prio == best.prio and x.start < best.start) then
				best = x
			end
		end
	end
	return best, if best then now - best.start else 0
end

function DjPlan.late(s: Step, elapsed: number, cfg: Cfg): boolean
	if s.loop or s.keep then
		return false
	end
	return elapsed > (s.hit or cfg.lateShare * s.length)
end

function DjPlan.busy(steps: { Step }, control: string, now: number): boolean
	for _, x in steps do
		if x.control == control and now >= x.start and now < x.start + x.length then
			return true
		end
	end
	return false
end

function DjPlan.key(s: Step): string
	return s.name .. "@" .. s.start
end

function DjPlan.has(steps: { Step }, key: string): boolean
	for _, x in steps do
		if DjPlan.key(x) == key then
			return true
		end
	end
	return false
end

export type PrepState = {
	side: number,
	onAir: string,
	players: { string },
	deckSteps: { Step },
	drops: { number },
	bpm: number?,
	now: number,
	times: Times,
	cfg: Cfg,
}

local SOUTH = 1
DjPlan.PREP = {
	south = { player = "DjgPrepJogA", phones = "DjgPrepPhonesS" },
	north = { laptop = "DjgPrepLaptop", player = "DjgPrepJogB", phones = "DjgPrepPhonesN" },
}

function DjPlan.prep(s: PrepState): string?
	local now, cfg = s.now, s.cfg
	local beat = if s.bpm and s.bpm > 0 then SECONDS_A_MINUTE / s.bpm else 0
	for _, d in s.drops do
		if now >= d - cfg.prepYield and now < d + cfg.hypeBeats * beat then
			return nil
		end
	end
	local function free(control: string): boolean
		return control ~= s.onAir and not DjPlan.busy(s.deckSteps, control, now)
	end
	local function listed(name: string): string?
		return if s.times[name] then name else nil
	end
	if s.side == SOUTH then
		local a = s.players[1]
		if free(a) and listed(DjPlan.PREP.south.player) then
			return DjPlan.PREP.south.player
		end
		if free(DjPlan.PHONES) then
			return listed(DjPlan.PREP.south.phones)
		end
		return nil
	end
	local b = s.players[2]
	if free(DjPlan.LAPTOP) and listed(DjPlan.PREP.north.laptop) then
		return DjPlan.PREP.north.laptop
	end
	if free(b) and listed(DjPlan.PREP.north.player) then
		return DjPlan.PREP.north.player
	end
	return listed(DjPlan.PREP.north.phones)
end

return DjPlan
