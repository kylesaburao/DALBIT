--!strict
-- MixSession: each DJ's MIX state on the deck: the track being played, its taps and drop, and the set of
-- MixConfig.Set.Tracks tracks, rated when the last of them is scored. Pure Luau with no Roblox API: the player is any
-- value used as a key (P), the beat source, the deck's effects and the rating's delivery come in as Deps, so the offline
-- tests drive it. The deck's three events reach it through DeckHooks (bound by Mix.server): played, padFired. The
-- client's tap report arrives through report. ModuleScript at ServerScriptService.DalbitMix.MixSession.
--
--   MixSession.new(deps) -> Session<P>
--   session.played(player, zone, key, start, mixed)   a track began on the player's deck zone at `start` (the zone
--       music's TrackStart, server seconds); mixed false: the DJ did not mix it (a shuffle or a staff skip), it scores 0.
--       Scores the track before it, and rates the set when that was its last track. A track from another zone starts a
--       new set (the earlier one is unrated)
--   session.padFired(player, zone, pad, at)   a pad pressed at server time `at`: the riser's press on the playing track
--       is its drop (the best press kept); a CLEAN drop calls deps.hype once
--   session.report(player, payload) -> (boolean, RejectReason?)   the client's tap report for the playing track:
--       MixRules.checkReport and the track's start match; one report per track start, the first kept
--   session.clear(player)   the player clocked out or left: the set and the track are dropped unrated
--   session.setOf(player) -> { tracks: number, points: number }?   the set so far (the HUD's SET n/4), nil when none
-- Deps: trackOf(zone, key) the beat of a track (MixRules.MixTrack), nil when the key has none; timing the deck's;
-- riserPad the pad's name; hype(player) the deck's HYPE; bump(player, stat, delta) the profile's stat count;
-- rated(player, zone, rating) a set rated GOOD or better; say a SayOnce.Say.
-- Types: Deps, Session. Offline test: tests/mix_session.luau.
local MixConfig = require("../../ReplicatedStorage/DalbitMix/MixConfig")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local MixRules = require("../../ReplicatedStorage/DalbitMix/MixRules")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")

export type Deps<P> = {
	trackOf: (zone: string, key: string) -> MixRules.MixTrack?,
	timing: MixRules.Timing,
	riserPad: string,
	hype: (player: P) -> boolean,
	bump: (player: P, stat: string, delta: number) -> boolean,
	rated: (player: P, zone: string, rating: string) -> (),
	say: SayOnce.Say,
}

export type SetView = { tracks: number, points: number }

export type Session<P> = {
	played: (player: P, zone: string, key: string, start: number, mixed: boolean) -> (),
	padFired: (player: P, zone: string, pad: string, at: number) -> (),
	report: (player: P, payload: unknown) -> (boolean, string?),
	clear: (player: P) -> (),
	setOf: (player: P) -> SetView?,
}

-- the track being played: its window (nil when it has none: it scores 0), the first report's taps and the best drop
type Current = {
	zone: string,
	key: string,
	start: number,
	mixed: boolean,
	track: MixRules.MixTrack?,
	target: number?,
	period: number,
	taps: { MixNames.TapGrade }?,
	drop: string?,
	hyped: boolean,
}

type Entry = { current: Current?, zone: string?, points: { number } }

local MixSession = {}

local DROP_RANK: { [string]: number } = {}
DROP_RANK[MixNames.Drop.Clean] = 2
DROP_RANK[MixNames.Drop.Near] = 1
DROP_RANK[MixNames.Drop.Missed] = 0
table.freeze(DROP_RANK)
local DEFAULT_PERIOD = 1 -- a report for a track with no beat is checked against one second: it scores nothing anyway

local function scoreOf(c: Current): number
	if not c.mixed or c.target == nil then
		return 0
	end
	return MixRules.trackPoints(c.taps or {}, c.drop)
end

function MixSession.new<P>(deps: Deps<P>): Session<P>
	local entries: { [P]: Entry } = {}
	local session = {} :: Session<P>

	local function entryOf(player: P): Entry
		local e = entries[player]
		if e == nil then
			e = { current = nil, zone = nil, points = {} }
			entries[player] = e
		end
		return e
	end

	local function finish(player: P, e: Entry)
		local c = e.current
		e.current = nil
		if c == nil then
			return
		end
		table.insert(e.points, scoreOf(c))
		if #e.points < MixConfig.Set.Tracks then
			return
		end
		local rating = MixRules.rateSet(e.points)
		e.points = {}
		if rating == nil then
			return
		end
		if MixRules.countsGreat(rating) then
			deps.bump(player, MixNames.Stat.GreatSets, 1)
		end
		deps.rated(player, c.zone, rating)
	end

	function session.played(player: P, zone: string, key: string, start: number, mixed: boolean)
		local e = entryOf(player)
		finish(player, e)
		if e.zone ~= zone then
			e.points = {}
			e.zone = zone
		end
		local track = deps.trackOf(zone, key)
		local target = if track ~= nil then MixRules.target(track, deps.timing) else nil
		if track == nil then
			deps.say(
				"track:" .. zone .. ":" .. key,
				"DalbitMix.MixSession: no beat for " .. key .. " in " .. zone .. ": it scores 0"
			)
		end
		e.current = {
			zone = zone,
			key = key,
			start = start,
			mixed = mixed,
			track = track,
			target = target,
			period = if track ~= nil then MixRules.period(track.bpm) else DEFAULT_PERIOD,
			taps = nil,
			drop = nil,
			hyped = false,
		}
	end

	function session.padFired(player: P, zone: string, pad: string, at: number)
		local e = entries[player]
		local c = if e ~= nil then e.current else nil
		if c == nil or c.zone ~= zone or pad ~= deps.riserPad or c.target == nil then
			return
		end
		local grade = MixRules.gradeDrop(at - c.start, c.target, deps.timing, c.period)
		if c.drop == nil or DROP_RANK[grade] > DROP_RANK[c.drop] then
			c.drop = grade
		end
		if grade == MixNames.Drop.Clean and not c.hyped then
			c.hyped = true
			deps.hype(player)
		end
	end

	function session.report(player: P, payload: unknown): (boolean, string?)
		local e = entries[player]
		local c = if e ~= nil then e.current else nil
		if c == nil then
			return false, MixNames.Reject.Stale
		end
		local ok, why = MixRules.checkReport(payload, if c.taps ~= nil then c.start else nil, c.period)
		if not ok then
			return false, why
		end
		local r = payload :: { [string]: unknown }
		if r[MixNames.Field.TrackStart] ~= c.start then
			return false, MixNames.Reject.Stale
		end
		local taps: { MixNames.TapGrade } = {}
		for _, ms in r[MixNames.Field.OffsetsMs] :: { number } do
			table.insert(taps, MixRules.gradeTap(ms / MixConfig.Report.MsPerSecond, c.period))
		end
		c.taps = taps
		return true, nil
	end

	function session.clear(player: P)
		entries[player] = nil
	end

	function session.setOf(player: P): SetView?
		local e = entries[player]
		if e == nil or e.zone == nil then
			return nil
		end
		local total = 0
		for _, p in e.points do
			total += p
		end
		return { tracks = #e.points, points = total }
	end

	return session
end

return table.freeze(MixSession)
