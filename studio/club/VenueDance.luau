--!strict
-- A show venue's dancing on ECLIPSE's one controller (brief 46 item 40): the stage's hooks into a ClubDance controller
-- and its music tick, so its crowd and DJs dance by ClubDance's rules with no copy of any. VenueDance.new is pure Luau,
-- no Roblox API, every value and call passed in, so the offline test (studio/club/tests/venuedance.luau) drives it with
-- the real DanceCrowd; VenueDance.start is the thin glue over the place. Owns no module state: a Dance is one venue's.
--
--   VenueDance.start(s) -> Dance
--       -- the venue's dancing, s = { D (ClubLifeDeps), Music (ClubLifeMusic), Signals (VenueSignals), loadDances
--       -- (ClubLifeSpots.loadDances), storage (ServerStorage), owner (the ClubLife Script), venue (ClubLifeVenue's),
--       -- dalbit (Workspace.Dalbit), warn (the venue's warner), connections (the stage's list) }: its beat source
--       -- (ClubLifeDeps.sourceFor over its values and its Configuration's cue maps; absent: warned once, no peaks for the
--       -- tracks built meanwhile), its event folder and drop signal (VenueSignals,
--       -- ServerStorage.<names.event.folder>.<Kit.ClubLife.DropSignal>, made when missing), the folder's event attribute
--       -- following the sky's own event for the venue (VenueSignals.mirror of VenueCrowdRules.eventAttribute on
--       -- Kit.ShowCrowd's Configuration), and two ClubDance.start controllers over its zone, its Kit.Sound.Party list, its
--       -- Configuration's name, that folder and that source: the crowd's on the ShowBeatDancers switch and the DJs' on
--       -- ShowBeatDjs. Nothing reads the folder's count at a show venue: it stays 0. Its crowd stints on s.spots
--       -- (ClubLifeSpots' freeSpotBy and facingToward), facing s.faces, NpcBody and NpcWalk; its throw is s.throwFrom
--       -- (ClubThrow.throwFrom) on the drop signal, the connection in s.connections
--   VenueDance.new(o) -> Dance  -- o: Opts below
--   The crowd's bodies:
--   dance.named(npc, arrival)   -- before it is parented: its name unique in the venue (ClubDance.lag and the warnings
--                               -- key on it), and npc.clubber keyed by the venue and the arrival at C.ClubberShare
--   dance.entered(npc)          -- in the DataModel: its moves loaded (o.loadDances), as an Animator loads only there
--   dance.arrived(npc)          -- on its spot (npc.spot in npc.area): a stint starts (DanceStint.begin, ECLIPSE's one
--                               -- rule: facing the stage, its sticks drawn, dancing)
--   dance.left(npc)             -- walking out, or retired: its stint over (DanceStint.finish; a walk back under way ends
--                               -- first). Said again it does nothing new. The controller drops it at the tick after its
--                               -- model goes
--   dance.step(now)             -- one stage tick: each dancer's DanceStint.tick (its moves, drifts, shuffles and walks
--                               -- back; held by crowd:held). A stint run out starts the next at once, its sticks drawn
--                               -- again: dancers never sit or leave the floor between stints, so the crowd stays whole. A
--                               -- walk back runs on its own thread (o.spawn) with npc.walking set, nothing yielding here
--   dance.freeSpot(npc) -> number? -- claims a free spot of npc.area, anywhere on its drift's points
--   dance.throwOnDrop(payload)  -- the drop signal's listener: on a peak its dancers on their spots throw by ClubCrowdThrow's
--                               -- rule, toward o.faces
--   The DJs' acts (their moves stay VenueStage's draw, DjRoster.pickMove over C.Dances; the controller only times them):
--   dance.enlist(npc)           -- once it is in: on o.djs' list (its stint with a role: no sticks, no moments or
--                               -- pairs, never its play), so that controller's lock keeps its act on the beat every LockTick
--   dance.perform(npc, name)    -- plays its act npc.dances[name] at the track's tempo from the beat (o.djs' perform)
--   dance.dropMove(npc, track, name, onPlay?) -- a one-shot on a drop: the last dance.drop's beat plus ClubDance.lag: still
--                               -- to come it waits (o.delay; a walk or a removal since, npc.walks moved on, cancels it);
--                               -- passed, it starts that far in. At o.djs' rate, as ClubLifeMusic's hype DJs; onPlay
--                               -- (at?) is called as the move starts, never for one cancelled. With the clients playing
--                               -- the NPCs (o.anim on, brief 61 item 242) the move is published at once (o.shot) as a
--                               -- Shot record on the song (DanceRecord: from the drop's time plus the lag; on the Server
--                               -- clock from now with no drop or song), and onPlay gets at, the server time it starts
--                               -- (the hype line's stamp); a walk before then stops it (o.stopShot) and calls no onPlay
--   The music:
--   dance.music(tick) -> stop   -- the venue's one music tick on tick (the stage's clock): the zone player's track and
--                               -- place. A new track calls each of dance.onTrack (key); every tick each of dance.onClock
--                               -- (seconds to the next start or nil, now); o.beat's follower steps along o.source's
--                               -- track, each peak (a drop, ClubLifeMusic's one rule) firing the drop signal { track,
--                               -- kind = o.dropKind, time, peak = beat.isMajor } (its shape, which the crowd's controller
--                               -- hears), kept for dropMove and calling each of dance.onDrop
--   dance.onPlaying             -- a listener list: each of it gets the zone player's Playing every music tick (the stage's
--                               -- DJ mix state)
--   dance.onAir(source?)        -- the music on air while a player holds the venue's decks (brief 61 item 181): while
--                               -- source is set, the music tick reads source() (a deck's Playing, DalbitMix's DeckPlaying)
--                               -- in place of the zone player, so the track signal, the beats, drops and the mix state
--                               -- follow that deck, nothing on a tick it gives nil, and a DJ's drop move is timed on its
--                               -- place; nil gives the zone player back. The controllers' tempo and beat lock read the
--                               -- same source while it is set (ClubDance's onAir, with the deck's speed: the dancers
--                               -- keep time with it)
--   dance.onTrack, onDrop, onClock -- those listener lists, VenueDjs' subscribing through the stage
--   dance.source                -- the venue's beat source (o.source)
--
-- Opts: id (the venue's), C (Kit.ClubLife: the controller's Values, DanceStint's, ClubberShare, Fade, StickName), crowd (the crowd's
-- controller), djs (the DJs'), rng (a Random), clock (() -> seconds, the stage tick's), unit (KeyedRandom.unit), fromInt
-- (KeyedRandom.fromInt), lag (ClubDance.lag), loadDances (ClubLifeSpots.loadDances), role (the DJs' npc.role,
-- Kit.ClubLife.Client.DjHype), dropKind (ClubCues.KIND.drop), fire (cue) (the drop signal's Fire), delay (task.delay),
-- player (() -> Instance?, the zone player), playing (player) -> Playing? (ClubLifeMusic.playingOf), source (the beat
-- source), beat (ClubBeat: follow, isPeak, isMajor), seekJump (Kit.ClubLife.Client.SeekJump), the stint's: eventOn, hold,
-- setAction and animate (NpcBody's), freeSpot (npc, near?) (ClubLifeSpots.freeSpotBy), release (Claims.release), facing
-- (ClubLifeSpots.facingToward), walkBack (NpcWalk.walkBack), spawn (task.spawn), warn (the venue's warner), and the throw's:
-- faces (the point its crowd faces, the floor's centre), throwFrom, aim (Vector3.new); the clients' play (optional): anim
-- (DanceCrowd.Anim, ClubAnim.anim's), shot (npc, rec) (the Shot slot plays rec, the body marked with the venue) and
-- stopShot (npc).
-- Mirror of studio/club/VenueDance.luau in the project folder.
local ClubCrowdThrow = require("./ClubCrowdThrow")
local ClubLifeNames = require("./ClubLifeNames")
local DanceCrowd = require("./DanceCrowd")
local DanceStint = require("./DanceStint")
local DanceRecord = require("./DanceRecord")
local ClubAnim = require("./ClubAnim")

local VenueDance = {}

-- between a look's name and the arrival in a dancer's unique name
local NAME_SEP = "#"
local WALK_BACK_FAILED = "a dancer's walk back failed: it dances on from where it stands"

-- the place's modules VenueDance.start reads (types only, never run, so this module loads offline)
type ClubBeat = typeof(require(game:GetService("ReplicatedStorage").DalbitClub.ClubBeat))
type BeatSource = typeof(require(game:GetService("ReplicatedStorage").DalbitClub.ClubBeat).new(nil :: never))
type Deps = typeof(require("./ClubLifeDeps"))
type MusicModule = typeof(require("./ClubLifeMusic"))
type SignalsModule = typeof(require("./VenueSignals"))
type Venue = typeof(assert((require("./ClubLifeVenue").new(nil :: never)), "a venue"))
type Playing = typeof(assert((require("./ClubLifeMusic").playingOf(nil :: never)), "a track"))
-- the music on air in place of the zone player: its Playing now, nil with none
export type OnAirSource = () -> Playing?

-- NpcBody's record with the stage's fields, a table keyed by name as ClubLifeState's Npc is
export type Npc = { [string]: any }
export type Cue = { track: string, kind: string, time: number, peak: boolean }
export type Values = DanceCrowd.Values & DanceStint.Values & { ClubberShare: number, Fade: number, StickName: string }
export type Opts = {
	id: string,
	C: Values,
	crowd: DanceCrowd.Crowd,
	djs: DanceCrowd.Crowd,
	rng: Random,
	clock: () -> number,
	unit: (fields: { string }) -> number,
	fromInt: (n: number) -> string,
	lag: (C: DanceCrowd.Values, key: string, time: number, who: string) -> number,
	loadDances: (npc: Npc) -> (),
	role: string,
	dropKind: string,
	fire: (cue: Cue) -> (),
	delay: (seconds: number, fn: () -> ()) -> (),
	player: () -> Instance?,
	playing: (player: Instance) -> Playing?,
	source: BeatSource,
	beat: ClubBeat,
	seekJump: number,
	eventOn: () -> boolean,
	hold: (npc: Npc, anchored: boolean) -> (),
	setAction: (npc: Npc, track: nil) -> (),
	animate: (npc: Npc) -> (),
	freeSpot: (npc: Npc, near: Vector3?) -> number?,
	release: (key: string, npc: Npc) -> (),
	facing: (feet: Vector3) -> CFrame,
	walkBack: (npc: Npc, goal: Vector3, reach: number, face: CFrame) -> (boolean, string?),
	spawn: (fn: () -> ()) -> (),
	warn: (reason: string, detail: string?) -> (),
	faces: Vector3,
	throwFrom: (model: Model, aim: Vector3) -> boolean,
	aim: (x: number, y: number, z: number) -> Vector3,
	anim: DanceCrowd.Anim?,
	shot: ((npc: Npc, rec: DanceCrowd.Record) -> ())?,
	stopShot: ((npc: Npc) -> ())?,
}
export type StartOpts = {
	D: Deps,
	Music: MusicModule,
	Signals: SignalsModule,
	loadDances: (npc: Npc) -> (),
	storage: Instance,
	owner: Instance,
	venue: Venue,
	dalbit: Instance,
	warn: (reason: string, detail: string?) -> (),
	connections: { RBXScriptConnection },
	spots: {
		freeSpotBy: (rng: Random, npc: Npc, near: Vector3?) -> number?,
		facingToward: (rng: Random, feet: Vector3, toward: Vector3) -> CFrame,
	},
	faces: Vector3,
	throwFrom: (model: Model, aim: Vector3) -> boolean,
}
export type Dance = {
	named: (npc: Npc, arrival: number) -> (),
	entered: (npc: Npc) -> (),
	arrived: (npc: Npc) -> (),
	left: (npc: Npc) -> (),
	step: (now: number) -> (),
	freeSpot: (npc: Npc) -> number?,
	throwOnDrop: (payload: unknown) -> (),
	enlist: (npc: Npc) -> (),
	perform: (npc: Npc, name: string) -> (),
	dropMove: (npc: Npc, track: AnimationTrack, name: string, onPlay: ((at: number?) -> ())?) -> (),
	music: (tick: (callback: (now: number) -> ()) -> () -> ()) -> () -> (),
	onTrack: { (key: string) -> () },
	onDrop: { () -> () },
	onClock: { (left: number?, now: number) -> () },
	onPlaying: { (playing: Playing) -> () },
	onAir: (source: OnAirSource?) -> (),
	source: BeatSource,
}

function VenueDance.new(o: Opts): Dance
	local C, crowd, djs, rng = o.C, o.crowd, o.djs, o.rng
	local stints: { [Npc]: DanceStint.Stint } = {} -- the dancers on their spots
	local walkingBack: { [Npc]: boolean } = {} -- those on a walk back's thread, ticked no more until it ends
	local lastDrop: { track: string, time: number }? = nil
	local onTrack: { (key: string) -> () } = {}
	local onDrop: { () -> () } = {}
	local onClock: { (left: number?, now: number) -> () } = {}
	local onPlaying: { (playing: Playing) -> () } = {}
	local onAir: OnAirSource? = nil -- the music on air in place of the zone player
	local airPos: number? = nil -- its place at the last music tick

	-- the walk back on a thread of its own: nothing yields in the tick. npc.walking keeps a new walk or a removal off it;
	-- a stint ended meanwhile (dance.left) finishes now, as the walk has put the dancer's posture back
	local function walkOff(floor: DanceStint.Floor, npc: Npc, fn: () -> ())
		walkingBack[npc] = true
		npc.walking = true
		o.spawn(function()
			local ok, err = pcall(function(): string?
				fn()
				return nil
			end)
			if not ok then
				o.warn(WALK_BACK_FAILED, tostring(err))
			end
			walkingBack[npc] = nil
			if stints[npc] == nil then
				DanceStint.finish(floor, npc)
			end
			npc.walking = false
		end)
	end

	local floor: DanceStint.Floor
	floor = {
		C = C,
		rng = rng,
		clock = o.clock,
		eventOn = o.eventOn,
		play = function(npc: Npc)
			crowd:play(npc)
		end,
		held = function(npc: Npc): boolean
			return crowd:held(npc)
		end,
		stint = function(npc: Npc)
			crowd:stint(npc)
		end,
		rest = function(npc: Npc)
			crowd:rest(npc)
		end,
		hold = o.hold,
		setAction = o.setAction,
		animate = o.animate,
		freeSpot = o.freeSpot,
		release = o.release,
		facing = o.facing,
		walkBack = o.walkBack,
		walkOff = function(npc: Npc, fn: () -> ())
			walkOff(floor, npc, fn)
		end,
		warn = function(message: string)
			o.warn(message)
		end,
	}

	-- one dancer's tick: a stint run out starts the next, its first tick the next one's; its model gone, it is dropped
	local function stepDancer(npc: Npc, st: DanceStint.Stint, now: number)
		if npc.model.Parent == nil then
			stints[npc] = nil
		elseif DanceStint.running(floor, st, now) then
			DanceStint.tick(floor, npc, st, now)
		else
			DanceStint.finish(floor, npc)
			stints[npc] = DanceStint.begin(floor, npc, DanceStint.length(floor))
		end
	end

	-- the dancers on their spots holding sticks now
	local function stickHolders(): { Npc }
		local holders: { Npc } = {}
		for npc in stints do
			if ClubCrowdThrow.holding(npc, C.StickName) then
				table.insert(holders, npc)
			end
		end
		return holders
	end

	local throwOpts: ClubCrowdThrow.Opts = {
		holders = stickHolders,
		centre = o.faces,
		rng = rng,
		throwFrom = o.throwFrom,
		aim = o.aim,
	}

	-- plays a one-shot at the rate now, into (track seconds of playback) seconds in when given, then calls onPlay
	local function playShot(track: AnimationTrack, name: string, into: number?, onPlay: ((at: number?) -> ())?)
		local rate = djs:rate(name)
		track:Play(C.Fade)
		track:AdjustSpeed(rate)
		if into ~= nil then
			track.TimePosition = into * rate
		end
		if onPlay ~= nil then
			onPlay()
		end
	end

	-- the clients' play: the drop move published at once, its start checked for a walk since (dropMove's header)
	local function clientDrop(anim: DanceCrowd.Anim, npc: Npc, name: string, onPlay: ((at: number?) -> ())?)
		local id = anim.id(name)
		local shot, stopShot = o.shot, o.stopShot
		if id == nil or shot == nil or stopShot == nil then
			return
		end
		local drop = lastDrop
		local _, songSeconds, speed = djs.env.music()
		local now = anim.serverNow()
		local at = now
		local spec: DanceRecord.Spec = {
			id = id,
			name = name,
			clock = anim.clock.Server,
			now = now,
			position = 0,
			rate = djs:rate(name),
			looped = false,
			priority = anim.shotPriority,
			fade = C.Fade,
		}
		if drop ~= nil and songSeconds ~= nil then
			local begins = drop.time + o.lag(C, drop.track, drop.time, npc.name)
			local scale = if speed ~= nil and speed > 0 then speed else 1
			at = now + (begins - songSeconds) / scale
			spec.clock, spec.track, spec.now, spec.speed = anim.clock.Music, drop.track, begins, speed
		end
		shot(npc, DanceRecord.make(spec))
		local mine = npc.walks
		o.delay(math.max(at - now, 0), function()
			if npc.walks ~= mine then
				stopShot(npc)
			elseif onPlay ~= nil then
				onPlay(at)
			end
		end)
	end

	-- one tick's beat events on track key
	local function beatEvents(key: string, events: { any })
		local beat = o.beat
		for _, e in events do
			if beat.isPeak(e) then
				o.fire({ track = key, kind = o.dropKind, time = e.time, peak = beat.isMajor(e) })
				lastDrop = { track = key, time = e.time }
				for _, fn in table.clone(onDrop) do
					fn()
				end
			end
		end
	end

	return table.freeze({
		named = function(npc: Npc, arrival: number)
			local index = o.fromInt(arrival)
			npc.name = npc.name .. NAME_SEP .. index
			npc.clubber = o.unit({ o.id, index }) < C.ClubberShare
		end,
		entered = function(npc: Npc)
			o.loadDances(npc)
		end,
		arrived = function(npc: Npc)
			stints[npc] = DanceStint.begin(floor, npc, DanceStint.length(floor))
		end,
		left = function(npc: Npc)
			if stints[npc] ~= nil then
				stints[npc] = nil
				if walkingBack[npc] == nil then
					DanceStint.finish(floor, npc)
				end
			end
		end,
		step = function(now: number)
			for npc, st in stints do
				if walkingBack[npc] == nil then
					stepDancer(npc, st, now)
				end
			end
		end,
		freeSpot = function(npc: Npc): number?
			return o.freeSpot(npc, nil)
		end,
		throwOnDrop = function(payload: unknown)
			ClubCrowdThrow.onDrop(payload, throwOpts)
		end,
		enlist = function(npc: Npc)
			npc.role = o.role
			djs:stint(npc)
		end,
		perform = function(npc: Npc, name: string)
			djs:perform(npc, name)
		end,
		dropMove = function(npc: Npc, track: AnimationTrack, name: string, onPlay: ((at: number?) -> ())?)
			local anim = o.anim
			if anim ~= nil and anim.on() then
				clientDrop(anim, npc, name, onPlay)
				return
			end
			local drop = lastDrop
			local _, _, seconds = djs:music()
			if onAir ~= nil then
				seconds = airPos -- the controllers' music is the zone player's, not the deck on air
			end
			local late = if drop ~= nil and seconds ~= nil
				then seconds - (drop.time + o.lag(C, drop.track, drop.time, npc.name))
				else nil
			if late ~= nil and late < 0 then
				local mine = npc.walks
				o.delay(-late, function()
					if npc.walks == mine then
						playShot(track, name, nil, onPlay)
					end
				end)
			else
				playShot(track, name, late, onPlay)
			end
		end,
		music = function(tick: (callback: (now: number) -> ()) -> () -> ()): () -> ()
			local follower = o.beat.follow()
			local current: string? = nil
			return tick(function()
				local playing: Playing? = nil
				local air = onAir
				if air ~= nil then
					playing = air()
					airPos = if playing ~= nil then playing.pos else nil
				else
					local p = o.player()
					playing = if p ~= nil then o.playing(p) else nil
				end
				if playing == nil then
					return
				end
				local key = playing.key
				if key ~= current then
					current = key
					for _, fn in table.clone(onTrack) do
						fn(key)
					end
				end
				local nextStart = playing.nextStart
				local left = if type(nextStart) == "number" then nextStart - playing.now else nil
				for _, fn in onClock do
					fn(left, playing.now)
				end
				for _, fn in onPlaying do
					fn(playing)
				end
				local track = o.source:track(key)
				beatEvents(key, follower:step(track, playing.pos, playing.now, playing.paused, o.seekJump))
			end)
		end,
		onTrack = onTrack,
		onDrop = onDrop,
		onClock = onClock,
		onPlaying = onPlaying,
		onAir = function(source: OnAirSource?)
			onAir, airPos = source, nil
		end,
		source = o.source,
	})
end

function VenueDance.start(s: StartOpts): Dance
	local D, venue = s.D, s.venue
	local Kit, NpcBody = D.Kit, D.NpcBody
	local C = Kit.ClubLife
	local names = venue.names
	local source = D.sourceFor({
		name = venue.id,
		tracks = D.TrackData,
		tempo = C.Tempo,
		beatsPerBar = C.BarBeats,
		energyStep = venue.beat.energyStep,
		maxLate = venue.beat.maxLate,
		config = names.config,
		cueMapAttribute = C.CueMapAttribute,
		warn = s.warn,
	})
	local clubState = s.Signals.stateFolder(s.storage, names.event)
	local signal = s.Signals.bindable(clubState, C.DropSignal)
	local SHOW = Kit.ShowCrowd
	s.Signals.mirror({
		id = venue.id,
		folder = SHOW.folder,
		name = SHOW.name,
		attribute = D.VenueCrowdRules.eventAttribute(SHOW, venue.id),
		target = clubState,
		targetAttribute = names.event.event,
		warn = s.warn,
		connections = s.connections,
	})
	local rng = Random.new()
	local party = Kit.Sound.Party[venue.zone] -- a venue with no party list has no hard tracks
	local function player(): Instance?
		return s.Music.playerOf(s.dalbit, venue)
	end
	-- the music on air while a player holds the decks (dance.onAir's source), read by the controllers too
	local held: OnAirSource? = nil
	local function onAir(): (boolean, string?, number?, number?)
		local air = held
		if air == nil then
			return false, nil, nil, nil
		end
		local p = air()
		if p == nil then
			return true, nil, nil, nil
		end
		return true, p.key, p.pos, p.speed
	end
	local function controller(gridSwitch: string)
		return D.ClubDance.start({
			Kit = Kit,
			NpcBody = {
				setAction = function(npc: DanceCrowd.Npc, track: DanceCrowd.Track?, rec: DanceCrowd.Record?)
					NpcBody.setAction(npc :: Npc, track, rec)
				end,
				loadTrack = NpcBody.loadTrack,
				facing = NpcBody.facing,
			},
			venue = venue.id,
			zone = venue.zone,
			hard = if party ~= nil then party else {},
			config = names.config,
			gridSwitch = gridSwitch,
			eventAttribute = names.event.event,
			dropSignal = C.DropSignal,
			clubState = clubState,
			player = player,
			rng = rng,
			owner = s.owner,
			beatSource = source,
			onAir = onAir,
		})
	end
	local Attr = ClubLifeNames.Attr
	local dance = VenueDance.new({
		id = venue.id,
		C = C,
		crowd = controller(Attr.ShowBeatDancers),
		djs = controller(Attr.ShowBeatDjs),
		rng = rng,
		clock = os.clock,
		unit = D.KeyedRandom.unit,
		fromInt = D.KeyedRandom.fromInt,
		lag = D.ClubDance.lag,
		loadDances = s.loadDances,
		role = C.Client.DjHype,
		dropKind = D.ClubCues.KIND.drop,
		fire = function(cue: Cue)
			signal:Fire(cue)
		end,
		delay = function(seconds: number, fn: () -> ())
			task.delay(seconds, fn)
		end,
		player = player,
		playing = s.Music.playingOf,
		source = source,
		beat = D.ClubBeat,
		seekJump = C.Client.SeekJump,
		eventOn = function(): boolean
			return clubState:GetAttribute(names.event.event) == true
		end,
		hold = NpcBody.hold,
		setAction = function(npc: Npc, track: nil)
			NpcBody.setAction(npc, track)
		end,
		animate = NpcBody.animate,
		freeSpot = function(npc: Npc, near: Vector3?): number?
			return s.spots.freeSpotBy(rng, npc, near)
		end,
		release = D.Claims.release,
		facing = function(feet: Vector3): CFrame
			return s.spots.facingToward(rng, feet, s.faces)
		end,
		walkBack = D.NpcWalk.walkBack,
		spawn = function(fn: () -> ())
			task.spawn(fn)
		end,
		warn = s.warn,
		faces = s.faces,
		throwFrom = s.throwFrom,
		aim = Vector3.new,
		anim = ClubAnim.anim(C),
		shot = function(npc: Npc, rec: DanceCrowd.Record)
			ClubAnim.play(npc, venue.id, ClubAnim.names().Slot.Shot, rec)
		end,
		stopShot = function(npc: Npc)
			ClubAnim.stop(npc, ClubAnim.names().Slot.Shot, C.Fade)
		end,
	})
	table.insert(s.connections, signal.Event:Connect(dance.throwOnDrop))
	-- the controllers follow the same source as the music tick
	local wired = table.clone(dance)
	wired.onAir = function(air: OnAirSource?)
		held = air
		dance.onAir(air)
	end
	return table.freeze(wired)
end

return table.freeze(VenueDance)
