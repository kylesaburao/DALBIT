--!strict
-- A04 city plates. Figures supplies its portrait model and frame in the
-- same space, either on an installed Opal or in a new Art construction.
local N = require("./ResidenceNative")
local Figures = require("./ResidenceArtFiguresPlan")
local Plan = require("./ResidenceArtCitiesPlan")
local M, D = N.MetresPerStud, N.Kit.Detail
local LEAF = D.SEAM_W * M / 2
local EDGE = Figures.mount.halfWidth - D.GLASS_T * M
local DECOR = table.freeze({ decor = true, CastShadow = false })

local function build(m: Model, frame: CFrame, index: number)
	local city = Instance.new("Model")
	city.Name = Plan.names[index]
	for _, cut in Plan.draw(index, EDGE, N.Plan.Core.baseTop, LEAF) do
		local z, thickness = Plan.depth(LEAF, cut.layer)
		local pose = CFrame.new(cut.x / M, cut.y / M, z / M)
		local blank: BasePart
		if cut.rise ~= 0 then
			blank = Instance.new("WedgePart")
			pose *= CFrame.Angles(0, cut.rise * math.pi / 2, 0)
			blank.Size = Vector3.new(thickness, cut.h, cut.w) / M
		elseif cut.round then
			local disc = Instance.new("Part")
			disc.Shape = Enum.PartType.Cylinder
			blank = disc
			pose *= CFrame.Angles(0, math.pi / 2, 0)
			blank.Size = Vector3.new(thickness, cut.h, cut.w) / M
		else
			blank = Instance.new("Part")
			pose *= CFrame.Angles(0, 0, cut.angle)
			blank.Size = Vector3.new(cut.w, cut.h, thickness) / M
		end
		blank.Name = cut.name
		blank.CFrame = frame * pose
		N.Kit.finish(blank, N.P[cut.ink], DECOR)
		blank.Parent = city
	end
	city.Parent = m
end
return table.freeze({ build = build })
