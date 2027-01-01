--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_seating.luau \
--     studio/services/ServerScriptService/Residence93Seats.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Stream.luau kit \
--     studio/services/ServerScriptService/Residence93.server.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Sight.luau
-- Seat and prompt events are driven explicitly. Roblox supplies the input
-- and renders the house pills in Play. No fake gameplay hooks are needed.
local seatsSource, streamSource, kitSource, serverSource, sightSource = ...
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
local kit = Mock.kit(kitSource)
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
 if class == "ProximityPrompt" then
  obj.KeyboardKeyCode = Enum.KeyCode.E
  obj.ClickablePrompt = true
  obj.Enabled = true
 end
 obj.Triggered = require("./Signal")()
 obj.GetAttributeChangedSignal = require("./Signal")
 return obj
end}
]]
local sight = Mock.load(sightSource, "Residence93Sight", { Residence93Names = Names })
local shared = {
	Names = Names,
	Kit = kit,
	Rules = Rules,
	Scope = Scope,
	Seats = require("../../npc/SeatPrompt"),
	Offers = require("../../services/ReplicatedStorage/DalbitShared/SeatOffers"),
	Sight = sight,
	Humanoid = "Humanoid",
	Limiter = require("../../services/ReplicatedStorage/DalbitShared/Limiter"),
	Say = require("../../services/ReplicatedStorage/DalbitShared/SayOnce"),
}
local seats = Mock.load(factory .. seatsSource, "Residence93Seats", {
	Signal = signal,
	Residence93Shared = shared,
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
	Residence93Sight = sight,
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

-- Replay the server offer and local choice filters with the real Kit.
-- The recorded clearance planes are conservative bounds at the seat
-- centres. The ray mock supplies a separate wall on the blocked approach.
local S = kit.Seats
local scale, ground = kit.DataCentre.MetresPerStud, kit.Residence.GroundY
local vector = Mock.load("return Vector3.new", "vector", {})
local Hud = require("../../player/client/HousePromptRules")
world.ChildAdded, world.ChildRemoved = signal(), signal()
Mock.workspace.WaitForChild = Mock.workspace.FindFirstChild
players.PlayerRemoving = signal()
body.FindFirstChildOfClass = function()
	return human
end
local origin = child(body, "Part")
body.PrimaryPart = origin
local wall = child(child(home, "Model"), "Part")
local blocked = false
Mock.workspace.Raycast = function(_, _, _, params)
	assert(params.RespectCanCollide, "server tests solids")
	return if blocked then { Instance = wall } else nil
end
local init = [[
local script = {Destroying = require("./Stopping")}
local clock = 0
local os = {clock = function() clock += 1 return clock end}
]]
local function approach(pose: string, top: number, ceiling: number, across: number, incline: number?)
	local stop = signal()
	seat:AddTag(Tag.Seat)
	seat:SetAttribute(A.Kind, pose)
	seat:SetAttribute(A.LongPad, incline)
	seat.Position = vector(0, ground + top / scale - seat.Size.Y / 2, 0)
	Mock.load(init .. serverSource, "Residence93", {
		Stopping = stop,
		Residence93Shared = shared,
		Residence93Motion = {},
		Residence93Float = {},
		Residence93PrivateDoors = { bind = function() end },
		Residence93Seats = seats,
		Residence93Circuits = {
			new = function()
				return { start = function() end }
			end,
		},
	})
	local point = assert(seat:FindFirstChild(S.PointName), "one point on seat")
	point.WorldPosition = seat.Position + point.Position
	local p = assert(point:FindFirstChild(S.Name), "seat offer")
	assert(p.MaxActivationDistance == S.Distance and p.RequiresLineOfSight, "unchanged native reach and LOS")
	assert(point.Position.X == 0 and point.Position.Z == 0, "no movement through wall")
	local h = (point.WorldPosition.Y - ground) * scale
	if ceiling > top then
		assert(h > ceiling and top + S.PromptHeight * scale < ceiling, "clear the measured silhouette")
	else
		assert(math.abs(h - top - S.PromptHeight * scale) < kit.Detail.JOINT_TOL, "ordinary seat unchanged")
	end
	local keyboard, key = Hud.cap(Hud.Input.Keyboard, "E", "", "TAP")
	local touch, button = Hud.cap(Hud.Input.Touch, "E", "", "TAP")
	assert(p.ClickablePrompt and key and keyboard == "E" and touch == "TAP" and not button, "house input caps")
	origin.Position = point.WorldPosition + vector(S.Distance + S.Reach + 1, 0, 0)
	p.Triggered.fire(player)
	assert(seat.Occupant == nil, "reject beyond server reach")
	origin.Position = vector(across / scale, ground + 0.9 / scale, 0)
	assert((origin.Position - point.WorldPosition).Magnitude < S.Distance, "within native client reach")
	blocked = true
	p.Triggered.fire(player)
	assert(seat.Occupant == nil, "reject through wall")
	blocked = false
	p.Triggered.fire(player)
	assert(seat.Occupant == human and not p.Enabled, "valid approach sits")
	local prompts = Scope.new()
	stream.seating(prompts)
	local rest = assert(tagged(Tag.Choice)[1], "seated choice")
	assert(p.MaxActivationDistance == 0 and rest.MaxActivationDistance == S.Distance, "offer and choice exclusive")
	assert(rest.Parent == point and rest.UIOffset.Y >= kit.Display.ScreenPrompt, "reserved offset")
	origin.Position = seat.Position + vector(0, S.PromptHeight, 0)
	rest.Triggered.fire(player)
	assert(seat:GetAttribute(A.Pose) == P.Sit, "sit up in reach")
	occupy(nil)
	assert(p.Enabled and rest.Parent == nil, "jump clears action")
	prompts:clean()
	stop.fire()
end
approach(P.Soak, 0.18, 0.63, 1.16)
approach(P.Soak, -0.73, -0.08, 1)
approach(P.Soak, -0.58, -0.08, 0.84)
approach(P.Recline, -0.53, -0.08, 0.96)
approach(P.Recline, 0.429, 1.02, 0.68, 17)
approach(P.Recline, 0.45, 0.45, 0.68, 0)
approach(P.Recline, 0.45, 0.45, 0.68, nil)
print("PASS residence93 prompt height, bath, jet, plunge, wave, normal chairs, LOS, reach and occupied actions")
