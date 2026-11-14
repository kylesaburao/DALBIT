--!strict
-- The built city's footprints and tops for the player-flown sky car's limits (brief 69 item 28: "To the city's edge,
-- just above the tallest top"), from the context's plans as passed in. Pure Luau, no Roblox API; the plan-to-world
-- mapping comes in as a function (Kit.world's, on the server), so the offline test runs it on the real plans.
--   SkyCarCity.read(city, world) -> (boxes, tops, street)
--       city.towers: ContextPlan.TOWERS (each c = plan centre {x, y}, s = plan size {x, y}, top = plan z above the
--         datum): a footprint box per tower, c -+ s / 2, and its top
--       city.own: ContextPlan.OWN, the junction's own tower: its top plus its mast, a top alone (its footprint is in
--         the development's bounds)
--       city.seoul: SeoulPlan.Root's bounds {x0, y0, x1, y1} (plan), the development the bays stand in, or nil where
--         the context holds no SeoulPlan. Its towers (NEEDLE the tallest, studio/context/seoul_tower_needle_spec.py)
--         top out far below the context's tallest, so it gives a footprint and no top
--       city.ground: ContextPlan.GROUND_Z, the street's plan z
--       world(x, y, z) -> (X, Y, Z): the plan point's world position (plan y north is world -Z)
--     boxes are world X and Z boxes (SkyCarFlight.Box), tops world heights, street the street's world height.
-- The towers' crowns, lanterns and finials stand under their plan top (studio/context/Context.luau builds each from
-- top - its height), and the junction's mast above OWN.top, so the tops are the built tips.
-- Types: City.
-- Test: tests/skycar_city.luau. ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarCity. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarCity.luau.
local SkyCarFlight = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarFlight")

type Box = SkyCarFlight.Box

export type Tower = { c: { number }, s: { number }, top: number }
export type City = {
	towers: { Tower },
	own: { top: number, mast: number },
	seoul: { number }?,
	ground: number,
}
export type World = (x: number, y: number, z: number) -> (number, number, number)

local SkyCarCity = {}

-- the world box of the plan rectangle x0..x1, y0..y1
local function box(world: World, x0: number, y0: number, x1: number, y1: number): Box
	local ax, _, az = world(x0, y0, 0)
	local bx, _, bz = world(x1, y1, 0)
	return { minX = math.min(ax, bx), maxX = math.max(ax, bx), minZ = math.min(az, bz), maxZ = math.max(az, bz) }
end

function SkyCarCity.read(city: City, world: World): ({ Box }, { number }, number)
	local boxes, tops = {}, {}
	for _, t in city.towers do
		local hx, hy = t.s[1] / 2, t.s[2] / 2
		table.insert(boxes, box(world, t.c[1] - hx, t.c[2] - hy, t.c[1] + hx, t.c[2] + hy))
		local _, y = world(t.c[1], t.c[2], t.top)
		table.insert(tops, y)
	end
	local _, ownTop = world(0, 0, city.own.top + city.own.mast)
	table.insert(tops, ownTop)
	local seoul = city.seoul
	if seoul ~= nil then
		table.insert(boxes, box(world, seoul[1], seoul[2], seoul[3], seoul[4]))
	end
	local _, street = world(0, 0, city.ground)
	return boxes, tops, street
end

return table.freeze(SkyCarCity)
