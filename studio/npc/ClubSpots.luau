-- ECLIPSE's dance pit and its dancing spots (phases 6e and 6a), shared by every NPC script that dances there
-- (ClubLife's dancers, the house's club customers), so they reserve the same spots by the same keys in Claims. Pure
-- Luau: no Roblox API; the caller passes Plan, a plan-to-world mapping (Kit.world) and its values (SpotInset,
-- SpotSpacing: Kit.ClubLife's), so the offline tests drive it.
--
-- The pit is DANCE, PIT_DEPTH under the lower floor; its floor is DANCE inside its DANCE_STEP-wide step. The spots are
-- on a SpotSpacing grid from the pit's centre, inside the floor's oval SpotInset in from its edges: column by column
-- from the west (plan x), each column from the south (plan y), and keyed "Pit:" .. index in that order.
--
--   ClubSpots.pit(plan)                 -- { x, y (the pit's centre), z (its floor's height), floor = { x0, y0, x1, y1 } }
--   ClubSpots.grid(rect, inset, spacing) -- plan points { x, y } on the grid inside rect's oval, in spot order
--   ClubSpots.spots(plan, world, cfg)   -- the spots as world points, world(x, y, z) for each grid point on the pit floor
--   ClubSpots.key(i)                    -- spot i's key in Claims
-- The VIP floor (phase 5q): ECLIPSE's VIP ledge's open floor between its booths and its rail stools, a small dancing
-- platform. Its spots are on a SpotSpacing grid over cfg.VipFloor (a plan rect of spot centres, Kit.ClubLife's, from
-- Plan's VIP data), row by row from the south (plan y), each row from the west, skipping the columns inside cfg.VipLane
-- (the players' walk from the ledge's gap in the rail), on the ledge's top (Z_LOWER plus VIP_RISE); keyed "Vip:" ..
-- index in that order. The runtime drops those within cfg.VipClear of a seat's approach (clearOf).
--
--   ClubSpots.vipGrid(rect, lane, spacing) -- plan points { x, y } on the grid over rect, outside lane { x0, x1 }
--   ClubSpots.vipSpots(plan, world, cfg)   -- the VIP spots as world points
--   ClubSpots.vipKey(i)                    -- VIP spot i's key in Claims
--   ClubSpots.clearOf(points, avoid, gap)  -- { [i] = true } for the points (with X and Z) further than gap across
--                                          -- the floor from every avoid point
-- Mirror of studio/npc/ClubSpots.luau in the project folder.
local ClubSpots = {}

function ClubSpots.pit(plan): { x: number, y: number, z: number, floor: { number } }
	local dn, st = plan.DANCE, plan.DANCE_STEP
	return {
		x = (dn[1] + dn[3]) / 2,
		y = (dn[2] + dn[4]) / 2,
		z = plan.Z_LOWER - plan.PIT_DEPTH,
		floor = { dn[1] + st, dn[2] + st, dn[3] - st, dn[4] - st },
	}
end

function ClubSpots.grid(rect: { number }, inset: number, spacing: number): { { number } }
	local cx, cy = (rect[1] + rect[3]) / 2, (rect[2] + rect[4]) / 2
	local a = (rect[3] - rect[1]) / 2 - inset
	local b = (rect[4] - rect[2]) / 2 - inset
	local s = spacing
	local out = {}
	for i = -math.floor(a / s), math.floor(a / s) do
		for j = -math.floor(b / s), math.floor(b / s) do
			local dx, dy = i * s, j * s
			if (dx / a) ^ 2 + (dy / b) ^ 2 <= 1 then
				table.insert(out, { cx + dx, cy + dy })
			end
		end
	end
	return out
end

function ClubSpots.spots(plan, world: (number, number, number) -> any, cfg): { any }
	local pit = ClubSpots.pit(plan)
	local out = {}
	for _, p in ClubSpots.grid(pit.floor, cfg.SpotInset, cfg.SpotSpacing) do
		table.insert(out, world(p[1], p[2], pit.z))
	end
	return out
end

function ClubSpots.key(i: number): string
	return "Pit:" .. i
end

function ClubSpots.vipGrid(rect: { number }, lane: { number }, spacing: number): { { number } }
	local out = {}
	local y = rect[2]
	while y <= rect[4] do
		local x = rect[1]
		while x <= rect[3] do
			if x <= lane[1] or x >= lane[2] then
				table.insert(out, { x, y })
			end
			x += spacing
		end
		y += spacing
	end
	return out
end

function ClubSpots.vipSpots(plan, world: (number, number, number) -> any, cfg): { any }
	local z = plan.Z_LOWER + plan.VIP_RISE
	local out = {}
	for _, p in ClubSpots.vipGrid(cfg.VipFloor, cfg.VipLane, cfg.SpotSpacing) do
		table.insert(out, world(p[1], p[2], z))
	end
	return out
end

function ClubSpots.vipKey(i: number): string
	return "Vip:" .. i
end

function ClubSpots.clearOf(points: { any }, avoid: { any }, gap: number): { [number]: boolean }
	local out = {}
	for i, p in points do
		local clear = true
		for _, a in avoid do
			local dx, dz = p.X - a.X, p.Z - a.Z
			if dx * dx + dz * dz <= gap * gap then
				clear = false
				break
			end
		end
		if clear then
			out[i] = true
		end
	end
	return out
end

return ClubSpots
