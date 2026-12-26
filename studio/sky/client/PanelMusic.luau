--!strict
-- The STAFF panel's MUSIC category (README section 15; phase 5q; brief 54 items 7 and 10): its pane holds the VENUE
-- chips, one per staff zone (the Panel's MusicZones and MusicLabels, Kit.Sound.Staff: HALL, HWA, ECLIPSE and the
-- stadium), opening on the zone of the show venue the staff member stands in, else the first, and under them the chosen
-- zone's controls: TRACKS with SKIP and PAUSE as action pills on its right (PanelControls.headed; PAUSE reads RESUME, lit,
-- while paused), then the zone's list in force (ReplicatedStorage.SoundSync's List_<zone>, its rows replaced as it
-- changes: the event mode swaps it) as list rows, each by its title in its own case (the Panel's TrackTitles,
-- HudText.Keep.Track), the playing one (Track_<zone>) chosen with PLAYING, or PAUSED, on its right. Each asks the sky
-- server on SkySync's Request for ("Music", "<zone> <verb>"), a row ("Music", "<zone> Pick <key>"); the sky server hands
-- it to the sound's playlists. SKIP lights for nothing. The rail shows how many zones play (PanelLayout.musicRail). A
-- press's outline pends (ui.pending, one per zone): SKIP's and a row's until Track_<zone> or Paused_<zone> changes,
-- PAUSE's until Paused_<zone> does; SKIP starts none where nothing would come back (no list, or one track playing
-- unpaused; PanelLayout.skipPends).
-- A zone handed to a player DJ's decks (SoundSync's Handed_<zone> true; DalbitSound.Playlists.hand): over its TRACKS
-- the zone shows PLAYER DJ ON with REMOVE DJ and REMOVE AND BAR as action pills, each asking for ("Dj", HallDj.Value's
-- Remove or Bar, zone and tenure), pending until the hand or tenure changes; SKIP, PAUSE and a row are refused there
-- (HallDj.refuses): nothing is sent and the refusal (PanelUi.WORDS.DjRefused) stands on one line in the Disabled role
-- under TRACKS until the zone is handed back. Both rows are built at the start and shown or hidden.
--   PanelMusic.new(ui, page, titles, changed, here) -> PanelUi.Section
--     ui: PanelUi's kit; page: the category's page in the pane; titles: the Panel's TrackTitles Configuration (each
--     track's title by key); changed: the panel's refresh, called when SoundSync arrives, on each change of its
--     attributes and after a tap (its connections and its wait for SoundSync in ui.scope); here: the music zone the
--     staff member stands in (nil outside every show venue), for the chip the pane opens on.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelMusic. Mirror of studio/sky/client/PanelMusic.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PanelControls = require("./PanelControls")
local PendingRules = require("./PendingRules")
local HallDj = require("./HallDj")

type SoundNamesApi = typeof(require(ReplicatedStorage.DalbitSound.SoundNames))

local PanelMusic = {}

local WORD_SEPARATOR = " " -- between the words of a music request

-- what a zone's presses wait on, each read by the zone: the playing track and pause, the pause alone, and the hand-over
type Reads = {
	play: (zone: string) -> string,
	paused: (zone: string) -> string,
	handed: (zone: string) -> string,
}

-- a zone's controls: its frame (shown while chosen), its SKIP and PAUSE pills, its rows, the list's keys in order, its
-- playing key and its pause; the player DJ's row (shown while handed), the refusal line, and whether it is handed
type Zone = {
	box: Frame,
	skip: PanelUi.Chip,
	hold: PanelUi.Chip,
	list: PanelControls.List,
	keys: { string },
	track: unknown,
	paused: boolean,
	dj: Frame,
	refusal: TextLabel,
	handed: boolean,
	tenure: number?,
}

-- the refusal line under TRACKS, hidden until a refused press
local function refusalOf(ui: PanelUi.Ui, box: Frame): TextLabel
	local line = ui.label(box, PanelUi.WORDS.DjRefused, UDim2.new(1, 0, 0, ui.values.LabelHeight), N.Role.Disabled)
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.TextTruncate = Enum.TextTruncate.AtEnd
	line.LayoutOrder = ui.nextOrder()
	line.Visible = false
	return line
end

-- the player DJ's row: PLAYER DJ ON with REMOVE DJ and REMOVE AND BAR, each asking the sky server to remove the DJ
local function djOf(
	ui: PanelUi.Ui,
	box: Frame,
	zone: string,
	changed: () -> (),
	reads: Reads,
	displayed: () -> number?
): Frame
	local W = PanelUi.WORDS
	local dj = PanelControls.group(ui, box)
	dj.Visible = false
	local pills: { PanelUi.Chip }
	pills = PanelControls.headed(ui, dj, W.PlayerDj, { W.RemoveDj, W.RemoveBar }, function(index: number)
		local packet = HallDj.encode(if index == 1 then HallDj.Value.Remove else HallDj.Value.Bar, zone, displayed())
		if packet == nil or not box.Visible then
			return
		end
		ui.pending.chip(dj, pills[index], function(): string
			return reads.handed(zone)
		end)
		ui.ask(N.Request.Dj, packet)
		changed()
	end)
	return dj
end

-- the zone's controls: the player DJ's row, TRACKS with SKIP and PAUSE, the refusal line, its rows
local function zoneOf(
	ui: PanelUi.Ui,
	page: Frame,
	zone: string,
	ask: (...string) -> (),
	reads: Reads,
	changed: () -> ()
): Zone
	local v, W = ui.values, PanelUi.WORDS
	local box = PanelControls.group(ui, page)
	box.Visible = false
	local function readPlay(): string
		return reads.play(zone)
	end
	local z: Zone
	-- a press refused while a player DJ has the zone: nothing sent, the refusal shown
	local function refused(): boolean
		if HallDj.refuses(z.handed) then
			z.refusal.Visible = true
			return true
		end
		return false
	end
	local dj = djOf(ui, box, zone, changed, reads, function()
		return z.tenure
	end)
	local pills = PanelControls.headed(ui, box, W.Tracks, { v.MusicSkip, v.MusicPause }, function(index: number)
		if refused() then
			return
		elseif index == 1 then
			if PanelLayout.skipPends(z.keys, z.track, z.paused) then
				ui.pending.chip(box, z.skip, readPlay)
			end
			ask(zone, v.MusicSkip)
		else
			ui.pending.chip(box, z.hold, function(): string
				return reads.paused(zone)
			end)
			ask(zone, if z.paused then v.MusicResume else v.MusicPause)
		end
	end, { {}, { v.MusicResume } })
	local refusal = refusalOf(ui, box)
	local list: PanelControls.List
	list = PanelControls.list(ui, box, {
		tags = { W.Playing, W.Paused },
		keep = ui.hud.Keep.Track,
		onSelect = function(index: number)
			local key = z.keys[index]
			local row = list.rows[index]
			if key ~= nil and row ~= nil and not refused() then
				ui.pending.row(box, row.row.button, readPlay)
				ask(zone, v.MusicPick, key)
			end
		end,
	})
	z = {
		box = box,
		skip = pills[1],
		hold = pills[2],
		list = list,
		keys = {},
		track = nil,
		paused = false,
		dj = dj,
		refusal = refusal,
		handed = false,
		tenure = nil,
	}
	return z
end

function PanelMusic.new(
	ui: PanelUi.Ui,
	page: Frame,
	titles: Instance,
	changed: () -> (),
	here: () -> string?
): PanelUi.Section
	local v, W = ui.values, PanelUi.WORDS
	local zones, labels = PanelUi.split(v.MusicZones), PanelUi.split(v.MusicLabels)
	local function ask(...: string)
		ui.ask(N.Request.Music, table.concat({ ... }, WORD_SEPARATOR))
		changed()
	end
	-- the playlists' names (ReplicatedStorage.DalbitSound.SoundNames): SoundSync and its per-zone attributes
	local sound = ReplicatedStorage:WaitForChild(N.Other.DalbitSound)
	local SoundNames = require(sound:WaitForChild(N.Other.SoundNames)) :: SoundNamesApi
	local LIST, TRACK, PAUSED = SoundNames.Prefix.List, SoundNames.Prefix.Track, SoundNames.Prefix.Paused
	local HANDED = SoundNames.Prefix.Handed
	local soundSync: Instance? = nil -- the playlists' state, once it is here
	local function soundAttr(name: string): unknown
		return if soundSync ~= nil then soundSync:GetAttribute(name) else nil
	end
	local reads: Reads = {
		play = function(zone: string): string
			return PendingRules.token(soundAttr(TRACK .. zone), soundAttr(PAUSED .. zone))
		end,
		paused = function(zone: string): string
			return PendingRules.token(soundAttr(PAUSED .. zone))
		end,
		handed = function(zone: string): string
			return PendingRules.token(soundAttr(HANDED .. zone), soundAttr(HallDj.TenurePrefix .. zone))
		end,
	}
	local rows: { [string]: Zone } = {}
	local choice = PanelControls.choice(ui, page, labels, function(index: number)
		for i, zone in zones do
			rows[zone].box.Visible = i == index
		end
		changed()
	end)
	for _, zone in zones do
		rows[zone] = zoneOf(ui, page, zone, ask, reads, changed)
	end
	-- each track's title by key (the Panel's TrackTitles, published once)
	local titleOf: { [string]: string } = {}
	for key, title in titles:GetAttributes() do
		if type(title) == "string" then
			titleOf[key] = title
		end
	end

	-- the zone's list keys and its rows, from its list in force (none before SoundSync or while it has none)
	local function readKeys(zone: string)
		local z = rows[zone]
		local keys = soundAttr(LIST .. zone)
		z.keys = if type(keys) == "string" and keys ~= "" then string.split(keys, SoundNames.ListSeparator) else {}
		local view = PanelLayout.music(z.keys, titleOf, nil, false, W, v.MusicPause, v.MusicResume)
		PanelControls.items(ui, z.list, view.items)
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

	return {
		-- each zone's chosen row, its PAUSE pill, and its player DJ's row while handed (a refusal shown until handed back)
		refresh = function()
			for zone, z in rows do
				z.handed = soundAttr(HANDED .. zone) == true
				local tenure = soundAttr(HallDj.TenurePrefix .. zone)
				z.tenure = if z.handed and type(tenure) == "number" then tenure else nil
				z.dj.Visible = z.tenure ~= nil
				if not z.handed then
					z.refusal.Visible = false
				end
				z.paused = soundAttr(PAUSED .. zone) == true
				z.track = soundAttr(TRACK .. zone)
				local view = PanelLayout.music(z.keys, titleOf, z.track, z.paused, W, v.MusicPause, v.MusicResume)
				PanelControls.choose(ui, z.list, view.selected, view.rowState)
				ui.hudChips.text(z.hold, view.hold)
				PanelControls.action(ui, z.hold, view.holdLit)
			end
		end,
		rail = function(): string
			local states: { PanelLayout.MusicZone } = {}
			for _, z in rows do
				table.insert(states, { playing = type(z.track) == "string", paused = z.paused })
			end
			return PanelLayout.musicRail(states, W)
		end,
		opened = function()
			choice.choose(PanelLayout.venueStart(zones, here()))
		end,
	}
end

return table.freeze(PanelMusic)
