--!strict
-- ECLIPSE's dancing controller, pure Luau over an env (ClubDance's contract: the draw, the tempo, the moments, the pairs
-- and the sticks' draws are described in studio/club/ClubDance.luau's header, which re-exports every name here).
-- ClubDance.start wires it to the place; the offline tests (studio/club/tests/dance.luau) drive it through ClubDance.
--   DanceCrowd.new(env)          -- the controller (ClubDance.new): play, cue, tick, lock, stint, rest, pair, perform,
--                                -- held, and its dancers in .npcs
--   DanceCrowd.weights, momentCount, lag, stickChance, stickSwitch -- ClubDance's pure functions of the same names
--   DanceCrowd.BUSY              -- what holds a dancer (npc.club.busy): BUSY.Moment, BUSY.Pair
-- Types: Track, State, Npc, Tempo, Values, Env, Crowd (ClubDance's, re-exported there).
-- No Roblox API but the types and Random.new (ClubDance.lag's default, called only when no newRandom is given).
-- ModuleScript at ServerScriptService.DalbitClub.DanceCrowd. Mirror of studio/club/DanceCrowd.luau in the project
-- folder.
local DanceCrowd = {}

local SECONDS_A_MINUTE = 60 -- a BPM's minute
local SEED_MOD = 2 ^ 31 - 1 -- a lag's seed is a string hash taken modulo this prime, well inside Random's seed range
local SEED_BASE = 31 -- the hash's polynomial base (the usual string hash's)
local SEED_TIME = "%.3f" -- a cue's time to the millisecond in the seed (the cue maps' precision is coarser)
local SEED_SEP = "|" -- between the seed's key, time and dancer
local WARN_PREFIX = "DanceCrowd: "
-- the kinds of track and the move set the drop lifts (Kit.ClubLife.Mix's and Moves' keys)
local HARD, CLUB, HYPE = "Hard", "Club", "Hype"

DanceCrowd.BUSY = table.freeze({ Moment = "moment", Pair = "pair" })
local MOMENT, PAIR = DanceCrowd.BUSY.Moment, DanceCrowd.BUSY.Pair

-- a dance's track (an AnimationTrack in the place)
export type Track = AnimationTrack

-- a dancer's state here (npc.club)
export type State = {
	favourites: { [string]: { string } }, -- its favourite moves of each set, picked on first use
	partnerTried: boolean?, -- the pair's partner move was asked for (loaded or not)
	on: string?, -- the move ClubDance last started on it, and its track
	onTrack: Track?,
	name: string?, -- its drawn move, and its track
	track: Track?,
	busy: string?, -- BUSY.Moment or BUSY.Pair while one holds it, with the held track, its end and its lag
	busyTrack: Track?,
	untilT: number,
	lag: number?,
	at: { number }?, -- a pair's: where it stood (x, z), its facing then and its partner
	facing: CFrame?,
	partner: Npc?,
	stint: boolean?, -- in a dancing stint, the event mode its sticks were drawn in, and their remover
	stickEvent: boolean?,
	sticks: (() -> ())?,
}

-- NpcBody's record, as ClubDance reads it (root, align and animator in the place only)
export type Npc = {
	name: string,
	dances: { [string]: Track? },
	action: Track?,
	model: Model,
	role: string?,
	clubber: boolean?,
	club: State?,
	root: BasePart,
	align: AlignOrientation,
	animator: Animator,
}

-- DanceTempo's functions the controller calls
export type Tempo = {
	base: (string) -> number?,
	downbeat: (string?) -> number,
	hyped: (boolean, string?) -> boolean,
	rate: (string, number?, boolean, number?) -> number,
	position: (string, number?, number, number, boolean, number?) -> number?,
	steer: (Track, string, number?, number?, number, boolean, number?) -> (),
}

-- the Kit.ClubLife values the controller reads (Kit.ClubLife in the place, the generated Kit's offline)
export type Values = {
	Mix: { [string]: { [string]: number } }, -- per kind of track, each move set's share
	DropLift: number,
	DropBoost: number,
	PhraseBeats: number,
	ClubberHard: number,
	Moves: { [string]: { string } },
	MoveOrder: { string },
	FavouriteCount: number,
	FavouriteShare: number,
	Moment: { [string]: string }, -- per kind of track, its moment's move
	MomentBeats: number,
	MomentChance: number,
	MomentShare: { number }, -- { min, max }
	MomentLag: { median: number, spread: number, cap: number },
	PairMove: string,
	PairPartner: string,
	PairBeats: number,
	PairRange: { number }, -- { min, max }
	PairRate: { event: number, normal: number },
	SpotReach: number,
	StickShare: { event: number, normal: number },
	StickClubber: number,
	Tempo: { [string]: number }?, -- a track key's BPM
	Cues: { [string]: string }, -- a track key's cue map
}

export type Env = {
	C: Values,
	hard: { string },
	tempo: Tempo,
	rng: Random,
	clock: () -> number,
	music: () -> (string?, number?),
	eventOn: () -> boolean,
	setAction: (Npc, Track?) -> (),
	load: (Npc, string) -> Track?,
	flat: (Npc) -> (number, number),
	moving: (Npc) -> boolean,
	facing: (Npc) -> CFrame,
	setFacing: (Npc, CFrame) -> (),
	toward: (Npc, Npc) -> CFrame,
	sticks: (Npc) -> () -> (),
	random: ((number) -> Random)?,
	drop: string,
	warn: (string) -> (),
}

function DanceCrowd.weights(C: Values, kind: string, boosted: boolean, clubber: boolean): { [string]: number }
	local row = C.Mix[kind]
	local hard = row[HARD] or 0
	local out = table.clone(row)
	if boosted then
		local lifted = hard + C.DropLift
		local scale = (1 - lifted) / (1 - hard)
		for set, share in row do
			out[set] = if set == HARD then lifted else share * scale
		end
	end
	if clubber and out[HARD] ~= nil then
		local sum = 1 + out[HARD] * (C.ClubberHard - 1)
		for set, share in out do
			out[set] = (if set == HARD then share * C.ClubberHard else share) / sum
		end
	end
	return out
end

function DanceCrowd.momentCount(C: Values, n: number, rng: Random): number
	if n == 0 then
		return 0
	end
	local share = rng:NextNumber(C.MomentShare[1], C.MomentShare[2])
	return math.clamp(math.round(share * n), 1, n)
end

-- ---------------------------------------------------------------- the controller
local Crowd = {}
Crowd.__index = Crowd

type Fields = {
	env: Env,
	npcs: { Npc },
	boostUntil: number,
	last: number?,
	downbeats: { [string]: number },
	warned: { [string]: boolean },
}
export type Crowd = typeof(setmetatable({} :: Fields, Crowd))

function DanceCrowd.new(env: Env): Crowd
	local fields: Fields = { env = env, npcs = {}, boostUntil = -math.huge, last = nil, downbeats = {}, warned = {} }
	return setmetatable(fields, Crowd)
end

-- say why once per controller (key names the reason and whom it concerns)
function Crowd.once(self: Crowd, key: string, message: string)
	if self.warned[key] == nil then
		self.warned[key] = true
		self.env.warn(WARN_PREFIX .. message)
	end
end

-- npc's state, which ClubDance made when it first played or started a stint on npc
local function stateOf(npc: Npc): State
	return assert(npc.club, "ClubDance: an npc with no club state")
end

function Crowd.state(self: Crowd, npc: Npc): State
	local s = npc.club
	if s == nil then
		local made: State = { favourites = {}, untilT = 0 }
		s = made
		npc.club = made
		table.insert(self.npcs, npc)
	end
	return s :: State
end

-- the playing track's key, its tempo (nil when unpublished) and seconds into it
function Crowd.music(self: Crowd): (string?, number?, number?)
	local tempo = self.env.C.Tempo
	local key, seconds = self.env.music()
	local bpm = if key ~= nil and tempo ~= nil then tempo[key] else nil
	return key, bpm, seconds
end

function Crowd.kind(self: Crowd, key: string?): string
	return if key ~= nil and table.find(self.env.hard, key) ~= nil then HARD else CLUB
end

-- seconds of one beat for name at bpm (its own beat with no tempo), or nil when neither is known
function Crowd.beat(self: Crowd, name: string, bpm: number?): number?
	local tempo = if bpm ~= nil then bpm else self.env.tempo.base(name)
	return if tempo ~= nil then SECONDS_A_MINUTE / tempo else nil
end

-- the seconds of key's first cue (0 with no track)
function Crowd.downbeat(self: Crowd, key: string?): number
	if key == nil then
		return 0
	end
	local known = self.downbeats[key]
	if known == nil then
		known = self.env.tempo.downbeat(self.env.C.Cues[key])
		self.downbeats[key] = known
	end
	return known
end

-- npc's track for name; the pair's partner, which ClubLife's loadDances does not load, is loaded on first use
function Crowd.track(self: Crowd, npc: Npc, name: string): Track?
	local t = npc.dances[name]
	local s = stateOf(npc)
	if t == nil and name == self.env.C.PairPartner and s.partnerTried ~= true then
		s.partnerTried = true
		t = self.env.load(npc, name)
		npc.dances[name] = t
		if t == nil then
			self:once(
				"partner:" .. npc.name,
				npc.name .. "'s " .. name .. " did not load: it is never a pair's partner"
			)
		end
	end
	return t
end

-- a string's seed for DanceCrowd.lag
local function seedOf(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * SEED_BASE + string.byte(text, i)) % SEED_MOD
	end
	return h
end

function DanceCrowd.lag(C: Values, key: string, time: number, who: string, newRandom: ((number) -> Random)?): number
	local L = C.MomentLag
	local make: (number) -> Random = if newRandom ~= nil then newRandom else Random.new
	local rng = make(seedOf(key .. SEED_SEP .. string.format(SEED_TIME, time) .. SEED_SEP .. who))
	local u1, u2 = rng:NextNumber(), rng:NextNumber()
	local z = math.sqrt(-2 * math.log(1 - u1)) * math.cos(2 * math.pi * u2) -- 1 - u1 is in (0, 1]
	return math.min(L.median * math.exp(L.spread * z), L.cap)
end

-- play name on npc at the track's tempo, from offset (the beat-synced one when nil, its moment's lag behind the beat)
function Crowd.perform(self: Crowd, npc: Npc, name: string, offset: number?): Track?
	local env = self.env
	local s = stateOf(npc)
	local t = self:track(npc, name)
	env.setAction(npc, t)
	s.on, s.onTrack = name, t
	if t ~= nil then
		local key, bpm, seconds = self:music()
		local hyped = env.tempo.hyped(env.eventOn(), key)
		t:AdjustSpeed(env.tempo.rate(name, bpm, hyped))
		local at = offset
		if at == nil and seconds ~= nil then
			local lagged = seconds - (if s.lag ~= nil then s.lag else 0)
			at = env.tempo.position(name, bpm, lagged, self:downbeat(key), hyped)
		end
		if at ~= nil then
			t.TimePosition = at
		end
	end
	return t
end

-- npc's loaded moves of a set
function Crowd.loaded(self: Crowd, npc: Npc, set: string): { string }
	local out = {}
	for _, name in self.env.C.Moves[set] do
		if npc.dances[name] ~= nil then
			table.insert(out, name)
		end
	end
	return out
end

-- the set to draw from: by its share among the sets npc has a loaded move in (nil when there is none)
function Crowd.drawSet(self: Crowd, npc: Npc, kind: string): string?
	local C, rng = self.env.C, self.env.rng
	local clubber = npc.clubber == true and npc.role == nil
	local w = DanceCrowd.weights(C, kind, self.env.clock() < self.boostUntil, clubber)
	local sets, total = {}, 0
	for _, set in C.MoveOrder do
		local share = w[set] or 0
		if share > 0 and #self:loaded(npc, set) > 0 then
			total += share
			table.insert(sets, set)
		end
	end
	if total == 0 then
		return nil
	end
	local r, set = rng:NextNumber() * total, sets[#sets]
	for _, candidate in sets do
		r -= w[candidate]
		if r < 0 then
			set = candidate
			break
		end
	end
	return set
end

-- npc's next move for a kind of track (nil when it has none loaded)
function Crowd.draw(self: Crowd, npc: Npc, kind: string): string?
	local C, rng = self.env.C, self.env.rng
	local set = self:drawSet(npc, kind)
	if set == nil then
		self:once(
			"draw:" .. npc.name .. ":" .. kind,
			npc.name .. " has no loaded move for a " .. kind .. " track: it stands"
		)
		return nil
	end
	local moves = self:loaded(npc, set)
	local s = stateOf(npc)
	local favs = s.favourites[set]
	if favs == nil then
		local pool = table.clone(moves)
		local picked = {}
		while #picked < C.FavouriteCount and #pool > 0 do
			table.insert(picked, table.remove(pool, rng:NextInteger(1, #pool)) :: string)
		end
		s.favourites[set] = picked
		favs = picked
	end
	local others = {}
	for _, name in moves do
		if table.find(favs, name) == nil then
			table.insert(others, name)
		end
	end
	local pool = if #others == 0 or (#favs > 0 and rng:NextNumber() < C.FavouriteShare) then favs else others
	return pool[rng:NextInteger(1, #pool)]
end

function Crowd.play(self: Crowd, npc: Npc)
	local s = self:state(npc)
	if s.busy ~= nil then
		if npc.action == s.busyTrack then
			return -- a moment or pair holds its move
		end
		self:release(npc, false)
	end
	local key = self:music()
	local name = self:draw(npc, if npc.role ~= nil then HYPE else self:kind(key))
	s.name = name
	if name ~= nil then
		s.track = self:perform(npc, name)
	else
		s.track = nil
		self.env.setAction(npc, nil)
	end
end

-- whether a moment or pair holds npc
function Crowd.held(_self: Crowd, npc: Npc): boolean
	return npc.club ~= nil and npc.club.busy ~= nil
end

-- the crowd dancers free for a moment or pair: no hype DJs, dancing their move, in no moment or pair
function Crowd.free(self: Crowd): { Npc }
	local out = {}
	for _, npc in self.npcs do
		local s = stateOf(npc)
		local dancing = s.track ~= nil and npc.action == s.track
		if npc.role == nil and npc.model.Parent ~= nil and s.busy == nil and dancing then
			table.insert(out, npc)
		end
	end
	return out
end

-- hold npc in a moment or pair playing name until untilT, lag (seconds) behind the beat
function Crowd.hold(self: Crowd, npc: Npc, busy: string, name: string, untilT: number, offset: number?, lag: number?)
	local s = stateOf(npc)
	s.busy, s.untilT, s.lag = busy, untilT, lag
	s.busyTrack = self:perform(npc, name, offset)
end

-- how far npc stands from where its pair started (0 out of a pair)
function Crowd.offAt(self: Crowd, npc: Npc): number
	local at = stateOf(npc).at
	if at == nil then
		return 0
	end
	local x, z = self.env.flat(npc)
	return math.sqrt((x - at[1]) ^ 2 + (z - at[2]) ^ 2)
end

-- end npc's moment or pair (and its partner's); back, it goes back to its move on the beat
function Crowd.release(self: Crowd, npc: Npc, back: boolean)
	local s = stateOf(npc)
	local was, held = s.busy, s.busyTrack
	s.busy, s.busyTrack, s.lag = nil, nil, nil
	if was == PAIR then
		local facing = s.facing
		if s.at ~= nil and facing ~= nil and self:offAt(npc) <= self.env.C.SpotReach then
			self.env.setFacing(npc, facing)
		end
		local partner = s.partner
		s.partner, s.at, s.facing = nil, nil, nil
		if partner ~= nil and partner.club ~= nil and partner.club.partner == npc then
			self:release(partner, back)
		end
	end
	if back and held ~= nil and npc.action == held and s.name ~= nil then
		self:perform(npc, s.name)
	end
end

-- the moment of the drop at `time` on track key
function Crowd.moment(self: Crowd, key: string, time: number)
	local env, C = self.env, self.env.C
	local name = C.Moment[self:kind(key)]
	local _, bpm = self:music()
	local beat = self:beat(name, bpm)
	if beat == nil then
		self:once("moment:" .. name, "no beat to time the moment's " .. name .. " (no tempo, no DanceBeats): no moment")
		return
	end
	-- every clubber joins; the share is drawn over the rest
	local pool, joining = {}, {}
	for _, npc in self:free() do
		if self:track(npc, name) ~= nil then
			table.insert(if npc.clubber == true then joining else pool, npc)
		end
	end
	for _ = 1, DanceCrowd.momentCount(C, #pool, env.rng) do
		table.insert(joining, table.remove(pool, env.rng:NextInteger(1, #pool)) :: Npc)
	end
	local untilT = env.clock() + C.MomentBeats * beat
	for _, npc in joining do
		self:hold(npc, MOMENT, name, untilT, nil, DanceCrowd.lag(C, key, time, npc.name, env.random))
	end
end

-- cue is any: a drop signal's BindableEvent payload, checked here before it is read
function Crowd.cue(self: Crowd, cue: any)
	local env, C = self.env, self.env.C
	if type(cue) ~= "table" then
		self:once("cue", "a drop signal's cue is not a table: skipped")
		return
	end
	if cue.kind ~= env.drop then
		return
	end
	local bpm = if C.Tempo ~= nil then C.Tempo[cue.track] else nil
	if bpm ~= nil and env.tempo.hyped(env.eventOn(), cue.track) then
		self.boostUntil = env.clock() + C.DropBoost * C.PhraseBeats * SECONDS_A_MINUTE / bpm
		for _, npc in self:free() do
			self:play(npc)
		end
	end
	if cue.peak == true and (env.eventOn() or env.rng:NextNumber() < C.MomentChance) then
		self:moment(cue.track, cue.time)
	end
end

-- the free dancers standing still that have both pair moves
function Crowd.ready(self: Crowd): { Npc }
	local env, C = self.env, self.env.C
	local ready = {}
	for _, npc in self:free() do
		if not env.moving(npc) and self:track(npc, C.PairMove) ~= nil and self:track(npc, C.PairPartner) ~= nil then
			table.insert(ready, npc)
		end
	end
	return ready
end

-- every two of ready standing a pair's gap apart
function Crowd.couples(self: Crowd, ready: { Npc }): { { Npc } }
	local env, C = self.env, self.env.C
	local couples = {}
	for i = 1, #ready do
		local ax, az = env.flat(ready[i])
		for j = i + 1, #ready do
			local bx, bz = env.flat(ready[j])
			local d = math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
			if d >= C.PairRange[1] and d <= C.PairRange[2] then
				table.insert(couples, { ready[i], ready[j] })
			end
		end
	end
	return couples
end

function Crowd.pair(self: Crowd)
	local env, C = self.env, self.env.C
	local _, bpm, seconds = self:music()
	local beat = self:beat(C.PairMove, bpm)
	if beat == nil then
		self:once("pair", "no beat to time a pair's " .. C.PairMove .. " (no tempo, no DanceBeats): no pair")
		return
	end
	local couples = self:couples(self:ready())
	if #couples == 0 then
		return
	end
	local p = couples[env.rng:NextInteger(1, #couples)]
	local untilT = env.clock() + C.PairBeats * beat
	-- one start for both: PairMove's beat-synced place (its loop's start when no track plays)
	local key = self:music()
	local hyped = env.tempo.hyped(env.eventOn(), key)
	local offset = 0
	if seconds ~= nil then
		local at = env.tempo.position(C.PairMove, bpm, seconds, self:downbeat(key), hyped)
		if at ~= nil then
			offset = at
		end
	end
	for k, npc in p do
		local other = p[3 - k]
		local s = stateOf(npc)
		local x, z = env.flat(npc)
		s.at, s.facing, s.partner = { x, z }, env.facing(npc), other
		env.setFacing(npc, env.toward(npc, other))
		self:hold(npc, PAIR, if k == 1 then C.PairMove else C.PairPartner, untilT, offset)
	end
end

-- npc's moment or pair ends when its move was stopped, its time is up or (a pair) it left its place
function Crowd.expire(self: Crowd, npc: Npc, now: number)
	local env, C = self.env, self.env.C
	local s = stateOf(npc)
	if s.busy ~= nil and npc.action ~= s.busyTrack then
		self:release(npc, false) -- its move was stopped
	elseif
		(s.busy ~= nil and now >= s.untilT) or (s.busy == PAIR and (env.moving(npc) or self:offAt(npc) > C.SpotReach))
	then
		self:release(npc, true)
	end
end

function Crowd.tick(self: Crowd)
	local env, C = self.env, self.env.C
	local now = env.clock()
	local last = self.last
	local dt = if last ~= nil then now - last else 0
	self.last = now
	local event = env.eventOn()
	for i = #self.npcs, 1, -1 do
		local npc = self.npcs[i]
		if npc.model.Parent == nil then
			self:rest(npc)
			table.remove(self.npcs, i)
		else
			self:expire(npc, now)
			local s = stateOf(npc)
			if s.stint == true and s.stickEvent ~= event then
				self:restick(npc, event)
			end
		end
	end
	local rate = if event then C.PairRate.event else C.PairRate.normal
	if env.rng:NextNumber() < rate * dt / SECONDS_A_MINUTE then
		self:pair()
	end
end

-- every dancer's playing move at its rate, phase-locked while hyped (a moment's dancer its lag behind the beat; a move
-- ClubDance did not start is left alone)
function Crowd.lock(self: Crowd)
	local env = self.env
	local key, bpm, seconds = self:music()
	local hyped = env.tempo.hyped(env.eventOn(), key)
	local downbeat = self:downbeat(key)
	for _, npc in self.npcs do
		local s = stateOf(npc)
		local on, onTrack = s.on, s.onTrack
		if npc.model.Parent ~= nil and on ~= nil and onTrack ~= nil and npc.action == onTrack then
			local lagged = if seconds ~= nil then seconds - (if s.lag ~= nil then s.lag else 0) else nil
			env.tempo.steer(onTrack, on, bpm, lagged, downbeat, hyped)
		end
	end
end

-- ---------------------------------------------------------------- the sticks
function DanceCrowd.stickChance(C: Values, event: boolean, clubber: boolean): number
	local share = if event then C.StickShare.event else C.StickShare.normal
	return if clubber then share * C.StickClubber else share
end

-- the chance a dancer in a stint, its sticks drawn in mode from (true: the event), takes them up (or, holding, puts them
-- down) as the mode changes to to, so the share of the stints becomes stickChance's for to: a rise from a to b takes
-- (b - a) / (1 - a) of those without, a fall keeps b / a of the holders
function DanceCrowd.stickSwitch(C: Values, from: boolean, to: boolean, clubber: boolean, holding: boolean): number
	local a, b = DanceCrowd.stickChance(C, from, clubber), DanceCrowd.stickChance(C, to, clubber)
	if holding then
		return if b < a then 1 - b / a else 0
	end
	return if b > a then math.min((b - a) / (1 - a), 1) else 0
end

-- a stint starts: npc (no hype DJ) picks the sticks up at its chance, for the whole stint (re-drawn as the event mode
-- changes: restick)
function Crowd.stint(self: Crowd, npc: Npc)
	local s = self:state(npc)
	self:rest(npc)
	if npc.role ~= nil then
		return
	end
	local env = self.env
	local event = env.eventOn()
	s.stint, s.stickEvent = true, event
	if env.rng:NextNumber() < DanceCrowd.stickChance(env.C, event, npc.clubber == true) then
		s.sticks = env.sticks(npc)
	end
end

-- the event mode is now event, not the one npc's sticks were drawn in: it takes them up or puts them down at
-- stickSwitch's chance
function Crowd.restick(self: Crowd, npc: Npc, event: boolean)
	local s, env = stateOf(npc), self.env
	local remove = s.sticks
	local holding = remove ~= nil
	local chance = DanceCrowd.stickSwitch(env.C, s.stickEvent == true, event, npc.clubber == true, holding)
	if env.rng:NextNumber() < chance then
		if remove ~= nil then
			remove()
			s.sticks = nil
		else
			s.sticks = env.sticks(npc)
		end
	end
	s.stickEvent = event
end

-- the stint is over: npc's sticks go
function Crowd.rest(_self: Crowd, npc: Npc)
	local s = npc.club
	if s ~= nil then
		s.stint = nil
		local remove = s.sticks
		if remove ~= nil then
			remove()
			s.sticks = nil
		end
	end
end

return table.freeze(DanceCrowd)
