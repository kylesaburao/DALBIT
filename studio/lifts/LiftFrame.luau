--!strict
-- A lift bank's frame (brief 64 item 30.3): the turn and pivot a tower bank is laid out in. Every number of the bank's
-- geometry (its wall, doors, shafts, cars, call panel, directory plate and staff teleports) is given in the frame's local
-- plan coordinates, the unturned layout across local plan x; the built world point is pivot + rotate(turn)(local -
-- pivot). turn is in degrees, counter-clockwise seen from above (plan x toward plan y), as Kit.yaw reads a plan yaw; the
-- pivot is a plan point { x, y }. Plan z is never turned. LiftGeometry's arithmetic runs in the local frame; the runtime
-- turns its numbers into world points through toWorld (placing) and a body's world point into local through toLocal
-- (reading), and every built bank model by the frame's yaw about its pivot (LiftParts.turn). Pure Luau: no Roblox API,
-- so the offline tests drive it (studio/lifts/tests/liftframe.luau).
--   LiftFrame.IDENTITY                     -- the unturned frame (turn 0): every point is its own
--   LiftFrame.new(turn, pivot) -> Frame     -- a frame (pivot copied)
--   LiftFrame.isIdentity(frame) -> boolean  -- whether its turn is 0, so it moves nothing
--   LiftFrame.toWorld(frame, p) -> Point    -- a local plan point { x, y } as its world plan point
--   LiftFrame.toLocal(frame, p) -> Point    -- a world plan point as the frame's local point (toWorld's inverse)
--   LiftFrame.sample caches one position by plate and bank frame for one rescue pass
--   LiftFrame.yaw(frame, deg) -> number     -- a local plan yaw (degrees) as its world yaw
--   LiftFrame.problem(turn, pivot) -> string?   -- why a turn and pivot are not a frame, or nil when they are
-- An identity frame returns each point's own numbers, never through the pivot's arithmetic, so an unturned bank's
-- numbers stay exactly its own.
-- Types: Frame, Pivot, Point.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftFrame. Mirror of studio/lifts/LiftFrame.luau in the project
-- folder.
local LiftFrame = {}

-- a plan point { x, y } (LiftGeometry.Point's shape)
export type Point = { number }
-- the frame's pivot: a plan point by name
export type Pivot = { x: number, y: number }
export type Frame = { turn: number, pivot: Pivot }

local NUMBER, TABLE = "number", "table"

LiftFrame.IDENTITY = table.freeze({ turn = 0, pivot = table.freeze({ x = 0, y = 0 }) }) :: Frame

function LiftFrame.new(turn: number, pivot: Pivot): Frame
	return { turn = turn, pivot = { x = pivot.x, y = pivot.y } }
end

function LiftFrame.isIdentity(frame: Frame): boolean
	return frame.turn == 0
end

-- p turned by deg degrees about the frame's pivot
local function turned(frame: Frame, p: Point, deg: number): Point
	local t = math.rad(deg)
	local c, s = math.cos(t), math.sin(t)
	local px, py = frame.pivot.x, frame.pivot.y
	local dx, dy = p[1] - px, p[2] - py
	return { px + c * dx - s * dy, py + s * dx + c * dy }
end

function LiftFrame.toWorld(frame: Frame, p: Point): Point
	if LiftFrame.isIdentity(frame) then
		return { p[1], p[2] }
	end
	return turned(frame, p, frame.turn)
end

function LiftFrame.toLocal(frame: Frame, p: Point): Point
	if LiftFrame.isIdentity(frame) then
		return { p[1], p[2] }
	end
	return turned(frame, p, -frame.turn)
end

export type Samples<P> = { [P]: { point: Point, z: number, localPoints: { [Frame]: Point } } }

function LiftFrame.sample<P, V>(
	samples: Samples<P>,
	plate: P,
	frame: Frame,
	position: V,
	read: (P, V) -> (number, number, number)
): (Point, number)
	local record = samples[plate]
	if record == nil then
		local x, y, z = read(plate, position)
		record = { point = { x, y }, z = z, localPoints = {} }
		samples[plate] = record
	end
	if LiftFrame.isIdentity(frame) then
		return record.point, record.z
	end
	local point = record.localPoints[frame]
	if point == nil then
		point = LiftFrame.toLocal(frame, record.point)
		record.localPoints[frame] = point
	end
	return point, record.z
end

function LiftFrame.yaw(frame: Frame, deg: number): number
	return deg + frame.turn
end

function LiftFrame.problem(turn: unknown, pivot: unknown): string?
	if type(turn) ~= NUMBER or turn ~= turn then
		return "turn is not a number"
	end
	local p = if type(pivot) == TABLE then pivot :: { [string]: unknown } else nil
	if p == nil or type(p.x) ~= NUMBER or type(p.y) ~= NUMBER then
		return "pivot is not a plan point { x, y }"
	end
	return nil
end

return table.freeze(LiftFrame)
