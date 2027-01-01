--!strict
-- Run the python3 studio/gates/luau_bundle.py command in residence93.luau.
-- Every fitted coat case, both before and after the final world transform.
local Mock = require("../../context/tests/seoul_mock")
local Snapshot = require("../Snapshot")
local Names = require("../Build/Residence93Names")
local Frame = require("../BuildingFrame")
type Native = typeof(require("../Build/ResidenceNative"))
type Cabinet = typeof(require("../Build/Residence93EastCabinets"))
local Room, Attr, Tag = Names.Room, Names.Attr, Names.Tag
local HOME = table.freeze({
	[Room.Suite01] = Room.Suite01,
	[Room.Suite02] = Room.Suite02,
	[Room.Suite03] = Room.Suite03,
	[Room.Suite04] = Room.Suite04,
	Dressing = Room.Primary,
	ArrivalReading = Room.Arrival,
	ChangingSuite = Room.Changing,
} :: { [string]: string })
local function part(m: Instance, name: string): BasePart
	local p = assert(m:FindFirstChild(name), name)
	assert(p:IsA("BasePart"), name)
	return p
end

-- Use a separate transformed copy of all the case's parts, so the preview
-- must place its own components from an installed cap. No live writes.
local function stage(n: Native, c: Cabinet, source: Model, addition: Instance, room: string)
	local world = Mock.new("Model")
	world.Name = source.Name
	local cf = Mock.load("return CFrame", "pose", {})
	local function placed(p: BasePart): CFrame
		local v = p.Position
		local x, y, z = Frame.plateToWorld(n.Kit.Building, v.X, -v.Z, v.Y - n.Kit.Y0)
		return cf.new(x, y, z) * n.Kit.yaw(n.Kit.Building.yaw) * cf.new(v):ToObjectSpace(p.CFrame)
	end
	for _, item in source:GetDescendants() do
		if item:IsA("BasePart") and not item:IsDescendantOf(addition) then
			local p = Mock.new(item.ClassName)
			p.Name, p.Size, p.CFrame = item.Name, item.Size, placed(item)
			p.Parent = world
		end
	end
	world.Parent = Mock.workspace
	local detached = Mock.new("Folder")
	local before = Snapshot.take(world)
	local owners = world:GetChildren()
	assert(not pcall(c.coatLights, world, world, room), "no live target")
	assert(not pcall(c.coatLights, detached, source, room), "no refit")
	local insert = c.coatLights(detached, world, room)
	assert(
		#detached:GetChildren() == 1 and insert.Parent == detached and insert.Name == addition.Name,
		"one scoped model"
	)
	assert(before == Snapshot.take(world) and #world:GetChildren() == #owners, "retained wardrobe")
	for _, p in owners do
		assert(p.Parent == world, p.Name)
	end
	assert(#insert:GetDescendants() == #addition:GetDescendants(), "same staged inventory")
	local eps = n.Kit.Detail.JOINT_TOL
	for _, p in insert:GetChildren() do
		assert(p:IsA("BasePart"), p.Name)
		local a = part(addition, p.Name)
		local expect = placed(a)
		assert((p.Position - expect.Position).Magnitude < eps and p.Size == a.Size, p.Name)
		assert(
			(p.CFrame.UpVector - expect.UpVector).Magnitude < eps
				and (p.CFrame.LookVector - expect.LookVector).Magnitude < eps,
			p.Name
		)
		assert(p.Color == a.Color and p.Material == a.Material and not p.CastShadow and p.Anchored, p.Name)
		assert(not p.Locked and not p.CanTouch and not p.CanQuery and not p.CanCollide, p.Name)
	end
	local lamp = assert(part(insert, c.coat.lens):FindFirstChild(c.coat.preset), "stage lamp")
	local installed = assert(part(addition, c.coat.lens):FindFirstChild(c.coat.preset), "new lamp")
	assert(
		lamp:IsA("SurfaceLight") and installed:IsA("SurfaceLight") and math.abs(lamp.Angle - installed.Angle) < eps,
		room
	)
	assert(lamp:GetAttribute(Attr.Room) == room and lamp.Brightness == installed.Brightness and lamp.Shadows, room)
	insert.Parent = world
	assert(not pcall(c.coatLights, detached, world, room), "duplicate")
	insert.Parent = detached
	assert(before == Snapshot.take(world), "full recovery")
	world:Destroy()
end

local function inspect(n: Native, c: Cabinet, source: Model, m: Instance, room: string)
	local k = c.coat
	local top, holder, lip, lens = part(source, k.top), part(m, k.housing), part(m, k.hood), part(m, k.lens)
	local eps = n.Kit.Detail.JOINT_TOL
	local lamp = assert(lens:FindFirstChild(k.preset), room)
	local spec = n.Kit.Light.CaseGlow
	assert(#m:GetDescendants() == 4 and #m:GetChildren() == 3 and lamp:IsA("SurfaceLight"), room)
	assert(
		lens:HasTag(Tag.Glow)
			and lamp:HasTag(Tag.Light)
			and lamp:GetAttribute(Attr.Room) == room
			and lens:GetAttribute(Attr.Room) == room,
		room
	)
	assert(
		lamp:GetAttribute(Attr.Full) == spec.Brightness
			and lamp.Brightness == spec.Brightness * Names.Lighting.authored(room),
		room
	)
	assert(lamp.Range == spec.Range and lamp.Shadows and lamp.Face == spec.Face, room)
	local function offset(p: BasePart)
		return lens.CFrame:PointToObjectSpace(p.Position)
	end
	for _, p in { holder, lip, lens } do
		assert(
			not p.Locked and p.Anchored and not p.CanTouch and not p.CanQuery and not p.CanCollide and not p.CastShadow,
			p.Name
		)
		assert(
			(p.CFrame.UpVector - top.CFrame.UpVector).Magnitude < eps
				and (p.CFrame.LookVector - top.CFrame.LookVector).Magnitude < eps,
			p.Name
		)
		assert(p.Size.X <= top.Size.X and math.abs(offset(p).X) < eps, p.Name)
	end
	local channel, shield = offset(holder), offset(lip)
	assert(math.abs(offset(top).Y - top.Size.Y / 2 - channel.Y - holder.Size.Y / 2) < eps, "channel fixed to cap")
	assert(math.abs(channel.Y - (holder.Size.Y + lens.Size.Y) / 2) < eps, "lens against channel")
	assert(math.abs(channel.Y - holder.Size.Y / 2 - shield.Y - lip.Size.Y / 2) < eps, "hood against channel")
	assert(
		math.abs(shield.Z + (lip.Size.Z + lens.Size.Z) / 2) < eps and shield.Y - lip.Size.Y / 2 < -lens.Size.Y / 2,
		"hood ahead of glow"
	)
	local slope = math.tan(math.rad(lamp.Angle / 2))
	local spill = lamp.Range * slope + lens.Size.Z / 2
	local shortest, floor = math.huge, math.huge
	local far = 0
	local panes, sleeves, hems, handles = 0, 0, 0, 0
	for _, p in source:GetDescendants() do
		if not p:IsA("BasePart") or p:IsDescendantOf(m) or p == top then
			continue
		end
		local rel = lens.CFrame:ToObjectSpace(p.CFrame)
		local r, u, l = rel.RightVector, rel.UpVector, rel.LookVector
		local size = p.Size / 2
		local depth = math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z
		local height = math.abs(r.Y) * size.X + math.abs(u.Y) * size.Y + math.abs(l.Y) * size.Z
		local q = offset(p)
		local z0, z1 = q.Z - depth, q.Z + depth
		local y0 = shield.Y - lip.Size.Y / 2
		local gap = math.max(z0 - channel.Z - holder.Size.Z / 2, channel.Z - holder.Size.Z / 2 - z1, y0 - q.Y - height)
		assert(gap >= eps * 0.99, p:GetFullName() .. " fixture interference")
		shortest = math.min(shortest, gap)
		if p.Name == k.cuff or p.Name == k.jacket then
			local cuff = p.Name == k.cuff
			-- The rectangle emits from above each sleeve. Cover the full
			-- cuff and the front bottom edge of every coat, through all bays.
			local near = -q.Y + (if cuff then -height else height) - lens.Size.Y / 2
			local bottom = -q.Y + height - lens.Size.Y / 2
			local distance = math.sqrt(bottom ^ 2 + z0 ^ 2)
			assert(math.abs(q.X) + size.X < lens.Size.X / 2 and z0 > 0, room .. " strip span")
			assert(z0 < near * slope and distance < lamp.Range, room .. " wash coverage")
			far = math.max(far, distance)
			if cuff then
				sleeves += 1
			else
				hems += 1
			end
		elseif p.Name == k.pane then
			panes += 1
			assert(z1 < shield.Z - lip.Size.Z / 2 and not p.CastShadow, "pane")
		elseif p.Name == "Back" then
			assert(spill < z0, "rear spill")
			floor = q.Y - height
		elseif p:HasTag(Tag.Button) then
			local travel = p:GetAttribute(Attr.Travel) :: Vector3
			local move = lens.CFrame:VectorToObjectSpace(p.CFrame:VectorToWorldSpace(travel))
			assert(math.abs(move.Z) < eps and math.abs(move.Y) < eps and move.X > 0, "parallel sweep")
			handles += 1
		end
	end
	assert(panes == handles and sleeves == hems and sleeves == panes * 7, room)
	assert(lamp.Range < -floor - lens.Size.Y / 2, "floor spill")
	print(
		string.format(
			"Wardrobe %s %d panels, %.2f deg, gap %.4f m, furthest hem %.4f m, spread %.4f m",
			room,
			panes,
			lamp.Angle,
			shortest * n.MetresPerStud,
			far * n.MetresPerStud,
			spill * n.MetresPerStud
		)
	)
	return panes
end

local function check(root: Instance, n: Native, c: Cabinet)
	local count: { [string]: number } = {
		[Room.Suite01] = 1,
		[Room.Suite02] = 1,
		[Room.Suite03] = 1,
		[Room.Suite04] = 1,
		[Room.Primary] = 3,
		[Room.Arrival] = 1,
		[Room.Changing] = 1,
	}
	local cases, bays, lamps = 0, 0, 0
	for _, source in root:GetDescendants() do
		if source.Name == c.coat.root then
			lamps += 1
		end
		-- Finishes also has a floor group named Coats. Only the cases have a cap.
		if source.Name ~= c.Stock.Coats or not source:IsA("Model") or source:FindFirstChild(c.coat.top) == nil then
			continue
		end
		local owner = assert(source.Parent, "case parent")
		local room = assert(HOME[owner.Name], source:GetFullName())
		local m = assert(source:FindFirstChild(c.coat.root), source:GetFullName())
		count[room] -= 1
		cases += 1
		bays += inspect(n, c, source, m, room)
		stage(n, c, source, m, room)
	end
	for room, expected in count do
		assert(expected == 0, room)
	end
	assert(cases == 9 and lamps == cases and bays == 24, "affected cases only")
	print("PASS 9 removable wardrobe strips, 24 bays with 168 cuffs and hems")
end
return table.freeze({ check = check })
