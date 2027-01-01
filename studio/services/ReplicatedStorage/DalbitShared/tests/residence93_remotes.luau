--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence93_remotes.luau kit \
--     studio/build/Build/Residence93.luau studio/services/ServerScriptService/Residence93Circuits.luau \
--     studio/services/ServerScriptService/Residence93Motion.luau
-- One wall station and eight armrests control the same cinema hardware.
local kitSrc, buildSrc, circuitSrc, motionSrc = ...
local Mock = require("../../../../context/tests/seoul_mock")
local N, Rules = require("../Residence93Names"), require("../Residence93Rules")
local Scope = require("../Scope")
local Kit = Mock.kit(kitSrc)
local modules = { Residence93Shared = { Names = N, Rules = Rules, Kit = Kit }, Residence93Rail = {} }
local R = Mock.load(buildSrc, "Residence93", { Residence93Names = N })
local Circuits = Mock.load(circuitSrc, "Residence93Circuits", modules)
local Motion = Mock.load(motionSrc, "Residence93Motion", modules)
local axes = Mock.load("return {turn=CFrame.Angles,vector=Vector3.new}", "coordinates", {})
local scope = Scope.new()
local circuits, motors = Circuits.new(scope), {}
local A = N.Attr
local now = 1700000000
Mock.workspace.GetServerTimeNow = function()
	return now
end
local function key(index: number)
	local part = Mock.new("Part")
	part.CFrame = axes.turn(-math.pi / 2, index * math.pi / 4, 0)
	return part
end
local function same(prompts: { ProximityPrompt }, text: string)
	for _, p in prompts do
		assert(p.ActionText == text, "expected " .. text .. ", got " .. p.ActionText)
	end
end
local function roller(kind: N.Slide, distance: number)
	local sheet = Mock.new("Part")
	local prompts, buttons = {}, {}
	local function add(index: number)
		local cap = key(index)
		R.slide(cap, sheet, kind, axes.vector(0, distance, 0))
		local p = Mock.new("ProximityPrompt")
		prompts[index] = p
		buttons[index] = Motion.bind(scope, kind, cap, sheet, p, motors)
	end
	add(1)
	buttons[1]()
	local start = sheet:GetAttribute(A.Stroke)
	now += 0.3
	for i = 2, 9 do
		add(i)
		assert(buttons[i] == buttons[1] and sheet:GetAttribute(A.Stroke) == start, "binding reset the motor")
	end
	same(prompts, "CLOSE")
	for i = 9, 1, -1 do
		local before = Rules.cloth(sheet:GetAttribute(A.Stroke), now)
		buttons[i]()
		local after = Rules.cloth(sheet:GetAttribute(A.Stroke), now)
		assert(math.abs(before - after) < 1e-6, "cross-key reversal")
		same(prompts, if i % 2 == 1 then "OPEN" else "CLOSE")
		now += 0.13
	end
	return sheet
end
local screen = roller(N.Slide.Screen, 7)
local shade = roller(N.Slide.Blackout, 9)
local function bank(target: BasePart, kind: N.Device, room: string, count: number)
	local prompts, keys = {}, {}
	for i = 1, count do
		R.device(key(i), target, kind, room)
		if i == 1 then
			Circuits.register(circuits, target, room)
		end
		prompts[i] = Mock.new("ProximityPrompt")
		keys[i] = circuits.output(circuits.room(room), target, kind, prompts[i])
	end
	return keys, prompts
end
local cinema = N.Room.Cinema
local show, shows = bank(screen, N.Device.Cinema, cinema, 9)
local tv, televisions = bank(Mock.new("Part"), N.Device.TV, N.Room.Primary, 3)
local ignite, fires = bank(Mock.new("Part"), N.Device.Fire, N.Room.Primary, 3)
local volume, labels = {}, {}
for i = 1, 9 do
	local cap = key(i)
	R.control(cap, N.Control.Volume, cinema)
	labels[i] = Mock.new("ProximityPrompt")
	volume[i] = circuits.switch(circuits.room(cinema), N.Control.Volume, cap, labels[i])
end
circuits.start()
local stroke = screen:GetAttribute(A.Stroke)
for i = 1, 9 do
	show[i]()
	same(shows, if i % 2 == 1 then "PROJECTOR OFF" else "PROJECTOR ON")
	volume[i]()
	local state = circuits.room(cinema).state
	same(labels, Rules.label(state, N.Control.Volume))
	assert(screen:GetAttribute(A.Volume) == state.volume and screen:GetAttribute(A.Stroke) == stroke, "transport")
end
for i, label in { "HEARTH 45%", "HEARTH 100%", "HEARTH 0%" } do
	ignite[i]()
	same(fires, label)
	tv[i]()
	same(televisions, if i % 2 == 1 then "TV OFF" else "TV ON")
end
scope:clean()
assert(next(motors) == nil and not shade:HasTag(N.Tag.Fabric) and not screen:HasTag(N.Tag.Fabric), "motor release")
print("PASS nine shared roller, blackout, show and volume controls, guest TV and primary hearth")
