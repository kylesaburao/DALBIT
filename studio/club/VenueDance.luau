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
--       -- ShowBeatDjs. Nothing reads the folder's count at a show venue: it stays 0
--   VenueDance.new(o) -> Dance  -- o: Opts below
--   The crowd's bodies:
--   dance.named(npc, arrival)   -- before it is parented: its name unique in the venue (ClubDance.lag and the warnings
--                               -- key on it), and npc.clubber keyed by the venue and the arrival at C.ClubberShare
--   dance.entered(npc)          -- in the DataModel: its moves loaded (o.loadDances), as an Animator loads only there
--   dance.arrived(npc)          -- on its spot: its facing held by its AlignOrientation (a pair's turn writes that; it
--                               -- stays as it arrived), then crowd:stint and crowd:play; its next move at C.MoveChange
--   dance.left(npc)             -- walking out, or retired: its facing let go, off the move changes, crowd:rest. Said
--                               -- again it does nothing new. The controller drops it at the tick after its model goes
--   dance.step(now)             -- one stage tick: each dancer due takes its next move (crowd:play) unless crowd:held,
--                               -- and a fresh gap either way, as ClubLifeDancer's stint does
--   The DJs' acts (their moves stay VenueStage's draw, DjRoster.pickMove over C.Dances; the controller only times them):
--   dance.enlist(npc)           -- once it is in: on o.djs' list (its stint with a role: no sticks, no moments or
--                               -- pairs, never its play), so that controller's lock keeps its act on the beat every LockTick
--   dance.perform(npc, name)    -- plays its act npc.dances[name] at the track's tempo from the beat (o.djs' perform)
--   dance.dropMove(npc, track, name, onPlay?) -- a one-shot on a drop: the last dance.drop's beat plus ClubDance.lag: still
--                               -- to come it waits (o.delay; a walk or a removal since, npc.walks moved on, cancels it);
--                               -- passed, it starts that far in. At o.djs' rate, as ClubLifeMusic's hype DJs; onPlay is
--                               -- called as the move starts, never for one cancelled
--   The music:
--   dance.music(tick) -> stop   -- the venue's one music tick on tick (the stage's clock): the zone player's track and
--                               -- place. A new track calls each of dance.onTrack (key); every tick each of dance.onClock
--                               -- (seconds to the next start or nil, now); o.beat's follower steps along o.source's
--                               -- track, each peak (a drop, ClubLifeMusic's one rule) firing the drop signal { track,
--                               -- kind = o.dropKind, time, peak = beat.isMajor } (its shape, which the crowd's controller
--                               -- hears), kept for dropMove and calling each of dance.onDrop
--   dance.onPlaying             -- a listener list: each of it gets the zone player's Playing every music tick (the stage's
--                               -- DJ mix state)
--   dance.onTrack, onDrop, onClock -- those listener lists, VenueDjs' subscribing through the stage
--   dance.source                -- the venue's beat source (o.source)
--
-- Opts: id (the venue's), C (Kit.ClubLife: the controller's Values, MoveChange, ClubberShare, Fade), crowd (the crowd's
-- controller), djs (the DJs'), rng (a Random), clock (() -> seconds, the stage tick's), unit (KeyedRandom.unit), fromInt
-- (KeyedRandom.fromInt), lag (ClubDance.lag), loadDances (ClubLifeSpots.loadDances), role (the DJs' npc.role,
-- Kit.ClubLife.Client.DjHype), dropKind (ClubCues.KIND.drop), fire (cue) (the drop signal's Fire), delay (task.delay),
-- player (() -> Instance?, the zone player), playing (player) -> Playing? (ClubLifeMusic.playingOf), source (the beat
-- source), beat (ClubBeat: follow, isPeak, isMajor), seekJump (Kit.ClubLife.Client.SeekJump).
-- Mirror of studio/club/VenueDance.luau in the project folder.
local ClubLifeNames = require("./ClubLifeNames")
local DanceCrowd = require("./DanceCrowd")

local VenueDance = {}

-- between a look's name and the arrival in a dancer's unique name
local NAME_SEP = "#"

-- the place's modules VenueDance.start reads (types only, never run, so this module loads offline)
type ClubBeat = typeof(require(game:GetService("ReplicatedStorage").DalbitClub.ClubBeat))
type BeatSource = typeof(require(game:GetService("ReplicatedStorage").DalbitClub.ClubBeat).new(nil :: never))
type Deps = typeof(require("./ClubLifeDeps"))
type MusicModule = typeof(require("./ClubLifeMusic"))
type SignalsModule = typeof(require("./VenueSignals"))
type Venue = typeof(assert((require("./ClubLifeVenue").new(nil :: never)), "a venue"))
type Playing = typeof(assert((require("./ClubLifeMusic").playingOf(nil :: never)), "a track"))

-- NpcBody's record with the stage's fields, a table keyed by name as ClubLifeState's Npc is
export type Npc = { [string]: any }
export type Cue = { track: string, kind: string, time: number, peak: boolean }
export type Values = DanceCrowd.Values & { MoveChange: { number }, ClubberShare: number, Fade: number }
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
}
export type Dance = {
	named: (npc: Npc, arrival: number) -> (),
	entered: (npc: Npc) -> (),
	arrived: (npc: Npc) -> (),
	left: (npc: Npc) -> (),
	step: (now: number) -> (),
	enlist: (npc: Npc) -> (),
	perform: (npc: Npc, name: string) -> (),
	dropMove: (npc: Npc, track: AnimationTrack, name: string, onPlay: (() -> ())?) -> (),
	music: (tick: (callback: (now: number) -> ()) -> () -> ()) -> () -> (),
	onTrack: { (key: string) -> () },
	onDrop: { () -> () },
	onClock: { (left: number?, now: number) -> () },
	onPlaying: { (playing: Playing) -> () },
	source: BeatSource,
}

function VenueDance.new(o: Opts): Dance
	local C, crowd, djs, rng = o.C, o.crowd, o.djs, o.rng
	local nextMove: { [Npc]: number } = {} -- the dancers on their spots, and when each changes move
	local lastDrop: { track: string, time: number }? = nil
	local onTrack: { (key: string) -> () } = {}
	local onDrop: { () -> () } = {}
	local onClock: { (left: number?, now: number) -> () } = {}
	local onPlaying: { (playing: Playing) -> () } = {}

	local function gapFrom(now: number): number
		return now + rng:NextNumber(C.MoveChange[1], C.MoveChange[2])
	end

	-- plays a one-shot at the rate now, into (track seconds of playback) seconds in when given, then calls onPlay
	local function playShot(track: AnimationTrack, name: string, into: number?, onPlay: (() -> ())?)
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
			npc.align.CFrame = npc.root.CFrame.Rotation
			npc.humanoid.AutoRotate = false
			npc.align.Enabled = true
			crowd:stint(npc)
			crowd:play(npc)
			nextMove[npc] = gapFrom(o.clock())
		end,
		left = function(npc: Npc)
			npc.align.Enabled = false
			npc.humanoid.AutoRotate = true
			nextMove[npc] = nil
			crowd:rest(npc)
		end,
		step = function(now: number)
			for npc, at in nextMove do
				if now >= at then
					nextMove[npc] = gapFrom(now)
					if not crowd:held(npc) then
						crowd:play(npc)
					end
				end
			end
		end,
		enlist = function(npc: Npc)
			npc.role = o.role
			djs:stint(npc)
		end,
		perform = function(npc: Npc, name: string)
			djs:perform(npc, name)
		end,
		dropMove = function(npc: Npc, track: AnimationTrack, name: string, onPlay: (() -> ())?)
			local drop = lastDrop
			local _, _, seconds = djs:music()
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
				local p = o.player()
				local playing = if p ~= nil then o.playing(p) else nil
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
	local function controller(gridSwitch: string)
		return D.ClubDance.start({
			Kit = Kit,
			NpcBody = {
				setAction = function(npc: DanceCrowd.Npc, track: DanceCrowd.Track?)
					NpcBody.setAction(npc :: Npc, track)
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
		})
	end
	local Attr = ClubLifeNames.Attr
	return VenueDance.new({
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
	})
end

return table.freeze(VenueDance)
