--!strict
-- Local lights only. Place broad area sources before Building.onFrame and
-- attach task lights to the fixture owners' parts after their final pivots.
local N = require("./DataCentreNative")
local Layout = require("./DataCentreLightLayout")
local Kit = N.Kit
local Fixture = Layout.Fixture
local P = Layout.Preset
local ROOM_PRESETS: { [string]: string } = table.freeze({
	[Fixture.Hanji] = P.globe,
	[Fixture.Opal] = P.globe,
	[Fixture.TaskLight] = P.task,
	[Fixture.TaskStrip] = P.dock,
})
local INVISIBLE = table.freeze({ Transparency = 1, decor = true, CastShadow = false })

-- Keep the shared fixture spec intact. Only instances in this build get
-- the local dimmer setting, falloff and cool aisle colour.
local function illuminate(part: BasePart, preset: string, cool: boolean)
	local trim = Layout.Output[part.Name]
	local light = Kit.light(part, preset)
	light.Brightness *= trim.gain
	light.Range = math.min(light.Range, trim.reach / N.MetresPerStud)
	if cool then
		light.Color = Kit.LightColorLed
	end
	if preset == P.globe then
		-- The globe surrounds the lamp.
		light.Shadows = false
	end
end

local function build(parent: Instance, rooms: Instance, lifts: Instance)
	local thickness = 0.01 -- metres, emitter bottom is the study plane
	for _, f in Layout.build(Kit.DataCentre.LocalApron) do
		local part =
			N.boxAt(parent, f.name, f.u, f.v, f.h + thickness / 2, f.width, f.depth, thickness, 0, N.P.Hood, INVISIBLE)
		part.CanQuery = false
		illuminate(part, f.preset, f.cool)
	end
	for _, group in { rooms, lifts } do
		for _, part in group:GetDescendants() do
			local preset = if group == rooms
				then ROOM_PRESETS[part.Name]
				elseif part.Name == Fixture.Cove then P.task
				else nil
			if preset ~= nil and part:IsA("BasePart") then
				illuminate(part, preset, false)
			end
		end
	end
end
return table.freeze({ build = build, Fixture = Fixture })
