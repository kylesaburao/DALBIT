-- ECLIPSE's dancing (brief 18 item 16): which move a dancer plays, at the playing track's tempo and on its beat; the
-- crowd moments on a peak; the Jumpstyle pairs; the glowsticks. ClubLife's dancers (the pit's and the VIP floor's) and
-- the B2B's hype DJs dance through it. Values from Kit.ClubLife.
--   ClubDance.start(o)        -- in the place: the controller ClubLife plays its dancers through, from
--                             -- o = { Kit, NpcBody, clubState (ServerStorage.<Event.folder>), dalbit (Workspace.Dalbit),
--                             -- rng (a Random), owner (ClubLife's script) }. It hears the drop signal
--                             -- (clubState.<Kit.ClubLife.DropSignal>, whenever that exists) and ticks every Tick while
--                             -- owner is parented
--   ClubDance.new(env)        -- the controller itself, pure Luau over env (below), so the offline tests
--                             -- (studio/club/tests/dance.luau) drive it:
--     crowd:play(npc)         -- npc's next move, drawn and played on the beat (ClubLife's danceTrack)
--     crowd:cue(cue)          -- one cue of the drop signal, { track, kind, time, peak }
--     crowd:tick()            -- ends moments and pairs that are over, now and then starts a pair, and re-draws the
--                             -- sticks of the dancers in a stint when the event mode has changed since their draw
--     crowd:lock()            -- every dancer's playing move set to its rate, and while hyped phase-locked to the
--                             -- track's beat (DanceTempo.steer); start() runs it every LockTick
--     crowd:stint(npc)        -- a dancing stint starts (ClubLife's dance): npc may pick the sticks up for it
--     crowd:rest(npc)         -- the stint is over: its sticks go
--     crowd:pair()            -- a pair now, if two free dancers stand a pair's gap apart
--     crowd:perform(npc, name, offset?) -- play name on npc at the track's tempo, from offset or on the beat
--     crowd:held(npc)         -- whether a moment or pair holds npc (ClubLife keeps it in place, no drift or shuffle,
--                             -- until it is released)
--   ClubDance.weights(C, kind, boosted, clubber) -- the move sets' shares for a kind of track (Kit.ClubLife.Mix's
--                             -- key), with the drop's lift when boosted, and the hard share times ClubberHard (the
--                             -- rest scaled to make room) for a clubber
--   ClubDance.momentCount(C, n, rng) -- how many of n free dancers join a moment
--   ClubDance.lag(C, key, time, who, newRandom?) -- seconds dancer `who` (its name) starts after the beat in the moment
--                             -- of the drop at `time` on track `key`: Kit.ClubLife.MomentLag's lognormal (a standard
--                             -- normal by Box-Muller from a Random seeded from key, time and who, so the same each
--                             -- time), clamped at its cap, never negative. newRandom (seed) -> a Random, Random.new
--                             -- when nil. A moment's dancers and ClubLife's hype DJs on a drop's Jump start by it
--   ClubDance.stickChance(C, event, clubber) -- the chance a dancer picks the sticks up for a stint
--   ClubDance.stickSwitch(C, from, to, clubber, holding) -- the chance a dancer in a stint takes the sticks up (or,
--                             -- holding, puts them down) as the event mode changes from one to the other
--   ClubDance.sticks(character) -- a Neon stick welded in each hand; returns the function that removes them
--
-- The draw: a dancer's kind of track is Hard on a key of ECLIPSE's Kit.Sound.Party list and Club otherwise; a hype DJ
-- (an npc with a role, ClubLife's DJs) draws Hype. An experienced clubber (npc.clubber, set by ClubLife's spawn; about
-- a third of the crowd) weighs the hard set ClubberHard times as much on every track. A set is drawn by its Mix share
-- among the sets the npc has a loaded move in (an id of 0 is not loaded), then a move of that set: one of the dancer's
-- favourites of the set (FavouriteCount of its loaded moves, picked on first use) at FavouriteShare, else another. For DropBoost phrases
-- after a drop on a hard track or in the event (DanceTempo.hyped; PhraseBeats beats at the track's tempo; a track
-- with no tempo has no boost) the hard share is lifted by DropLift, and every free dancer draws again at the drop; a
-- club track's drop on a normal night lifts nothing.
-- Tempo: every move, a hype DJ's too, plays at DanceTempo.rate for the track's tempo (Kit.ClubLife.Tempo; none, speed
-- 1): the track's tempo on a normal night's club track, whole beat cycles (Kit.ClubLife.HardCycle) on a hard track or
-- in the event (DanceTempo.hyped), from DanceTempo.position, so its beat 0 lands on the track's beat grid, counted from
-- its cue map's first cue. Every LockTick lock() sets each playing move's speed again (an event or track change takes
-- at once) and, while hyped, nudges it back onto the grid (DanceTempo.steer), never jumping its TimePosition.
-- Moments: on a peak, in the event always, else at MomentChance: every free clubber and a share drawn in MomentShare
-- of the other free dancers (free: not hype DJs, dancing their move, in no moment or pair) play the kind of track's
-- Moment move from the beat for MomentBeats of the track's beats (the move's own beats with no tempo), each its own
-- ClubDance.lag behind the beat (the lock holds it there), then go back to their moves on the beat.
-- Pairs: at PairRate a minute (event or normal), two free dancers standing still within PairRange of each other turn
-- to face each other where they stand and play PairMove and PairPartner from one start for PairBeats beats, then turn
-- back and go back to their moves. Either leaving its place (a drift, a push past SpotReach) ends the pair for both.
-- A moment or pair holds its move against the move changes; once its move is stopped (the stint ends, a walk back) it
-- is over. Glowsticks: gear over whatever move plays. As a stint starts a crowd dancer picks them up at StickShare
-- (the event's while it is on, a normal night's otherwise; StickClubber times that for a clubber) and holds them till
-- the stint ends; a hype DJ never does. When the event mode changes mid-stint the next tick draws again, at
-- stickSwitch's chance: as the event starts some dancers without sticks take them up, as it ends some holders put them
-- down, so the share in the stints running is the new mode's at once.
--
-- env: C (Kit.ClubLife), hard (the hard track keys), tempo (DanceTempo), rng (NextNumber, NextInteger), clock ()
-- -> seconds, music () -> (track key?, seconds?), eventOn () -> boolean, setAction (npc, track) (NpcBody's), load
-- (npc, name) -> track? (a move ClubLife's loadDances does not load: the pair's partner), flat (npc) -> (x, z), moving (npc)
-- -> boolean, facing (npc) -> rotation, setFacing (npc, rotation), toward (npc, other) -> rotation, sticks (npc) ->
-- remover, random (seed) -> a Random (ClubDance.lag's; Random.new when nil). An npc is NpcBody's record (name,
-- dances, action, model, role); its state here is npc.club.
-- ModuleScript at ServerScriptService.DalbitClub.ClubDance. Mirror of studio/club/ClubDance.luau in the project folder.
local ClubDance = {}

local SECONDS_A_MINUTE = 60 -- a BPM's minute
local SEED_MOD = 2 ^ 31 - 1 -- a lag's seed is a string hash taken modulo this prime, well inside Random's seed range
local SEED_BASE = 31 -- the hash's polynomial base (the usual string hash's)
local SEED_TIME = "%.3f" -- a cue's time to the millisecond in the seed (the cue maps' precision is coarser)
-- the kinds of track and the move set the drop lifts (Kit.ClubLife.Mix's and Moves' keys)
local HARD, CLUB, HYPE = "Hard", "Club", "Hype"
local MOMENT, PAIR = "moment", "pair"
-- the rig's hands, R15's then R6's, and the grip attachment in each (Roblox's names)
local HANDS = {
	{ hand = "RightHand", arm = "Right Arm", grip = "RightGripAttachment" },
	{ hand = "LeftHand", arm = "Left Arm", grip = "LeftGripAttachment" },
}

function ClubDance.weights(C, kind: string, boosted: boolean, clubber: boolean): { [string]: number }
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
	if clubber and out[HARD] then
		local sum = 1 + out[HARD] * (C.ClubberHard - 1)
		for set, share in out do
			out[set] = (if set == HARD then share * C.ClubberHard else share) / sum
		end
	end
	return out
end

function ClubDance.momentCount(C, n: number, rng): number
	if n == 0 then
		return 0
	end
	local share = rng:NextNumber(C.MomentShare[1], C.MomentShare[2])
	return math.clamp(math.round(share * n), 1, n)
end

-- ---------------------------------------------------------------- the controller
local Crowd = {}
Crowd.__index = Crowd

function ClubDance.new(env)
	return setmetatable({ env = env, npcs = {}, boostUntil = -math.huge, last = nil, downbeats = {} }, Crowd)
end

function Crowd:state(npc)
	local s = npc.club
	if not s then
		s = { favourites = {} }
		npc.club = s
		table.insert(self.npcs, npc)
	end
	return s
end

-- the playing track's key, its tempo (nil when unpublished) and seconds into it
function Crowd:music()
	local C = self.env.C
	local key, seconds = self.env.music()
	return key, key and C.Tempo and C.Tempo[key], seconds
end

function Crowd:kind(key): string
	return if key and table.find(self.env.hard, key) then HARD else CLUB
end

-- seconds of one beat for name at bpm (its own beat with no tempo), or nil when neither is known
function Crowd:beat(name, bpm): number?
	local tempo = bpm or self.env.tempo.base(name)
	return if tempo then SECONDS_A_MINUTE / tempo else nil
end

function Crowd:downbeat(key): number
	if self.downbeats[key] == nil then
		self.downbeats[key] = self.env.tempo.downbeat(self.env.C.Cues[key])
	end
	return self.downbeats[key]
end

-- npc's track for name; the pair's partner, which ClubLife's loadDances does not load, is loaded on first use
function Crowd:track(npc, name)
	local t = npc.dances[name]
	local s = npc.club
	if not t and name == self.env.C.PairPartner and not s.partnerTried then
		s.partnerTried = true
		t = self.env.load(npc, name)
		npc.dances[name] = t
	end
	return t
end

-- a string's seed for ClubDance.lag
local function seedOf(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * SEED_BASE + string.byte(text, i)) % SEED_MOD
	end
	return h
end

function ClubDance.lag(C, key: string, time: number, who: string, newRandom: ((number) -> any)?): number
	local L = C.MomentLag
	local rng = (newRandom or Random.new)(seedOf(key .. "|" .. string.format(SEED_TIME, time) .. "|" .. who))
	local u1, u2 = rng:NextNumber(), rng:NextNumber()
	local z = math.sqrt(-2 * math.log(1 - u1)) * math.cos(2 * math.pi * u2) -- 1 - u1 is in (0, 1]
	return math.min(L.median * math.exp(L.spread * z), L.cap)
end

-- play name on npc at the track's tempo, from offset (the beat-synced one when nil, its moment's lag behind the beat)
function Crowd:perform(npc, name, offset)
	local env = self.env
	local t = self:track(npc, name)
	env.setAction(npc, t)
	npc.club.on, npc.club.onTrack = name, t
	if t then
		local key, bpm, seconds = self:music()
		local hyped = env.tempo.hyped(env.eventOn(), key)
		t:AdjustSpeed(env.tempo.rate(name, bpm, hyped))
		local lagged = seconds and seconds - (npc.club.lag or 0)
		local at = offset or (lagged and env.tempo.position(name, bpm, lagged, self:downbeat(key), hyped))
		if at then
			t.TimePosition = at
		end
	end
	return t
end

-- npc's loaded moves of a set
function Crowd:loaded(npc, set)
	local out = {}
	for _, name in self.env.C.Moves[set] do
		if npc.dances[name] then
			table.insert(out, name)
		end
	end
	return out
end

-- npc's next move for a kind of track (nil when it has none loaded)
function Crowd:draw(npc, kind)
	local C, rng = self.env.C, self.env.rng
	local w = ClubDance.weights(C, kind, self.env.clock() < self.boostUntil, npc.clubber == true and not npc.role)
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
	local moves = self:loaded(npc, set)
	local s = npc.club
	local favs = s.favourites[set]
	if not favs then
		local pool = table.clone(moves)
		favs = {}
		while #favs < C.FavouriteCount and #pool > 0 do
			table.insert(favs, table.remove(pool, rng:NextInteger(1, #pool)))
		end
		s.favourites[set] = favs
	end
	local others = {}
	for _, name in moves do
		if not table.find(favs, name) then
			table.insert(others, name)
		end
	end
	local pool = if #others == 0 or (#favs > 0 and rng:NextNumber() < C.FavouriteShare) then favs else others
	return pool[rng:NextInteger(1, #pool)]
end

function Crowd:play(npc)
	local s = self:state(npc)
	if s.busy then
		if npc.action == s.busyTrack then
			return -- a moment or pair holds its move
		end
		self:release(npc, false)
	end
	local key = self:music()
	local name = self:draw(npc, if npc.role then HYPE else self:kind(key))
	s.name = name
	if name then
		s.track = self:perform(npc, name)
	else
		s.track = nil
		self.env.setAction(npc, nil)
	end
end

-- whether a moment or pair holds npc
function Crowd:held(npc): boolean
	return npc.club ~= nil and npc.club.busy ~= nil
end

-- the crowd dancers free for a moment or pair: no hype DJs, dancing their move, in no moment or pair
function Crowd:free()
	local out = {}
	for _, npc in self.npcs do
		local s = npc.club
		if not npc.role and npc.model.Parent and not s.busy and s.track and npc.action == s.track then
			table.insert(out, npc)
		end
	end
	return out
end

-- hold npc in a moment or pair playing name until untilT, lag (seconds) behind the beat
function Crowd:hold(npc, busy, name, untilT, offset, lag)
	local s = npc.club
	s.busy, s.untilT, s.lag = busy, untilT, lag
	s.busyTrack = self:perform(npc, name, offset)
end

-- how far npc stands from where its pair started
function Crowd:offAt(npc): number
	local x, z = self.env.flat(npc)
	local at = npc.club.at
	return math.sqrt((x - at[1]) ^ 2 + (z - at[2]) ^ 2)
end

-- end npc's moment or pair (and its partner's); back, it goes back to its move on the beat
function Crowd:release(npc, back)
	local s = npc.club
	local was, held = s.busy, s.busyTrack
	s.busy, s.busyTrack, s.lag = nil, nil, nil
	if was == PAIR then
		if s.at and self:offAt(npc) <= self.env.C.SpotReach then
			self.env.setFacing(npc, s.facing)
		end
		local partner = s.partner
		s.partner, s.at, s.facing = nil, nil, nil
		if partner and partner.club.partner == npc then
			self:release(partner, back)
		end
	end
	if back and held and npc.action == held and s.name then
		self:perform(npc, s.name)
	end
end

-- the moment of the drop at `time` on track key
function Crowd:moment(key, time)
	local env, C = self.env, self.env.C
	local name = C.Moment[self:kind(key)]
	local _, bpm = self:music()
	local beat = self:beat(name, bpm)
	if not beat then
		return
	end
	-- every clubber joins; the share is drawn over the rest
	local pool, joining = {}, {}
	for _, npc in self:free() do
		if self:track(npc, name) then
			table.insert(if npc.clubber then joining else pool, npc)
		end
	end
	for _ = 1, ClubDance.momentCount(C, #pool, env.rng) do
		table.insert(joining, table.remove(pool, env.rng:NextInteger(1, #pool)))
	end
	local untilT = env.clock() + C.MomentBeats * beat
	for _, npc in joining do
		self:hold(npc, MOMENT, name, untilT, nil, ClubDance.lag(C, key, time, npc.name, env.random))
	end
end

function Crowd:cue(cue)
	if type(cue) ~= "table" or cue.kind ~= "drop" then
		return
	end
	local env, C = self.env, self.env.C
	local bpm = C.Tempo and C.Tempo[cue.track]
	if bpm and env.tempo.hyped(env.eventOn(), cue.track) then
		self.boostUntil = env.clock() + C.DropBoost * C.PhraseBeats * SECONDS_A_MINUTE / bpm
		for _, npc in self:free() do
			self:play(npc)
		end
	end
	if cue.peak and (env.eventOn() or env.rng:NextNumber() < C.MomentChance) then
		self:moment(cue.track, cue.time)
	end
end

function Crowd:pair()
	local env, C = self.env, self.env.C
	local _, bpm, seconds = self:music()
	local beat = self:beat(C.PairMove, bpm)
	if not beat then
		return
	end
	local ready = {}
	for _, npc in self:free() do
		if not env.moving(npc) and self:track(npc, C.PairMove) and self:track(npc, C.PairPartner) then
			table.insert(ready, npc)
		end
	end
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
	if #couples == 0 then
		return
	end
	local p = couples[env.rng:NextInteger(1, #couples)]
	local untilT = env.clock() + C.PairBeats * beat
	-- one start for both: PairMove's beat-synced place (its loop's start when no track plays)
	local key = self:music()
	local hyped = env.tempo.hyped(env.eventOn(), key)
	local offset = seconds and env.tempo.position(C.PairMove, bpm, seconds, self:downbeat(key), hyped) or 0
	for k, npc in p do
		local other = p[3 - k]
		local s = npc.club
		local x, z = env.flat(npc)
		s.at, s.facing, s.partner = { x, z }, env.facing(npc), other
		env.setFacing(npc, env.toward(npc, other))
		self:hold(npc, PAIR, if k == 1 then C.PairMove else C.PairPartner, untilT, offset)
	end
end

function Crowd:tick()
	local env, C = self.env, self.env.C
	local now = env.clock()
	local dt = now - (self.last or now)
	self.last = now
	local event = env.eventOn()
	for i = #self.npcs, 1, -1 do
		local npc = self.npcs[i]
		local s = npc.club
		if not npc.model.Parent then
			self:rest(npc)
			table.remove(self.npcs, i)
		else
			if s.busy and npc.action ~= s.busyTrack then
				self:release(npc, false) -- its move was stopped
			elseif s.busy and now >= s.untilT then
				self:release(npc, true)
			elseif s.busy == PAIR and (env.moving(npc) or self:offAt(npc) > C.SpotReach) then
				self:release(npc, true)
			end
			if s.stint and s.stickEvent ~= event then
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
function Crowd:lock()
	local env = self.env
	local key, bpm, seconds = self:music()
	local hyped = env.tempo.hyped(env.eventOn(), key)
	local downbeat = if key then self:downbeat(key) else 0
	for _, npc in self.npcs do
		local s = npc.club
		if npc.model.Parent and s.onTrack and npc.action == s.onTrack then
			env.tempo.steer(s.onTrack, s.on, bpm, seconds and seconds - (s.lag or 0), downbeat, hyped)
		end
	end
end

-- ---------------------------------------------------------------- the sticks
function ClubDance.stickChance(C, event: boolean, clubber: boolean): number
	local share = if event then C.StickShare.event else C.StickShare.normal
	return if clubber then share * C.StickClubber else share
end

-- the chance a dancer in a stint, its sticks drawn in mode from (true: the event), takes them up (or, holding, puts them
-- down) as the mode changes to to, so the share of the stints becomes stickChance's for to: a rise from a to b takes
-- (b - a) / (1 - a) of those without, a fall keeps b / a of the holders
function ClubDance.stickSwitch(C, from: boolean, to: boolean, clubber: boolean, holding: boolean): number
	local a, b = ClubDance.stickChance(C, from, clubber), ClubDance.stickChance(C, to, clubber)
	if holding then
		return if b < a then 1 - b / a else 0
	end
	return if b > a then math.min((b - a) / (1 - a), 1) else 0
end

-- a stint starts: npc (no hype DJ) picks the sticks up at its chance, for the whole stint (re-drawn as the event mode
-- changes: restick)
function Crowd:stint(npc)
	local s = self:state(npc)
	self:rest(npc)
	if npc.role then
		return
	end
	local env = self.env
	local event = env.eventOn()
	s.stint, s.stickEvent = true, event
	if env.rng:NextNumber() < ClubDance.stickChance(env.C, event, npc.clubber == true) then
		s.sticks = env.sticks(npc)
	end
end

-- the event mode is now event, not the one npc's sticks were drawn in: it takes them up or puts them down at
-- stickSwitch's chance
function Crowd:restick(npc, event: boolean)
	local s, env = npc.club, self.env
	local holding = s.sticks ~= nil
	if env.rng:NextNumber() < ClubDance.stickSwitch(env.C, s.stickEvent, event, npc.clubber == true, holding) then
		if holding then
			s.sticks()
			s.sticks = nil
		else
			s.sticks = env.sticks(npc)
		end
	end
	s.stickEvent = event
end

-- the stint is over: npc's sticks go
function Crowd:rest(npc)
	local s = npc.club
	if s then
		s.stint = nil
		if s.sticks then
			s.sticks()
			s.sticks = nil
		end
	end
end

function ClubDance.sticks(character: Model): () -> ()
	local Kit = require(game:GetService("ServerStorage"):WaitForChild("DalbitBuild"):WaitForChild("Kit"))
	local C = Kit.ClubLife
	for _, old in character:GetChildren() do
		if old.Name == C.StickName then
			old:Destroy()
		end
	end
	local made = {}
	for _, side in HANDS do
		local hand = character:FindFirstChild(side.hand) or character:FindFirstChild(side.arm)
		if hand and hand:IsA("BasePart") then
			local grip = hand:FindFirstChild(side.grip)
			-- through the fist at the grip, its length along the hand's front-to-back axis, as a held tool's handle
			local at = if grip and grip:IsA("Attachment") then CFrame.new(grip.Position) else CFrame.identity
			local stick = Instance.new("Part")
			stick.Name = C.StickName
			stick.Size = Vector3.new(C.StickWidth, C.StickWidth, C.StickLength)
			Kit.finish(stick, C.StickFinish, { decor = true, CastShadow = false })
			stick.Anchored = false
			stick.CanQuery = false
			stick.Massless = true
			stick.CFrame = hand.CFrame * at
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = hand, stick, at
			weld.Parent = stick
			if #made == 0 then
				local light = Instance.new("PointLight")
				light.Color = C.StickLightColor
				light.Range = C.StickLightRange
				light.Brightness = C.StickLightBrightness
				light.Shadows = false
				light.Parent = stick
			end
			stick.Parent = character
			table.insert(made, stick)
		end
	end
	return function()
		for _, stick in made do
			stick:Destroy()
		end
	end
end

-- ---------------------------------------------------------------- in the place
function ClubDance.start(o)
	local Kit, NpcBody = o.Kit, o.NpcBody
	local C = Kit.ClubLife
	local DanceTempo = require(game:GetService("ReplicatedStorage"):WaitForChild("DalbitClub"):WaitForChild("DanceTempo"))
	local zone = C.SoundZone
	-- the ECLIPSE set's player: Sound_<zone>'s AudioPlayer named by its playlist's first key, found again after a
	-- Building swap; none without a SoundZone (the dancers then dance at speed 1 from their loops' starts)
	local function player()
		if not zone then
			return nil
		end
		local b = o.dalbit:FindFirstChild("Building")
		local sound = b and b:FindFirstChild("Sound")
		local z = sound and sound:FindFirstChild("Sound_" .. zone)
		return z and z:FindFirstChild(Kit.Sound.Playlists[zone][1])
	end
	local crowd = ClubDance.new({
		C = C,
		hard = zone and Kit.Sound.Party[zone] or {},
		tempo = DanceTempo,
		rng = o.rng,
		clock = os.clock,
		music = function()
			local p = player()
			if p then
				return DanceTempo.track(p)
			end
			return nil, nil
		end,
		eventOn = function()
			return o.clubState:GetAttribute(C.Event.event) == true
		end,
		setAction = NpcBody.setAction,
		load = function(npc, name)
			return NpcBody.loadTrack(npc.animator, C.Anim[name], Enum.AnimationPriority.Action, true)
		end,
		flat = function(npc)
			local p = npc.root.Position
			return p.X, p.Z
		end,
		moving = function(npc)
			local v = npc.root.AssemblyLinearVelocity
			return Vector3.new(v.X, 0, v.Z).Magnitude > C.MovingSpeed
		end,
		facing = function(npc)
			return npc.align.CFrame
		end,
		setFacing = function(npc, rotation)
			npc.align.CFrame = rotation
		end,
		toward = function(npc, other)
			return NpcBody.facing(npc.root.Position, other.root.Position).Rotation
		end,
		sticks = function(npc)
			return ClubDance.sticks(npc.model)
		end,
	})
	local connections = {}
	local function hear(child)
		if child.Name == C.DropSignal and child:IsA("BindableEvent") then
			table.insert(connections, child.Event:Connect(function(cue)
				crowd:cue(cue)
			end))
		end
	end
	-- without a DropSignal name there are no cues: no drop boost and no moments
	if C.DropSignal then
		local signal = o.clubState:FindFirstChild(C.DropSignal)
		if signal then
			hear(signal)
		end
		table.insert(connections, o.clubState.ChildAdded:Connect(hear))
	end
	o.owner.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
	end)
	task.spawn(function()
		while o.owner.Parent do
			task.wait(C.Tick)
			crowd:tick()
		end
	end)
	task.spawn(function()
		while o.owner.Parent do
			task.wait(C.LockTick)
			crowd:lock()
		end
	end)
	return crowd
end

return ClubDance
