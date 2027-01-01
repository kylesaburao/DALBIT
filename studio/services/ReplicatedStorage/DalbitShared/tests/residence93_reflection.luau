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
local PlayerNames = require("../../../../player/client/PlayerNames")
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
local axes =
	Mock.load("return {cf=CFrame.new,angles=CFrame.Angles,v=Vector3.new,front=Enum.NormalId.Front.Name}", "Axes", {})
local cf, v = axes.cf, axes.v
-- seoul_mock's stock fromMatrix only preserves position. Keep all three
-- basis vectors so projecting a proxy tests camera and model orientation.
local prelude = [[
local OverlapParams = {new = function() return {} end}
local CFrame = table.clone(CFrame)
function CFrame.fromMatrix(p, x, y)
 local z = Vector3.new(x.Y*y.Z-x.Z*y.Y, x.Z*y.X-x.X*y.Z, x.X*y.Y-x.Y*y.X)
 local f = CFrame.new(p)
 f.R = {x.X,y.X,z.X,x.Y,y.Y,z.Y,x.Z,y.Z,z.Z}
 return f
end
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
	["../DalbitPlayer/PlayerNames"] = PlayerNames,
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
			world.Parent.Parent:Destroy()
			world = nil
		end,
	},
})
local root = Mock.new("Model")
local host = Mock.new("PlayerGui")
local player = {
	FindFirstChildOfClass = function(_, class)
		assert(class == host.ClassName, "unexpected player child")
		return host
	end,
}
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
head.Name, head.CFrame, head.Archivable = Kit.Food.Hand.Head, cf(0, 0, -3), false
head.Parent = avatar
local centreVisible = true
local paneFrame = cf()
local camera = {
	CFrame = cf(0, 0, -5),
	WorldToViewportPoint = function(_, point: Vector3)
		return v(), centreVisible or (point - paneFrame.Position).Magnitude > Kit.Detail.JOINT_TOL
	end,
}
local writes = 0
local function cushion(x: number, z: number)
	local solid = Mock.new("UnionOperation")
	solid.CFrame, solid.Size, solid.Parent = cf(x, 0, z), v(4, 1, 2), root
	solid.Anchored, solid.Archivable = true, true
	solid.Clone = function()
		local copy = Mock.new("UnionOperation")
		-- Count assignments to scenery only, including equal-value writes.
		local meta: { [string]: any } = table.clone(getmetatable(copy))
		local assign = meta.__newindex
		meta.__newindex = function(self, key, value)
			if key == "CFrame" then
				writes += 1
			end
			assign(self, key, value)
		end
		setmetatable(copy, meta)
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
local nearby = { bench }
for _ = 2, Rules.RoomParts do
	table.insert(nearby, cushion(0, -4))
end
Mock.workspace.GetPartBoundsInBox = function()
	return nearby
end
Mock.workspace.Raycast = function(_, _, direction)
	return if direction.X > 0 then { Instance = glass } else nil
end
Mock.workspace.CurrentCamera = camera
local owner = Scope.new()
local mirror = Mirror.new(owner, player)
mirror.add(glass)
mirror.update(avatar, camera)
local function solids()
	local seen = {}
	for _, part in world:GetChildren() do
		if part:IsA("UnionOperation") then
			assert(
				#part:GetChildren() == 0 and #part:GetTags() == 0 and next(part:GetAttributes()) == nil,
				"clean proxy"
			)
			assert(part.Anchored and part.Position.Z > 0, "reflected into glass")
			table.insert(seen, part)
		end
	end
	return seen
end
assert(#solids() == Rules.RoomParts and writes == Rules.RoomParts, "mount poses every fitting")
writes = 0
run.RenderStepped.render()
assert(writes == 0, `static scene rewrote {writes} of {Rules.RoomParts} poses`)
nearby[#nearby].Parent = nil
run.RenderStepped.render()
assert(#solids() == Rules.RoomParts - 1 and writes == 0, "stationary part streamed out")
bench.CFrame = cf(0, 0, -3)
run.RenderStepped.render()
assert(writes == 1, "only the moving fitting needs a new pose")
mirror.remove(glass)
assert(world == nil and run.RenderStepped.render == nil and #host:GetChildren() == 0, "mirror removed")

nearby = { bench, hidden, behind }
writes = 0
mirror.add(glass)
mirror.update(avatar, camera)
local visible = solids()
assert(#visible == 1 and writes == 1, "occluded and behind-plane solids excluded")
local reflected = visible[1]
run.RenderStepped.render()
bench.CFrame = cf(bench.Position)
camera.CFrame = cf(1, 0, -5)
head.CFrame = cf(-1, 0, -3)
run.RenderStepped.render()
assert(writes == 1, "equal source frame keeps the sampled pose")
assert(world.Parent.CurrentCamera.CFrame.Position.X == camera.CFrame.Position.X, "lens follows eye")
local face = nil
for _, body in world:GetChildren() do
	if body:IsA("Model") then
		face = body:FindFirstChild(head.Name)
	end
end
assert(face ~= nil and face.Position.X == head.Position.X, "avatar follows head")
bench.CFrame = cf(-1, 0, -4)
run.RenderStepped.render()
assert(writes == 2 and reflected.Position.X == bench.Position.X, "moving scenery reflected")
bench.CFrame *= axes.angles(0, math.pi / 2, 0)
run.RenderStepped.render()
assert(writes == 3, "rotation alone changes the pose")
run.RenderStepped.render()
assert(writes == 3, "settled scenery keeps the latest pose")
bench.CFrame = behind.CFrame
run.RenderStepped.render()
assert(#solids() == 0 and reflected.Parent == nil, "crossing behind glass removes the replica")

-- Recover coordinates on the actual SurfaceGui from the camera axes,
-- vertical lens, ViewportFrame pixel aspect and cropped rectangle. Compare
-- against the intersection of the eye-to-image ray with the glass.
local function project(part: any, point: any, eye: any): number
	local view = world.Parent
	local pane = view.Parent
	local lens = view.CurrentCamera
	assert(pane.Parent == host and pane.Adornee == glass and pane.Face.Name == axes.front, "local front surface")
	assert(pane.Enabled and not pane.AlwaysOnTop and pane.ClipsDescendants, "visible only through glass")
	local cameraPoint = lens.CFrame:PointToObjectSpace(part.Position)
	assert(cameraPoint.Z < 0 and point.Z < 0, "in front of the lens and glass")
	local w, h = glass.Size.X, glass.Size.Y
	local half = -cameraPoint.Z * math.tan(math.rad(lens.FieldOfView / 2))
	local aspect = w * view.Size.X.Scale / (h * view.Size.Y.Scale)
	local x = view.Position.X.Scale + cameraPoint.X / (2 * half * aspect) * view.Size.X.Scale
	local y = view.Position.Y.Scale - cameraPoint.Y / (2 * half) * view.Size.Y.Scale
	local t = eye.Z / (eye.Z + point.Z)
	local u = 0.5 - (eye.X + (point.X - eye.X) * t) / w
	local b = 0.5 - (eye.Y + (point.Y - eye.Y) * t) / h
	local pixel = pane.PixelsPerStud
	assert(math.abs(x - u) * w * pixel < 1 and math.abs(y - b) * h * pixel < 1, "projected ray misses the glass")
	assert(x > 0 and x < 1 and y > 0 and y < 1, "reflected point is cropped out")
	return x
end

local function clearChildren(self: any)
	for _, item in self:GetChildren() do
		item:Destroy()
	end
end

-- First-person hiding applies to face decals as well as body parts.
head.Archivable = true
head.LocalTransparencyModifier = 1
head.Clone = function()
	local copy = Mock.new("Part")
	copy.Name, copy.LocalTransparencyModifier = head.Name, head.LocalTransparencyModifier
	local decal = Mock.new("Decal")
	decal.LocalTransparencyModifier, decal.ClearAllChildren, decal.Parent = 1, clearChildren, copy
	Mock.new("Attachment").Parent = copy
	return copy
end
local shirt = Mock.new("ShirtGraphic")
shirt.Archivable, shirt.Parent = true, avatar
shirt.Clone = function()
	local copy = Mock.new(shirt.ClassName)
	copy.ClearAllChildren = clearChildren
	return copy
end
local accessory = Mock.new("Accessory")
accessory.Parent = avatar
local handle = Mock.new("Part")
handle.Name, handle.Archivable, handle.Parent = "Handle", false, accessory
local facing = axes.angles(0, math.pi, 0)
local blocked: any = nil
nearby = {} -- the room surface is discoverable only through the optical rays
Mock.workspace.Raycast = function(_, origin: Vector3, direction: Vector3, filter: RaycastParams): { Instance: any }?
	assert(filter.FilterDescendantsInstances[1] == root, "residence-only rays")
	if direction:Dot(paneFrame.LookVector) > 0 then
		assert((origin - paneFrame.Position):Dot(paneFrame.LookVector) > 0, "ray began behind glass")
		return { Instance = bench }
	end
	return if origin == blocked then { Instance = hidden } else nil
end

-- Square vanity, tall dressing pane and narrow full-length glass on two
-- wall axes. Check stationary scenery against a moving eye and avatar.
local function checkPane(w: number, h: number, yaw: number)
	mirror.remove(glass)
	glass.CFrame = cf(8, 3, 10) * axes.angles(0, yaw, 0)
	glass.Size = v(w, h, glass.Size.Z)
	paneFrame = glass.CFrame * cf(0, 0, -glass.Size.Z / 2)
	local fitting = v(-w / 3, -h / 4, -4)
	bench.CFrame = paneFrame * cf(fitting)
	local function move(x: number, z: number)
		local p = v(x, h / 6, -z)
		head.CFrame = paneFrame * cf(p) * facing
		handle.CFrame = head.CFrame * cf(0, 1, 0)
		camera.CFrame = head.CFrame
		return p
	end
	local start = move(0, h)
	mirror.add(glass)
	mirror.update(avatar, camera)
	local room = solids()
	assert(#room == 1, "on-axis fitting sampled once")
	local body = world:FindFirstChild("Dressing")
	local image = body:FindFirstChild(head.Name)
	local decal = image:FindFirstChild("Decal")
	assert(image.LocalTransparencyModifier == 0 and decal.LocalTransparencyModifier == 0, "first-person face")
	assert(#image:GetChildren() == 1 and head.LocalTransparencyModifier == 1, "no attachments or source mutation")
	assert(body:FindFirstChild(shirt.Name) and body:FindFirstChild(handle.Name), "shirt and accessory")
	assert(image.CFrame.LookVector.Z < 0, "looking toward the viewer")
	local middle = project(image, start, start)
	local original = project(room[1], fitting, start)
	local step = move(w / 4, h)
	run.RenderStepped.render()
	assert(project(image, step, step) < middle and project(room[1], fitting, step) < original, "sideways parallax")
	local point = move(0, h / 2)
	local eye = v(w * 1.25, point.Y, -2 * h)
	camera.CFrame = paneFrame * cf(eye) * facing
	run.RenderStepped.render()
	project(image, point, eye)
	mirror.update(avatar, camera)
	assert(world ~= nil, "oblique camera retained")
	centreVisible = false
	local close = move(0, h / 4)
	mirror.update(avatar, camera)
	run.RenderStepped.render()
	project(image, close, close)
	centreVisible = true
end
checkPane(4, 4, math.pi / 2)
checkPane(4, 7, math.pi)
checkPane(2, 7, math.pi / 2)

camera.CFrame = paneFrame * cf(0, 0, 1)
run.RenderStepped.render()
assert(not world.Parent.Parent.Enabled, "camera crossed behind the plane")
mirror.update(avatar, camera)
assert(world == nil, "camera behind mirror")
camera.CFrame = paneFrame * cf(0, 0, -5) * facing
for _, origin in { head.Position, camera.CFrame.Position } do
	blocked = origin
	mirror.update(avatar, camera)
	assert(world == nil, "blocked view through return")
end
blocked = nil
mirror.update(avatar, camera)
assert(world ~= nil, "open view")
mirror.update(nil, camera)
assert(world == nil and #host:GetChildren() == 0 and avatar.ChildAdded.render == nil, "despawn")
mirror.update(avatar, camera)
assert(world ~= nil and #host:GetChildren() == 1, "one local mirror after return")
owner:clean()
assert(world == nil and run.RenderStepped.render == nil and #host:GetChildren() == 0, "owner cleaned")
print(
	`PASS residence93 front aperture, moving dressed avatar, room, privacy, teardown and {Rules.RoomParts} static poses`
)
