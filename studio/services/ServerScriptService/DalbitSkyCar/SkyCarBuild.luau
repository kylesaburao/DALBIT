--!strict
-- The sky car's cars (brief 68; docs/detail-notes/68/runtime.md "The cars"): each car a clone of the car's template, the
-- accepted Lens car built at edit time (ServerStorage.DalbitBuild.Build.SkyCar) into ServerStorage, placed at server
-- start into Workspace[Kit.SkyCar.Names.CarFolder], outside the Building and every Kit.Seats root, as the lifts' cars
-- are into Workspace.DalbitLifts (LiftBuild), so no snapshot sees them move and SeatPrompts and NPC seating ignore their
-- seats.
--   SkyCarBuild.template() -> Model?   ServerStorage[Kit.SkyCar.Names.Template] when it is a Model, else nil
--   SkyCarBuild.missing(template) -> { string }
--       what the runtime needs that the template lacks, each named: Root (a part), ThrustAt and each door's RideAt
--       (Attachments), each seat (a Seat) and each door, pod and leg rig (a Model); empty when it is whole
--   SkyCarBuild.folder(parent) -> Folder   the cars' folder, made afresh under parent (an old one destroyed)
--   SkyCarBuild.car(folder, name, template, rest) -> Built
--       one car named name, a clone of template assembled (SkyCarBuild.assemble, Mode.Anchored) in the template's pose,
--       then pivoted on its Root to rest (the car's Root CFrame, a pad's rest pose) and parented last: a Persistent Model
--       (every client always holds every car) whose PrimaryPart is the Root, each Seat tagged Kit.SkyCar.Names.SeatTag.
--       The template holds the rest (the rigs' Models with their SkyCarNames.Attr.Rig* attributes, the gas struts with
--       StrutFrom and StrutTo, the boarding points), so a car is the template as built, joined into one assembly.
--   SkyCarBuild.hull(model) -> { BasePart }
--       the car's collision hull: the parts named in SkyCarNames.Hull (item 96), in its order; a name the car lacks, or
--       one that is no part, is left out, warned. Brief 69's piloted car takes the same hull
--   SkyCarBuild.assemble(model, root, mode)
--       joins the car into one assembly on root, in the pose the parts hold now (call it before moving the car), its
--       joints in a Folder named SkyCarNames.Joint.Folder in the car:
--         - each rig (SkyCarNames.Part's Doors, Pods and Legs: a child Model of the car) has its parts welded to its base
--           (the rig's PrimaryPart, else its first part), and the base hangs on a Motor6D from root named
--           SkyCarNames.joint(rig): Part0 root, C0 CFrame.new(RigPoint) for a hinge or swivel (the identity for a
--           slide), C1 set so the built pose holds at C0 (level 0). The client turns or slides the base by C0 alone;
--         - each door's gas strut (SkyCarNames.Part.Doors[i].Struts) hangs on its own Motor6D from root, named
--           SkyCarNames.joint(strut): C0 its built pose in root's frame, C1 the identity;
--         - every other part (the body, the seats and their pieces) is welded to root by a Weld named
--           SkyCarNames.Joint.Weld, C0 its built pose in root's frame. A Weld, not a WeldConstraint: its offset is the
--           explicit C0 written here, never one captured when the constraint becomes active;
--         - every part but root unanchored, root anchored (Mode.Anchored). Seats stay Seats; a rider's SeatWeld joins
--           the assembly. A rig with no parts, or a gas strut missing or inside a rig, gets no Motor6D, warned (a strut
--           inside a rig rides that rig).
--         - the collision hull (SkyCarBuild.hull) collides; every other piece keeps the template's decor finish (no
--           collision). CanQuery is left as built: Roblox queries any part that collides whatever CanQuery says.
--       Mode.Anchored is the sky car's: root anchored, moved by the server's PivotTo on its exact path. Brief 69's
--       piloted car is to take another Mode (root unanchored, massless decor, a collision hull, the pilot as network
--       owner); only Mode.Anchored is built, and any other mode errors.
-- Types: Built, Mode.
-- Built: model, root, seats (SkyCarNames.Part.Seats' order), rideAts (the boarding points' Attachments, the RIDE
-- prompts' places, in SkyCarNames.Part.Doors' order).
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarBuild. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau.
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")

export type Built = { model: Model, root: BasePart, seats: { Seat }, rideAts: { Attachment } }
-- how the car's assembly holds Root (header); brief 69 adds its piloted mode here
export type Mode = "Anchored"

local C = Kit.SkyCar
local P, CLASS, ATTR, JOINT = SkyCarNames.Part, SkyCarNames.Class, SkyCarNames.Attr, SkyCarNames.Joint
local MODULE = "SkyCarBuild"

local SkyCarBuild = {}
SkyCarBuild.Mode = table.freeze({ Anchored = "Anchored" :: Mode })

function SkyCarBuild.template(): Model?
	local found = ServerStorage:FindFirstChild(C.Names.Template)
	return if found ~= nil and found:IsA(CLASS.Model) then found :: Model else nil
end

-- each name the runtime finds in a car, with the class it must be
local function needs(): { { name: string, class: string } }
	local list = {
		{ name = P.Root, class = CLASS.BasePart },
		{ name = P.ThrustAt, class = CLASS.Attachment },
	}
	for _, s in P.Seats do
		table.insert(list, { name = s.name, class = CLASS.Seat })
	end
	for _, d in P.Doors do
		table.insert(list, { name = d.name, class = CLASS.Model })
		table.insert(list, { name = d.RideAt, class = CLASS.Attachment })
	end
	for _, pod in P.Pods do
		table.insert(list, { name = pod.name, class = CLASS.Model })
	end
	for _, leg in P.Legs do
		table.insert(list, { name = leg.name, class = CLASS.Model })
	end
	return list
end

function SkyCarBuild.missing(template: Model): { string }
	local out: { string } = {}
	for _, need in needs() do
		local found = template:FindFirstChild(need.name, true)
		if found == nil then
			table.insert(out, need.name .. " is missing")
		elseif not found:IsA(need.class) then
			table.insert(out, need.name .. " is not a " .. need.class)
		end
	end
	return out
end

function SkyCarBuild.folder(parent: Instance): Folder
	local old = parent:FindFirstChild(C.Names.CarFolder)
	if old ~= nil then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = C.Names.CarFolder
	folder.Parent = parent
	return folder
end

-- the instance named name anywhere in the car (SkyCarBuild.missing has checked it is there and its class)
local function find(model: Model, name: string): Instance
	return model:FindFirstChild(name, true) :: Instance
end

-- the parts under inst, itself included when it is one
local function partsIn(inst: Instance): { BasePart }
	local out: { BasePart } = {}
	if inst:IsA(CLASS.BasePart) then
		table.insert(out, inst :: BasePart)
	end
	for _, d in inst:GetDescendants() do
		if d:IsA(CLASS.BasePart) then
			table.insert(out, d :: BasePart)
		end
	end
	return out
end

local function joint(
	class: string,
	name: string,
	part0: BasePart,
	part1: BasePart,
	c0: CFrame,
	c1: CFrame,
	parent: Folder
)
	local j = Instance.new(class) :: JointInstance
	j.Name = name
	j.Part0 = part0
	j.Part1 = part1
	j.C0 = c0
	j.C1 = c1
	j.Parent = parent
end

-- each rig of the car with whether it turns (a hinge or swivel) or slides, SkyCarMotion's readParts' kinds
local function rigs(): { { name: string, turns: boolean } }
	local list = {}
	for _, d in P.Doors do
		table.insert(list, { name = d.name, turns = true })
	end
	for _, pod in P.Pods do
		table.insert(list, { name = pod.name, turns = true })
	end
	for _, leg in P.Legs do
		table.insert(list, { name = leg.name, turns = false })
	end
	return list
end

-- the rig's parts welded to its base, the base on its Motor6D from root; each part it joins marked in joined
local function assembleRig(
	model: Model,
	root: BasePart,
	rig: { name: string, turns: boolean },
	joints: Folder,
	joined: { [BasePart]: boolean }
)
	local inst = model:FindFirstChild(rig.name)
	local parts: { BasePart } = if inst ~= nil and inst:IsA(CLASS.Model) then partsIn(inst) else {}
	if #parts == 0 then
		warn(MODULE .. ": " .. model.Name .. " has no " .. rig.name .. " rig with parts; it is not jointed")
		return
	end
	local primary = (inst :: Model).PrimaryPart
	local base = if primary ~= nil and table.find(parts, primary) ~= nil then primary else parts[1]
	for _, part in parts do
		if part ~= base then
			joint(CLASS.Weld, JOINT.Weld, base, part, base.CFrame:ToObjectSpace(part.CFrame), CFrame.identity, joints)
		end
		joined[part] = true
	end
	local point = (inst :: Model):GetAttribute(ATTR.RigPoint)
	local c0 = if rig.turns and typeof(point) == "Vector3" then CFrame.new(point) else CFrame.identity
	local rel = root.CFrame:ToObjectSpace(base.CFrame)
	joint(CLASS.Motor6D, SkyCarNames.joint(rig.name), root, base, c0, rel:Inverse() * c0, joints)
end

function SkyCarBuild.hull(model: Model): { BasePart }
	local out: { BasePart } = {}
	for _, name in SkyCarNames.Hull do
		local found = model:FindFirstChild(name, true)
		if found ~= nil and found:IsA(CLASS.BasePart) then
			table.insert(out, found :: BasePart)
		else
			warn(MODULE .. ": " .. model.Name .. " has no " .. name .. " part; the hull goes without it")
		end
	end
	return out
end

function SkyCarBuild.assemble(model: Model, root: BasePart, mode: Mode)
	if mode ~= SkyCarBuild.Mode.Anchored then
		error(MODULE .. ": assemble has no " .. tostring(mode) .. " mode")
	end
	local joints = Instance.new(CLASS.Folder) :: Folder
	joints.Name = JOINT.Folder
	local joined: { [BasePart]: boolean } = { [root] = true }
	for _, rig in rigs() do
		assembleRig(model, root, rig, joints, joined)
	end
	for _, d in P.Doors do
		for _, name in d.Struts do
			local strut = model:FindFirstChild(name, true)
			if strut == nil or not strut:IsA(CLASS.BasePart) or joined[strut :: BasePart] then
				warn(MODULE .. ": " .. model.Name .. " has no loose " .. name .. " part; it gets no strut joint")
				continue
			end
			local part = strut :: BasePart
			local rel = root.CFrame:ToObjectSpace(part.CFrame)
			joint(CLASS.Motor6D, SkyCarNames.joint(name), root, part, rel, CFrame.identity, joints)
			joined[part] = true
		end
	end
	for _, part in partsIn(model) do
		if not joined[part] then
			joint(CLASS.Weld, JOINT.Weld, root, part, root.CFrame:ToObjectSpace(part.CFrame), CFrame.identity, joints)
		end
		part.Anchored = part == root
	end
	for _, part in SkyCarBuild.hull(model) do
		part.CanCollide = true
	end
	joints.Parent = model
end

function SkyCarBuild.car(folder: Instance, name: string, template: Model, rest: CFrame): Built
	local model = template:Clone()
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local root = find(model, P.Root) :: BasePart
	model.PrimaryPart = root
	SkyCarBuild.assemble(model, root, SkyCarBuild.Mode.Anchored)
	local seats: { Seat } = {}
	for _, s in P.Seats do
		local seat = find(model, s.name) :: Seat
		CollectionService:AddTag(seat, C.Names.SeatTag)
		table.insert(seats, seat)
	end
	local rideAts: { Attachment } = {}
	for _, d in P.Doors do
		table.insert(rideAts, find(model, d.RideAt) :: Attachment)
	end
	model:PivotTo(rest)
	model.Parent = folder
	return { model = model, root = root, seats = seats, rideAts = rideAts }
end

return table.freeze(SkyCarBuild)
