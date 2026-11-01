--!strict
-- The STAFF panel's MUSIC sections (README section 15; phase 5q): one per staff zone (the Panel's MusicZones and
-- MusicLabels, Kit.Sound.Staff), its heading MUSIC and the zone's label with PAUSED on the right while it is paused;
-- SKIP and PAUSE (RESUME while paused, lit) in one row; then a chip per track of the zone's list in force
-- (ReplicatedStorage.SoundSync's List_<zone>, rebuilt as it changes: the event mode swaps it), one to a row, labelled by
-- its title (the Panel's TrackTitles, in its own case), the playing one (Track_<zone>) lit. Each asks the sky server on
-- SkySync's Request for ("Music", "<zone> <verb>"), a pick ("Music", "<zone> Pick <key>"); the sky server hands it to
-- the sound's playlists. An edge line stands between two zones' sections. SKIP lights for nothing.
--   PanelMusic.new(ui, parent, titles, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; titles: the Panel's TrackTitles Configuration (each track's title by
--     key); changed: the panel's refresh, called when SoundSync arrives and on each change of its attributes. Its
--     connections, and each zone's pick chips (a scope per zone, cleaned at each rebuild), are in ui.scope.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelMusic. Mirror of studio/sky/client/PanelMusic.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelWidth = require("./PanelWidth")

type SoundNamesApi = typeof(require(ReplicatedStorage.DalbitSound.SoundNames))

local PanelMusic = {}

local WORD_SEPARATOR = " " -- between the words of a music request, and of a zone's heading
local HOLD_ORDER = 1 -- PAUSE after SKIP in their row

-- a zone's section: its heading's state label, its PAUSE chip, its pick chips' box and scope, the picks by key
type Zone = {
	now: TextLabel,
	hold: PanelUi.Chip,
	pickBox: Frame,
	pickScope: PanelUi.Scope,
	picks: { [string]: PanelUi.Chip },
	paused: boolean,
}

-- the zone's section: its heading, SKIP and PAUSE
local function zoneOf(ui: PanelUi.Ui, parent: Instance, zone: string, label: string, ask: (...string) -> ()): Zone
	local v = ui.values
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Music .. WORD_SEPARATOR .. label, "") :: TextLabel
	local line = ui.chipRow(box)
	local cellW = PanelWidth.cell(ui.contentW, 2, v.RowGap)
	local skip = ui.pill(line, v.MusicSkip)
	skip.Size = UDim2.fromOffset(cellW, v.ChipHeight)
	ui.scope:add(skip.Activated:Connect(function()
		ask(zone, v.MusicSkip)
	end))
	local hold, holdRing = ui.pill(line, v.MusicPause)
	hold.Size = UDim2.fromOffset(cellW, v.ChipHeight)
	hold.LayoutOrder = HOLD_ORDER
	local z: Zone = {
		now = now,
		hold = { button = hold, stroke = holdRing },
		pickBox = ui.section(box),
		pickScope = ui.subscope(),
		picks = {},
		paused = false,
	}
	ui.scope:add(hold.Activated:Connect(function()
		ask(zone, if z.paused then v.MusicResume else v.MusicPause)
	end))
	return z
end

function PanelMusic.new(ui: PanelUi.Ui, parent: Instance, titles: Instance, changed: () -> ()): PanelUi.Section
	local v, hud = ui.values, ui.hud
	local zones = PanelUi.split(v.MusicZones)
	local labels = PanelUi.split(v.MusicLabels)
	local function ask(...: string)
		ui.ask(N.Request.Music, table.concat({ ... }, WORD_SEPARATOR))
	end
	local rows: { [string]: Zone } = {}
	for i, zone in zones do
		if i > 1 then
			ui.rule(parent)
		end
		rows[zone] = zoneOf(ui, parent, zone, labels[i], ask)
	end

	-- the playlists' names (ReplicatedStorage.DalbitSound.SoundNames): SoundSync and its per-zone attributes
	local sound = ReplicatedStorage:WaitForChild(N.Other.DalbitSound)
	local SoundNames = require(sound:WaitForChild(N.Other.SoundNames)) :: SoundNamesApi
	local LIST, TRACK, PAUSED = SoundNames.Prefix.List, SoundNames.Prefix.Track, SoundNames.Prefix.Paused
	local soundSync: Instance? = nil -- the playlists' state, once it is here

	-- the zone's pick chips, from its list in force
	local function buildPicks(zone: string)
		local z = rows[zone]
		z.pickScope:clean()
		z.picks = {}
		local keys = if soundSync ~= nil then soundSync:GetAttribute(LIST .. zone) else nil
		if type(keys) ~= "string" or keys == "" then
			return -- no list in force for this zone (yet): no pick chips
		end
		for _, key in string.split(keys, SoundNames.ListSeparator) do
			local line = z.pickScope:add(ui.chipRow(z.pickBox))
			local title = titles:GetAttribute(key)
			-- a track's title, in its own case
			local b, ring = ui.pill(line, if type(title) == "string" then title else key, hud.Keep.Track)
			b.Size = UDim2.fromOffset(ui.contentW, v.ChipHeight)
			z.pickScope:add(b.Activated:Connect(function()
				ask(zone, v.MusicPick, key)
			end))
			z.picks[key] = { button = b, stroke = ring }
		end
	end

	task.spawn(function()
		local found = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync)
		soundSync = found
		for _, zone in zones do
			buildPicks(zone)
		end
		ui.scope:add(found.AttributeChanged:Connect(function(name: string)
			for _, zone in zones do
				if name == LIST .. zone then
					buildPicks(zone)
				end
			end
			changed()
		end))
		changed()
	end)

	-- PAUSED and RESUME while a zone is paused, the playing track's pick lit
	local function refresh()
		for zone, z in rows do
			z.paused = soundSync ~= nil and soundSync:GetAttribute(PAUSED .. zone) == true
			local track = if soundSync ~= nil then soundSync:GetAttribute(TRACK .. zone) else nil
			hud.text(z.now, if z.paused then PanelUi.WORDS.Paused else "")
			hud.text(z.hold.button, if z.paused then v.MusicResume else v.MusicPause)
			ui.pillState(z.hold, z.paused)
			for key, chip in z.picks do
				ui.pillState(chip, key == track)
			end
		end
	end
	return { refresh = refresh }
end

return table.freeze(PanelMusic)
