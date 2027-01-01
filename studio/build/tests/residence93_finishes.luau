--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_finishes.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/Residence93.luau studio/build/Build/Residence93Finishes.luau
-- Instantiate the installed courses offline; verify the actual bindings and
-- the local ceilings against all three cuts, the survey and door walls.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furnitureSrc, actionSrc, buildSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Names = require("../Build/Residence93Names")
local Plan = require("../Build/Residence93Plan")
local Rooms = require("../Build/ResidenceRooms")
local Structure = require("../Build/Residence93StructurePlan")
local Floors = require("../Build/ResidenceFloorsPlan")
local Ground = require("../Build/Residence93FinishesPlan")
local Cut = require("../Build/Residence93FinishesCut")
local Ceiling = require("../Build/Residence93FinishesCeiling")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Fixture = require("./residence_form_fixture")
local Form, operations, server = Fixture.load(formSrc, N)
local modules = {
	ResidenceNative = N,
	Residence93Form = Form,
	ResidenceFurniture = Mock.load(furnitureSrc, "ResidenceFurniture", { ResidenceNative = N, Residence93Form = Form }),
	ResidenceFloorsPlan = Floors,
	Residence93FinishesCut = Cut,
	Residence93FinishesPlan = Ground,
	Residence93FinishesCeiling = Ceiling,
	ResidenceLightPlan = require("../Build/ResidenceLightPlan"),
	Residence93 = Mock.load(actionSrc, "Residence93", { Residence93Names = Names }),
}
type Finishes = typeof(require("../Build/Residence93Finishes"))
local package: Finishes = Mock.load(buildSrc, "Residence93Finishes", modules)
local line = Kit.Detail.BRASS_LINE_D * N.MetresPerStud
local edge = Kit.Detail.BRASS_LINE * N.MetresPerStud
local gap = Kit.Detail.PANELLING_REVEAL * N.MetresPerStud
local schedule = Ceiling.make(N.Plan, line, gap)
local layers: { [string]: number } = {}
for _, panel in schedule.panels do
	local stock = panel.stock
	if stock ~= Ceiling.stock.back and stock ~= Ceiling.stock.roof then
		assert(math.abs(panel.top - panel.bottom - line / 2) < Floors.joint, "ceiling leaf depth")
	end
	layers[stock] = (layers[stock] or 0) + 1
end
for _, stock in Ceiling.stock do
	assert(type(stock) == "string", "ceiling stock name")
	assert(layers[stock] ~= nil, "missing ceiling material " .. stock)
end
local function collision(s: Ceiling.Light, why: string)
	error(`{s.room} fixture {s.u},{s.v} clashes with {why}`)
end
local fixtures: { Cut.Mask } = {}
local function geometry(s: Ceiling.Light)
	local width = if s.width > 0 then s.width / 2 else Ceiling.radius
	local depth = if s.width > 0 then 2 * edge else Ceiling.radius
	local rect = Floors.rect(s.u - width, s.v - depth, s.u + width, s.v + depth)
	local path = Cut.turn(Cut.rect(rect), s.yaw, s.u, s.v)
	for _, p in path do
		assert(Ceiling.height(p[1], p[2], line) == s.top, `{s.room} fixture {s.u},{s.v} straddles different heights`)
	end
	local bounds = Cut.bounds(path)
	for _, other in fixtures do
		if Cut.meet(bounds, other.bounds) and #Cut.clip(path, other.path) > 0 then
			collision(s, "adjacent fixture")
		end
	end
	table.insert(fixtures, Cut.mask(path))
	local inner = Cut.clip(path, Ground.outline)
	if #inner ~= #path then
		collision(s, "glazing")
	end
	for i, p in inner do
		if math.abs(p[1] - path[i][1]) > gap or math.abs(p[2] - path[i][2]) > gap then
			collision(s, "glazing")
		end
	end
	if #Cut.clip(path, N.Plan.Hall) > 0 then
		collision(s, "hall")
	end
	for _, pier in N.Plan.Piers do
		if #Cut.clip(path, Ground.socket(pier, pier.r)) > 0 then
			collision(s, pier.name)
		end
	end
	for _, w in Plan.walls do
		local a, b = w.at - w.depth / 2, w.at + w.depth / 2
		local wall = if w.alongV then Floors.rect(a, w.lo, b, w.hi) else Floors.rect(w.lo, a, w.hi, b)
		if s.top < w.top and #Cut.clip(path, Cut.rect(wall)) > 0 then
			collision(s, w.name)
		end
	end
end
for _, s in schedule.lights do
	geometry(s)
end
for _, cut in Structure.cuts do
	local u, v = (cut[1] + cut[3]) / 2, (cut[2] + cut[4]) / 2
	assert(Ceiling.height(u, v, line) + line == Structure.roof, "ceiling over upper room")
end
local root = Mock.new("Folder")
package.build(root)
local parts, lights, locked, coves = 0, 0, 0, 0
local bezels, baffles, endcaps = 0, 0, 0
local circuits: { [string]: boolean } = {}
local floor = assert(root:FindFirstChild(package.names.floor), "missing floor")
-- A single solid panel spans both wall faces. Test the actual built
-- support against all four outer faces and the adjacent open landing.
local sauna = Plan.rooms.Sauna
local half = Plan.typical / 2
local ceiling = assert(root:FindFirstChild(package.names.ceiling))
local roof = assert(ceiling:FindFirstChild(Ceiling.stock.roof))
assert(
	roof:IsA("Part")
		and roof.CanCollide
		and roof.CanQuery ~= false
		and roof.Locked
		and roof:GetAttribute(Kit.STRUCTURAL),
	"solid sauna roof"
)
local function supports(u: number, v: number)
	local p = roof.CFrame:PointToObjectSpace(N.cf(u, v, sauna.ceiling).Position)
	local size = roof.Size / 2
	assert(math.abs((size.Y - p.Y) * N.MetresPerStud - Rooms.wall) < Floors.joint, "roof height")
	assert(math.abs((-size.Y - p.Y) * N.MetresPerStud - line) < Floors.joint, "interior clearance")
	return math.abs(p.X) <= size.X + 1e-4 and math.abs(p.Z) <= size.Z + 1e-4
end
for _, u in { sauna.u0, (sauna.u0 + sauna.u1) / 2, sauna.u1, -30.7 } do
	for _, v in { sauna.v0 - half, (sauna.v0 + sauna.v1) / 2, sauna.v1 + half } do
		assert(supports(u, v) and Ceiling.height(u, v, line) == sauna.ceiling, "unsupported sauna")
	end
	assert(not supports(u, sauna.v1 + half + Floors.joint), "roof overhangs landing")
end
-- No unsupported strip between the metal backing and the southern reveal.
-- Check both media rooms at their shared wall and the receiving enclosure.
local count = 0
for _, p in ceiling:GetChildren() do
	if p.Name == Ceiling.stock.back then
		assert(p:IsA("Part") and p.Locked and p.CanCollide and p:GetAttribute(Kit.STRUCTURAL), "solid lower roof")
		count += 1
	end
end
assert(count == 4, "four lower roofs plus sauna")
local rooms = Plan.rooms
for _, r in { rooms.Cinema, rooms.Karaoke, rooms.Listening, rooms.Hoist } do
	local far = if r == rooms.Cinema or r == rooms.Listening then -Plan.faceV else r.v0
	local middle = N.cf((r.u0 + r.u1) / 2, (far + r.v1) / 2, r.ceiling)
	local found = false
	for _, p in ceiling:GetChildren() do
		if p:IsA("Part") and p.Name == Ceiling.stock.back then
			local centre = middle:PointToObjectSpace(p.Position) * N.MetresPerStud
			if math.abs(centre.X) + math.abs(centre.Z) > Floors.joint then
				continue
			end
			local size = p.Size * N.MetresPerStud
			assert(math.abs(size.X - (r.u1 - r.u0)) < Floors.joint, "roof across both side walls")
			assert(math.abs(size.Z - (r.v1 - far)) < Floors.joint, "roof to rear reveal")
			assert(math.abs(centre.Y - size.Y / 2 - line) < Floors.joint, "collision from back of lining")
			assert(math.abs(centre.Y + size.Y / 2 - Rooms.wall) < Floors.joint, "top of backing")
			found = true
		end
	end
	assert(found, "missing solid lower roof")
end
assert(Ceiling.height(7, -33.8, line) == rooms.Vestibule.ceiling - line, "dropped vestibule ceiling")
local stage = Mock.new("Folder")
local replacement = package.buildSalon(stage)
local salon = assert(floor:FindFirstChild(Ground.names.salon), "missing salon floor")
local installed = salon:GetChildren()
assert(#stage:GetChildren() == 1 and replacement.Parent == stage and replacement.Name == salon.Name, "salon only")
assert(#installed == #replacement:GetChildren() and #installed > 0, "salon install count")
for i, p in replacement:GetChildren() do
	local q = installed[i]
	assert(p:IsA("BasePart") and q:IsA("BasePart") and p.ClassName == q.ClassName, "salon shape")
	assert(p.Name == q.Name and p.CFrame == q.CFrame and p.Size == q.Size, "salon geometry")
	assert(p.Color == q.Color and p.Material == q.Material, "salon finish")
	assert(p.Anchored and p.Locked and p:GetAttribute(Kit.STRUCTURAL) and not p.CanCollide, "salon structure")
end

-- Render the entire cut table as primitives for comparison, retaining
-- the actual masks, index-based tones and native construction frame.
local plain = Mock.new("Folder")
local ungrouped = table.clone(Ground)
ungrouped.make = function(layout)
	local groups = Ground.make(layout)
	for _, field in groups do
		for _, piece in field do
			piece.pattern = nil
		end
	end
	return groups
end
local reference = table.clone(modules)
reference.Residence93FinishesPlan = ungrouped
local raw: Finishes = Mock.load(buildSrc, "Residence93Finishes", reference)
raw.buildMatchedFloors(plain)

-- Trace every clone to its actual operands. The fixture retains the die's
-- original extents as well as the resized, installed copy.
local origins: { [BasePart]: Fixture.Operation } = {}
local union = server.UnionAsync
server.UnionAsync = function(...)
	local result = union(...)
	local source, op = result[1], operations[#operations]
	local clone = source.Clone
	source.Clone = function()
		local part = clone()
		origins[part] = op
		return part
	end
	return result
end
local matched = Mock.new("Folder")
local before = #operations
assert(not pcall(package.buildMatchedFloors, Mock.workspace), "live floor staging")
package.buildMatchedFloors(matched)
assert(#matched:GetChildren() == 2, "stage only the two affected fields")
assert(#operations - before == 5, "two stave hands and three pier bands")

local function sameFinish(p: BasePart, q: BasePart)
	assert(p.Name == q.Name and p.Color == q.Color and p.Material == q.Material, "stock or tone changed")
	assert(p.Transparency == q.Transparency and p.Reflectance == q.Reflectance, "surface changed")
	assert(p.Anchored and p.Locked and p:GetAttribute(Kit.STRUCTURAL), "floor lock")
	assert(not p.CastShadow and not p.CanCollide and not p.CanTouch and p.CanQuery ~= false, "floor flags")
end
local function matchDie(p: UnionOperation, cuts: { Instance }, first: number)
	local op = assert(origins[p], "untraced floor union")
	assert(not op.subtract and op.output.Parent == nil and #op.others == 2, "detached three-piece die")
	assert(p.UsePartColor, "per-piece tone")
	local frame = op.output.ExtentsCFrame
	local scale = p.Size.Y / op.output.ExtentsSize.Y
	local tol = Kit.Detail.JOINT_TOL
	assert((p.Size - op.output.ExtentsSize * scale).Magnitude < tol, "distorted die")
	for i, part in { op.stock, op.others[1], op.others[2] } do
		local q = cuts[first + i - 1]
		assert(q:IsA("BasePart") and q.ClassName == part.ClassName, "wrong section")
		sameFinish(p, q)
		local offset = frame:ToObjectSpace(part.CFrame)
		local pose = p.CFrame * offset
		assert((p.CFrame * (offset.Position * scale) - q.Position).Magnitude < tol, q.Name .. " joint")
		assert((part.Size * scale - q.Size).Magnitude < tol, q.Name .. " section")
		assert((pose.RightVector - q.CFrame.RightVector).Magnitude < tol, q.Name .. " grain")
		assert((pose.UpVector - q.CFrame.UpVector).Magnitude < tol, q.Name .. " mitre")
	end
end
local function matchFloor(name: string, expected: { [string]: number })
	local staged = assert(matched:FindFirstChild(name)):GetChildren()
	local built = assert(floor:FindFirstChild(name)):GetChildren()
	local cuts = assert(plain:FindFirstChild(name)):GetChildren()
	local cursor = 1
	assert(#built == #staged, name .. " staging count")
	for i, p in staged do
		local q, installedPart = cuts[cursor], built[i]
		assert(p:IsA("BasePart") and installedPart:IsA("BasePart") and q:IsA("BasePart"), "floor pieces")
		sameFinish(installedPart, p)
		assert(
			p.ClassName == installedPart.ClassName and p.CFrame == installedPart.CFrame and p.Size == installedPart.Size,
			name .. " staging geometry"
		)
		if p:IsA("UnionOperation") then
			matchDie(p, cuts, cursor)
			expected[p.Name] -= 1
			cursor += 3
		else
			sameFinish(p, q)
			assert(
				p.ClassName == q.ClassName and p.CFrame == q.CFrame and p.Size == q.Size,
				name .. " offcut or border"
			)
			cursor += 1
		end
	end
	assert(cursor == #cuts + 1, name .. " lost cuts")
	for stock, n in expected do
		assert(n == 0, `{name} {stock} full pieces short by {n}`)
	end
	print(name, #cuts, "cuts to", #staged, "parts")
end
-- Independent full-piece census in docs/reviews/93-efficiency.md, finding 2.
local G = Ground.stock
matchFloor(Ground.names.dining, { [G.chevron] = 565 + 536 })
matchFloor(Ground.names.piers, {
	[G.pierEdge] = 384,
	[G.pier] = 192,
	[G.pierKey] = 192,
	[Floors.stock.String] = 384,
})
for _, child in root:GetDescendants() do
	if child:IsA("BasePart") then
		parts += 1
		if child.Name == package.names.bezel or child.Name == package.names.baffle then
			assert(child:IsA("UnionOperation") and not child.CanCollide, "downlight needs an open annulus")
			if child.Name == package.names.bezel then
				bezels += 1
			else
				baffles += 1
			end
		elseif child.Name == package.names.cap then
			endcaps += 1
		end
		assert(
			child.Anchored
				and child.CanCollide == (child == roof or child.Name == Ceiling.stock.back)
				and math.min(child.Size.X, child.Size.Y, child.Size.Z) >= 0.001,
			child:GetFullName()
		)
		if child:IsDescendantOf(ceiling) then
			assert(child.CastShadow and child.Transparency == 0, "ceiling leaks daylight: " .. child:GetFullName())
		elseif child:IsDescendantOf(floor) then
			assert(child.Locked and child:GetAttribute(Kit.STRUCTURAL), child:GetFullName())
			local thickness = if child:IsA("WedgePart") then child.Size.X else child.Size.Y
			local y = N.cf(0, 0, 0):PointToObjectSpace(child.Position).Y
			assert(math.abs((y + thickness / 2) * N.MetresPerStud - Floors.top) < Floors.joint, child:GetFullName())
			locked += 1
		end
	elseif child:IsA("Light") then
		local room = child:GetAttribute(Names.Attr.Room)
		assert(child:HasTag(Names.Tag.Light) and type(room) == "string", child:GetFullName())
		local lens = child.Parent
		assert(lens and lens:HasTag(Names.Tag.Glow) and lens:GetAttribute(Names.Attr.Room) == room, child:GetFullName())
		assert(child.Shadows and child.Brightness > 0, child:GetFullName())
		circuits[room] = true
		lights += 1
		if child:IsA("SurfaceLight") and child.Face == Kit.Light.RaftDown.Face then
			coves += 1
		end
	end
end
for _, s in schedule.lights do
	assert(circuits[s.room], s.room)
end
assert(lights == #schedule.lights and coves > 0, "missing luminaires")
assert(bezels == lights - coves and baffles == bezels and endcaps == 2 * coves, "missing fixture hardware")
print(
	"PASS residence93_finishes",
	parts,
	"parts",
	locked,
	"floor",
	#schedule.panels,
	"ceiling",
	lights,
	"lights",
	coves,
	"coves"
)
