--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_stream.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Stream.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Rest.luau \
--     studio/services/ServerScriptService/Residence93Seats.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Sight.luau
-- Execute tag admission and a real occupied-seat binding, tracking the
-- animation lifetime without simulating an engine pose or a render frame.
local streamSrc, restSrc, seatsSrc, sightSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local shared = {
	Residence93Sight = Mock.load(sightSrc, "Residence93Sight", {}),
	Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope"),
	Residence93Support = require("../../services/ReplicatedStorage/DalbitShared/Residence93Support"),
	Residence93Pose = require("../../services/ReplicatedStorage/DalbitShared/Residence93Pose"),
	Residence93Names = require("../../services/ReplicatedStorage/DalbitShared/Residence93Names"),
	Residence93Rules = require("../../services/ReplicatedStorage/DalbitShared/Residence93Rules"),
	Kit = { WorldRoots = { Dalbit = "World" }, Residence = { Root = "Home" }, Seats = { Distance = 5 } },
}
local N, Scope = shared.Residence93Names, shared.Scope
local count = 0
local function signal()
	local listener: ((Instance) -> ())? = nil
	return {
		Fire = function(item: Instance)
			assert(listener, "stream listener")(item)
		end,
		Connect = function(_, callback: (Instance) -> ())
			listener = callback
			count += 1
			return {
				Disconnect = function()
					listener = nil
					count -= 1
				end,
			}
		end,
	}
end
local function child(parent: Instance, class: string, name: string)
	local object = Mock.new(class)
	object.Name = name
	object.Parent = parent
	object.GetAttributeChangedSignal = signal
	object.GetPropertyChangedSignal = signal
	return object
end

local players = child(Mock.game, "Players", "Players")
local run = child(Mock.game, "RunService", "RunService")
run.PreSimulation = signal()
run.PreAnimation = signal()
local body = child(Mock.workspace, "Model", "Character")
body.DescendantAdded, body.DescendantRemoving = signal(), signal()
body.PrimaryPart = child(body, "Part", "Root")
local player = { UserId = 101, Character = body, CharacterAdded = signal(), CharacterRemoving = signal() }
players.LocalPlayer = player
players.GetPlayerByUserId = function(_, serial)
	return if serial == player.UserId then player else nil
end
local world = child(Mock.workspace, "Folder", shared.Kit.WorldRoots.Dalbit)
local home = child(world, "Model", shared.Kit.Residence.Root)
local staged = child(world, "Model", "Trial")
local function grip(parent: Instance, id: number)
	local item = child(parent, "Part", N.Ref.Grip)
	local p = child(item, "ProximityPrompt", N.Tag.Choice)
	p:SetAttribute(N.Attr.Occupant, id)
	return p
end
local mine = grip(body, player.UserId)
local other = grip(child(Mock.workspace, "Model", "Other"), -1)
local archived = grip(Mock.ServerStorage, player.UserId)
local installed = child(home, "Part", "Lamp")
local trial = child(staged, "Part", "OtherLamp")
Mock.CollectionService.GetInstanceAddedSignal = signal
Mock.CollectionService.GetInstanceRemovedSignal = signal
Mock.CollectionService.GetTagged = function(_, tag)
	return if tag == N.Tag.Choice then { mine, other, archived } else { installed, trial }
end
local stream = Mock.load(streamSrc, "Residence93Stream", shared)
local session = Scope.new()
stream.bind(session, N.Tag.Choice, stream.choice)
assert(mine.MaxActivationDistance == shared.Kit.Seats.Distance, "holder can put the item away")
assert(other.MaxActivationDistance == 0, "no bystander action on another character's grip")
assert(archived.MaxActivationDistance == nil, "ignore rollback copies")
local bound = 0
stream.bind(session, N.Tag.Glow, function(_, item: Instance)
	assert(item == installed, "exclude the trial")
	bound += 1
end)
assert(bound == 1, "one installed lamp")
local fitting = child(home, "Model", "Fitting")
local button = child(fitting, "Part", "Button")
button:SetAttribute(N.Attr.Kind, N.Device.Shower)
local point = child(button, "Attachment", "Position")
local ref = child(button, "ObjectValue", N.Ref.Target)
local wall = child(home, "Part", "Lining")
local housing = child(fitting, "Part", "Frame")
local obstacle: Instance? = nil
local direction = Mock.load("return Vector3.new(1,0,0)", "Direction", {})
Mock.workspace.Raycast = function(_, _, _, ray)
	assert(
		ray.RespectCanCollide
			and table.find(ray.FilterDescendantsInstances, body)
			and table.find(ray.FilterDescendantsInstances, button),
		"exclude character and grip only"
	)
	if ref.Value == installed then
		assert(table.find(ray.FilterDescendantsInstances, installed), "target does not obscure its grip")
	end
	return if obstacle == nil then nil else { Instance = obstacle }
end
local function available(): boolean
	return stream.available(point, body, body.PrimaryPart.Position, direction)
end
assert(not available(), "target absent")
ref.Value = installed
assert(available(), "target streamed")
obstacle = wall
assert(not available(), "a hidden shower control cannot steal focus through the powder-room wall")
obstacle = housing
assert(available(), "fitting housing is part of the control")
obstacle = nil
ref.Value = trial
assert(not available(), "staged target rejected")
ref.Value = nil
button:SetAttribute(N.Attr.Kind, N.Control.Scene)
assert(available(), "a local control has no output reference")
obstacle = wall
assert(not available(), "wall blocks a local control too")
session:clean()
assert(count == 0, "stream disconnects all listeners")

local seat = child(home, "Seat", "Bed")
seat.CFrame = Mock.load("return CFrame.new(0,0,0)", "Frame", {})
seat:SetAttribute(N.Attr.Pose, N.Pose.Lie)
seat:SetAttribute(N.Attr.Occupant, player.UserId)
seat:SetAttribute(N.Attr.Side, -1)
local added, removed = signal(), signal()
seat.ChildAdded, seat.ChildRemoved = added, removed
local rest = Mock.load(restSrc, "Residence93Rest", shared)
local occupied = Scope.new()
rest.bind(occupied, seat)
assert(count > 1, "occupant rig installed")
local alone = count
local partner = child(home, "Seat", "Partner")
partner.CFrame = Mock.load("return CFrame.new(4,0,0)", "PairFrame", {})
for _ = 1, 2 do
	local link = child(seat, "ObjectValue", N.Ref.Partner)
	local value = signal()
	link.GetPropertyChangedSignal = function()
		return value
	end
	added.Fire(link)
	assert(count == alone + 1, "watch the late partner link")
	link.Value = partner
	value.Fire(link)
	assert(count == alone + 2, "watch the streamed partner occupant")
	link:Destroy()
	removed.Fire(link)
	assert(count == alone, "drop both listeners when the link leaves")
end
occupied:clean()
assert(count == 0, "vacating releases every character, joint and PreSimulation listener")
local seats = Mock.load(seatsSrc, "Residence93Seats", {
	Residence93Shared = {
		Names = N,
		Rules = shared.Residence93Rules,
		Kit = {
			Display = { ScreenPrompt = 10, ScreenPromptGap = 1 },
			Seats = { PointName = "Point", ActionText = "SIT" },
		},
	},
})
local art = child(home, "Folder", "Art")
local walk = child(art, "Folder", "Promenade")
for _ = 1, 4 do
	local bench = child(walk, "Model", "Bench")
	for _ = 1, 3 do
		child(bench, "Seat", "Seat")
	end
end
local retained = seats.retained(home)
assert(#retained == 12, "retained promenade seating")
retained[1]:AddTag(N.Tag.Seat)
child(retained[2], "Attachment", "Point")
assert(#seats.retained(home) == #retained - 2, "do not bind an existing seat twice")
print("PASS residence93 streamed prompts, held item ownership, retained seats and occupied seat teardown")
