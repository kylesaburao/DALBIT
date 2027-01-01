--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_seating.luau \
--     studio/services/ServerScriptService/Residence93Seats.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Stream.luau
-- Seat and prompt events are driven explicitly. Roblox supplies the input
-- and renders the house pills in Play. No fake gameplay hooks are needed.
local seatsSource, streamSource = ...
local Mock = require("../../context/tests/seoul_mock")
local Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")
local Names = require("../../services/ReplicatedStorage/DalbitShared/Residence93Names")
local Rules = require("../../services/ReplicatedStorage/DalbitShared/Residence93Rules")
local A, Tag, P = Names.Attr, Names.Tag, Names.Pose

local function signal()
	local listeners: { [(unknown?) -> ()]: boolean } = {}
	return {
		Connect = function(_, f: (unknown?) -> ())
			listeners[f] = true
			return {
				Disconnect = function()
					listeners[f] = nil
				end,
			}
		end,
		fire = function(value: unknown?)
			for f in listeners do
				f(value)
			end
		end,
	}
end
local function child(parent: Instance, class: string)
	local inst = Mock.new(class)
	inst.Parent = parent
	inst.GetAttributeChangedSignal = signal
	inst.GetPropertyChangedSignal = signal
	return inst
end
local kit = {
	Seats = { Distance = 6, Name = "Offer", PointName = "Point", ActionText = "SIT", PromptHeight = 1 },
	WorldRoots = { Dalbit = "World" },
	Residence = { Root = "Home" },
	Display = { ScreenPrompt = 52, ScreenPromptGap = 12 },
}
local world = child(Mock.workspace, "Folder")
world.Name = kit.WorldRoots.Dalbit
local home = child(world, "Model")
home.Name = kit.Residence.Root
local seat, adjacent = child(home, "Seat"), child(home, "Seat")
local player = Mock.new("Player")
player.UserId = 12
player.CharacterAdded, player.CharacterRemoving = signal(), signal()
local body = child(Mock.workspace, "Model")
body.ChildAdded, body.ChildRemoved = signal(), signal()
player.Character = body
local human = child(body, "Humanoid")
human.Died = signal()
human.Health = 100
local players = child(Mock.game, "Players")
players.LocalPlayer = player
players.GetPlayerFromCharacter = function()
	return player
end
local changed, sat = signal(), signal()
human.GetPropertyChangedSignal = function()
	return sat
end
seat.GetPropertyChangedSignal = function()
	return changed
end
local function occupy(h: Humanoid?)
	seat.Occupant = h
	human.Sit = h ~= nil
	human.SeatPart = if h ~= nil then seat else nil
	changed.fire()
	sat.fire()
end
seat.Sit = function(_, h)
	occupy(h)
end
local factory = [[
local make = Instance.new
local Instance = {new=function(class)
 local obj = make(class)
 obj.Triggered = require("./Signal")()
 obj.GetAttributeChangedSignal = require("./Signal")
 return obj
end}
]]
local seats = Mock.load(factory .. seatsSource, "Residence93Seats", {
	Signal = signal,
	Residence93Shared = {
		Names = Names,
		Kit = kit,
		Rules = Rules,
		Scope = Scope,
		Seats = {
			shown = function(s: Seat)
				return s.Occupant == nil
			end,
		},
	},
})
local function tagged(tag: string)
	local result = {}
	for _, p in home:GetDescendants() do
		if p:HasTag(tag) then
			table.insert(result, p)
		end
	end
	return result
end
Mock.CollectionService.GetTagged = function(_, tag)
	return tagged(tag)
end
Mock.CollectionService.GetInstanceAddedSignal = signal
Mock.CollectionService.GetInstanceRemovedSignal = signal
local stream = Mock.load(streamSource, "Residence93Stream", {
	Scope = Scope,
	Kit = kit,
	Residence93Names = Names,
	Residence93Rules = Rules,
	Residence93Sight = {},
})
local session = Scope.new()
local function check()
	return human
end
seats.bind(session, seat, P.Sleep, check)
seats.bind(session, adjacent, P.Sleep, check)
local offer = tagged(Tag.Offer)[1]
assert(offer.ActionText == "SIT" and offer.Enabled, "bed starts with one seat action")
local function showing(p: ProximityPrompt, action: string, state: string): boolean
	return p.ActionText == action and p.ObjectText == state
end
for round = 1, 3 do
	if round == 2 then
		occupy(human)
	else
		offer.Triggered.fire(player)
	end
	local prompts = Scope.new()
	stream.seating(prompts)
	local rest = tagged(Tag.Choice)[1]
	assert(rest.ActionText == "SLEEP" and rest.MaxActivationDistance > 0, "sleep offered when seated")
	for _, p in tagged(Tag.Offer) do
		assert(p.MaxActivationDistance == 0, "no adjacent sit pill")
	end
	rest.Triggered.fire(Mock.new("Player"))
	assert(seat:GetAttribute(A.Pose) == P.Sit, "bystander rejected")
	for _ = 1, 4 do
		rest.Triggered.fire(player)
		assert(seat:GetAttribute(A.Pose) == P.Sleep and showing(rest, "SIT UP", "SLEEPING"), "sleep")
		rest.Triggered.fire(player)
		assert(seat:GetAttribute(A.Pose) == P.Sit and showing(rest, "SLEEP", "SEATED"), "wake")
	end
	occupy(nil)
	assert(offer.MaxActivationDistance > 0 and offer.Enabled and rest.Parent == nil, "jump restores seat")
	assert(#tagged(Tag.Choice) == 0 and seat:GetAttribute(A.Pose) == nil, "release owner and choices")
	prompts:clean()
end
session:clean()
print("PASS residence93 seated prompt isolation, repeated sleep, wake, jump and re-entry")
