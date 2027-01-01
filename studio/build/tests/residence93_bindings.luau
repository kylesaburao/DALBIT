--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_bindings.luau \
--     studio/build/Build/Residence93.luau studio/services/ServerScriptService/Residence93Circuits.luau \
--     studio/services/ServerScriptService/Residence93Props.luau
-- Exercise authored references and the actual circuit owner. The mock
-- provides only the framework, player reference and server clock.
local buildSrc, circuitsSrc, propsSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local N = require("../../services/ReplicatedStorage/DalbitShared/Residence93Names")
local Rules = require("../../services/ReplicatedStorage/DalbitShared/Residence93Rules")
local Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")
local R = Mock.load(buildSrc, "Residence93", { Residence93Names = N })
local A, Tag, Ref = N.Attr, N.Tag, N.Ref
local room = R.Room.Karaoke
local engine = Mock.load(
	[[
	return { front = Enum.NormalId.Front, vector = Vector3.new, turn = CFrame.Angles, rgb = Color3.new }
]],
	"Axes",
	{}
)
local left, right = Mock.new("Seat"), Mock.new("Seat")
R.pair(left, right, R.Pose.Recline)
for _, seat in { left, right } do
	assert(seat:HasTag(Tag.Seat) and seat:GetAttribute(A.Kind) == N.Pose.Recline, "paired seat")
	assert(seat:FindFirstChild(Ref.Partner).Value == (if seat == left then right else left), "mutual references")
end
assert(left:GetAttribute(A.Side) == -right:GetAttribute(A.Side), "pair handedness")
assert(not pcall(R.pair, left, left, R.Pose.Sleep), "one place cannot form a pair")
assert(not pcall(R.seat, Mock.new("Part"), R.Pose.Sit), "a decorative pad cannot be sat on")

local function part()
	return Mock.new("Part")
end
local button, shelf = part(), Mock.new("Model")
button.CFrame = engine.turn(0, math.pi / 2, 0)
local travel = engine.vector(2, 0, 3)
R.slide(button, shelf, R.Slide.Cabinet, travel)
assert(button:FindFirstChild(Ref.Target).Value == shelf and button:HasTag(Tag.Button), "moving fitting")
local world = button.CFrame:VectorToWorldSpace(button:GetAttribute(A.Travel))
assert(math.abs(world.X - travel.X) < 1e-5 and math.abs(world.Z - travel.Z) < 1e-5, "rotated slide")
assert(not pcall(R.control, button, R.Control.Scene, room), "duplicate button")

local lens, bulb, water, mirror, sensor, speaker = part(), Mock.new("PointLight"), part(), part(), part(), part()
local white, full = engine.rgb(1, 1, 1), 4
lens.Color = white
bulb.Brightness = full
for _ = 1, 2 do
	R.glow(lens, room)
	R.light(bulb, room)
end
local dimmed = N.Lighting.authored(room)
assert(lens:GetAttribute(A.Full) == white and lens.Color.R == dimmed, "one application of the opening scene")
assert(bulb:GetAttribute(A.Full) == full and bulb.Brightness == full * dimmed, "keep full bulb rating")
R.water(water, room, true)
R.mirror(mirror, engine.front)
R.door(sensor, room, travel, world)
R.speaker(speaker, room)
assert(
	sensor:HasTag(Tag.Door) and sensor:GetAttribute(A.Corner0) == travel and sensor:GetAttribute(A.Corner1) == world,
	"acoustic boundaries"
)
assert(speaker:HasTag(Tag.Speaker) and speaker:GetAttribute(A.Room) == room, "room source")
assert(mirror:HasTag(Tag.Mirror) and mirror:GetAttribute(A.Face) == engine.front.Name, "mirror face")
assert(water:HasTag(Tag.Water) and water:GetAttribute(A.Steam) and not water.CanCollide, "immersion")
assert(lens:HasTag(Tag.Glow) and bulb:HasTag(Tag.Light), "lamp pair")

local props = Mock.load(propsSrc, "Residence93Props", { Residence93Shared = { Names = N, Rules = Rules } })
local shelfModel = Mock.new("Model")
local body, hand = Mock.new("Model"), part()
local frame = Mock.load("return CFrame.new", "Location", {})
hand.CFrame = frame(2, 1, 0)
local function portable(height: number, class: string?)
	local original = Mock.new(class or "Part")
	original.Parent = shelfModel
	original.CFrame = frame(0, height, 0)
	original.Clone = function()
		local piece = Mock.new(class or "Part")
		piece.ClearAllChildren = function() end
		piece:AddTag(Tag.Device)
		piece:SetAttribute(A.Kind, N.Device.Mic)
		return piece
	end
	return original
end
for _, kind: N.Device in { N.Device.Mic, N.Device.Sleeve } :: { N.Device } do
	local grip, collar, head = portable(0), portable(1), portable(2)
	head.Transparency = 0.3
	R.prop(grip, { collar, head })
	local loan = Scope.new()
	local welds = 0
	local copy = props.attach(loan, body, hand, grip, kind, false, frame(0, 0, 0), function()
		welds += 1
	end)
	assert(copy.Parent == body and #copy:GetChildren() == 2 and welds == 3, "complete portable assembly")
	assert(copy:GetAttribute(A.Kind) == nil and not copy:HasTag(Tag.Device), "no duplicate controls")
	assert(grip.Transparency == 1 and collar.Transparency == 1 and head.Transparency == 1, "empty rest while borrowed")
	loan:clean()
	assert(
		copy.Parent == nil and grip.Transparency == 0 and collar.Transparency == 0 and head.Transparency == 0.3,
		"return complete prop"
	)
end

for _, angle in { 0, math.pi / 2, -math.pi / 2 } do
	local cup, foot, trim = portable(0, "UnionOperation"), portable(-0.5), portable(0.5)
	cup.CFrame = engine.turn(0, 0, angle)
	R.prop(cup, { foot, trim })
	local held = Scope.new()
	local copy = props.attach(held, body, hand, cup, N.Device.Glass, false, frame(0, 0, 0), function() end)
	assert(copy:IsA("UnionOperation") and #copy:GetChildren() == 2, "portable CSG setting")
	local top = copy:GetChildren()[2]
	assert(
		math.abs(top.Position.Y - copy.Position.Y - 0.5) < 1e-5,
		"keep trim above the bowl regardless of local up axis"
	)
	assert(cup.Transparency == 0 and foot.Transparency == 0 and trim.Transparency == 0, "glassware remains stocked")
	held:clean()
end

local clock = 123
Mock.workspace.GetServerTimeNow = function()
	return clock
end
local circuits = Mock.load(circuitsSrc, "Residence93Circuits", {
	Residence93Shared = { Rules = Rules, Names = N, Scope = Scope },
	Residence93Hands = {
		new = function()
			return function()
				error("unexpected hand call")
			end
		end,
	},
})
local scope = Scope.new()
local home = circuits.new(scope)
local studio = N.Room.Listening
local screenA, screenB, spindle = part(), part(), part()
local function output(target: BasePart, kind: N.Device, key: string): () -> ()
	local start = part()
	R.device(start, target, kind, key)
	assert(
		start:FindFirstChild(Ref.Target).Value == target and start:GetAttribute(A.Room) == key,
		"device registration"
	)
	circuits.register(home, target, key)
	return home.output(home.room(key), target, kind, Mock.new("ProximityPrompt"))
end
local sing = output(screenA, N.Device.Karaoke, room)
local stop = output(screenB, N.Device.Karaoke, room)
local play = output(spindle, N.Device.Deck, studio)
local fader = part()
R.track(spindle, 2)
R.deck(fader, spindle, R.Deck.Fader, studio)
assert(spindle:GetAttribute(A.Track) == 2 and fader:FindFirstChild(Ref.Target).Value == spindle, "mixer channel")
local attenuate = home.output(home.room(studio), spindle, R.Deck.Fader, Mock.new("ProximityPrompt"))
for _, item in { water, lens, bulb } do
	circuits.register(home, item, room)
end
local function control(key: string, kind: N.Control): (() -> (), BasePart)
	local keycap = part()
	R.control(keycap, kind, key)
	assert(keycap:HasTag(Tag.Button) and keycap:GetAttribute(A.Kind) == kind, "bound wall key")
	return home.switch(home.room(key), kind, keycap, Mock.new("ProximityPrompt")), keycap
end
local volume, master = control(room, N.Control.Volume)
local dim = control(room, N.Control.Brightness)
local all = control(N.Room.Gallery, N.Control.Central)
local old = part()
old:SetAttribute(A.Kind, "Bidet")
old:AddTag(Tag.Device)
circuits.register(home, old, room)
home.start()
assert(
	not Rules.button(old:GetAttribute(A.Kind))
		and old:GetAttribute(A.Active) == nil
		and old:GetAttribute(A.Volume) == nil,
	"retired wash stamps cannot create a prompt or an output"
)
assert(
	Rules.button(N.Device.Shower)
		and Rules.button(N.Control.Scene)
		and Rules.button(N.Deck.Cue)
		and Rules.button(N.Slide.Cabinet),
	"other bindings remain valid"
)

assert(screenA:GetAttribute(A.Active) == false and spindle:GetAttribute(A.Active) == false, "idle until use")
sing()
assert(screenA:GetAttribute(A.Start) == clock and screenB:GetAttribute(A.Start) == clock, "paired displays")
assert(screenB:GetAttribute(A.Active) and not spindle:GetAttribute(A.Active), "independent rooms")
clock += 1
play()
local deckVolume = spindle:GetAttribute(A.Volume)
volume()
assert(master:GetAttribute(A.Volume) == screenA:GetAttribute(A.Volume), "ambient volume on wall key")
assert(water:GetAttribute(A.Volume) == screenA:GetAttribute(A.Volume), "ambient volume")
assert(spindle:GetAttribute(A.Volume) == deckVolume and deckVolume ~= screenA:GetAttribute(A.Volume), "local audio")
local previous = spindle:GetAttribute(A.Gain)
attenuate()
assert(previous ~= spindle:GetAttribute(A.Gain) and spindle:GetAttribute(A.Active), "mixer changes output gain")
dim()
assert(lens:GetAttribute(A.Level) ~= nil and lens:GetAttribute(A.Level) == bulb:GetAttribute(A.Level), "local dimmer")
all()
assert(lens:GetAttribute(A.Level) == nil and lens:GetAttribute(A.Scene) == bulb:GetAttribute(A.Scene), "whole home")
stop()
assert(
	not screenA:GetAttribute(A.Active) and not screenB:GetAttribute(A.Active) and spindle:GetAttribute(A.Active),
	"stop the paired displays only"
)
scope:clean()
print("PASS residence93 authored bindings, synchronized displays and independent circuits")
