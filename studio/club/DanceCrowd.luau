--!strict
-- ECLIPSE's dancing controller, pure Luau over an env (ClubDance's contract: the draw, the tempo, the moments, the pairs
-- and the sticks' draws are described in studio/club/ClubDance.luau's header, which re-exports every name here).
-- ClubDance.start wires it to the place; the offline tests (studio/club/tests/dance.luau) drive it through ClubDance.
--   DanceCrowd.new(env)          -- the controller (ClubDance.new): play, cue, tick, lock, stint, rest, pair, perform,
--                                -- rate, music, held, and its dancers in .npcs
--   DanceCrowd.weights, momentCount, lag, stickChance, stickSwitch -- ClubDance's pure functions of the same names
--   DanceCrowd.BUSY              -- what holds a dancer (npc.club.busy): BUSY.Moment, BUSY.Pair
-- Types: Track, State, Npc, Tempo, Values, Env, Grid, Crowd (ClubDance's, re-exported there). Grid is a track's shared
-- beat (the show's, brief 41 item 20): { bpm (the nominal tempo), at (seconds) -> beats since the grid's zero }. With
-- env.grid giving one for the playing track, every move's place and lock is on it (DanceTempo.positionAt, steerAt) at
-- its bpm; with no env.grid, or nil back (the Dancers switch off, no Track), the cue map's grid as before. A track's
-- tempo is Kit.ClubLife.Tempo's, else env.published's (the Tempo_<key> ClubLife publishes). Under tempo (env.music's
-- speed, a player DJ's deck: song seconds per server second, nil or 1 the track's own) the dancers keep time: the track
-- plays as one at its tempo times the speed, its song seconds over the speed in real seconds, so every rate is the speed
-- times the track's own and every place stays on the song's beat (the cue map's grid becomes the same beat as a shared
-- one); at speed 1 nothing changes.
-- The clients' play (brief 61 item 242): with env.anim on (NpcAnimSwitch, Kit.Npc.ClientAnim) the server plays no move
-- and steers none. Each start is a record (DanceRecord) handed to env.setAction, which publishes it on the body's Act slot:
-- on the Music clock at the song's seconds, its key and speed (env.music's), the place and rate the server would have
-- set, the dancer's lag and a moment's or pair's beats; with no song, on the Server clock from now. A pair's move starts
-- on its first loop at or after Kit.ClubLife.PairTurn (its turn to face its partner, on the server's time), its time held
-- that much longer. lock() plays nothing then: it publishes a dancer's record again when the track's key or the move's
-- rate has changed since (an event, a hype or a speed change), and each client's runner keeps the beat. Off, everything
-- runs as the server-played path above.
-- No Roblox API but the types and Random.new (ClubDance.lag's default, called only when no newRandom is given).
-- ModuleScript at ServerScriptService.DalbitClub.DanceCrowd. Mirror of studio/club/DanceCrowd.luau in the project
-- folder.
local DanceRecord = require("./DanceRecord")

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
	pubKey: string?, -- the clients' play: the track key and rate its last record was made at, and real seconds from
	pubRate: number?, -- then until its move began (a pair's turn and wait)
	beginsIn: number?,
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
	hyped: (boolean, string?, { string }?) -> boolean,
	rate: (string, number?, boolean, number?) -> number,
	position: (string, number?, number, number, boolean, number?) -> number?,
	steer: (Track, string, number?, number?, number, boolean, number?) -> (),
	positionAt: (string, number?, number, boolean, number?) -> number?,
	steerAt: (Track, string, number?, number?, boolean, number?) -> (),
	cycle: (string, number?, boolean) -> number?,
	heard: (number?, Grid, number) -> (number, number?, Grid),
	steerHeard: (Track, string, number?, number?, Grid?, number, boolean, number?) -> (),
}

-- the clients' play (DanceCrowd's header): the switch, the record's clock and priority names (NpcAnimNames': a move's,
-- and a DJ's drop move's above it), the server clock and a move's animation id (nil: none)
export type Anim = {
	on: () -> boolean,
	clock: { Music: string, Server: string },
	priority: string,
	shotPriority: string,
	serverNow: () -> number,
	id: (name: string) -> number?,
}

export type Record = DanceRecord.Record

-- a track's shared beat (the show's, ClubBeat's): its nominal bpm and the beats since the grid's zero at song seconds
-- (nil when not finite)
export type Grid = {
	bpm: number,
	at: (seconds: number) -> number?,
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
	PairTurn: number,
	Fade: number,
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
	music: () -> (string?, number?, number?), -- the playing track's key, its song seconds and its speed (nil: 1)
	eventOn: () -> boolean,
	setAction: (Npc, Track?, Record?) -> (),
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
	-- the playing track's shared beat while the Dancers switch is on (nil, or nil back: the cue map's grid)
	grid: ((key: string) -> Grid?)?,
	-- a track's published tempo (ClubLife's Tempo_<key>: its analysis's when Kit.ClubLife.Tempo names none)
	published: ((key: string) -> number?)?,
	-- the clients' play (nil: the server plays every move)
	anim: Anim?,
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

-- the playing track's key, its tempo (nil when unpublished; the shared beat's nominal one on it), seconds into it
-- and its shared beat (nil: the cue map's grid), each as heard under the music's speed (Crowd.tempoed)
function Crowd.music(self: Crowd): (string?, number?, number?, Grid?)
	local env = self.env
	local key, seconds, speed = env.music()
	local grid = if key ~= nil and env.grid ~= nil then env.grid(key) else nil
	local bpm = if grid ~= nil then grid.bpm elseif key ~= nil then self:bpmOf(key) else nil
	return self:tempoed(key, bpm, seconds, grid, speed)
end

-- the music as heard at speed (song seconds per real second): unchanged at nil or 1; else its tempo times the speed, its
-- seconds over the speed and its beat on the song's (the cue map's grid made a shared one from the first cue), so a rate
-- is the speed times the track's own and a place stays on the song's beat. A speed that is no positive number is
-- warned once and read as 1
function Crowd.tempoed(
	self: Crowd,
	key: string?,
	bpm: number?,
	seconds: number?,
	grid: Grid?,
	speed: number?
): (string?, number?, number?, Grid?)
	if speed == nil or speed == 1 or key == nil or bpm == nil then
		return key, bpm, seconds, grid
	end
	if not (speed > 0 and speed < math.huge) then
		self:once("speed", "music speed " .. tostring(speed) .. " is no positive number: dancers at the track's own")
		return key, bpm, seconds, grid
	end
	local song: Grid = if grid ~= nil then grid else self:cueGrid(key, bpm)
	local heardBpm, heardSeconds, heard = self.env.tempo.heard(seconds, song, speed)
	return key, heardBpm, heardSeconds, heard
end

-- key's cue map grid as a shared beat at bpm: the beats since its first cue
function Crowd.cueGrid(self: Crowd, key: string, bpm: number): Grid
	local downbeat = self:downbeat(key)
	return {
		bpm = bpm,
		at = function(seconds: number): number?
			return (seconds - downbeat) * bpm / SECONDS_A_MINUTE
		end,
	}
end

-- key's tempo: Kit.ClubLife.Tempo's, else the published one (nil when neither names it)
function Crowd.bpmOf(self: Crowd, key: string): number?
	local env = self.env
	local tempo = env.C.Tempo
	local bpm = if tempo ~= nil then tempo[key] else nil
	if bpm == nil and env.published ~= nil then
		bpm = env.published(key)
	end
	return bpm
end

-- name's loop position at `seconds` into track key: on the shared beat (grid) or counted from the cue map's first cue
function Crowd.place(
	self: Crowd,
	name: string,
	key: string?,
	bpm: number?,
	seconds: number,
	grid: Grid?,
	hyped: boolean
): number?
	local tempo = self.env.tempo
	if grid ~= nil then
		local beats = grid.at(seconds)
		return if beats ~= nil then tempo.positionAt(name, bpm, beats, hyped) else nil
	end
	return tempo.position(name, bpm, seconds, self:downbeat(key), hyped)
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

-- whether the clients play the moves (env.anim on)
function Crowd.clientAnim(self: Crowd): boolean
	local anim = self.env.anim
	return anim ~= nil and anim.on()
end

-- the clients' record of name starting on npc now (DanceCrowd's header), from offset (the beat-synced place when nil),
-- after a wait of delay real seconds when given (a pair's turn); nil when name has no animation id (warned once)
function Crowd.record(self: Crowd, npc: Npc, name: string, offset: number?, delay: number?): Record?
	local env, C = self.env, self.env.C
	local anim = env.anim :: Anim
	local id = anim.id(name)
	if id == nil then
		self:once("id:" .. name, name .. " has no animation id: its record is its track's own")
		return nil
	end
	local s = stateOf(npc)
	local key, bpm, seconds, grid = self:music()
	local hyped = env.tempo.hyped(env.eventOn(), key)
	local rate = env.tempo.rate(name, bpm, hyped)
	local at = offset
	if at == nil and seconds ~= nil then
		at = self:place(name, key, bpm, seconds - (if s.lag ~= nil then s.lag else 0), grid, hyped)
	end
	local song, songSeconds, speed = env.music()
	local onSong = song ~= nil and songSeconds ~= nil
	local now = if onSong then songSeconds :: number else anim.serverNow()
	local scale = if onSong and speed ~= nil and speed > 0 then speed else 1
	local cycle = if delay ~= nil then env.tempo.cycle(name, bpm, hyped) else nil
	local rec = DanceRecord.make({
		id = id,
		name = name,
		track = if onSong then song else nil,
		clock = if onSong then anim.clock.Music else anim.clock.Server,
		now = now,
		position = if at ~= nil then at else 0,
		rate = rate,
		speed = if onSong then speed else nil,
		lag = s.lag,
		beats = if s.busy == MOMENT then C.MomentBeats elseif s.busy == PAIR then C.PairBeats else nil,
		looped = true,
		priority = anim.priority,
		fade = C.Fade,
		notBefore = if delay ~= nil then now + delay * scale else nil,
		period = if cycle ~= nil and bpm ~= nil then cycle * SECONDS_A_MINUTE / bpm else nil,
	})
	s.pubKey, s.pubRate = key, rate
	local lag = rec.lag
	s.beginsIn = (rec.start + (if lag ~= nil then lag else 0) - now) / scale
	return rec
end

-- play name on npc at the track's tempo, from offset (the beat-synced one when nil, its moment's lag behind the beat);
-- with the clients playing the moves, its record instead (Crowd.record), delay as there
function Crowd.perform(self: Crowd, npc: Npc, name: string, offset: number?, delay: number?): Track?
	local env = self.env
	local s = stateOf(npc)
	local t = self:track(npc, name)
	if self:clientAnim() then
		s.on, s.onTrack = name, t
		env.setAction(npc, t, if t ~= nil then self:record(npc, name, offset, delay) else nil)
		return t
	end
	env.setAction(npc, t)
	s.on, s.onTrack = name, t
	if t ~= nil then
		local key, bpm, seconds, grid = self:music()
		local hyped = env.tempo.hyped(env.eventOn(), key)
		t:AdjustSpeed(env.tempo.rate(name, bpm, hyped))
		local at = offset
		if at == nil and seconds ~= nil then
			local lagged = seconds - (if s.lag ~= nil then s.lag else 0)
			at = self:place(name, key, bpm, lagged, grid, hyped)
		end
		if at ~= nil then
			t.TimePosition = at
		end
	end
	return t
end

-- name's playback speed now, at the playing track's tempo and the hype
function Crowd.rate(self: Crowd, name: string): number
	local env = self.env
	local key, bpm = self:music()
	return env.tempo.rate(name, bpm, env.tempo.hyped(env.eventOn(), key))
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

-- hold npc in a moment or pair playing name until untilT, lag (seconds) behind the beat; with the clients playing the
-- moves, its move after a wait of delay real seconds (a pair's turn), held that much longer
function Crowd.hold(
	self: Crowd,
	npc: Npc,
	busy: string,
	name: string,
	untilT: number,
	offset: number?,
	lag: number?,
	delay: number?
)
	local s = stateOf(npc)
	s.busy, s.untilT, s.lag, s.beginsIn = busy, untilT, lag, nil
	s.busyTrack = self:perform(npc, name, offset, delay)
	local wait = s.beginsIn
	if delay ~= nil and wait ~= nil and wait > 0 then
		s.untilT += wait
	end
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
	local bpm = if type(cue.track) == "string" then self:bpmOf(cue.track) else nil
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
	local key, bpm, seconds, grid = self:music()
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
	local hyped = env.tempo.hyped(env.eventOn(), key)
	local offset = 0
	if seconds ~= nil then
		local at = self:place(C.PairMove, key, bpm, seconds, grid, hyped)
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
		self:hold(npc, PAIR, if k == 1 then C.PairMove else C.PairPartner, untilT, offset, nil, C.PairTurn)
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
	if self:clientAnim() then
		self:republish()
		return
	end
	local env = self.env
	local key, bpm, seconds, grid = self:music()
	local hyped = env.tempo.hyped(env.eventOn(), key)
	local downbeat = if grid == nil then self:downbeat(key) else 0
	for _, npc in self.npcs do
		local s = stateOf(npc)
		local on, onTrack = s.on, s.onTrack
		if npc.model.Parent ~= nil and on ~= nil and onTrack ~= nil and npc.action == onTrack then
			env.tempo.steerHeard(onTrack, on, bpm, seconds, grid, downbeat, hyped, s.lag)
		end
	end
end

-- the clients' play: each dancer's move ClubDance started published again from the beat when the track's key or the
-- move's rate has changed since its last record (DanceCrowd's header)
function Crowd.republish(self: Crowd)
	local env = self.env
	local key, bpm = self:music()
	local hyped = env.tempo.hyped(env.eventOn(), key)
	for _, npc in self.npcs do
		local s = stateOf(npc)
		local on, onTrack = s.on, s.onTrack
		if npc.model.Parent ~= nil and on ~= nil and onTrack ~= nil and npc.action == onTrack then
			if s.pubKey ~= key or s.pubRate ~= env.tempo.rate(on, bpm, hyped) then
				self:perform(npc, on)
			end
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
