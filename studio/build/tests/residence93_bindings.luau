--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_bindings.luau \
--     studio/build/Build/Residence93.luau studio/services/ServerScriptService/Residence93Circuits.luau \
--     studio/services/ServerScriptService/Residence93.server.luau kit
-- Exercise authored references and the actual circuit owner. The mock
-- provides only the framework, player reference and server clock.
local buildSrc, circuitsSrc, serverSrc, kitSrc = ...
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
local travelWorld = button.CFrame:VectorToWorldSpace(button:GetAttribute(A.Travel))
assert(math.abs(travelWorld.X - travel.X) < 1e-5 and math.abs(travelWorld.Z - travel.Z) < 1e-5, "rotated slide")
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
R.door(sensor, room, travel, travelWorld)
R.speaker(speaker, room)
assert(
	sensor:HasTag(Tag.Door)
		and sensor:GetAttribute(A.Corner0) == travel
		and sensor:GetAttribute(A.Corner1) == travelWorld,
	"acoustic boundaries"
)
assert(speaker:HasTag(Tag.Speaker) and speaker:GetAttribute(A.Room) == room, "room source")
assert(mirror:HasTag(Tag.Mirror) and mirror:GetAttribute(A.Face) == engine.front.Name, "mirror face")
assert(water:HasTag(Tag.Water) and water:GetAttribute(A.Steam) and not water.CanCollide, "immersion")
assert(lens:HasTag(Tag.Glow) and bulb:HasTag(Tag.Light), "lamp pair")

local clock = 123
Mock.workspace.GetServerTimeNow = function()
	return clock
end
local circuits = Mock.load(circuitsSrc, "Residence93Circuits", {
	Residence93Shared = { Rules = Rules, Names = N, Scope = Scope },
})
-- Start the real server binding loop over saved pickup stamps beside a
-- working turntable. No food, tool or prop provider exists in this fixture.
local function startup()
	local kit = Mock.kit(kitSrc)
	local world = Mock.new("Folder")
	world.Name, world.Parent = kit.WorldRoots.Dalbit, Mock.workspace
	local root = Mock.new("Folder")
	root.Name, root.Parent = kit.Residence.Root, world
	local function fixture()
		local p = part()
		p.Parent = root
		return p
	end
	local play, hub = fixture(), fixture()
	R.device(play, hub, R.Device.Vinyl, N.Room.Listening)
	local old = {}
	for _, action in { "Glass", "Mix", "Mic", "Wagashi", "Sleeve" } do
		local p = fixture()
		local output = if action == "Glass" then p else fixture()
		R.device(p, output, action, N.Room.Listening)
		table.insert(old, output)
	end
	local signal = {
		Connect = function()
			return { Disconnect = function() end }
		end,
	}
	world.ChildAdded, world.ChildRemoved = signal, signal
	Mock.workspace.WaitForChild = Mock.workspace.FindFirstChild
	local players = Mock.new("Players")
	players.Parent, players.PlayerRemoving = Mock.game, signal
	Mock.CollectionService.GetTagged = function(_, tag: string)
		local results = {}
		for _, item in root:GetDescendants() do
			if item:HasTag(tag) then
				table.insert(results, item)
			end
		end
		return results
	end
	local setup = [[
local hooks = require("./Hooks")
script.Destroying = hooks
local create = Instance.new
local Instance = { new = function(class)
	local p = create(class)
	if p:IsA("ProximityPrompt") then p.Triggered = hooks end
	return p
end }
local Vector2 = {new = function(x, y) return Vector3.new(x, y, 0) end}
]]
	Mock.load(setup .. serverSrc, "Residence93", {
		Hooks = signal,
		Residence93Circuits = circuits,
		Residence93Shared = {
			Kit = kit,
			Rules = Rules,
			Names = N,
			Scope = Scope,
			Limiter = require("../../services/ReplicatedStorage/DalbitShared/Limiter"),
			Say = require("../../services/ReplicatedStorage/DalbitShared/SayOnce"),
		},
		Residence93Motion = {},
		Residence93Float = {},
		Residence93PrivateDoors = { bind = function() end },
		Residence93Seats = {
			retained = function()
				return {}
			end,
		},
	})
	local prompts = Mock.CollectionService:GetTagged(Tag.Prompt)
	assert(
		#prompts == 1 and prompts[1]:IsDescendantOf(play) and prompts[1].ActionText == "VINYL OFF",
		"only the fixed turntable binds"
	)
	assert(hub:GetAttribute(A.Active) == true and hub:GetAttribute(A.Start) == clock, "turntable starts on install")
	for _, p in old do
		assert(p:GetAttribute(A.Active) == nil and p:GetAttribute(A.Volume) == nil, "decorations have no output state")
	end
end
startup()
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
local platter = part()
local vinyl = output(platter, N.Device.Vinyl, studio)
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
assert(platter:GetAttribute(A.Active) and spindle:GetAttribute(A.Active), "vinyl works independently")
vinyl()
assert(not platter:GetAttribute(A.Active) and spindle:GetAttribute(A.Active), "vinyl stops independently")
vinyl()
assert(platter:GetAttribute(A.Active) and platter:GetAttribute(A.Start) == clock, "vinyl restarts on demand")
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
