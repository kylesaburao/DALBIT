--!strict
-- Local lights only. Place broad area sources before Building.onFrame and
-- attach task lights to the fixture owners' parts after their final pivots.
local N = require("./DataCentreNative")
local Layout = require("./DataCentreLightLayout")
local Kit = N.Kit
local Fixture =
	table.freeze({ Hanji = "Hanji", Opal = "Opal", TaskLight = "TaskLight", TaskStrip = "TaskStrip", Cove = "Cove" })
local P = Layout.Preset
local ROOM_PRESETS: { [string]: string } = table.freeze({
	[Fixture.Hanji] = P.globe,
	[Fixture.Opal] = P.globe,
	[Fixture.TaskLight] = P.task,
	[Fixture.TaskStrip] = P.dock,
})
local INVISIBLE = table.freeze({ Transparency = 1, decor = true, CastShadow = false })
local function build(parent: Instance, rooms: Instance, lifts: Instance)
	local thickness = 0.01 -- metres, emitter bottom is the study plane
	for _, f in Layout.build(Kit.DataCentre.LocalApron) do
		local part =
			N.boxAt(parent, f.name, f.u, f.v, f.h + thickness / 2, f.width, f.depth, thickness, 0, N.P.Hood, INVISIBLE)
		part.CanQuery = false
		local light = Kit.light(part, f.preset)
		if f.cool then
			light.Color = Kit.LightColorLed
		end
	end
	for _, group in { rooms, lifts } do
		for _, part in group:GetDescendants() do
			local preset = if group == rooms
				then ROOM_PRESETS[part.Name]
				elseif part.Name == Fixture.Cove then P.task
				else nil
			if preset ~= nil and part:IsA("BasePart") then
				local light = Kit.light(part, preset)
				if preset == P.globe then
					-- The globe surrounds the lamp.
					light.Shadows = false
				end
			end
		end
	end
end
return table.freeze({ build = build, Fixture = Fixture })
