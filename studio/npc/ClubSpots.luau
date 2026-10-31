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
--   ClubSpots.booth(plan)               -- the DJ booth's plan point { x, y }: the club console's (DJ_CLUB) centre
--   ClubSpots.nearBooth(plan, cfg, share) -- the set { [i] = true } of the share of the spots (rounded up, one at
--       least) nearest the booth on plan, ties to the lower index: where the experienced clubbers dance (Clubbers)
-- The VIP floor (phase 5q): ECLIPSE's VIP ledge's lit dance inlay (Plan.CLUB_VIP_DANCE), a small dancing platform
-- between its booths and its rail stools. Its spots are the inlay's tile centres (Plan.CLUB_VIP_DANCE_SPOTS), in Plan's
-- order, on the ledge's top (Z_LOWER plus VIP_RISE); keyed "Vip:" .. index in that order.
--
--   ClubSpots.vipSpots(plan, world, points) -- the VIP spots as world points; with points (plan points on the ledge,
--       e.g. Kit.Celeb.ClubStands.at), those instead, on the same top
--   ClubSpots.vipKey(i)                 -- VIP spot i's key in Claims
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

function ClubSpots.booth(plan): { number }
	local dj = plan.DJ_CLUB
	return { (dj[1] + dj[3]) / 2, (dj[2] + dj[4]) / 2 }
end

function ClubSpots.nearBooth(plan, cfg, share: number): { [number]: boolean }
	local b = ClubSpots.booth(plan)
	local points = ClubSpots.grid(ClubSpots.pit(plan).floor, cfg.SpotInset, cfg.SpotSpacing)
	local order, dist = {}, {}
	for i, p in points do
		order[i] = i
		dist[i] = math.sqrt((p[1] - b[1]) ^ 2 + (p[2] - b[2]) ^ 2)
	end
	table.sort(order, function(i, j)
		if dist[i] ~= dist[j] then
			return dist[i] < dist[j]
		end
		return i < j
	end)
	local out = {}
	for k = 1, math.min(#order, math.max(1, math.ceil(#order * share))) do
		out[order[k]] = true
	end
	return out
end

function ClubSpots.vipSpots(plan, world: (number, number, number) -> any, points: { { number } }?): { any }
	local z = plan.Z_LOWER + plan.VIP_RISE
	local out = {}
	for _, p in points or plan.CLUB_VIP_DANCE_SPOTS do
		table.insert(out, world(p[1], p[2], z))
	end
	return out
end

function ClubSpots.vipKey(i: number): string
	return "Vip:" .. i
end

return ClubSpots
