--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Project the constructed marks onto their actual supports, then compare a
-- split gallery edition with the equivalent detached single-model hang.
local Mock = require("../../context/tests/seoul_mock")
local Figures = require("../Build/ResidenceArtFiguresPlan")
local Snapshot = require("../Snapshot")
type Native = typeof(require("../Build/ResidenceNative"))
type Art = typeof(require("../Build/ResidenceArt"))
type Exhibition = typeof(require("../Build/Residence93Exhibition"))
type Gallery = typeof(require("../Build/ResidenceGallery"))
local function find(parent: Instance, key: string): Instance
	return assert(parent:FindFirstChild(key), parent:GetFullName() .. " missing " .. key)
end
local function part(parent: Instance, key: string): BasePart
	local p = find(parent, key)
	assert(p:IsA("BasePart"), key)
	return p
end
local function count(parent: Instance, name: string): number
	local n = 0
	for _, p in parent:GetDescendants() do
		if p.Name == name then
			n += 1
		end
	end
	return n
end

local function sheet(insert: Instance, mat: BasePart, tol: number, side: number)
	local cuts = 0
	for _, p in insert:GetChildren() do
		assert(p:IsA("BasePart") and p.Anchored and not p.Locked and not p.CanCollide and not p.CanTouch, p.Name)
		local cf = mat.CFrame:ToObjectSpace(p.CFrame)
		local s = p.Size / 2
		local function limit(i: number, j: number, k: number): number
			return math.abs(i) * s.X + math.abs(j) * s.Y + math.abs(k) * s.Z
		end
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local x = math.abs(cf.Position.X) + limit(r.X, u.X, l.X)
		assert(x <= mat.Size.X / 2 + tol, p:GetFullName() .. " outside width")
		local y, z = limit(r.Y, u.Y, l.Y), limit(r.Z, u.Z, l.Z)
		if side == 0 then
			assert(
				math.abs(cf.Position.Z) + z <= mat.Size.Z / 2 + tol and cf.Position.Y - y >= mat.Size.Y / 2 - tol,
				p.Name
			)
		else
			assert(
				math.abs(cf.Position.Y) + y <= mat.Size.Y / 2 + tol and side * cf.Position.Z - z >= mat.Size.Z / 2 - tol,
				p.Name
			)
		end
		if p:IsA("WedgePart") then
			cuts += 1
		end
	end
	assert(cuts > 0, insert:GetFullName() .. " missing shaped contours")
end

local function checkArt(root: Instance, tol: number)
	local han, hills, plum, marsh, mounts = 0, 0, 0, 0, 0
	for _, m in root:GetDescendants() do
		if not m:IsA("Model") then
			continue
		end
		local home = assert(m.Parent, m.Name)
		if m.Name == "HanRiver" then
			han += 1
			local ground = part(home, "Ground")
			sheet(m, ground, tol, -1)
			local moon = ground.CFrame:PointToObjectSpace(part(m, "Moon").Position)
			local water = ground.CFrame:PointToObjectSpace(part(m, "River").Position)
			assert(moon.Y > water.Y and count(m, "Moonpath") > 0 and count(m, "SilkSail") > 0, "moonlit river")
			assert(count(home, "CopperWater") == 0 and count(home, "InkPeak") == 0, "bar graph in south gallery")
		elseif m.Name == "Pass" and home.Name == "InkHills" then
			hills += 1
			sheet(m, part(home, "Paper"), tol, -1)
			assert(count(home, "Ridge") == 0 and count(m, "Granite") > 0 and count(m, "Spur") > 0, "cut hills")
		elseif m.Name == "Plum" and home:FindFirstChild("Paper") then
			plum += 1
			sheet(m, part(home, "Paper"), tol, 0)
			assert(count(m, "Blossom") > 0 and count(m, "PlumLeaf") > 0 and count(home, "InkStroke") == 0, "ink study")
		elseif m.Name == "Marsh" then
			marsh += 1
			local picture = if home.Name == "Marquetry" then assert(home.Parent, home.Name) else home
			sheet(m, part(picture, "Mat"), tol, 1)
			assert(count(picture, "SeedHead") == 0 and count(picture, "Reed") == 0 and count(m, "Sedge") > 0, "bank")
		elseif m.Name == "Marquetry" then
			mounts += 1
			local csg, parts = 0, 0
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					parts += 1
				end
				if p:IsA("UnionOperation") then
					csg += 1
				end
			end
			if home:FindFirstChild("Lens") then
				local lens = part(home, "Lens")
				local edge = part(m, "Baffle")
				assert(
					(edge.Position - lens.Position).Magnitude < tol
						and edge.Size.X > lens.Size.X
						and edge.Size.Z > lens.Size.Z,
					"unobstructed picture lens"
				)
			end
			assert(csg > 0, home:GetFullName() .. " missing solid mouldings")
			if home:IsDescendantOf(find(root, "Fitout")) then
				print("Mounted", home:GetFullName(), parts, csg)
			end
		end
	end
	assert(han == 1 and hills == 4 and plum == 3 and marsh == 3, "all wall and desk studies")
	assert(mounts == 38, "all retained and fit-out mounts")
	print("PASS physical artworks", han, hills, plum, marsh, mounts, "mounted groups")
end

local function check(root: Instance, native: Native, art: Art, gallery: Gallery, exhibition: Exhibition)
	checkArt(root, native.Kit.Detail.JOINT_TOL)
	local kit = native.Kit
	local stage = Mock.new("Folder")
	art.hall(kit.folder(stage, "Art"))
	gallery.build(kit.folder(kit.folder(stage, "Detail"), "Gallery"))
	local before = Snapshot.rows(stage, false)
	local changes = exhibition.preview(stage)
	assert(Snapshot.rows(stage, false) == before, "preview modified source geometry")
	local seats, cuts, parts, unions, places = 0, 0, 0, 0, 0
	local hosts: { [Instance]: boolean } = {}
	local removed: { [Instance]: boolean } = {}
	local assemblies: { [string]: boolean } = {}
	for _, mounted in root:GetDescendants() do
		if mounted.Name == "Marquetry" and mounted:IsA("Model") then
			local home = assert(mounted.Parent, mounted.Name)
			assemblies[home.Name .. Snapshot.rows(mounted, false)] = true
		end
	end
	for _, row in changes do
		local owner = row.home
		assert(row.insert.Parent == nil and owner:IsDescendantOf(stage) and not hosts[owner], owner.Name)
		hosts[owner] = true
		local key = owner.Name .. Snapshot.rows(row.insert, false)
		assert(assemblies[key], owner.Name .. " preview differs from integrated assembly")
		assemblies[key] = nil
		local expected = 0
		if owner.Name == "Balance" then
			expected = 50 -- two reed banks and both sets of water glints
		elseif owner.Name == "Bench" then
			expected = 9 -- one cap, two feet and three pairs of upholstery layers
			seats += count(owner, "Seat")
			assert(
				count(row.insert, "Seat") == 0 and count(row.insert, "Stitch") == count(owner, "Seat"),
				"bench seat reuse"
			)
		elseif table.find(Figures.titles, owner.Name) then
			find(row.insert, "GlassBead")
		elseif owner:FindFirstChild("RootBowl") then
			find(row.insert, "RiverStone")
			assert(count(row.insert, "Bud") == 2 * count(owner, "Needles"), "specimen branchlets")
		elseif table.find(art.seasons, owner.Name) then
			find(row.insert, "Pollen")
		elseif owner.Name == art.promenade then
			assert(count(row.insert, "Baffle") == count(owner, "NicheLamp"), "seasonal washes")
			assert(count(row.insert, "Hinge") == 2 * count(owner, "Pelmet"), "wall wash caps")
		end
		assert(#row.cuts == expected, owner.Name)
		for _, p in row.cuts do
			assert(p:IsDescendantOf(stage) and not p:IsA("Seat") and not p.Locked and not removed[p], p.Name)
			removed[p] = true
			cuts += 1
		end
		local added = 0
		for _, p in row.insert:GetDescendants() do
			if p:IsA("BasePart") then
				assert(p.Anchored and not p.Locked and not p:IsA("Seat"), p.Name)
				added += 1
				if p:IsA("UnionOperation") then
					unions += 1
				end
			else
				assert(p:IsA("Model"), p:GetFullName() .. " unexpected dependency")
			end
		end
		places += 1
		parts += added
		print("Exhibition", owner.Name, #row.cuts, added)
	end
	assert(seats == 12 and places == 23, "retained collection and all bench places")
	assert(not pcall(exhibition.preview, root), "double mounting")
	print(
		"PASS detached retained art",
		places,
		"hosts",
		cuts,
		"withdrawn",
		parts,
		"added",
		unions,
		"CSG",
		seats,
		"seats remain"
	)
end
return table.freeze({ check = check })
