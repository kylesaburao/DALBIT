--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the silhouette haze's field (brief 18 item 50).
--   RaveHaze.hazeField(x0, z0, x1, z1, pit, cell, spread, skip)
--                               -- the silhouette haze's field over the club's plan
-- ClubRave re-exports it (ClubRig's rave hook reads it). Pure: plain numbers and tables.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveHaze. Mirror of studio/club/client/RaveHaze.luau in the project
-- folder.
local RaveHaze = {}

-- The club's plan x0..x1 by z0..z1 (world X and Z) cut into columns about `cell` studs square, each with its weight: 1
-- over the pit (pit = { x0, z0, x1, z1 }), falling as exp(-d / spread) with the plan distance d of the column's middle
-- from the pit, so the haze thins into the room with no edge; a column whose middle is in `skip` (the same form: the
-- vestibule) is left out. Each column { x, z, sx, sz, w }: its middle, its size and its weight.
function RaveHaze.hazeField(
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	pit: { number },
	cell: number,
	spread: number,
	skip: { number }?
): { { number } }
	local nx, nz = math.max(1, math.round((x1 - x0) / cell)), math.max(1, math.round((z1 - z0) / cell))
	local sx, sz = (x1 - x0) / nx, (z1 - z0) / nz
	local out = {}
	for i = 0, nx - 1 do
		for k = 0, nz - 1 do
			local x, z = x0 + (i + 1 / 2) * sx, z0 + (k + 1 / 2) * sz
			local inSkip = skip ~= nil and x > skip[1] and x < skip[3] and z > skip[2] and z < skip[4]
			if not inSkip then
				local dx = math.max(pit[1] - x, 0, x - pit[3])
				local dz = math.max(pit[2] - z, 0, z - pit[4])
				table.insert(out, { x, z, sx, sz, math.exp(-math.sqrt(dx * dx + dz * dz) / spread) })
			end
		end
	end
	return out
end

return table.freeze(RaveHaze)
