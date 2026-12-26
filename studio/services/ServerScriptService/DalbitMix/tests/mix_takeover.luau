--!strict
-- Offline test of the hall DJ line and the mixer server together (MixLine, MixLineApply, MixLineDecks and the real MixDecks over
-- a fake Env and the real HallTrackData): who holds the decks as turns begin, end and hand over, and whether the house fill keeps
-- a turn going. Each test names the failure it catches; every number is read from MixConfig. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_takeover.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. The server's ticks run at OFF_PHASE, a
-- step that is not the analysis's own knot spacing, as a live server's ticks are not.
local HallTrackData = require("../../../../club/client/HallTrackData")
local MixBeat = require("../../../ReplicatedStorage/DalbitMix/MixBeat")
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixLineNames = require("../../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixState = require("../../../ReplicatedStorage/DalbitMix/MixState")
local MixDecks = require("../MixDecks")
local MixLine = require("../MixLine")
local MixDecksFade = require("../MixDecksFade")
local MixLineDecks = require("../MixLineDecks")
local SeatEnd = MixLineNames.SeatEnd

local Attr, Control, Deck, Field, Verb = MixNames.Attr, MixNames.Control, MixNames.Deck, MixNames.Field, MixNames.Verb

type P = { UserId: number }
type Rig = {
	line: MixLine.MixLine?, -- set once the decks it is built on exist
	clock: { now: number },
	attrs: { [string]: MixState.AttrValue },
	handler: (P, unknown) -> (),
	tick: () -> (),
	filled: { string },
	unseated: { string },
	releases: { number },
	zone: Zone,
	louder: string?, -- the louder deck as MixDecks last called onLouder
	louderCalls: number, -- how many times MixDecks called onLouder
	rated: { string }, -- each rating MixDecks reported, as deck .. rating
	people: { [number]: P },
	fillKey: { key: string },
	houseStarted: number, -- seconds the house track had played when the hall was handed over
}

-- the hall zone as Playlists keeps it: whether the decks have it, the end of a release pending (nil with none), the
-- releases that reached their end and gave the house its music back, and whether nothing of its list plays (a track
-- loading, or the built track looping), so a hand hands nothing
type Zone = { handed: boolean, pendingEnd: number?, fired: { number }, silent: boolean }

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local DJ, NEXT, GUEST = 11, 22, 33
-- the house track the first DJ takes over, and the fill whose intro sits under Silence.Audible for seconds
local HOUSE_KEY, QUIET_INTRO_KEY = "MusicDj", "DjAfterhours"
local HOUSE_STARTED = 60 -- seconds the house track had played when the hall was handed over
local OFF_PHASE = MixConfig.Judge.SampleSeconds * 1.2 -- a tick step off the analysis's knots
local LINE_TICK = 1 -- seconds between the line's own ticks, as Mix.server runs them
-- the probe's crossfade: from deck A to deck B in 1/16 steps every half second
local CROSSFADE_STEPS, CROSSFADE_STEP_SECONDS = 16, 0.5
-- a bound on waiting for the louder deck to read none once both decks are shut: the louder deck's hold, well inside the fill's wait
local UNTIL_ON_AIR_SECONDS = 30 -- a bound on waiting for the house track to settle on air: its break is a few seconds
local UNTIL_QUIET_SECONDS = MixConfig.Judge.HoldSeconds * 2
-- a DJ's PAUSE silences the hall: the house fills after the silence rule's own wait and the pause's grace, whichever is longer
local PAUSE_FILL = math.max(MixConfig.Silence.FillSeconds, MixConfig.Silence.PauseGraceSeconds)

local cache: { [string]: MixDecks.TrackInfo } = {}
local function trackInfo(key: string): MixDecks.TrackInfo?
	local known = cache[key]
	if known ~= nil then
		return known
	end
	local analysis = HallTrackData[key]
	if analysis == nil then
		return nil
	end
	local curves = analysis.curves
	local info = {
		analysis = MixBeat.track(analysis, curves.rms, curves.bass, curves.mid, curves.high),
		duration = analysis.duration,
	}
	cache[key] = info
	return info
end

local function lineOf(rig: Rig): MixLine.MixLine
	local line = rig.line
	if line == nil then
		error("the rig's line is not built", 2)
	end
	return line
end

local function newRig(): Rig
	local rig: Rig = {
		line = nil,
		clock = { now = 1000 },
		attrs = {},
		handler = function() end,
		tick = function() end,
		filled = {},
		unseated = {},
		releases = {},
		zone = { handed = false, pendingEnd = nil, fired = {}, silent = false },
		louder = nil,
		louderCalls = 0,
		rated = {},
		people = { [DJ] = { UserId = DJ }, [NEXT] = { UserId = NEXT }, [GUEST] = { UserId = GUEST } },
		fillKey = { key = QUIET_INTRO_KEY },
		houseStarted = HOUSE_STARTED,
	}
	local env: MixDecks.Env<P> = {
		now = function()
			return rig.clock.now
		end,
		idOf = function(player: P)
			return player.UserId
		end,
		every = function(_seconds: number, fn: () -> ())
			rig.tick = fn
			return function()
				rig.tick = function() end
			end
		end,
		publish = function(changed)
			for key, value in changed do
				rig.attrs[key] = value
			end
		end,
		unpublish = function(keys)
			for _, key in keys do
				rig.attrs[key] = nil
			end
		end,
		connect = function(handler)
			rig.handler = handler
			return function() end
		end,
		tell = function() end,
		track = trackInfo,
		nextTrack = function()
			return rig.fillKey.key
		end,
		playlists = {
			-- as Playlists.hand: a zone still handed calls its pending release off and stays the decks'
			hand = function(at: number): (MixDecks.Handed?, boolean)
				if rig.zone.handed then
					rig.zone.pendingEnd = nil
					return nil, true
				end
				if rig.zone.silent then
					return nil, false
				end
				rig.zone.handed = true
				return { key = HOUSE_KEY, start = at - rig.houseStarted }, true
			end,
			release = function(endsAt: number)
				table.insert(rig.releases, endsAt)
				rig.zone.pendingEnd = endsAt
			end,
		},
		claimHall = function()
			return function() end
		end,
		hype = function()
			return true
		end,
		warn = function() end,
		close = function() end,
	}
	local real = MixDecks.new({
		env = env,
		onRated = function(deck, rating)
			table.insert(rig.rated, deck .. rating)
		end,
		onLouder = function(deck)
			rig.louder = deck
			rig.louderCalls += 1
			lineOf(rig).onLouder(deck)
		end,
		onFilled = function(deck)
			table.insert(rig.filled, deck)
			lineOf(rig).onFilled(deck)
		end,
		onRequest = function(player: P)
			lineOf(rig).onRequest(player.UserId)
		end,
	})
	local decks = MixLineDecks.wrap(real, function(id: number): P?
		return rig.people[id]
	end, function() end)
	rig.line = MixLine.new({
		decks = decks,
		hooks = {
			seat = function()
				return true
			end,
			unseat = function(id: number, _line: string?, outcome: string)
				table.insert(rig.unseated, id .. ":" .. outcome)
			end,
			job = function()
				return true
			end,
			busy = function()
				return true
			end,
			may = function()
				return true
			end,
		},
		outcomes = { Completed = "Completed", Forfeit = "Forfeit", Left = "Left" },
		pay = { -- the take-over tests read no card
			shift = function(_id: number): number
				return 0
			end,
			job = function(_id: number): number
				return 0
			end,
		},
		chipId = "HallDj",
		lineWord = "HALL DJ",
		now = function()
			return rig.clock.now
		end,
		nameOf = tostring,
		bump = function()
			return true
		end,
		setRated = function() end,
		crowd = function() end,
		distanceToSpot = function()
			return 0
		end,
		publish = function() end,
		say = function() end,
	})
	-- every rig player stands in the music area: one out of it past the grace would lose their place
	for id in rig.people do
		lineOf(rig).setInHall(id, true)
	end
	return rig
end

-- the server's ticks every OFF_PHASE and the line's every LINE_TICK, for `seconds`; a pending release fires at its end
local function run(rig: Rig, seconds: number)
	local stop = rig.clock.now + seconds
	local lineAt = rig.clock.now
	while rig.clock.now < stop do
		rig.clock.now += OFF_PHASE
		local pendingEnd = rig.zone.pendingEnd
		if pendingEnd ~= nil and rig.clock.now >= pendingEnd then
			rig.zone.handed, rig.zone.pendingEnd = false, nil
			table.insert(rig.zone.fired, pendingEnd)
		end
		rig.tick()
		if rig.clock.now - lineAt >= LINE_TICK then
			lineAt = rig.clock.now
			lineOf(rig).tick()
		end
	end
end

local function press(rig: Rig, id: number, verb: string, deck: string)
	local request: { [string]: unknown } = { [Field.Verb] = verb, [Field.Deck] = deck, [Field.At] = rig.clock.now }
	rig.handler(rig.people[id], request)
end
-- LOOP at a size, as the panel's LOOP pad sends it (the shared SIZE and QUANTIZE)
local function loopPress(rig: Rig, id: number, deck: string, size: number)
	local request: { [string]: unknown } = {
		[Field.Verb] = Verb.Loop,
		[Field.Deck] = deck,
		[Field.Size] = size,
		[Field.Quantize] = true,
		[Field.At] = rig.clock.now,
	}
	rig.handler(rig.people[id], request)
end
local LOOP_SHORT = MixConfig.Grid.DefaultSize
local LOOP_LONG = MixConfig.Grid.Sizes[#MixConfig.Grid.Sizes - 1] -- a size longer than the default

local function owner(rig: Rig, deck: string): MixState.AttrValue?
	return rig.attrs[Attr.key(deck, Attr.Deck.Owner)]
end
local function playing(rig: Rig, deck: string): MixState.AttrValue?
	return rig.attrs[Attr.key(deck, Attr.Deck.Playing)]
end

-- the first DJ on, a second player in line behind them
local function withLine(): Rig
	local rig = newRig()
	lineOf(rig).setInHall(DJ, true)
	lineOf(rig).setInHall(NEXT, true)
	lineOf(rig).join(DJ)
	lineOf(rig).takeDecks(DJ)
	lineOf(rig).join(NEXT)
	return rig
end

test(
	"a solo DJ owns deck B and its channel as well as deck A (every deck B press was refused as not the owner)",
	function()
		local rig = newRig()
		lineOf(rig).join(DJ)
		lineOf(rig).takeDecks(DJ)
		expect(owner(rig, Deck.A) == DJ and owner(rig, Deck.B) == DJ, "the solo DJ does not own both decks")
		run(rig, OFF_PHASE)
		press(rig, DJ, Verb.Pause, Deck.A)
		expect(playing(rig, Deck.A) == false, "the solo DJ's deck A press was refused")
	end
)

test(
	"a DJ who leaves with someone waiting hands the decks to them when they take: they own both and the house stops holding (the next DJ owned nothing and the silence rule stayed off)",
	function()
		local rig = withLine()
		run(rig, 2)
		lineOf(rig).seatEnded(DJ, SeatEnd.Asked)
		run(rig, 2)
		lineOf(rig).takeDecks(NEXT)
		expect(owner(rig, Deck.A) == NEXT and owner(rig, Deck.B) == NEXT, "the next DJ does not own the decks")
		run(rig, OFF_PHASE)
		press(rig, NEXT, Verb.Pause, Deck.A)
		expect(playing(rig, Deck.A) == false, "the next DJ's press was refused")
		run(rig, PAUSE_FILL + OFF_PHASE * 2)
		expect(#rig.filled >= 1, "the silence rule stayed off once the next DJ held the decks")
	end
)

test(
	"a turn's handover passes the decks to the incoming DJ, and an incoming DJ who leaves gives them back to the outgoing one unlocked (the outgoing DJ stayed read-only)",
	function()
		local rig = withLine()
		-- the turn reaches its cap on the line's clock alone, so no house fill ends it first
		rig.clock.now += MixConfig.Turn.CapFallbackTrackSeconds * MixConfig.Turn.Songs + MixConfig.Turn.CapExtraSeconds
		lineOf(rig).tick()
		lineOf(rig).takeDecks(NEXT)
		expect(owner(rig, Deck.A) == NEXT and owner(rig, Deck.B) == NEXT, "the incoming DJ was not given the decks")
		local wasPlaying = playing(rig, Deck.A)
		press(rig, DJ, Verb.Pause, Deck.A)
		expect(playing(rig, Deck.A) == wasPlaying, "the outgoing DJ's panel was not read-only")
		lineOf(rig).seatEnded(NEXT, SeatEnd.Asked)
		expect(owner(rig, Deck.A) == DJ and owner(rig, Deck.B) == DJ, "the decks did not go back to the outgoing DJ")
		run(rig, OFF_PHASE)
		press(rig, DJ, Verb.Play, Deck.B)
		press(rig, DJ, Verb.Pause, Deck.A)
		expect(playing(rig, Deck.A) == false, "the outgoing DJ stayed locked after the incoming DJ left")
	end
)

test(
	"a DJ who pauses the house track gets one house fill and keeps the turn: the fill starts where its track is audible, so its quiet intro is not a second silence (a second fill ended the turn ~10 s in)",
	function()
		local rig = newRig()
		lineOf(rig).join(DJ)
		lineOf(rig).takeDecks(DJ)
		run(rig, MixConfig.Takeback.HandLeadSeconds + LINE_TICK)
		press(rig, DJ, Verb.Pause, Deck.A)
		run(rig, PAUSE_FILL + MixConfig.Silence.FillSeconds * 6)
		expect(#rig.filled == 1, "filled " .. #rig.filled .. " times, not once")
		expect(#rig.unseated == 0, "the turn ended: " .. table.concat(rig.unseated, ", "))
		expect(#rig.releases == 0, "the house took the hall back")
	end
)

test(
	"a solo DJ who leaves with the line empty and takes the decks again before the on-air track ends owns both and acts; the zone stays handed and no release fires (the DJ was seated with no decks)",
	function()
		local rig = newRig()
		lineOf(rig).join(DJ)
		lineOf(rig).takeDecks(DJ)
		run(rig, MixConfig.Takeback.HandLeadSeconds + LINE_TICK)
		-- the house track's break (just past HOUSE_STARTED) passes, so the house holds an audible deck with a track end
		while rig.louder == nil do
			run(rig, OFF_PHASE)
		end
		lineOf(rig).seatEnded(DJ, SeatEnd.Asked)
		local oldEnd = rig.zone.pendingEnd
		expect(
			oldEnd ~= nil and oldEnd > rig.clock.now + LINE_TICK and #rig.releases == 1,
			"leaving with an empty line set no release pending at the on-air track's end"
		)
		run(rig, LINE_TICK)
		lineOf(rig).join(DJ)
		lineOf(rig).takeDecks(DJ)
		expect(owner(rig, Deck.A) == DJ and owner(rig, Deck.B) == DJ, "the taker does not own both decks")
		expect(rig.zone.handed and rig.zone.pendingEnd == nil, "the zone is not kept handed with its release off")
		run(rig, OFF_PHASE)
		press(rig, DJ, Verb.Pause, Deck.A)
		expect(playing(rig, Deck.A) == false, "the taker's press was refused")
		run(rig, (oldEnd :: number) - rig.clock.now + LINE_TICK)
		expect(#rig.zone.fired == 0, "a release fired at the old end")
		expect(rig.zone.handed, "the zone was handed back under the taker")
	end
)

test(
	"the second house fill ends the turn and the house is released at the fill track's end, not at once (the fill was not yet the louder deck, so two tracks overlapped for minutes)",
	function()
		local rig = newRig()
		lineOf(rig).join(DJ)
		lineOf(rig).takeDecks(DJ)
		run(rig, MixConfig.Takeback.HandLeadSeconds + LINE_TICK)
		press(rig, DJ, Verb.Pause, Deck.A)
		run(rig, PAUSE_FILL + LINE_TICK)
		run(rig, MixConfig.Turn.OnAirSeconds + LINE_TICK)
		expect(#rig.filled == 1 and playing(rig, Deck.A) == true, "the first fill did not play on deck A")
		press(rig, DJ, Verb.Pause, Deck.A)
		run(rig, PAUSE_FILL + LINE_TICK)
		expect(#rig.filled == 2 and #rig.unseated == 1, "the second fill did not end the turn")
		expect(rig.unseated[1] == DJ .. ":Left", "the fill counted again as an ordinary song")
		local info = trackInfo(rig.attrs[Attr.key(Deck.A, Attr.Deck.Track)] :: string)
		local anchor = rig.attrs[Attr.key(Deck.A, Attr.Deck.Anchor)] :: number
		local pos = rig.attrs[Attr.key(Deck.A, Attr.Deck.Pos)] :: number
		expect(info ~= nil and #rig.releases == 1, "no release, or the fill track has no analysis")
		local trackEnd = anchor + ((info :: MixDecks.TrackInfo).duration - pos)
		expect(
			math.abs(rig.releases[1] - trackEnd) < 1e-6,
			"released at " .. rig.releases[1] .. ", not at the fill track's end " .. trackEnd
		)
	end
)

-- runs until deck A has been the louder deck, with no change, for twice the louder deck's hold (past the house track's break
-- just after HOUSE_STARTED), within UNTIL_ON_AIR_SECONDS
local function untilAOnAir(rig: Rig)
	local steady = MixConfig.Judge.HoldSeconds * 2
	local calls, since = rig.louderCalls, rig.clock.now
	local stop = rig.clock.now + UNTIL_ON_AIR_SECONDS
	while rig.clock.now < stop and not (rig.louder == Deck.A and rig.clock.now - since >= steady) do
		run(rig, OFF_PHASE)
		if rig.louderCalls ~= calls then
			calls, since = rig.louderCalls, rig.clock.now
		end
	end
	expect(rig.louder == Deck.A, "deck A did not settle as the louder deck")
end

-- a solo DJ on, past the house track's break, so deck A is the louder one
local function soloOnAir(): Rig
	local rig = newRig()
	lineOf(rig).join(DJ)
	lineOf(rig).takeDecks(DJ)
	run(rig, MixConfig.Takeback.HandLeadSeconds + LINE_TICK)
	untilAOnAir(rig)
	return rig
end
test(
	"a DJ's PAUSE of the only playing deck gets Silence.PauseGraceSeconds before the house fills (the house filled 4 s after a pause)",
	function()
		local rig = soloOnAir()
		press(rig, DJ, Verb.Pause, Deck.A)
		local grace = MixConfig.Silence.PauseGraceSeconds
		run(rig, grace - LINE_TICK)
		expect(#rig.filled == 0, "the house filled inside the pause's grace")
		run(rig, LINE_TICK + OFF_PHASE * 2)
		expect(#rig.filled == 1, "the house did not fill once the pause's grace was over")
	end
)

test(
	"a DJ's CUE on the only playing deck stops it at its cue and gets Silence.PauseGraceSeconds before the house fills, as a PAUSE does (the house filled 4 s after a CUE)",
	function()
		local rig = soloOnAir()
		press(rig, DJ, Verb.Cue, Deck.A)
		expect(playing(rig, Deck.A) == false, "the CUE did not stop the playing deck")
		local grace = MixConfig.Silence.PauseGraceSeconds
		run(rig, grace - LINE_TICK)
		expect(#rig.filled == 0, "the house filled inside the CUE's grace")
		run(rig, LINE_TICK + OFF_PHASE * 2)
		expect(#rig.filled == 1, "the house did not fill once the CUE's grace was over")
	end
)

test(
	"a track that plays out on its own is filled after Silence.FillSeconds, with no pause grace (the end of a track waited out the grace)",
	function()
		local rig = soloOnAir()
		local info = trackInfo(HOUSE_KEY) :: MixDecks.TrackInfo
		local anchor = rig.attrs[Attr.key(Deck.A, Attr.Deck.Anchor)] :: number
		local pos = rig.attrs[Attr.key(Deck.A, Attr.Deck.Pos)] :: number
		local trackEnd = anchor + (info.duration - pos)
		run(rig, trackEnd - rig.clock.now + MixConfig.Silence.FillSeconds + OFF_PHASE * 2)
		expect(
			#rig.filled >= 1,
			"the house did not fill " .. MixConfig.Silence.FillSeconds .. " s after the track's end"
		)
	end
)

local function send(rig: Rig, id: number, request: { [string]: unknown })
	rig.handler(rig.people[id], request)
end
local function knob(rig: Rig, deck: string, control: string): MixState.AttrValue?
	return rig.attrs[Attr.key(deck, control)]
end

-- the two presses that stop a playing deck
local STOPS: { string } = { Verb.Pause, Verb.Cue }
for _, stop in STOPS do
	test(
		"a "
			.. stop
			.. " of a deck nobody hears (a cue with its fader down) after the on-air track ran out gives no pause grace: the fill comes after Silence.FillSeconds (the stop held the hall silent 30 s)",
		function()
			local rig = soloOnAir()
			local info = trackInfo(HOUSE_KEY) :: MixDecks.TrackInfo
			local anchor = rig.attrs[Attr.key(Deck.A, Attr.Deck.Anchor)] :: number
			local pos = rig.attrs[Attr.key(Deck.A, Attr.Deck.Pos)] :: number
			local trackEnd = anchor + (info.duration - pos)
			-- the DJ cues deck B with its fader down shortly before the on-air track's end
			run(rig, trackEnd - rig.clock.now - MixConfig.Silence.FillSeconds * 2)
			send(rig, DJ, {
				[Field.Verb] = Verb.Load,
				[Field.Deck] = Deck.B,
				[Field.Track] = QUIET_INTRO_KEY,
				[Field.At] = rig.clock.now,
			})
			send(rig, DJ, {
				[Field.Verb] = Verb.Channel,
				[Field.Deck] = Deck.B,
				[Field.Control] = Control.Fader,
				[Field.Value] = 0,
			})
			run(rig, OFF_PHASE)
			press(rig, DJ, Verb.Play, Deck.B)
			run(rig, trackEnd - rig.clock.now + OFF_PHASE)
			expect(
				#rig.filled == 0 and playing(rig, Deck.B) == true,
				"the house filled, or deck B stopped, before the end"
			)
			press(rig, DJ, stop, Deck.B)
			expect(playing(rig, Deck.B) == false, "the " .. stop .. " of the cueing deck was refused")
			run(rig, MixConfig.Silence.FillSeconds + OFF_PHASE * 2)
			expect(
				#rig.filled == 1,
				"the house did not fill " .. MixConfig.Silence.FillSeconds .. " s after the track's end"
			)
		end
	)
end

test(
	"a solo DJ who leaves with the line empty hands the decks back with the fade: the louder deck's strip goes flat, the crossfader comes to it and the other deck fades out (the release stopped the tick and froze the mix)",
	function()
		local rig = soloOnAir()
		send(rig, DJ, {
			[Field.Verb] = Verb.Load,
			[Field.Deck] = Deck.B,
			[Field.Track] = QUIET_INTRO_KEY,
			[Field.At] = rig.clock.now,
		})
		run(rig, OFF_PHASE)
		press(rig, DJ, Verb.Play, Deck.B)
		send(rig, DJ, {
			[Field.Verb] = Verb.Channel,
			[Field.Deck] = Deck.A,
			[Field.Control] = Control.Filter,
			[Field.Value] = 0.1,
		})
		run(rig, OFF_PHASE)
		send(rig, DJ, { [Field.Verb] = Verb.Crossfader, [Field.Value] = MixConfig.Defaults.Crossfader })
		run(rig, OFF_PHASE)
		expect(rig.louder == Deck.A and playing(rig, Deck.B) == true, "deck A is not the louder one with B playing")
		lineOf(rig).seatEnded(DJ, SeatEnd.Asked)
		run(rig, 30)
		expect(knob(rig, Deck.A, Control.Filter) == MixConfig.Defaults.Knob, "deck A's filter did not go flat")
		expect(rig.attrs[Attr.Shared.Crossfader] == 0, "the crossfader did not come to deck A")
		expect(knob(rig, Deck.B, Control.Fader) == 0, "deck B did not fade out")
	end
)

test(
	"a solo DJ who leaves on a loop: the loop exits as the strip goes flat and the house is released at the deck's end after it, not at once (the loop played forever under the house music)",
	function()
		local rig = soloOnAir()
		loopPress(rig, DJ, Deck.A, LOOP_SHORT)
		local loopLength = rig.attrs[Attr.key(Deck.A, Attr.Deck.LoopLength)]
		expect(type(loopLength) == "number" and loopLength ~= MixNames.Encoding.NoLoop, "LOOP set no loop")
		lineOf(rig).seatEnded(DJ, SeatEnd.Asked)
		local leftAt = rig.clock.now
		expect(#rig.releases == 1 and rig.releases[1] > leftAt + LINE_TICK, "the house was released at once")
		local releaseAt = rig.releases[1]
		run(rig, 30)
		expect(rig.attrs[Attr.key(Deck.A, Attr.Deck.LoopLength)] == MixNames.Encoding.NoLoop, "the loop did not exit")
		expect(playing(rig, Deck.A) == true, "deck A stopped after its loop")
		local info = trackInfo(HOUSE_KEY) :: MixDecks.TrackInfo
		local anchor = rig.attrs[Attr.key(Deck.A, Attr.Deck.Anchor)] :: number
		local pos = rig.attrs[Attr.key(Deck.A, Attr.Deck.Pos)] :: number
		local trackEnd = anchor + (info.duration - pos)
		expect(
			math.abs(releaseAt - trackEnd) < 1e-6,
			"released at " .. releaseAt .. ", not at the deck's end " .. trackEnd
		)
	end
)

test(
	"a solo DJ who leaves while no deck is the louder one: the house holds the fade's own target and is released at its end after the loop exit, not at once (the target played on at full under the house's next track)",
	function()
		local rig = soloOnAir()
		send(rig, DJ, {
			[Field.Verb] = Verb.Load,
			[Field.Deck] = Deck.B,
			[Field.Track] = QUIET_INTRO_KEY,
			[Field.At] = rig.clock.now,
		})
		run(rig, OFF_PHASE)
		press(rig, DJ, Verb.Play, Deck.B)
		send(rig, DJ, {
			[Field.Verb] = Verb.Channel,
			[Field.Deck] = Deck.A,
			[Field.Control] = Control.Fader,
			[Field.Value] = 0,
		})
		send(rig, DJ, { [Field.Verb] = Verb.Crossfader, [Field.Value] = MixDecksFade.crossfaderToward(Deck.A) })
		loopPress(rig, DJ, Deck.A, LOOP_SHORT)
		local waited = 0
		while rig.louder ~= nil and waited < UNTIL_QUIET_SECONDS do
			run(rig, OFF_PHASE)
			waited += OFF_PHASE
		end
		expect(rig.louder == nil, "the louder deck did not read none within " .. UNTIL_QUIET_SECONDS .. " s")
		expect(#rig.filled == 0, "the house filled before the DJ left")
		expect(playing(rig, Deck.A) == true, "deck A is not playing")
		lineOf(rig).seatEnded(DJ, SeatEnd.Asked)
		expect(#rig.releases == 1 and rig.releases[1] > rig.clock.now + LINE_TICK, "the house was released at once")
		local releaseAt = rig.releases[1]
		run(rig, 30)
		expect(rig.attrs[Attr.key(Deck.A, Attr.Deck.LoopLength)] == MixNames.Encoding.NoLoop, "the loop did not exit")
		local info = trackInfo(HOUSE_KEY) :: MixDecks.TrackInfo
		local anchor = rig.attrs[Attr.key(Deck.A, Attr.Deck.Anchor)] :: number
		local pos = rig.attrs[Attr.key(Deck.A, Attr.Deck.Pos)] :: number
		local trackEnd = anchor + (info.duration - pos)
		expect(
			math.abs(releaseAt - trackEnd) < 1e-6,
			"released at " .. releaseAt .. ", not at the held deck's end " .. trackEnd
		)
	end
)

test(
	"a take the decks refuse (nothing of the hall list plays) rolls the player back: unseated, no turn, called again at the head of the line, and a take once the zone plays gives them the decks (the DJ was seated owning nothing)",
	function()
		local rig = newRig()
		rig.zone.silent = true
		lineOf(rig).setInHall(DJ, true)
		lineOf(rig).join(DJ)
		lineOf(rig).takeDecks(DJ)
		expect(table.find(rig.unseated, DJ .. ":Left") ~= nil, "the refused DJ stayed seated")
		expect(owner(rig, Deck.A) == 0 and owner(rig, Deck.B) == 0, "a refused take owns a deck")
		expect(lineOf(rig).actionOf(DJ) == MixLineNames.Action.Take, "the refused DJ is not called again")
		rig.zone.silent = false
		lineOf(rig).takeDecks(DJ)
		expect(owner(rig, Deck.A) == DJ and owner(rig, Deck.B) == DJ, "the second take does not own both decks")
		run(rig, MixConfig.Takeback.HandLeadSeconds + OFF_PHASE)
		press(rig, DJ, Verb.Pause, Deck.A)
		expect(playing(rig, Deck.A) == false, "the DJ's press after the second take was refused")
	end
)

test(
	"while the house holds the decks with a player called, a held track that runs out is filled after Silence.FillSeconds and the fill is nobody's song: the called player takes, pauses once and keeps the turn through their first fill (the hall stayed silent until the take)",
	function()
		local info = trackInfo(HOUSE_KEY) :: MixDecks.TrackInfo
		-- the house track ends inside the next player's call-up window, with the fill's wait to spare
		local left = MixConfig.Line.CallUpSeconds - MixConfig.Silence.FillSeconds * 2
		local rig = newRig()
		rig.houseStarted = info.duration - left
		lineOf(rig).setInHall(DJ, true)
		lineOf(rig).setInHall(NEXT, true)
		lineOf(rig).join(DJ)
		lineOf(rig).takeDecks(DJ)
		lineOf(rig).join(NEXT)
		run(rig, MixConfig.Takeback.HandLeadSeconds + LINE_TICK)
		lineOf(rig).seatEnded(DJ, SeatEnd.Asked)
		expect(#rig.releases == 0, "the house was released with a player called")
		local anchor = rig.attrs[Attr.key(Deck.A, Attr.Deck.Anchor)] :: number
		local pos = rig.attrs[Attr.key(Deck.A, Attr.Deck.Pos)] :: number
		local trackEnd = anchor + (info.duration - pos)
		run(rig, trackEnd - rig.clock.now + MixConfig.Silence.FillSeconds + OFF_PHASE * 2)
		-- the house's own fill reaches no turn (onFilled), so it is seen on the decks: the fill track loaded and playing
		local filledDeck: string? = nil
		for _, id in Deck.Ids do
			if rig.attrs[Attr.key(id, Attr.Deck.Track)] == rig.fillKey.key and playing(rig, id) == true then
				filledDeck = id
			end
		end
		expect(filledDeck ~= nil, "the house did not fill the held track's end while it held the decks")
		expect(#rig.filled == 0, "the house's fill was counted as a song of a turn")
		run(rig, MixConfig.Takeback.ChannelSeconds)
		expect(
			knob(rig, filledDeck :: string, Control.Fader) == MixConfig.Defaults.Fader
				and rig.attrs[Attr.Shared.Crossfader] == MixDecksFade.crossfaderToward(filledDeck :: string),
			"the hand-back fade pulled the house's fill down"
		)
		expect(#rig.releases == 0, "the house was released with a player in the line")
		expect(lineOf(rig).actionOf(NEXT) == MixLineNames.Action.Take, "the player in the line is not called")
		lineOf(rig).takeDecks(NEXT)
		run(rig, MixConfig.Takeback.HandLeadSeconds + OFF_PHASE)
		press(rig, NEXT, Verb.Pause, filledDeck :: string)
		run(rig, PAUSE_FILL + LINE_TICK)
		expect(#rig.filled == 1, "the next DJ's pause was not filled once")
		expect(table.find(rig.unseated, NEXT .. ":Left") == nil, "the next DJ's turn ended at its first fill")
	end
)

test("a handover fill waits for the incoming DJ's own transition", function()
	local rig = withLine()
	rig.clock.now += MixConfig.Turn.CapFallbackTrackSeconds * MixConfig.Turn.Songs + MixConfig.Turn.CapExtraSeconds
	lineOf(rig).tick()
	lineOf(rig).takeDecks(NEXT)
	run(rig, MixConfig.Silence.FillSeconds + LINE_TICK)
	expect(#rig.filled == 1 and playing(rig, Deck.A) == true, "the outgoing track did not fill")
	expect(rig.attrs[Attr.Shared.Louder] == Deck.A, "the fill was not published")
	expect(#rig.unseated == 0 and rig.louder == nil, "the fill handed over as a player song")
	send(rig, NEXT, {
		[Field.Verb] = Verb.Load,
		[Field.Deck] = Deck.B,
		[Field.Track] = HOUSE_KEY,
		[Field.At] = rig.clock.now,
	})
	run(rig, OFF_PHASE)
	press(rig, NEXT, Verb.Play, Deck.B)
	run(rig, OFF_PHASE)
	send(rig, NEXT, { [Field.Verb] = Verb.Crossfader, [Field.Value] = MixDecksFade.crossfaderToward(Deck.B) })
	run(rig, MixConfig.Judge.HoldSeconds * 2)
	expect(rig.louder == Deck.B and rig.unseated[1] == DJ .. ":Completed", "player transition did not hand over")
end)

test(
	"one gradual crossfade between two decks of the same track changes the louder deck once and rates at most one blend (the louder deck and the judge flapped at Silence.Audible every few ticks)",
	function()
		local rig = soloOnAir()
		send(rig, DJ, {
			[Field.Verb] = Verb.Load,
			[Field.Deck] = Deck.B,
			[Field.Track] = HOUSE_KEY,
			[Field.At] = rig.clock.now,
		})
		run(rig, OFF_PHASE)
		press(rig, DJ, Verb.Play, Deck.B)
		run(rig, OFF_PHASE)
		local before, ratedBefore = rig.louderCalls, #rig.rated
		local steps = CROSSFADE_STEPS
		for step = 1, steps do
			send(rig, DJ, { [Field.Verb] = Verb.Crossfader, [Field.Value] = step / steps })
			run(rig, CROSSFADE_STEP_SECONDS)
		end
		run(rig, MixConfig.Judge.HoldSeconds * 2)
		local changes = rig.louderCalls - before
		expect(changes <= 1, "the louder deck changed " .. changes .. " times in one crossfade")
		expect(rig.louder == Deck.B, "deck B is not the louder deck at the crossfade's end")
		expect(
			#rig.rated - ratedBefore <= 1,
			"one crossfade was rated " .. (#rig.rated - ratedBefore) .. " times: " .. table.concat(rig.rated, ", ")
		)
	end
)

test(
	"a guest who accepts while no deck is louder takes the deck the held-deck rule leaves: the host keeps the playing deck A (the guest was given the playing deck)",
	function()
		local rig = withLine()
		expect(rig.louder == nil, "a deck was already the louder one at the take")
		lineOf(rig).setInHall(GUEST, true)
		lineOf(rig).invite(DJ, GUEST)
		lineOf(rig).accept(GUEST)
		expect(playing(rig, Deck.A) == true, "deck A does not play the handed track")
		expect(
			owner(rig, Deck.A) == DJ and owner(rig, Deck.B) == GUEST,
			"the host does not keep the playing deck A with the guest on deck B"
		)
	end
)

-- a back to back pair on, the host's house track on air (so the guest takes the other deck), NEXT in line
local function pairOnAir(): Rig
	local rig = withLine()
	run(rig, MixConfig.Takeback.HandLeadSeconds + LINE_TICK)
	untilAOnAir(rig)
	lineOf(rig).setInHall(GUEST, true)
	lineOf(rig).invite(DJ, GUEST)
	lineOf(rig).accept(GUEST)
	return rig
end

test(
	"at a back to back pair's cap with someone waiting, the guest is locked too: their idle deck reads NEXT DJ and refuses LOAD (only the host was locked)",
	function()
		local rig = pairOnAir()
		local guestDeck = if owner(rig, Deck.A) == GUEST then Deck.A else Deck.B
		expect(owner(rig, guestDeck) == GUEST and guestDeck ~= rig.louder, "the guest does not own the deck off air")
		-- the turn reaches its cap on the line's clock alone, so no house fill ends it first
		rig.clock.now += MixConfig.Turn.CapFallbackTrackSeconds * MixConfig.Turn.Songs + MixConfig.Turn.CapExtraSeconds
		lineOf(rig).tick()
		run(rig, OFF_PHASE)
		expect(rig.attrs[Attr.key(guestDeck, Attr.Flag.NextDj)] == true, "the guest's idle deck does not read NEXT DJ")
		local track = rig.attrs[Attr.key(guestDeck, Attr.Deck.Track)]
		send(rig, GUEST, {
			[Field.Verb] = Verb.Load,
			[Field.Deck] = guestDeck,
			[Field.Track] = QUIET_INTRO_KEY,
			[Field.At] = rig.clock.now,
		})
		expect(rig.attrs[Attr.key(guestDeck, Attr.Deck.Track)] == track, "the guest loaded onto the locked deck")
	end
)

test(
	"at a back to back pair's cap with someone waiting, a guest whose deck is on air has their transport locked like the host's (the guest could PAUSE and leave their loop)",
	function()
		local rig = pairOnAir()
		local guestDeck = if owner(rig, Deck.A) == GUEST then Deck.A else Deck.B
		send(rig, GUEST, {
			[Field.Verb] = Verb.Load,
			[Field.Deck] = guestDeck,
			[Field.Track] = HOUSE_KEY,
			[Field.At] = rig.clock.now,
		})
		run(rig, OFF_PHASE)
		press(rig, GUEST, Verb.Play, guestDeck)
		send(rig, GUEST, { [Field.Verb] = Verb.Crossfader, [Field.Value] = MixDecksFade.crossfaderToward(guestDeck) })
		run(rig, MixConfig.Judge.HoldSeconds * 2)
		expect(rig.louder == guestDeck, "the guest's deck is not on air")
		loopPress(rig, GUEST, guestDeck, LOOP_LONG)
		local loopLength = rig.attrs[Attr.key(guestDeck, Attr.Deck.LoopLength)]
		expect(loopLength ~= MixNames.Encoding.NoLoop, "the guest's LOOP before the cap was refused")
		-- the cap on the line's clock alone; the presses land before the next server tick, so the loop still holds the deck
		rig.clock.now += MixConfig.Turn.CapFallbackTrackSeconds * MixConfig.Turn.Songs + MixConfig.Turn.CapExtraSeconds
		lineOf(rig).tick()
		press(rig, GUEST, Verb.LoopExit, guestDeck)
		expect(
			rig.attrs[Attr.key(guestDeck, Attr.Deck.LoopLength)] == loopLength,
			"the guest left their loop at the cap"
		)
		press(rig, GUEST, Verb.Pause, guestDeck)
		expect(playing(rig, guestDeck) == true, "the guest paused at the cap")
	end
)

for _, leaving in { GUEST, DJ } do
	test(
		"at a back to back pair's cap with someone waiting, the "
			.. (if leaving == GUEST then "guest" else "host")
			.. " leaving keeps the cap lock on the one who stays (their transport came back unlocked)",
		function()
			local rig = pairOnAir()
			local staying = if leaving == GUEST then DJ else GUEST
			rig.clock.now += MixConfig.Turn.CapFallbackTrackSeconds * MixConfig.Turn.Songs + MixConfig.Turn.CapExtraSeconds
			lineOf(rig).tick()
			lineOf(rig).seatEnded(leaving, SeatEnd.Asked)
			expect(
				owner(rig, Deck.A) == staying and owner(rig, Deck.B) == staying,
				"the one who stays does not hold both decks"
			)
			-- the press lands before the next server tick, so deck A still plays
			press(rig, staying, Verb.Pause, Deck.A)
			expect(playing(rig, Deck.A) == true, "the one who stays paused at the cap")
		end
	)
end

for _, leaving in { GUEST, DJ } do
	test(
		"in a back to back handover, the outgoing "
			.. (if leaving == GUEST then "guest" else "host")
			.. " leaving changes no deck: the incoming DJ keeps both and acts (the decks went back to the outgoing pair)",
		function()
			local rig = withLine()
			lineOf(rig).setInHall(GUEST, true)
			lineOf(rig).invite(DJ, GUEST)
			lineOf(rig).accept(GUEST)
			-- the turn reaches its cap on the line's clock alone, so no house fill ends it first
			rig.clock.now += MixConfig.Turn.CapFallbackTrackSeconds * MixConfig.Turn.Songs + MixConfig.Turn.CapExtraSeconds
			lineOf(rig).tick()
			lineOf(rig).takeDecks(NEXT)
			expect(owner(rig, Deck.A) == NEXT and owner(rig, Deck.B) == NEXT, "the incoming DJ was not given the decks")
			lineOf(rig).seatEnded(leaving, SeatEnd.Asked)
			expect(owner(rig, Deck.A) == NEXT and owner(rig, Deck.B) == NEXT, "the decks left the incoming DJ")
			run(rig, OFF_PHASE)
			local wasPlaying = playing(rig, Deck.A)
			press(rig, NEXT, if wasPlaying then Verb.Pause else Verb.Play, Deck.A)
			expect(playing(rig, Deck.A) ~= wasPlaying, "the incoming DJ's press was refused")
		end
	)
end

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
