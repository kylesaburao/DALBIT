--!strict
-- 5g's finish on every shop (DETAIL_POLISH.shop): one lit cove (Fitout.cove, its Cove light) along the shopfront under
-- the ceiling, washing it; ceiling services (I6, HWA's kinds and finishes) on X.service_lines across the depth, clear
-- of the downlights' middle row; tiling or slats behind the keeper's counter where its wall is free (X.backs); and a
-- door mat inside the opening.
--
-- Contract:
--   Polish.polish(c, kind)   builds the finish into c.m for a shop of that kind (a DETAIL_SHOPS key); Shops.build calls it
--                            after the kind's interior
-- ModuleScript at ServerStorage.DalbitContext.ShopsPolish. Mirror of studio/context/ShopsPolish.luau in the project folder.

local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit) :: DalbitBuild.Kit
local Fitout = require(DalbitBuild.Build.Fitout) :: DalbitBuild.Fitout
local Values = require(script.Parent.ShopsValues)
local Frames = require(script.Parent.ShopsFrame)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

type Ctx = Frames.Ctx

local X, G, FT, DT, ALL_DAY, fin, spread =
	Values.X, Values.G, Values.FT, Values.DT, Values.ALL_DAY, Values.fin, Values.spread
local wbox, wxy = Frames.wbox, Frames.wxy

-- 5g's finish on every shop (DETAIL_POLISH.shop): one lit cove (Fitout.cove, its Cove light) along the shopfront
-- under the ceiling, washing it; ceiling services (I6, HWA's kinds and finishes) on X.service_lines across the
-- depth, clear of the downlights' middle row; tiling or slats behind the keeper's counter where its wall is free
-- (X.backs); and a door mat inside the opening.
local SERVICE = { trim = F.HwaTrim, body = P.Hood, grille = P.Grate }
local function polish(c: Ctx, kind: string)
	local I, F_ = c.I, c.walls.front
	-- the cove: along the shop's cove wall (X.cove_walls, else the front), out into the shop; on the front, from the
	-- parked door leaves' room face (the tea shop's leaves reach the ceiling)
	local cw = X.cove_walls[kind] or "front"
	local W_ = c.walls[cw]
	local v0 = cw == "front" and D.LEAF_T or 0
	local xa, ya = wxy(c, W_, W_.u0, v0)
	local xb, yb = wxy(c, W_, W_.u1, v0)
	local xi, yi = wxy(c, W_, W_.u0, v0 + 1)
	local axis = ya == yb and "x" or "y"
	local at = axis == "x" and ya or xa
	local out = axis == "x" and (yi > ya and 1 or -1) or (xi > xa and 1 or -1)
	local lo, hi =
		axis == "x" and math.min(xa, xb) or math.min(ya, yb), axis == "x" and math.max(xa, xb) or math.max(ya, yb)
	-- the ledge and lip are fixed to the ceiling (locked); the strip and its light are not
	local cm = Instance.new("Model")
	cm.Name = "Cove"
	local _, glow = Fitout.cove(cm, axis, lo, hi, at, out, G + c.zc, fin(c.S.ceiling))
	Kit.dayNight(glow, ALL_DAY)
	for _, p in cm:GetChildren() do
		if p ~= glow then
			Kit.structural(p)
		end
	end
	cm.Parent = c.m
	-- the services
	local n = math.max(1, math.floor((I.a1 - I.a0) / X.service_pitch))
	local k = 0
	for _, q in X.service_lines do
		local d = I.d0 + (I.d1 - FT - I.d0) * q
		for _, a in spread(I.a0 + FT, I.a1 - FT, n) do
			k += 1
			local x, y = c.pt(a, d)
			Fitout.ceilingService(c.m, X.services[(k - 1) % #X.services + 1], x, y, G + c.zc, SERVICE)
		end
	end
	-- behind the counter
	local bk = X.backs[kind]
	if bk then
		local w = c.walls[bk.wall]
		local u0, u1 = bk.full and w.u0 or c.counter.u0, bk.full and w.u1 or c.counter.u1
		local z0 = c.zf + Plan.COUNTER_Z
		local z1 = bk.z1 and c.zf + c.S[bk.z1[1]][bk.z1[2]] or z0 + X.tile_h
		if bk.slats then
			local sl = bk.slats
			local nsl = math.max(1, math.floor((u1 - u0) / sl.pitch))
			for _, u in spread(u0, u1, nsl) do
				Kit.structural(wbox(c, w, "Slat", u - sl.w / 2, 0, z0, u + sl.w / 2, sl.t, z1, fin(sl.finish)))
			end
		else
			local nu = math.max(1, math.floor((u1 - u0) / X.tile))
			local nz = math.max(1, math.floor((z1 - z0) / X.tile))
			local tu, tz = (u1 - u0) / nu, (z1 - z0) / nz
			for i = 0, nu - 1 do
				for j = 0, nz - 1 do
					-- named as the floor tiles: a JOINT grout joint between pieces, not a run (the joints gate's Tile)
					Kit.structural(
						wbox(
							c,
							w,
							"Tile",
							u0 + i * tu + D.JOINT / 2,
							0,
							z0 + j * tz + D.JOINT / 2,
							u0 + (i + 1) * tu - D.JOINT / 2,
							DT,
							z0 + (j + 1) * tz - D.JOINT / 2,
							fin(bk.tiles)
						)
					)
				end
			end
		end
	end
	-- the door mat inside the opening
	wbox(c, F_, "Mat", I.door[1], 0, c.zf, I.door[2], X.mat[2], c.zf + D.MAT_T, F.Mat)
end

return table.freeze({
	polish = polish,
})
