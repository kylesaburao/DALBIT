--!strict
-- Shoes follow the side of the fitted lobby doors occupied by the root.
-- TowerSound supplies signed U,V only inside the upper GUST envelope.
-- All coordinates here are metres above or along the residence floor.
export type Core = {
	halfU: number,
	halfV: number,
	portalHalfV: number,
	portalTop: number,
	portalLeafInnerU: number,
	portalLeafOuterU: number,
}
type Basins = typeof(require(game.ReplicatedStorage.DalbitShared.Residence93StructurePlan).basins)
export type Mode = "Worn" | "Barefoot"
export type Zone = "Outside" | "Threshold" | "Apartment"

local M = table.freeze({ Worn = "Worn" :: "Worn", Barefoot = "Barefoot" :: "Barefoot" })
local Z = table.freeze({
	Outside = "Outside" :: "Outside",
	Threshold = "Threshold" :: "Threshold",
	Apartment = "Apartment" :: "Apartment",
})
local NEXT: { [Mode]: { [Zone]: Mode } } = {
	[M.Worn] = { Outside = M.Worn, Threshold = M.Worn, Apartment = M.Barefoot },
	[M.Barefoot] = { Outside = M.Worn, Threshold = M.Barefoot, Apartment = M.Barefoot },
}
for _, row in NEXT do
	table.freeze(row)
end
table.freeze(NEXT)

local function zone(c: Core, arrival: number, basins: Basins, u: number?, v: number?, height: number): Zone
	if u == nil or v == nil then
		return Z.Outside
	end
	-- The envelope extends below the floor for the bathing court only.
	if height < 0 then
		for _, b in basins do
			if height >= -b.depth and u >= b.u0 and u <= b.u1 and v >= b.v0 and v <= b.v1 then
				return Z.Apartment
			end
		end
		return Z.Outside
	end

	local x, y = math.abs(u), math.abs(v)
	if x > c.halfU or y > c.halfV then
		return Z.Apartment
	end
	-- The core includes both lift banks. Only a clear opening at arrival
	-- height extends into it. Hold the prior side through the leaf depth.
	if y <= c.portalHalfV and height >= arrival and height <= c.portalTop then
		if x >= c.portalLeafOuterU then
			return Z.Apartment
		elseif x > c.portalLeafInnerU then
			return Z.Threshold
		end
	end
	return Z.Outside
end

local function transition(mode: Mode, location: Zone): Mode
	return NEXT[mode][location]
end

return table.freeze({ Mode = M, Zone = Z, zone = zone, transition = transition })
