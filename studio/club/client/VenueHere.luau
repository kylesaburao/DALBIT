--!strict
-- Which show venue the client is in (brief 46 item 42), thin glue over the pure VenueHereRules: the venues' published
-- Configurations under ReplicatedStorage, read as they are at each call, so nothing yields or is kept. VenueAt's header
-- says why its plan-Zone answer exists beside this one; an entry's Names.Config is read through VenueAt.namedConfig.
--   VenueHere.at(position: Vector3) -> string?
--       -- the venue id position is in, ECLIPSE's box first, by ClubZone.inClubAt over each venue's published ClubMin,
--       -- ClubMax, VestibuleMin and VestibuleMax (plate corners), the point taken into each venue's frame first
--       -- (VenueHereRules.rows: ECLIPSE on the building frame, Kit.Building, every other venue on the site's, Kit.Site);
--       -- nil outside them. A Configuration not arrived yet means not in that venue. No yields and no allocation, so a
--       -- per-frame caller may use it
--   VenueHere.toPlate(config: Instance, position: Vector3) -> (number, number, number)
--       -- position in the plate terms of the venue whose Configuration config is (its row's frame, through
--       -- BuildingFrame.worldToPlate), the terms its published geometry is in; config must be a venue's (VenueHere.config,
--       -- or ECLIPSE's ClubLife). No allocation
--   VenueHere.config(id: string) -> Configuration?
--       -- the venue's published Configuration, nil while it hasn't arrived
--   VenueHere.configName(id: string) -> string?
--       -- the name of the venue's Configuration under ReplicatedStorage (Kit.ShowVenues' Names.Config; ECLIPSE's
--       -- ClubNames.Inst.ClubLife), nil for an id that publishes none (where VenueAt.configFor falls back to ClubLife)
-- State: the venues' rows with their frames, fixed at require from Kit.ShowVenues, Kit.Building and Kit.Site.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueHere. Mirror of studio/club/client/VenueHere.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubClientNames = require("./ClubClientNames")
local VenueHereRules = require("./VenueHereRules")
local VenueNames = require("./VenueNames")
local Kit = require("../DalbitShared/Kit")
local BuildingFrame = require("../DalbitShared/BuildingFrame")

local G = ClubClientNames.Geometry
local CONFIGURATION = "Configuration"

local ROWS = VenueHereRules.rows(
	Kit.ShowVenues,
	VenueNames.Default,
	ClubClientNames.Inst.ClubLife,
	Kit.Building :: BuildingFrame.Frame,
	Kit.Site :: BuildingFrame.Frame
)

local VenueHere = {}

-- the Configuration called name under ReplicatedStorage, nil while it hasn't arrived
local function configNamed(name: string): Configuration?
	local found = ReplicatedStorage:FindFirstChild(name)
	if found ~= nil and found:IsA(CONFIGURATION) then
		return found :: Configuration
	end
	return nil
end

-- the Configuration's club box and vestibule; nil where it hasn't arrived
local function boxOf(name: string): (Vector3?, Vector3?, Vector3?, Vector3?)
	local config = configNamed(name)
	if config == nil then
		return nil, nil, nil, nil
	end
	return config:GetAttribute(G.ClubMin) :: Vector3?,
		config:GetAttribute(G.ClubMax) :: Vector3?,
		config:GetAttribute(G.VestibuleMin) :: Vector3?,
		config:GetAttribute(G.VestibuleMax) :: Vector3?
end

function VenueHere.at(position: Vector3): string?
	return VenueHereRules.at(position, ROWS, boxOf, BuildingFrame.worldToPlate)
end

function VenueHere.toPlate(config: Instance, position: Vector3): (number, number, number)
	local frame = VenueHereRules.frameOf(ROWS, config.Name)
	assert(frame ~= nil, "VenueHere: " .. config.Name .. " is no venue's Configuration")
	return BuildingFrame.worldToPlate(frame, position.X, position.Y, position.Z)
end

function VenueHere.configName(id: string): string?
	return VenueHereRules.configName(ROWS, id)
end

function VenueHere.config(id: string): Configuration?
	local name = VenueHere.configName(id)
	if name == nil then
		return nil
	end
	return configNamed(name)
end

return table.freeze(VenueHere)
