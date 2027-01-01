--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence93_movie.luau \
--     studio/build/Build/Residence93.luau studio/services/ServerScriptService/Residence93Circuits.luau \
--     studio/services/ServerScriptService/Residence93Motion.luau
-- Use the same bound motors for group commands and individual rockers.
local buildSrc, circuitSrc, motionSrc = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Scope = require("../Scope")
local N, Rules = require("../Residence93Names"), require("../Residence93Rules")
local A = N.Attr
local shared = { Residence93Shared = { Names = N, Rules = Rules }, Residence93Rail = {} }
local Motion = Mock.load(motionSrc, "Residence93Motion", shared)
local Circuits = Mock.load(circuitSrc, "Residence93Circuits", shared)
local R = Mock.load(buildSrc, "Residence93", { Residence93Names = N })
local axes = Mock.load(
	[[
local m = getmetatable(Vector3.new())
local previous = m.__index
m.__index = function(v,k)
	if k == "Dot" then return function(a,b) return a.X*b.X + a.Y*b.Y + a.Z*b.Z end end
	return previous(v,k)
end
return {cf=CFrame.new,v=Vector3.new}
]],
	"axes",
	{}
)
local now = 1739000000
local EPS = 1e-6 -- sub-microsecond rounding in epoch arithmetic
Mock.workspace.GetServerTimeNow = function()
	return now
end
local scope = Scope.new()
local circuits = Circuits.new(scope)
local motors = {}
local bedroom, suite = Mock.new("Model"), Mock.new("Model")
local bed, unit = Mock.new("Model"), Mock.new("Model")
bed.Name, bed.Parent, unit.Parent = N.Bed, bedroom, bedroom
local panel, key = Mock.new("Part"), Mock.new("Part")
panel.Parent, key.Parent = unit, unit
panel:AddTag(N.Tag.Fabric)
local primary = N.Room.Primary
R.device(Mock.new("Part"), panel, N.Device.TV, primary)
R.movie(key, panel)
assert(Rules.button(key:GetAttribute(A.Kind)) and key:FindFirstChild(N.Ref.Target).Value == panel, "cinema key")
Circuits.register(circuits, panel, primary)
local room = circuits.room(primary)
local power = circuits.output(room, panel, N.Device.TV, Mock.new("ProximityPrompt"))
local function control(kind: N.Control)
	return circuits.switch(room, kind, Mock.new("Part"), Mock.new("ProximityPrompt"))
end
local volume, brightness, scene = control(N.Control.Volume), control(N.Control.Brightness), control(N.Control.Scene)
local prompt = Mock.new("ProximityPrompt")
local movie = Circuits.movie(circuits, panel, prompt)
local function lamp(parent: Instance, zone: string)
	local item = Mock.new("PointLight")
	item.Parent = parent
	item:AddTag(N.Tag.Light)
	Circuits.register(circuits, item, zone)
	return item
end
local a, b = lamp(bed, primary), lamp(bed, primary)
local desk, guest = lamp(bedroom, primary), lamp(suite, N.Room.PrimaryBath)
local function curtain(parent: Instance, kind: N.Slide, zone: string?)
	local layer = Mock.new("Model")
	layer.Name, layer.Parent = kind, parent
	local pleat, button = Mock.new("Part"), Mock.new("Part")
	pleat.Parent, pleat.CFrame, pleat.Size = layer, axes.cf(), axes.v(1, 3, 1)
	button.Parent, button.CFrame = parent, axes.cf()
	R.slide(button, layer, kind, axes.v(5, 0, 0))
	if zone ~= nil then
		button:SetAttribute(A.Room, zone)
	end
	local p = Mock.new("ProximityPrompt")
	local move = Motion.bind(scope, kind, button, layer, p, motors)
	if kind == N.Slide.Blackout then
		circuits.blackouts[layer] = move
	else
		move = Circuits.sheer(circuits.room(button:GetAttribute(A.Room)), layer, move)
	end
	return layer, move, p
end
-- All three pockets share the bedroom model. Only the sheer keys carry room bindings.
local function pocket(zone: string)
	local pair = Mock.new("Model")
	pair.Parent = bedroom
	local sheet = curtain(pair, N.Slide.Sheer, zone)
	local blind, pull, button = curtain(pair, N.Slide.Blackout, nil)
	return blind, pull, button, sheet
end
local diagonal, move, rocker, sheer = pocket(primary)
local north, toggleNorth = pocket(primary)
local east, toggleEast, eastKey = pocket(N.Room.Sitting)
local outside = curtain(suite, N.Slide.Blackout, nil)
local function stamp(target: Instance): number
	local value = target:GetAttribute(A.Stroke)
	assert(type(value) == "number", "bound stroke")
	return value
end
circuits.start()
toggleNorth()
local closed = stamp(north)
now += 2
move()
now += 0.7
move()
now += 0.2
local partial = Rules.cloth(stamp(diagonal), now)
local original = a:GetAttribute(A.Scene)
local night = Rules.level(N.Lighting.Scene.Night, nil, 1)
movie()
assert(stamp(east) == 0 and eastKey.ActionText == "CLOSE", "leave the sitting room open")
assert(stamp(north) == closed and stamp(diagonal) > 0, "only open or opening bedroom blackouts move")
assert(
	partial > 0 and math.abs(Rules.cloth(stamp(diagonal), now) - partial) < EPS and rocker.ActionText == "OPEN",
	"smooth reversal"
)
assert(panel:GetAttribute(A.Active) and prompt.ActionText == "CINEMA OFF", "powered")
volume()
assert(a:GetAttribute(A.Level) == night and b:GetAttribute(A.Level) == night, "bed dimmed through volume change")
assert(desk:GetAttribute(A.Level) == nil and guest:GetAttribute(A.Level) == nil, "only bed lights")
now += 0.4
toggleEast()
local sittingClosed = stamp(east)
local distance = Rules.cloth(stamp(panel), now, Rules.TV_SECONDS)
movie()
assert(
	sittingClosed > 0 and stamp(east) == sittingClosed and tostring(eastKey.ActionText) == "OPEN",
	"keep sitting room closing"
)
assert(stamp(diagonal) < 0 and stamp(north) == closed, "restore mixed directions")
assert(stamp(panel) < 0 and math.abs(Rules.cloth(stamp(panel), now, Rules.TV_SECONDS) - distance) < EPS, "early return")
assert(a:GetAttribute(A.Level) == nil and a:GetAttribute(A.Scene) == original, "restore automatic scene")
toggleNorth()
now += 5
power()
brightness()
local manual = a:GetAttribute(A.Level)
local playing = stamp(panel)
movie()
assert(stamp(diagonal) > 0 and stamp(north) > 0 and stamp(east) == sittingClosed, "close both bedroom courses")
assert(stamp(panel) == playing and a:GetAttribute(A.Level) < manual, "existing TV uninterrupted")
scene()
move()
toggleEast()
local sittingOpen = stamp(east)
power()
assert(a:GetAttribute(A.Scene) ~= original and stamp(diagonal) < 0 and stamp(panel) < 0, "manual overrides")
movie()
assert(sittingOpen < 0 and stamp(east) == sittingOpen and eastKey.ActionText == "CLOSE", "keep sitting room opening")
assert(stamp(panel) > 0 and stamp(diagonal) < 0 and stamp(north) < 0, "restore targets")
assert(a:GetAttribute(A.Level) == manual and a:GetAttribute(A.Scene) == original, "restore manual brightness")
assert(
	stamp(outside) == 0 and stamp(sheer) == 0 and tostring(prompt.ActionText) == "CINEMA ON",
	"leave unrelated fabric"
)
local garden = circuits.room(N.Room.Garden)
local bridge = circuits.room(N.Room.GardenUpper)
local action, upper = Mock.new("ProximityPrompt"), Mock.new("ProximityPrompt")
local bank = Circuits.group(garden, action)
local side, pull = curtain(suite, N.Slide.Sheer, N.Room.Garden)
local view, _, individual = curtain(suite, N.Slide.Sheer, N.Room.Garden)
local transom = curtain(suite, N.Slide.Sheer, N.Room.GardenUpper)
local upperBank = Circuits.group(bridge, upper)
local selector = Mock.new("Part")
R.sheers(selector, N.Room.Garden)
assert(selector:GetAttribute(A.Kind) == N.RoomSheers and not selector:FindFirstChild(N.Ref.Target), "room circuit")
assert(Rules.button(selector:GetAttribute(A.Kind)) and selector:GetAttribute(A.Room) == N.Room.Garden, "group binding")
pull()
now += 0.4
local sideStamp = stamp(side)
assert(action.ActionText == "CLOSE ALL", "mixed destinations")
bank()
assert(stamp(side) == sideStamp and stamp(view) > 0 and stamp(transom) == 0, "mixed lower room")
now += 0.3
local phase = Rules.cloth(stamp(view), now)
assert(tostring(action.ActionText) == "OPEN ALL" and individual.ActionText == "OPEN", "group labels")
bank()
assert(
	stamp(side) < 0 and stamp(view) < 0 and math.abs(phase - Rules.cloth(stamp(view), now)) < EPS,
	"smooth group reversal"
)
upperBank()
assert(stamp(side) < 0 and stamp(view) < 0 and stamp(transom) > 0, "separate upper controls")
pull()
assert(stamp(side) > 0 and stamp(view) < 0 and stamp(sheer) == 0, "sidelight control independent")
print("PASS mixed sheers, reversible in motion and independent conservatory levels")
scope:clean()
assert(diagonal:GetAttribute(A.Stroke) == nil, "cleanup")
print("PASS bedroom preset, interrupted motion, manual controls, isolation and per-device restore")
