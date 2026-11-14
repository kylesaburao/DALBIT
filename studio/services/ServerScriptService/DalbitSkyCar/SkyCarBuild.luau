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
--       one car named name, a clone of template pivoted on its Root to rest (the car's Root CFrame, a pad's rest pose),
--       parented last: a Persistent Model (every client always holds every car) whose PrimaryPart is the Root, each
--       Seat tagged Kit.SkyCar.Names.SeatTag. The template holds the rest (every part anchored, the rigs' Models with
--       their SkyCarNames.Attr.Rig* attributes, the boarding points), so a car is the template as built.
-- Built: model, root, seats (SkyCarNames.Part.Seats' order), rideAts (the boarding points' Attachments, the RIDE
-- prompts' places, in SkyCarNames.Part.Doors' order).
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarBuild. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau.
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")

export type Built = { model: Model, root: BasePart, seats: { Seat }, rideAts: { Attachment } }

local C = Kit.SkyCar
local P, CLASS = SkyCarNames.Part, SkyCarNames.Class

local SkyCarBuild = {}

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

function SkyCarBuild.car(folder: Instance, name: string, template: Model, rest: CFrame): Built
	local model = template:Clone()
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local root = find(model, P.Root) :: BasePart
	model.PrimaryPart = root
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
