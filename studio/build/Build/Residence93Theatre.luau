--!strict
-- Edit correction of an installed cinema. Keep every seat, fitting,
-- keyed switch and target in its home. The empty tier model stays in
-- place for the installation journal that holds its identity.
local N = require("./ResidenceNative")
local Frame = require("../BuildingFrame")
local Names = require("./Residence93Names")
local C = require("./Residence93CraftKit")
local Plan = require("./Residence93SouthWest").theatre
local Keys = require("./Residence93SeatKeys")
local Journal = require("./Residence93PoseJournal")
local K, M, A, Tag = N.Kit, N.MetresPerStud, Names.Attr, Names.Tag
local OWNER, SOUTH, TIER = "Theatre", "South", "ScreeningTier"
local TRIM = table.freeze({ FeltPocket = 4, PocketFold = 4, HingeCap = 8, Boss = 8 } :: { [string]: number })
local STEPS = table.freeze({ Tread = 7, Nosing = 7, Reveal = 7 } :: { [string]: number })
local HEIGHT = (K.Residence.ViewHead - Plan.bottom) / M
local TOL = K.Detail.JOINT_TOL
type Changes = { [BasePart]: Journal.Change }

local function archive(changes: Changes, tier: Instance): number
	local height, total = 0, 0
	for name, count in STEPS do
		local parts = C.parts(tier, name)
		assert(#parts == count, name)
		for _, p in parts do
			total += 1
			height = math.max(height, p.Size.Y)
			changes[p] = { part = p, cf = p.CFrame, archive = true }
		end
	end
	assert(#tier:GetChildren() == total, "Theatre: unexpected tier member")
	return height
end

local function seating(changes: Changes, room: Instance, trim: Instance, keys: Instance, height: number)
	local seam = Frame.cframe(K.Building, K.Y0) * N.cf(0, Plan.rear - Plan.pitch / 2, 0)
	local drop = CFrame.new(0, -height, 0)
	local function rear(p: BasePart): boolean
		return seam:PointToObjectSpace(p.Position).Z < 0
	end
	local function lower(p: BasePart)
		changes[p] = { part = p, cf = drop * p.CFrame }
	end
	local front: { BasePart }, back: { BasePart } = {}, {}
	for _, chair in room:GetChildren() do
		if chair.Name ~= Plan.chair then
			continue
		end
		local seat = C.part(chair, "Seat")
		assert(
			seat:IsA("Seat") and seat:HasTag(Tag.Seat) and seat:GetAttribute(A.Kind) == Names.Pose.Recline,
			chair.Name
		)
		if rear(seat) then
			table.insert(back, seat)
			local count = 0
			for _, p in chair:GetChildren() do
				if p:IsA("BasePart") then
					count += 1
					lower(p)
				end
			end
			assert(count == 23, chair.Name)
		else
			table.insert(front, seat)
		end
	end
	assert(#front == 4 and #back == 4, "Theatre: seat count")
	for name, count in TRIM do
		local moved = 0
		for _, p in C.parts(trim, name) do
			if rear(p) then
				lower(p)
				moved += 1
			end
		end
		assert(moved == count, name)
	end
	local parts = 0
	for _, p in keys:GetDescendants() do
		if p:IsA("BasePart") and rear(p) then
			lower(p)
			parts += 1
		end
	end
	assert(parts == 24, "Theatre: rear controls")
	return front, back
end

local function linked(button: BasePart, panel: BasePart, height: number)
	local ref = C.one(button, Names.Ref.Target)
	assert(ref:IsA("ObjectValue") and ref.Value == panel, button.Name)
	local kind = button:GetAttribute(A.Kind)
	if kind == Names.Slide.Screen then
		local travel = button:GetAttribute(A.Travel)
		assert(typeof(travel) == "Vector3", button.Name)
		local motion = button.CFrame:VectorToWorldSpace(travel)
		assert((motion - Vector3.new(0, height, 0)).Magnitude < TOL, button.Name)
	else
		assert(kind == Names.Device.Cinema and button:GetAttribute(A.Room) == Names.Room.Cinema, button.Name)
	end
end

local function projection(changes: Changes, panel: BasePart, station: Instance, keys: Instance)
	local old = panel.Size
	local size = Vector3.new(Plan.width / M, HEIGHT, old.Z)
	changes[panel] = { part = panel, cf = CFrame.new(0, (old.Y - HEIGHT) / 2, 0) * panel.CFrame, size = size }
	local buttons: { BasePart } = {}
	local rolls = 0
	for _, group in { station, keys } do
		for _, p in group:GetDescendants() do
			if not (p:IsA("BasePart") and p:HasTag(Tag.Button)) then
				continue
			end
			local kind = p:GetAttribute(A.Kind)
			if kind == Names.Slide.Screen then
				local move: Journal.Change = changes[p] or { part = p, cf = p.CFrame }
				move.travel = p.CFrame:VectorToObjectSpace(Vector3.new(0, HEIGHT, 0))
				changes[p] = move
				rolls += 1
			elseif kind ~= Names.Device.Cinema then
				continue
			end
			table.insert(buttons, p)
		end
	end
	assert(#buttons == 18 and rolls == 9, "Theatre: projection controls")
	return function(installed: boolean)
		assert(
			panel.Parent == station and panel:HasTag(Tag.Device) and panel:GetAttribute(A.Kind) == Names.Device.Cinema,
			panel.Name
		)
		assert((panel.Size - (if installed then size else old)).Magnitude < TOL, panel.Name)
		for _, p in buttons do
			assert(p:HasTag(Tag.Button) and (p:IsDescendantOf(station) or p:IsDescendantOf(keys)), p.Name)
			linked(p, panel, panel.Size.Y)
		end
	end
end

local function prepare(root: Instance, before: string)
	local room = C.one(C.one(C.hosts(root).fitout, SOUTH), Names.Room.Cinema)
	local trim = C.one(C.one(C.one(root, "Craft"), SOUTH), Names.Room.Cinema)
	local keys = C.one(C.one(root, Keys.root), Names.Room.Cinema)
	local station, tier = C.one(room, "Projection"), C.one(room, TIER)
	local panel = C.part(station, Plan.sheet)
	local changes: Changes = {}
	local height = archive(changes, tier)
	local front, back = seating(changes, room, trim, keys, height)
	local verify = projection(changes, panel, station, keys)
	local function validate(installed: boolean)
		assert(tier.Parent == room and #tier:GetChildren() == (if installed then 0 else 21), TIER)
		local offset = if installed then 0 else height
		for _, seat in back do
			assert(math.abs(seat.Position.Y - front[1].Position.Y - offset) < TOL, "Theatre: seat elevation")
		end
		verify(installed)
	end
	local list: { Journal.Change } = {}
	for _, change in changes do
		table.insert(list, change)
	end
	return Journal.prepare(root, before, OWNER, list, validate)
end

local function restore(root: Instance, backup: Folder): string
	return Journal.restore(root, backup, OWNER)
end

return table.freeze({ prepare = prepare, restore = restore, tier = TIER })
