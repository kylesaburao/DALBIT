--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Use the original picture and stair constructors. Only the withdrawn grip
-- fittings are stand-ins, with the names, multiplicities and classes from Edit.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Figures = require("../Build/ResidenceArtFiguresPlan")
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))
type Survey = typeof(require("../Build/Residence93FitoutSurvey"))
type Hall = typeof(require("../Build/Residence93HallSwap"))
type Swap = typeof(require("../Build/Residence93FitoutSwap"))
type Compare = (Instance, Instance, number) -> ()
local Geometry = require("./residence_form_fixture")
type Operation = Geometry.Operation
local FIXED, RAIL, GLAZING = "ArchitecturalInlay", "Handrail", "ChampagneGlass"

local function sample(root: Folder, n: Native, modules: { [string]: unknown }, survey: Survey): (Folder, Instance)
	local k, names = n.Kit, survey.names
	local old = Mock.new("Folder")
	old.Name = root.Name
	local art = modules.ResidenceArt :: typeof(require("../Build/ResidenceArt"))
	local stairs = modules.ResidenceSteps :: typeof(require("../Build/ResidenceSteps"))
	local craft = modules.Residence93Craft :: typeof(require("../Build/Residence93Craft"))
	local c = modules.Residence93CraftKit :: Kit
	local placing = modules.OnFrame :: typeof(require("../Build/OnFrame"))
	art.hall(k.folder(old, names.art))
	local steps = k.folder(old, names.steps)
	stairs.build(steps)
	k.folder(old, names.group)
	local fixed = n.model(k.folder(k.folder(old, craft.root), names.gallery), FIXED)
	for _, stair in steps:GetChildren() do
		local mount = n.model(fixed, stair.Name)
		local function stock(base: BasePart, key: string)
			local part = Mock.new(if key == "Cloisonne" then "Part" else "UnionOperation")
			part.Name, part.CFrame, part.Size = key, base.CFrame, base.Size
			k.finish(part, n.P.Walnut, c.DECOR)
			part.CanQuery = false
			part.Parent = mount
		end
		for _, p in c.parts(stair, "CapRail") do
			for _, key in { "GripSeat", "HandRest", "KeeperBand", "KeeperBand" } do
				stock(p, key)
			end
		end
		if stair.Name == "Balcony" then
			for _, p in c.parts(stair, "Newel") do
				for _, key in { "Capital", "Saddle", "Rose", "Cloisonne" } do
					stock(p, key)
				end
			end
		end
	end
	k.structural(fixed)
	placing.set(old, k.Building, k.Y0)
	return old, fixed
end

-- Every envelope stays in its own opening. The portraits are behind
-- the front glass and the seasons stand proud of their silk grounds.
local function pictures(c: Kit, art: Instance, relief: Instance, seasons: { string }, n: Native)
	local d = n.Kit.Detail
	local function check(title: string, surface: BasePart, front: number, back: number)
		local curved = 0
		for _, p in c.one(relief, title):GetChildren() do
			assert(p:IsA("BasePart") and p.CanQuery == false and not p.CanCollide and not p.CanTouch, title)
			local q = surface.CFrame:ToObjectSpace(p.CFrame)
			local x, y, z = q.RightVector * (p.Size.X / 2), q.UpVector * (p.Size.Y / 2), q.LookVector * (p.Size.Z / 2)
			local a = math.abs(q.Position.X) + math.abs(x.X) + math.abs(y.X) + math.abs(z.X)
			local b = math.abs(q.Position.Y) + math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y)
			local r = math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
			assert(a <= surface.Size.X / 2 and b <= surface.Size.Y / 2, "outside opening " .. p:GetFullName())
			assert(
				q.Position.Z - r >= front - d.JOINT_TOL and q.Position.Z + r <= back + d.JOINT_TOL,
				"depth " .. p:GetFullName()
			)
			curved += if p:IsA("UnionOperation") then 1 else 0
		end
		assert(curved > 0, title .. " missing relief")
	end
	for index, title in Figures.titles do
		if index == 2 or index == 4 then
			assert(relief:FindFirstChild(title) == nil, "unexpected layer")
			continue
		end
		local panel = c.one(art, title)
		local glass = c.part(c.one(panel, "Mount"), GLAZING)
		local opal = c.part(panel, Figures.names.opal)
		check(title, glass, glass.Size.Z / 2, glass.CFrame:PointToObjectSpace(opal.Position).Z - opal.Size.Z / 2)
	end
	for _, title in seasons do
		local panel = c.one(c.one(art, "Promenade"), title)
		local brushes = c.parts(panel, "Brush")
		local ground = brushes[1]
		for _, p in brushes do
			if p.Size.X > ground.Size.X then
				ground = p
			end
		end
		assert(panel:FindFirstChild("Leaf") == nil, title .. " old angular petal")
		check(title, ground, d.FINISH_T - 2 * d.GLASS_T, -ground.Size.Z / 2)
	end
end

local function unrelated(root: Folder, art: Instance, api: Hall, swap: Swap)
	local wrong = Mock.new("Folder")
	wrong.Parent = Mock.ServerStorage
	local before, after = Mock.new("Model"), Mock.new("Model")
	before.Parent = art
	swap.apply(root, wrong, "other", { before }, { { item = after, home = art } }, function()
		return "other"
	end)
	assert(not pcall(api.restore, root, wrong) and after.Parent == art, "accepted another stage")
	swap.restore(root, wrong)
	before:Destroy()
	wrong:Destroy()
end

-- Measure the original solid rectangles and end wedges of a carved bank.
-- A true high end is the wedge's +Z end. Work in the local cutting jig.
local function crest(op: Operation, x: number, tol: number): number
	local peak = -math.huge
	local function edge(part: BasePart)
		local q, s = part.CFrame, part.Size
		if part:IsA("Part") then
			if math.abs(x - q.Position.X) <= s.Y / 2 + tol then
				peak = math.max(peak, q.Position.Y + s.X / 2)
			end
		else
			assert(part:IsA("WedgePart"))
			local broad = q.Position - q.LookVector * (s.Z / 2)
			local side = q.UpVector * (s.Y / 2)
			for _, p in { broad + side, broad - side, q.Position + q.LookVector * (s.Z / 2) - side } do
				if math.abs(x - p.X) <= tol then
					peak = math.max(peak, p.Y)
				end
			end
		end
	end
	edge(op.stock)
	for _, p in op.others do
		edge(p)
	end
	return peak
end

local function intercepts(p: BasePart, start: Vector3, target: Vector3): boolean
	local origin = p.CFrame:PointToObjectSpace(start)
	local delta = p.CFrame:PointToObjectSpace(target) - origin
	local enter, leave = 0, 1
	local function slab(x: number, d: number, half: number): boolean
		if d == 0 then
			return math.abs(x) <= half
		end
		local a, b = (-half - x) / d, (half - x) / d
		enter = math.max(enter, math.min(a, b))
		leave = math.min(leave, math.max(a, b))
		return enter < leave
	end
	return slab(origin.X, delta.X, p.Size.X / 2)
		and slab(origin.Y, delta.Y, p.Size.Y / 2)
		and slab(origin.Z, delta.Z, p.Size.Z / 2)
end

-- Use the entire fitted hall. Include non-queryable trim, stairs, art,
-- doors and architecture. Only the stacked petals of a single spray may
-- deliberately overlap one another.
local function landing(root: Folder, n: Native, c: Kit, modules: { [string]: unknown }, work: Instance)
	local art = modules.ResidenceArt :: typeof(require("../Build/ResidenceArt"))
	local river = modules.Residence93HallRiver :: typeof(require("../Build/Residence93HallRiver"))
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local k, s = n.Kit, n.Plan.Stair
	local eye = (k.Plan.AVATAR_H - k.Profile.Display.Rig.Head.Y / 2) * n.MetresPerStud
	local at = n.cf(-(s.landingStartU + s.landingEndU) / 2, 0, s.landingH + eye)
	local observer = (frame.cframe(k.Building, k.Y0) * at).Position
	local group = c.one(work, river.names.root)
	local marks: { BasePart } = {}
	local reach = 0
	for index, panel in { 1, 2, 5, 6 } do
		local branch = c.one(c.one(group, river.leaves[panel]), art.seasons[index])
		assert(#branch:GetChildren() > 0, "empty season")
		for _, part in branch:GetChildren() do
			assert(part:IsA("BasePart"))
			table.insert(marks, part)
			reach = math.max(reach, (part.Position - observer).Magnitude)
		end
	end
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency ~= 1 then
			local radius = p.Size.Magnitude / 2
			if (p.Position - observer).Magnitude > reach + radius or p.Position.Y + radius < observer.Y then
				continue
			end
			for _, mark in marks do
				if p.Parent ~= mark.Parent and intercepts(p, observer, mark.Position) then
					error(p:GetFullName() .. " obscures " .. mark:GetFullName())
				end
			end
		end
	end
	print("Seasonal inlay seen from west landing", #marks)
end

local function panorama(n: Native, c: Kit, work: Instance, modules: { [string]: unknown }, operations: { Operation })
	local river = modules.Residence93HallRiver :: typeof(require("../Build/Residence93HallRiver"))
	local names, k, scale, layout = river.names, n.Kit, n.MetresPerStud, n.Plan
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local west = frame.cframe(k.Building, k.Y0) * n.cf(layout.HallWall - layout.Hall[3][1], 0, layout.AxisHead, 90)
	local group = c.one(work, names.root)
	local carved: { [Instance]: Operation } = {}
	for _, op in operations do
		carved[op.output] = op
	end
	local previous: { [string]: number } = {}
	local right: number? = nil
	local tol = k.Detail.JOINT_TOL
	local reveals = 0
	for index, title in river.leaves do
		local leaf = c.one(group, title)
		local base = c.part(leaf, names.sky)
		local centre = west:PointToObjectSpace(base.Position)
		local half = base.Size.X / 2
		assert(math.abs(centre.Z - base.Size.Y / 2) < tol and centre.Y > base.Size.Z / 2, "ground off wall")
		assert((centre.Y + base.Size.Z / 2) * scale < layout.ArtTop - layout.AxisHead, "above art line")
		if right then
			assert(math.abs(centre.X - half - right - k.Detail.PANELLING_REVEAL) < tol, "panel spacing")
		end
		right = centre.X + half
		local depth = centre.Z + base.Size.Y / 2
		for _, key in { names.haze, names.far, names.near, names.lip } do
			local p = c.part(leaf, key)
			local op = assert(carved[p], "uncarved " .. key)
			local cf = west:ToObjectSpace(p.CFrame)
			assert(cf.Position.Z - p.Size.Z / 2 >= depth - tol, "reversed relief " .. title)
			depth = cf.Position.Z + p.Size.Z / 2
			local start, finish = crest(op, -half, tol), crest(op, half, tol)
			assert(start > -math.huge and finish > -math.huge, "open bank")
			assert(index == 1 or math.abs(previous[key] - start) < tol, "broken ridge " .. title .. "." .. key)
			previous[key] = finish
		end
		if index == 3 or index == 4 then
			local marks = c.parts(leaf, if index == 3 then names.boat else names.light)
			local target = marks[1].Position * 0
			for _, p in marks do
				target += west:PointToObjectSpace(p.Position) / #marks
			end
			local s = layout.Stair
			local eye = (k.Plan.AVATAR_H - k.Profile.Display.Rig.Head.Y / 2) * scale
			local bank = c.part(leaf, names.lip)
			local function margin(at: number, h: number): number
				local observer =
					west:PointToObjectSpace((frame.cframe(k.Building, k.Y0) * n.cf(-at, 0, h + eye)).Position)
				local ray = target + (observer - target) * ((depth - target.Z) / (observer.Z - target.Z))
				local top = centre.Y + crest(carved[bank], ray.X - centre.X, tol)
				return (ray.Y - top) * scale
			end
			local lower = margin(s.footU, 0)
			local upper = margin((s.landingStartU + s.landingEndU) / 2, s.landingH)
			print("West river sight margin from stair foot and landing (m)", title, lower, upper)
			assert(lower < 0 and upper > 0, "missing stair reveal " .. title)
			reveals += 1
		end
	end
	assert(reveals == 2, "missing river scenes")
end

-- Count against the mounted Tokyo inventory. No facial feature, lock,
-- accessory or piece of the Tokyo city plate can silently be recreated.
local function original(c: Kit, art: Instance): (Folder, Instance, Native) -> ()
	local title = Figures.titles[1]
	local figure = c.one(c.one(art, title), Figures.names.portrait)
	local city = c.one(figure, "Tokyo")
	local inlay = c.one(figure, Figures.names.inlay)
	local fixed: { [BasePart]: { home: Instance, cf: CFrame, size: Vector3, color: Color3, stock: Enum.Material } } = {}
	for _, p in figure:GetDescendants() do
		if p:IsA("BasePart") then
			fixed[p] =
				{ home = assert(p.Parent, p.Name), cf = p.CFrame, size = p.Size, color = p.Color, stock = p.Material }
		end
	end
	return function(archive, work, n)
		local held, removed, edged, background = 0, 0, 0, 0
		for p, entry in fixed do
			if p:IsDescendantOf(archive) then
				if entry.home == figure then
					assert(
						(p.Name == "Tailoring" or p.Name == "Cutout") and p.Material ~= n.P.Brass[1],
						"non-cloth stock"
					)
					removed += 1
				else
					assert(entry.home == inlay and p.Name == "Fillet", "unexpected inlay loss")
					edged += 1
				end
			else
				assert(
					p.Parent == entry.home
						and p.CFrame == entry.cf
						and p.Size == entry.size
						and p.Color == entry.color
						and p.Material == entry.stock,
					"changed Tokyo portrait " .. p.Name
				)
				held += 1
				if p:IsDescendantOf(city) then
					background += 1
				end
			end
		end
		assert(held == 770 and background == 364 and removed == 50 and edged == 10, "Tokyo inventory")
		local suit = c.one(work, title)
		local blouse = c.part(suit, "Blouse")
		local silk = n.Kit.Profile.Finish.SilkIvory
		assert(
			blouse.Color == silk[2] and blouse.Reflectance == silk.Reflectance and #c.parts(suit, "Lapel") == 2,
			"silk and lapels"
		)
		local skirt = c.part(suit, "Skirt")
		local coat = c.part(suit, "Blazer")
		assert(
			skirt:IsA("UnionOperation") and coat:IsA("UnionOperation") and skirt.Size.Y < coat.Size.Y,
			"short tailored skirt"
		)
		print(
			"Tokyo portrait identical retained parts, city, removed garment and piping",
			held,
			background,
			removed,
			edged
		)
	end
end

local function front(n: Native, c: Kit, panel: Instance, overlay: Instance?, operations: { Operation })
	local m = n.MetresPerStud
	local plate = c.part(panel, Figures.names.opal)
	local base = c.offset(
		plate.CFrame,
		0,
		-plate.Size.Y * m / 2 - n.Plan.Core.baseTop,
		-plate.Size.Z * m / 2 - n.Kit.Detail.SEAM_W * m / 2
	)
	local figure = c.one(panel, Figures.names.portrait)
	local ops: { [Instance]: Operation } = {}
	for _, op in operations do
		ops[op.output] = op
	end
	type Face = { key: BasePart, cf: CFrame, half: Vector3, wedge: boolean, circle: boolean, depth: number }
	local faces: { Face } = {}
	local function face(key: BasePart, part: BasePart, at: CFrame)
		local q = base:ToObjectSpace(at)
		local side = math.abs(q.RightVector.Z) > 0.99
		local half = part.Size * (m / 2)
		local depth = -q.Position.Z * m + (if side then half.X else half.Z)
		table.insert(faces, {
			key = key,
			cf = q,
			half = half,
			depth = depth,
			wedge = part:IsA("WedgePart"),
			circle = side and part:IsA("Part"),
		})
	end
	for _, item in figure:GetDescendants() do
		if item:IsA("BasePart") then
			face(item, item, item.CFrame)
		end
	end
	if overlay ~= nil then
		for _, item in overlay:GetChildren() do
			assert(item:IsA("BasePart"))
			if item:IsA("UnionOperation") then
				local op = assert(ops[item], item.Name)
				local transform = item.CFrame * item.ExtentsCFrame:Inverse()
				face(item, op.stock, transform * op.stock.CFrame)
				for _, part in op.others do
					face(item, part, transform * part.CFrame)
				end
			else
				face(item, item, item.CFrame)
			end
		end
	end
	table.sort(faces, function(a, b)
		return a.depth > b.depth
	end)
	return function(x: number, y: number): BasePart?
		for _, hit in faces do
			local q, s = hit.cf, hit.half
			local a, b = x - q.Position.X * m, y - q.Position.Y * m
			local v = a * q.UpVector.X + b * q.UpVector.Y
			if math.abs(v) > s.Y then
				continue
			end
			if hit.circle or hit.wedge then
				local z = -(a * q.LookVector.X + b * q.LookVector.Y)
				if hit.circle then
					if (v / s.Y) ^ 2 + (z / s.Z) ^ 2 <= 1 then
						return hit.key
					end
				elseif math.abs(z) <= s.Z and v * s.Z <= z * s.Y then
					return hit.key
				end
			elseif math.abs(a * q.RightVector.X + b * q.RightVector.Y) <= s.X then
				return hit.key
			end
		end
		return nil
	end
end

local function layers(n: Native, c: Kit, art: Instance, relief: Instance, operations: { Operation })
	local title = Figures.titles[1]
	local group = c.one(relief, title)
	local at = front(n, c, c.one(art, title), group, operations)
	local count = 0
	local function check(x: number, y: number, key: string, ink: Color3?)
		local p = at(x, y)
		assert(
			p ~= nil and p.Parent == group and p.Name == key and (ink == nil or p.Color == ink),
			`surface {x} {y}: {if p ~= nil then p.Name else "empty"}`
		)
		count += 1
	end
	for _, x in { -0.26, 0.34 } do
		for i = 0, 40 do
			for _, dx in { -0.055, 0, 0.055 } do
				check(x + dx, 1.198 + i * 0.04, "Figure", n.P.Stone[2] :: Color3)
			end
		end
		check(x + 0.2, 0.969, "Court", n.P.Hood[2] :: Color3)
		check(x - 0.068, 0.951, "Heel", n.P.Hood[2] :: Color3)
		for _, y in { 2.856, 3.12, 3.565 } do
			check(x, y, "Skirt", n.P.Hood[2] :: Color3)
		end
		check(x, 3.68, "Blazer", n.P.Hood[2] :: Color3)
	end
	for _, side in { -1, 1 } do
		check(side * 0.19, 5.195, "Lapel", n.P.Black[2] :: Color3)
		check(side * 0.239, 3.967, "Welt", n.P.Black[2] :: Color3)
		check(side * 0.175, 5.6, "Collar")
		check(side * 0.65, 4.63, if side == -1 then "LeftSleeve" else "RightSleeve", n.P.Hood[2] :: Color3)
	end
	check(0.068, 5.237, "Blouse", n.Kit.Profile.Finish.SilkIvory[2])
	local plate = c.part(c.one(art, title), Figures.names.opal)
	for _, p in c.parts(group, "Button") do
		local centre = plate.CFrame:PointToObjectSpace(p.Position)
		check(centre.X * n.MetresPerStud, (centre.Y + plate.Size.Y / 2) * n.MetresPerStud + n.Plan.Core.baseTop, p.Name)
	end
	for _, index in { 2, 4 } do
		local panel = c.one(art, Figures.titles[index])
		local drawing = c.one(panel, Figures.names.portrait)
		local query = front(n, c, panel, nil, operations)
		assert(relief:FindFirstChild(panel.Name) == nil, "unexpected mount")
		for i = -6, 6 do
			for j = 0, 23 do
				local p = query(i * 0.05, (if index == 2 then 1.66 else 2.03) + j * 0.1)
				assert(
					p ~= nil and (p.Parent == drawing or p.Parent == c.one(drawing, Figures.names.inlay)),
					"gap in plate"
				)
				count += 1
			end
		end
	end
	local ink: { [string]: Color3? } = {}
	for _, key in { "Blazer", "LeftSleeve", "RightSleeve", "Skirt", "Welt", "Lapel" } do
		local tone = if key == "Lapel" or key == "Welt" then n.P.Black else n.P.Hood
		ink[key] = tone[2] :: Color3
	end
	local seen: { [BasePart]: boolean } = {}
	local samples, members = 0, 0
	for row = 0, 160 do
		for col = -50, 50 do
			local hit = at(col / 50, 2.8 + row / 50)
			if hit ~= nil and hit.Parent == group and ink[hit.Name] ~= nil then
				assert(hit:IsA("UnionOperation") and hit.UsePartColor and not hit.CanQuery, "colour override")
				assert(hit.Color == ink[hit.Name] and hit.Material == (n.P.Hood[1] :: Enum.Material), "surface ink")
				assert(hit.Reflectance == 0 and hit.Transparency == 0, "surface finish")
				if not seen[hit] then
					members += 1
					seen[hit] = true
				end
				samples += 1
			end
		end
	end
	assert(members == 8, "hidden plate")
	print("Surface samples", samples, members)
	print("Panel samples", count)
end

local function tone(root: Folder, n: Native, modules: { [string]: unknown }, group: Instance)
	local api = modules.Residence93HallSwap :: Hall
	local survey = modules.Residence93FitoutSurvey :: Survey
	local c = modules.Residence93CraftKit :: Kit
	local fresh = Snapshot.rows(root, false)
	local wool = n.P.CharcoalWool
	local stock = {
		Blazer = wool,
		Skirt = wool,
		LeftSleeve = wool,
		RightSleeve = wool,
		Lapel = n.P.Charcoal,
		Welt = n.P.BlackStone,
	}
	local originalInk: { [BasePart]: { Enum.Material | Color3 } } = {}
	local fixed: { [BasePart]: string } = {}
	for _, p in group:GetChildren() do
		assert(p:IsA("BasePart"), p.Name)
		local base = stock[p.Name]
		if base ~= nil then
			originalInk[p] = { p.Material, p.Color }
			p.Material, p.Color = wool[1] :: Enum.Material, base[2] :: Color3
		else
			fixed[p] = assert(Snapshot.line(p), p.Name)
		end
	end
	local source = c.part(group, "Blazer")
	assert(source:IsA("UnionOperation"), "solid")
	local backup, ref = Mock.new("Folder"), Mock.new("ObjectValue")
	backup.Parent, ref.Parent = Mock.ServerStorage, Mock.ServerStorage
	local before = Snapshot.rows(root, false)
	source.UsePartColor = false
	assert(not pcall(api.prepareTone, root, survey.total(Snapshot.rows(root, false))), "unexpected colour mode")
	source.UsePartColor = true
	local plan = api.prepareTone(root, survey.total(before))
	local delta = string.split(plan.pages[1], "\n")[3]
	assert(delta == "rows changed 1 removed 8 added 8", delta)
	ref.Value = source
	assert(not pcall(plan.install, backup), "referenced insert")
	ref.Value = group
	local rows = plan.install(backup)
	assert(rows == fresh and survey.total(rows) == plan.after and ref.Value == group, "panel mismatch")
	for p, line in fixed do
		assert(p.Parent == group and line == Snapshot.line(p), "retained insert")
	end
	for p, finish in originalInk do
		assert(p:IsDescendantOf(backup), "archive")
		local matches = 0
		for _, copy in c.parts(group, p.Name) do
			if p.CFrame == copy.CFrame and p.Size == copy.Size then
				assert(copy:IsA("UnionOperation") and copy.UsePartColor, "ink")
				assert(copy.Material == (finish[1] :: Enum.Material) and copy.Color == (finish[2] :: Color3), "finish")
				matches += 1
			end
		end
		assert(matches == 1, "different profile")
	end
	assert(not pcall(api.prepareTone, root, plan.after) and not pcall(api.restorePanel, root, backup), "journal")
	backup:SetAttribute("State", "Restoring")
	local slot = c.one(backup, "Replacement"):GetChildren()[1]
	local member = c.one(slot, "Member")
	assert(member:IsA("ObjectValue") and member.Value ~= nil, "missing member")
	member.Value.Parent = slot
	assert(api.restoreTone(root, backup) == before and not pcall(api.restoreTone, root, backup), "resume")
	for p, finish in originalInk do
		assert(p.Parent == group, "identity")
		p.Material, p.Color = finish[1] :: Enum.Material, finish[2] :: Color3
	end
	backup:Destroy()
	ref:Destroy()
	print("PASS surface", delta)
end

local function exchange(
	root: Folder,
	n: Native,
	modules: { [string]: unknown },
	compare: Compare,
	operations: { Operation },
	work: Instance,
	parts: { BasePart },
	figure: Model
)
	local api = modules.Residence93HallSwap :: Hall
	local c = modules.Residence93CraftKit :: Kit
	local survey = modules.Residence93FitoutSurvey :: Survey
	local title = Figures.titles[1]
	local expected = c.one(work, title)
	local saved: { [Instance]: Instance } = {}
	for _, piece in parts do
		saved[piece] = assert(piece.Parent, "missing holder")
		piece.Parent = figure
	end
	expected.Parent = nil
	local function fixture(index: number, keys: { [string]: number }): Model
		local group = n.model(work, Figures.titles[index])
		for key, count in keys do
			for _ = 1, count do
				local p = Mock.new(if key == "Pearl" then "Part" else "UnionOperation")
				p.Name, p.CFrame, p.Size = key, parts[1].CFrame, parts[1].Size
				n.Kit.finish(p, n.P.Hood, c.DECOR)
				p.CanQuery = false
				p.Parent = group
			end
		end
		return group
	end
	local a = fixture(1, {
		HosieryLeft = 1,
		HosieryRight = 1,
		Skirt = 1,
		Blazer = 1,
		Blouse = 1,
		LeftSleeve = 1,
		RightSleeve = 1,
		Lapel = 2,
		Silk = 5,
		Fold = 3,
		Pearl = 1,
	})
	local b = fixture(2, { Fold = 4, Silk = 9 })
	local d = fixture(4, { Fold = 4, Silk = 6, Lapel = 1 })
	local ref = Mock.new("ObjectValue")
	ref.Value, ref.Parent = work, Mock.ServerStorage
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	local before = Snapshot.rows(root, false)
	local testPiece = c.parts(d, "Fold")[1]
	testPiece.Name = "Silk"
	assert(not pcall(api.preparePanel, root, survey.total(Snapshot.rows(root, false))), "incorrect multiplicity")
	testPiece.Name = "Fold"
	local plan = api.preparePanel(root, survey.total(before))
	local delta = string.split(plan.pages[1], "\n")[3]
	print("Panel preview", delta)
	assert(delta == "rows changed 4 removed 60 added 24", delta)
	assert(plan.stage.Parent == nil and plan.rows == Snapshot.rows(plan.stage, true), "preview")
	local linked: { Instance } = { a, parts[1], c.parts(d, "Fold")[1] }
	for _, member in linked do
		ref.Value = member
		assert(not pcall(plan.install, backup), "reference guard")
	end
	ref.Value = work
	local result = plan.install(backup)
	assert(survey.total(result) == plan.after and ref.Value == work, "panel forecast")
	assert(a:IsDescendantOf(backup) and b:IsDescendantOf(backup) and d:IsDescendantOf(backup), "group archive")
	for p in saved do
		assert(p:IsDescendantOf(backup), "stock archive")
	end
	local replacement = c.one(work, title)
	compare(expected, replacement, n.Kit.Detail.JOINT_TOL)
	layers(n, c, c.one(root, survey.names.art), work, operations)
	tone(root, n, modules, replacement)
	assert(not pcall(api.preparePanel, root, plan.after), "duplicate")
	assert(not pcall(api.restore, root, backup), "foreign journal")
	backup:SetAttribute("State", "Restoring")
	replacement.Parent = c.one(c.one(backup, "Replacement"), work.Name)
	assert(api.restorePanel(root, backup) == before and not pcall(api.restorePanel, root, backup), "restoration")
	for p, parent in saved do
		assert(p.Parent == figure, "missing original")
		p.Parent = parent
	end
	backup:Destroy()
	ref:Destroy()
	a:Destroy()
	b:Destroy()
	d:Destroy()
	expected.Parent = work
end

local function check(
	root: Folder,
	n: Native,
	modules: { [string]: unknown },
	fresh: Instance,
	compare: Compare,
	operations: { Operation }
)
	local survey = modules.Residence93FitoutSurvey :: Survey
	local api = modules.Residence93HallSwap :: Hall
	local c = modules.Residence93CraftKit :: Kit
	local art = modules.ResidenceArt :: typeof(require("../Build/ResidenceArt"))
	local relief = modules.Residence93HallArt :: typeof(require("../Build/Residence93HallArt"))
	local old, fixed = sample(root, n, modules, survey)
	local home = assert(root.Parent, "world missing")
	root.Parent = nil
	old.Parent = home
	local hall = c.one(old, survey.names.art)
	local drawing = modules.ResidenceArtFigures :: typeof(require("../Build/ResidenceArtFigures"))
	local _, parts, figure = drawing.footing(hall)
	local verify = original(c, hall)
	unrelated(old, hall, api, modules.Residence93FitoutSwap :: Swap)
	local before = Snapshot.rows(old, false)
	assert(not pcall(api.prepare, old, "stale"), "accepted stale hall")
	local plan = api.prepare(old, survey.total(before))
	assert(plan.stage.Parent == nil and plan.rows == Snapshot.rows(plan.stage, true), "world preview")
	local delta = string.split(plan.pages[1], "\n")[3]
	assert(delta == "rows changed 13 removed 440 added 452", delta)
	print("Hall preview", delta)
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	local prior = Mock.new("ObjectValue")
	local summer = c.one(c.one(hall, art.promenade), art.seasons[2])
	prior.Parent = Mock.ServerStorage
	prior.Value = c.parts(summer, "Leaf")[1]
	assert(not pcall(plan.install, backup), "accepted a journal pointing at a withdrawal")
	prior.Value = summer
	local picture = c.one(c.one(plan.stage, hall:GetFullName()), relief.name)
	local piece = c.parts(c.one(picture, Figures.titles[3]), "Fold")[1]
	piece.CanQuery = true
	assert(not pcall(plan.install, backup), "accepted queryable relief")
	piece.CanQuery = false
	assert(#backup:GetChildren() == 0 and Snapshot.rows(old, false) == before, "preview or rejection edited the hall")
	local installed = plan.install(backup)
	assert(
		survey.total(installed) == plan.after and prior.Value == summer and summer:IsDescendantOf(hall),
		"forecast or identity"
	)
	local gallery = c.one(c.one(fresh, survey.names.gallery), FIXED)
	local tol = n.Kit.Detail.JOINT_TOL
	for _, mount in fixed:GetChildren() do
		compare(c.one(c.one(gallery, mount.Name), RAIL), c.one(mount, RAIL), tol)
	end
	local work = c.one(hall, relief.name)
	verify(backup, work, n)
	layers(n, c, hall, work, operations)
	compare(c.one(c.one(root, survey.names.art), relief.name), work, tol)
	landing(root, n, c, modules, c.one(c.one(root, survey.names.art), relief.name))
	pictures(c, hall, work, art.seasons, n)
	panorama(n, c, work, modules, operations)
	local inlay = c.one(c.one(c.one(hall, Figures.titles[2]), Figures.names.portrait), Figures.names.inlay)
	assert(#c.parts(inlay, "Fillet") == 139, "unexpected Concert cuts")
	assert(not pcall(api.prepare, old, plan.after), "accepted duplicate relief")
	backup.Parent = nil
	exchange(old, n, modules, compare, operations, work, parts, figure)
	backup.Parent = Mock.ServerStorage
	backup:SetAttribute("State", "Restoring")
	work.Parent = c.one(c.one(backup, "Replacement"), hall.Name)
	assert(api.restore(old, backup) == before and not pcall(api.restore, old, backup), "resume interrupted restore")
	backup:Destroy()
	prior:Destroy()
	old:Destroy()
	root.Parent = home
	print("PASS residence93 hall openings, stage parity, prior journal, interrupted recovery")
end
return table.freeze({ check = check })
