--!strict
-- Only staff build the dashboard. Controllers own pending requests and subscriptions.
-- SkySync checks each request and replies through this script’s one connection.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PanelTime = require("./PanelTime")
local PanelRain = require("./PanelRain")
local PanelDrones = require("./PanelDrones")
local PanelMusic = require("./PanelMusic")
local PanelCrowds = require("./PanelCrowds")
local PanelVenues = require("./PanelVenues")
local VenueCrowdRules = require("./VenueCrowdRules")
local PanelControls = require("./PanelControls")
local StaffWindow = require("./StaffWindow")
local PanelLights = require("./PanelLights")
local PanelLasers = require("./PanelLasers")
local PanelBanner = require("./PanelBanner")
local PanelSkyCars = require("./PanelSkyCars")
local PanelVisit = require("./PanelVisit")
local PanelTeleport = require("./PanelTeleport")
local PanelVersion = require("./PanelVersion")
local O, R, S, W = N.Other, N.Request, PanelLayout.Section, PanelUi.WORDS

type KitApi = typeof(require(ReplicatedStorage.DalbitShared.Kit))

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
local frame = StaffWindow.new(ui, player, TITLES, sections, pages)
local function refresh()
	ui.pending.sweep()
	for _, section in sections do
		section.refresh()
	end
	frame.refresh()
end
local skyFolder = script.Parent
if skyFolder ~= nil then
	PanelVersion.new(ui, frame.version, skyFolder)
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

local function present()
	frame.gui.Enabled = player:GetAttribute(STAFF) == true
	if not frame.gui.Enabled then
		frame.close()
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
