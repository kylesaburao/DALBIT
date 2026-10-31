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
--   DjPlan.idle(now, trackStart, downbeat, bpm, cfg) -- the idle loop between mixes: cfg.idleCycle's entry for the
--                                       -- phrase now is in (cfg.phraseBeats beats from the first downbeat)
--   DjPlan.deck(s)                      -- every step of the deck DJ's plan, from s: nextStart, trackStart, mixEnd,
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
--                                       -- hit, or with no hit past cfg.lateShare of its length; a loop never is
--   DjPlan.busy(steps, control, now)    -- whether the deck DJ holds `control` at now
--   DjPlan.prep(s)                      -- the upcoming B2B DJ's prep at now from its side (1 south, 2 north): never
--                                       -- the on-air player nor any control the deck DJ holds; south: player A, else
--                                       -- the desk headphones (DjgPrepPhonesS); north: the laptop, else player B, else
--                                       -- its own headphone check (DjgPrepPhonesN); nil (hype) when none is free, and
--                                       -- from cfg.prepYield before each drop to cfg.hypeBeats after it. s: side, onAir,
--                                       -- players, deckSteps, drops (times), bpm, now, times, cfg
--
-- cfg: stepGap, phonesHold, mixPhrases, peakDrop, dropWeights ({ [name] = weight }), idleCycle ({ name }), phraseBeats,
-- prepYield, hypeBeats, lateShare (Kit.ClubLife.Gear and PhraseBeats, published as ReplicatedStorage.ClubLife's Gear*
-- attributes). times: DjGearTimes ({ [name] = { length, hit?, loop, beats? } }).
-- ModuleScript at ReplicatedStorage.DalbitClub.DjPlan. Mirror of studio/club/client/DjPlan.luau in the project folder.
local DjPlan = {}

export type Time = { length: number, hit: number?, loop: boolean, beats: number? }
export type Times = { [string]: Time }
export type Step = {
	name: string,
	start: number,
	length: number,
	hit: number?,
	loop: boolean,
	prio: number,
	control: string?,
}
export type Cfg = {
	stepGap: number,
	phonesHold: number,
	mixPhrases: number,
	peakDrop: string,
	dropWeights: { [string]: number },
	idleCycle: { string },
	phraseBeats: number,
	prepYield: number,
	hypeBeats: number,
	lateShare: number,
}

local SECONDS_A_MINUTE = 60 -- a BPM's minute

-- the priority of overlapping steps: a drop action over the mix, the mix over a build's filter, that over the blend
DjPlan.PRIO = { blend = 1, build = 2, mix = 3, drop = 4 }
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

function DjPlan.idle(now: number, trackStart: number?, downbeat: number, bpm: number?, cfg: Cfg): string
	local cycle = cfg.idleCycle
	if not (trackStart and bpm and bpm > 0) then
		return cycle[1]
	end
	local phrase = cfg.phraseBeats * SECONDS_A_MINUTE / bpm
	local k = math.floor((now - trackStart - downbeat) / phrase)
	return cycle[k % #cycle + 1]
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
	if s.nextStart then
		add(DjPlan.mix(s.nextStart, s.into or DjPlan.other(s.players, s.onAir), s.times, s.cfg))
	end
	if s.trackStart and s.key then
		add(DjPlan.builds(s.cues, s.trackStart, s.times))
		for _, c in s.cues do
			if c.kind == "drop" then
				local d = DjPlan.drop(s.key, s.trackStart + c.t, c.peak == true, DjPlan.other(s.players, s.onAir),
					s.times, s.cfg)
				if d then
					table.insert(out, d)
				end
			end
		end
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
	if s.loop then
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
