--!strict
-- Shared solid pans for the GUST gallery. Build detached in the study's
-- unscaled metre dimensions. The first box fixes the local axes before the
-- union stretches across U. The stock is continuous even through the curves.
local N = require("./DataCentreNative")
local S = require("./DataCentreKitSuspension")
local Union = require("./DataCentreUnion")
local Kit, SCALE = N.Kit, N.MetresPerStud
local BOTH = table.freeze({ -1, 1 })

local function slab(
	parent: Instance,
	name: string,
	low: number,
	high: number,
	length: number,
	width: number,
	radius: number,
	finish: N.Finish,
	opts: N.Options?
): BasePart
	local stock = Instance.new("Folder")
	local x, y = (width / 2 - radius) / SCALE, (length / 2 - radius) / SCALE
	local w, l, r = width / SCALE, length / SCALE, radius / SCALE
	local h = (high - low) / SCALE
	local parts: { BasePart } = {
		Kit.boxAt(stock, name, 0, 0, 0, w, 2 * y, h, 0, finish, opts),
		Kit.boxAt(stock, name, 0, 0, 0, 2 * x, l, h, 0, finish, opts),
	}
	for _, u in BOTH do
		for _, v in BOTH do
			table.insert(parts, Kit.cylinder(stock, name, u * x, v * y, -h / 2, h / 2, r, finish, opts))
		end
	end
	parts[1].CanQuery = parts[1].CanCollide
	local result = Union.join(parts)
	stock:Destroy()
	local centre = N.Plan.gallery_origin
	result.Size = Vector3.new(w * S.Stretch, h, l)
	result.CFrame = N.cf(centre[1], centre[2], (low + high) / 2)
	result.Parent = parent
	return result
end

return table.freeze({ slab = slab })
