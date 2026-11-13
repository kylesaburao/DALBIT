--!strict
-- The Hanmadang stadium's bowl as an interior zone (brief 65 answer 2: "Yes, a stadium zone";
-- Kit.Atmosphere.Interiors.Shapes.Bowl), for SkyCycle through DryZoneLive. Pure Luau, no Roblox API: the offline tests
-- (studio/sky/tests/bowlzone.luau) drive it. The bowl is read from the clients' Seoul plan (SeoulShowPlan), with no
-- geometry of its own: under the roof (the roof's polygons, which this module reads through BowlRoof, its own), from
-- the roof's ZMin up to its ZTop (the roof shell's highest point, so a camera anywhere under the shell is in) and
-- inside the drum's glazing (the production's Stands band's outer radius about the floor's centre, which leaves out the
-- plaza under the roof's overhang and the towers' lobbies past the joints).
-- The plan's fields it reads, as SeoulShowPlan types them (the anchors' names are Kit.LaserRigNames.Anchor's, the
-- rig data's, read by field as RigRows reads them): the roof at BowlRoof.Keys' path (BowlRoof.fromPlan's fields and
-- its ZTop), Production.Anchors.FloorCentre's x and y and Production.Anchors.Stands.OuterR.
--   BowlZone.fromPlan(plan) -> (Zone?, string?)
--                                 -- the bowl from the plan: nil and no reason when the plan has no roof; nil and why
--                                 -- when the roof is malformed (BowlRoof.fromPlan's reason) or the plan's fields are
--                                 -- missing or out of range (a top not over ZMin, a radius not over 0)
--   BowlZone.inside(zone, x, y, z) -> boolean
--                                 -- whether world (x, y, z) is in the bowl (its edges included); never with no zone
-- ModuleScript at ReplicatedStorage.DalbitSky.BowlZone. Mirror of studio/sky/client/BowlZone.luau in the project
-- folder.
local BowlRoof = require("./BowlRoof")

local BowlZone = {}

-- a bowl: the roof, the height it reaches up to (plan studs above the street), and the drum's circle
export type Zone = { roof: BowlRoof.Zone, top: number, cx: number, cy: number, radius: number }

local function finite(v: any): boolean
	return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

-- t when it is a table, else nil, so a missing level of the plan reads as nil
local function tableOf(t: any): any
	return if type(t) == "table" then t else nil
end

function BowlZone.fromPlan(plan: any): (Zone?, string?)
	local roof, why = BowlRoof.fromPlan(plan)
	if roof == nil then
		return nil, why
	end
	local p = tableOf(plan)
	local section = tableOf(if p ~= nil then p[BowlRoof.Keys.Section] else nil)
	local data = tableOf(if section ~= nil then section[BowlRoof.Keys.Zone] else nil)
	local top = if data ~= nil then data.ZTop else nil
	if not finite(top) or top <= roof.zMin then
		return nil, `{BowlRoof.Keys.Section}.{BowlRoof.Keys.Zone}.ZTop needs a number over its ZMin`
	end
	local production = tableOf(if p ~= nil then p.Production else nil)
	local anchors = tableOf(if production ~= nil then production.Anchors else nil)
	local centre = tableOf(if anchors ~= nil then anchors.FloorCentre else nil)
	local cx, cy = if centre ~= nil then centre.x else nil, if centre ~= nil then centre.y else nil
	if not finite(cx) or not finite(cy) then
		return nil, "Production.Anchors.FloorCentre needs an x and y in numbers"
	end
	local stands = tableOf(if anchors ~= nil then anchors.Stands else nil)
	local radius = if stands ~= nil then stands.OuterR else nil
	if not finite(radius) or radius <= 0 then
		return nil, "Production.Anchors.Stands.OuterR needs a number over 0"
	end
	return table.freeze({ roof = roof, top = top, cx = cx, cy = cy, radius = radius }), nil
end

function BowlZone.inside(zone: Zone?, x: number, y: number, z: number): boolean
	if zone == nil then
		return false
	end
	local roof = zone.roof
	local px, py, pz = BowlRoof.toPlan(roof.ground, x, y, z)
	if pz < roof.zMin or pz > zone.top then
		return false
	end
	local dx, dy = px - zone.cx, py - zone.cy
	if dx * dx + dy * dy > zone.radius * zone.radius then
		return false
	end
	for _, pts in roof.polygons do
		if BowlRoof.inside(pts, px, py) then
			return true
		end
	end
	return false
end

return table.freeze(BowlZone)
