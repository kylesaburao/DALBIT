--!strict
-- The hall DJ's DECKS on the server (6c-design.md decisions 12-13): a DJ on shift (the HALL DJ chip, WorkConfig.Chips'
-- deck: the zone) plays the zone's playlist through ServerScriptService.DalbitSound.Playlists, found by a nil-safe watch
-- (a place without the music runs the decks as nothing: every music verb is refused NoMusic). The rules are DeckRules'; the
-- values WorkConfig.Decks. The zone's music is read through ReplicatedStorage.DalbitSound.MusicState (the Track,
-- TrackStart and PausedAt Playlists publishes on the zone's player). ModuleScript at ServerScriptService.DalbitWork.Decks.
--
--   NEXT ("Next", key): a key of the zone's list (Playlists.list) is queued; the same key again unqueues it. It is picked
--     (Playlists.pick) NextLead before the playing track's end, so it starts about as that one ends; the pick is planned on
--     the step whose Tick holds that time and made on a timer, dropped if the track changed meanwhile. When the zone's
--     Track turns to the deck's pick the NEXT has played: ctx.done(player, Verb.Decks) counts it (tracksPlayed). Any other
--     track change (the admin STAFF tools' skip or pick, or the shuffle) clears NEXT, and so does a pause (the staff tools
--     override the deck).
--   SKIP ("Skip"): with a NEXT queued it plays now (and counts as it starts); else Playlists.skip.
--   Pads ("Pad", name): a pad not playing fires: SoundSync's PadAttribute .. zone .. "_" .. name is set to the server time,
--     and every client's DECKS HUD plays FILTER and ECHO on its copy of the zone's music for PadSeconds.
--   CROSSFADE ("Fade", seconds): the hall deck only (the chip's fade): the overlap, from Decks.Fade.Least to .Most, of a
--     track's end and the next's start, set on the zone (Playlists.fade: the next track starts that long before the playing
--     one ends, every client overlapping the tails, DalbitSound.MusicFade) from Decks.Fade.Default when the player clocks in
--     to the zone gapless again when they clock out. A NEXT is picked that much earlier too. ECLIPSE's deck refuses it (NoFade):
--     its saved shows follow one track at a time on the shared clock.
--   HYPE ("Hype"): at most one each HypeGap: SoundSync's HypeAttribute .. zone is set to the server time; every client
--     shakes its camera (the HUD gates it by where the player is).
--
--   Decks.new(ctx) -> Decks   ctx: Ctx below
--   decks.claim(player, chip) -> boolean  before the shift is booked: a seat chip (ECLIPSE's deck) takes the club's deck
--                                 (DeckClub: the club says open, Hina steps aside); true for any other chip
--   decks.start(player, chip, booking?)   the chip's deck zone opens for the player; booking (DeckRules.Booking): the seat
--                                 the DJ line booked (DeckSeats), which is handed from its start (below)
--   decks.stop(player)            closes it: NEXT dropped, a seat chip's deck given back to the club
--   decks.step()                  each WorkConfig.Tick: track changes, NEXT's pick, the pause; ctx.closed says a seat
--                                 chip's deck is closed while the club does, and a player whose deck the club took back
--                                 (an event or a guest set needs the booth) is clocked out through ctx.out
--   decks.view(player) -> DeckView?  State.deck, nil off the decks
--   decks.request(player, verb, value) -> (ok, reason?)   verbs WorkNames.DeckVerb; reasons WorkNames.DeckRefusal
--   decks.hype(player) -> boolean   the HYPE verb's path for the player's deck, HypeGap included; false when the player
--                                 holds no deck or it is refused (DeckHooks.hype is the way in for other systems)
--   decks.destroy()               the watches off
-- Hooks (Ctx.played, Ctx.padFired, Ctx.stopped, all optional; Work.server forwards them to DeckHooks, where ServerScriptService.DalbitMix's
-- MixSession binds): played(player, zone, key, start, mixed) on each track change of a zone while the player holds its deck
-- (mixed is true when the deck's own pick started, the change ctx.done counts, false for a shuffle or a staff skip or pick;
-- never for a pause); padFired(player, zone, pad, at) when a pad is accepted, at the server time set on its attribute;
-- stopped(player) once when a player who held a deck stops (clock-out, idle clock-out, the club taking the deck back, leaving).
-- Handed (Ctx.handed, optional; Work.server passes DeckHooks.hallClaimed): while it says true, the line chip's deck
-- (WorkConfig.Chips' line: the hall's) belongs to the DJ line's mixer: its view is nil (no DECKS panel), NEXT, SKIP, the
-- pads and CROSSFADE are refused (DeckRefusal.Handed), its track changes count nothing and plan no pick, and its
-- CROSSFADE is off the zone (set again when the hand ends while the player still works it); HYPE still fires
-- (DeckHooks.hype). With no handed, or while it says false, the deck is exactly as above. A seat the line booked is handed from
-- its start to its end whatever the claim says (DeckRules.lineHeld): the zone a deck writes to is its venue's through the claim,
-- so nothing (its CROSSFADE included) is written before the claim is taken; a seat booked apart (another venue's) writes nothing
-- to the chip's zone at all, HYPE included (DeckRules.zoneRefuses).
-- Types: Ctx, DeckView, Decks.
-- ECLIPSE's deck (the seat chip, WorkConfig's EclipseDj) goes through the same Playlists.pick and Playlists.skip as the
-- hall's: both zones play one track at a time on the zone's shared clock (Track and TrackStart on its player), and the
-- saved shows are keyed per track by that clock, so a pick or skip only changes which track plays. NEXT offers the zone's
-- list in force (Playlists.list), each of whose tracks has a saved show (Kit's cue map per track and PreparedNumerics).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local DeckRules = require(ReplicatedStorage.DalbitWork.DeckRules)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local MusicState = require(ReplicatedStorage.DalbitSound.MusicState)
local SoundNames = require(ReplicatedStorage.DalbitSound.SoundNames)
local DeckClub = require("./DeckClub")
local WorkWatch = require("./WorkWatch")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))

local Refusal, Verb = WorkNames.DeckRefusal, WorkNames.DeckVerb
local PAD_SEPARATOR = "_" -- SoundSync's pad attribute: PadAttribute, the zone, this, the pad
local PLAYLISTS_PATH = "ServerScriptService." .. SoundNames.Module.Folder .. "." .. SoundNames.Module.Playlists
local PLAYLIST_FUNCTIONS = { "skip", "pick", "list", "fade" }

type Playlists = {
	skip: (zone: string) -> (),
	pick: (zone: string, key: string) -> (),
	list: (zone: string) -> { string }?,
	fade: (zone: string, seconds: number?) -> (),
}
export type Ctx = {
	W: WorkConfig.Config,
	Kit: KitT,
	done: (player: Player, verb: string) -> (),
	push: (player: Player) -> (),
	say: SayOnce.Say,
	scope: Scope.Scope,
	club: DeckClub.DeckClub,
	closed: { [string]: boolean }, -- WorkRules' book.closed: a seat chip's id while the club says its deck is closed
	out: (player: Player, line: string?) -> (), -- clocks the player out (WorkShifts.clockOut)
	played: ((player: Player, zone: string, key: string, start: number, mixed: boolean) -> ())?,
	padFired: ((player: Player, zone: string, pad: string, at: number) -> ())?,
	stopped: ((player: Player) -> ())?,
	handed: (() -> boolean)?, -- the DJ line holds the line chip's deck (DeckHooks.hallClaimed)
}
export type DeckView = DeckRules.View
export type Decks = {
	claim: (player: Player, chip: WorkConfig.Chip) -> boolean,
	start: (player: Player, chip: WorkConfig.Chip, booking: DeckRules.Booking?) -> (),
	stop: (player: Player) -> (),
	step: () -> (),
	view: (player: Player) -> DeckView?,
	request: (player: Player, verb: string, value: unknown) -> (boolean, string?),
	hype: (player: Player) -> boolean,
	destroy: () -> (),
}

type On = {
	zone: string,
	seat: boolean, -- ECLIPSE's deck: the club's, held until stop
	fades: boolean, -- the chip has CROSSFADE (the hall's): the zone's overlap is the deck's while it plays
	deck: DeckRules.Deck,
	seenTrack: string?,
	seenStart: number?,
	wasPaused: boolean,
	token: number, -- a planned pick is dropped when this moves on
	line: boolean, -- the line chip's deck (the hall's): the DJ line's mixer takes it over while handed
	wasHanded: boolean, -- the last step saw it handed: its CROSSFADE is off the zone
	booking: DeckRules.Booking?, -- the DJ line booked the seat: handed from its start
}

local Decks = {}

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

function Decks.new(ctx: Ctx): Decks
	local W, D = ctx.W, ctx.W.Decks
	local on: { [Player]: On } = {}
	local playlists: Playlists? = nil

	WorkWatch.at(ctx.scope, PLAYLISTS_PATH, function(m)
		local found = WorkWatch.module(m, PLAYLIST_FUNCTIONS, ctx.say)
		if found ~= nil then
			playlists = found
		end
	end)

	-- the zone's music now: track, start, length (nil until loaded), paused (the held seconds, or nil)
	local function music(zone: string): (string?, number?, number?, number?)
		local player = MusicState.find(zone)
		local state = if player ~= nil then MusicState.read(player) else nil
		if state == nil then
			return nil, nil, nil, nil
		end
		return state.key, state.start, if state.length > 0 then state.length else nil, state.pausedAt
	end

	local function setSync(name: string, value: number)
		local sync = ReplicatedStorage:FindFirstChild(SoundNames.Inst.SoundSync)
		if sync ~= nil then
			sync:SetAttribute(name, value)
		else
			ctx.say("sync", "DalbitWork.Decks: no SoundSync to publish a pad or HYPE on")
		end
	end

	-- the deck's pick plays now (SKIP with a NEXT, or the planned pick's timer)
	local function pick(player: Player, d: On, key: string)
		d.deck.picked = key
		if playlists ~= nil then
			playlists.pick(d.zone, key)
		end
		ctx.push(player)
	end

	local function planPick(player: Player, d: On, track: string, start: number, length: number?, now: number)
		-- the pick starts its track NextLead after it is made, so with a CROSSFADE set it is made that long earlier too
		local lead = D.NextLead + (if d.deck.fade ~= nil then d.deck.fade else 0)
		local key, delay = DeckRules.plan(d.deck, start, length, now, lead, W.Tick)
		if key == nil or delay == nil then
			return
		end
		local token = d.token
		task.delay(delay, function()
			local nowTrack, nowStart, _, nowPaused = music(d.zone)
			if
				on[player] == d
				and d.token == token
				and nowTrack == track
				and nowStart == start
				and nowPaused == nil
			then
				pick(player, d, key)
			elseif d.deck.picked == key then
				d.deck.picked = nil
			end
		end)
	end

	local function isHanded(d: On): boolean
		return DeckRules.lineHeld(d.booking, d.line, ctx.handed ~= nil and ctx.handed())
	end

	-- a handed deck follows the zone's track without counting or picking; its CROSSFADE leaves the zone as the hand begins
	-- and comes back as it ends. True while handed
	local function stepHanded(d: On, track: string?, start: number?): boolean
		if isHanded(d) then
			d.seenTrack, d.seenStart = track, start
			d.deck.next, d.deck.picked = nil, nil
			d.token += 1 -- a pick planned before the hand is dropped
			if not d.wasHanded and d.fades and playlists ~= nil then
				playlists.fade(d.zone, nil)
			end
			d.wasHanded = true
			return true
		end
		if d.wasHanded then
			d.wasHanded = false
			if d.fades and playlists ~= nil then
				playlists.fade(d.zone, d.deck.fade)
			end
		end
		return false
	end

	local function stepOne(player: Player, d: On, now: number)
		local track, start, length, paused = music(d.zone)
		if stepHanded(d, track, start) then
			return
		end
		if DeckRules.changed(d.seenTrack, d.seenStart, track, start, d.deck.picked) then
			d.seenTrack, d.seenStart = track, start
			d.token += 1 -- a pick planned for the old track is dropped
			local foreign = DeckRules.seen(d.deck, track)
			if foreign then
				d.deck.picked = nil -- a change the deck didn't make: its pick, if loading, gave way to it
			else
				ctx.done(player, WorkNames.Verb.Decks)
			end
			if ctx.played ~= nil and track ~= nil and start ~= nil then
				ctx.played(player, d.zone, track, start, not foreign)
			end
		end
		d.seenStart = start
		if paused ~= nil and not d.wasPaused then
			d.deck.next = nil -- the staff's pause overrides the deck
		end
		d.wasPaused = paused ~= nil
		if playlists ~= nil and track ~= nil and start ~= nil and paused == nil then
			planPick(player, d, track, start, length, now)
		end
	end

	local function start(player: Player, chip: WorkConfig.Chip, booking: DeckRules.Booking?)
		local zone = chip.deck
		if zone == nil or ctx.Kit.Sound.Playlists[zone] == nil then
			ctx.say("zone:" .. tostring(zone), "DalbitWork.Decks: chip " .. chip.id .. " has no playlist zone")
			return
		end
		local track, startAt, _, paused = music(zone)
		local fade = if chip.fade == true then D.Fade.Default else nil
		local d: On = {
			zone = zone,
			seat = chip.seat == true,
			fades = chip.fade == true,
			deck = DeckRules.new(fade),
			seenTrack = track,
			seenStart = startAt,
			wasPaused = paused ~= nil,
			token = 0,
			line = chip.line == true,
			wasHanded = false,
			booking = booking,
		}
		on[player] = d
		if isHanded(d) then
			d.wasHanded = true -- the DJ line's mixer has the zone: no CROSSFADE set on it
		elseif fade ~= nil and playlists ~= nil then
			playlists.fade(zone, fade)
		end
	end

	local function claim(player: Player, chip: WorkConfig.Chip): boolean
		if chip.seat ~= true then
			return true
		end
		return (ctx.club.hold(player))
	end

	-- the deck's CROSSFADE off the zone: it is the deck's while the player works it, and the zone is gapless again after
	local function unfade(d: On)
		if d.fades and not d.wasHanded and playlists ~= nil then
			playlists.fade(d.zone, nil)
		end
	end

	local function stop(player: Player)
		local d = on[player]
		if d ~= nil then
			d.token += 1
			on[player] = nil
			unfade(d)
			if ctx.stopped ~= nil then
				ctx.stopped(player)
			end
		end
		ctx.club.release(player) -- a claim that never became a shift is given back too (no-op for anyone not holding it)
	end

	-- each seat chip's deck closed while the club says so; a player whose deck the club took back is sent off it
	local function syncClub()
		local open = ctx.club.open()
		for _, chip in W.Chips do
			if chip.seat == true then
				ctx.closed[chip.id] = not open
			end
		end
		for player, d in table.clone(on) do
			if d.seat and not ctx.club.holds(player) then
				ctx.out(player, D.RefusalWords[Refusal.Closed])
			end
		end
	end

	local function step()
		syncClub()
		local now = serverNow()
		for player, d in table.clone(on) do
			stepOne(player, d, now)
		end
	end

	local function view(player: Player): DeckView?
		local d = on[player]
		if d == nil or isHanded(d) then
			return nil -- a handed deck shows no DECKS panel: the DJ line's mixer is the player's
		end
		local track, startAt, length, paused = music(d.zone)
		local list: { string } = if playlists ~= nil then playlists.list(d.zone) or {} else {}
		local titles: { [string]: string } = {}
		for _, key in list do
			titles[key] = ctx.Kit.trackTitle(key)
		end
		local playing: DeckRules.Music = {
			track = track,
			title = if track ~= nil and ctx.Kit.Sound.Assets[track] ~= nil then ctx.Kit.trackTitle(track) else nil,
			start = startAt,
			length = length,
			paused = paused,
		}
		return DeckRules.view(d.deck, d.zone, playing, list, titles, serverNow(), D, nil)
	end

	local function pad(player: Player, d: On, value: unknown): (boolean, string?)
		if type(value) ~= "string" or table.find(D.Pads, value) == nil then
			return false, Refusal.Bad
		end
		local now = serverNow()
		if not DeckRules.pad(d.deck, value, now, D) then
			return false, Refusal.Busy
		end
		setSync(D.PadAttribute .. d.zone .. PAD_SEPARATOR .. value, now)
		if ctx.padFired ~= nil then
			ctx.padFired(player, d.zone, value, now)
		end
		return true, nil
	end

	local function hype(d: On): (boolean, string?)
		if DeckRules.zoneRefuses(false, d.booking, Verb.Hype, Verb.Hype) then
			return false, Refusal.Handed
		end
		local now = serverNow()
		if not DeckRules.hype(d.deck, now, D) then
			return false, Refusal.Busy
		end
		setSync(D.HypeAttribute .. d.zone, now)
		if d.seat then
			ctx.club.hype(now) -- ECLIPSE's clients shake through the club's own signal (ClubShake)
		end
		return true, nil
	end

	local function queue(d: On, list: Playlists, value: unknown): (boolean, string?)
		if type(value) ~= "string" then
			return false, Refusal.Bad
		end
		if d.deck.next == value then
			d.deck.next = nil
		elseif not DeckRules.queue(d.deck, value, list.list(d.zone) or {}) then
			return false, Refusal.NotListed
		end
		return true, nil
	end

	local function skip(player: Player, d: On, list: Playlists)
		d.token += 1 -- a planned pick gives way
		local key = d.deck.next
		if key ~= nil then
			d.deck.next = nil
			pick(player, d, key)
		else
			list.skip(d.zone)
		end
	end

	local function fade(d: On, list: Playlists, value: unknown): (boolean, string?)
		if not d.fades then
			return false, Refusal.NoFade
		elseif not DeckRules.setFade(d.deck, value, D.Fade) then
			return false, Refusal.Bad
		end
		list.fade(d.zone, d.deck.fade)
		return true, nil
	end

	local function request(player: Player, verb: string, value: unknown): (boolean, string?)
		local d = on[player]
		if d == nil then
			return false, Refusal.NotOn
		end
		local ok, reason: string? = true, nil
		if DeckRules.zoneRefuses(isHanded(d), d.booking, verb, Verb.Hype) then
			return false, Refusal.Handed
		elseif verb == Verb.Pad then
			ok, reason = pad(player, d, value)
		elseif verb == Verb.Hype then
			ok, reason = hype(d)
		elseif verb ~= Verb.Next and verb ~= Verb.Skip and verb ~= Verb.Fade then
			return false, Refusal.Bad
		elseif playlists == nil then
			ctx.say("nomusic", "DalbitWork.Decks: no DalbitSound.Playlists, so NEXT and SKIP are refused")
			return false, Refusal.NoMusic
		elseif verb == Verb.Fade then
			ok, reason = fade(d, playlists, value)
		elseif verb == Verb.Next then
			ok, reason = queue(d, playlists, value)
		else
			skip(player, d, playlists)
		end
		ctx.push(player)
		return ok, reason
	end

	local function hypeFor(player: Player): boolean
		local d = on[player]
		if d == nil then
			return false
		end
		local ok = hype(d)
		ctx.push(player)
		return ok
	end

	local function destroy()
		for _, d in on do
			unfade(d)
		end
		table.clear(on)
	end

	return {
		claim = claim,
		start = start,
		stop = stop,
		step = step,
		view = view,
		request = request,
		hype = hypeFor,
		destroy = destroy,
	}
end

return Decks
