--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_architecture.luau kit \
--     studio/build/Build/Facade.luau studio/build/Build/Common.luau \
--     studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau \
--     studio/build/Build/ResidenceFurniture.luau studio/build/Build/Residence93.luau \
--     studio/build/Build/ResidenceShellSkin.luau studio/build/Build/ResidenceShell.luau \
--     studio/build/Build/Residence93Architecture.luau studio/build/Build/Residence93Doors.luau
-- Project each leaf part onto its sensor. The swept box must fit between
-- the actual cheeks, under the lintel, and disappear beyond the opening.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, furniture, binding, skin, shell, architecture, doors =
	...
local Mock = require("../../context/tests/seoul_mock")
local K, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form = require("./residence_form_fixture").load(formSrc, N)
local Plan = require("../Build/Residence93Plan")
local Door = require("../ResidenceDoor")
local Names = require("../Build/Residence93Names")
local Motion = require("../Build/ResidenceDoorsPlan")
local Floors = require("../Build/ResidenceFloorsPlan")
local Rooms = require("../Build/ResidenceRooms")
local Upper = require("../Build/Residence93StructurePlan")
local Ceiling = require("../Build/Residence93FinishesCeiling")
local modules: { [string]: unknown } = {
	ResidenceNative = N,
	Residence93Form = Form,
	Residence93Plan = Plan,
	Residence93StructurePlan = Upper,
	Residence93FinishesPlan = require("../Build/Residence93FinishesPlan"),
	Residence93Names = Names,
	ResidenceDoorsPlan = Motion,
	ResidenceFloorsPlan = Floors,
	ResidenceRooms = Rooms,
	ResidenceShellPlan = require("../Build/ResidenceShellPlan"),
	["../ResidenceDoor"] = Door,
}
modules.ResidenceFurniture = Mock.load(furniture, "ResidenceFurniture", modules)
modules.Residence93 = Mock.load(binding, "Residence93", modules)
modules.ResidenceShellSkin = Mock.load(skin, "ResidenceShellSkin", modules)
modules.ResidenceShell = Mock.load(shell, "ResidenceShell", modules)
local walls = Mock.new("Folder")
local moving = Mock.new("Folder")
local Architecture = Mock.load(architecture, "Residence93Architecture", modules)
modules.Residence93Architecture = Architecture
Architecture.build(walls)
Mock.load(doors, "Residence93Doors", modules).build(moving)
local scale, tol = N.MetresPerStud, K.Detail.JOINT_TOL
local ceiling = Ceiling.make(N.Plan, K.Detail.BRASS_LINE_D * scale, K.Detail.PANELLING_REVEAL * scale)
local function roof(room: Plan.Room): number
	local u, v = (room.u0 + room.u1) / 2, (room.v0 + room.v1) / 2
	for _, panel in ceiling.panels do
		local p = panel.part
		if panel.stock == Ceiling.stock.back and math.abs(u - p.u) < p.w / 2 and math.abs(v - p.v) < p.d / 2 then
			return panel.bottom
		end
	end
	error("missing acoustic backing")
end
local leafCount, portalCount, partCount, attenuated = 0, 0, 0, 0
local vector3 = Mock.load("return Vector3.new", "vector3", {})
local function extent(sensor: BasePart, p: BasePart): Vector3
	local frame = sensor.CFrame:ToObjectSpace(p.CFrame)
	local function project(v: Vector3): Vector3
		return vector3(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
	end
	return (
		project(frame.RightVector) * p.Size.X
		+ project(frame.UpVector) * p.Size.Y
		+ project(frame.LookVector) * p.Size.Z
	) / 2
end
local function checkLeaf(sensor: BasePart, leaf: Model, parts: { Instance }, expected: Motion.Leaf, d: Plan.Door)
	local pivot = assert(leaf.PrimaryPart, leaf.Name)
	local closed = leaf:GetAttribute(Door.Closed)
	local travel = leaf:GetAttribute(Door.Travel)
	assert(closed == sensor.CFrame:ToObjectSpace(pivot.CFrame), leaf.Name .. " closed pivot")
	assert(type(travel) == "number" and math.abs(travel * scale - expected.travel) < tol, leaf.Name .. " travel")
	local pulls, bezels, fields, beads = 0, 0, 0, 0
	for _, p in leaf:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		assert(not p.CanCollide and not p.Locked and p.Anchored, p:GetFullName())
		local pos = sensor.CFrame:PointToObjectSpace(p.Position)
		local size = extent(sensor, p)
		assert(
			math.abs(pos.Z * scale + expected.offset) + size.Z * scale <= expected.depth / 2 + tol,
			p:GetFullName() .. " track depth"
		)
		assert(
			math.abs(pos.X * scale - expected.x) + size.X * scale <= expected.width / 2 + tol,
			p:GetFullName() .. " track width"
		)
		if p.Name == "FingerPull" then
			pulls += 1
		elseif p.Name == "Escutcheon" then
			bezels += 1
		elseif p.Name == "Field" then
			fields += 1
		elseif p.Name == "GlazingBead" then
			beads += 1
		end
		assert(math.abs(pos.X + travel) - size.X >= sensor.Size.X / 2 - tol, p:GetFullName() .. " open clearance")
		for _, panel in parts do
			if not panel:IsA("BasePart") then
				continue
			end
			local q = sensor.CFrame:PointToObjectSpace(panel.Position)
			local limit = extent(sensor, panel) + size
			local dx = math.abs(pos.X + travel / 2 - q.X) - math.abs(travel / 2)
			assert(
				dx >= limit.X - tol or math.abs(pos.Z - q.Z) >= limit.Z - tol or math.abs(pos.Y - q.Y) >= limit.Y - tol,
				p:GetFullName() .. " sweeps " .. panel:GetFullName()
			)
		end
		partCount += 1
	end
	assert(pulls == (if expected.leading and not d.concealed then 2 else 0) and pulls == bezels, d.name .. " pulls")
	assert(fields == (if d.concealed or d.framed then 0 else 4), d.name .. " inset faces")
	assert(beads == (if d.framed then 4 else 0), d.name .. " bead stops")
end
local function check(w: Plan.Wall, d: Plan.Door, parts: { Instance })
	local portal = moving:FindFirstChild(d.name)
	if d.leaves == 0 then
		assert(portal == nil, d.name .. " permanent opening")
		return
	end
	assert(portal and portal:IsA("Model") and portal:HasTag(Door.Tag), d.name)
	local sensor: BasePart = assert(portal.PrimaryPart, d.name)
	assert(tostring(portal.ModelStreamingMode) == "Enum.ModelStreamingMode.Atomic", d.name)
	assert(not sensor.CanCollide and not sensor.CanQuery and sensor.Anchored, d.name .. " sensor")
	local u, v = if w.alongV then w.at else d.centre, if w.alongV then d.centre else w.at
	local frame = N.cf(u, v, w.base + d.head / 2, if w.alongV then 90 else 0)
	assert(
		(sensor.Position - frame.Position).Magnitude <= tol
			and (sensor.CFrame.RightVector - frame.RightVector).Magnitude <= tol,
		d.name .. " placement"
	)
	assert(
		math.abs(sensor.Size.X * scale - d.width) < tol and math.abs(sensor.Size.Y * scale - d.head) < tol,
		d.name .. " aperture"
	)
	assert(math.abs(sensor.Size.Z - Door.Depth) < tol, d.name .. " approach")
	if d.sound ~= nil then
		assert(sensor:HasTag(Names.Tag.Door) and sensor:GetAttribute(Names.Attr.Room) ~= nil, d.name .. " audio")
		local a = sensor:GetAttribute(Names.Attr.Corner0) :: Vector3
		local b = sensor:GetAttribute(Names.Attr.Corner1) :: Vector3
		local room = if d.concealed
			then Plan.rooms.Vestibule
			elseif d.sound == Plan.sound.Cinema then Plan.rooms.Cinema
			elseif d.sound == Plan.sound.Karaoke then Plan.rooms.Karaoke
			else Plan.rooms.Listening
		local south = if room == Plan.rooms.Listening or room == Plan.rooms.Cinema then -Plan.faceV else room.v0
		local top = if d.concealed then room.ceiling else roof(room)
		local centre = N.cf((room.u0 + room.u1) / 2, (south + room.v1) / 2, top / 2)
		assert(a.X < b.X and a.Y < b.Y and a.Z < b.Z, d.name .. " bounds order")
		assert((sensor.CFrame * ((a + b) / 2) - centre.Position).Magnitude <= tol, d.name .. " room centre")
		local volume = (b.X - a.X) * (b.Y - a.Y) * (b.Z - a.Z) * scale ^ 3
		assert(math.abs(volume - (room.u1 - room.u0) * (room.v1 - south) * top) <= tol, d.name .. " room size")
		for _, y in { 0, top } do
			local rear = sensor.CFrame:PointToObjectSpace(N.cf(room.u0, south, y).Position)
			assert((rear - a).Y >= -tol and (b - rear).Y >= -tol, d.name .. " acoustic height")
			assert(
				rear.X >= a.X - tol and rear.Z >= a.Z - tol and rear.X <= b.X + tol and rear.Z <= b.Z + tol,
				d.name .. " rear coverage"
			)
		end
		attenuated += 1
	end
	local lo, hi = Plan.recess(d)
	local panels = Motion.leaves(d.width, d.centre - d.width / 2 - lo, hi - d.centre - d.width / 2)
	local count = 0
	for _, child in portal:GetChildren() do
		if child:IsA("Model") then
			count += 1
			checkLeaf(sensor, child, parts, panels[count], d)
		end
	end
	assert(count == d.leaves, d.name .. " missing leaf")
	leafCount += count
	portalCount += 1
end
local total = 0
local k = K.Residence
local stops: { [string]: { number } } = {
	DrawingEast = { 30, 0.2, k.NorthSill, k.ViewHead },
	PrimaryEntry = { 21.5, 0.2, k.EastSill, k.EastHead },
	SalonView = { -10.2, 0.08, k.EastSill, k.EastHead },
	Hearth = { 31.45, 0.1, k.EastSill, k.ViewHead },
}
for _, w in Plan.walls do
	local panel: Model = assert(walls:FindFirstChild(w.name), w.name)
	local parts = panel:GetChildren()
	for _, p in parts do
		assert(p:IsA("BasePart") and p.Locked and p:GetAttribute(K.STRUCTURAL) == true and p.Anchored, p:GetFullName())
		-- The shadow occupies only the last reveal. Casings and glass
		-- seals must finish below it, including the mitred wall ends.
		local course = string.gsub(p.Name, "Corner$", "")
		if course == "Shadow" or course == "Cornice" or course == "CrownBead" or course == "HeadGasket" then
			local z = N.cf(0, 0, 0):PointToObjectSpace(p.Position).Y * scale
			local lip = w.top - K.Detail.BRASS_LINE_D * scale
			local half = (if p:IsA("WedgePart") then p.Size.X else p.Size.Y) * scale / 2
			if course == "Shadow" then
				assert(math.abs(z - half - lip) <= tol and math.abs(z + half - w.top) <= tol, p:GetFullName())
			else
				assert(z + half <= lip + tol, p:GetFullName() .. " overlaps the shadow")
			end
		end
		if p.Name == "GlazingSeal" then
			local spec = assert(stops[w.name], w.name)
			local point = N.cf(0, 0, 0):PointToObjectSpace(p.Position) * scale
			local along, across = if w.alongV then -point.Z else point.X, if w.alongV then point.X else -point.Z
			local size = p.Size * scale
			assert(
				math.abs(along - size.X / 2 - w.hi) < tol and math.abs(along + size.X / 2 - w.hi - Rooms.wall) < tol,
				w.name .. " glass"
			)
			assert(math.abs(across - spec[1]) < tol and math.abs(size.Z - spec[2]) < tol, w.name .. " jamb")
			assert(
				math.abs(point.Y - size.Y / 2 - spec[3]) < tol and math.abs(point.Y + size.Y / 2 - spec[4]) < tol,
				w.name .. " sill and head"
			)
			assert(p.Transparency == 0 and p.CanCollide, w.name .. " opaque glass seal")
			stops[w.name] = nil
		end
	end
	total += #parts
	for _, d in w.doors do
		check(w, d, parts)
	end
end
assert(next(stops) == nil, "missing glazing seal")
local function salon()
	assert(not moving:FindFirstChild("Salon"), "salon sensor or moving leaves")
	local function run(name: string, first: number, last: number, depth: number)
		local panel = assert(walls:FindFirstChild(name), name)
		local top, fields = Floors.top, 0
		for _, course in { "Toe", "Plinth", "Stringing", "Backing", "Cornice", "CrownBead", "Shadow" } do
			local piece = assert(panel:FindFirstChild(course), course)
			local q = N.cf(0, 0, 0):PointToObjectSpace(piece.Position) * scale
			local s = piece.Size * scale / 2
			assert(math.abs(q.Y - s.Y - top) < tol and math.abs(q.Z - 10.2) < tol, course .. " gap")
			assert(math.abs(q.X - s.X - first) < tol and math.abs(q.X + s.X - last) < tol, course .. " end")
			assert(s.Z <= depth / 2 + tol and piece.CanCollide, course .. " depth")
			top = q.Y + s.Y
		end
		assert(math.abs(top - Rooms.galleryCeiling) < tol, "salon head")
		for _, p in panel:GetChildren() do
			assert(p.Transparency == 0, p.Name)
			if p.Name == "OakField" or p.Name == "Backing" then
				assert(p.Material == N.P.Oak[1] and p.Color == N.P.Oak[2], p.Name)
				fields += 1
			end
		end
		assert(fields > 2 and not panel:FindFirstChild("Track") and not panel:FindFirstChild("Cheek"), name)
	end
	run("SalonTrack", 50.15, 58.5, 0.2)
	run("SalonView", 58.5, Plan.faceU, 0.08)
	local foot = walls:FindFirstChild("SalonTrack"):FindFirstChild("SolePlate")
	local q = N.cf(0, 0, 0):PointToObjectSpace(foot.Position) * scale
	local s = foot.Size * scale / 2
	assert(math.abs(q.Y - s.Y) < tol and math.abs(q.Y + s.Y - Floors.top) < tol, "sole at slab")
	assert(math.abs(q.X - s.X - 52) < tol and math.abs(q.X + s.X - 57) < tol, "sole at floorboard ends")
	assert(math.abs(q.Z - s.Z - 10.1) < tol and math.abs(q.Z + s.Z - 10.3) < tol, "sole at floorboard edges")
end
salon()
assert(not moving:FindFirstChild("Breakfast"), "garden sensor or moving leaves")
assert(not walls:FindFirstChild("BreakfastView") and not walls:FindFirstChild("BreakfastTrack"), "garden returns")
local function checkSeals()
	local group = assert(walls:FindFirstChild("RoofJunctions"), "roof junctions")
	local count: { [string]: number } = {}
	local interior = 0
	for _, p in group:GetChildren() do
		assert(p:IsA("BasePart") and p.Locked and p.Anchored and p:GetAttribute(K.STRUCTURAL), p.Name)
		assert(p.CastShadow and p.Transparency == 0 and not p.CanCollide, p.Name .. " concealed shadow")
		if string.find(p.Name, "Corner") then
			continue
		end
		local h = N.cf(0, 0, 0):PointToObjectSpace(p.Position).Y * scale
		local lo, hi = h - p.Size.Y * scale / 2, h + p.Size.Y * scale / 2
		if p.Name == "CrownLap" then
			local top = if h > Upper.roof
				then Upper.roof
				elseif h > Rooms.galleryCeiling then Rooms.galleryCeiling
				else Plan.rooms.Sauna.ceiling
			assert(lo < top and hi > top and lo >= top - K.Detail.BRASS_LINE_D * scale, p.Name .. " at " .. tostring(h))
			interior += 1
			continue
		end
		count[p.Name] = (count[p.Name] or 0) + 1
		if p.Name == "HallCrown" then
			assert(lo < N.Plan.Ceiling and hi > N.Plan.Ceiling and hi < N.Plan.RoofTop, p.Name)
		else
			assert(lo > K.Residence.EastHead and hi > Upper.roof and hi < K.Residence.ShellTop, p.Name)
			assert((lo < Rooms.galleryCeiling) == (string.find(p.Name, "Upstand") ~= nil), p.Name)
		end
	end
	for _, name in { "ShellUpstand", "ShellLap", "HallUpstand", "HallLap", "HallCrown" } do
		assert(count[name] == #N.Plan.Hall, name .. " incomplete octagon")
	end
	assert(interior >= #Plan.walls, "missing partition laps")
	total += #group:GetChildren()
	print(interior, "interior head laps", #group:GetChildren() - interior, "perimeter parts")
end
checkSeals()
local function retained()
	local group = assert(walls:FindFirstChild("RetainedTrim"), "retained trim")
	local count: { [string]: number } = {}
	for _, p in group:GetChildren() do
		assert(
			p:IsA("BasePart") and p.Locked and p:GetAttribute(K.STRUCTURAL) and p.Anchored and not p.CanCollide,
			p.Name
		)
		count[p.Name] = (count[p.Name] or 0) + 1
		if p.Name == "JambPlate" or p.Name == "CasingFoot" or p.Name == "Casing" then
			local frame = N.cf(0, 0, 0):ToObjectSpace(p.CFrame)
			local x = frame.Position.X * frame.RightVector.X + frame.Position.Z * frame.RightVector.Z
			assert((math.abs(x) - p.Size.X / 2) * scale >= N.Plan.AxisWidth / 2 - tol, p.Name .. " clips arch")
		end
	end
	assert(count.Casing == 8 and count.ArchKey == 4 and count.CasingHead == 4, "four hall openings")
	assert(count.Pin == count.Rose and count.Rose == count.Saddle and count.Pin > 0, "balustrade fittings")
	local envelope = modules.ResidenceShell :: typeof(require("../Build/ResidenceShell"))
	for _, name in { "RevealBead", "BlindBracket", "SillReturn" } do
		assert(count[name] == 2 * #envelope.views(), name .. " at all window ends")
	end
	total += #group:GetChildren()
	print(#group:GetChildren(), "retained fittings", count.Pin, "clamp faces", #envelope.views(), "windows")
end
retained()
local function readingScreens()
	local group = assert(walls:FindFirstChild(Architecture.names.screens), "missing library dividers")
	local cores = 0
	for _, p in group:GetChildren() do
		assert(p:IsA("BasePart") and p.Anchored and not p.Locked and p.Transparency == 0, p.Name)
		if p.Name == Architecture.names.backing then
			assert(p.CanCollide and p.Color == N.P.Walnut[2], "solid walnut divider")
			cores += 1
		end
	end
	assert(cores == 4, "two flanking screens per side")
	total += #group:GetChildren()
end
readingScreens()
assert(#moving:GetChildren() == portalCount and #walls:GetChildren() == #Plan.walls + 3, "extra assembly")
assert(attenuated == 4, "music room attenuation")
print(
	"PASS residence93 architecture",
	total,
	"fixed parts",
	portalCount,
	"portals",
	leafCount,
	"leaves",
	partCount,
	"moving parts"
)
