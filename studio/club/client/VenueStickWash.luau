--!strict
-- A show rig's wash for the glowsticks on a venue with no ClubRig (brief 46 item 51): VenueRigSession's writer of what
-- ClubRigLook writes for ECLIPSE. The attribute that Kit.ClubLife.StickWashAttribute names, on the venue's own Configuration,
-- on this client alone, so StickColor reads the wash of the venue the player is in. Thin glue, with no yield.
--   VenueStickWash.new(configName, warn) -> Publisher
--     configName the venue's Configuration under ReplicatedStorage (VenueAt.namedConfig; nil: warned once at the first
--     write, and the sticks keep their own colour), warn Roblox's warn
--   VenueStickWash.write(p, wash)
--     this frame's wash colour (VenueColours' wash, Vec3 in linear RGB, read and not kept): a Color3 made and written only
--     when a channel changed. A Configuration not there yet warns once and is tried again next frame
--   VenueStickWash.clear(p)
--     the attribute cleared (the session's stop): the sticks go back to their own colour
-- Allocation per frame: none unless the wash moved. State: each publisher's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.VenueStickWash. Mirror of studio/club/client/VenueStickWash.luau.
-- Test: studio/club/tests/show/stick_venues.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubClientNames = require("./ClubClientNames")
local ClubWarn = require("./ClubWarn")
local ShowTypes = require("./Show/ShowTypes")

local MODULE = "VenueStickWash"
local ATTRIBUTE = ClubClientNames.Config.StickWashAttribute
local NO_NAME = "the venue names no Configuration; its glowsticks keep their own colour"
local NO_CONFIG = "the venue's Configuration isn't there yet; its glowsticks wait for it"
local NO_ATTRIBUTE = "the venue's Configuration names no wash attribute; its glowsticks keep their own colour"

export type Publisher = {
	configName: string?,
	warnOnce: ClubWarn.Warner,
	-- the last wash written, and where
	written: Instance?,
	attribute: string?,
	x: number,
	y: number,
	z: number,
}

local VenueStickWash = {}

function VenueStickWash.new(configName: string?, warn: (message: string) -> ()): Publisher
	return {
		configName = configName,
		warnOnce = ClubWarn.new(MODULE, warn),
		written = nil,
		attribute = nil,
		x = 0,
		y = 0,
		z = 0,
	}
end

-- the venue's Configuration, or nil, warned
local function configOf(p: Publisher): Instance?
	local name = p.configName
	if name == nil then
		p.warnOnce(NO_NAME)
		return nil
	end
	local config = ReplicatedStorage:FindFirstChild(name)
	if config == nil then
		p.warnOnce(NO_CONFIG)
	end
	return config
end

function VenueStickWash.write(p: Publisher, wash: ShowTypes.Vec3)
	local at = p.written
	if at ~= nil and at.Parent ~= nil and wash.x == p.x and wash.y == p.y and wash.z == p.z then
		return
	end
	local config = configOf(p)
	if config == nil then
		return
	end
	local attribute = config:GetAttribute(ATTRIBUTE)
	if type(attribute) ~= "string" then
		p.warnOnce(NO_ATTRIBUTE)
		return
	end
	config:SetAttribute(attribute, Color3.new(wash.x, wash.y, wash.z))
	p.written, p.attribute, p.x, p.y, p.z = config, attribute, wash.x, wash.y, wash.z
end

function VenueStickWash.clear(p: Publisher)
	local at, attribute = p.written, p.attribute
	if at ~= nil and attribute ~= nil then
		at:SetAttribute(attribute, nil)
	end
	p.written, p.attribute = nil, nil
end

return table.freeze(VenueStickWash)
