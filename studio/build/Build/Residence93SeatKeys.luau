--!strict
-- Controls at seated reach. The wall stations stay live and own the
-- fittings. For Edit, a raised rear bank, its matching upholstery trim
-- and the controls travel together under one reversible journal.
local N = require("./ResidenceNative")
local Frame = require("../BuildingFrame")
local OnFrame = require("./OnFrame")
local Names = require("./Residence93Names")
local R = require("./Residence93")
local C = require("./Residence93CraftKit")
local South = require("./Residence93SouthWest")
local Trim = require("./Residence93CraftSouth")
local Stand = require("./Residence93SuitesDetails").name
local Main = require("./Residence93SuitesPrimary").name
local Swap = require("./Residence93FitoutSwap")
local Detail = require("./Residence93DetailSwap")
local A, Tag, M, K = Names.Attr, Names.Tag, N.MetresPerStud, N.Kit
local ROOM, ROOT = Names.Room, "SeatKeys"
local SOUTH, SUITES, CRAFT = "South", "Suites", "Craft"
local MARK = table.freeze({ seat = "Seat", show = "Show", roll = "Roll", shade = "Shade", volume = "Volume" })
local TRIM = table.freeze({ FeltPocket = 4, PocketFold = 4, HingeCap = 8, Boss = 8 } :: { [string]: number })
type Key = { source: BasePart, copy: BasePart, target: Instance?, kind: string, room: string? }

local function target(button: BasePart): Instance?
	local ref = button:FindFirstChild(Names.Ref.Target)
	if ref == nil then
		return nil
	end
	assert(ref:IsA("ObjectValue") and ref.Value ~= nil, "SeatKeys: lost control target")
	return ref.Value
end

-- Copy the action and reference without stamping a retained device during
-- preview. Roll travel is button-local, so change its basis for the arm.
local function key(m: Model, keys: { Key }, cf: CFrame, source: BasePart, kind: string, room: string?)
	local output = target(source)
	local button = C.solid(m, source.Name, C.offset(cf, 0, 0.022, 0), 0.083, 0.067, 0.014, 0.021, N.P.Brass)
	if kind == Names.Slide.Screen or kind == Names.Slide.Blackout then
		local travel = source:GetAttribute(A.Travel)
		assert(typeof(travel) == "Vector3" and output and output:IsA("BasePart"), source.Name)
		R.slide(
			button,
			output,
			if kind == Names.Slide.Screen then Names.Slide.Screen else Names.Slide.Blackout,
			source.CFrame:VectorToWorldSpace(travel)
		)
	elseif kind == Names.Control.Volume then
		assert(output == nil and room ~= nil, source.Name)
		R.control(button, Names.Control.Volume, room)
	else
		assert(output and output:IsA("BasePart") and output:HasTag(Tag.Device), source.Name)
		button:SetAttribute(A.Kind, kind)
		button:SetAttribute(A.Room, room)
		button:AddTag(Tag.Button)
		R.link(button, Names.Ref.Target, output)
	end
	table.insert(keys, { source = source, copy = button, target = output, kind = kind, room = room })
end

local function validate(root: Instance, keys: { Key }, panel: Instance?)
	assert(#keys == 42, "SeatKeys: incomplete stations")
	for _, k in keys do
		if panel == nil or k.target ~= panel then
			assert(k.source:IsDescendantOf(root), k.source.Name)
			if k.target ~= nil then
				assert(k.target:IsDescendantOf(root), "SeatKeys: detached output")
			end
		end
		for _, button in { k.source, k.copy } do
			assert(button:HasTag(Tag.Button) and target(button) == k.target, button.Name)
			assert(button:GetAttribute(A.Kind) == k.kind and button:GetAttribute(A.Room) == k.room, button.Name)
		end
		local from, to = k.source:GetAttribute(A.Travel), k.copy:GetAttribute(A.Travel)
		if from ~= nil or to ~= nil then
			assert(typeof(from) == "Vector3" and typeof(to) == "Vector3", k.kind)
			local a, b = k.source.CFrame:VectorToWorldSpace(from), k.copy.CFrame:VectorToWorldSpace(to)
			assert((a - b).Magnitude < K.Detail.JOINT_TOL, "SeatKeys: changed roller travel")
		end
	end
end

local function plate(parent: Instance, cf: CFrame, length: number): Model
	local m = N.model(parent, "Switches")
	C.solid(m, "Bezel", C.offset(cf, 0, 0.0075, 0), 0.121, length, 0.015, 0.034, N.P.Fin)
	return m
end

local function bedside(root: Folder, keys: { Key }, suites: Instance)
	for _, room in { ROOM.Suite01, ROOM.Suite02, ROOM.Suite03, ROOM.Suite04 } do
		local suite = C.one(suites, room)
		local tv = C.part(C.one(suite, "MediaSpine"), "Receiver")
		local bed = C.one(suite, Names.Bed)
		local origin = C.part(bed, "Recess")
		local group = N.model(root, room)
		for _, stand in bed:GetChildren() do
			if stand.Name == Stand.stand then
				local bar = C.part(stand, Stand.plate)
				local side = math.sign(origin.CFrame:PointToObjectSpace(bar.Position).X)
				local cf = C.offset(bar.CFrame, side * (bar.Size.X * M / 2 + 0.084), -bar.Size.Y * M / 2, 0)
				key(plate(group, cf, bar.Size.Z * M), keys, cf, tv, Names.Device.TV, room)
			end
		end
	end
	local room = C.one(C.one(suites, ROOM.Primary), Main.chamber)
	local fire = C.part(C.one(room, Main.hearth), Main.key)
	local top = C.part(C.one(room, "LacquerTable"), "Centre")
	local group = N.model(root, ROOM.Primary)
	for _, side in { -1, 1 } do
		local cf =
			C.offset(top.CFrame, side * (top.Size.X * M / 2 - 0.18), top.Size.Y * M / 2, 0.13 - top.Size.Z * M / 2)
		key(plate(group, cf, 0.119), keys, cf, fire, Names.Device.Fire, ROOM.Primary)
	end
end

local function arms(parent: Instance, keys: { Key }, cinema: Instance, chair: Instance, picture: Instance)
	local projection = C.one(cinema, "Projection")
	local cup = C.part(chair, "CupRing")
	local seat = C.part(chair, MARK.seat)
	local side = math.sign(seat.CFrame:PointToObjectSpace(cup.Position).X)
	for _, arm in C.parts(chair, "Leather") do
		local drinks = seat.CFrame:PointToObjectSpace(arm.Position).X * side > 0
		local cf = C.offset(arm.CFrame, 0, arm.Size.Y * M / 2, if drinks then -0.146 else -0.389)
		local m = plate(parent, cf, 0.28)
		local first, second = C.offset(cf, 0, 0, -0.074), C.offset(cf, 0, 0, 0.074)
		if drinks then
			key(m, keys, first, C.part(projection, MARK.shade), Names.Slide.Blackout)
			key(m, keys, second, C.part(cinema, MARK.volume), Names.Control.Volume, ROOM.Cinema)
		else
			key(m, keys, first, C.part(picture, MARK.show), Names.Device.Cinema, ROOM.Cinema)
			key(m, keys, second, C.part(picture, MARK.roll), Names.Slide.Screen)
		end
	end
end

local function cinema(fit: Instance): Instance
	return C.one(C.one(fit, SOUTH), ROOM.Cinema)
end

local function controls(root: Instance, chairs: { Instance }, picture: Instance?): (Folder, { Key })
	local fit = C.hosts(root).fitout
	local group = Instance.new("Folder")
	group.Name = ROOT
	local keys: { Key } = {}
	bedside(group, keys, C.one(C.one(fit, SUITES), SUITES))
	local room, seats = cinema(fit), N.model(group, ROOM.Cinema)
	for _, chair in chairs do
		arms(seats, keys, room, chair, picture or C.one(room, "Projection"))
	end
	validate(root, keys, if picture then C.part(picture, "ProjectionSurface") else nil)
	return group, keys
end

local function build(root: Instance)
	assert(root:FindFirstChild(ROOT) == nil and not root:IsDescendantOf(game), ROOT)
	local chairs: { Instance } = {}
	for _, m in cinema(C.hosts(root).fitout):GetChildren() do
		if m.Name == South.chair then
			table.insert(chairs, m)
		end
	end
	local group = controls(root, chairs, nil)
	group.Parent = root
end

local function originals(room: Instance, trim: Instance): ({ Instance }, { Instance })
	local frame = Frame.cframe(K.Building, K.Y0) * N.cf(0, South.divide, 0)
	local chairs: { Instance }, removed: { Instance } = {}, {}
	for _, m in room:GetChildren() do
		if m.Name == South.chair then
			local seat = C.part(m, MARK.seat)
			assert(
				seat:IsA("Seat") and seat:HasTag(Tag.Seat) and seat:GetAttribute(A.Kind) == Names.Pose.Recline,
				m.Name
			)
			local row = if frame:PointToObjectSpace(seat.Position).Z < 0 then removed else chairs
			table.insert(row, m)
		end
	end
	assert(#removed == 4 and #chairs == 4, "SeatKeys: seating inventory")
	for name, count in TRIM do
		local found = 0
		for _, p in C.parts(trim, name) do
			if frame:PointToObjectSpace(p.Position).Z < 0 then
				table.insert(removed, p)
				found += 1
			end
		end
		assert(found == count, "SeatKeys: trim " .. name)
	end
	local projection = C.one(room, "Projection")
	local screen = C.part(projection, "ProjectionSurface")
	assert(screen:HasTag(Tag.Device) and screen:GetAttribute(A.Kind) == Names.Device.Cinema, screen.Name)
	table.insert(removed, screen)
	local actions: { [string]: string } = { [MARK.show] = Names.Device.Cinema, [MARK.roll] = Names.Slide.Screen }
	for name, kind in actions do
		local source = C.part(projection, name)
		assert(source:HasTag(Tag.Button) and source:GetAttribute(A.Kind) == kind and target(source) == screen, name)
		table.insert(removed, source)
	end
	return removed, chairs
end

local function plan(root: Instance): Detail.Plan
	local room, trim = cinema(C.hosts(root).fitout), cinema(C.one(root, CRAFT))
	local removed, chairs = originals(room, trim)
	local bank, applied = Instance.new("Folder"), Instance.new("Folder")
	South.rear(bank)
	for _, m in bank:GetChildren() do
		if m.Name == South.chair then
			Trim.recliner(applied, function(p: BasePart)
				return p.CFrame
			end, m)
			table.insert(chairs, m)
		end
	end
	local added: { Swap.Addition } = {}
	for _, folder in { bank, applied } do
		OnFrame.set(folder, K.Building, K.Y0)
		for _, item in folder:GetChildren() do
			item.Parent = nil
			table.insert(added, { item = item, home = if folder == bank then room else trim })
		end
		folder:Destroy()
	end
	local picture = Instance.new("Folder")
	South.projection(picture)
	OnFrame.set(picture, K.Building, K.Y0)
	local panel = C.part(picture, "ProjectionSurface")
	local group, keys = controls(root, chairs, picture)
	local projection = C.one(room, "Projection")
	for _, item in picture:GetChildren() do
		item.Parent = nil
		table.insert(added, { item = item, home = projection })
	end
	picture:Destroy()
	table.insert(added, { item = group :: Instance, home = root })
	local function check()
		assert(root:FindFirstChild(ROOT) == nil and room:FindFirstChild(South.tier) == nil, "SeatKeys: already fitted")
		local current = originals(room, trim)
		for _, item in removed do
			assert(table.find(current, item) ~= nil, "SeatKeys: changed original")
		end
		validate(root, keys, panel)
	end
	return { target = root, removed = removed, added = added, validate = check }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, plan)
end

local function restore(root: Instance, backup: Folder): string
	assert(Swap.replaces(backup, cinema(C.hosts(root).fitout)), "SeatKeys: wrong journal")
	return Detail.restore(root, backup, root)
end

return table.freeze({ build = build, prepare = prepare, restore = restore, root = ROOT })
