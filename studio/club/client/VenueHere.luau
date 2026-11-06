--!strict
-- Which show venue the client is in (brief 46 item 42), thin glue over the pure VenueHereRules: the venues' published
-- Configurations under ReplicatedStorage, read as they are at each call, so nothing yields or is kept. VenueAt's header
-- says why its plan-Zone answer exists beside this one; an entry's Names.Config is read through VenueAt.namedConfig.
--   VenueHere.at(position: Vector3) -> string?
--       -- the venue id position is in, ECLIPSE's box first, by ClubZone.inClub over each venue's published ClubMin,
--       -- ClubMax, VestibuleMin and VestibuleMax; nil outside them. A Configuration not arrived yet means not in that
--       -- venue. No yields and no allocation, so a per-frame caller may use it
--   VenueHere.config(id: string) -> Configuration?
--       -- the venue's published Configuration, nil while it hasn't arrived
--   VenueHere.configName(id: string) -> string?
--       -- the name of the venue's Configuration under ReplicatedStorage (Kit.ShowVenues' Names.Config; ECLIPSE's
--       -- ClubNames.Inst.ClubLife), nil for an id that publishes none (where VenueAt.configFor falls back to ClubLife)
-- State: the venues' rows, fixed at require from Kit.ShowVenues.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueHere. Mirror of studio/club/client/VenueHere.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubClientNames = require("./ClubClientNames")
local VenueHereRules = require("./VenueHereRules")
local VenueNames = require("./VenueNames")
local Kit = require("../DalbitShared/Kit")

local G = ClubClientNames.Geometry
local CONFIGURATION = "Configuration"

local ROWS = VenueHereRules.rows(Kit.ShowVenues, VenueNames.Default, ClubClientNames.Inst.ClubLife)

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
	return VenueHereRules.at(position, ROWS, boxOf)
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
