--!strict
-- MixLineSpot: where the DJ line's console prompt stands, in plan studs (x east, y north, z up). Pure Luau, no Roblox API; the
-- Plan values and the gap come in. The prompt's part stands MixLineConfig.Prompt.FrontGap out from the console's hall-facing edge
-- (Plan.DJ_CONSOLE's high plan y edge, the brass line's side, toward Plan.DJ_FRONT), on the console's centre line, at a standing
-- avatar's middle above the hall floor (Plan.Z_MAIN + Plan.AVATAR_H / 2), so a player in the line reaches it at chest height.
--   MixLineSpot.prompt(plan, gap) -> Point3              the prompt's plan point { x, y, z }; Kit.world maps it to the world
--   MixLineSpot.reach(plan, gap, at, floorZ) -> number   the 3D distance from a player standing at the plan point at { x, y } on
--                                                        a floor at floorZ (their middle at floorZ + Plan.AVATAR_H / 2) to it
-- Types: PlanLike, Point3. ModuleScript at ReplicatedStorage.DalbitMix.MixLineSpot. Test: tests/mix_line_spot.luau.
export type PlanLike = { DJ_CONSOLE: { number }, Z_MAIN: number, AVATAR_H: number }
export type Point3 = { number }

local MixLineSpot = {}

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

return table.freeze(MixLineSpot)
