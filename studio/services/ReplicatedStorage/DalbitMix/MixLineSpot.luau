--!strict
-- MixLineSpot: where the DJ line's console prompt stands, in plan studs (x east, y north, z up). Pure Luau, no Roblox API; the
-- Plan values and the gap come in. The prompt's part stands MixLineConfig.Prompt.FrontGap out from the console's hall-facing edge
-- (Plan.DJ_CONSOLE's high plan y edge, the brass line's side, toward Plan.DJ_FRONT), on the console's centre line, at a standing
-- avatar's middle above the hall floor (Plan.Z_MAIN + Plan.AVATAR_H / 2), so a player in the line reaches it at chest height.
--   MixLineSpot.prompt(plan, gap) -> Point3              the prompt's plan point { x, y, z }; Kit.world maps it to the world
--   MixLineSpot.reach(plan, gap, at, floorZ) -> number   the 3D distance from a player standing at the plan point at { x, y } on
--                                                        a floor at floorZ (their middle at floorZ + Plan.AVATAR_H / 2) to it
--   MixLineSpot.stand(plan, side, offsets) -> Stand      where a player at the decks stands (dj-workflow.md sections 1 and 2): the
--       DJ (Side.Spot) at Plan.DJ_SPOT behind the console, facing Plan.DJ_FRONT (the decks and the hall); a back to back guest
--       offsets.side studs (MixConfig.B2b.GuestOffsetStuds) to the DJ's own left (Side.Left) or right (Side.Right), square to that
--       facing and facing the same way. At a handover the outgoing DJ stands offsets.rear studs (MixConfig.Handover.RearStuds)
--       behind DJ_SPOT, away from DJ_FRONT (Side.Rear), and an outgoing guest as far behind their side's point (Side.RearLeft,
--       Side.RearRight), all facing the decks. Every point is on the hall floor (Plan.Z_MAIN); the runtime maps the points
--       through Kit.world and stands the character's feet on `at`
--   MixLineSpot.Side                                      frozen names: Spot, Left, Right, Rear, RearLeft, RearRight
-- Types: PlanLike, StandPlan, Point3, Stand, SideName, Offsets. ModuleScript at ReplicatedStorage.DalbitMix.MixLineSpot. Tests:
-- tests/mix_line_spot.luau, tests/mix_line_stand.luau.
export type PlanLike = { DJ_CONSOLE: { number }, Z_MAIN: number, AVATAR_H: number }
export type StandPlan = { DJ_SPOT: { number }, DJ_FRONT: { number }, Z_MAIN: number }
export type Point3 = { number }
-- a standing place on the floor: the feet's plan point and a plan point at the same level that the player faces
export type Stand = { at: Point3, face: Point3 }
export type SideName = "Spot" | "Left" | "Right" | "Rear" | "RearLeft" | "RearRight"
-- the steps from DJ_SPOT: `side` studs to a guest's side, `rear` studs back at a handover
export type Offsets = { side: number, rear: number }

local MixLineSpot = {}

MixLineSpot.Side = table.freeze({
	Spot = "Spot" :: "Spot",
	Left = "Left" :: "Left",
	Right = "Right" :: "Right",
	Rear = "Rear" :: "Rear",
	RearLeft = "RearLeft" :: "RearLeft",
	RearRight = "RearRight" :: "RearRight",
})

-- each side's steps from DJ_SPOT: `right` offsets.side steps to the DJ's right (negative to the left), `back` offsets.rear steps
-- away from DJ_FRONT
type Step = { right: number, back: number }
local STEPS: { [SideName]: Step } = table.freeze({
	Spot = { right = 0, back = 0 },
	Left = { right = -1, back = 0 },
	Right = { right = 1, back = 0 },
	Rear = { right = 0, back = 1 },
	RearLeft = { right = -1, back = 1 },
	RearRight = { right = 1, back = 1 },
})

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

function MixLineSpot.stand(plan: StandPlan, side: SideName, offsets: Offsets): Stand
	local spot, front = plan.DJ_SPOT, plan.DJ_FRONT
	local dx, dy = front[1] - spot[1], front[2] - spot[2]
	local length = math.sqrt(dx * dx + dy * dy)
	local fx, fy = dx / length, dy / length
	local step = STEPS[side]
	local right, back = offsets.side * step.right, offsets.rear * step.back
	-- the player's right, facing (fx, fy) with x east and y north, is (fy, -fx); back is (-fx, -fy)
	local x, y = spot[1] + fy * right - fx * back, spot[2] - fx * right - fy * back
	return { at = { x, y, plan.Z_MAIN }, face = { x + dx, y + dy, plan.Z_MAIN } }
end

return table.freeze(MixLineSpot)
