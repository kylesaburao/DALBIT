--!strict
-- Explicit recovery of the standalone monument beside Building. In the Studio Edit Command Bar run
-- require(game.ServerStorage.DalbitBuild:Clone().NaraeMonument).restore()
-- Returns the installed Model. Requires access to the original asset. A load failure or a
-- changed import leaves the place untouched. Retry by running the command again.
local Kit = require("./Kit")
local AssetService = game:GetService("AssetService")
-- IsEdit is available to the Command Bar, outside the runtime API definitions.
local RunService = game:GetService("RunService") :: RunService & { IsEdit: (RunService) -> boolean }

local ROOT = "NaraeMonument"
local MODEL = "Model"
local SCULPTURE = "SeatedMonument"
local PHONE = "Phone"
local HEAD = "Head"
local ASSET_ID = 108642576258668

-- The imported Seat is the plinth. Seat2 is the rocker.
local CLOTH = table.freeze({ color = "117182564223794", normal = "102929652683548" })
local STONE = table.freeze({ color = "93952022742937", normal = "87277942545154" })
type Maps = { color: string, normal: string, roughness: string?, metalness: string? }
type Mesh = { name: string, id: string, maps: Maps, collide: boolean }
local function mesh(name: string, id: string, maps: Maps, collide: boolean): Mesh
	return table.freeze({ name = name, id = id, maps = maps, collide = collide })
end
local NODES: { [string]: { Mesh } } = table.freeze({
	Upper_Node = table.freeze({ mesh("Upper", "102369012308763", CLOTH, true) }),
	Lower_Node = table.freeze({ mesh("Lower", "101613911030917", CLOTH, true) }),
	Hair_Node = table.freeze({ mesh("Hair", "130632090755828", CLOTH, true) }),
	Head_Node = table.freeze({ mesh(HEAD, "93496213384600", STONE, true) }),
	Seat_Node = table.freeze({
		mesh("Seat", "128621311037805", table.freeze({ color = "81158079056746", normal = STONE.normal }), false),
		mesh("Seat2", "125776609989399", STONE, true),
	}),
	Phone_Node = table.freeze({
		mesh(
			PHONE,
			"111256155960830",
			table.freeze({
				color = "78995807152417",
				normal = "116816137586750",
				roughness = "135918670981463",
				metalness = "72877191212554",
			}),
			false
		),
	}),
})

-- The upper grid is in metres about the GUST axis, with height above the machine floor.
local UNIT = Kit.DataCentre.MetresPerStud
local TURN = Kit.yaw(Kit.GroundHall.yaw)
local GRID = CFrame.new(Kit.Building.siteX, Kit.DataCentre.MachineY, -Kit.Building.siteY) * TURN
local function world(u: number, v: number, h: number): Vector3
	return GRID * (Vector3.new(u, h, -v) / UNIT)
end
-- The imported model's +X points along +V and +Z along +U. The figure faces -U.
local BASE = CFrame.new(world(19.65, -15.65, 0)) * TURN * CFrame.Angles(0, math.pi / 2, 0)
local PLINTH = Vector3.new(2.6, 0.4, 4.08)
local BOUNDS = Vector3.new(PLINTH.X, 3.74984, PLINTH.Z)
local URI = "rbxassetid://"
local function matches(content: Content, id: string?): boolean
	if id == nil then
		return content.SourceType == Enum.ContentSourceType.None
			or (content.SourceType == Enum.ContentSourceType.Uri and content.Uri == "")
	end
	return content.SourceType == Enum.ContentSourceType.Uri and content.Uri == URI .. id
end

local function checkMesh(node: Model, spec: Mesh): MeshPart
	local part = node:FindFirstChild(spec.name)
	assert(part and part:IsA("MeshPart") and part.MeshId == URI .. spec.id, "Unexpected mesh " .. spec.name)
	assert(
		part.TextureID == ""
			and part.Color == Color3.fromRGB(163, 162, 165)
			and part.Material == Enum.Material.Plastic
			and part.Transparency == 0
			and part.Reflectance == 0
			and part.CastShadow
			and part.CollisionFidelity == Enum.CollisionFidelity.Default,
		"Unexpected finish or collision on " .. spec.name
	)
	local children = part:GetChildren()
	local sa = children[1]
	assert(
		#children == 1 and sa:IsA("SurfaceAppearance") and sa.Name == sa.ClassName and #sa:GetChildren() == 0,
		"Unexpected children on " .. spec.name
	)
	local maps = spec.maps
	assert(
		sa.Color == Color3.new(1, 1, 1)
			and matches(sa.ColorMapContent, maps.color)
			and matches(sa.NormalMapContent, maps.normal)
			and matches(sa.RoughnessMapContent, maps.roughness)
			and matches(sa.MetalnessMapContent, maps.metalness)
			and matches(sa.EmissiveMaskContent, nil),
		"Unexpected maps on " .. spec.name
	)
	return part
end

local function placeSculpture(wrapper: Instance, root: Model): Vector3
	assert(wrapper.ClassName == MODEL and wrapper.Name == MODEL, "Unexpected asset wrapper")
	local children = wrapper:GetChildren()
	local sculpture = children[1]
	assert(
		#children == 1 and sculpture:IsA("Model") and sculpture.ClassName == MODEL and sculpture.Name == SCULPTURE,
		"Unexpected sculpture"
	)
	assert(sculpture:GetScale() == 1 and sculpture:GetPivot() == CFrame.new(), "Unexpected import frame")
	local meshes: { [string]: MeshPart } = {}
	local count = 0
	for name, specs in NODES do
		local node = sculpture:FindFirstChild(name)
		assert(
			node and node:IsA("Model") and node.ClassName == MODEL and #node:GetChildren() == #specs,
			"Unexpected node " .. name
		)
		count += 1
		for _, spec in specs do
			local part = checkMesh(node, spec)
			part.Anchored = true
			part.CanCollide = spec.collide
			part.CanTouch = false
			part.CanQuery = true
			meshes[spec.name] = part
		end
	end
	assert(#sculpture:GetChildren() == count, "Unexpected sculpture children")
	sculpture:ScaleTo(1 / UNIT)
	sculpture:PivotTo(BASE)
	local frame, size = sculpture:GetBoundingBox()
	local tolerance = Kit.Detail.JOINT_TOL
	assert(
		(size - BOUNDS / UNIT).Magnitude <= tolerance
			and math.abs(frame.Position.Y - size.Y / 2 - BASE.Position.Y) <= tolerance,
		"Unexpected sculpture bounds"
	)
	-- Independent upper-grid measurements distinguish the import from a reversed model.
	local phone = meshes[PHONE].Position
	assert(
		(phone - world(19.358, -15.65, 2.42725)).Magnitude <= tolerance
			and (meshes[HEAD].Position - world(20.04229, -15.69209, 3.36172)).Magnitude <= tolerance,
		"Unexpected sculpture orientation"
	)
	sculpture.Parent = root
	return phone
end

local function part(name: string, frame: CFrame, size: Vector3, collide: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CastShadow = false
	p.CanCollide = collide
	p.CanTouch = false
	p.CanQuery = collide
	p.CFrame = frame
	p.Size = size
	return p
end

local function accents(lights: Folder, phone: Vector3)
	local width = 0.08 -- invisible light carriers in studs
	local function carrier(name: string, frame: CFrame): Part
		local p = part(name, frame, Vector3.new(width, width, width), false)
		p.Transparency = 1
		p.Parent = lights
		return p
	end
	local function spot(
		name: string,
		from: Vector3,
		to: Vector3,
		brightness: number,
		angle: number,
		shadows: boolean,
		color: Color3,
		range: number?
	)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Front
		light.Range = range or (from - to).Magnitude * 1.7
		light.Angle = angle
		light.Brightness = brightness
		light.Shadows = shadows
		light.Color = color
		light.Parent = carrier(name, CFrame.lookAt(from, to))
	end
	local white = Kit.LightColorLed
	spot("Key", world(18.35, -17.35, 5), world(20.04, -15.69, 3.36), 0.47, 48, true, Color3.fromRGB(247, 238, 224))
	spot("Fill", world(16.7, -15.65, 2.8), phone - Vector3.yAxis * 0.08, 1.5, 20, false, white, 12.25)
	spot("Rear", world(21.9, -15.2, 5), world(20.15, -15.65, 2.3), 0.48, 40, true, white)
	spot("Lower", world(16.65, -16.75, 2.35), world(18.87, -15.65, 0.96), 0.25, 50, false, white, 14)
	-- Aim the reflection relative to the phone, with offsets in world studs.
	local target = phone + Vector3.new(0.325, 0.743, 0.585).Unit * 0.04
	spot("Glass", target + Vector3.new(0.68, 0.64, 0.36).Unit * 1.85, target, 0.48, 43, false, white, 3.65)
	local point = Instance.new("PointLight")
	point.Name = "HandFill"
	point.Brightness = 1.05
	point.Color = Color3.fromRGB(238, 236, 229)
	point.Range = 4.6
	point.Shadows = false
	point.Parent = carrier(point.Name, CFrame.new(world(18.92, -15.83, 2.32)))
end

local function reveal(lights: Folder)
	local folder = Kit.folder(lights, "PlinthReveal")
	local lip, thickness, y = 0.012, 0.016, 0.035
	local width, depth = PLINTH.X - 2 * lip, PLINTH.Z - 2 * lip
	local footWidth, footDepth = 2.44, 3.92
	local glow = Kit.Palette.Glow
	local function channel(c: number): number
		return math.round(c * 255 * 0.75)
	end
	local color = Color3.fromRGB(channel(glow[2].R), channel(glow[2].G), channel(glow[2].B))
	local function line(name: string, x: number, z: number, w: number, d: number)
		local p = part(name, BASE * CFrame.new(Vector3.new(x, y, z) / UNIT), Vector3.new(w, thickness, d) / UNIT, false)
		p.Material = glow[1]
		p.Color = color
		local wash = Instance.new("SurfaceLight")
		wash.Name = "FloorWash"
		wash.Color = Kit.LightColor
		wash.Brightness = 0.38
		wash.Face = Enum.NormalId.Bottom
		wash.Range = 1
		wash.Angle = 145
		wash.Shadows = false
		wash.Parent = p
		p.Parent = folder
	end
	for _, sign in { -1, 1 } do
		line(if sign == 1 then "North" else "South", sign * (width + footWidth) / 4, 0, (width - footWidth) / 2, depth)
		line(
			if sign == 1 then "Rear" else "Front",
			0,
			sign * (depth + footDepth) / 4,
			footWidth,
			(depth - footDepth) / 2
		)
	end
end

local function destination(): Instance
	assert(RunService:IsStudio() and RunService:IsEdit(), "Restore requires Studio Edit mode")
	local target: Instance? = nil
	for _, child in workspace:GetChildren() do
		if child.Name == Kit.WorldRoots.Dalbit then
			assert(
				target == nil and (child:IsA("Folder") or child.ClassName == MODEL),
				"Ambiguous or invalid Dalbit root"
			)
			target = child
		end
	end
	assert(target ~= nil, "Missing Dalbit root")
	assert(target:FindFirstChild(ROOT) == nil, ROOT .. " already exists")
	return target
end

local function restore(): Model
	local target = destination()
	local ok, wrapper = pcall(function()
		return AssetService:LoadAssetAsync(ASSET_ID)
	end)
	assert(ok, "Monument asset load failed: " .. tostring(wrapper))
	assert(wrapper.Parent == nil, "Expected a detached asset")
	local root = Instance.new("Model")
	local built, reason = pcall(function()
		root.Name = ROOT
		root.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		root.WorldPivot = BASE
		local phone = placeSculpture(wrapper, root)
		local size = PLINTH / UNIT
		local box = part("PlinthCollision", BASE * CFrame.new(0, size.Y / 2, 0), size, true)
		box.Transparency = 1
		box.Parent = root
		local lights = Kit.folder(root, "Lights")
		accents(lights, phone)
		reveal(lights)
		-- The load yielded. Recheck mode, identity and absence immediately before installation.
		assert(destination() == target, "Dalbit root changed during restore")
		root.Parent = target
	end)
	wrapper:Destroy()
	if not built then
		root:Destroy()
		error(reason)
	end
	return root
end

return table.freeze({ restore = restore, nodes = NODES })
