--!strict
-- The pads' edge lights on each client (brief 68 answer 34; docs/detail-notes/68/runtime.md "Sound ... and lights"):
-- every Light tagged Kit.SkyCar.PadLightTag, as it streams in, grouped by its pad (its Bay, Role and Pad attributes:
-- Kit.SkyCar.Names.BayAttribute, .RoleAttribute and SkyCarNames.Attr.Pad). A light's built Brightness is its rest; a
-- group's level from 0 to 1 (SkyCarPose's padGlow) brightens it to Kit.SkyCar.PadLightPeak times that. With no bay
-- built there are no lights, every lookup finds none, and nothing warns. A tagged instance that is no Light is left out,
-- warned once by name.
--   SkyCarPadLights.new(cfg) -> Lights            follows the tag (cfg: Kit.SkyCar)
--   SkyCarPadLights.nearest(lights, at) -> (Group?, Vector3?)
--                                                 the pad whose streamed-in lights' centre is nearest the point (a
--                                                 landing pad's touchdown point), and that centre; none while no light
--                                                 is in
--   SkyCarPadLights.set(lights, group, level)      its lights at that level (written only when it changes)
--   SkyCarPadLights.destroy(lights)                its connections ended and every light back at rest
-- Types: Lights, Group.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPadLights. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPadLights.luau.
local CollectionService = game:GetService("CollectionService")

local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local SkyCarNames = require("./SkyCarNames")

export type Group = { lights: { Light }, rest: { [Light]: number }, level: number }
export type Lights = {
	groups: { [string]: Group },
	groupOf: { [Light]: string },
	peak: number,
	-- ends its connections: a closure over its Scope, so no Scope type crosses a module's API
	clean: () -> (),
}

local MODULE = "SkyCarPadLights"
local CLASS = SkyCarNames.Class
-- between the attributes in a group's key (the key is this module's own, never shown)
local KEY_JOIN = "/"

local SkyCarPadLights = {}

local warned: { [string]: boolean } = {}
local function warnOnce(what: string)
	if not warned[what] then
		warned[what] = true
		warn(MODULE .. ": " .. what)
	end
end

local function keyOf(light: Light): string
	local names = Kit.SkyCar.Names
	return table.concat({
		tostring(light:GetAttribute(names.BayAttribute)),
		tostring(light:GetAttribute(names.RoleAttribute)),
		tostring(light:GetAttribute(SkyCarNames.Attr.Pad)),
	}, KEY_JOIN)
end

local function brightness(group: Group, light: Light, peak: number): number
	return group.rest[light] * (1 + (peak - 1) * group.level)
end

local function add(lights: Lights, inst: Instance)
	if not inst:IsA(CLASS.Light) then
		warnOnce(inst:GetFullName() .. " is tagged as a pad's edge light but is no Light; it is left out")
		return
	end
	local light = inst :: Light
	if lights.groupOf[light] ~= nil then
		return
	end
	local key = keyOf(light)
	local group = lights.groups[key]
	if group == nil then
		group = { lights = {}, rest = {}, level = 0 }
		lights.groups[key] = group
	end
	table.insert(group.lights, light)
	group.rest[light] = light.Brightness
	lights.groupOf[light] = key
	light.Brightness = brightness(group, light, lights.peak)
end

local function remove(lights: Lights, inst: Instance)
	if not inst:IsA(CLASS.Light) then
		return
	end
	local light = inst :: Light
	local key = lights.groupOf[light]
	if key == nil then
		return
	end
	local group = lights.groups[key]
	local at = table.find(group.lights, light)
	if at ~= nil then
		table.remove(group.lights, at)
	end
	light.Brightness = group.rest[light]
	group.rest[light] = nil
	lights.groupOf[light] = nil
	if #group.lights == 0 then
		lights.groups[key] = nil
	end
end

function SkyCarPadLights.new(cfg: typeof(Kit.SkyCar)): Lights
	local scope = Scope.new()
	local lights: Lights = {
		groups = {},
		groupOf = {},
		peak = cfg.PadLightPeak,
		clean = function()
			scope:clean()
		end,
	}
	local tag = cfg.PadLightTag
	scope:add(CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst: Instance)
		add(lights, inst)
	end))
	scope:add(CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
		remove(lights, inst)
	end))
	for _, inst in CollectionService:GetTagged(tag) do
		add(lights, inst)
	end
	return lights
end

-- a light's place: its parent part's or attachment's; nil for a light under neither
local function placeOf(light: Light): Vector3?
	local parent = light.Parent
	if parent == nil then
		return nil
	elseif parent:IsA(CLASS.BasePart) then
		return (parent :: BasePart).Position
	elseif parent:IsA(CLASS.Attachment) then
		return (parent :: Attachment).WorldPosition
	end
	return nil
end

function SkyCarPadLights.nearest(lights: Lights, at: Vector3): (Group?, Vector3?)
	local best: Group?, bestCentre: Vector3?, bestDistance = nil, nil, math.huge
	for _, group in lights.groups do
		local sum, n = Vector3.zero, 0
		for _, light in group.lights do
			local p = placeOf(light)
			if p ~= nil then
				sum += p
				n += 1
			end
		end
		if n > 0 then
			local centre = sum / n
			local distance = (centre - at).Magnitude
			if distance < bestDistance then
				best, bestCentre, bestDistance = group, centre, distance
			end
		end
	end
	return best, bestCentre
end

function SkyCarPadLights.set(lights: Lights, group: Group, level: number)
	if group.level == level then
		return
	end
	group.level = level
	for _, light in group.lights do
		light.Brightness = brightness(group, light, lights.peak)
	end
end

function SkyCarPadLights.destroy(lights: Lights)
	lights.clean()
	for _, group in lights.groups do
		SkyCarPadLights.set(lights, group, 0)
	end
end

return table.freeze(SkyCarPadLights)
