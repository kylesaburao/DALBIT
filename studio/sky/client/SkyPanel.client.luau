--!strict
-- The staff's sky panel (phase 5d; docs/detail-notes/5d/time-of-day.md sections 7 and 9; brief 54, the control
-- dashboard): a disc that opens a panel cueing the sky, the rain and the staff tools, shown only while the local
-- player's staff attribute (Kit.Atmosphere.Staff.attribute, the Panel's StaffAttribute) is true, which
-- ServerScriptService.DalbitSky.Sky sets for the place's owner and the members of the staff community. Nothing is built
-- for anyone else. The server checks every request again; this panel only asks.
-- This script is the panel's wiring. It waits for staff, reads SkySync's Panel Configuration (Kit.Atmosphere.Panel with
-- the staff tools', the dance HUD's spacing and the EventNights lock's) and the house UI kit
-- (ReplicatedStorage.DalbitDisplay, Kit.Display), requires the shared HUD components (ReplicatedStorage.DalbitPlayer's
-- HudNames, HudChips, HudInputs, HudLines and HudPulse, and EdgeSlot, EdgeDisc and HudIcons for the disc and the close
-- buttons, by SkyNames.Other's names), makes the kit (PanelUi), the frame (PanelFrame: the disc, the panel, the rail's
-- column and the pane's), the rail (PanelRail: the categories in PanelLayout.GROUPS, the close button and the build
-- version at its foot, PanelVersion from this script's folder's BuildVersion value), then each category's page in the
-- pane: TIME (PanelTime), RAIN (PanelRain), DRONES (PanelDrones), SKY CARS (PanelSkyCars: staff send a player's car away), BANNER (PanelBanner), MUSIC (PanelMusic), CROWD
-- (PanelCrowds: HOUSE's PanelCrowd and each show venue's PanelVenueCrowd), LIGHTS (PanelLights, the club's names from
-- ReplicatedStorage.DalbitClub), LASERS (PanelLasers), VISIT (PanelVisit) and TELEPORT with the teleport's fade
-- (PanelTeleport). Pressing a category opens its page in the pane under its title; pressing it again closes the pane,
-- another switches (PanelLayout.toggle); a category with VENUE chips chooses again as its pane opens (its `opened`).
-- On a phone the pane's back chip closes the pane and its close button the panel, as the rail's does. Each control
-- fires SkySync's RemoteEvent Request (the Panel's Remote, Kit.Atmosphere.Staff.remote) with (request, value); each
-- category's module names its requests.
-- Every control and rail state follows the state, never the tap: any change one category watches calls the panel's
-- refresh, which ends the pending outlines whose state changed (PanelPending, ui.pending), then refreshes every
-- category, its rail row's state and the disc. This script owns Request's one client connection and hands the
-- server's ("VisitAnswer", text) to VISIT, ("BannerAnswer", verdict, sequence) to BANNER and ("Fade", way) to TELEPORT. Every
-- word is English (docs/ops/rules.md, "Screen UI") and goes through ReplicatedStorage.DalbitPlayer.HudText.
-- The one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it; it shows at
-- once (a plain Frame, no fade, so its controls take the pointer at once), with the pane closed. The GUI is shown while
-- the player is staff and closed if they stop being; when photo mode ends (Kit.PhotoMode.Attribute, the LocalPlayer's,
-- clears) it is put back as the staff attribute says, since photo mode's hold (ReplicatedStorage.DalbitPlayer.PhotoHold)
-- can't see this script turning it off while held. While the panel shows it publishes its box
-- (ReplicatedStorage.DalbitPlayer.EdgeBox), so the tools' hotbar keeps clear of it. Everything the panel makes is in
-- the kit's scope, cleaned when this script goes.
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
local PanelCrowds = require("./PanelCrowds")
local PanelVenues = require("./PanelVenues")
local VenueCrowdRules = require("./VenueCrowdRules")
local PanelControls = require("./PanelControls")
local PanelRail = require("./PanelRail")
local PanelLights = require("./PanelLights")
local PanelLasers = require("./PanelLasers")
local PanelBanner = require("./PanelBanner")
local PanelSkyCars = require("./PanelSkyCars")
local PanelVisit = require("./PanelVisit")
local PanelTeleport = require("./PanelTeleport")
local PanelVersion = require("./PanelVersion")
local O, R, S, W = N.Other, N.Request, PanelLayout.Section, PanelUi.WORDS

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
	box = EdgeBox,
	viewport = require(playerFolder:WaitForChild(O.HudViewport)) :: PanelFrame.HudViewportApi,
}
local comps: PanelUi.Comps = {
	names = require(playerFolder:WaitForChild(O.HudNames)) :: PanelUi.HudNamesApi,
	chips = require(playerFolder:WaitForChild(O.HudChips)) :: PanelUi.HudChipsApi,
	inputs = require(playerFolder:WaitForChild(O.HudInputs)) :: PanelUi.HudInputsApi,
	lines = require(playerFolder:WaitForChild(O.HudLines)) :: PanelUi.HudLinesApi,
	pulse = require(playerFolder:WaitForChild(O.HudPulse)) :: PanelUi.HudPulseApi,
}
local club = PanelLights.club(ReplicatedStorage:WaitForChild(O.DalbitClub))

local function reducedMotion(): boolean
	return player:GetAttribute(Kit.House.ReduceMotion) == true
end
local ui = PanelUi.new(P, K, HudText, comps, remote, reducedMotion)
local frame = PanelFrame.new(ui, player, edgeParts)

-- each category's name on screen: its rail row and its pane's title
local TITLES: { [string]: string } = {
	[S.Time] = W.Time,
	[S.Rain] = W.Rain,
	[S.Drones] = W.Drones,
	[S.SkyCars] = Kit.SkyCar.Screen.Words.SkyCars,
	[S.Banner] = W.Banner,
	[S.Music] = W.Music,
	[S.Crowd] = W.Crowd,
	[S.Lights] = W.Lights,
	[S.Lasers] = W.Lasers,
	[S.Visit] = W.Visit,
	[S.Teleport] = W.Teleport,
}

-- every category by name, its page in the pane, and the one open (nil: the pane closed)
local sections: { [string]: PanelUi.Section } = {}
local pages: { [string]: Frame } = {}
local open: string? = nil
local rail: PanelRail.Rail
local function refresh()
	ui.pending.sweep()
	for name, section in sections do
		section.refresh()
		rail.state(name, section.rail())
	end
	frame.refreshDisc()
end
-- the pane showing `name`'s page under its title, or closed (nil)
local function show(name: string?)
	open = name
	for page, f in pages do
		f.Visible = page == name
	end
	ui.hud.text(frame.title, if name ~= nil then TITLES[name] else "")
	rail.select(name)
	local section = if name ~= nil then sections[name] else nil
	if section ~= nil and section.opened ~= nil then
		section.opened()
	end
	frame.open(name ~= nil)
	local band = if name ~= nil then rail.band(name) else nil
	if band ~= nil then
		frame.revealRail(band) -- after open places the panel, so the view is the one shown
	end
	refresh()
end
local closePanel: () -> () = function() end -- the edge panel's close, once EdgeSlot.panel has made it
rail = PanelRail.new(ui, frame.rail, TITLES, edgeParts.icons, function(name: string)
	show(PanelLayout.toggle(open, name))
end, function()
	closePanel()
end)
frame.railHeight(rail.height)
-- the build version at the rail's foot: the value Rojo syncs into this script's folder (ReplicatedStorage.DalbitSky)
local skyFolder = script.Parent
if skyFolder ~= nil then
	PanelVersion.new(ui, rail.version, skyFolder)
else
	warn("SkyPanel: the script has no folder; the STAFF rail shows no build")
end

-- the show venue the staff member stands in (PanelVenues' finder, as the server finds it), and its music zone
local showCrowd: VenueCrowdRules.Rules = Kit.ShowCrowd
local finder = PanelVenues.new(ui, club, W.Venues, club.default)
local function hereZone(): string?
	local id = finder.here()
	for _, venue in showCrowd.Venues do
		if venue.id == id then
			return venue.zone
		end
	end
	return nil
end
local visit: PanelVisit.Visit? = nil
local banner: PanelBanner.Banner? = nil
local teleport: PanelTeleport.Teleport? = nil
local builders: { [string]: (page: Frame) -> PanelUi.Section } = {
	[S.Time] = function(page: Frame)
		return PanelTime.new(ui, page, sync, refresh)
	end,
	[S.Rain] = function(page: Frame)
		return PanelRain.new(ui, page, sync, refresh)
	end,
	[S.Drones] = function(page: Frame)
		return PanelDrones.new(ui, page, sync, refresh)
	end,
	[S.SkyCars] = function(page: Frame)
		return PanelSkyCars.new(ui, page, ReplicatedStorage, refresh)
	end,
	[S.Banner] = function(page: Frame)
		local made = PanelBanner.new(ui, page, sync, refresh)
		banner = made
		return made
	end,
	[S.Music] = function(page: Frame)
		return PanelMusic.new(ui, page, titles, refresh, hereZone)
	end,
	[S.Crowd] = function(page: Frame)
		return PanelCrowds.new(ui, page, sync, showCrowd, refresh, finder.here)
	end,
	[S.Lights] = function(page: Frame)
		return PanelLights.new(ui, page, club, refresh)
	end,
	[S.Lasers] = function(page: Frame)
		return PanelLasers.new(ui, page, club, refresh)
	end,
	[S.Visit] = function(page: Frame)
		local made = PanelVisit.new(ui, page, refresh)
		visit = made
		return made
	end,
	[S.Teleport] = function(page: Frame)
		local made = PanelTeleport.new(ui, page, frame.gui)
		teleport = made
		return made
	end,
}
for _, group in PanelLayout.GROUPS do
	for _, name in group.sections do
		local page = PanelControls.page(ui, frame.pane)
		pages[name] = page
		sections[name] = builders[name](page)
	end
end

-- the server's answers on Request: a VISIT press's answer and the teleport's fade
ui.scope:add(remote.OnClientEvent:Connect(function(verb: unknown, value: unknown, sequence: unknown)
	if type(value) ~= "string" then
		return
	elseif verb == R.VisitAnswer and visit ~= nil then
		visit.answer(value)
	elseif verb == R.Fade and teleport ~= nil then
		teleport.fade(value)
	elseif verb == R.BannerAnswer and banner ~= nil then
		banner.answer(value, sequence)
	end
end))

local panel = frame.panel
local function showPanel(shown: boolean)
	panel.Visible = shown
	show(nil) -- it opens with the pane closed
end
-- the one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it
local edge = EdgeSlot.panel(player, K.EdgeOpenAttribute, K.EdgePresence, P.EdgeName, showPanel)
closePanel = edge.close
for _, c in edge.connections do
	ui.scope:add(c)
end
-- its box while it shows, for the HUD that keeps clear of it (EdgeBox: the tools' hotbar)
for _, c in EdgeBox.publish(player, panel, EdgeBox.name(Kit.Display.EdgeBoxAttribute, P.EdgeName)) do
	ui.scope:add(c)
end
-- the phone's pane: its back chip closes the pane, its close button the panel
ui.scope:add(frame.back.Activated:Connect(function()
	show(nil)
end))
ui.scope:add(frame.close.Activated:Connect(function()
	edge.close()
end))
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
