--!strict
-- The STAFF panel's MUSIC sections (README section 15; phase 5q; the HUD spec's 04 Staff): one per staff zone (the
-- Panel's MusicZones and MusicLabels, Kit.Sound.Staff), its heading MUSIC and the zone's label with the state in force
-- on the right: the playing track's title in its own case, or PAUSED at full strength as the alert while the zone is
-- paused. Then SKIP and PAUSE as two card-footer halves (HudChips.pair; PAUSE reads RESUME, lit, while paused), then a
-- list box (HudTracks.list, 3 rows, track titles kept in their own case with HudText.Keep.Track) of the zone's list in
-- force (ReplicatedStorage.SoundSync's List_<zone>, its items replaced as it changes: the event mode swaps it), each
-- by its title (the Panel's TrackTitles), the playing one (Track_<zone>) selected with PLAYING, or PAUSED, on its right
-- and scrolled to when it changes (PanelLayout.music). Each asks the sky server on SkySync's Request for ("Music",
-- "<zone> <verb>"), a row ("Music", "<zone> Pick <key>"); the sky server hands it to the sound's playlists. A rule
-- stands between two zones' sections. SKIP lights for nothing.
--   PanelMusic.new(ui, parent, titles, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; titles: the Panel's TrackTitles Configuration (each track's title by
--     key); changed: the panel's refresh, called when SoundSync arrives, on each change of its attributes and after a
--     tap. Its connections are in ui.scope.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelMusic. Mirror of studio/sky/client/PanelMusic.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")

type SoundNamesApi = typeof(require(ReplicatedStorage.DalbitSound.SoundNames))

local PanelMusic = {}

local WORD_SEPARATOR = " " -- between the words of a music request, and of a zone's heading

-- a zone's section: its heading's state label, its PAUSE half, its list box, the list's keys in order, the playing
-- key last scrolled to, its pause
type Zone = {
	now: TextLabel,
	hold: PanelUi.Chip,
	list: PanelUi.List,
	keys: { string },
	shown: string?,
	paused: boolean,
}

-- the zone's section: its heading, SKIP and PAUSE, its list box
local function zoneOf(ui: PanelUi.Ui, parent: Instance, zone: string, label: string, ask: (...string) -> ()): Zone
	local v, footer = ui.values, ui.names.ChipKind.Footer
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Music .. WORD_SEPARATOR .. label, ui.hud.Keep.Track)
	local z: Zone
	local _, hold, pair = ui.hudChips.pair(box, {
		text = v.MusicSkip,
		kind = footer,
		onActivated = function()
			ask(zone, v.MusicSkip)
		end,
	}, {
		text = v.MusicPause,
		kind = footer,
		onActivated = function()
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
				ask(zone, v.MusicPick, key)
			end
		end,
	})
	ui.place(list.root)
	z = { now = now, hold = hold, list = list, keys = {}, shown = nil, paused = false }
	return z
end

function PanelMusic.new(ui: PanelUi.Ui, parent: Instance, titles: Instance, changed: () -> ()): PanelUi.Section
	local v, hud, tracks = ui.values, ui.hud, ui.hudTracks
	local zones = PanelUi.split(v.MusicZones)
	local labels = PanelUi.split(v.MusicLabels)
	local function ask(...: string)
		ui.ask(N.Request.Music, table.concat({ ... }, WORD_SEPARATOR))
		changed()
	end
	local rows: { [string]: Zone } = {}
	for i, zone in zones do
		if i > 1 then
			ui.rule(parent)
		end
		rows[zone] = zoneOf(ui, parent, zone, labels[i], ask)
	end
	-- each track's title by key (the Panel's TrackTitles, published once)
	local titleOf: { [string]: string } = {}
	for key, title in titles:GetAttributes() do
		if type(title) == "string" then
			titleOf[key] = title
		end
	end

	-- the playlists' names (ReplicatedStorage.DalbitSound.SoundNames): SoundSync and its per-zone attributes
	local sound = ReplicatedStorage:WaitForChild(N.Other.DalbitSound)
	local SoundNames = require(sound:WaitForChild(N.Other.SoundNames)) :: SoundNamesApi
	local LIST, TRACK, PAUSED = SoundNames.Prefix.List, SoundNames.Prefix.Track, SoundNames.Prefix.Paused
	local soundSync: Instance? = nil -- the playlists' state, once it is here

	-- the zone's list keys and its list box's items, from its list in force (none before SoundSync or while it has
	-- none)
	local function readKeys(zone: string)
		local z = rows[zone]
		local keys = if soundSync ~= nil then soundSync:GetAttribute(LIST .. zone) else nil
		z.keys = if type(keys) == "string" and keys ~= "" then string.split(keys, SoundNames.ListSeparator) else {}
		z.shown = nil
		tracks.items(
			z.list,
			PanelLayout.music(z.keys, titleOf, nil, false, PanelUi.WORDS, v.MusicPause, v.MusicResume).items
		)
	end

	task.spawn(function()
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

	-- each zone's playing row (scrolled to when it changes), its PAUSE half and its heading's state
	local function refresh()
		for zone, z in rows do
			z.paused = soundSync ~= nil and soundSync:GetAttribute(PAUSED .. zone) == true
			local track = if soundSync ~= nil then soundSync:GetAttribute(TRACK .. zone) else nil
			local view = PanelLayout.music(z.keys, titleOf, track, z.paused, PanelUi.WORDS, v.MusicPause, v.MusicResume)
			tracks.choose(z.list, view.selected, view.rowState)
			local playing = if type(track) == "string" then track else nil
			if view.selected ~= nil and playing ~= z.shown then
				tracks.scrollTo(z.list, view.selected)
			end
			z.shown = playing
			ui.hudChips.text(z.hold, view.hold)
			ui.hudChips.state(z.hold, if view.holdLit then ui.names.State.Lit else ui.names.State.Rest, ui.fade)
			local h = view.heading
			ui.state(z.now, if h.track then h.text else hud.upper(h.text), h.alert)
		end
	end
	return { refresh = refresh }
end

return table.freeze(PanelMusic)
