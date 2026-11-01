--!strict
-- The staff's sky panel (phase 5d; docs/detail-notes/5d/time-of-day.md sections 7 and 9): a disc that opens a
-- panel of chips cueing the sky, the rain and the staff tools, shown only while the local player's staff attribute
-- (Kit.Atmosphere.Staff.attribute, the Panel's StaffAttribute) is true, which ServerScriptService.DalbitSky.Sky sets for
-- the place's owner and the members of the staff community. Nothing is built for anyone else. The server checks every
-- request again; this panel only asks.
-- This script is the panel's wiring. It waits for staff, reads SkySync's Panel Configuration (Kit.Atmosphere.Panel
-- with the staff tools', the dance HUD's spacing and the EventNights lock's) and the house UI kit
-- (ReplicatedStorage.DalbitDisplay, Kit.Display), sizes the content to its widest chip set (PanelWidth), makes the
-- drawing kit (PanelUi) and the frame (PanelFrame: the disc, the panel, its heading and the scrolling list), then the
-- sections in order with an edge line between each: TIME (PanelTime), RAIN (PanelRain), DRONES (PanelDrones), a MUSIC
-- section per staff zone (PanelMusic), CROWD (PanelCrowd), LIGHTS (PanelLights: ECLIPSE's LIGHTS cues, the club's
-- names from ReplicatedStorage.DalbitClub), BANNER (PanelBanner), VISIT (PanelVisit) and TELEPORT with the teleport's
-- fade (PanelTeleport). Each chip fires SkySync's RemoteEvent Request (the Panel's Remote,
-- Kit.Atmosphere.Staff.remote) with (request, value); each section's module names its requests.
-- Every section's lit chips and heading states follow the state, never the tap: any change one section watches calls
-- the panel's refresh, which refreshes every section and the disc. This script owns Request's one client connection
-- and hands the server's ("VisitAnswer", text) to VISIT and ("Fade", way) to TELEPORT. Every word is English
-- (docs/ops/rules.md, "Screen UI") and goes through ReplicatedStorage.DalbitPlayer.HudText.
-- The one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it; it fades in
-- over the Panel's FadeTime. The GUI is shown while the player is staff and closed if they stop being; everything the
-- panel makes is in the drawing kit's scope, cleaned when this script goes.
-- The GUI is built in code (ResetOnSpawn false). Mirror of studio/sky/client/SkyPanel.client.luau in the project folder;
-- Rojo maps it to ReplicatedStorage.DalbitSky.SkyPanel (a Script, RunContext Client).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelWidth = require("./PanelWidth")
local PanelFrame = require("./PanelFrame")
local PanelTime = require("./PanelTime")
local PanelRain = require("./PanelRain")
local PanelDrones = require("./PanelDrones")
local PanelMusic = require("./PanelMusic")
local PanelCrowd = require("./PanelCrowd")
local PanelLights = require("./PanelLights")
local PanelBanner = require("./PanelBanner")
local PanelVisit = require("./PanelVisit")
local PanelTeleport = require("./PanelTeleport")
local O, R = N.Other, N.Request

local player = Players.LocalPlayer :: Player
local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local panelCfg = sync:WaitForChild(N.Inst.Panel)
local P = panelCfg:GetAttributes() :: PanelUi.PanelValues
local STAFF = P.StaffAttribute

-- nothing until this player is staff
while player:GetAttribute(STAFF) ~= true do
	player:GetAttributeChangedSignal(STAFF):Wait()
end

local K = ReplicatedStorage:WaitForChild(O.DalbitDisplay):GetAttributes() :: PanelUi.Look
local remote = sync:WaitForChild(P.Remote) :: RemoteEvent
local titles = panelCfg:WaitForChild(N.Inst.TrackTitles) -- each track's pick chip label, by key
local playerFolder = ReplicatedStorage:WaitForChild(O.DalbitPlayer)
local HudText = require(playerFolder:WaitForChild(O.HudText)) :: PanelUi.HudTextApi
local EdgeSlot = require(playerFolder:WaitForChild(O.EdgeSlot)) :: PanelFrame.EdgeSlotApi
local club = PanelLights.club(ReplicatedStorage:WaitForChild(O.DalbitClub))

-- Each chip set and its columns: the jumps, the teleports, the visits and the LIGHTS cues KeyColumns to a row; the
-- other sky cues one row, as the rain cues and the crowd row; a music zone's SKIP and PAUSE two to a row; its tracks, SEND and the lock's
-- reason one; DRONES' START one.
local function chipSets(): { PanelWidth.ChipSet }
	local W = PanelUi.WORDS
	local keyCols = P.KeyColumns
	local cues, rainCues, crowd = PanelUi.split(P.Cues), PanelUi.split(P.RainCues), PanelCrowd.segments(P)
	local titleList: { string } = {}
	for _, title in titles:GetAttributes() do
		table.insert(titleList, tostring(title))
	end
	return {
		{ labels = PanelUi.split(P.Keys), columns = keyCols },
		{ labels = cues, columns = #cues },
		{ labels = rainCues, columns = #rainCues },
		{ labels = PanelUi.split(P.TeleportLabels), columns = keyCols },
		{ labels = PanelUi.split(P.VisitLabels), columns = keyCols },
		{ labels = PanelLights.labels(club), columns = keyCols },
		{ labels = { P.MusicSkip, P.MusicPause, P.MusicResume }, columns = 2 },
		{ labels = titleList, columns = 1 },
		{ labels = crowd, columns = #crowd },
		{ labels = { W.Send, P.LockReason }, columns = 1 },
		{ labels = { W.Start }, columns = 1 },
	}
end
local contentW = PanelWidth.content(chipSets(), function(text: string): number
	return HudText.width(text, N.Size.Chip)
end, P.ChipPaddingX, P.Unit, P.RowGap)

local ui = PanelUi.new(P, K, HudText, remote, contentW)
local frame = PanelFrame.new(ui, player, EdgeSlot)
local list = frame.list

-- every section, in the panel's order; refresh lights each from the state in force, then the disc
local sections: { PanelUi.Section } = {}
local function refresh()
	for _, section in sections do
		section.refresh()
	end
	frame.refreshDisc()
end
local function add<T>(section: T & PanelUi.Section, last: boolean?): T
	table.insert(sections, section)
	if last ~= true then
		ui.rule(list)
	end
	return section
end
add(PanelTime.new(ui, list, sync, refresh))
add(PanelRain.new(ui, list, sync, refresh))
add(PanelDrones.new(ui, list, sync, refresh))
add(PanelMusic.new(ui, list, titles, refresh))
add(PanelCrowd.new(ui, list, sync, refresh))
add(PanelLights.new(ui, list, club, refresh))
add(PanelBanner.new(ui, list))
local visit = add(PanelVisit.new(ui, list, refresh))
local teleport = add(PanelTeleport.new(ui, list, frame.gui), true)

-- the server's answers on Request: a VISIT press's answer and the teleport's fade
ui.scope:add(remote.OnClientEvent:Connect(function(verb: unknown, value: unknown)
	if type(value) ~= "string" then
		return
	elseif verb == R.VisitAnswer then
		visit.answer(value)
	elseif verb == R.Fade then
		teleport.fade(value)
	end
end))

local panel = frame.panel
local function showPanel(show: boolean)
	if show then
		panel.GroupTransparency = 1
		panel.Visible = true
		ui.tween(panel, { GroupTransparency = 0 })
	else
		panel.Visible = false
	end
	refresh()
end
-- the one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it
local edge = EdgeSlot.panel(player, K.EdgeOpenAttribute, K.EdgePresence, P.EdgeName, showPanel)
for _, c in edge.connections do
	ui.scope:add(c)
end
ui.scope:add(frame.toggle.Activated:Connect(edge.toggle))

-- Presence -------------------------------------------------------------------------------------

frame.rescale()
if workspace.CurrentCamera ~= nil then
	ui.scope:add(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(frame.rescale))
end
-- shown while this player is staff; closed if they stop being
local function present()
	frame.gui.Enabled = player:GetAttribute(STAFF) == true
	if not frame.gui.Enabled then
		edge.close()
	end
end
ui.scope:add(player:GetAttributeChangedSignal(STAFF):Connect(present))
present()
refresh()

-- everything the panel made (its connections, threads, chips and GUIs) ends with this script
ui.scope:add(script.Destroying:Connect(function()
	ui.scope:clean()
end))
