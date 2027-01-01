--!strict
-- Edit-only Studio A west return. Compare the surveyed and fitted schedules
-- in world space. Keep the wall models, door pocket, floor groups, cabinet
-- shell and every adjoining fitting in place. Review pages before install.
local N = require("./ResidenceNative")
local Plan = require("./Residence93Plan")
local Floors = require("./ResidenceFloorsPlan")
local Ground = require("./Residence93FinishesPlan")
local Finish = require("./Residence93Finishes")
local Architecture = require("./Residence93Architecture")
local Library = require("./Residence93EastLibrary")
local Cabinets = require("./Residence93EastCabinets")
local Names = require("./Residence93Names")
local Survey = require("./Residence93FitoutSurvey")
local Swap = require("./Residence93FitoutSwap")
local Detail = require("./Residence93DetailSwap")
local Frame = require("../BuildingFrame")
local OnFrame = require("./OnFrame")
local K, M, one = N.Kit, N.MetresPerStud, Survey.one
local ROOM, R = Names.Room.StudioA, Plan.rooms.StudioA
local OAK, LAPS, WEST = "OpenOak", "RoofJunctions", "InkWest"
local WALLS = "Architecture"
local TOL = K.Detail.JOINT_TOL
local AXIS = Frame.cframe(K.Building, K.Y0) * N.cf(0, 0, 0)
local SURVEY = table.freeze({ west = -37, capU = -36.46, capV = 29.54, depth = 0.72 })

-- Include the board meeting the splice at the south corner. Its two
-- clipped halves become one board when the frame moves beyond the splice.
local function surfaces(west: number): Folder
	local holder = Instance.new("Folder")
	local seals = N.model(holder, LAPS)
	for _, w in Plan.walls do
		if w.name == WEST or w.name == "Ink" or w.name == "InkRear" then
			local run = table.clone(w)
			if w.name == WEST then
				run.at = west
			else
				run.lo = west - w.depth / 2
			end
			Architecture.partition(holder, run, seals)
		end
	end
	K.structural(seals)
	local groups = Ground.make(N.Plan, Floors.rect(west, R.v0, R.u1, R.v1))
	Finish.floorGroup(holder, ROOM, groups[ROOM])
	local edge: { Ground.Panel } = {}
	for _, piece in groups[OAK] do
		local p = piece.part
		local stop = p.u + p.w / 2
		if
			stop >= SURVEY.west - Floors.joint
			and stop <= R.u0 + Floors.joint
			and p.v >= R.v0 - Floors.board
			and p.v < R.v1
		then
			assert(p.hand == 0 and p.yaw == 0 and piece.stock == Floors.stock.Oak, "Studio: corridor stock")
			table.insert(edge, piece)
		end
	end
	Finish.floorGroup(holder, OAK, edge)
	OnFrame.set(holder, K.Building, K.Y0)
	return holder
end

local function take(parts: { Instance }, source: BasePart, tolerance: number): BasePart?
	for i, p in parts do
		if
			p:IsA("BasePart")
			and p.Name == source.Name
			and p.ClassName == source.ClassName
			and (p.Position - source.Position).Magnitude < tolerance
			and (p.Size - source.Size).Magnitude < tolerance
			and (p.CFrame.RightVector - source.CFrame.RightVector).Magnitude < TOL
			and (p.CFrame.UpVector - source.CFrame.UpVector).Magnitude < TOL
		then
			table.remove(parts, i)
			return p
		end
	end
	return nil
end

local function paper(room: Instance): Instance
	for _, item in room:GetChildren() do
		if item.Name == Cabinets.Stock.Paper then
			local cap = one(item, Cabinets.coat.top)
			assert(cap:IsA("BasePart"), cap.Name)
			local at = AXIS:PointToObjectSpace(cap.Position) * M
			if math.abs(at.X - SURVEY.capU) < TOL * M and math.abs(at.Z + SURVEY.capV) < TOL * M then
				assert(math.abs(cap.Size.Z * M - SURVEY.depth) < TOL * M, "Studio: case depth")
				return item
			end
		end
	end
	error("Studio: missing west case")
end

local function cabinet(model: Instance)
	local parts, locked, seats, lights = Survey.inventory(model)
	assert(parts == 111 and locked == 0 and seats == 0 and lights == 0, "Studio: changed paper cabinet")
	local count = 0
	for _, p in model:GetDescendants() do
		if p:HasTag(Names.Tag.Button) then
			local target = one(p, Names.Ref.Target)
			assert(p:GetAttribute(Names.Attr.Kind) == Names.Slide.Cabinet, p.Name)
			assert(
				target:IsA("ObjectValue") and target.Value and target.Value == p.Parent and target.Value.Parent == model,
				p.Name
			)
			count += 1
		end
	end
	assert(count == 4, "Studio: paper pulls")
end

local function assemble(root: Instance): Detail.Plan
	assert(R.u0 == Plan.rooms.Reading.u0 and R.u0 > SURVEY.west, "Studio: refresh the shared apartment plan")
	local fit = one(root, Survey.names.group)
	local walls = one(fit, WALLS)
	local floors = one(one(fit, "Finishes"), Finish.names.floor)
	local room = one(one(one(fit, "East"), "NorthRooms"), ROOM)
	local case = paper(room)
	local removed: { Instance } = case:GetChildren()
	local added: { Swap.Addition } = {}
	local function add(item: Instance, home: Instance)
		item.Parent = nil
		table.insert(added, { item = item, home = home })
	end
	local source, fresh = surfaces(SURVEY.west), surfaces(R.u0)
	for _, group in source:GetChildren() do
		local name = group.Name
		local parent = if name == OAK or name == ROOM then floors else walls
		local home = one(parent, name)
		local members = home:GetChildren()
		local replacements = one(fresh, name):GetChildren()
		for _, p in group:GetChildren() do
			assert(p:IsA("BasePart"), p.Name)
			local actual = assert(take(members, p, TOL), "Studio: missing " .. name .. "." .. p.Name)
			-- Only identical scheduled cuts can stay. Even a two-millimetre
			-- extension of a board to the next splice changes its joint.
			if not take(replacements, p, TOL / 4) then
				table.insert(removed, actual)
			end
		end
		assert(name == OAK or name == LAPS or #members == 0, "Studio: unexpected " .. name)
		assert(#replacements > 0, "Studio: no replacement for " .. name)
		for _, replacement in replacements do
			add(replacement, home)
		end
	end
	source:Destroy()
	fresh:Destroy()
	local holder = Instance.new("Folder")
	local fitted = Library.paperBays(holder)
	OnFrame.set(holder, K.Building, K.Y0)
	cabinet(fitted)
	local cap = one(fitted, Cabinets.coat.top)
	for _, item in fitted:GetChildren() do
		add(item, case)
	end
	holder:Destroy()
	local function validate()
		assert(paper(room) == case, "Studio: changed case")
		cabinet(case)
		if cap.Parent then
			cabinet(cap.Parent)
		end
		for _, p in removed do
			if p.Parent ~= case then
				assert(p:IsA("BasePart") and p.Locked and p:GetAttribute(K.STRUCTURAL), p.Name)
				assert(#p:GetChildren() == 0 and #p:GetTags() == 0, p.Name)
			end
		end
	end
	return { target = fit, removed = removed, added = added, validate = validate }
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, assemble)
end

local function restore(root: Instance, backup: Folder): string
	local fit = one(root, Survey.names.group)
	assert(Swap.replaces(backup, one(one(fit, WALLS), WEST)), "Studio: wrong journal")
	return Detail.restore(root, backup, fit)
end

return table.freeze({ prepare = prepare, restore = restore })
