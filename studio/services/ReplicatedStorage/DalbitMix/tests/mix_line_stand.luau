--!strict
-- Offline test of where a player who takes the decks stands (DalbitMix/MixLineSpot.luau's stand, brief 61 items 153.4 and 167): the
-- DJ at Plan.DJ_SPOT behind the console facing Plan.DJ_FRONT, a back to back guest MixConfig.B2b.GuestOffsetStuds to the side, and
-- an outgoing pair at a handover MixConfig.Handover.RearStuds behind those points, on the real Plan and MixConfig. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_stand.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixLineSpot = require("../MixLineSpot")
local Plan = require("../../../../build/Plan")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local Side = MixLineSpot.Side
type SideName = MixLineSpot.SideName
local OFFSET = MixConfig.B2b.GuestOffsetStuds
local REAR = MixConfig.Handover.RearStuds
local OFFSETS: MixLineSpot.Offsets = { side = OFFSET, rear = REAR }
-- a standing avatar's root footprint (Roblox's R15 HumanoidRootPart, 2 studs wide and 1 deep); Plan and Kit name no body size
local BODY_W, BODY_D = 2, 1
local EPS = 1e-9 -- float slack on sums of whole plan studs
local SPOT, FRONT, CONSOLE = Plan.DJ_SPOT, Plan.DJ_FRONT, Plan.DJ_CONSOLE

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= EPS
end
-- the unit plan direction the stand faces
local function facing(stand: MixLineSpot.Stand): (number, number)
	local dx, dy = stand.face[1] - stand.at[1], stand.face[2] - stand.at[2]
	local length = math.sqrt(dx * dx + dy * dy)
	return dx / length, dy / length
end

test("the DJ stands on Plan.DJ_SPOT on the hall floor (the DJ stayed where they pressed TAKE)", function()
	local dj = MixLineSpot.stand(Plan, Side.Spot, OFFSETS)
	expect(near(dj.at[1], SPOT[1]) and near(dj.at[2], SPOT[2]), "the DJ is not on DJ_SPOT")
	expect(dj.at[3] == Plan.Z_MAIN, "the DJ does not stand on the main floor")
end)

test("the DJ faces the decks and the hall, toward Plan.DJ_FRONT (the DJ stood with their back to the room)", function()
	local dj = MixLineSpot.stand(Plan, Side.Spot, OFFSETS)
	local fx, fy = facing(dj)
	local tx, ty = FRONT[1] - SPOT[1], FRONT[2] - SPOT[2]
	local length = math.sqrt(tx * tx + ty * ty)
	expect(near(fx, tx / length) and near(fy, ty / length), "the DJ does not face DJ_FRONT")
	expect(dj.face[3] == dj.at[3], "the facing point is off the stand's level, so the DJ would tilt")
end)

test(
	"the DJ stands behind the console, on its far side from the hall (the DJ stood in the console or in the crowd)",
	function()
		local dj = MixLineSpot.stand(Plan, Side.Spot, OFFSETS)
		expect(dj.at[2] < CONSOLE[2], "the DJ is not behind the console's DJ-side edge")
		expect(dj.at[1] > CONSOLE[1] and dj.at[1] < CONSOLE[3], "the DJ is not on the console's width")
	end
)

test(
	"a back to back guest stands MixConfig.B2b.GuestOffsetStuds beside the DJ, square to the facing, on each side",
	function()
		local dj = MixLineSpot.stand(Plan, Side.Spot, OFFSETS)
		local fx, fy = facing(dj)
		for _, side: SideName in { Side.Left, Side.Right } :: { SideName } do
			local guest = MixLineSpot.stand(Plan, side, OFFSETS)
			local dx, dy = guest.at[1] - dj.at[1], guest.at[2] - dj.at[2]
			expect(near(math.sqrt(dx * dx + dy * dy), OFFSET), "the guest is not GuestOffsetStuds from the DJ")
			expect(near(dx * fx + dy * fy, 0), "the guest is in front of or behind the DJ, not beside")
			local gx, gy = facing(guest)
			expect(near(gx, fx) and near(gy, fy), "the guest does not face the way the DJ does")
			expect(guest.at[3] == Plan.Z_MAIN, "the guest does not stand on the main floor")
		end
		local left, right = MixLineSpot.stand(Plan, Side.Left, OFFSETS), MixLineSpot.stand(Plan, Side.Right, OFFSETS)
		-- right of a player facing plan +y is plan +x (x east, y north): the cross of facing and the step is negative on the right
		local function cross(stand: MixLineSpot.Stand): number
			return fx * (stand.at[2] - dj.at[2]) - fy * (stand.at[1] - dj.at[1])
		end
		expect(cross(left) > 0 and cross(right) < 0, "Left and Right are not the DJ's own left and right")
	end
)

test(
	"the guest stands behind the console and within the on-air stand radius (the guest's AFK stamp never ran)",
	function()
		for _, side: SideName in { Side.Left, Side.Right } :: { SideName } do
			local guest = MixLineSpot.stand(Plan, side, OFFSETS)
			expect(guest.at[2] < CONSOLE[2], "the guest is not behind the console")
			expect(guest.at[1] > CONSOLE[1] and guest.at[1] < CONSOLE[3], "the guest is not on the console's width")
			local dx, dy = guest.at[1] - SPOT[1], guest.at[2] - SPOT[2]
			expect(
				math.sqrt(dx * dx + dy * dy) <= MixConfig.Afk.StandRadiusStuds,
				"the guest is past the AFK stand radius"
			)
		end
	end
)

local REARS: { SideName } = { Side.Rear, Side.RearLeft, Side.RearRight }
-- each rear point and the front point it steps back from
local FRONT_OF: { [SideName]: SideName } =
	{ [Side.Rear] = Side.Spot, [Side.RearLeft] = Side.Left, [Side.RearRight] = Side.Right }

test(
	"an outgoing player stands MixConfig.Handover.RearStuds behind their front point, away from Plan.DJ_FRONT, facing the decks",
	function()
		for _, side: SideName in REARS do
			local rear, front = MixLineSpot.stand(Plan, side, OFFSETS), MixLineSpot.stand(Plan, FRONT_OF[side], OFFSETS)
			local fx, fy = facing(front)
			local dx, dy = rear.at[1] - front.at[1], rear.at[2] - front.at[2]
			expect(near(dx * fx + dy * fy, -REAR), side .. " is not RearStuds behind " .. FRONT_OF[side])
			expect(near(dx * fy - dy * fx, 0), side .. " stepped sideways off " .. FRONT_OF[side])
			local rx, ry = facing(rear)
			expect(near(rx, fx) and near(ry, fy), side .. " does not face the decks")
			expect(rear.at[3] == Plan.Z_MAIN and rear.face[3] == rear.at[3], side .. " is off the hall floor's level")
		end
	end
)

test(
	"the rear points stand in the booth: off the plinth's step, clear of the south glass and between the speakers",
	function()
		local base, west, east = Plan.DJ_BASE, Plan.DJ_SPEAKERS[1], Plan.DJ_SPEAKERS[2]
		for _, side: SideName in REARS do
			local at = MixLineSpot.stand(Plan, side, OFFSETS).at
			expect(at[2] + BODY_D / 2 <= base[2], side .. " straddles the plinth's rear edge")
			expect(at[2] - BODY_D / 2 >= Plan.GLASS_IN, side .. " stands in the south glass")
			expect(at[1] - BODY_W / 2 >= west[3] and at[1] + BODY_W / 2 <= east[1], side .. " stands in a speaker")
		end
	end
)

test("no two of the DJ, guest and rear points overlap (the outgoing and incoming DJs shared the spot)", function()
	local all: { SideName } = { Side.Spot, Side.Left, Side.Right, Side.Rear, Side.RearLeft, Side.RearRight }
	for i, a: SideName in all do
		for j = i + 1, #all do
			local p, q = MixLineSpot.stand(Plan, a, OFFSETS).at, MixLineSpot.stand(Plan, all[j], OFFSETS).at
			local dx, dy = p[1] - q[1], p[2] - q[2]
			expect(math.sqrt(dx * dx + dy * dy) >= BODY_W, a .. " and " .. all[j] .. " are closer than a body")
		end
	end
end)

test("the rear points stay within the on-air stand radius (the outgoing DJ's last song was idled)", function()
	for _, side: SideName in REARS do
		local at = MixLineSpot.stand(Plan, side, OFFSETS).at
		local dx, dy = at[1] - SPOT[1], at[2] - SPOT[2]
		expect(math.sqrt(dx * dx + dy * dy) <= MixConfig.Afk.StandRadiusStuds, side .. " is past the AFK stand radius")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_line_stand: " .. #failed .. " failed")
end
