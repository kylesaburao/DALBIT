--!strict
-- MixLineSpot: where the DJ line's console prompt stands, in plan studs (x east, y north, z up). Pure Luau, no Roblox API; the
-- Plan values and the gap come in. The prompt's part stands MixLineConfig.Prompt.FrontGap out from the console's hall-facing edge
-- (Plan.DJ_CONSOLE's high plan y edge, the brass line's side, toward Plan.DJ_FRONT), on the console's centre line, at a standing
-- avatar's middle above the hall floor (Plan.Z_MAIN + Plan.AVATAR_H / 2), so a player in the line reaches it at chest height.
--   MixLineSpot.prompt(plan, gap) -> Point3              the prompt's plan point { x, y, z }; Kit.world maps it to the world
--   MixLineSpot.reach(plan, gap, at, floorZ) -> number   the 3D distance from a player standing at the plan point at { x, y } on
--                                                        a floor at floorZ (their middle at floorZ + Plan.AVATAR_H / 2) to it
--   MixLineSpot.stand(plan, side, offset) -> Stand       where a player who takes the decks stands (dj-workflow.md section 1): the
--       DJ (side Side.Spot) at Plan.DJ_SPOT behind the console, facing Plan.DJ_FRONT (the decks and the hall); a back to back guest
--       `offset` studs (MixConfig.B2b.GuestOffsetStuds) to the DJ's own left (Side.Left) or right (Side.Right), square to that
--       facing and facing the same way. Both on the hall floor (Plan.Z_MAIN); the runtime maps the points through Kit.world and
--       stands the character's feet on `at`
--   MixLineSpot.Side                                      frozen { Spot = 0, Left = -1, Right = 1 }: the step's sign to the right
-- Types: PlanLike, StandPlan, Point3, Stand. ModuleScript at ReplicatedStorage.DalbitMix.MixLineSpot. Tests:
-- tests/mix_line_spot.luau, tests/mix_line_stand.luau.
export type PlanLike = { DJ_CONSOLE: { number }, Z_MAIN: number, AVATAR_H: number }
export type StandPlan = { DJ_SPOT: { number }, DJ_FRONT: { number }, Z_MAIN: number }
export type Point3 = { number }
-- a standing place on the floor: the feet's plan point and a plan point at the same level that the player faces
export type Stand = { at: Point3, face: Point3 }

local MixLineSpot = {}

MixLineSpot.Side = table.freeze({ Spot = 0, Left = -1, Right = 1 })

-- a standing avatar's middle above the floor it stands on
local function middle(plan: PlanLike, floorZ: number): number
	return floorZ + plan.AVATAR_H / 2
end

function MixLineSpot.prompt(plan: PlanLike, gap: number): Point3
	local rect = plan.DJ_CONSOLE
	return { (rect[1] + rect[3]) / 2, rect[4] + gap, middle(plan, plan.Z_MAIN) }
end

function MixLineSpot.reach(plan: PlanLike, gap: number, at: { number }, floorZ: number): number
	local p = MixLineSpot.prompt(plan, gap)
	local dx, dy, dz = p[1] - at[1], p[2] - at[2], p[3] - middle(plan, floorZ)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function MixLineSpot.stand(plan: StandPlan, side: number, offset: number): Stand
	local spot, front = plan.DJ_SPOT, plan.DJ_FRONT
	local dx, dy = front[1] - spot[1], front[2] - spot[2]
	local length = math.sqrt(dx * dx + dy * dy)
	local fx, fy = dx / length, dy / length
	-- the player's right, facing (fx, fy) with x east and y north, is (fy, -fx)
	local x, y = spot[1] + fy * offset * side, spot[2] - fx * offset * side
	return { at = { x, y, plan.Z_MAIN }, face = { x + dx, y + dy, plan.Z_MAIN } }
end

return table.freeze(MixLineSpot)
