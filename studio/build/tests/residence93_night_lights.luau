--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Read the fitted surfaces in world space, independently of construction.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Names = require("../Build/Residence93Names")
local A, Room = Names.Attr, Names.Room
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))
type Equivalent = (Instance, Instance, number) -> ()

local function fixture(unit: Instance, c: Kit, n: Native, room: string): BasePart
	local tol = n.Kit.Detail.JOINT_TOL
	local rim, lens = c.part(unit, "BronzeRecess"), c.part(unit, "Diffuser")
	local lamp = c.one(lens, "CaseGlow")
	assert(unit.Name == room and lamp:IsA("SurfaceLight") and lamp.Brightness == 0, room)
	assert(tostring(lamp.Face) == "Enum.NormalId.Bottom" and lens.CFrame.UpVector.Y >= 1 - tol, "aimed at floor")
	assert(
		lamp:GetAttribute(A.Full) == n.Kit.Light.CaseGlow.Brightness and lamp.Range == n.Kit.Light.CaseGlow.Range,
		room
	)
	assert(lamp:HasTag(Names.Tag.Light) and lens:HasTag(Names.Tag.Glow), "room circuit membership")
	for _, output in { lamp, lens } :: { Instance } do
		assert(output:GetAttribute(A.Room) == room and output:GetAttribute(A.NightLight) == true, room)
	end
	local p = rim.CFrame:PointToObjectSpace(lens.Position)
	assert(
		math.max(math.abs(p.X), math.abs(p.Z)) <= tol and math.abs(p.Y - (rim.Size.Y - lens.Size.Y) / 2) <= tol,
		room
	)
	assert(math.min(rim.Size.X - lens.Size.X, rim.Size.Y - lens.Size.Y, rim.Size.Z - lens.Size.Z) > tol, "shielded")
	return rim
end

local function seated(base: BasePart, rim: BasePart, tol: number): boolean
	local q = base.CFrame:ToObjectSpace(rim.CFrame)
	return math.abs(q.Position.Y + (base.Size.Y + rim.Size.Y) / 2) <= tol
		and math.abs(q.Position.X) <= tol
		and q.Position.Z < 0
		and math.abs(q.Position.Z) + rim.Size.Z / 2 < base.Size.Z / 2
		and rim.Size.X < base.Size.X
		and q.RightVector.X >= 1 - tol
end

local function furniture(root: Instance, lights: Instance, n: Native, c: Kit)
	local tol = n.Kit.Detail.JOINT_TOL
	local bases: { [BasePart]: Instance } = {}
	for _, bay in c.one(c.one(root, "Art"), "Promenade"):GetChildren() do
		if bay.Name == "Bench" then
			local fitted = c.one(bay, "Marquetry")
			bases[c.part(fitted, "Cap")] = fitted
		end
	end
	local benches = c.one(lights, "Benches"):GetChildren()
	for _, unit in benches do
		local rim = fixture(unit, c, n, Room.Gallery)
		local found = false
		for cap, fitted in bases do
			if seated(cap, rim, tol) then
				for _, foot in c.parts(fitted, "Plinth") do
					local x = rim.CFrame:PointToObjectSpace(foot.Position).X
					assert(math.abs(x) > (rim.Size.X + foot.Size.X) / 2, "clear of bench feet")
				end
				bases[cap], found = nil, true
				break
			end
		end
		assert(found, "under one bench cap")
	end
	assert(next(bases) == nil and #benches == 4, "four promenade benches")
	local baths = c.one(lights, "Vanities")
	local count = 0
	for _, basin in c.one(root, "Fitout"):GetDescendants() do
		if basin.Name == "LitVanity" then
			local mirror = c.parts(basin, "Halo")[1]
			local room = c.one(mirror, "CaseGlow"):GetAttribute(A.Room)
			assert(type(room) == "string", "washroom circuit")
			local rim = fixture(c.one(baths, room), c, n, room)
			assert(seated(c.part(basin, "Underside"), rim, tol), "clear of working drawers " .. room)
			count += 1
		end
	end
	assert(count == 9 and #baths:GetChildren() == count, "all vanities")
end

local function stair(root: Instance, lights: Instance, n: Native, c: Kit, key: string, out: number)
	local tol = n.Kit.Detail.JOINT_TOL
	local steps = c.one(c.one(root, "Steps"), key)
	local gallery = c.one(c.one(root, "Craft"), "Gallery")
	local trim = c.one(c.one(gallery, "ArchitecturalInlay"), key .. "Flights")
	local plates = c.parts(trim, "KickPlate")
	local rises = c.parts(steps, "Riser")
	table.sort(rises, function(a, b)
		return a.Position.Y > b.Position.Y
	end)
	local landing = c.part(steps, "Rest")
	local above = 0
	for _, riser in rises do
		if riser.Position.Y > landing.Position.Y + landing.Size.Y / 2 then
			above += 1
		end
	end
	local sides: { [number]: { [number]: boolean } } = {}
	for _, unit in c.one(lights, key):GetChildren() do
		local rim = fixture(unit, c, n, Room.Gallery)
		local cap = c.part(unit, "Visor")
		local gap = rim.CFrame:PointToObjectSpace(cap.Position)
		assert(math.abs(gap.Y - (rim.Size.Y + cap.Size.Y) / 2) <= tol and cap.Size.X == rim.Size.X, "visor seated")
		local found = false
		for index, riser in rises do
			local p = riser.CFrame:PointToObjectSpace(rim.Position)
			if math.abs(p.Y) < riser.Size.Y / 2 then
				assert(math.abs(out * p.X - (riser.Size.X + rim.Size.Z) / 2) <= tol, "on outer riser face")
				assert(math.abs(p.Y) + rim.Size.Y / 2 + cap.Size.Y < riser.Size.Y / 2, "below nosing")
				local hand = math.sign(p.Z)
				local pair = sides[index] or {}
				assert(not pair[hand], "one fitting per illuminated edge")
				pair[hand], sides[index] = true, pair
				for _, plate in plates do
					local q = riser.CFrame:PointToObjectSpace(plate.Position)
					if math.abs(q.Y) < tol and math.sign(q.Z) == hand then
						local space = math.abs(q.Z) - math.abs(p.Z) - (plate.Size.Z + rim.Size.X) / 2
						assert(space > tol and space < plate.Size.Z, "alongside clear enamel")
						found = true
					end
				end
			end
		end
		assert(found, key .. " stair mounting")
	end
	for _, interval in { { 1, above }, { above + 1, #rises } } do
		local first, last = interval[1], interval[2]
		for _, index in { first, math.floor((first + last) / 2), last } do
			assert(sides[index][-1] and sides[index][1], "both sides of each run")
		end
	end
end

local function check(root: Folder, n: Native, modules: { [string]: unknown }, equivalent: Equivalent)
	local api = modules.Residence93NightLights :: typeof(require("../Build/Residence93NightLights"))
	local markers = modules.Residence93DoorMarkers :: typeof(require("../Build/Residence93DoorMarkers"))
	local c = modules.Residence93CraftKit :: Kit
	local survey = modules.Residence93FitoutSurvey :: typeof(require("../Build/Residence93FitoutSurvey"))
	local fresh = c.one(root, api.root)
	furniture(root, fresh, n, c)
	stair(root, fresh, n, c, "EastStair", 1)
	stair(root, fresh, n, c, "WestStair", -1)
	local parts, locks, seats, lights = survey.inventory(fresh)
	assert(parts == 98 and locks == 48 and seats == 0 and lights == 37, "night fixture inventory")
	fresh.Parent = nil
	local before = Snapshot.rows(root, false)
	local parents: { [Instance]: Instance } = {}
	for _, item in root:GetDescendants() do
		parents[item] = assert(item.Parent, item.Name)
	end
	local p = api.prepare(root, survey.total(before))
	assert(p.stage.Parent == nil and root:FindFirstChild(api.root) == nil and #p.pages > 0, "detached addition")
	local addition = c.one(c.one(p.stage, root:GetFullName()), api.root)
	equivalent(fresh, addition, n.Kit.Detail.JOINT_TOL)
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	local lens = c.part(c.one(c.one(addition, "Vanities"), Room.PrimaryBath), "Diffuser")
	lens:SetAttribute(A.Room, Room.Primary)
	assert(not pcall(p.install, backup) and #backup:GetChildren() == 0, "reject sleeping circuit")
	lens:SetAttribute(A.Room, Room.PrimaryBath)
	local installed = p.install(backup)
	assert(survey.total(installed) == p.after and installed == Snapshot.rows(root, false), "installed night forecast")
	assert(not pcall(api.prepare, root, p.after), "duplicate lights")
	assert(not pcall(markers.restore, root, backup) and c.one(root, api.root) == addition, "wrong journal")
	for item, parent in parents do
		assert(item.Parent == parent, item.Name)
	end
	assert(api.restore(root, backup) == before and addition:IsDescendantOf(backup), "night recovery")
	assert(not pcall(api.restore, root, backup), "single-use journal")
	fresh.Parent = root
	print("PASS residence93 night wash shielding, host seats, room isolation, install and recovery")
end

return table.freeze({ check = check })
