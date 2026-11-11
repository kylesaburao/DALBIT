--!strict
-- The Hanmadang stadium's bowl as an interior zone (brief 65 answer 2: "Yes, a stadium zone";
-- Kit.Atmosphere.Interiors.Shapes.Bowl), for SkyCycle through DryZoneLive. Pure Luau, no Roblox API: the offline tests
-- (studio/sky/tests/bowlzone.luau) drive it. The bowl is read from the clients' Seoul plan (SeoulShowPlan), with no
-- geometry of its own: under the roof (the roof's dry zone's polygons, DryZone), from the dry zone's ZMin up to its
-- ZTop (the roof shell's highest point, so a camera anywhere under the shell is in) and inside the drum's glazing (the
-- production's Stands band's outer radius about the floor's centre, which leaves out the plaza under the roof's
-- overhang and the towers' lobbies past the joints).
--   BowlZone.Keys                 -- the plan's fields it reads beside DryZone.Keys' zone: plan[Production][Anchors]
--                                 -- [Centre] (x, y) and [Band][Radius], and plan[DryZone.Keys.Section]
--                                 -- [DryZone.Keys.Zone][Top]
--   BowlZone.fromPlan(plan, roof) -> (Zone?, string?)
--                                 -- the bowl from the plan and its roof's dry zone (DryZone.fromPlan's): nil and no
--                                 -- reason with no roof zone; nil and why when the plan's fields are missing or out of
--                                 -- range (a top not over ZMin, a radius not over 0)
--   BowlZone.inside(zone, x, y, z) -> boolean
--                                 -- whether world (x, y, z) is in the bowl (its edges included); never with no zone
-- ModuleScript at ReplicatedStorage.DalbitSky.BowlZone. Mirror of studio/sky/client/BowlZone.luau in the project
-- folder.
local DryZone = require("./DryZone")

local BowlZone = {}

-- a bowl: the roof's dry zone, the height it reaches up to (plan studs above the street), and the drum's circle
export type Zone = { roof: DryZone.Zone, top: number, cx: number, cy: number, radius: number }

BowlZone.Keys = table.freeze({
	Production = "Production",
	Anchors = "Anchors",
	Centre = "FloorCentre",
	Band = "Stands",
	Radius = "OuterR",
	Top = "ZTop",
})
local K = BowlZone.Keys

local function finite(v: any): boolean
	return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

-- t[key] when t is a table, else nil
local function field(t: any, key: string): any
	return if type(t) == "table" then t[key] else nil
end

function BowlZone.fromPlan(plan: any, roof: DryZone.Zone?): (Zone?, string?)
	if roof == nil then
		return nil, nil
	end
	local top = field(field(field(plan, DryZone.Keys.Section), DryZone.Keys.Zone), K.Top)
	if not finite(top) or top <= roof.zMin then
		return nil, `{DryZone.Keys.Section}.{DryZone.Keys.Zone}.{K.Top} needs a number over its ZMin`
	end
	local anchors = field(field(plan, K.Production), K.Anchors)
	local centre = field(anchors, K.Centre)
	local cx, cy = nil, nil
	if type(centre) == "table" then
		cx, cy = centre.x, centre.y
	end
	if not finite(cx) or not finite(cy) then
		return nil, `{K.Production}.{K.Anchors}.{K.Centre} needs an x and y in numbers`
	end
	local radius = field(field(anchors, K.Band), K.Radius)
	if not finite(radius) or radius <= 0 then
		return nil, `{K.Production}.{K.Anchors}.{K.Band}.{K.Radius} needs a number over 0`
	end
	return table.freeze({ roof = roof, top = top, cx = cx, cy = cy, radius = radius }), nil
end

function BowlZone.inside(zone: Zone?, x: number, y: number, z: number): boolean
	if zone == nil then
		return false
	end
	local roof = zone.roof
	local px, py, pz = DryZone.toPlan(roof.ground, x, y, z)
	if pz < roof.zMin or pz > zone.top then
		return false
	end
	local dx, dy = px - zone.cx, py - zone.cy
	if dx * dx + dy * dy > zone.radius * zone.radius then
		return false
	end
	for _, pts in roof.polygons do
		if DryZone.inside(pts, px, py) then
			return true
		end
	end
	return false
end

return table.freeze(BowlZone)
