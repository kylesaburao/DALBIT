--!strict
-- Local lights only. Aim spotlights before Building.onFrame and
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
-- the local dimmer setting and falloff.
local function illuminate(part: BasePart, preset: string)
	local trim = Layout.Output[part.Name]
	local light = Kit.light(part, preset)
	light.Brightness *= trim.gain
	light.Range = math.min(light.Range, trim.reach / N.MetresPerStud)
	if preset == P.globe then
		-- The globe surrounds the lamp.
		light.Shadows = false
	end
end

-- Front points along +V at zero yaw. Turn in plan, then tip down
-- about the carrier's local right axis toward the task.
local function spotlight(parent: Instance, f: Layout.Spot)
	local du, dv = f.targetU - f.u, f.targetV - f.v
	local yaw = -math.deg(math.atan2(du, dv))
	local tilt = math.atan2(f.targetH - f.h, math.sqrt(du * du + dv * dv))
	local size = 0.024
	local part = N.boxAt(parent, f.name, f.u, f.v, f.h, size, size, size, yaw, N.P.Hood, INVISIBLE)
	part.CFrame *= CFrame.Angles(tilt, 0, 0)
	part.CanQuery = false
	local light = Kit.light(part, P.spot, Enum.NormalId.Front)
	light.Brightness = f.brightness
	light.Range = f.reach / N.MetresPerStud
	light.Angle = f.angle
	light.Shadows = f.shadows
	if f.cool then
		light.Color = Kit.LightColorLed
	end
end

local function build(parent: Instance, rooms: Instance, lifts: Instance)
	for _, f in Layout.build(Kit.DataCentre, Kit.Plan) do
		spotlight(parent, f)
	end
	for _, group in { rooms, lifts } do
		for _, part in group:GetDescendants() do
			local preset = if group == rooms
				then ROOM_PRESETS[part.Name]
				elseif part.Name == Fixture.Cove then P.task
				else nil
			if preset ~= nil and part:IsA("BasePart") then
				illuminate(part, preset)
			end
		end
	end
end
return table.freeze({ build = build, Fixture = Fixture })
