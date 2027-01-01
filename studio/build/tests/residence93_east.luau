--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_east.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/Residence93Relief.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidenceSocialDecor.luau studio/build/Build/Residence93.luau studio/build/Build/Residence93EastDetails.luau studio/build/Build/Residence93EastCabinets.luau studio/build/Build/Residence93SuitesFit.luau studio/build/Build/ResidencePlumbing.luau studio/build/Build/Residence93Bath.luau studio/build/Build/ResidenceShellSkin.luau studio/build/Build/ResidenceShell.luau studio/build/Build/ResidenceGallery.luau studio/build/Build/Residence93EastCollection.luau studio/build/Build/Residence93EastHall.luau studio/build/Build/Residence93EastKitchen.luau studio/build/Build/Residence93EastSocial.luau studio/build/Build/Residence93EastGarden.luau studio/build/Build/Residence93EastLibrary.luau studio/build/Build/Residence93East.luau
-- Check fitted furniture and bindings in the offline construction frame.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, reliefSrc, furnitureSrc, decorSrc, actionSrc, detailSrc, caseSrc, fitSrc, plumbingSrc, bathSrc, skinSrc, shellSrc, gallerySrc, collectionSrc, hallSrc, kitchenSrc, socialSrc, gardenSrc, librarySrc, eastSrc =
	...
local Mock = require("../../context/tests/seoul_mock")
local Names = require("../Build/Residence93Names")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form, operations = require("./residence_form_fixture").load(formSrc, N)
local modules: { [string]: unknown } = {
	ResidenceNative = N,
	Residence93Form = Form,
	Residence93FinishesCut = require("../Build/Residence93FinishesCut"),
	Residence93Names = Names,
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
}
local function load(name: string, src: string)
	local m = Mock.load(src, name, modules)
	modules[name] = m
	return m
end
load("Residence93Relief", reliefSrc)
load("ResidenceFurniture", furnitureSrc)
load("ResidenceSocialDecor", decorSrc)
load("Residence93", actionSrc)
load("Residence93SuitesFit", fitSrc)
local A: typeof(require("../Build/Residence93EastDetails")) = load("Residence93EastDetails", detailSrc)
local C: typeof(require("../Build/Residence93EastCabinets")) = load("Residence93EastCabinets", caseSrc)
local function target(p: BasePart): Instance
	local ref = p:FindFirstChild(Names.Ref.Target)
	assert(ref and ref:IsA("ObjectValue") and ref.Value, p:GetFullName())
	return ref.Value
end
local function checkCase(kind: string, h: number)
	local test = Mock.new("Folder")
	local bay = C.case(test, 0, 0, -90, 2.4, 0.62, h, kind)
	local buttons = 0
	for _, p in bay:GetDescendants() do
		if p:IsA("BasePart") then
			assert(p.Anchored and math.min(p.Size.X, p.Size.Y, p.Size.Z) > 0, p:GetFullName())
			local up = N.cf(0, 0, 0):PointToObjectSpace(p.Position).Y
			assert(up <= h / N.MetresPerStud + Kit.Detail.JOINT_TOL, p:GetFullName())
			if p:HasTag(Names.Tag.Button) then
				buttons += 1
				assert(p:IsDescendantOf(target(p)), "handle and leaf must move together")
				local travel = p:GetAttribute(Names.Attr.Travel) :: Vector3
				assert(travel.X > 0 and math.abs(travel.Z) < Kit.Detail.JOINT_TOL, "slide within tracks")
			end
		end
	end
	assert(buttons > 0, "no sliding front for " .. kind)
end
for _, stock in C.Stock do
	assert(type(stock) == "string", "stock type")
	checkCase(stock, if stock == C.Stock.Coats then 2.15 else 0.88)
end
local group = A.sofa(Mock.new("Folder"), 0, 0, 45, 3.4, 1.3, 3, N.P.OatmealLinen)
local paired = 0
for _, p in group:GetChildren() do
	if p:IsA("Seat") then
		assert(p:HasTag(Names.Tag.Seat))
		local partner = p:FindFirstChild(Names.Ref.Partner)
		if partner and partner:IsA("ObjectValue") then
			paired += 1
			local mate = partner.Value
			assert(mate and mate:IsA("Seat") and mate ~= p, "partner reference")
			local side = p:GetAttribute(Names.Attr.Side)
			assert(
				type(side) == "number" and side * p.CFrame:PointToObjectSpace(mate.Position).X < 0,
				"left-right order"
			)
		end
	end
end
assert(paired == 2, "one pair and a single")

local Plan = require("../Build/Residence93Plan")
local Upper = require("../Build/Residence93StructurePlan")
modules.Residence93Plan = Plan
modules.Residence93StructurePlan = Upper
modules.ResidenceRooms = require("../Build/ResidenceRooms")
modules.ResidencePrivatePlan = require("../Build/ResidencePrivatePlan")
modules.ResidenceShellPlan = require("../Build/ResidenceShellPlan")
modules.ResidenceGalleryPlan = require("../Build/ResidenceGalleryPlan")
modules.ResidenceGalleryEdition = require("../Build/ResidenceGalleryEdition")
load("ResidencePlumbing", plumbingSrc)
load("Residence93Bath", bathSrc)
load("ResidenceShellSkin", skinSrc)
load("ResidenceShell", shellSrc)
load("ResidenceGallery", gallerySrc)
load("Residence93EastCollection", collectionSrc)
local Hall: typeof(require("../Build/Residence93EastHall")) = load("Residence93EastHall", hallSrc)
load("Residence93EastKitchen", kitchenSrc)
load("Residence93EastSocial", socialSrc)
load("Residence93EastGarden", gardenSrc)
load("Residence93EastLibrary", librarySrc)
local East: typeof(require("../Build/Residence93East")) = load("Residence93East", eastSrc)
local root: Folder = Mock.new("Folder")
East.build(root)
local count, seats, buttons, lights = 0, 0, 0, 0
for _, part in root:GetDescendants() do
	if part:IsA("BasePart") then
		count += 1
		assert(part.Anchored and math.min(part.Size.X, part.Size.Y, part.Size.Z) > 0, part:GetFullName())
		if part:IsA("Seat") then
			seats += 1
			assert(part:HasTag(Names.Tag.Seat) and part.CanTouch and part.CanCollide, part:GetFullName())
		end
		if part:HasTag(Names.Tag.Button) then
			buttons += 1
		end
	elseif part:IsA("Light") then
		lights += 1
		assert(part:HasTag(Names.Tag.Light), part:GetFullName())
	end
end
print("East totals", count, seats, buttons, lights)
local M = N.MetresPerStud
local frame = N.cf(0, 0, 0)
local tol = Kit.Detail.JOINT_TOL * M
local function extent(cf: CFrame, d: Vector3)
	local a, b, c = cf.RightVector, cf.UpVector, cf.LookVector
	return (math.abs(a.X * d.X) + math.abs(b.X * d.Y) + math.abs(c.X * d.Z)) * M / 2,
		(math.abs(a.Z * d.X) + math.abs(b.Z * d.Y) + math.abs(c.Z * d.Z)) * M / 2,
		(math.abs(a.Y * d.X) + math.abs(b.Y * d.Y) + math.abs(c.Y * d.Z)) * M / 2
end
local function check(part: BasePart)
	local pose = frame:ToObjectSpace(part.CFrame)
	local u, v, y = pose.Position.X * M, -pose.Position.Z * M, pose.Position.Y * M
	local du, dv, dh = extent(pose, part.Size)
	local label = part:GetFullName()
	local ceiling = Plan.rooms.Library.ceiling
	for _, r in Upper.cuts do
		if u - du >= r[1] - tol and u + du <= r[3] + tol and v - dv >= r[2] - tol and v + dv <= r[4] + tol then
			ceiling = Upper.roof
		end
	end
	assert(y + dh <= ceiling + tol, "ceiling " .. label)
	local function gap(x: number, z: number)
		local p = part.CFrame:PointToObjectSpace(N.cf(x, z, y).Position)
		local function delta(q: number, d: number)
			return math.max(0, math.abs(q) - d / 2) ^ 2
		end
		return math.sqrt(delta(p.X, part.Size.X) + delta(p.Y, part.Size.Y) + delta(p.Z, part.Size.Z)) * M
	end
	for _, pier in N.Plan.Piers do
		local clear = pier.r + Kit.Plan.CLEAR_COLUMN * M
		if math.abs(pier.u - u) < du + clear and math.abs(pier.v - v) < dv + clear then
			assert(gap(pier.u, pier.v) >= clear - tol, pier.name .. " " .. label)
		end
	end
	-- Test the plan against each projected oriented footprint, including
	-- sloping ring legs. Check circular joins separately below.
	local function clear(a: number, b: number, c: number, d: number, r: number)
		if
			math.abs(u - (a + c) / 2) > math.abs(a - c) / 2 + du + r
			or math.abs(v - (b + d) / 2) > math.abs(b - d) / 2 + dv + r
		then
			return true
		end
		local length = math.sqrt((c - a) ^ 2 + (d - b) ^ 2)
		local x, z = (c - a) / length, (d - b) / length
		local function separated(p: number, q: number)
			local function span(axis: Vector3, dim: number)
				return math.abs(axis.X * p - axis.Z * q) * dim * M / 2
			end
			local width = span(pose.RightVector, part.Size.X)
				+ span(pose.UpVector, part.Size.Y)
				+ span(pose.LookVector, part.Size.Z)
			local reach = length / 2 * math.abs(x * p + z * q) + r * math.abs(z * p - x * q)
			return math.abs((u - (a + c) / 2) * p + (v - (b + d) / 2) * q) >= width + reach - tol
		end
		if separated(x, z) or separated(-z, x) then
			return true
		end
		for _, axis in { pose.RightVector, pose.UpVector, pose.LookVector } do
			if math.abs(axis.Y) < tol and separated(axis.X, -axis.Z) then
				return true
			end
		end
		return false
	end
	-- The west route turns inside the entrance screen and again around the
	-- end of the north sofa. Include the reading lamp and planting.
	local fixture = part.Parent
	if fixture and (part.CanCollide or fixture.Name == "Lantern" or fixture.Name == "Planter") then
		local west, radius = 20.36, 0.9
		assert(
			clear(west, 28.15, 23.9, 28.15, radius)
				and clear(west, 27.25, west, 42.42, radius)
				and clear(west, 41.52, 22.85, 41.52, radius),
			"Studio B aisle " .. label
		)
	end
	for _, w in Plan.walls do
		if y - dh < w.top - tol and y + dh > w.base + tol then
			local function outside(lo: number, hi: number, width: number)
				if w.alongV then
					return clear(w.at, lo, w.at, hi, width)
				end
				return clear(lo, w.at, hi, w.at, width)
			end
			-- The mock does not orient lookAt tubes. Use physical solids
			-- for the wall test and all parts for the clear approaches.
			if part.CanCollide then
				assert(outside(w.lo, w.hi, w.depth / 2), w.name .. " " .. label)
			end
			for _, door in w.doors do
				assert(
					outside(door.centre - door.width / 2, door.centre + door.width / 2, w.depth / 2 + 1.8),
					door.name .. " " .. label
				)
			end
		end
	end
	if y - dh >= Upper.level - tol then
		return
	end
	for i, p in Plan.ring do
		local q = Plan.ring[i % #Plan.ring + 1]
		local r = Plan.ringWidth / 2
		assert(clear(p[1], p[2], q[1], q[2], r), "ring leg " .. i .. " " .. label)
		if math.abs(u - p[1]) < du + r and math.abs(v - p[2]) < dv + r then
			assert(gap(p[1], p[2]) >= r - tol, "ring turn " .. i .. " " .. label)
		end
	end
	assert(clear(-35, 0, 60, 0, 3) and clear(0, 18, 0, Upper.decks.library[2], 3), "gallery axis " .. label)
	for id, f in Upper.flights do
		local run = (f.rises - 1) * Upper.going
		assert(clear(f.u, f.v, f.u + run * f.du, f.v + run * f.dv, Upper.width / 2), id .. " " .. label)
	end
end
for _, p in root:GetDescendants() do
	if p:IsA("BasePart") then
		check(p)
	end
end
local actions: { [string]: number } = {}
local scenes: { [string]: boolean } = {}
local brightness: { [string]: boolean } = {}
local lit: { [string]: boolean } = {}
local wcSeats = 0
local water = 0
local named: { [string]: Instance } = {}
for _, p in root:GetDescendants() do
	if p:IsA("Model") then
		named[p.Name] = p
	end
	local room = p:GetAttribute(Names.Attr.Room)
	if p:HasTag(Names.Tag.Seat) and p:GetAttribute(Names.Attr.Kind) == Names.Pose.WC then
		wcSeats += 1
	elseif p:HasTag(Names.Tag.Water) then
		assert(p:IsA("BasePart") and not p.CanCollide and room == Names.Room.Garden, p:GetFullName())
		water += 1
	elseif p:HasTag(Names.Tag.Light) then
		assert(type(room) == "string", p:GetFullName())
		lit[room] = true
	elseif p:IsA("BasePart") and p:HasTag(Names.Tag.Button) then
		local kind = p:GetAttribute(Names.Attr.Kind)
		assert(type(kind) == "string", p:GetFullName())
		actions[kind] = (actions[kind] or 0) + 1
		if kind == Names.Control.Scene or kind == Names.Control.Brightness or kind == Names.Control.Central then
			assert(type(room) == "string", p:GetFullName())
			if kind == Names.Control.Scene then
				scenes[room] = true
			elseif kind == Names.Control.Brightness then
				brightness[room] = true
			end
		elseif p:GetAttribute(Names.Attr.Travel) then
			assert(p:IsDescendantOf(target(p)), p:GetFullName())
		else
			local output = target(p)
			assert(output:IsDescendantOf(root) and output:HasTag(Names.Tag.Device), p:GetFullName())
			assert(
				output:GetAttribute(Names.Attr.Kind) == kind and output:GetAttribute(Names.Attr.Room) == room,
				p:GetFullName()
			)
		end
	end
end
-- The switch plate must bear on the solid east face of the prep return.
-- Check the stance against the full fittings, including the curved tray.
local function gardenSwitch()
	local panel = assert(named[Names.Room.Garden]:FindFirstChild("ScenePanel"))
	local plate = panel:FindFirstChild("Plate")
	assert(plate and plate:IsA("BasePart"), "garden switch backing")
	local pose = frame:ToObjectSpace(plate.CFrame)
	local u, v = pose.Position.X * M, -pose.Position.Z * M
	local du, dv = extent(pose, plate.Size)
	local support = false
	for _, wall in Plan.walls do
		if wall.name == "PrepEast" then
			support = wall.alongV
				and #wall.doors == 0
				and math.abs(u - du - (wall.at + wall.depth / 2)) < tol
				and v - dv > wall.lo
				and v + dv < wall.hi
		end
	end
	assert(support, "garden switch not mounted to prep return")
	local radius = Kit.Plan.CLEAR_AISLE * M / 2
	local x = u - du + radius + 0.01
	local controls = 0
	local closest = math.huge
	for _, p in root:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		local q = frame:PointToObjectSpace(p.Position) * M
		if p.Parent == panel and p:HasTag(Names.Tag.Button) then
			assert(q.X > u + du and x - q.X < radius and math.abs(-q.Z - v) < dv, "garden switch faces its approach")
			controls += 1
		elseif p.CanCollide and q.Y < Kit.Plan.AVATAR_H * M and math.abs(q.X - x) < 5 and math.abs(-q.Z - v) < 5 then
			local w, d = extent(frame:ToObjectSpace(p.CFrame), p.Size)
			local round = if p.Name == "Foundation" then 1.44 else 0
			local dx = math.max(0, math.abs(q.X - x) - w + round)
			local dy = math.max(0, math.abs(-q.Z - v) - d + round)
			local gap = math.sqrt(dx * dx + dy * dy) - round
			assert(gap >= radius - tol, "switch approach " .. p:GetFullName())
			closest = math.min(closest, gap)
		end
	end
	assert(controls == 2, "two garden lighting controls")
	print("Garden switch U,V,stand U,nearest fitting", u, v, x, closest)
end
gardenSwitch()

local function reflectingTray()
	local tray = named.ReflectingTray
	local function solid(name: string): BasePart
		local p = tray:FindFirstChild(name)
		assert(p and p:IsA("UnionOperation"), name)
		return p
	end
	local sheet, bed, rim = solid("StillWater"), solid("StreamBed"), solid("Shore")
	assert(sheet:HasTag(Names.Tag.Water) and not tray:FindFirstChild("Ripple"), "one stationary pool body")
	assert(
		sheet.Material == Kit.Palette.Glass[1]
			and sheet.Transparency >= 0.5
			and sheet.Transparency < 0.85
			and not sheet.CastShadow,
		"bed visible through glass"
	)
	assert(sheet.Reflectance > 0 and sheet.Reflectance < Kit.Palette.Water.Reflectance, "restrained reflection")
	local function span(p: BasePart)
		local cf = frame:ToObjectSpace(p.CFrame)
		local _, _, dh = extent(cf, p.Size)
		return cf.Position.Y * M - dh, cf.Position.Y * M + dh
	end
	local low, high = span(sheet)
	local centreDelta = sheet.CFrame:PointToObjectSpace(bed.Position) * M
	assert(
		math.abs(centreDelta.X) + math.abs(centreDelta.Z) < tol
			and sheet.Size.X == bed.Size.X
			and sheet.Size.Z == bed.Size.Z,
		"bed under entire water surface"
	)
	local _, bottom = span(bed)
	local lip, top = span(rim)
	assert(
		math.abs(low - bottom) < tol and math.abs(lip - high) < tol and high - low > 0.2 and top > high,
		"submerged bed and raised coping"
	)
	assert(
		math.abs(sheet.Size.X * M - 6.246) < tol and math.abs(sheet.Size.Z * M - 3.296) < tol,
		"one full-width sheet"
	)
	local bank, kerb = solid("Bank"), solid("Kerb")
	local cuts = 0
	for _, op in operations do
		if op.output == bank or op.output == kerb then
			assert(op.subtract and #op.others == 1, "pierced bank")
			local hole = op.others[1]
			local centre = sheet.CFrame:PointToObjectSpace((op.output.CFrame * hole.CFrame).Position) * M
			assert(
				math.abs(centre.X) + math.abs(centre.Z) < tol
					and hole.Size.X == rim.Size.X
					and hole.Size.Z == rim.Size.Z,
				"rim registers in aperture"
			)
			cuts += 1
		end
	end
	assert(cuts == 2, "unobstructed bowl")
	local pebbles, steps = 0, 0
	local sight = false
	for _, p in tray:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local a, b = span(p)
		if p.Name == "Pebble" then
			assert(p.Transparency == 0 and a < bottom and b > bottom and b < high, "submerged pebble")
			pebbles += 1
			-- Standing directly north of the eastern shingle fan, the
			-- eye-to-bed ray must clear the coping before entering water.
			local q = frame:PointToObjectSpace(p.Position) * M
			if math.abs(q.X - 44.69) < tol and math.abs(-q.Z - 5.48) < tol then
				local edge = -frame:PointToObjectSpace(rim.Position).Z * M + rim.Size.Z * M / 2
				local height = b + (Kit.Plan.AVATAR_H * M - b) * (edge + q.Z) / (8.4 + q.Z)
				assert(height > top, "standing view masked by coping")
				print("Garden depth, freeboard, standing sight margin", high - low, top - high, height - top)
				sight = true
			end
		elseif p.Name == "SteppingStone" then
			assert(a < high and b > top and p.CanCollide, "stone reaches above water")
			steps += 1
		end
	end
	assert(sight and pebbles >= 50 and steps == 4, "missing underwater shingle or crossing")
end
reflectingTray()

-- Exercise every installed copy rather than a representative detached
-- model. The CSG fixture records cutters but cannot verify triangulation.
local function coverage()
	local fittings: { [string]: { string } } = {
		Chair = { "Crown", "BackPad" },
		Bench = { "Crown", "Cap" },
		Stool = { "Crown", "Pan" },
		Sofa = { "Bolster", "Arm", "OakDeck" },
		Monograph = { "ClothCover", "Ribbon" },
		Planter = { "Leaf", "Glaze" },
		CloudPine = { "Leaf" },
		Lantern = { "Shade", "BrassBezel" },
		LacquerTable = { "Centre", "Plinth", "Ribbon" },
		SlidingFront = { "Panel", "RecessedPull" },
		MoonJar = { "Porcelain", "Mouth" },
		Shelving = { "Volume", "Shelf" },
		PullOut = { "Front", "Pull" },
		BreakfastSetting = { "Cup", "Handle", "Dish", "PlateFoot", "GiltEdge", "WovenMat" },
		Cover = { "Dish", "PlateFoot", "GiltEdge", "Placemat" },
		Washer = { "Seal", "Bezel" },
		Dryer = { "Seal", "Bezel" },
	}
	local counts: { [string]: number } = {}
	local function cast(model: Instance, label: string): BasePart
		local p = model:FindFirstChild(label)
		assert(p and p:IsA("UnionOperation"), model:GetFullName() .. " missing shaped " .. label)
		return p
	end
	for _, model in root:GetDescendants() do
		local family = model.Name
		if model:IsA("Model") and fittings[family] then
			counts[family] = (counts[family] or 0) + 1
			for _, name in fittings[family] do
				cast(model, name)
			end
			if family == "BreakfastSetting" or family == "Cover" then
				local pair = 0
				for _, p in model:GetChildren() do
					if p.Name == "Chopstick" then
						pair += 1
					end
				end
				assert(pair == 2, "missing chopstick pair")
			end
		elseif
			family == "ArcCrown"
			or family == "ArcInlay"
			or family == "Dish"
			or family == "Cup"
			or family == "Goblet"
			or family == "Wok"
		then
			assert(model:IsA("UnionOperation"), model:GetFullName())
			counts[family] = (counts[family] or 0) + 1
		end
	end
	for family in fittings do
		assert(counts[family], family)
	end
	local expected: { [string]: number } =
		{ BreakfastSetting = 4, Cover = 12, ArcInlay = 5, ArcCrown = 5, Wok = 2, PullOut = 17 }
	for family, n in expected do
		assert(counts[family] == n, family .. " count")
	end
	local island = assert(named[Names.Room.Kitchen]:FindFirstChild("Island"))
	local slab = cast(island, "Centre")
	assert(math.abs(slab.Size.X * M - 7.64) < tol and math.abs(slab.Size.Z * M - 1.17) < tol, "island profile")
	assert(not island:FindFirstChild("Return"), "stepped island")
	local labels = {}
	for k, v in counts do
		table.insert(labels, k .. "=" .. v)
	end
	table.sort(labels)
	print("East shaped families", table.concat(labels, ", "))
end
coverage()
-- QuieterEdge's visible seam is a single true diagonal. Inspect the cut
-- stock, the clipping planes and the die used to hollow out its binding.
local function quietCorner()
	local quiet = named.QuieterEdge
	local rug = assert(quiet:FindFirstChild("BoundRug"))
	assert(#rug:GetChildren() == 8, "six rectangular courses, one diagonal border and one inset")
	local function near(a: number, b: number)
		assert(math.abs(a - b) < tol, `salon rug {a}, expected {b}`)
	end
	local function bevel(name: string, margin: number)
		local part = rug:FindFirstChild(name)
		assert(part and part:IsA("UnionOperation"), name)
		local pose = frame:ToObjectSpace(part.CFrame)
		near(pose.RightVector.X, 12 / 13)
		near(-pose.RightVector.Z, 5 / 13)
		-- Signed distance from the lower tangent to the gallery centreline.
		local centre = pose.Position * M
		near(((-centre.Z + 24) * 12 - (centre.X - 35) * 5) / 13 - part.Size.Z * M / 2, Plan.ringWidth / 2 + margin)
		for _, op in operations do
			if op.output ~= part then
				continue
			end
			assert(op.subtract and #op.others == (if margin > 0 then 4 else 5), name)
			local base = pose * op.stock.CFrame:Inverse()
			local function clip(k: number)
				local tool = op.others[k]
				local pt = (base * tool.CFrame).Position * M
				return if k < 3
					then pt.X + (if k == 1 then 1 else -1) * tool.Size.X * M / 2
					else -pt.Z + (if k == 3 then 1 else -1) * tool.Size.Z * M / 2
			end
			near(clip(1), 41.5)
			near(clip(2), 44 - margin)
			near(clip(3), -19 + margin)
			near(clip(4), -17.75)
			return op
		end
		error("missing installed diagonal")
	end
	local outer = bevel("MitredBinding", 0)
	local inset = bevel("WovenField", 0.125)
	local die = outer.others[5]
	assert(die:IsA("UnionOperation") and die.Size.Y > outer.stock.Size.Y, "cut through the entire border")
	assert(
		die.CFrame == inset.stock.CFrame and die.Size.X == inset.stock.Size.X and die.Size.Z == inset.stock.Size.Z,
		"matching field"
	)
	local coffee = assert(quiet:FindFirstChild("LacquerTable"))
	local surface = coffee:FindFirstChild("Centre")
	assert(surface and surface:IsA("UnionOperation") and not coffee:FindFirstChild("Return"), "continuous lacquer slab")
	near(surface.Size.X * M, 2.15)
	near(surface.Size.Z * M, 0.7)
end
quietCorner()
-- The southwest hall face follows the octagon. Extremes of an oriented
-- box projected on its normal vary linearly over the whole slide stroke.
local function laundryCorner()
	local hall = N.Plan.Hall
	local a, b = hall[#hall], hall[1]
	local bearing = math.deg(math.atan2(a[2] - b[2], a[1] - b[1]))
	local wall = N.cf(a[1], a[2], 0, bearing)
	local fronts = 0
	for _, button in named[Names.Room.Laundry]:GetDescendants() do
		if not button:IsA("BasePart") or button:GetAttribute(Names.Attr.Kind) ~= Names.Slide.Cabinet then
			continue
		end
		if frame:PointToObjectSpace(button.Position).X * M <= Plan.rooms.Laundry.u1 then
			continue
		end
		local front = target(button)
		local bay = assert(front.Parent, "missing laundry bay")
		local slide = button.CFrame:VectorToWorldSpace(button:GetAttribute(Names.Attr.Travel) :: Vector3)
		local motion = wall:VectorToObjectSpace(slide) * M
		local fixed, moving = math.huge, math.huge
		for _, part in bay:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			end
			local pose = wall:ToObjectSpace(part.CFrame)
			local _, depth = extent(pose, part.Size)
			local closed = -pose.Position.Z * M - depth
			if part:IsDescendantOf(front) then
				moving = math.min(moving, closed, closed - motion.Z)
			else
				fixed = math.min(fixed, closed)
			end
		end
		assert(
			fixed >= 0 and fixed < math.huge and moving >= 0 and moving < math.huge,
			"laundry case crosses hall chamfer"
		)
		assert(motion.X > 0 and math.abs(motion.Z) < tol, "laundry slide must follow chamfer")
		fronts += 1
	end
	assert(fronts == 1, "missing laundry corner front")
end
laundryCorner()
-- The two detached items must be exactly the fittings made by the room
-- constructor. No surrounding cabinet, sofa, lamp or artwork travels with them.
local function checkReturns()
	local stage = Mock.new("Folder")
	local ledge = Hall.ledge(stage)
	local pane = Hall.winePane(stage)
	assert(#stage:GetDescendants() == 4 and #ledge:GetChildren() == 2, "only dado, cap and fixed glass")
	local function same(a: BasePart, b: BasePart)
		assert(a.Name == b.Name and a.Size == b.Size and a.CFrame == b.CFrame, a:GetFullName())
		assert(a.Material == b.Material and a.Color == b.Color and a.CanCollide == b.CanCollide, a:GetFullName())
		assert(a:GetAttribute(Names.Attr.Travel) == b:GetAttribute(Names.Attr.Travel), a:GetFullName())
	end
	local walk = named.CeramicWalk
	local installed = assert(walk:FindFirstChild(ledge.Name), "missing ceramic ledge")
	assert(#installed:GetDescendants() == 2, "blind china must have no sliding fronts")
	for _, part in ledge:GetChildren() do
		local match = installed:FindFirstChild(part.Name)
		assert(part:IsA("BasePart") and match and match:IsA("BasePart"), part.Name)
		same(part, match)
	end
	local china, pulls = 0, 0
	for _, child in walk:GetChildren() do
		if child.Name == C.Stock.China then
			china += 1
			for _, item in child:GetDescendants() do
				if item:HasTag(Names.Tag.Button) then
					pulls += 1
				end
			end
		end
	end
	assert(china == 5 and pulls == 18, "keep all accessible china fronts")
	local prior = C.case(Mock.new("Folder"), 24.49, -7.02, -90, 5.65, 0.86, 2.47, C.Stock.Wine)
	local function bank(caseModel: Instance, skip: Instance): { BasePart }
		local result: { BasePart } = {}
		for _, part in caseModel:GetDescendants() do
			if part:IsA("BasePart") and part ~= skip and not part:IsDescendantOf(skip) then
				table.insert(result, part)
			end
		end
		return result
	end
	local blocked: Instance? = nil
	for _, part in prior:GetDescendants() do
		if part:IsA("BasePart") and part:HasTag(Names.Tag.Button) then
			local at = frame:PointToObjectSpace(part.Position) * M
			if math.abs(at.X - 24.945) < tol and math.abs(at.Z - 4.29) < tol then
				blocked = target(part)
			end
		end
	end
	assert(blocked, "missing corner control in ordinary case")
	local expected = bank(prior, blocked)
	local found = 0
	for _, part in root:GetDescendants() do
		if part.Name ~= pane.Name or not part:IsA("BasePart") then
			continue
		end
		found += 1
		same(part, pane)
		assert(not part:HasTag(Names.Tag.Button), "fixed glass must not prompt")
		local fitted = bank(assert(part.Parent, "missing return"), part)
		assert(#expected == 679 and #fitted == #expected, "preserve every unaffected part of the wine bank")
		local reachable = 0
		for i, item in fitted do
			same(item, expected[i])
			if item:HasTag(Names.Tag.Button) then
				reachable += 1
				local at = frame:PointToObjectSpace(item.Position) * M
				assert(at.Z >= 5.411 - tol, "corner return hides the pull")
			end
		end
		assert(reachable == 4, "keep the remaining wine fronts")
	end
	assert(found == 1, "one blind corner")
end
checkReturns()
-- Reserve the full drum footprint at cushion height. Evaluate oriented
-- pads, rails, sofa arms and the neighbouring lacquer table in their own frames.
local function teaClearance(name: string)
	local room = named[name]
	local drum = assert(room:FindFirstChild("Drum"), name .. " tea table")
	local top = drum:FindFirstChild("Top")
	assert(top and top:IsA("BasePart"), "missing tea surface")
	local radius = top.Size.Y * M / 2
	local checked = 0
	for _, p in room:GetDescendants() do
		if not p:IsA("BasePart") or not p.CanCollide or p:IsDescendantOf(drum) then
			continue
		end
		local relative = p.CFrame:PointToObjectSpace(top.Position)
		-- A turned cylinder or upright upholstery mould can use any local
		-- axis as vertical. Project its two horizontal axes into the plan.
		local function planar(coordinate: number, span: number, axis: Vector3)
			if math.abs(axis.Y) > 1 - tol then
				return 0
			end
			assert(math.abs(axis.Y) < tol, "tilted collider requires a polygon projection")
			return math.max(0, math.abs(coordinate) - span / 2) ^ 2
		end
		local distanceSquared = planar(relative.X, p.Size.X, p.CFrame.RightVector)
			+ planar(relative.Y, p.Size.Y, p.CFrame.UpVector)
			+ planar(relative.Z, p.Size.Z, p.CFrame.LookVector)
		assert(math.sqrt(distanceSquared) * M >= radius, "tea table overlaps " .. p:GetFullName())
		if p:IsA("Seat") then
			checked += 1
		end
	end
	assert(checked > 0, "missing seats in " .. name)
end
teaClearance(Names.Room.Salon)
teaClearance(Names.Room.StudioB)
-- The three pull-out banks move in straight lines. Project their complete
-- sweeps into each handle frame and test neighbours in the same frame.
local function drawerSweeps(room: Instance, expected: number)
	local parts = room:GetDescendants()
	local drawers = 0
	for _, pull in parts do
		if not pull:IsA("BasePart") or pull:GetAttribute(Names.Attr.Kind) ~= Names.Slide.Drawer then
			continue
		end
		local moving = target(pull)
		local stroke = pull:GetAttribute(Names.Attr.Travel) :: Vector3
		assert(stroke.Z < 0 and math.abs(stroke.X) + math.abs(stroke.Y) < tol, "drawer travels out")
		local function bounds(p: BasePart)
			local pose = pull.CFrame:ToObjectSpace(p.CFrame)
			local w, d, h = extent(pose, p.Size)
			local q = pose.Position * M
			return q.X - w, q.X + w, q.Y - h, q.Y + h, q.Z - d, q.Z + d
		end
		local x0, x1, y0, y1, z0, z1 = bounds(pull)
		for _, p in moving:GetDescendants() do
			if p:IsA("BasePart") then
				local l, r, b, t, f, k = bounds(p)
				for _, pier in N.Plan.Piers do
					local q = pull.CFrame:PointToObjectSpace(N.cf(pier.u, pier.v, 0).Position) * M
					local dx = math.max(l - q.X, q.X - r, 0)
					local dz = math.max(f + stroke.Z * M - q.Z, q.Z - k, 0)
					local clearance = math.sqrt(dx ^ 2 + dz ^ 2) - pier.r
					assert(clearance >= Kit.Plan.CLEAR_COLUMN * M - tol, "drawer stroke approaches " .. pier.name)
				end
				x0, x1 = math.min(x0, l), math.max(x1, r)
				y0, y1 = math.min(y0, b), math.max(y1, t)
				z0, z1 = math.min(z0, f), math.max(z1, k)
			end
		end
		z0 += stroke.Z * M
		for _, p in parts do
			if p:IsA("BasePart") and not p:IsDescendantOf(moving) then
				local l, r, b, t, f, k = bounds(p)
				assert(
					l >= x1 - tol or r <= x0 + tol or b >= y1 - tol or t <= y0 + tol or f >= z1 - tol or k <= z0 + tol,
					"drawer obstructed by " .. p:GetFullName()
				)
			end
		end
		drawers += 1
	end
	assert(drawers == expected, "drawer count " .. room.Name)
end
drawerSweeps(named.NorthWalk, 4)
drawerSweeps(named[Names.Room.Kitchen], 9)
drawerSweeps(named[Names.Room.StudioA], 4)
local device = Names.Device
assert(actions[device.Laundry] == 4 and actions[device.Wok] == 2, "appliance counts")
assert(wcSeats == 2, "WC1 and WC2 seats")
assert(
	actions.Glass == nil and actions[Names.Control.Central] == 2 and water == 1,
	"decorative glass, controls and water"
)
for room in lit do
	assert(scenes[room] and brightness[room], "missing circuit control " .. room)
end
local function places(name: string, n: number)
	local groupModel = assert(named[name], name)
	local actual = 0
	for _, p in groupModel:GetDescendants() do
		if p:IsA("Seat") then
			actual += 1
		end
	end
	assert(actual == n, name .. " has " .. actual .. " seats")
end
places("SupperForTwelve", 12)
places("Breakfast", 6)
local breakfast = named.Breakfast
local centre = breakfast:FindFirstChild("Tulip")
assert(centre and centre:IsA("BasePart"), "Breakfast pedestal")
for _, seat in breakfast:GetDescendants() do
	if seat:IsA("Seat") then
		local point = seat.CFrame:PointToObjectSpace(centre.Position)
		assert(point.Z < 0 and math.abs(point.X) < -point.Z, "Breakfast chair faces away from its table")
	end
end
places("AtlasTable", 6)
places("UpperReadingRoom", 4)
places("SharedStudy", 5)
local function checkStudy()
	local m = named.SharedStudy
	local desk = assert(m:FindFirstChild("Table"))
	local top = desk:FindFirstChild("Worktop")
	assert(top and top:IsA("UnionOperation"), "shared cut worktop")
	local mortises = 0
	for _, cut in operations do
		if cut.output == top and cut.subtract then
			mortises += #cut.others
		end
	end
	assert(mortises == 5, "recessed sockets")
	local circuit: { [string]: boolean } = {}
	for i = 1, 5 do
		local place = assert(m:FindFirstChild("Place" .. i))
		local room = ""
		local inventory: { [string]: number } = {}
		for _, item in place:GetDescendants() do
			inventory[item.Name] = (inventory[item.Name] or 0) + 1
			if item:IsA("Seat") then
				local p = item.CFrame:PointToObjectSpace(top.Position)
				assert(p.Z < 0 and math.abs(p.X) < top.Size.X / 2, "reader facing outside")
			end
			if item:IsA("Light") or item:HasTag(Names.Tag.Button) then
				local key = item:GetAttribute(Names.Attr.Room)
				assert(type(key) == "string" and (room == "" or room == key), "mixed study circuit")
				room = key
			end
			if item:IsA("BasePart") and item.Name == "Socket" then
				local socket = top.CFrame:PointToObjectSpace(item.Position)
				if item.Parent == place then
					assert(socket.Y < top.Size.Y / 2, "socket proud")
				end
			end
		end
		assert(inventory.Seat == 1 and inventory.Lantern == 1 and inventory.Switch == 2, "desk service")
		assert(inventory.Outlet == 1 and inventory.Contact == 4 and inventory.PowerRim == 1, "power")
		assert(inventory.BagShelf == 1 and inventory.BagSide == 2 and inventory.BagBack == 1, "bag storage")
		assert(inventory.Blotter == 1 and inventory.Folio == 1 and inventory.Monograph == 1, "writing space")
		assert(not circuit[room] and scenes[room] and brightness[room] and lit[room], "individual task circuit")
		circuit[room] = true
	end
	local shelf = assert(m:FindFirstChild("ReferenceShelf"))
	local volumes = 0
	for _, item in shelf:GetDescendants() do
		if item.Name == "Volume" then
			volumes += 1
		end
	end
	assert(volumes >= 5, "reference books")
end
checkStudy()
places(Names.Room.Kitchen, 4)
places(Names.Room.Garden, 14)
places(Names.Room.StudioA, 5)
places(Names.Room.StudioB, 8)
places("NorthWalk", 10)
for _, name in { "Mist", "Orbit", "Indigo", "Counterweight", "Tide", "Pendulum", "Fulcrum", "HighPass", "Foothills" } do
	assert(named[name] and #named[name]:GetChildren() > 0, "missing edition " .. name)
end
print("PASS east residence clearance, stock, seating, controls and gallery")
