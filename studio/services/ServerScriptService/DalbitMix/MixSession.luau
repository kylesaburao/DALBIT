--!strict
-- MixSession: each DJ's MIX state on the deck: the track being played, its taps and drop, and the set of
-- MixConfig.Set.Tracks tracks, rated when the last of them is scored. Pure Luau with no Roblox API: the player is any
-- value used as a key (P), the beat source, the deck's effects, the clock and the rating's delivery come in as Deps, so the
-- offline tests drive it. The deck's events reach it through DeckHooks (bound by Mix.server): played, padFired, stopped.
-- The client's report arrives through report. ModuleScript at ServerScriptService.DalbitMix.MixSession.
--
--   MixSession.new(deps) -> Session<P>
--   session.played(player, zone, key, start, mixed)   a track began on the player's deck zone at `start` (the zone
--       music's TrackStart, server seconds); mixed false: the DJ did not mix it (a shuffle or a staff skip), it scores 0.
--       The track before it stays open for its report for MixConfig.Report.LateSeconds (the report sent at the track
--       change), then is scored; the set is rated when that was its last track. A track from another zone starts a new set
--       (the earlier one is unrated)
--   session.padFired(player, zone, pad, at)   a pad pressed at server time `at`: the riser's press on the playing track
--       is noted; it backs the drop a report carries
--   session.report(player, payload) -> (boolean, RejectReason?)   the client's one report for a track, { trackStart,
--       offsetsMs, dropMs? }, sent at the riser press (or at the track change when the DJ pressed none): MixRules.checkReport
--       and the track's start match, one per track start. The drop is graded from dropMs (the press against the riser's
--       moment on the DJ's own copy of the music) once a riser press of this player in this zone is within
--       MixConfig.Report.PressWindow of the report, in either order; a CLEAN drop calls deps.hype once. A drop with no
--       such press, or no dropMs, is not graded (MISSED, 0 points)
--   session.clear(player)   the player stopped or left: the set and the tracks are dropped unrated
--   session.setOf(player) -> { tracks: number, points: number }?   the set so far (the HUD's SET n/4), nil when none
-- Deps: trackOf(zone, key) the beat of a track (MixRules.MixTrack), nil when the key has none; timing the deck's;
-- riserPad the pad's name; now() the server clock; later(seconds, fn) runs fn after seconds; hype(player) the deck's HYPE;
-- bump(player, stat, delta) the profile's stat count; rated(player, zone, rating) a set rated GOOD or better; say a
-- SayOnce.Say.
-- Types: Deps, Session. Offline test: tests/mix_session.luau.
local MixConfig = require("../../ReplicatedStorage/DalbitMix/MixConfig")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local MixRules = require("../../ReplicatedStorage/DalbitMix/MixRules")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")

export type Deps<P> = {
	trackOf: (zone: string, key: string) -> MixRules.MixTrack?,
	timing: MixRules.Timing,
	riserPad: string,
	now: () -> number,
	later: (seconds: number, fn: () -> ()) -> (),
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
	pressedAt: number?,
	dropMs: number?,
	reportedAt: number?,
}

type Entry = { current: Current?, closing: Current?, zone: string?, points: { number } }

local MixSession = {}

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
			e = { current = nil, closing = nil, zone = nil, points = {} }
			entries[player] = e
		end
		return e
	end

	local function finish(player: P, e: Entry, c: Current)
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

	local function closeOut(player: P, e: Entry)
		local c = e.closing
		e.closing = nil
		if c ~= nil then
			finish(player, e, c)
		end
	end

	-- grades the drop once the report's dropMs and a riser press close to its arrival are both here
	local function resolve(player: P, c: Current)
		if c.drop ~= nil or c.dropMs == nil or c.pressedAt == nil or c.reportedAt == nil then
			return
		end
		if math.abs(c.reportedAt - c.pressedAt) > MixConfig.Report.PressWindow then
			deps.say("press", "DalbitMix.MixSession: a drop report had no riser press near it: not graded")
			return
		end
		local grade = MixRules.gradeDropError(c.dropMs / MixConfig.Report.MsPerSecond, c.period)
		c.drop = grade
		if grade == MixNames.Drop.Clean then
			deps.hype(player)
		end
	end

	function session.played(player: P, zone: string, key: string, start: number, mixed: boolean)
		local e = entryOf(player)
		closeOut(player, e)
		local old = e.current
		if old ~= nil then
			if old.zone == zone then
				e.closing = old
				deps.later(MixConfig.Report.LateSeconds, function()
					if entries[player] == e and e.closing == old then
						closeOut(player, e)
					end
				end)
			else
				finish(player, e, old)
			end
		end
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
			pressedAt = nil,
			dropMs = nil,
			reportedAt = nil,
		}
	end

	function session.padFired(player: P, zone: string, pad: string, at: number)
		local e = entries[player]
		local c = if e ~= nil then e.current else nil
		if c == nil or c.zone ~= zone or pad ~= deps.riserPad or c.target == nil then
			return
		end
		c.pressedAt = at
		resolve(player, c)
	end

	local function trackStarting(e: Entry, start: unknown): Current?
		local cur, closing = e.current, e.closing
		if cur ~= nil and cur.start == start then
			return cur
		end
		if closing ~= nil and closing.start == start then
			return closing
		end
		return nil
	end

	function session.report(player: P, payload: unknown): (boolean, string?)
		local e = entries[player]
		local r = if type(payload) == "table" then payload :: { [string]: unknown } else nil
		local c = if e ~= nil and r ~= nil then trackStarting(e, r[MixNames.Field.TrackStart]) else nil
		if e == nil or c == nil then
			local _, why = MixRules.checkReport(payload, nil, DEFAULT_PERIOD)
			return false, if why == MixNames.Reject.Shape then why else MixNames.Reject.Stale
		end
		local ok, why = MixRules.checkReport(payload, if c.taps ~= nil then c.start else nil, c.period)
		if not ok then
			return false, why
		end
		local body = payload :: { [string]: unknown }
		local taps: { MixNames.TapGrade } = {}
		for _, ms in body[MixNames.Field.OffsetsMs] :: { number } do
			table.insert(taps, MixRules.gradeTap(ms / MixConfig.Report.MsPerSecond, c.period))
		end
		c.taps = taps
		local dropMs = body[MixNames.Field.DropMs]
		if type(dropMs) == "number" then
			c.dropMs = dropMs
			c.reportedAt = deps.now()
			resolve(player, c)
		end
		if c == e.closing then
			closeOut(player, e)
		end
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
