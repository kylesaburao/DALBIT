--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Names = require("../Build/Residence93Names")
local Plan = require("../Build/Residence93Plan")
local Floor = require("../Build/ResidenceFloorsPlan")
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))
type Survey = typeof(require("../Build/Residence93FitoutSurvey"))
type Compare = (Instance, Instance, number) -> ()
type Box = { a: number, b: number, x: number, y: number, lo: number, hi: number }

local function bounds(part: BasePart, origin: CFrame, m: number): Box
	local q = origin:ToObjectSpace(part.CFrame)
	local centre = q.Position * m
	local x = q.RightVector * (part.Size.X * m / 2)
	local y = q.UpVector * (part.Size.Y * m / 2)
	local z = q.LookVector * (part.Size.Z * m / 2)
	local u, v, h = centre.X, -centre.Z, centre.Y
	local w = math.abs(x.X) + math.abs(y.X) + math.abs(z.X)
	local d = math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
	local rise = math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y)
	return { a = u - w, b = u + w, x = v - d, y = v + d, lo = h - rise, hi = h + rise }
end

local function routes(root: Folder, n: Native, c: Kit, origin: CFrame, group: Instance, coats: Instance)
	local m, k, room = n.MetresPerStud, n.Kit, Plan.rooms.Coats
	local head, tol = k.Plan.AVATAR_H * m, k.Detail.JOINT_TOL * m
	local seat, panel = c.part(c.one(group, "SeatBay"), "Seat"), c.part(group, "FullLength")
	local s, g = bounds(seat, origin, m), bounds(panel, origin, m)
	assert(g.lo < s.hi and g.hi > head and g.hi - g.lo > head, "mirror height")
	assert((seat.CFrame.LookVector + panel.CFrame.LookVector).Magnitude < tol, "mirror faces away")
	local eye = head - (k.Profile.Display.Rig.Head.Y / 2 + k.ClubLife.StrideHipHeight) * m
	local point = seat.Position + seat.CFrame.UpVector * (eye / m + seat.Size.Y / 2)
	local view = panel.CFrame:PointToObjectSpace(point) * m
	assert(math.abs(view.X) < tol and math.abs(view.Y) < panel.Size.Y * m / 2 and view.Z < 0, "seated reflection")
	local west, east = room.u0, room.u1
	local near, far, front = math.huge, -math.huge, math.huge
	local slippers, pulls = 0, {}
	for _, p in group:GetDescendants() do
		if p:IsA("BasePart") then
			local b = bounds(p, origin, m)
			assert(b.a >= room.u0 + Plan.typical / 2 - tol and b.b <= room.u1 + tol, "outside recess " .. p.Name)
			assert(b.lo >= -tol and b.x >= room.v0 and b.y <= room.v1, "outside floor " .. p.Name)
			near, far = math.min(near, b.x), math.max(far, b.y)
			if b.b < (room.u0 + room.u1) / 2 then
				west = math.max(west, b.b)
			else
				east = math.min(east, b.a)
			end
			if p.Name == "Sole" then
				assert(b.lo > Floor.top and b.hi < s.lo, "loose slippers")
				slippers += 1
			end
		end
	end
	assert(slippers == 2 and c.part(c.one(group, "KeyTray"), "Key").Anchored, "missing entry details")
	for _, p in coats:GetDescendants() do
		if p:IsA("BasePart") then
			local b = bounds(p, origin, m)
			front = math.min(front, b.x)
			if p:GetAttribute(Names.Attr.Kind) == Names.Slide.Wardrobe then
				local travel = p:GetAttribute(Names.Attr.Travel) :: Vector3
				assert(travel, "missing coat stroke")
				local stroke = origin:VectorToObjectSpace(p.CFrame:VectorToWorldSpace(travel)) * m
				assert(math.abs(stroke.Z) < tol and math.abs(stroke.X) > tol, "pull leaves cabinet face")
				assert(b.a + stroke.X >= room.u0 and b.b + stroke.X <= room.u1, "stroke beyond coat bay")
				table.insert(pulls, { box = b, stroke = stroke.X })
			end
		end
	end
	local aisle = k.Plan.CLEAR_AISLE * m
	assert(east - west >= aisle and near > n.Plan.AxisWidth / 2 and #pulls > 0, "arrival pinch")
	local rig = k.Profile.Display.Rig
	local body = (rig.UpperTorso.X + 2 * rig.LeftHand.X) * m
	assert(front - far > body, "wardrobe approach")
	local reach = 0
	for _, pull in pulls do
		local b = pull.box
		for _, dx in { 0, pull.stroke } do
			local x = (b.a + b.b) / 2 + dx
			local standing = math.clamp(x, room.u0 + Plan.typical / 2 + body / 2, room.u1 - body / 2)
			local z = (b.x + b.y - front - far) / 2
			local h = (b.lo + b.hi) / 2 - k.ClubLife.StrideHipHeight * m
			reach = math.max(reach, math.sqrt((standing - x) ^ 2 + z ^ 2 + h ^ 2))
		end
	end
	assert(reach < k.Seats.Distance * m, "coat pull out of reach")
	-- A continuous strip from the lift axis and a cross aisle along
	-- every coat pull. Account for fitted detail, including inert pieces.
	local function inspect(p: BasePart, b: Box)
		if b.hi <= Floor.top + tol or b.lo >= head then
			return
		end
		local lane = b.b > west + tol and b.a < east - tol and b.y > 0 and b.x < front - tol
		local cross = b.b > room.u0 + Plan.typical / 2 + tol
			and b.a < room.u1 - tol
			and b.y > far + tol
			and b.x < front - tol
		local sight = b.lo < s.hi + eye
			and b.hi > s.hi + eye
			and b.b > s.b
			and b.a < g.a - tol
			and b.x < (s.x + s.y) / 2
			and b.y > (s.x + s.y) / 2
		if lane or cross or sight then
			error("coat approach or seated view blocked by " .. p:GetFullName())
		end
	end
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and (p.CanCollide or p.Transparency ~= 1) then
			local distance = (p.Position - seat.Position).Magnitude - p.Size.Magnitude / 2
			if distance * m < room.v1 then
				inspect(p, bounds(p, origin, m))
			end
		end
	end
	print(
		"Shoe bench V, lift approach, pulls, coat depth, max reach, seated mirror distance, height",
		near,
		far,
		east - west,
		#pulls,
		front - far,
		reach,
		-view.Z,
		g.hi - g.lo
	)
end

local function check(root: Folder, n: Native, modules: { [string]: unknown }, compare: Compare)
	local api = modules.Residence93ShoeBench :: typeof(require("../Build/Residence93ShoeBench"))
	local survey = modules.Residence93FitoutSurvey :: Survey
	local c = modules.Residence93CraftKit :: Kit
	local frame = modules["../BuildingFrame"] :: typeof(require("../BuildingFrame"))
	local k = n.Kit
	local world = assert(root.Parent, "world")
	local hall = c.one(c.one(c.one(root, survey.names.group), "East"), "HallCorners")
	local home = c.one(hall, "ArrivalReading")
	local old, fresh = c.one(home, "Coats"), c.one(home, api.root)
	routes(root, n, c, frame.cframe(k.Building, k.Y0) * n.cf(0, 0, 0), fresh, old)
	local sample = Mock.new("Folder")
	sample.Name = root.Name
	root.Parent = nil
	sample.Parent = world
	home.Parent = k.folder(k.folder(k.folder(sample, survey.names.group), "East"), hall.Name)
	fresh.Parent = nil
	local prior = Mock.new("ObjectValue")
	prior.Value, prior.Parent = old, Mock.ServerStorage
	local before = Snapshot.rows(sample, false)
	local plan = api.prepare(sample, survey.total(before))
	local backup = Mock.new("Folder")
	backup.Parent = Mock.ServerStorage
	local parts, locked, seats, lights = survey.inventory(plan.stage)
	print("Shoe bench stage", survey.total(plan.rows), parts, locked, seats, lights)
	assert(locked == 0 and seats == 1 and lights == 0, "unexpected fitting")
	local staged = c.one(c.one(plan.stage, home:GetFullName()), api.root)
	local glass = c.part(staged, "FullLength")
	glass:RemoveTag(Names.Tag.Mirror)
	assert(not pcall(plan.install, backup), "untagged mirror accepted")
	glass:AddTag(Names.Tag.Mirror)
	local installed = plan.install(backup)
	assert(plan.after == survey.total(installed) and prior.Value == old and old.Parent == home, "changed coats")
	compare(fresh, c.one(home, api.root), k.Detail.JOINT_TOL)
	assert(not pcall(api.prepare, sample, plan.after), "duplicate bench")
	backup:SetAttribute("State", "Restoring")
	staged.Parent = c.one(c.one(backup, "Replacement"), home.Name)
	assert(api.restore(sample, backup) == before and not pcall(api.restore, sample, backup), "restore")
	backup:Destroy()
	prior:Destroy()
	fresh.Parent = home
	home.Parent = hall
	sample:Destroy()
	root.Parent = world
	print("PASS shoe bench approach, seated view, additive preview, install and interrupted restore")
end

return table.freeze({ check = check })
