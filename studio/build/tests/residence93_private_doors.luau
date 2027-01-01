--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_private_doors.luau kit studio/services/ServerScriptService/Residence93PrivateDoors.luau
-- Enumerate the actual plan and exercise the server controller, including
-- cancellation, through its prompt callbacks on a deterministic clock.
local kitSource, src = ...
local Mock = require("../../context/tests/seoul_mock")
local N = require("../../services/ReplicatedStorage/DalbitShared/Residence93Names")
local Door = require("../ResidenceDoor")
local Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")
local Plan = require("../Build/Residence93Plan")
local kit = Mock.kit(kitSource)
local v = Mock.load("return Vector3.new", "Vector", {})
local origin = Mock.load("return CFrame.new()", "Origin", {})
local scope = Scope.new()
local root = Mock.new("Folder")
root.Parent = Mock.workspace
local expected: { [string]: boolean } = {}
for i = 1, 4 do
	for _, prefix in { "Bedroom", "Bath", "Wardrobe" } do
		expected[prefix .. "0" .. i] = true
	end
	expected["WC" .. i] = true
end
for _, name in
	{
		"FernStudy",
		"Primary",
		"Bedchamber",
		"StudyOuter",
		"StudyInner",
		"DressingWest",
		"DressingEast",
		"PrimaryBath",
		"Changing",
		"Sauna",
		"UpperReading",
	}
do
	expected[name] = true
end
local portals = {}
local function portal(name: string, count: number)
	local model, sensor = Mock.new("Model"), Mock.new("Part")
	model.Name, model.PrimaryPart, model.Parent = name, sensor, root
	model:AddTag(Door.Tag)
	sensor.CFrame = origin
	sensor.Size, sensor.Parent = v(4, 8, Door.Depth), model
	for _ = 1, count do
		local leaf, core = Mock.new("Model"), Mock.new("Part")
		leaf.PrimaryPart, leaf.Parent = core, model
		leaf:SetAttribute(Door.Travel, 1)
		core.CanCollide, core.Parent = false, leaf
	end
	table.insert(portals, model)
end
for _, wall in Plan.walls do
	for _, d in wall.doors do
		if d.leaves > 0 then
			portal(d.name, d.leaves)
		else
			assert(Door.Private[d.name] == nil, d.name)
		end
	end
end
portal("West", 2)
portal("East", 2)
Mock.CollectionService.GetTagged = function(_, tag)
	assert(tag == Door.Tag, "wrong owner")
	return portals
end
for name in Door.Private do
	assert(expected[name], "unexpected private door " .. name)
end
local now = 1000
Mock.workspace.GetServerTimeNow = function()
	return now
end
local timer: (() -> ())? = nil
local function scan(seconds: number)
	now += seconds
	local fn = assert(timer, "missing passage check")
	timer = nil
	fn()
end
local player = { Character = { PrimaryPart = { Position = v(0, 0, 0) } } }
local players = Mock.new("Players")
players.GetPlayers = function()
	return { player }
end
players.Parent = Mock.game
local prelude = [[
local task = require("./Clock")
local create = Instance.new
local Instance = {new = function(class)
	local p = create(class)
	if p:IsA("ProximityPrompt") then
		p.Enabled = true
		p.Triggered = { Connect = function(_, fn)
			p.press = fn
			return { Disconnect = function() p.press = nil end }
		end }
	end
	return p
end}
local Vector2 = {new = function(x,y) return Vector3.new(x,y,0) end}
]]
local api = Mock.load(prelude .. src, "Residence93PrivateDoors", {
	Residence93Shared = { Kit = kit, Door = Door, Names = N },
	Clock = {
		delay = function(dt, callback)
			assert(timer == nil and dt == Door.Scan, "unexpected polling")
			timer = callback
			return callback
		end,
		cancel = function(callback)
			assert(callback == timer, "unknown task")
			timer = nil
		end,
	},
})
local accepted = false
api.bind(root, scope, function(actor, prompt, point, target)
	assert(actor == player and point == prompt.Parent and target == point.Parent.Parent, "existing guard")
	return if accepted and prompt.Enabled then actor else nil
end)
local count, shared = 0, 0
local function solids(model: Model, on: boolean)
	for _, item in model:GetChildren() do
		if item:IsA("Model") then
			local core = assert(item.PrimaryPart, model.Name)
			assert(core.CanCollide == on, model.Name)
		end
	end
end
for _, model in portals do
	local sensor = model.PrimaryPart
	local point = sensor:FindFirstChild(N.Tag.Prompt)
	local ref = sensor:FindFirstChild(N.Ref.Target)
	if not expected[model.Name] then
		assert(point == nil and ref == nil, model.Name)
		solids(model, false)
		shared += 1
		continue
	end
	expected[model.Name] = nil
	count += 1
	assert(point and ref and ref.Value == model and #sensor:GetChildren() == 2, model.Name)
	local p = point:FindFirstChild(N.Tag.Prompt)
	assert(p:HasTag(N.Tag.Prompt) and not p.RequiresLineOfSight and p.ActionText == "OPEN", model.Name)
	assert(p.MaxActivationDistance == kit.Seats.Distance, model.Name)
	p.press(player)
	assert(timer == nil and model:GetAttribute(Door.Command) == nil, "unvalidated press")
	solids(model, true)
	accepted = true
	for _, side in { -1, 1 } do
		local avatar = player.Character.PrimaryPart
		avatar.Position = v(0, 0, side * Door.Depth)
		p.press(player)
		local state = Door.new()
		Door.follow(state, model:GetAttribute(Door.Command), now, now)
		assert(not p.Enabled and state.target == 1 and state.start == now, model.Name)
		solids(model, false)
		avatar.Position = v(0, 0, 0)
		scan(state.finish - now + 3 * Door.Hold)
		assert(not p.Enabled, "closed across occupant")
		avatar.Position = v(0, 0, -side * Door.Depth)
		scan(Door.Hold + Door.Scan)
		Door.follow(state, model:GetAttribute(Door.Command), now, now)
		assert(p.Enabled and state.target == 0, "no close command")
		avatar.Position = v(0, 0, side)
		scan((state.finish - now) / 2)
		Door.follow(state, model:GetAttribute(Door.Command), now, now)
		assert(math.abs(Door.pose(state, now) - 0.5) < kit.Detail.JOINT_TOL, "reversal discontinuity")
		solids(model, false)
		avatar.Position = v(0, 0, -side * Door.Depth)
		scan(Door.Hold + Door.Scan)
		Door.follow(state, model:GetAttribute(Door.Command), now, now)
		scan(Door.Close)
		solids(model, false)
		scan(state.finish - now + Door.Scan)
		assert(timer == nil and p.Enabled, "active after passage")
		solids(model, true)
	end
	accepted = false
end
assert(next(expected) == nil and count == 27 and shared == 24, "incomplete door ownership")
accepted = true
local last = portals[1]
last.PrimaryPart:FindFirstChild(N.Tag.Prompt):FindFirstChild(N.Tag.Prompt).press(player)
scope:clean()
assert(timer == nil, "passage timer survived removal")
for _, model in portals do
	solids(model, false)
	assert(#model.PrimaryPart:GetChildren() == 0 and model:GetAttribute(Door.Command) == nil, model.Name)
end
print("PASS 27 intentional private doors, two directions, obstruction reopening, 24 shared and teardown")
