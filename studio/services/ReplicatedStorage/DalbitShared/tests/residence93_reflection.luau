--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence93_reflection.luau kit studio/services/ReplicatedStorage/DalbitShared/ResidenceMediaMirror.luau
-- Drive the actual mirror controller. Viewport contents and hit tests are
-- fixtures, not a claim about rendering, solid modelling or live streaming.
local kitSource, source = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Kit = Mock.kit(kitSource)
local N = require("../Residence93Names")
local Rules = require("../ResidenceMediaRules")
local Controls = require("../Residence93Rules")
local Scope = require("../Scope")
local slot = buffer.create(4)
local function rounded(x: number): number
	buffer.writef32(slot, 0, x)
	return buffer.readf32(slot, 0)
end
-- Actual cinema sheet stroke, where the stored Size rounds upwards.
local height = rounded(9.56)
local _, folded = Controls.roller(height, height, 1)
assert(rounded(folded) > height * N.CurtainStack, "fixture rounds upward")
assert(not Rules.screenVisible(rounded(folded), height, Kit.Detail.JOINT_TOL), "parked picture dark")
assert(Rules.screenVisible(height, height, Kit.Detail.JOINT_TOL), "extended picture")
local axes = Mock.load("return {cf=CFrame.new,v=Vector3.new,front=Enum.NormalId.Front.Name}", "Axes", {})
local cf, v = axes.cf, axes.v
local prelude = [[
local OverlapParams = {new = function() return {} end}
local vec = getmetatable(Vector3.xAxis)
local get = vec.__index
vec.__index = function(a, k)
 if k == "Dot" then return function(p, q) return p.X*q.X + p.Y*q.Y + p.Z*q.Z end end
 return get(a,k)
end
vec.__unm = function(p) return p * -1 end
]]
local world: any = nil
local function make(_: any, name: string)
	return function(props: any)
		local object = Mock.new(name)
		for key, value in props do
			object[key] = value
		end
		if name == "WorldModel" then
			world = object
		end
		return object
	end
end
local function signal()
	local s: any = {}
	s.Connect = function(_, f)
		s.render = f
		return {
			Disconnect = function()
				s.render = nil
			end,
		}
	end
	return s
end
local run = Mock.new("RunService")
run.RenderStepped = signal()
run.Parent = Mock.game
local Mirror = Mock.load(prelude .. source, "ResidenceMediaMirror", {
	Kit = Kit,
	Scope = Scope,
	Residence93Names = N,
	ResidenceMediaRules = Rules,
	SayOnce = require("../SayOnce"),
	["../Packages/Fusion"] = {
		scoped = function()
			return { New = make }
		end,
		doCleanup = function()
			world = nil
		end,
	},
})
local root = Mock.new("Model")
local glass = Mock.new("Part")
glass.Parent = root
glass.CFrame, glass.Size = cf(), v(5, 6, 0.1)
glass.FindFirstAncestor = function()
	return root
end
glass:SetAttribute(N.Attr.Face, axes.front)
local avatar = Mock.new("Model")
avatar.ChildAdded, avatar.ChildRemoved = signal(), signal()
avatar.FindFirstChildOfClass = function()
	return nil
end
local head = Mock.new("Part")
head.Name, head.CFrame, head.Transparency = Kit.Food.Hand.Head, cf(0, 0, -3), 1
head.Parent = avatar
local camera = {
	CFrame = cf(0, 0, -5),
	WorldToViewportPoint = function()
		return v(), true
	end,
}
local function cushion(x: number, z: number)
	local solid = Mock.new("UnionOperation")
	solid.CFrame, solid.Size, solid.Parent = cf(x, 0, z), v(4, 1, 2), root
	solid.Anchored, solid.Archivable = true, true
	solid.Clone = function()
		local copy = Mock.new("UnionOperation")
		copy:SetAttribute(N.Attr.Active, true)
		copy:AddTag(N.Tag.Device)
		Mock.new("Attachment").Parent = copy
		copy.ClearAllChildren = function(self)
			for _, child in self:GetChildren() do
				child:Destroy()
			end
		end
		return copy
	end
	return solid
end
local bench, hidden, behind = cushion(0, -4.3), cushion(2, -4.5), cushion(0, 1)
Mock.workspace.GetPartBoundsInBox = function()
	return { bench, hidden, behind }
end
Mock.workspace.Raycast = function(_, _, direction)
	return if direction.X > 0 then { Instance = glass } else nil
end
Mock.workspace.CurrentCamera = camera
local owner = Scope.new()
local mirror = Mirror.new(owner)
mirror.add(glass)
mirror.update(avatar, camera)
local function solids()
	local seen = 0
	for _, part in world:GetChildren() do
		if part:IsA("UnionOperation") then
			assert(
				#part:GetChildren() == 0 and #part:GetTags() == 0 and next(part:GetAttributes()) == nil,
				"clean proxy"
			)
			assert(part.Anchored and part.Position.Z > 0, "reflected into glass")
			seen += 1
		end
	end
	return seen
end
assert(solids() == 1, "occluded and behind-plane solids excluded")
bench.Parent = nil
run.RenderStepped.render()
assert(solids() == 0, "streamed out")
owner:clean()
assert(world == nil and run.RenderStepped.render == nil, "mirror removed")
print("PASS residence93 CSG mirror visibility, stripped replicas, stream removal and parked projection")
