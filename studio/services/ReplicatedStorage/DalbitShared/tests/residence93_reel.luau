--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence93_reel.luau kit \
--     studio/services/ServerScriptService/Residence93Circuits.luau studio/services/ReplicatedStorage/DalbitShared/Residence93OLED.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Fabric.luau studio/services/ReplicatedStorage/DalbitShared/ResidenceMediaDisplays.luau
-- Drive the real TV circuit, streamed mechanism and display. The fixture
-- supplies engine events and records Fusion properties, not rendered pixels.
local kitSrc, circuitSrc, oledSrc, fabricSrc, displaySrc = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Scope = require("../Scope")
local Reel = require("../Residence93Reel")
local Rules = require("../Residence93Rules")
local N = require("../Residence93Names")
local Kit = Mock.kit(kitSrc)
local A, Name = N.Attr, Reel.name
local scale, tol = Kit.DataCentre.MetresPerStud, Kit.Detail.JOINT_TOL
local axes = Mock.load("return {cf=CFrame.new,turn=CFrame.Angles,v=Vector3.new}", "axes", {})
local function signal()
	local hooks: { [() -> ()]: boolean } = {}
	local function connect(_: unknown, callback: () -> ())
		hooks[callback] = true
		return {
			Disconnect = function()
				hooks[callback] = nil
			end,
		}
	end
	return {
		Connect = connect,
		fire = function()
			for fn in hooks do
				fn()
			end
		end,
		idle = function()
			return next(hooks) == nil
		end,
	}
end
local stroke, size, active, render = signal(), signal(), signal(), signal()
local now = 1739000000
Mock.workspace.GetServerTimeNow = function()
	return now
end
local run = Mock.new("RunService")
run.Parent, run.RenderStepped = Mock.game, render
Mock.new("Players").Parent = Mock.game
local model = Mock.new("Model")
model.Parent = Mock.workspace
local origin = axes.turn(0, math.pi / 4, 0)
local function piece(name: string, width: number, height: number)
	local part = Mock.new("Part")
	part.Name = name
	part.CFrame = origin * axes.cf(0, -height / (2 * scale), 0)
	part.Size = axes.v(width, height, Reel.film) / scale
	part.Parent = model
	return part
end
local screen = piece(Name.panel, Reel.width, Reel.leader)
screen:AddTag(N.Tag.Fabric)
screen.GetAttributeChangedSignal = function(_, key: string)
	assert(key == A.Stroke or key == A.Active, key)
	return if key == A.Stroke then stroke else active
end
screen.GetPropertyChangedSignal = function(_, key: string)
	assert(key == "Size", key)
	return size
end
local right, left = piece(Name.right, Reel.guide, Reel.leader), piece(Name.left, Reel.guide, Reel.leader)
local bar = piece(Name.bar, Reel.width + 2 * Reel.guide, Reel.rail)
local axle = piece(Name.axle, Reel.width, Reel.core * 2)
local links: { BasePart } = {}
for index = 1, Reel.count do
	links[index] = piece(Name.link .. index, Reel.width, Reel.pitch)
end
Mock.workspace.BulkMoveTo = function(_, parts: { BasePart }, frames: { CFrame })
	assert(#parts == #frames and #parts == #model:GetChildren(), "move the whole mechanism together")
	for index, p in parts do
		p.CFrame = frames[index]
	end
	size.fire()
end
local bindings = { Scope = Scope, Residence93Reel = Reel, Residence93Names = N, Residence93Rules = Rules }
local fabric = Mock.load(fabricSrc, "Residence93Fabric", {
	Scope = Scope,
	Residence93Names = N,
	Residence93Rules = Rules,
	Residence93OLED = Mock.load(oledSrc, "Residence93OLED", bindings),
})
local circuits = Mock.load(circuitSrc, "Residence93Circuits", { Residence93Shared = { Names = N, Rules = Rules } })
local owner = Scope.new()
local system = circuits.new(owner)
local function television(target: BasePart)
	target:SetAttribute(A.Kind, N.Device.TV)
	target:AddTag(N.Tag.Device)
	circuits.register(system, target, N.Room.Primary)
	return system.output(system.room(N.Room.Primary), target, N.Device.TV, Mock.new("ProximityPrompt"))
end
local switch = television(screen)
local fixed = Mock.new("Part")
local other = television(fixed)
system.start()
other()
assert(
	fixed:GetAttribute(A.Active) and fixed:GetAttribute(A.Stroke) == nil and screen:GetAttribute(A.Stroke) == 0,
	"fixed TV isolated"
)
local function press()
	switch()
	stroke.fire()
	active.fire()
end
local client = Scope.new()
fabric.bind(client, screen)
local function check(drop: number)
	local h = drop / scale
	assert(
		math.abs(screen.Size.Y - h) < tol and math.abs(origin:PointToObjectSpace(screen.Position).Y + h / 2) < tol,
		"anchored film"
	)
	assert(left.Size.Y == screen.Size.Y and right.Size.Y == screen.Size.Y, "side guide length")
	assert((left.Position + right.Position - screen.Position * 2).Magnitude < tol, "side guides aligned")
	assert(
		math.abs(origin:PointToObjectSpace(bar.Position).Y + h + bar.Size.Y / 2) < tol,
		"lower rail travels with the leading edge"
	)
	local spindle = origin:PointToObjectSpace(axle.Position) * scale
	local last: Vector3? = nil
	for i, link in links do
		local at = origin:PointToObjectSpace(link.Position) * scale
		if last ~= nil then
			assert(math.abs((at - last).Magnitude - Reel.pitch) < tol * scale, "hinge chain " .. i)
		end
		if at.Y < 0 then
			assert(math.abs(at.Z - (Reel.film + Reel.back) / 2) < tol * scale, "backing touches film")
			assert(math.abs(at.Y + drop - (i - 0.5) * Reel.pitch) < tol * scale, "links deploy in order")
		else
			local r = (at - spindle).Magnitude
			assert(
				r >= Reel.core and at.Y + Reel.rail + Reel.leader + Reel.pitch / 2 < Reel.casing,
				"board clears box and spindle"
			)
		end
		last = at
	end
end
check(Reel.leader)
press()
assert(not render.idle(), "motion starts")
local function step(fraction: number)
	now += fraction * Rules.TV_SECONDS
	render.fire()
end
step(0.5)
local middle = (Reel.leader + Reel.travel) / 2
check(middle)
local half = bar.Position
press()
assert((bar.Position - half).Magnitude < tol and not screen:GetAttribute(A.Active), "power off reverses continuously")
step(0.25)
local reversing = screen.Size.Y
press()
assert(math.abs(reversing - screen.Size.Y) < tol, "power on reverses continuously")
step(1)
check(Reel.travel)
assert(render.idle(), "no idle animation")
client:clean()
fabric.bind(client, screen)
check(Reel.travel)

-- Record the in-world canvas made for the powered surface.
local connection = signal()
run.RenderStepped = connection
local function make(_: unknown, kind: string)
	return function(props: { [string]: unknown })
		local item = Mock.new(kind)
		for key, value in props do
			item[key] = value
		end
		return item
	end
end
local stubs = [[
local UDim={new=function()return {} end}
local Vector2={new=function(x,y)return {X=x,Y=y} end}
local meta=getmetatable(Color3.new(0,0,0))
meta.__index={Lerp=function(color)return color end}
]]
local displays = Mock.load(stubs .. displaySrc, "ResidenceMediaDisplays", {
	Kit = Kit,
	Scope = Scope,
	Residence93Names = N,
	Residence93Reel = Reel,
	ResidenceMediaRules = require("../ResidenceMediaRules"),
	ResidenceMediaAudio = { Range = Kit.Motion.Range },
	["../Packages/Fusion"] = {
		scoped = function()
			return { New = make }
		end,
		doCleanup = function(items)
			for index = 1, #items do
				items[index]:Disconnect()
			end
		end,
	},
}).new(owner)
displays.add(screen)
displays.update(screen.Position, nil)
run.RenderStepped = render
local gui = screen:GetChildren()[1]
local canvas = gui:GetChildren()[1]
assert(
	gui.Enabled and gui.LightInfluence == 0 and not gui.AlwaysOnTop and tostring(gui.Face) == "Enum.NormalId.Front",
	"emissive front only"
)
assert(
	math.abs(gui.CanvasSize.X / gui.CanvasSize.Y - 16 / 9) < tol
		and math.abs(canvas.Size.Y.Scale * screen.Size.Y - Reel.height / scale) < tol,
	"native aspect"
)
press()
assert(not gui.Enabled, "dark while retracting")
step(0.5)
check(middle)
press()
assert(
	gui.Enabled
		and canvas.AnchorPoint.Y == 1
		and math.abs(canvas.Size.Y.Scale * screen.Size.Y - Reel.height / scale) < tol,
	"crop follows rail"
)
press()
step(1)
check(Reel.leader)
assert(render.idle() and not gui.Enabled, "fully parked")
client:clean()
owner:clean()
assert(stroke.idle() and size.idle() and active.idle() and connection.idle(), "stream connections released")
print("PASS powered OLED, winding, guide alignment, crop, reversals, stream-in and park")
