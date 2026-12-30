--!strict
-- Sand table shop dimensions in metres. Local +y runs from the legend
-- towards the far edge. The two service tables flank the engineering bays.
local Plan = require("./DataCentreLayout")
local S = require("./DataCentreKitSuspension")

export type Site = {
	u: number,
	v: number,
	h: number,
	yaw: number,
	width: number,
	depth: number,
	fieldWidth: number,
	fieldDepth: number,
}

local depth = 0.76
-- Let the window post pass behind the curved lip, clear of its straight section too.
local command: Site = table.freeze({
	u = S.GlassSide - S.MullionWidth / 2 - 0.022 - depth / 2,
	v = Plan.gallery_origin[2],
	h = Plan.walkwayLevels.top,
	yaw = -90,
	width = 2.4,
	depth = depth,
	fieldWidth = 2.2,
	fieldDepth = 0.55,
})

local function service(side: number): Site
	local width = 2.3
	local bay = Plan.engineering[if side < 0 then 1 else 2]
	local edge = if side < 0 then bay[1] else bay[3]
	return table.freeze({
		u = edge + side * (1.85 + width / 2), -- full working aisle beyond the reserve
		v = bay[4] - 1.64, -- south of the short west rack
		h = 0,
		yaw = 0,
		width = width,
		depth = 1.4,
		fieldWidth = 2,
		fieldDepth = 1.1,
	})
end

return table.freeze({
	Command = command,
	West = service(-1),
	East = service(1),
	Deck = 0.92,
	Plate = 0.012,
	Legend = 0.078,
	Corner = 0.086,
	Fascia = 0.118,
	Foot = 0.056,
	Post = 0.31,
	Setback = 0.38,
	Vents = 6,
	VentPitch = 0.032,
})
