--!strict
-- A venue's dancing (brief 18 item 16, brief 46 item 40): which move a dancer plays, at the playing track's tempo and
-- on its beat; the crowd moments on a peak; the Jumpstyle pairs; the glowsticks. ClubLife's dancers (the pit's and the
-- VIP floor's), the B2B's hype DJs and a show venue's crowd and DJs (VenueStage) dance through it. Values from
-- Kit.ClubLife.
--   ClubDance.start(o)        -- in the place: one venue's controller, from o = { Kit, NpcBody, venue (its id, in the
--                             -- warnings), zone (its music zone), hard (its hard track keys), config (the name of its
--                             -- Configuration in ReplicatedStorage, read for its switch and its published tempos),
--                             -- gridSwitch (the attribute there that puts this controller on the shared beat:
--                             -- ShowBeatDancers, or ShowBeatDjs for a venue's DJs' own controller), eventAttribute
--                             -- (the event's attribute on clubState), dropSignal (its name in
--                             -- clubState), clubState (ServerStorage.<its event folder>), player (the venue's zone
--                             -- player, ClubLifeMusic.playerOf: nil while it is absent), rng (a Random), owner (the
--                             -- ClubLife script), beatSource (ClubLifeDeps' ClubBeat source; nil: the cue map's grid,
--                             -- warned while the Dancers switch is on), onAir (optional: () -> (held, key?, seconds?,
--                             -- speed?); while held, the music the tempo and the beat lock read is that key, its seconds
--                             -- and its speed (DanceCrowd's tempo: the dancers keep time with a deck's speed), a
--                             -- player DJ's deck on air (VenueStage's hold, VenueDance.onAir's source), nothing when it
--                             -- gives no key; not held or absent, the zone player's), cheer (optional: { folder,
--                             -- event }, DalbitMix's crowd bus ServerStorage.<folder>.<event>, MixLineNames.Bus' Folder
--                             -- and Crowd) }. It hears the drop signal (clubState.<dropSignal>, whenever that exists),
--                             -- and with cheer the crowd bus (whenever it exists): a firing (rating, zone) for this
--                             -- venue's zone (ClubDance.cheers) is a good blend on a player DJ's decks, and the dancers
--                             -- react (ClubDance.cheer; item 190.5: the dancers only, no sound). DalbitMix fires the bus
--                             -- (rating, zone) for every venue (MixVenue through MixVenues.crowd); a firing with no zone
--                             -- or another venue's zone cheers nothing here. It ticks every Tick while owner is
--                             -- parented. ClubLifeSetup.startDance passes ECLIPSE's values
--   ClubDance.new(env)        -- the controller itself (DanceCrowd's), pure Luau over env (below), so the offline tests
--                             -- (studio/club/tests/dance.luau) drive it:
--     crowd:play(npc)         -- npc's next move, drawn and played on the beat (ClubLife's danceTrack)
--     crowd:cue(cue)          -- one cue of the drop signal, { track, kind, time, peak }
--     crowd:tick()            -- ends moments and pairs that are over, now and then starts a pair, and re-draws the
--                             -- sticks of the dancers in a stint when the event mode has changed since their draw
--     crowd:lock()            -- every dancer's playing move published again when its rate or the track has changed;
--                             -- each client's runner keeps it on the track's beat; start() runs it every LockTick
--     crowd:stint(npc)        -- a dancing stint starts (ClubLife's dance): npc may pick the sticks up for it
--     crowd:rest(npc)         -- the stint is over: its sticks go
--     crowd:pair()            -- a pair now, if two free dancers stand a pair's gap apart
--     crowd:perform(npc, name, offset?) -- play name on npc at the track's tempo, from offset or on the beat; lock()
--                             -- republishes a move it started (VenueStage's DJs' acts, npc.dances holding them)
--     crowd:rate(name)        -- name's playback speed now (DanceTempo.rate at the playing track's tempo and the hype)
--     crowd:music()           -- the playing track's key, its tempo, seconds into it and its shared beat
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
--   ClubDance.cheers(zone, firedZone) -> boolean -- whether a crowd bus firing for firedZone is this venue's (zone, its
--                             -- music zone): both given and equal, so a firing with no zone (the hall's today) is not
--   ClubDance.cheer(crowd)    -- a good blend's cheer: a crowd moment now (crowd:moment) on the playing track at its
--                             -- seconds (env.music); nothing without a track
--   ClubDance.stickChance(C, event, clubber) -- the chance a dancer picks the sticks up for a stint
--   ClubDance.stickSwitch(C, from, to, clubber, holding) -- the chance a dancer in a stint takes the sticks up (or,
--                             -- holding, puts them down) as the event mode changes from one to the other
--   ClubDance.sticks(character) -- a Neon stick (ClubStick's) welded in each hand; returns the function that removes them
--
-- The draw: a dancer's kind of track is Hard on a key of env.hard (the venue's hard track keys) and Club otherwise; a
-- hype DJ (an npc with a role, ClubLife's DJs) draws Hype. An experienced clubber (npc.clubber, set by the venue's spawn;
-- about a third of the crowd) weighs the hard set ClubberHard times as much on every track. A set is drawn by its Mix share
-- among the sets the npc has a loaded move in (an id of 0 is not loaded), then a move of that set: one of the dancer's
-- favourites of the set (FavouriteCount of its loaded moves, picked on first use) at FavouriteShare, else another. For DropBoost phrases
-- after a drop on a hard track or in the event (DanceTempo.hyped; PhraseBeats beats at the track's tempo; a track
-- with no tempo has no boost) the hard share is lifted by DropLift, and every free dancer draws again at the drop; a
-- club track's drop on a normal night lifts nothing.
-- Tempo: every move, a hype DJ's too, plays at DanceTempo.rate for the track's tempo (Kit.ClubLife.Tempo; none, speed
-- 1): the track's tempo on a normal night's club track, whole beat cycles (Kit.ClubLife.HardCycle) on a hard track or
-- in the event (DanceTempo.hyped over o.hard), from DanceTempo.position, so its beat 0 lands on the track's beat grid,
-- counted from its cue map's first cue. With the Dancers switch on (the ShowBeatDancers attribute on o.config:
-- ReplicatedStorage.ClubLife's is Kit.ClubLife.ShowBeat.Dancers as ClubLife publishes it, read at each lookup so a flip
-- in Studio switches the server and the clients together) and the track's shared beat at
-- hand (ClubLifeDeps' ClubBeat Source), the grid is that beat instead (DanceTempo.positionAt at the Track's nominal
-- bpm), so a tempo that drifts moves the loops with it; off, or no Track (warned once per track), the cue map's grid.
-- Every LockTick lock() publishes a move again whose rate or track has changed (an event or track change takes at
-- once); each client's runner nudges a hyped move back onto the grid, never jumping its TimePosition.
-- Moments: on a peak, in the event always, else at MomentChance: every free clubber and a share drawn in MomentShare
-- of the other free dancers (free: not hype DJs, dancing their move, in no moment or pair) play the kind of track's
-- Moment move from the beat for MomentBeats of the track's beats (the move's own beats with no tempo), each its own
-- ClubDance.lag behind the beat (each client's lock holds it there), then go back to their moves on the beat.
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
-- env (ClubDance.Env): C (Kit.ClubLife), hard (the hard track keys), tempo (DanceTempo), rng (NextNumber, NextInteger),
-- clock () -> seconds, music () -> (track key?, seconds?), eventOn () -> boolean, setAction (npc, track, record) (NpcBody's),
-- load (npc, name) -> track? (a move ClubLife's loadDances does not load: the pair's partner), flat (npc) -> (x, z),
-- moving (npc) -> boolean, facing (npc) -> rotation, setFacing (npc, rotation), toward (npc, other) -> rotation, sticks
-- (npc) -> remover, random (seed) -> a Random (ClubDance.lag's; Random.new when nil), drop (a drop cue's kind,
-- ClubCues.KIND.drop), warn (message) (Roblox's warn in the place), grid (key) -> Grid? (the track's shared beat while
-- the Dancers switch is on; DanceCrowd.Grid), published (key) -> bpm? (the Tempo_<key> on o.config), anim (the
-- records' names and ids, ClubAnim.anim's; DanceCrowd.Anim). An npc is NpcBody's record (ClubDance.Npc: name, dances,
-- action, model, role); its state here is npc.club (ClubDance.State).
--   ClubDance.BUSY            -- what holds a dancer (npc.club.busy): BUSY.Moment, BUSY.Pair
-- Types: DanceCrowd's (Track, State, Npc, Tempo, Values, Env, Grid, Crowd), and start's Options: o.Kit as PlaceKit (Values and
-- the place's own Kit.ClubLife values, PlaceValues) and o.NpcBody as Body; StickKit, ClubStick's Kit, for the sticks.
-- Warnings, each reason once per controller: a dancer with no loaded move for its kind of track (it stands), a moment
-- or pair with no beat to time it, a pair partner's move that does not load, a cue that is not a table. start() warns,
-- naming the venue, on a missing zone or drop signal and each time the venue's player goes missing (the dancers then
-- dance at speed 1 from their loops' starts); ClubDance.sticks on a hand a stick has no place in.
-- The clients' play (brief 61 item 242, DanceCrowd's header): start() hands the controller ClubAnim.anim (the clock
-- names, the server's clock, Kit.ClubLife.Anim's ids), and each record it starts marks the body with its venue
-- (o.venue, ClubAnim.mark: the song its Music records are on, and its lag seed) before NpcBody.setAction publishes it. A
-- good blend's cheer is a moment stamped at the blend's song seconds (env.music as the bus fires), which each client
-- places on its own clock.
-- ModuleScript at ServerScriptService.DalbitClub.ClubDance. Mirror of studio/club/ClubDance.luau in the project folder.
local ClubDance = {}

-- the pure controller and its functions (re-exported below)
local DanceCrowd = require("./DanceCrowd")
-- one glowstick's look (the held sticks' and the thrown ones') and the rig's hands
local ClubStick = require("./ClubStick")
-- the club's side of the clients' play
local ClubAnim = require("./ClubAnim")
-- the Kit ClubStick builds from (the place's, as ClubDance.sticks requires it)
type StickKit = ClubStick.Kit

local MODULE = "ClubDance"
local WARN_PREFIX = MODULE .. ": "
local BINDABLE = "BindableEvent" -- the class of the drop signal and the crowd bus

-- the shared beat's source (ReplicatedStorage.DalbitClub.ClubBeat's ClubBeat.Source; a type only, never run, so the
-- offline tests load this module without the place), for ClubLifeDeps' beat source in start's options
export type BeatSource = typeof(require(game:GetService("ReplicatedStorage").DalbitClub.ClubBeat).new(nil :: never))

export type Track = DanceCrowd.Track
export type State = DanceCrowd.State
export type Npc = DanceCrowd.Npc
export type Tempo = DanceCrowd.Tempo
export type Values = DanceCrowd.Values
export type Env = DanceCrowd.Env
export type Grid = DanceCrowd.Grid
export type Crowd = DanceCrowd.Crowd

ClubDance.BUSY = DanceCrowd.BUSY
ClubDance.weights = DanceCrowd.weights
ClubDance.momentCount = DanceCrowd.momentCount
ClubDance.new = DanceCrowd.new
ClubDance.lag = DanceCrowd.lag
ClubDance.stickChance = DanceCrowd.stickChance
ClubDance.stickSwitch = DanceCrowd.stickSwitch

-- DanceTempo in the place: the controller's functions, the player's track and the shared beat's grid factory
type PlaceTempo = Tempo & {
	track: (Instance) -> (string?, number?),
	grids: (BeatSource, () -> boolean, (string, string?) -> ()) -> (string?) -> DanceCrowd.Grid?,
}

-- the Kit values the place's side reads: Kit.ClubLife's (the controller's, start's and the env's; the sticks read the
-- place's Kit through ClubStick)
export type PlaceValues = DanceCrowd.Values & {
	Anim: { [string]: number }, -- a move's animation id
	TempoAttribute: string, -- a track's published tempo's prefix on the venue's Configuration
	Tick: number,
	LockTick: number,
	MovingSpeed: number,
}
export type PlaceKit = {
	ClubLife: PlaceValues,
}

-- NpcBody's functions the env calls
export type Body = {
	setAction: (Npc, Track?, DanceCrowd.Record?) -> (),
	loadTrack: (Animator, number, Enum.AnimationPriority, boolean) -> Track?,
	facing: (Vector3, Vector3) -> CFrame,
}

-- ClubDance.start's options (a venue's: ClubLifeSetup.startDance's and VenueStage's)
export type Options = {
	Kit: PlaceKit,
	NpcBody: Body,
	venue: string, -- the venue's id, in the warnings
	zone: string?, -- its music zone (nil: warned, the dancers at speed 1)
	hard: { string }, -- its hard track keys
	config: string, -- the name of its Configuration in ReplicatedStorage
	gridSwitch: string, -- the attribute there that puts this controller on the shared beat
	eventAttribute: string, -- its event's attribute on clubState
	dropSignal: string?, -- the drop signal's name in clubState (nil: warned, no drop boost and no moments)
	clubState: Instance,
	player: () -> Instance?, -- the venue's zone player (ClubLifeMusic.player), nil while it is absent
	rng: Random,
	owner: Instance,
	beatSource: BeatSource?, -- ClubLifeDeps' shared beat (nil: the cue map's grid, warned once while Dancers is on)
	-- while it says held, the music on air in place of the zone player's: its key and seconds into it (nil: the zone player)
	onAir: (() -> (boolean, string?, number?, number?))?,
	cheer: Cheer?, -- the crowd bus a good blend fires (nil: no cheer)
}
-- DalbitMix's crowd bus: ServerStorage.<folder>.<event>, a BindableEvent fired (rating, zone) on a good blend
export type Cheer = { folder: string, event: string }

-- one Neon stick (ClubStick's) welded in hand at its grip (the first lit)
local function stickIn(Kit: StickKit, hand: BasePart, gripName: string, lit: boolean): BasePart
	local grip = hand:FindFirstChild(gripName)
	-- through the fist at the grip, its length along the hand's front-to-back axis, as a held tool's handle
	local at = if grip ~= nil and grip:IsA("Attachment") then CFrame.new(grip.Position) else CFrame.identity
	local stick = ClubStick.new(Kit, lit)
	stick.Anchored = false
	stick.CanQuery = false
	stick.Massless = true
	stick.CFrame = hand.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = hand, stick, at
	weld.Parent = stick
	return stick
end

function ClubDance.sticks(character: Model): () -> ()
	local ServerStorage = game:GetService("ServerStorage")
	local Kit: StickKit = require(ServerStorage.DalbitBuild.Kit)
	local C = Kit.ClubLife
	for _, old in character:GetChildren() do
		if old.Name == C.StickName then
			old:Destroy()
		end
	end
	local made = {}
	for _, side in ClubStick.HANDS do
		local hand = character:FindFirstChild(side.hand) or character:FindFirstChild(side.arm)
		if hand ~= nil and hand:IsA("BasePart") then
			local stick = stickIn(Kit, hand, side.grip, #made == 0)
			stick.Parent = character
			table.insert(made, stick)
		else
			warn(WARN_PREFIX .. character.Name .. " has no " .. side.hand .. " or " .. side.arm .. ": no stick in it")
		end
	end
	return function()
		for _, stick in made do
			stick:Destroy()
		end
	end
end

-- ---------------------------------------------------------------- in the place
-- ReplicatedStorage.<o.config>, the Configuration the venue publishes (nil while it is not there)
local function lifeConfig(o: Options): Instance?
	return game:GetService("ReplicatedStorage"):FindFirstChild(o.config)
end

-- the warnings' prefix, naming the venue
local function prefixOf(o: Options): string
	return MODULE .. " " .. o.venue .. ": "
end

-- DanceTempo with its hype read over the venue's own hard set
local function venueTempo(DanceTempo: PlaceTempo, hard: { string }): PlaceTempo
	local view = table.clone(DanceTempo)
	view.hyped = function(eventOn: boolean, key: string?): boolean
		return DanceTempo.hyped(eventOn, key, hard)
	end
	return view
end

-- the crowd's shared beat while the o.gridSwitch attribute on the venue's Configuration is true (DanceTempo.grids over
-- o.beatSource); nil without a source (warned once while the switch is on): the cue map's grid
local function sharedGrid(o: Options, DanceTempo: PlaceTempo): ((string) -> DanceCrowd.Grid?)?
	local isOn = function()
		local life = lifeConfig(o)
		return life ~= nil and life:GetAttribute(o.gridSwitch) == true
	end
	local source = o.beatSource
	if source == nil then
		if isOn() then
			warn(prefixOf(o) .. "no shared beat source: the dancers keep the cue map's grid")
		end
		return nil
	end
	local ClubWarn = require(game:GetService("ReplicatedStorage").DalbitClub.ClubWarn)
	return DanceTempo.grids(source, isOn, ClubWarn.new(MODULE .. " " .. o.venue, warn))
end

-- the controller's env over the place's npcs (NpcBody's records) and the venue's player
local function placeEnv(o: Options, DanceTempo: PlaceTempo, drop: string): Env
	local NpcBody = o.NpcBody
	local C = o.Kit.ClubLife
	local zone = o.zone
	local lost = false -- the player is missing now (said once each time it goes)
	local function music(): (string?, number?, number?)
		local onAir = o.onAir
		if onAir ~= nil then
			local held, key, seconds, speed = onAir()
			if held then
				return key, seconds, speed
			end
		end
		if zone == nil then
			return nil, nil
		end
		local p = o.player()
		if p == nil then
			if not lost then
				lost = true
				warn(prefixOf(o) .. "no player for the " .. zone .. " zone: dancers at speed 1")
			end
			return nil, nil
		end
		lost = false
		return DanceTempo.track(p)
	end
	return {
		C = C,
		hard = o.hard,
		tempo = venueTempo(DanceTempo, o.hard),
		rng = o.rng,
		clock = os.clock,
		music = music,
		eventOn = function()
			return o.clubState:GetAttribute(o.eventAttribute) == true
		end,
		setAction = function(npc: Npc, track: Track?, rec: DanceCrowd.Record?)
			if rec ~= nil then
				ClubAnim.mark(npc, o.venue)
			end
			NpcBody.setAction(npc, track, rec)
		end,
		load = function(npc, name)
			return NpcBody.loadTrack(npc.animator, C.Anim[name], Enum.AnimationPriority.Action, true)
		end,
		flat = function(npc)
			local p = npc.root.Position
			return p.X, p.Z
		end,
		moving = function(npc)
			local v = npc.root.AssemblyLinearVelocity
			return math.sqrt(v.X * v.X + v.Z * v.Z) > C.MovingSpeed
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
		random = nil,
		drop = drop,
		warn = function(message: string)
			warn(message)
		end,
		grid = sharedGrid(o, DanceTempo),
		published = function(key: string): number?
			local life = lifeConfig(o)
			local bpm = if life ~= nil then life:GetAttribute(C.TempoAttribute .. key) else nil
			return if type(bpm) == "number" then bpm else nil
		end,
		anim = ClubAnim.anim(C),
	}
end

-- hear the drop signal (o.clubState.<DropSignal>, whenever it exists) until the owner goes
local function hearDrops(o: Options, crowd: Crowd, signalName: string)
	local connections: { RBXScriptConnection } = {}
	local function hear(child: Instance)
		if child.Name == signalName and child:IsA(BINDABLE) then
			table.insert(
				connections,
				(child :: BindableEvent).Event:Connect(function(cue)
					crowd:cue(cue)
				end)
			)
		end
	end
	local signal = o.clubState:FindFirstChild(signalName)
	if signal ~= nil then
		hear(signal)
	end
	table.insert(connections, o.clubState.ChildAdded:Connect(hear))
	table.insert(
		connections,
		o.owner.Destroying:Connect(function()
			for _, c in connections do
				c:Disconnect()
			end
		end)
	)
end

function ClubDance.cheers(zone: string?, firedZone: unknown): boolean
	return zone ~= nil and firedZone == zone
end

function ClubDance.cheer(crowd: Crowd)
	local key, seconds = crowd.env.music()
	if key ~= nil and seconds ~= nil then
		crowd:moment(key, seconds)
	end
end

-- hear the crowd bus (ServerStorage.<cheer.folder>.<cheer.event>, whenever it exists) until the owner goes: each firing for
-- this venue's zone cheers
local function hearCheers(o: Options, crowd: Crowd, cheer: Cheer)
	local connections: { RBXScriptConnection } = {}
	local function hearEvent(child: Instance)
		if child.Name == cheer.event and child:IsA(BINDABLE) then
			table.insert(
				connections,
				(child :: BindableEvent).Event:Connect(function(_rating: unknown, zone: unknown)
					if ClubDance.cheers(o.zone, zone) then
						ClubDance.cheer(crowd)
					end
				end)
			)
		end
	end
	local function hearFolder(child: Instance)
		if child.Name ~= cheer.folder then
			return
		end
		local event = child:FindFirstChild(cheer.event)
		if event ~= nil then
			hearEvent(event)
		end
		table.insert(connections, child.ChildAdded:Connect(hearEvent))
	end
	local ServerStorage = game:GetService("ServerStorage")
	local folder = ServerStorage:FindFirstChild(cheer.folder)
	if folder ~= nil then
		hearFolder(folder)
	end
	table.insert(connections, ServerStorage.ChildAdded:Connect(hearFolder))
	table.insert(
		connections,
		o.owner.Destroying:Connect(function()
			for _, c in connections do
				c:Disconnect()
			end
		end)
	)
end

function ClubDance.start(o: Options): Crowd
	local C = o.Kit.ClubLife
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local DanceTempo = require(ReplicatedStorage.DalbitClub.DanceTempo)
	local ClubCues = require(ReplicatedStorage.DalbitClub.ClubCues)
	if o.zone == nil then
		warn(prefixOf(o) .. "no music zone: the dancers dance at speed 1 from their loops' starts")
	end
	local crowd = ClubDance.new(placeEnv(o, DanceTempo, ClubCues.KIND.drop))
	-- without a drop signal's name there are no cues: no drop boost and no moments
	if o.dropSignal ~= nil then
		hearDrops(o, crowd, o.dropSignal)
	else
		warn(prefixOf(o) .. "no drop signal: no drop boost and no moments")
	end
	local cheer = o.cheer
	if cheer ~= nil then
		hearCheers(o, crowd, cheer)
	end
	task.spawn(function()
		while o.owner.Parent ~= nil do
			task.wait(C.Tick)
			crowd:tick()
		end
	end)
	task.spawn(function()
		while o.owner.Parent ~= nil do
			task.wait(C.LockTick)
			crowd:lock()
		end
	end)
	return crowd
end

return table.freeze(ClubDance)
