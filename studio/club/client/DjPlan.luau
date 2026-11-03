--!strict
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
--   DjPlan.gridFrom(trackStart, beatsOf, timeOf) -- a Grid ({ beatsAt, timeAt }, in server time) over a beat map's
--                                       -- song-second functions (ClubBeat.beats and ClubBeat.timeAt of a track: beats
--                                       -- from the grid's zero, the first downbeat), the song's second 0 at trackStart
--   DjPlan.digOn(s, grid) / DjPlan.idleOn(s, grid) -- dig and idle on a Grid (the show's shared beat): their bars
--                                       -- are the grid's (bar k starts at beat k * cfg.barBeats), and every beat count
--                                       -- (the mix's phrases, DropClear, an idle slot's length) is counted on it, so
--                                       -- s.bpm and s.downbeat are unused; every other rule is theirs, and on a constant
--                                       -- tempo they plan what dig and idle plan (studio/club/tests/djbeat.luau). Only
--                                       -- the bars inside the beat map count (it holds at its ends); a slot the grid
--                                       -- gives no later bar line for runs to nextStart; no grid answer, no dig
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

-- a cue of the track's map (ClubCues.parse's; peak set on a drop flagged peak)
export type Cue = { t: number, kind: string, peak: boolean? }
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
DjPlan.PRIO = table.freeze({ idle = -1, dig = 0, blend = 1, build = 2, mix = 3, drop = 4 })
-- the shared controls a step holds
DjPlan.LAPTOP, DjPlan.MIXER, DjPlan.PHONES = "laptop", "mixer", "phones"

-- the gear animations' base names (DjGearTimes' names, less a player's A/B variant)
local ANIM = table.freeze({
	load = "DjgLoad",
	mixCue = "DjgMixCue",
	phonesUp = "DjgPhonesUp",
	jogFind = "DjgJogFind",
	cue = "DjgCue",
	play = "DjgPlay",
	nudge = "DjgNudge",
	fader = "DjgFader",
	eqSwap = "DjgEqSwap",
	filter = "DjgFilter",
	dropSlam = "DjgDropSlam",
})
-- the cue kinds the plan reads (ClubCues.KIND's names)
local CUE_KIND = table.freeze({ drop = "drop", build = "build" })
-- the hash keys' separators: a draw's key and its time (the drop action, an idle slot's entry), an idle slot's length
local DRAW_SEPARATOR, LENGTH_SEPARATOR = "@", "#"
local TIME_FORMAT = "%.2f" -- a time as the cue map writes it (two decimals)
local KEY_SEPARATOR = "@" -- between a step's name and its start in DjPlan.key

-- the mix sequence's steps before PLAY, in order, and the control each holds (PLAYER: the incoming player)
local PLAYER = "player"
local BEFORE: { { string } } = table.freeze({
	table.freeze({ ANIM.load, DjPlan.LAPTOP }),
	table.freeze({ ANIM.mixCue, DjPlan.MIXER }),
	table.freeze({ ANIM.phonesUp, DjPlan.PHONES }),
	table.freeze({ ANIM.jogFind, PLAYER }),
	table.freeze({ ANIM.cue, PLAYER }),
})
local PLAY, NUDGE = ANIM.play, ANIM.nudge
local KEPT = table.freeze({ [ANIM.cue] = true, [PLAY] = true }) -- the mix's steps never skipped late
local BLEND = table.freeze({ ANIM.fader, ANIM.eqSwap })
local FILTER = ANIM.filter
local SLAM = ANIM.dropSlam -- the drop action on PLAY, the incoming player's

function DjPlan.other(players: { string }, onAir: string): string
	return if onAir == players[1] then players[2] else players[1]
end

function DjPlan.variant(times: Times, name: string, player: string?): string?
	if player ~= nil and times[name .. player] ~= nil then
		return name .. player
	end
	return if times[name] ~= nil then name else nil
end

local function step(
	times: Times,
	name: string,
	player: string?,
	start: number?,
	prio: number,
	control: string?,
	length: number?
): Step?
	local v = DjPlan.variant(times, name, player)
	if v == nil then
		return nil
	end
	local t = times[v]
	return {
		name = v,
		start = if start ~= nil then start else 0,
		length = if length ~= nil then length else t.length,
		hit = t.hit,
		loop = t.loop,
		prio = prio,
		control = control,
	}
end

-- a step's contact second, 0 for none
local function hitOf(s: Step): number
	return if s.hit ~= nil then s.hit else 0
end

function DjPlan.mix(nextStart: number, incoming: string, times: Times, cfg: Cfg): { Step }
	local out: { Step } = {}
	local play = step(times, PLAY, incoming, nil, DjPlan.PRIO.mix, incoming)
	-- the chain's next start: PLAY's, or the start itself when PLAY is missing
	local nextAt = nextStart
	if play ~= nil then
		play.keep = true
		play.start = nextStart - hitOf(play)
		nextAt = play.start
	end
	for i = #BEFORE, 1, -1 do
		local name, control = BEFORE[i][1], BEFORE[i][2]
		local held = if name == ANIM.phonesUp then cfg.phonesHold else nil
		local s =
			step(times, name, incoming, nil, DjPlan.PRIO.mix, if control == PLAYER then incoming else control, held)
		if s ~= nil then
			s.start = nextAt - cfg.stepGap - s.length
			s.keep = KEPT[name]
			nextAt = s.start
			table.insert(out, 1, s)
		end
	end
	local after = nextStart
	if play ~= nil then
		table.insert(out, play)
		after = play.start + play.length
	end
	local nudge = step(times, NUDGE, incoming, after + cfg.stepGap, DjPlan.PRIO.mix, incoming)
	if nudge ~= nil then
		table.insert(out, nudge)
	end
	return out
end

function DjPlan.blend(from: number, mixEnd: number, incoming: string, times: Times, cfg: Cfg): { Step }
	local out: { Step } = {}
	local at, i, missed = from, 0, 0
	while missed < #BLEND do
		local s = step(times, BLEND[i % #BLEND + 1], incoming, at, DjPlan.PRIO.blend, DjPlan.MIXER)
		i += 1
		if s == nil then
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
	local names: { string }, total = {}, 0
	for name, w in cfg.dropWeights do
		table.insert(names, name)
		total += w
	end
	table.sort(names) -- the same order on every client
	-- the cue's time as the map writes it (two decimals), so float noise never changes the draw
	local u = hash(key .. DRAW_SEPARATOR .. string.format(TIME_FORMAT, t)) / TWO_32 * total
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
	if s ~= nil then
		s.start = t - hitOf(s)
	end
	return s
end

function DjPlan.builds(cues: { Cue }, trackStart: number, times: Times): { Step }
	local out: { Step } = {}
	for i, c in cues do
		if c.kind == CUE_KIND.build then
			local s = step(times, FILTER, nil, trackStart + c.t, DjPlan.PRIO.build, DjPlan.MIXER)
			if s ~= nil then
				for j = i + 1, #cues do
					if cues[j].kind == CUE_KIND.drop then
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
	cues: { Cue },
	times: Times,
	cfg: Cfg,
}

function DjPlan.deck(s: DeckState): { Step }
	local out: { Step } = {}
	local function add(list: { Step })
		for _, x in list do
			table.insert(out, x)
		end
	end
	-- the mix after the last start: from the nudge's end (its player, now on air) until the mix completes
	local trackStart, mixEnd = s.trackStart, s.mixEnd
	if trackStart ~= nil and mixEnd ~= nil then
		local intoAir = s.onAir
		local before = DjPlan.mix(trackStart, intoAir, s.times, s.cfg)
		local last = before[#before]
		local from = if last ~= nil and last.start + last.length > trackStart
			then last.start + last.length
			else trackStart
		add(before)
		add(DjPlan.blend(from + s.cfg.stepGap, mixEnd, intoAir, s.times, s.cfg))
	end
	-- the next mix, its PLAY on nextStart, into s.into (the player not on air when not given)
	-- the next mix's first kept step (CUE, else PLAY): no drop action reaches past it
	local guard = math.huge
	if s.nextStart ~= nil then
		local into = if s.into ~= nil then s.into else DjPlan.other(s.players, s.onAir)
		for _, x in DjPlan.mix(s.nextStart, into, s.times, s.cfg) do
			table.insert(out, x)
			if x.keep then
				guard = math.min(guard, x.start)
			end
		end
	end
	local key = s.key
	if trackStart ~= nil and key ~= nil then
		add(DjPlan.builds(s.cues, trackStart, s.times))
		for _, c in s.cues do
			if c.kind == CUE_KIND.drop then
				local d =
					DjPlan.drop(key, trackStart + c.t, c.peak == true, DjPlan.other(s.players, s.onAir), s.times, s.cfg)
				if d ~= nil and d.start < guard then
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
	cues: { Cue },
	onAir: string,
	players: { string },
	hyped: boolean,
	company: boolean,
	times: Times,
	cfg: Cfg,
}

DjPlan.FREE_DECK = ANIM.jogFind -- the idle entry that preps the free deck: these steps on it, in turn
local FREE_STEPS = table.freeze({ ANIM.jogFind, ANIM.cue })
local DIG = BEFORE[1][1] -- the crate dig: the mix's laptop load, mid-track
local function stamp(t: number): string
	return string.format(TIME_FORMAT, t) -- a server time as every client writes it, so float noise never changes a draw
end

function DjPlan.dig(s: IdleState): Step?
	local cfg = s.cfg
	local trackStart, nextStart, bpm = s.trackStart, s.nextStart, s.bpm
	if s.company or trackStart == nil or nextStart == nil or bpm == nil or not (bpm > 0) then
		return nil
	end
	local beat = SECONDS_A_MINUTE / bpm
	local bar = cfg.barBeats * beat
	local origin = trackStart + s.downbeat
	local load = step(s.times, DIG, nil, nil, DjPlan.PRIO.dig, DjPlan.LAPTOP)
	if load == nil then
		return nil
	end
	-- after the mix completes, ending before the next mix's first step
	local from = if s.mixEnd ~= nil then s.mixEnd else trackStart + cfg.mixPhrases * cfg.phraseBeats * beat
	local to = nextStart
	local mix = DjPlan.mix(nextStart, DjPlan.other(s.players, s.onAir), s.times, cfg)
	if mix[1] ~= nil then
		to = mix[1].start
	end
	local clear = cfg.dropClear * beat
	local blocked: { { number } } = {}
	for _, c in s.cues do
		if c.kind == CUE_KIND.drop then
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
		local bars: { number } = if d == 0 then { mid } else { mid - d, mid + d }
		for _, k in bars do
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
	local out: { Step } = {}
	local trackStart, nextStart, key, bpm = s.trackStart, s.nextStart, s.key, s.bpm
	if trackStart == nil or nextStart == nil or key == nil or bpm == nil or not (bpm > 0) then
		return out
	end
	local beat = SECONDS_A_MINUTE / bpm
	local bar = cfg.barBeats * beat
	local origin = trackStart + s.downbeat
	local free = DjPlan.other(s.players, s.onAir)
	local function listed(name: string): boolean
		if name == DjPlan.FREE_DECK then
			if s.company then
				return false
			end
			for _, n in FREE_STEPS do
				if DjPlan.variant(s.times, n, free) == nil then
					return false
				end
			end
		end
		return true
	end
	local names: { string } = {}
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
		local pick: { string }, total = {}, 0
		for _, name in names do
			if (name ~= last or #names == 1) and name ~= skip then
				local e = cfg.idle[name]
				table.insert(pick, name)
				total += if s.hyped then e.hyped else e.club
			end
		end
		local u = hash(key .. DRAW_SEPARATOR .. stamp(t)) / TWO_32 * total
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
		local bars = math.floor(hash(key .. LENGTH_SEPARATOR .. stamp(t)) / TWO_32 * ((hi - lo) / cfg.barBeats + 1))
		local want = t + (lo + bars * cfg.barBeats) * beat
		return math.min(origin + math.ceil((want - origin) / bar) * bar, nextStart)
	end
	local dig = DjPlan.dig(s)
	local t: number, last: string? = trackStart, nil
	while t < nextStart do
		if dig ~= nil and t >= dig.start then
			table.insert(out, dig)
			t = dig.start + dig.length
			dig = nil
			continue
		end
		local drawn = draw(t, last)
		if drawn == nil then
			break
		end
		local name: string = drawn
		local e = ending(t, name)
		if dig ~= nil and dig.start < e then
			e = dig.start
		end
		if name == DjPlan.FREE_DECK then
			-- JogFind and CUE in turn on the free player, as many as fit; none fitting, another entry
			local steps: { Step }, at, i = {}, t, 0
			while true do
				local x = step(s.times, FREE_STEPS[i % #FREE_STEPS + 1], free, at, DjPlan.PRIO.idle, free)
				if x == nil or at + x.length > e then
					break
				end
				x.entry = name
				table.insert(steps, x)
				at += x.length + cfg.stepGap
				i += 1
			end
			if #steps < #FREE_STEPS then
				name = draw(t, last, DjPlan.FREE_DECK) :: string
				e = math.min(ending(t, name), if dig ~= nil then dig.start else nextStart)
			else
				for _, x in steps do
					table.insert(out, x)
				end
				last, t = name, at
				continue
			end
		end
		local times = s.times[name]
		local control = if name == ANIM.phonesUp then DjPlan.PHONES elseif times ~= nil then DjPlan.MIXER else nil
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

-- The beat-grid siblings: dig and idle with their bars from a Grid (the show's beat map) in place of 60 / bpm from the
-- first downbeat; every other rule is theirs. On a constant tempo they plan what dig and idle plan.
export type Grid = { beatsAt: (number) -> number?, timeAt: (number) -> number? }

function DjPlan.gridFrom(trackStart: number, beatsOf: (number) -> number?, timeOf: (number) -> number?): Grid
	return {
		beatsAt = function(t: number): number?
			return beatsOf(t - trackStart)
		end,
		timeAt = function(b: number): number?
			local song = timeOf(b)
			return if song ~= nil then trackStart + song else nil
		end,
	}
end

local TIE = 1e-9 -- a beat count this close over a whole bar is on it (float rounding through the beat map)

-- the server time `n` beats after t on the grid
local function beatsAfter(grid: Grid, t: number, n: number): number?
	local b = grid.beatsAt(t)
	return if b ~= nil then grid.timeAt(b + n) else nil
end

-- the bar line at or after t
local function barUp(grid: Grid, t: number, barBeats: number): number?
	local b = grid.beatsAt(t)
	return if b ~= nil then grid.timeAt(math.ceil(b / barBeats - TIE) * barBeats) else nil
end

-- the windows the dig keeps off: cfg.dropClear beats round each drop, and each build's filter
local function digBlocked(s: IdleState, grid: Grid, trackStart: number): { { number } }?
	local blocked: { { number } } = {}
	for _, c in s.cues do
		if c.kind == CUE_KIND.drop then
			local lo = beatsAfter(grid, trackStart + c.t, -s.cfg.dropClear)
			local hi = beatsAfter(grid, trackStart + c.t, s.cfg.dropClear)
			if lo == nil or hi == nil then
				return nil
			end
			table.insert(blocked, { lo, hi })
		end
	end
	for _, b in DjPlan.builds(s.cues, trackStart, s.times) do
		table.insert(blocked, { b.start, b.start + b.length })
	end
	return blocked
end

function DjPlan.digOn(s: IdleState, grid: Grid): Step?
	local cfg = s.cfg
	local trackStart, nextStart = s.trackStart, s.nextStart
	if s.company or trackStart == nil or nextStart == nil then
		return nil
	end
	local load = step(s.times, DIG, nil, nil, DjPlan.PRIO.dig, DjPlan.LAPTOP)
	local from = if s.mixEnd ~= nil then s.mixEnd else beatsAfter(grid, trackStart, cfg.mixPhrases * cfg.phraseBeats)
	local blocked = digBlocked(s, grid, trackStart)
	local first, last, middle =
		grid.beatsAt(trackStart), grid.beatsAt(nextStart), grid.beatsAt((trackStart + nextStart) / 2)
	if load == nil or from == nil or blocked == nil or first == nil or last == nil or middle == nil then
		return nil
	end
	local to = nextStart
	local mix = DjPlan.mix(nextStart, DjPlan.other(s.players, s.onAir), s.times, cfg)
	if mix[1] ~= nil then
		to = mix[1].start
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
	local bar = cfg.barBeats
	local mid = math.floor(middle / bar + 0.5)
	-- the bars inside the track: the beat map holds at its ends, so a bar past one is no bar line
	local lo, hi = math.ceil(first / bar - TIE), math.floor(last / bar + TIE)
	for d = 0, hi - lo do
		local bars: { number } = if d == 0 then { mid } else { mid - d, mid + d }
		for _, k in bars do
			local at = if k >= lo and k <= hi then grid.timeAt(k * bar) else nil
			if at ~= nil and fits(at) then
				load.start = at
				load.entry = DIG
				return load
			end
		end
	end
	return nil
end

-- idle's entry pool for s: the entries with a weight now, the free deck's prep only when it can play
local function idleNames(s: IdleState, free: string): { string }
	local names: { string } = {}
	for name, e in s.cfg.idle do
		local listed = true
		if name == DjPlan.FREE_DECK then
			listed = not s.company
			for _, n in FREE_STEPS do
				listed = listed and DjPlan.variant(s.times, n, free) ~= nil
			end
		end
		if (if s.hyped then e.hyped else e.club) > 0 and listed then
			table.insert(names, name)
		end
	end
	table.sort(names) -- the same order on every client
	return names
end

-- idle's draw: the entry for a slot at t, never `last` (unless it is the only one) nor `skip`
local function idleDraw(s: IdleState, key: string, names: { string }, t: number, last: string?, skip: string?): string?
	local cfg = s.cfg
	local pick: { string }, total = {}, 0
	for _, name in names do
		if (name ~= last or #names == 1) and name ~= skip then
			local e = cfg.idle[name]
			table.insert(pick, name)
			total += if s.hyped then e.hyped else e.club
		end
	end
	local u = hash(key .. DRAW_SEPARATOR .. stamp(t)) / TWO_32 * total
	for _, name in pick do
		local e = cfg.idle[name]
		u -= if s.hyped then e.hyped else e.club
		if u < 0 then
			return name
		end
	end
	return pick[#pick]
end

-- a grid slot's end: its drawn length in whole bars, on the next bar line; nextStart when the grid gives no later one
local function gridEnding(s: IdleState, grid: Grid, key: string, t: number, name: string, nextStart: number): number
	local cfg = s.cfg
	local lo, hi = cfg.idle[name].beats[1], cfg.idle[name].beats[2]
	local bars = math.floor(hash(key .. LENGTH_SEPARATOR .. stamp(t)) / TWO_32 * ((hi - lo) / cfg.barBeats + 1))
	local want = beatsAfter(grid, t, lo + bars * cfg.barBeats)
	local e = if want ~= nil then barUp(grid, want, cfg.barBeats) else nil
	return if e ~= nil and e > t then math.min(e, nextStart) else nextStart
end

-- the free deck's prep from t to e: JogFind and CUE in turn on the free player, as many as fit (fewer than a pair: none)
local function freeSteps(s: IdleState, free: string, t: number, e: number): ({ Step }?, number)
	local steps: { Step }, at, i = {}, t, 0
	while true do
		local x = step(s.times, FREE_STEPS[i % #FREE_STEPS + 1], free, at, DjPlan.PRIO.idle, free)
		if x == nil or at + x.length > e then
			break
		end
		x.entry = DjPlan.FREE_DECK
		table.insert(steps, x)
		at += x.length + s.cfg.stepGap
		i += 1
	end
	return if #steps < #FREE_STEPS then nil else steps, at
end

-- an idle slot of one entry, from t to e
local function idleSlot(s: IdleState, name: string, t: number, e: number): Step
	local times = s.times[name]
	return {
		name = name,
		start = t,
		length = e - t,
		loop = true, -- a gear loop, or a dance off the gear (no DjGearTimes entry)
		prio = DjPlan.PRIO.idle,
		control = if name == ANIM.phonesUp then DjPlan.PHONES elseif times ~= nil then DjPlan.MIXER else nil,
		entry = name,
	}
end

function DjPlan.idleOn(s: IdleState, grid: Grid): { Step }
	local out: { Step } = {}
	local trackStart, nextStart, key = s.trackStart, s.nextStart, s.key
	if trackStart == nil or nextStart == nil or key == nil then
		return out
	end
	local free = DjPlan.other(s.players, s.onAir)
	local names = idleNames(s, free)
	if #names == 0 then
		return out
	end
	local dig = DjPlan.digOn(s, grid)
	local t: number, last: string? = trackStart, nil
	while t < nextStart do
		if dig ~= nil and t >= dig.start then
			table.insert(out, dig)
			t = dig.start + dig.length
			dig = nil
			continue
		end
		local name = idleDraw(s, key, names, t, last)
		if name == nil then
			break
		end
		local cut = if dig ~= nil then dig.start else nextStart
		local e = math.min(gridEnding(s, grid, key, t, name, nextStart), cut)
		if name == DjPlan.FREE_DECK then
			local steps, at = freeSteps(s, free, t, e)
			if steps ~= nil then
				table.move(steps, 1, #steps, #out + 1, out)
				last, t = name, at
				continue
			end
			name = idleDraw(s, key, names, t, last, DjPlan.FREE_DECK) :: string
			e = math.min(gridEnding(s, grid, key, t, name, nextStart), cut)
		end
		table.insert(out, idleSlot(s, name, t, e))
		last, t = name, e
	end
	return out
end

export type Mixed = { into: string, start: number }

function DjPlan.onAirFor(mixes: { Mixed }, trackStart: number?, onAir: string, tolerance: number): string
	for _, mixed in mixes do
		if trackStart ~= nil and math.abs(trackStart - mixed.start) <= tolerance then
			return mixed.into
		end
	end
	return onAir
end

function DjPlan.intoFor(mixes: { Mixed }, nextStart: number?, onAir: string, players: { string }): string
	for _, mixed in mixes do
		if nextStart ~= nil and mixed.start == nextStart then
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
	local best: Step? = nil
	for _, x in steps do
		if now >= x.start and now < x.start + x.length then
			if best == nil or x.prio > best.prio or (x.prio == best.prio and x.start < best.start) then
				best = x
			end
		end
	end
	return best, if best ~= nil then now - best.start else 0
end

function DjPlan.late(s: Step, elapsed: number, cfg: Cfg): boolean
	if s.loop or s.keep then
		return false
	end
	return elapsed > (if s.hit ~= nil then s.hit else cfg.lateShare * s.length)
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
	return s.name .. KEY_SEPARATOR .. s.start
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
DjPlan.PREP = table.freeze({
	south = table.freeze({ player = "DjgPrepJogA", phones = "DjgPrepPhonesS" }),
	north = table.freeze({ laptop = "DjgPrepLaptop", player = "DjgPrepJogB", phones = "DjgPrepPhonesN" }),
})

function DjPlan.prep(s: PrepState): string?
	local now, cfg = s.now, s.cfg
	local bpm = s.bpm
	local beat = if bpm ~= nil and bpm > 0 then SECONDS_A_MINUTE / bpm else 0
	for _, d in s.drops do
		if now >= d - cfg.prepYield and now < d + cfg.hypeBeats * beat then
			return nil
		end
	end
	local function free(control: string): boolean
		return control ~= s.onAir and not DjPlan.busy(s.deckSteps, control, now)
	end
	local function listed(name: string): string?
		return if s.times[name] ~= nil then name else nil
	end
	if s.side == SOUTH then
		local a = s.players[1]
		if free(a) and listed(DjPlan.PREP.south.player) ~= nil then
			return DjPlan.PREP.south.player
		end
		if free(DjPlan.PHONES) then
			return listed(DjPlan.PREP.south.phones)
		end
		return nil
	end
	local b = s.players[2]
	if free(DjPlan.LAPTOP) and listed(DjPlan.PREP.north.laptop) ~= nil then
		return DjPlan.PREP.north.laptop
	end
	if free(b) and listed(DjPlan.PREP.north.player) ~= nil then
		return DjPlan.PREP.north.player
	end
	return listed(DjPlan.PREP.north.phones)
end

return DjPlan
