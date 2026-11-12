--!strict
-- The stadium's DJ front lights' stands (brief 53 items 3 and 14): the DJ stand each front light lights, and its part in
-- the stage the server publishes (Kit.ShowVenueAttr's DjSet and DjStand). Pure Luau, plain numbers and tables, so StadiumDjLights runs
-- it on each client and the offline test (studio/club/tests/stadium_dj_stands.luau) drives it on the real plan.
--   StadiumDjStands.ROLE   -- a light's part: Play (the stand playing at the stage's set), Dark (another stand there),
--                          -- Idle (a stand at the set the stage isn't at)
--   StadiumDjStands.spotsOf(plan) -> Spots?
--       -- the venue plan's Production.Spots when it has both Sets and Floor.Centre; nil without
--   StadiumDjStands.planXY(worldX, worldZ) -> (x, y)
--       -- a world point's plan x and y (Kit.world's inverse across: x = X, y = -Z)
--   StadiumDjStands.standAt(x, y, spots) -> (set?, stand?)
--       -- the stand whose bearing about spots.Floor.Centre is nearest the plan point (x, y)'s: its set's plan Set number
--       -- and its index in that set's Stands; nil with no stand. A front light sits on the counter facet whose middle is
--       -- nearest its stand's bearing (seoul_stadium_djgear's _counter), so its part's centre maps back to that stand
--   StadiumDjStands.role(set, stand, stageSet, stageStand) -> Role
--       -- the part of the light at (set, stand) for the stage (stageSet, stageStand)
--   StadiumDjStands.roleAmong(set, stand, stageSet, stageStands) -> Role
--       -- the same with several stands playing at the stage's set (a player DJ between two, brief 61 item 148): Play at
--       -- any of them, else its part (Dark at that set with none playing listed: no stand there plays)
-- spots is the venue plan's Production.Spots (SeoulShowPlan's). Owns no state.
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumDjStands. Mirror of studio/club/client/StadiumDjStands.luau.

export type Point = { x: number, y: number }
export type Set = { Set: number, Stands: { Point } }
export type Spots = { Sets: { Set }, Floor: { Centre: Point } }
export type Role = string
-- a venue plan module's fields read here (SeoulShowPlan's), each checked as it is read
export type Plan = { Production: { Spots: { Sets: { Set }?, Floor: { Centre: Point? }? }? }? }

local StadiumDjStands = {}

StadiumDjStands.ROLE = table.freeze({ Play = "play", Dark = "dark", Idle = "idle" })

local TAU = 2 * math.pi

-- the angle between two bearings, radians in [0, pi]
local function apart(a: number, b: number): number
	local d = (a - b) % TAU
	return math.min(d, TAU - d)
end

function StadiumDjStands.spotsOf(plan: Plan?): Spots?
	local production = if plan ~= nil then plan.Production else nil
	local spots = if production ~= nil then production.Spots else nil
	if spots == nil then
		return nil
	end
	local sets, floor = spots.Sets, spots.Floor
	local centre = if floor ~= nil then floor.Centre else nil
	if sets == nil or centre == nil then
		return nil
	end
	return { Sets = sets, Floor = { Centre = centre } }
end

function StadiumDjStands.planXY(worldX: number, worldZ: number): (number, number)
	return worldX, -worldZ
end

function StadiumDjStands.standAt(x: number, y: number, spots: Spots): (number?, number?)
	local centre = spots.Floor.Centre
	local bearing = math.atan2(y - centre.y, x - centre.x)
	local bestSet, bestStand, best = nil, nil, math.huge
	for _, set in spots.Sets do
		for i, p in set.Stands do
			local d = apart(bearing, math.atan2(p.y - centre.y, p.x - centre.x))
			if d < best then
				bestSet, bestStand, best = set.Set, i, d
			end
		end
	end
	return bestSet, bestStand
end

function StadiumDjStands.role(set: number, stand: number, stageSet: number, stageStand: number): Role
	if set ~= stageSet then
		return StadiumDjStands.ROLE.Idle
	end
	return if stand == stageStand then StadiumDjStands.ROLE.Play else StadiumDjStands.ROLE.Dark
end

function StadiumDjStands.roleAmong(set: number, stand: number, stageSet: number, stageStands: { number }): Role
	if set ~= stageSet then
		return StadiumDjStands.ROLE.Idle
	end
	return if table.find(stageStands, stand) ~= nil then StadiumDjStands.ROLE.Play else StadiumDjStands.ROLE.Dark
end

return table.freeze(StadiumDjStands)
