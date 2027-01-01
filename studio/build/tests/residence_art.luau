--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_art.luau kit \
--     studio/build/Build/Facade.luau studio/build/Build/Common.luau \
--     studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau \
--     studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidenceArtCities.luau \
--     studio/build/Build/ResidenceArtFigures.luau studio/build/Build/ResidenceArtTrees.luau \
--     studio/build/Build/ResidenceArt.luau
-- Inspect mounted art and plantings in upper-grid coordinates against
-- the hall axes and actual column collars, before the final building move.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furniture, cities, figures, trees, art = ...
local Mock = require("../../context/tests/seoul_mock")
local K, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form = require("./residence_form_fixture").load(formSrc, N)
local Rooms = require("../Build/ResidenceRooms")
local Drawing = require("../Build/ResidenceArtFiguresPlan")
local modules: { [string]: unknown } = {
	ResidenceNative = N,
	Residence93Form = Form,
	ResidenceRooms = Rooms,
	ResidenceArtFiguresPlan = Drawing,
	ResidenceArtCitiesPlan = require("../Build/ResidenceArtCitiesPlan"),
}
modules.ResidenceFurniture = Mock.load(furniture, "ResidenceFurniture", modules)
modules.ResidenceArtCities = Mock.load(cities, "ResidenceArtCities", modules)
modules.ResidenceArtFigures = Mock.load(figures, "ResidenceArtFigures", modules)
modules.ResidenceArtTrees = Mock.load(trees, "ResidenceArtTrees", modules)
local builder = Mock.load(art, "ResidenceArt", modules)
local root = Mock.new("Folder")
builder.build(root)
local L, M = N.Plan, N.MetresPerStud
local tolerance = K.Detail.JOINT_TOL * M
local aisle = K.Plan.CLEAR_AISLE * M
local origin = N.cf(0, 0, 0)
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= tolerance
end

-- Round root baskets and yawed plinths are the only art footprints.
-- Transform each pier into part space for the actual nearest distance.
local function clear(p: BasePart, round: boolean)
	local cf, size = origin:ToObjectSpace(p.CFrame), p.Size * M
	local u, v = math.abs(cf.Position.X) * M, math.abs(cf.Position.Z) * M
	local halfU, halfV = size.Y / 2, size.Y / 2
	if not round then
		halfU = (math.abs(cf.RightVector.X) * size.X + math.abs(cf.LookVector.X) * size.Z) / 2
		halfV = (math.abs(cf.RightVector.Z) * size.X + math.abs(cf.LookVector.Z) * size.Z) / 2
	end
	assert(math.min(u - halfU, v - halfV) >= L.AxisWidth / 2 - tolerance, p:GetFullName() .. " axis")
	for _, pier in L.Piers do
		local q = p.CFrame:PointToObjectSpace(N.cf(pier.u, pier.v, 0).Position) * M
		local x = math.max(0, math.abs(q.X) - size.X / 2)
		local z = math.max(0, math.abs(q.Z) - size.Z / 2)
		local clearance = if round then math.sqrt(q.Y ^ 2 + q.Z ^ 2) - halfU else math.sqrt(x ^ 2 + z ^ 2)
		assert(clearance >= pier.r + aisle - tolerance, pier.name .. " by " .. p:GetFullName())
	end
end

local parts, lights, portraits, specimens, seats = 0, 0, 0, 0, 0
local litArea, perimeter = 0, 0
local function mid(i: number): (number, number)
	local h, g = L.Hall[i], L.Gallery[i]
	return (h[1] + g[1]) / 2, (h[2] + g[2]) / 2
end
for i in L.Hall do
	local u, v = mid(i)
	local x, y = mid(i % #L.Hall + 1)
	perimeter += math.sqrt((x - u) ^ 2 + (y - v) ^ 2)
end
local function range(p: BasePart, round: boolean): (number, number)
	local base = origin:PointToObjectSpace(p.Position).Y * M
	local extent = (if round then p.Size.X else p.Size.Y) * M / 2
	return base - extent, base + extent
end
local function check(node: Model, layers: { string }, round: boolean, top: number)
	local h = 0
	for _, layer in layers do
		local p = node:FindFirstChild(layer)
		assert(p ~= nil and p:IsA("BasePart") and p.Locked and p.CanCollide, node.Name .. " missing " .. layer)
		local bottom, high = range(p, round)
		assert(near(bottom, h), layer .. " unsupported")
		h = high
	end
	assert(near(h, top), node.Name .. " datum")
end
for _, p in root:GetDescendants() do
	assert(p.Name ~= "Directory" and not p:IsA("SurfaceGui") and not p:IsA("TextLabel"), p:GetFullName())
	if p:IsA("BasePart") then
		parts += 1
		assert(p.Anchored and p.Locked == (p:GetAttribute(K.STRUCTURAL) == true), p:GetFullName() .. " lock")
		assert(math.min(p.Size.X, p.Size.Y, p.Size.Z) > 0, p:GetFullName() .. " zero part")
		if p.Name == "Seat" then
			seats += 1
		elseif p.Name == "Slot" then
			litArea += p.Size.X * p.Size.Z
		elseif p.Name == "SlotCorner" then
			-- Kit mitres extrude along X. Each wedge closes half a facet.
			litArea += p.Size.Y * p.Size.Z / 2
		end
		if p.CanCollide then
			clear(p, p.Name == "Planter" or p.Name == "DrainTray" or p.Name == "Coping")
		end
	elseif p:IsA("Light") then
		lights += 1
	elseif p.Name == "Mount" then
		portraits += 1
		check(p, { "Shoe", "Bed", "ChampagneGlass", "Crown" }, false, L.ArtTop)
		assert(p.Parent:FindFirstChild(Drawing.names.portrait):FindFirstChild("Cutout") ~= nil, "missing silhouette")
		assert(p.Parent:FindFirstChild(Drawing.names.opal):FindFirstChild("Panel") ~= nil, "unlit artwork")
	elseif p.Name == "RootBowl" then
		specimens += 1
		check(p, { "DrainTray", "Planter", "Coping" }, true, L.Core.baseTop)
		assert(p.Parent:FindFirstChild("Leader") ~= nil and p.Parent:FindFirstChild("Fern") ~= nil, "planting")
		assert(p.Parent:FindFirstChild("GrowLens"):FindFirstChild("HoodLight") ~= nil, "missing grow spot")
	end
end
local walk = assert(root:FindFirstChild("Promenade"))
assert(walk:FindFirstChild("Flute") == nil, "niche backing")
for i, name in builder.seasons do
	local group = assert(walk:FindFirstChild(name), name)
	local u = (if i <= 2 then -1 else 1) * L.Hall[2][1] / 2
	local v = (if i % 2 == 1 then -1 else 1) * L.Hall[5][2]
	local width, depth = L.AxisWidth / 4, 2 * K.Detail.GLASS_T * M
	assert(group:FindFirstChild("Roundel") ~= nil, name)
	for _, piece in group:GetChildren() do
		assert(piece:IsA("BasePart") and not piece.CanCollide and not piece.Locked, name)
		local half = piece.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local cf = piece.CFrame
					local pos = piece.Position
						+ cf.RightVector * (sx * half.X)
						+ cf.UpVector * (sy * half.Y)
						+ cf.LookVector * (sz * half.Z)
					local point = origin:PointToObjectSpace(pos) * M
					assert(math.abs(point.X - u) <= width + tolerance, name .. " width")
					assert(
						point.Y >= L.Core.baseTop - tolerance and point.Y <= Rooms.doorHead + tolerance,
						name .. " height"
					)
					local out = (-point.Z - v) * math.sign(v)
					assert(out >= K.Detail.FINISH_T * M - tolerance and out <= depth + tolerance, name .. " depth")
				end
			end
		end
	end
end
assert(portraits == 4 and specimens == 4, "four quadrants")
assert(near(litArea * M / K.Detail.GLASS_T, perimeter), "open seam in promenade diffuser")
print(
	"PASS residence art",
	parts,
	"parts",
	lights,
	"lights",
	seats,
	"seats, rooted specimens, mounted portraits and clear axes"
)
