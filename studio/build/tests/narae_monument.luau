--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/narae_monument.luau kit studio/build/NaraeMonument.luau
-- Use the real entry point and Kit. Stand in for Studio's services and the imported geometry.
local kitSrc, source = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit = Mock.kit(kitSrc)
local env = Mock.load("return {v=Vector3.new,cf=CFrame.new,rgb=Color3.fromRGB,e=Enum}", "types", {})
local v, cf, rgb, e = env.v, env.cf, env.rgb, env.e

local function make(parent: any, class: string, name: string?): any
	local o = Mock.new(class)
	o.Name = name or class
	o.Parent = parent
	return o
end
local run = make(Mock.game, "RunService")
local edit = true
run.IsStudio = function()
	return true
end
run.IsEdit = function()
	return edit
end
local assets = make(Mock.game, "AssetService")
local dalbit = make(Mock.workspace, "Folder", Kit.WorldRoots.Dalbit)
local building = make(dalbit, "Model", "Building")
local monument = Mock.load(source, "NaraeMonument", { Kit = Kit })
local function content(id: string?): any
	if id == nil then
		return { SourceType = e.ContentSourceType.None }
	end
	return { Uri = "rbxassetid://" .. id, SourceType = e.ContentSourceType.Uri }
end

local function fixture()
	local wrapper = Mock.new("Model")
	local model = make(wrapper, "Model", "SeatedMonument")
	local meshes: { [string]: any } = {}
	for name, specs in monument.nodes do
		local node = make(model, "Model", name)
		for _, spec in specs do
			local part = make(node, "MeshPart", spec.name)
			meshes[spec.name] = part
			part.MeshId = content(spec.id).Uri
			part.TextureID = ""
			part.Color = rgb(163, 162, 165)
			part.Material = e.Material.Plastic
			part.Transparency, part.Reflectance = 0, 0
			part.CastShadow = true
			part.CollisionFidelity = e.CollisionFidelity.Default
			local sa = make(part, "SurfaceAppearance")
			sa.Color = rgb(255, 255, 255)
			sa.ColorMapContent = content(spec.maps.color)
			sa.NormalMapContent = content(spec.maps.normal)
			sa.MetalnessMapContent = content(spec.maps.metalness)
			sa.RoughnessMapContent = content(spec.maps.roughness)
			sa.EmissiveMaskContent = { SourceType = e.ContentSourceType.Uri, Uri = "" }
		end
	end
	-- Source positions and bounds measured on the imported Model, before scaling.
	meshes.Phone.Position = v(0, 2.42725, -0.291999817)
	meshes.Head.Position = v(-0.0420713052, 3.36172, 0.392300606)
	local scale, pivot = 1, cf()
	model.GetPivot = function()
		return pivot
	end
	model.GetScale = function()
		return scale
	end
	model.ScaleTo = function(_, s: number)
		scale = s
	end
	model.PivotTo = function(_, base: CFrame)
		pivot = base
		for _, p in { meshes.Phone, meshes.Head } do
			p.Position = base * (p.Position * scale)
		end
	end
	model.GetBoundingBox = function()
		local size = v(2.59999943, 3.74983883, 4.08000183) * scale
		return pivot * cf(0, size.Y / 2, 0), size
	end
	return wrapper, model, meshes
end

local calls = 0
local load = function(): any
	error("asset unavailable")
end
assets.LoadAssetAsync = function()
	calls += 1
	return load()
end
local function refuse(reason: string)
	local ok, err = pcall(monument.restore)
	assert(not ok and string.find(tostring(err), reason, 1, true), tostring(err))
	assert(
		#dalbit:GetChildren() == 1 and building.Parent == dalbit and #building:GetChildren() == 0,
		"refusal changed the place"
	)
end

edit = false
refuse("Studio Edit")
edit = true
local duplicate = make(Mock.workspace, "Model", dalbit.Name)
refuse("Ambiguous")
duplicate:Destroy()
assert(calls == 0, "loaded before preflight")
refuse("asset unavailable")

local function invalid(reason: string, alter: (any, any, { [string]: any }) -> ())
	load = function()
		local wrapper, model, meshes = fixture()
		alter(wrapper, model, meshes)
		return wrapper
	end
	refuse(reason)
end
invalid("Unexpected sculpture", function(wrapper)
	make(wrapper, "PackageLink")
end)
invalid("Unexpected node", function(_, _, meshes)
	meshes.Seat2.Parent = meshes.Phone.Parent
end)
invalid("Unexpected children", function(_, _, meshes)
	make(meshes.Hair:GetChildren()[1], "Script")
end)
invalid("Unexpected mesh", function(_, _, meshes)
	meshes.Seat.MeshId = meshes.Seat2.MeshId
end)
invalid("Unexpected maps", function(_, _, meshes)
	meshes.Phone:GetChildren()[1].MetalnessMapContent = content(nil)
end)
invalid("Unexpected maps", function(_, _, meshes)
	meshes.Head:GetChildren()[1].NormalMapContent = content("1")
end)
invalid("Unexpected maps", function(_, _, meshes)
	meshes.Hair:GetChildren()[1].EmissiveMaskContent = { SourceType = e.ContentSourceType.Object }
end)
invalid("Unexpected sculpture bounds", function(_, model)
	model.GetBoundingBox = function()
		return cf(), v()
	end
end)
invalid("Unexpected sculpture orientation", function(_, _, meshes)
	meshes.Phone.Position *= -1
end)
invalid("Studio Edit", function()
	edit = false
end)
edit = true
local replaced = make(nil, "Folder", dalbit.Name)
invalid("root changed", function()
	dalbit.Parent = nil
	replaced.Parent = Mock.workspace
end)
assert(#replaced:GetChildren() == 0, "installed into a replacement root")
replaced:Destroy()
dalbit.Parent = Mock.workspace

local function existing()
	local ok, err = pcall(monument.restore)
	assert(not ok and string.find(tostring(err), "already exists", 1, true), tostring(err))
	assert(#dalbit:GetChildren() == 2, "installed duplicate")
end
local rival = make(nil, "Model", "NaraeMonument")
load = function()
	rival.Parent = dalbit
	return fixture()
end
existing()
assert(rival.Parent == dalbit, "replaced competing install")
rival:Destroy()

local wrapper, model, meshes = fixture()
load = function()
	return wrapper
end
local root = monument.restore()
assert(
	root.Name == rival.Name and root.Parent == dalbit and root.ModelStreamingMode == e.ModelStreamingMode.Atomic,
	"wrong root"
)
assert(model.Parent == root and #model:GetDescendants() == 20 and #wrapper:GetChildren() == 0, "imported hierarchy")
local before = calls
existing()
assert(calls == before and root.Parent == dalbit, "repeat restore loaded or replaced the monument")

local function near(a: Vector3, b: Vector3)
	assert((a - b).Magnitude <= Kit.Detail.JOINT_TOL, "wrong world placement")
end
-- Independent Edit measurements of the installed scene.
near(root.WorldPivot.Position, v(1446.34875, Kit.DataCentre.MachineY, -148.895142))
near(meshes.Phone.Position, v(1445.87585, 112.090836, -149.745834))
local lights = root:FindFirstChild("Lights")
near(lights:FindFirstChild("Glass").Position, v(1447.145874, 113.303612, -149.056961))
near(lights:FindFirstChild("HandFill").Position, v(1444.641968, 111.733330, -150.730347))
local fill = lights:FindFirstChild("Fill"):FindFirstChild("SpotLight")
local hand = lights:FindFirstChild("HandFill"):FindFirstChild("HandFill")
assert(
	fill.Brightness == 1.5 and fill.Angle == 20 and fill.Range == 12.25 and fill.Color == Kit.LightColorLed,
	"phone fill"
)
assert(hand.Brightness == 1.05 and hand.Range == 4.6 and not hand.Shadows, "hand fill")
local colliders: { [string]: boolean } = { Head = true, Hair = true, Upper = true, Lower = true, Seat2 = true }
local counts: { [string]: number } = {}
for _, o in root:GetDescendants() do
	counts[o.ClassName] = (counts[o.ClassName] or 0) + 1
	if o:IsA("MeshPart") or o:IsA("Part") then
		local mesh, box = o:IsA("MeshPart"), o.Name == "PlinthCollision"
		assert(o.Anchored and o.CanTouch == false, "moving or touchable " .. o.Name)
		assert(o.CanCollide == (box or (mesh and colliders[o.Name] == true)), "collision on " .. o.Name)
		assert(o.CanQuery == (mesh or box), "query on " .. o.Name)
	elseif o:IsA("SurfaceLight") then
		assert(
			o.Color == Kit.LightColor and o.Face == e.NormalId.Bottom and o.Parent.Color == rgb(96, 80, 62),
			"plinth reveal"
		)
	end
end
assert(counts.MeshPart == 7 and counts.Part == 11 and counts.SurfaceAppearance == counts.MeshPart, "parts")
assert(counts.SpotLight == 5 and counts.PointLight == 1 and counts.SurfaceLight == 4, "lights")
print("ALL PASS")
