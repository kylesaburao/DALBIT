--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_private.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidencePlumbing.luau studio/build/Build/ResidenceSocialDecor.luau studio/build/Build/ResidencePrivateDetails.luau studio/build/Build/ResidencePrivate.luau
-- Check the furnished R031 rooms in their own frames. The measured tower
-- glass and the R031 setting-out line have separate positions.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furnitureSrc, plumbingSrc, decorSrc, detailsSrc, privateSrc =
	...
local Mock = require("../../context/tests/seoul_mock")
local Rooms = require("../Build/ResidenceRooms")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form = require("./residence_form_fixture").load(formSrc, N)
local Plan = require("../Build/ResidencePrivatePlan")
local modules: { [string]: unknown } = {
	ResidencePrivatePlan = Plan,
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidenceRooms = Rooms,
	ResidenceNative = N,
	Residence93Form = Form,
	ResidenceFurniture = Mock.load(furnitureSrc, "ResidenceFurniture", { ResidenceNative = N, Residence93Form = Form }),
	ResidencePlumbing = Mock.load(plumbingSrc, "ResidencePlumbing", { ResidenceNative = N, Residence93Form = Form }),
}
modules.ResidenceSocialDecor = Mock.load(decorSrc, "ResidenceSocialDecor", modules)
modules.ResidencePrivateDetails = Mock.load(detailsSrc, "ResidencePrivateDetails", modules)
local private = Mock.load(privateSrc, "ResidencePrivate", modules)
local root = Mock.new("Folder")
private.build(root)
local scale = N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL * scale
local origin = N.cf(0, 0, 0)
local lineA, lineB = Rooms.sleep[1], Rooms.sleep[2]
local chamber = N.cf((lineA[1] + lineB[1]) / 2, (lineA[2] + lineB[2]) / 2, 0, -45)
local glazing = N.cf(
	(Rooms.innerGlass[4][1] + Rooms.innerGlass[5][1]) / 2,
	(Rooms.innerGlass[4][2] + Rooms.innerGlass[5][2]) / 2,
	0,
	-45
)
local function near(a: number, b: number): boolean
	return math.abs(a - b) < tol
end
local function extent(frame: CFrame, p: BasePart): (number, number, number, number)
	local cf = frame:ToObjectSpace(p.CFrame)
	local dim = p.Size * scale
	local w, d, h = cf.RightVector, cf.LookVector, cf.UpVector
	local x = math.abs(w.X) * dim.X + math.abs(d.X) * dim.Z + math.abs(h.X) * dim.Y
	local z = math.abs(w.Z) * dim.X + math.abs(d.Z) * dim.Z + math.abs(h.Z) * dim.Y
	return cf.Position.X * scale, cf.Position.Z * scale, x / 2, z / 2
end
local seen: { [string]: number } = {}
local totals: { [string]: number } = {}
local parts, seats = 0, 0
local foot: number? = nil
local places, wings, shams = 0, 0, 0
local mainDeck = false
for n = 1, 15 do
	local id = string.format("P%02d", n)
	local group = assert(root:FindFirstChild(id), id)
	local count = 0
	totals[id] = 0
	for _, p in group:GetDescendants() do
		if id == "P03" and p.Name == "BreakfastPlace" then
			places += 1
		end
		if not p:IsA("BasePart") then
			continue
		end
		parts += 1
		totals[id] += 1
		assert(p.Anchored and math.min(p.Size.X, p.Size.Y, p.Size.Z) > 0, p:GetFullName())
		if p:IsA("Seat") then
			assert(p.CanTouch and p.CanCollide, "working seat " .. id)
			local seatTop = origin:PointToObjectSpace(p.Position).Y + p.Size.Y / 2
			assert(near(seatTop * scale, Kit.Plan.SEAT_Z * scale), id .. " seat height")
			count += 1
		end
		if id == "P02" and p.Name == "OakDeck" and near(p.Size.X * scale, Plan.living.width) then
			mainDeck = true
		end
		if id == "P05" then
			if p.Name == "Wing" then
				wings += 1
			elseif p.Name == "Sham" then
				shams += 1
			end
			local x, d, w, l = extent(chamber, p)
			if p.Name == "Mattress" then
				assert(
					near(x, 0) and near(w * 2, 2.1) and near(l * 2, 2.2) and near(d - l, 5.65),
					"bed on chamfer axis"
				)
				foot = glazing:PointToObjectSpace(p.Position).Z * scale - l
			elseif p.Name == "Headboard" then
				assert(near(x, 0) and near(w * 2, 5.6), "headboard")
			elseif math.abs(x) - w < 1.05 - tol and d - l < 5.65 - tol then
				assert(origin:PointToObjectSpace(p.Position).Y * scale > Rooms.doorHead, "obstructed view " .. p.Name)
			end
		end
		if p.CanCollide then
			local x, z, dx, dz = extent(origin, p)
			for _, door in Rooms.openings do
				local span = math.max(door.width, Rooms.doorMin) / 2
				if math.abs(x - door.u) < span + dx - tol and math.abs(-z - door.v) < span + dz - tol then
					error(id .. " obstructed entry " .. p.Name .. " at " .. door.u .. ", " .. door.v)
				end
			end
		end
	end
	assert(totals[id] > 0, id .. " empty")
	seen[id] = count
	seats += count
end
assert(mainDeck and places == seen.P03 - 2, "living sofa and breakfast settings")
assert(wings == 2 and shams == 2, "paired bed wings and shams")
assert(foot ~= nil and foot > 0, "primary mattress missing")
assert(totals.P08 == totals.P09 and seen.P08 == 1 and seen.P09 == 1, "equivalent dressing")
assert(totals.P13 == totals.P14 and seen.P13 == 6 and seen.P14 == 6, "equivalent studios")
assert(seen.P02 == 8 and seen.P03 == 8 and seen.P06 == 4 and seen.P11 == 5, "domestic seating")
print("PASS residence private", parts, "parts", seats, "seats, P01-P15, openings clear, bed foot to glass (m)", foot)
