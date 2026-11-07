--!strict
-- The STAFF panel's MUSIC sections (README section 15; phase 5q; the HUD spec's 04 Staff): one per staff zone (the
-- Panel's MusicZones and MusicLabels, Kit.Sound.Staff), its heading MUSIC and the zone's label with the state in force
-- on the right: the playing track's title in its own case, or PAUSED at full strength as the alert while the zone is
-- paused. Then SKIP and PAUSE as two card-footer halves (HudChips.pair; PAUSE reads RESUME, lit, while paused), then a
-- list box (HudTracks.list, 3 rows, track titles kept in their own case with HudText.Keep.Track) of the zone's list in
-- force (ReplicatedStorage.SoundSync's List_<zone>, its items replaced as it changes: the event mode swaps it), each
-- by its title (the Panel's TrackTitles), the playing one (Track_<zone>) selected with PLAYING, or PAUSED, on its right
-- and scrolled into view when it changes (a new track or new items; PanelLayout.scrollNow), never on another refresh,
-- so a list being scrolled stays put (PanelLayout.music; PanelLayout.keepInView: a scroll that leaves it in the box
-- stays, else the box scrolls the least that brings it in; before the box is laid out HudTracks.scrollTo places it
-- the same way). Each asks the sky server on SkySync's Request for ("Music", "<zone> <verb>"), a row ("Music",
-- "<zone> Pick <key>"); the sky server hands it to the sound's playlists. A rule stands between two zones' sections.
-- SKIP lights for nothing. A press's outline pends (ui.pending, one per zone): SKIP's and a row's until Track_<zone> or
-- Paused_<zone> changes, PAUSE's until Paused_<zone> does; SKIP starts none where nothing would come back (no list, or
-- one track playing unpaused; PanelLayout.skipPends). Each show venue's CROWD row (PanelVenueCrowd, made by venues.build) stands right after its
-- music zone's section, a rule between, and a venue whose zone has no section here (its zone not yet a staff zone)
-- after the last one, with a warning (PanelLayout.musicSlots).
--   PanelMusic.new(ui, parent, titles, changed, venues) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; titles: the Panel's TrackTitles Configuration (each track's title by
--     key); changed: the panel's refresh, called when SoundSync arrives, on each change of its attributes and after a
--     tap. Its connections and its wait for SoundSync are in ui.scope. venues: the show venues' music zones in
--     Kit.ShowCrowd.Venues' order and the maker of a venue's row by its index; the section's refresh refreshes the
--     rows too.
-- Types: Venues.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelMusic. Mirror of studio/sky/client/PanelMusic.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PendingRules = require("./PendingRules")

type SoundNamesApi = typeof(require(ReplicatedStorage.DalbitSound.SoundNames))

local PanelMusic = {}

-- the show venues' CROWD rows: their music zones, in order, and the maker of the row of the venue at an index
export type Venues = { zones: { string }, build: (index: number) -> PanelUi.Section }

local WORD_SEPARATOR = " " -- between the words of a music request, and of a zone's heading

-- what a zone's presses wait on, each read by the zone: the playing track and pause, and the pause alone
type Reads = { play: (zone: string) -> string, paused: (zone: string) -> string }

-- a zone's section: its heading's state label, its SKIP and PAUSE halves, its list box, the list's keys in order, its
-- playing key and its pause
type Zone = {
	now: TextLabel,
	skip: PanelUi.Chip,
	hold: PanelUi.Chip,
	list: PanelUi.List,
	keys: { string },
	track: unknown,
	paused: boolean,
	scrolled: number?, -- the row last scrolled into view (nil after the items change)
}

-- the zone's section: its heading, SKIP and PAUSE, its list box
local function zoneOf(
	ui: PanelUi.Ui,
	parent: Instance,
	zone: string,
	label: string,
	ask: (...string) -> (),
	reads: Reads
): Zone
	local v = ui.values
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Music .. WORD_SEPARATOR .. label, ui.hud.Keep.Track)
	local function readPlay(): string
		return reads.play(zone)
	end
	local function readPaused(): string
		return reads.paused(zone)
	end
	local z: Zone
	-- HudChips.pair's halves are Footer chips
	local skip, hold, pair = ui.hudChips.pair(box, {
		text = v.MusicSkip,
		onActivated = function()
			if PanelLayout.skipPends(z.keys, z.track, z.paused) then
				ui.pending.chip(box, z.skip, readPlay)
			end
			ask(zone, v.MusicSkip)
		end,
	}, {
		text = v.MusicPause,
		onActivated = function()
			ui.pending.chip(box, z.hold, readPaused)
			ask(zone, if z.paused then v.MusicResume else v.MusicPause)
		end,
	})
	ui.place(pair)
	local list = ui.hudTracks.list(box, {
		items = {},
		keep = ui.hud.Keep.Track,
		onSelect = function(index: number)
			local key = z.keys[index]
			if key ~= nil then
				ui.pending.option(box, z.list, index, readPlay)
				ask(zone, v.MusicPick, key)
			end
		end,
	})
	ui.place(list.root)
	z = { now = now, skip = skip, hold = hold, list = list, keys = {}, track = nil, paused = false, scrolled = nil }
	return z
end

-- each zone's section and each venue's row, in PanelLayout.musicSlots' order with a rule between
local function slotsOf(
	ui: PanelUi.Ui,
	parent: Instance,
	venues: Venues,
	ask: (...string) -> (),
	reads: Reads
): ({ [string]: Zone }, { PanelUi.Section })
	local v = ui.values
	local zones, labels = PanelUi.split(v.MusicZones), PanelUi.split(v.MusicLabels)
	local rows: { [string]: Zone }, crowds: { PanelUi.Section } = {}, {}
	for i, slot in PanelLayout.musicSlots(zones, venues.zones) do
		if i > 1 then
			ui.rule(parent)
		end
		local zone, venue = slot.zone, slot.venue
		if zone ~= nil then
			rows[zone] = zoneOf(ui, parent, zone, labels[table.find(zones, zone) :: number], ask, reads)
		elseif venue ~= nil then
			if not slot.placed then
				warn(
					"PanelMusic: no MUSIC section for "
						.. venues.zones[venue]
						.. "; its CROWD row stands after the last"
				)
			end
			table.insert(crowds, venues.build(venue))
		end
	end
	return rows, crowds
end

function PanelMusic.new(
	ui: PanelUi.Ui,
	parent: Instance,
	titles: Instance,
	changed: () -> (),
	venues: Venues
): PanelUi.Section
	local v, hud, tracks = ui.values, ui.hud, ui.hudTracks
	local zones = PanelUi.split(v.MusicZones)
	local function ask(...: string)
		ui.ask(N.Request.Music, table.concat({ ... }, WORD_SEPARATOR))
		changed()
	end
	-- the playlists' names (ReplicatedStorage.DalbitSound.SoundNames): SoundSync and its per-zone attributes
	local sound = ReplicatedStorage:WaitForChild(N.Other.DalbitSound)
	local SoundNames = require(sound:WaitForChild(N.Other.SoundNames)) :: SoundNamesApi
	local LIST, TRACK, PAUSED = SoundNames.Prefix.List, SoundNames.Prefix.Track, SoundNames.Prefix.Paused
	local soundSync: Instance? = nil -- the playlists' state, once it is here
	local function soundAttr(name: string): unknown
		return if soundSync ~= nil then soundSync:GetAttribute(name) else nil
	end
	local rows, crowds = slotsOf(ui, parent, venues, ask, {
		play = function(zone: string): string
			return PendingRules.token(soundAttr(TRACK .. zone), soundAttr(PAUSED .. zone))
		end,
		paused = function(zone: string): string
			return PendingRules.token(soundAttr(PAUSED .. zone))
		end,
	})
	-- each track's title by key (the Panel's TrackTitles, published once)
	local titleOf: { [string]: string } = {}
	for key, title in titles:GetAttributes() do
		if type(title) == "string" then
			titleOf[key] = title
		end
	end

	-- the zone's list keys and its list box's items, from its list in force (none before SoundSync or while it has
	-- none)
	local function readKeys(zone: string)
		local z = rows[zone]
		local keys = if soundSync ~= nil then soundSync:GetAttribute(LIST .. zone) else nil
		z.keys = if type(keys) == "string" and keys ~= "" then string.split(keys, SoundNames.ListSeparator) else {}
		z.scrolled = nil
		tracks.items(
			z.list,
			PanelLayout.music(z.keys, titleOf, nil, false, PanelUi.WORDS, v.MusicPause, v.MusicResume).items
		)
	end

	ui.spawn(function()
		local found = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync)
		soundSync = found
		for _, zone in zones do
			readKeys(zone)
		end
		ui.scope:add(found.AttributeChanged:Connect(function(name: string)
			for _, zone in zones do
				if name == LIST .. zone then
					readKeys(zone)
				end
			end
			changed()
		end))
		changed()
	end)

	-- the zone's current (playing or paused) row kept in view: the box's scroll stays while the row stands in it, else it
	-- scrolls the least that brings the row in; before the box is laid out (no scroll range yet) HudTracks places it
	local function keepInView(z: Zone, index: number)
		local s = z.list.scroller
		local span = s.AbsoluteCanvasSize.Y - s.AbsoluteWindowSize.Y
		if span <= 0 then
			tracks.scrollTo(z.list, index)
			return
		end
		local y = PanelLayout.keepInView(index, z.list.rows, #z.list.items, s.CanvasPosition.Y, span)
		if y ~= nil then
			s.CanvasPosition = Vector2.new(0, y)
		end
	end

	-- each zone's current row (kept in view), its PAUSE half and its heading's state
	local function refresh()
		for zone, z in rows do
			z.paused = soundSync ~= nil and soundSync:GetAttribute(PAUSED .. zone) == true
			local track = if soundSync ~= nil then soundSync:GetAttribute(TRACK .. zone) else nil
			z.track = track
			local view = PanelLayout.music(z.keys, titleOf, track, z.paused, PanelUi.WORDS, v.MusicPause, v.MusicResume)
			tracks.choose(z.list, view.selected, view.rowState)
			local selected = view.selected
			if selected ~= nil and PanelLayout.scrollNow(z.scrolled, selected) then
				keepInView(z, selected)
			end
			z.scrolled = selected
			ui.hudChips.text(z.hold, view.hold)
			ui.hudChips.state(z.hold, if view.holdLit then ui.names.State.Lit else ui.names.State.Rest, ui.fade)
			local h = view.heading
			ui.state(z.now, if h.track then h.text else hud.upper(h.text), h.alert)
		end
		for _, crowd in crowds do
			crowd.refresh()
		end
	end
	return { refresh = refresh }
end

return table.freeze(PanelMusic)
