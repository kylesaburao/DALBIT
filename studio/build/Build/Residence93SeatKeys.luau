--!strict
-- Controls at seated reach. The wall stations stay live and own the
-- fittings. A fresh Edit installation adds just one linked control group.
local N = require("./ResidenceNative")
local Names = require("./Residence93Names")
local R = require("./Residence93")
local C = require("./Residence93CraftKit")
local Theatre = require("./Residence93SouthWest").theatre
local Stand = require("./Residence93SuitesDetails").name
local Main = require("./Residence93SuitesPrimary").name
local Swap = require("./Residence93FitoutSwap")
local Detail = require("./Residence93DetailSwap")
local A, Tag, M, K = Names.Attr, Names.Tag, N.MetresPerStud, N.Kit
local ROOM, ROOT = Names.Room, "SeatKeys"
local SOUTH, SUITES = "South", "Suites"
local MARK = table.freeze({ seat = "Seat", show = "Show", roll = "Roll", shade = "Shade", volume = "Volume" })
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

local function validate(root: Instance, keys: { Key })
	assert(#keys == 42, "SeatKeys: incomplete stations")
	for _, k in keys do
		assert(k.source:IsDescendantOf(root), k.source.Name)
		if k.target ~= nil then
			assert(k.target:IsDescendantOf(root), "SeatKeys: detached output")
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

local function arms(parent: Instance, keys: { Key }, cinema: Instance, chair: Instance)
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
			key(m, keys, first, C.part(projection, MARK.show), Names.Device.Cinema, ROOM.Cinema)
			key(m, keys, second, C.part(projection, MARK.roll), Names.Slide.Screen)
		end
	end
end

local function cinema(fit: Instance): Instance
	return C.one(C.one(fit, SOUTH), ROOM.Cinema)
end

local function controls(root: Instance): (Folder, { Key })
	assert(root:FindFirstChild(ROOT) == nil, ROOT)
	local fit = C.hosts(root).fitout
	local group = Instance.new("Folder")
	group.Name = ROOT
	local keys: { Key } = {}
	bedside(group, keys, C.one(C.one(fit, SUITES), SUITES))
	local room, seats = cinema(fit), N.model(group, ROOM.Cinema)
	for _, chair in room:GetChildren() do
		if chair.Name == Theatre.chair then
			arms(seats, keys, room, chair)
		end
	end
	return group, keys
end

local function build(root: Instance)
	assert(not root:IsDescendantOf(game), ROOT)
	local group, keys = controls(root)
	validate(root, keys)
	group.Parent = root
end

local function plan(root: Instance): Detail.Plan
	local group, keys = controls(root)
	return {
		target = root,
		addition = ROOT,
		removed = {},
		added = { { item = group, home = root } },
		validate = function()
			validate(root, keys)
		end,
	}
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, plan)
end

-- A compound installation has replacements in the cinema as well as
-- the control group. Only single-root additions carry an addition name.
local function restore(root: Instance, backup: Folder): string
	local compound = Swap.replaces(backup, cinema(C.hosts(root).fitout))
	return Detail.restore(root, backup, root, if compound then nil else ROOT)
end

return table.freeze({ build = build, prepare = prepare, restore = restore, root = ROOT })
