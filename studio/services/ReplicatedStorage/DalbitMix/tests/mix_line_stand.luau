--!strict
-- Offline test of where a player who takes the decks stands (DalbitMix/MixLineSpot.luau's stand, brief 61 item 153.4): the DJ at
-- Plan.DJ_SPOT behind the console facing Plan.DJ_FRONT, a back to back guest MixConfig.B2b.GuestOffsetStuds to the side, on the
-- real Plan and MixConfig. Each test names the failure it catches. Run from the repo root:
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
local OFFSET = MixConfig.B2b.GuestOffsetStuds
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
	local dj = MixLineSpot.stand(Plan, Side.Spot, OFFSET)
	expect(near(dj.at[1], SPOT[1]) and near(dj.at[2], SPOT[2]), "the DJ is not on DJ_SPOT")
	expect(dj.at[3] == Plan.Z_MAIN, "the DJ does not stand on the main floor")
end)

test("the DJ faces the decks and the hall, toward Plan.DJ_FRONT (the DJ stood with their back to the room)", function()
	local dj = MixLineSpot.stand(Plan, Side.Spot, OFFSET)
	local fx, fy = facing(dj)
	local tx, ty = FRONT[1] - SPOT[1], FRONT[2] - SPOT[2]
	local length = math.sqrt(tx * tx + ty * ty)
	expect(near(fx, tx / length) and near(fy, ty / length), "the DJ does not face DJ_FRONT")
	expect(dj.face[3] == dj.at[3], "the facing point is off the stand's level, so the DJ would tilt")
end)

test(
	"the DJ stands behind the console, on its far side from the hall (the DJ stood in the console or in the crowd)",
	function()
		local dj = MixLineSpot.stand(Plan, Side.Spot, OFFSET)
		expect(dj.at[2] < CONSOLE[2], "the DJ is not behind the console's DJ-side edge")
		expect(dj.at[1] > CONSOLE[1] and dj.at[1] < CONSOLE[3], "the DJ is not on the console's width")
	end
)

test(
	"a back to back guest stands MixConfig.B2b.GuestOffsetStuds beside the DJ, square to the facing, on each side",
	function()
		local dj = MixLineSpot.stand(Plan, Side.Spot, OFFSET)
		local fx, fy = facing(dj)
		for _, side in { Side.Left, Side.Right } do
			local guest = MixLineSpot.stand(Plan, side, OFFSET)
			local dx, dy = guest.at[1] - dj.at[1], guest.at[2] - dj.at[2]
			expect(near(math.sqrt(dx * dx + dy * dy), OFFSET), "the guest is not GuestOffsetStuds from the DJ")
			expect(near(dx * fx + dy * fy, 0), "the guest is in front of or behind the DJ, not beside")
			local gx, gy = facing(guest)
			expect(near(gx, fx) and near(gy, fy), "the guest does not face the way the DJ does")
			expect(guest.at[3] == Plan.Z_MAIN, "the guest does not stand on the main floor")
		end
		local left, right = MixLineSpot.stand(Plan, Side.Left, OFFSET), MixLineSpot.stand(Plan, Side.Right, OFFSET)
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
		for _, side in { Side.Left, Side.Right } do
			local guest = MixLineSpot.stand(Plan, side, OFFSET)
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_line_stand: " .. #failed .. " failed")
end
