--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_social.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidencePlumbing.luau studio/build/Build/ResidenceSocialDecor.luau studio/build/Build/ResidenceSocial.luau
-- Check built pieces, including the rotated dining setting and the two
-- non-rectangular guest rooms, in the same upper-GUST metres as R031.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furnitureSrc, plumbingSrc, decorSrc, socialSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Rooms = require("../Build/ResidenceRooms")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form = require("./residence_form_fixture").load(formSrc, N)
local furniture = Mock.load(furnitureSrc, "ResidenceFurniture", { ResidenceNative = N, Residence93Form = Form })
local decor = Mock.load(decorSrc, "ResidenceSocialDecor", {
	ResidenceNative = N,
	Residence93Form = Form,
	ResidenceFurniture = furniture,
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
})
local social: typeof(require("../Build/ResidenceSocial")) = Mock.load(socialSrc, "ResidenceSocial", {
	ResidenceNative = N,
	Residence93Form = Form,
	ResidenceRooms = Rooms,
	ResidenceFurniture = furniture,
	ResidenceSocialDecor = decor,
	ResidenceSocialPlan = require("../Build/ResidenceSocialPlan"),
	ResidencePlumbing = Mock.load(plumbingSrc, "ResidencePlumbing", { ResidenceNative = N, Residence93Form = Form }),
})
local root: Folder = Mock.new("Folder")
social.build(root)

local seats: { [string]: number } = {
	A06 = 6,
	A07 = 0,
	A07B = 2,
	S01 = 12,
	S02 = 12,
	S03 = 10,
	S04 = 6,
	S05 = 0,
	S06 = 0,
	S07 = 0,
	Q01 = 7,
	Q02 = 4,
	Q03 = 1,
	Q04 = 8,
	Q05 = 4,
}
local parts, lights, places = 0, 0, 0
local scale = N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL * scale
local frame = N.cf(0, 0, 0)
local dining = N.cf(55.8, -35.2, 0, 45) -- R031 draw_dining
local sides = { -1, 1 }

local function inside(room: Rooms.Room, x: number, y: number): boolean
	local hit = false
	local a = room.poly[#room.poly]
	for _, b in room.poly do
		if (a[2] > y) ~= (b[2] > y) and x < a[1] + (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) then
			hit = not hit
		end
		a = b
	end
	return hit
end

local function check(part: BasePart, room: Rooms.Room)
	local size = part.Size * (scale / 2)
	local name = part:GetFullName()
	assert(part.Anchored and math.min(size.X, size.Y, size.Z) > 0, name)
	local cf = frame:ToObjectSpace(part.CFrame)
	local pos = cf.Position * scale
	local a, b, c = cf.RightVector * size.X, cf.UpVector * size.Y, cf.LookVector * size.Z
	local height = math.abs(a.Y) + math.abs(b.Y) + math.abs(c.Y)
	assert(pos.Y >= height - tol and pos.Y + height <= room.ceiling + tol, name .. " outside floor or soffit")
	for _, i in sides do
		for _, j in sides do
			for _, k in sides do
				local corner = pos + a * i + b * j + c * k
				assert(inside(room, corner.X, -corner.Z), name .. " outside room")
			end
		end
	end
	if part.CanCollide then
		local du = math.abs(a.X) + math.abs(b.X) + math.abs(c.X)
		local dv = math.abs(a.Z) + math.abs(b.Z) + math.abs(c.Z)
		for _, opening in Rooms.openings do
			local half = math.max(Rooms.doorMin, opening.width) / 2
			local u = if opening.axis == "h" then half else Rooms.wall
			local v = if opening.axis == "v" then half else Rooms.wall
			assert(
				math.abs(pos.X - opening.u) >= u + du - tol or math.abs(-pos.Z - opening.v) >= v + dv - tol,
				name .. " blocks opening"
			)
		end
		if room.id == "A06" and pos.Y + height > Kit.Plan.SEAT_Z * scale + tol then
			assert(
				math.abs(pos.Z) - dv >= N.Plan.AxisWidth / 2 or part.Name == "ObservationLedge",
				name .. " blocks view"
			)
		end
	end
	if part:IsA("Seat") then
		assert(part.CanTouch and part.CanCollide, name)
		if room.id == "S02" then
			local seat = dining:ToObjectSpace(part.CFrame)
			assert(
				seat.Position.X * seat.LookVector.X + seat.Position.Z * seat.LookVector.Z < 0,
				name .. " facing away"
			)
		elseif room.id == "S04" then
			assert(part.CFrame.LookVector == frame.LookVector, "cinema seat facing away")
		end
	end
end

assert(#root:GetChildren() == 15, "allocation count")
for id, count in seats do
	local room = assert(root:FindFirstChild(id), id)
	local n, light, wc, basin, settings, recliners = 0, 0, 0, 0, 0, 0
	for _, item in room:GetDescendants() do
		if item:IsA("BasePart") then
			check(item, Rooms.byId[id])
			parts += 1
			if item:IsA("Seat") then
				n += 1
			end
		elseif item:IsA("Light") then
			light += 1
		elseif item.Name == "PlaceSetting" then
			settings += 1
		elseif item.Name == "Recliner" then
			recliners += 1
		elseif item.Name == "WC" then
			wc += 1
		elseif item.Name == "WashBasin" then
			basin += 1
		end
	end
	assert(n == count and light > 0, id .. " occupancy or lighting")
	if id == "S02" then
		assert(settings == count, "missing table settings")
	elseif id == "S04" then
		assert(recliners == count, "missing recliner details")
	elseif id == "A07" or id == "Q01" then
		assert(wc == (if id == "A07" then 2 else 1) and basin == wc, id .. " incomplete washroom")
	end
	lights += light
	places += n
end
print("PASS residence social", parts, "parts", places, "seats", lights, "lights")
