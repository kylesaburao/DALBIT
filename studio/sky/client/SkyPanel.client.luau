--!strict
-- The staff's sky panel (phase 5d; docs/detail-notes/5d/time-of-day.md sections 7 and 9; the HUD spec's 04 Staff,
-- docs/ui-spec/moonlight-hud/docs/panels/04-staff.md): a disc that opens a panel cueing the sky, the rain and the
-- staff tools, shown only while the local player's staff attribute (Kit.Atmosphere.Staff.attribute, the Panel's
-- StaffAttribute) is true, which ServerScriptService.DalbitSky.Sky sets for the place's owner and the members of the
-- staff community. Nothing is built for anyone else. The server checks every request again; this panel only asks.
-- This script is the panel's wiring. It waits for staff, reads SkySync's Panel Configuration (Kit.Atmosphere.Panel with
-- the staff tools', the dance HUD's spacing and the EventNights lock's) and the house UI kit
-- (ReplicatedStorage.DalbitDisplay, Kit.Display), requires the shared HUD components (ReplicatedStorage.DalbitPlayer's
-- HudNames, HudChips, HudTracks, HudInputs, HudLines and HudLayout, and EdgeSlot, EdgeDisc and HudIcons for the disc, by
-- SkyNames.Other's names), takes the content width from the Panel's fixed Width (PanelLayout.contentWidth), makes the
-- kit (PanelUi) and the frame (PanelFrame: the disc, the panel, its heading STAFF and the scrolling list), the build
-- version at the heading row's right end (PanelVersion, from this script's folder's BuildVersion value), then the
-- sections in PanelLayout.ORDER with a rule between each: TIME (PanelTime), RAIN (PanelRain), DRONES (PanelDrones), a
-- MUSIC section per staff zone (PanelMusic), each show venue's CROWD row (PanelVenueCrowd, Kit.ShowCrowd) right after its
-- zone's MUSIC section, CROWD (PanelCrowd), LIGHTS (PanelLights: ECLIPSE's LIGHTS cues, the club's
-- names from ReplicatedStorage.DalbitClub), LASERS (PanelLasers: the laser shape force at FAN, GROUP or VENUE level; out of PanelLayout.ORDER until the laser engine reads it),
-- BANNER (PanelBanner), VISIT (PanelVisit) and TELEPORT with the teleport's
-- fade (PanelTeleport). Each control fires SkySync's RemoteEvent Request (the Panel's Remote,
-- Kit.Atmosphere.Staff.remote) with (request, value); each section's module names its requests.
-- Every section's selections and heading states follow the state, never the tap: any change one section watches calls
-- the panel's refresh, which ends the pending outlines whose state changed (PanelPending, ui.pending), then refreshes
-- every section and the disc. This script owns Request's one client connection
-- and hands the server's ("VisitAnswer", text) to VISIT, ("BannerAnswer", verdict) to BANNER and ("Fade", way) to
-- TELEPORT. Every word is English
-- (docs/ops/rules.md, "Screen UI") and goes through ReplicatedStorage.DalbitPlayer.HudText.
-- The one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it; it shows at
-- once (a plain Frame, no fade, so its controls take the pointer at once). The GUI is shown while the player is staff and
-- closed if they stop being; when photo mode ends (Kit.PhotoMode.Attribute, the LocalPlayer's, clears) it is put back as
-- the staff attribute says, since photo mode's hold (ReplicatedStorage.DalbitPlayer.PhotoHold) can't see this script
-- turning it off while held. While the panel shows it publishes its box (ReplicatedStorage.DalbitPlayer.EdgeBox), so
-- the tools' hotbar keeps clear of it. Everything the panel makes is in the kit's scope, cleaned when this script goes.
-- The GUI is built in code (ResetOnSpawn false). Mirror of studio/sky/client/SkyPanel.client.luau in the project folder;
-- Rojo maps it to ReplicatedStorage.DalbitSky.SkyPanel (a Script, RunContext Client).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PanelFrame = require("./PanelFrame")
local PanelTime = require("./PanelTime")
local PanelRain = require("./PanelRain")
local PanelDrones = require("./PanelDrones")
local PanelMusic = require("./PanelMusic")
local PanelCrowd = require("./PanelCrowd")
local PanelVenueCrowd = require("./PanelVenueCrowd")
local VenueCrowdRules = require("./VenueCrowdRules")
local PanelLights = require("./PanelLights")
local PanelLasers = require("./PanelLasers")
local PanelBanner = require("./PanelBanner")
local PanelVisit = require("./PanelVisit")
local PanelTeleport = require("./PanelTeleport")
local PanelVersion = require("./PanelVersion")
local O, R, S = N.Other, N.Request, PanelLayout.Section

type KitApi = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type EdgeBoxApi = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeBox))

local player = Players.LocalPlayer :: Player
local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local panelCfg = sync:WaitForChild(N.Inst.Panel)
local P = panelCfg:GetAttributes() :: PanelUi.PanelValues
local STAFF = P.StaffAttribute

-- nothing until this player is staff
while player:GetAttribute(STAFF) ~= true do
	player:GetAttributeChangedSignal(STAFF):Wait()
end

local Kit = require(ReplicatedStorage:WaitForChild(O.DalbitShared):WaitForChild(O.Kit)) :: KitApi
local PHOTO: string = Kit.PhotoMode.Attribute -- the LocalPlayer's, true while photo mode is on
local K = ReplicatedStorage:WaitForChild(O.DalbitDisplay):GetAttributes() :: PanelUi.Look
local remote = sync:WaitForChild(P.Remote) :: RemoteEvent
local titles = panelCfg:WaitForChild(N.Inst.TrackTitles) -- each track's title, by key
local playerFolder = ReplicatedStorage:WaitForChild(O.DalbitPlayer)
local HudText = require(playerFolder:WaitForChild(O.HudText)) :: PanelUi.HudTextApi
local EdgeSlot = require(playerFolder:WaitForChild(O.EdgeSlot)) :: PanelFrame.EdgeSlotApi
local EdgeBox = require(playerFolder:WaitForChild(O.EdgeBox)) :: EdgeBoxApi
local edgeParts: PanelFrame.Edge = {
	slot = EdgeSlot,
	disc = require(playerFolder:WaitForChild(O.EdgeDisc)) :: PanelFrame.EdgeDiscApi,
	icons = require(playerFolder:WaitForChild(O.HudIcons)) :: PanelFrame.HudIconsApi,
}
local comps: PanelUi.Comps = {
	names = require(playerFolder:WaitForChild(O.HudNames)) :: PanelUi.HudNamesApi,
	chips = require(playerFolder:WaitForChild(O.HudChips)) :: PanelUi.HudChipsApi,
	tracks = require(playerFolder:WaitForChild(O.HudTracks)) :: PanelUi.HudTracksApi,
	inputs = require(playerFolder:WaitForChild(O.HudInputs)) :: PanelUi.HudInputsApi,
	lines = require(playerFolder:WaitForChild(O.HudLines)) :: PanelUi.HudLinesApi,
	grid = require(playerFolder:WaitForChild(O.HudLayout)) :: PanelUi.HudGridApi,
}
local club = PanelLights.club(ReplicatedStorage:WaitForChild(O.DalbitClub))

local contentW = PanelLayout.contentWidth(P.Width, P.PanelPadding, K.RingWidth, P.ScrollPadding)
local function reducedMotion(): boolean
	return player:GetAttribute(Kit.House.ReduceMotion) == true
end
local ui = PanelUi.new(P, K, HudText, comps, remote, contentW, reducedMotion)
local frame = PanelFrame.new(ui, player, edgeParts)
local list = frame.list
-- the build version in the heading row: the value Rojo syncs into this script's folder (ReplicatedStorage.DalbitSky)
local skyFolder = script.Parent
if skyFolder ~= nil then
	PanelVersion.new(ui, frame.version, skyFolder)
else
	warn("SkyPanel: the script has no folder; the STAFF header shows no build")
end

-- every section, in the panel's order; refresh shows each from the state in force, then the disc
local sections: { PanelUi.Section } = {}
local function refresh()
	ui.pending.sweep()
	for _, section in sections do
		section.refresh()
	end
	frame.refreshDisc()
end
-- the show venues' CROWD rows (Kit.ShowCrowd), each after its music zone's MUSIC section
local showCrowd: VenueCrowdRules.Rules = Kit.ShowCrowd
local venueZones: { string } = {}
for _, venue in showCrowd.Venues do
	table.insert(venueZones, venue.zone)
end
local visit: PanelVisit.Visit? = nil
local banner: PanelBanner.Banner? = nil
local teleport: PanelTeleport.Teleport? = nil
local builders: { [string]: () -> PanelUi.Section } = {
	[S.Time] = function()
		return PanelTime.new(ui, list, sync, refresh)
	end,
	[S.Rain] = function()
		return PanelRain.new(ui, list, sync, refresh)
	end,
	[S.Drones] = function()
		return PanelDrones.new(ui, list, sync, refresh)
	end,
	[S.Music] = function()
		return PanelMusic.new(ui, list, titles, refresh, {
			zones = venueZones,
			build = function(index: number): PanelUi.Section
				return PanelVenueCrowd.new(ui, list, showCrowd.Venues[index], showCrowd, refresh)
			end,
		})
	end,
	[S.Crowd] = function()
		return PanelCrowd.new(ui, list, sync, refresh)
	end,
	[S.Lights] = function()
		return PanelLights.new(ui, list, club, refresh)
	end,
	[S.Lasers] = function()
		return PanelLasers.new(ui, list, club, refresh)
	end,
	[S.Banner] = function()
		local made = PanelBanner.new(ui, list, sync, refresh)
		banner = made
		return made
	end,
	[S.Visit] = function()
		local made = PanelVisit.new(ui, list, refresh)
		visit = made
		return made
	end,
	[S.Teleport] = function()
		local made = PanelTeleport.new(ui, list, frame.gui)
		teleport = made
		return made
	end,
}
for i, name in PanelLayout.ORDER do
	if i > 1 then
		ui.rule(list)
	end
	table.insert(sections, builders[name]())
end

-- the server's answers on Request: a VISIT press's answer and the teleport's fade
ui.scope:add(remote.OnClientEvent:Connect(function(verb: unknown, value: unknown)
	if type(value) ~= "string" then
		return
	elseif verb == R.VisitAnswer and visit ~= nil then
		visit.answer(value)
	elseif verb == R.Fade and teleport ~= nil then
		teleport.fade(value)
	elseif verb == R.BannerAnswer and banner ~= nil then
		banner.answer(value)
	end
end))

local panel = frame.panel
local function showPanel(show: boolean)
	panel.Visible = show
	refresh()
end
-- the one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it
local edge = EdgeSlot.panel(player, K.EdgeOpenAttribute, K.EdgePresence, P.EdgeName, showPanel)
for _, c in edge.connections do
	ui.scope:add(c)
end
-- its box while it shows, for the HUD that keeps clear of it (EdgeBox: the tools' hotbar)
for _, c in EdgeBox.publish(player, panel, EdgeBox.name(Kit.Display.EdgeBoxAttribute, P.EdgeName)) do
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
-- photo mode turns every HUD off and back on as it found them: when it ends, the GUI is put back as the staff attribute
-- says (it may have changed meanwhile); nothing is turned on while photo mode holds the HUD
ui.scope:add(player:GetAttributeChangedSignal(PHOTO):Connect(function()
	if player:GetAttribute(PHOTO) ~= true then
		present()
	end
end))
present()
refresh()

-- everything the panel made (its connections, threads, chips and GUIs) ends with this script
ui.scope:add(script.Destroying:Connect(function()
	ui.scope:clean()
end))
