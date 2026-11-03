--!strict
-- ECLIPSE's dancing (brief 18 item 16): which move a dancer plays, at the playing track's tempo and on its beat; the
-- crowd moments on a peak; the Jumpstyle pairs; the glowsticks. ClubLife's dancers (the pit's and the VIP floor's) and
-- the B2B's hype DJs dance through it. Values from Kit.ClubLife.
--   ClubDance.start(o)        -- in the place: the controller ClubLife plays its dancers through, from
--                             -- o = { Kit, NpcBody, clubState (ServerStorage.<Event.folder>), dalbit (Workspace.Dalbit),
--                             -- rng (a Random), owner (ClubLife's script), beatSource (ClubLifeDeps' ClubBeat source;
--                             -- nil: the cue map's grid, warned while the Dancers switch is on) }. It hears the drop signal
--                             -- (clubState.<Kit.ClubLife.DropSignal>, whenever that exists) and ticks every Tick while
--                             -- owner is parented
--   ClubDance.new(env)        -- the controller itself (DanceCrowd's), pure Luau over env (below), so the offline tests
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
--   ClubDance.sticks(character) -- a Neon stick (ClubStick's) welded in each hand; returns the function that removes them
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
-- its cue map's first cue. With the Dancers switch on (ReplicatedStorage.ClubLife's ShowBeatDancers attribute,
-- Kit.ClubLife.ShowBeat.Dancers as ClubLife publishes it, read at each lookup so a flip in Studio switches the server
-- and the clients together) and the track's shared beat at
-- hand (ClubLifeDeps' ClubBeat Source), the grid is that beat instead (DanceTempo.positionAt and steerAt at the
-- Track's nominal bpm), so a tempo that drifts moves the loops with it; off, or no Track (warned once per track), the
-- cue map's grid. Every LockTick lock() sets each playing move's speed again (an event or track change takes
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
-- env (ClubDance.Env): C (Kit.ClubLife), hard (the hard track keys), tempo (DanceTempo), rng (NextNumber, NextInteger),
-- clock () -> seconds, music () -> (track key?, seconds?), eventOn () -> boolean, setAction (npc, track) (NpcBody's),
-- load (npc, name) -> track? (a move ClubLife's loadDances does not load: the pair's partner), flat (npc) -> (x, z),
-- moving (npc) -> boolean, facing (npc) -> rotation, setFacing (npc, rotation), toward (npc, other) -> rotation, sticks
-- (npc) -> remover, random (seed) -> a Random (ClubDance.lag's; Random.new when nil), drop (a drop cue's kind,
-- ClubCues.KIND.drop), warn (message) (Roblox's warn in the place), grid (key) -> Grid? (the track's shared beat while
-- the Dancers switch is on; DanceCrowd.Grid), published (key) -> bpm? (ClubLife's published Tempo_<key>). An npc is NpcBody's record (ClubDance.Npc: name,
-- dances, action, model, role); its state here is npc.club (ClubDance.State).
--   ClubDance.BUSY            -- what holds a dancer (npc.club.busy): BUSY.Moment, BUSY.Pair
--   ClubDance.NAMES           -- the instances start() finds the ECLIPSE player by: the Building, its Sound folder and
--                             -- a zone's folder prefix (Build's names: Sound_<zone>)
-- Types: DanceCrowd's (Track, State, Npc, Tempo, Values, Env, Grid, Crowd), and start's Options: o.Kit as PlaceKit (Values and
-- the place's own Kit.ClubLife values, PlaceValues; Kit.Sound's lists) and o.NpcBody as Body; StickKit, ClubStick's
-- Kit, for the sticks.
-- Warnings, each reason once per controller: a dancer with no loaded move for its kind of track (it stands), a moment
-- or pair with no beat to time it, a pair partner's move that does not load, a cue that is not a table. start() warns
-- on a missing SoundZone or DropSignal, each time the ECLIPSE player goes missing (the dancers then dance at speed 1
-- from their loops' starts) and on a hand a stick has no place in.
-- ModuleScript at ServerScriptService.DalbitClub.ClubDance. Mirror of studio/club/ClubDance.luau in the project folder.
local ClubDance = {}

-- the pure controller and its functions (re-exported below)
local DanceCrowd = require("./DanceCrowd")
-- one glowstick's look (the held sticks' and the thrown ones') and the rig's hands
local ClubStick = require("./ClubStick")
-- the club life's names: ReplicatedStorage.ClubLife's switch attributes
local ClubLifeNames = require("./ClubLifeNames")
-- the Kit ClubStick builds from (the place's, as ClubDance.sticks requires it)
type StickKit = ClubStick.Kit

local MODULE = "ClubDance"
local WARN_PREFIX = MODULE .. ": "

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

ClubDance.NAMES = table.freeze({
	Building = "Building", -- Workspace.Dalbit's Building (Build's)
	Sound = "Sound", -- the Building's sound folder (Build's)
	ZonePrefix = "Sound_", -- a zone's folder in it, Sound_<zone> (Build's)
})
local NAMES = ClubDance.NAMES

-- DanceTempo in the place: the controller's functions, the player's track and the shared beat's grid factory
type PlaceTempo = Tempo & {
	track: (Instance) -> (string?, number?),
	grids: (BeatSource, () -> boolean, (string, string?) -> ()) -> (string?) -> DanceCrowd.Grid?,
}

-- the Kit values the place's side reads: Kit.ClubLife's (the controller's, start's and the env's) and ECLIPSE's
-- playlists (the sticks read the place's Kit through ClubStick)
export type PlaceValues = DanceCrowd.Values & {
	Anim: { [string]: number }, -- a move's animation id
	Event: { event: string }, -- the club state's event attribute
	SoundZone: string?,
	DropSignal: string?,
	TempoAttribute: string, -- a track's published tempo's prefix on ReplicatedStorage.ClubLife
	Tick: number,
	LockTick: number,
	MovingSpeed: number,
}
export type PlaceKit = {
	ClubLife: PlaceValues,
	Sound: { Party: { [string]: { string } }, Playlists: { [string]: { string } } },
}

-- NpcBody's functions the env calls
export type Body = {
	setAction: (Npc, Track?) -> (),
	loadTrack: (Animator, number, Enum.AnimationPriority, boolean) -> Track?,
	facing: (Vector3, Vector3) -> CFrame,
}

-- ClubDance.start's options (ClubLife's)
export type Options = {
	Kit: PlaceKit,
	NpcBody: Body,
	clubState: Instance,
	dalbit: Instance,
	rng: Random,
	owner: Instance,
	beatSource: BeatSource?, -- ClubLifeDeps' shared beat (nil: the cue map's grid, warned once while Dancers is on)
}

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
-- the ECLIPSE set's player: Sound_<zone>'s AudioPlayer named by its playlist's first key, found again after a Building
-- swap (nil while it is not there)
local function findPlayer(Kit: PlaceKit, dalbit: Instance, zone: string): Instance?
	local b = dalbit:FindFirstChild(NAMES.Building)
	local sound = if b ~= nil then b:FindFirstChild(NAMES.Sound) else nil
	local z = if sound ~= nil then sound:FindFirstChild(NAMES.ZonePrefix .. zone) else nil
	return if z ~= nil then z:FindFirstChild(Kit.Sound.Playlists[zone][1]) else nil
end

-- ReplicatedStorage.ClubLife, the Configuration ClubLife publishes (nil while it is not there)
local function lifeConfig(): Instance?
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ClubNames = require(ReplicatedStorage.DalbitClub.ClubNames)
	return ReplicatedStorage:FindFirstChild(ClubNames.Inst.ClubLife)
end

-- the crowd's shared beat while ReplicatedStorage.ClubLife's ShowBeatDancers is true (DanceTempo.grids over
-- o.beatSource); nil without a source (warned once while the switch is on): the cue map's grid
local function sharedGrid(o: Options, DanceTempo: PlaceTempo): ((string) -> DanceCrowd.Grid?)?
	local isOn = function()
		local life = lifeConfig()
		return life ~= nil and life:GetAttribute(ClubLifeNames.Attr.ShowBeatDancers) == true
	end
	local source = o.beatSource
	if source == nil then
		if isOn() then
			warn(WARN_PREFIX .. "no shared beat source: the dancers keep the cue map's grid")
		end
		return nil
	end
	local ClubWarn = require(game:GetService("ReplicatedStorage").DalbitClub.ClubWarn)
	return DanceTempo.grids(source, isOn, ClubWarn.new(MODULE, warn))
end

-- the controller's env over the place's npcs (NpcBody's records) and the ECLIPSE player
local function placeEnv(o: Options, DanceTempo: PlaceTempo, drop: string): Env
	local Kit, NpcBody = o.Kit, o.NpcBody
	local C = Kit.ClubLife
	local zone: string? = C.SoundZone
	local lost = false -- the player is missing now (said once each time it goes)
	local function music(): (string?, number?)
		if zone == nil then
			return nil, nil
		end
		local p = findPlayer(Kit, o.dalbit, zone)
		if p == nil then
			if not lost then
				lost = true
				warn(
					WARN_PREFIX
						.. "no ECLIPSE player in the Building's "
						.. NAMES.ZonePrefix
						.. zone
						.. ": dancers at speed 1"
				)
			end
			return nil, nil
		end
		lost = false
		return DanceTempo.track(p)
	end
	return {
		C = C,
		hard = if zone ~= nil then Kit.Sound.Party[zone] else {},
		tempo = DanceTempo,
		rng = o.rng,
		clock = os.clock,
		music = music,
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
			local life = lifeConfig()
			local bpm = if life ~= nil then life:GetAttribute(C.TempoAttribute .. key) else nil
			return if type(bpm) == "number" then bpm else nil
		end,
	}
end

-- hear the drop signal (o.clubState.<DropSignal>, whenever it exists) until the owner goes
local function hearDrops(o: Options, crowd: Crowd, signalName: string)
	local connections: { RBXScriptConnection } = {}
	local function hear(child: Instance)
		if child.Name == signalName and child:IsA("BindableEvent") then
			table.insert(
				connections,
				child.Event:Connect(function(cue)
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

function ClubDance.start(o: Options): Crowd
	local C = o.Kit.ClubLife
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local DanceTempo = require(ReplicatedStorage.DalbitClub.DanceTempo)
	local ClubCues = require(ReplicatedStorage.DalbitClub.ClubCues)
	if C.SoundZone == nil then
		warn(WARN_PREFIX .. "no Kit.ClubLife.SoundZone: the dancers dance at speed 1 from their loops' starts")
	end
	local crowd = ClubDance.new(placeEnv(o, DanceTempo, ClubCues.KIND.drop))
	-- without a DropSignal name there are no cues: no drop boost and no moments
	if C.DropSignal ~= nil then
		hearDrops(o, crowd, C.DropSignal)
	else
		warn(WARN_PREFIX .. "no Kit.ClubLife.DropSignal: no drop boost and no moments")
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
