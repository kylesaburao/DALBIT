--!strict
-- One nearby, unobstructed vanity or dressing glass per client. A reflected
-- camera crop shows the local avatar and a bounded sample of actual fittings
-- visible from the dry side. Never clone a whole room, character or other
-- player's avatar. The viewport, render connection and replicas die together.
local RunService = game:GetService("RunService")
local Fusion = require("../Packages/Fusion")
local Kit = require("./Kit")
local Names = require("./Residence93Names")
local Rules = require("./ResidenceMediaRules")
local Scope = require("./Scope")
local SayOnce = require("./SayOnce")

local RANGE = 2 * Kit.Plan.AVATAR_H -- within two body lengths of the glass
local DEPTH = RANGE
local FRONT = Enum.NormalId.Front
local PIXELS = 72 -- mirror pixels per stud, before the off-axis crop
local HEAD = Kit.Food.Hand.Head
local HUMANOID = "Humanoid"
local NAME = table.freeze({ GUI = "Reflection", Body = "Dressing", Room = "Room" })
local Mirror = {}

type Copies = { [BasePart]: BasePart }
type Scenery = { [BasePart]: { proxy: BasePart, source: CFrame } }
type Glass = { part: BasePart, frame: CFrame, root: Instance, rays: RaycastParams }
type Scene = { glass: Glass, avatar: Model, scope: Scope.Scope }
export type Controller = {
	add: (BasePart) -> (),
	remove: (BasePart) -> (),
	update: (Model?, Camera?) -> (),
}

local function reflect(p: Vector3): Vector3
	return Vector3.new(Rules.reflect(p.X, p.Y, p.Z))
end

-- The extra reversal about each part's own X keeps the basis right-handed.
-- Asymmetric mesh details and lettering retain their original handedness.
local function pose(frame: CFrame, source: CFrame): CFrame
	local cf = frame:ToObjectSpace(source)
	return CFrame.fromMatrix(reflect(cf.Position), -reflect(cf.RightVector), reflect(cf.UpVector))
end

local function exposed(g: Glass, point: Vector3): boolean
	local toward = g.frame.Position - point
	if toward:Dot(g.frame.LookVector) >= 0 then
		return false
	end
	local hit = workspace:Raycast(point, toward, g.rays)
	return hit == nil or hit.Instance == g.part
end

local function candidate(g: Glass, head: Vector3, camera: Camera): number?
	local dist = (head - g.frame.Position).Magnitude
	if dist > RANGE then
		return nil
	end
	local _, onScreen = camera:WorldToViewportPoint(g.frame.Position)
	local eye = g.frame:PointToObjectSpace(camera.CFrame.Position)
	local size = g.part.Size
	if not onScreen or Rules.projection(size.X, size.Y, eye.X, eye.Y, -eye.Z) == nil then
		return nil
	end
	return if exposed(g, head) and exposed(g, camera.CFrame.Position) then dist else nil
end

-- Keep the actual CSG surface. Strip interaction state while still
-- unparented so a reflected fitting cannot register as a live control.
local function fitting(part: BasePart): BasePart?
	if part:IsA("Part") then
		local proxy = Instance.new("Part")
		proxy.Shape = part.Shape
		proxy.Material = part.Material
		proxy.Color = part.Color
		proxy.Size = part.Size
		return proxy
	elseif part:IsA("UnionOperation") and part.Archivable then
		local proxy = part:Clone()
		proxy:ClearAllChildren()
		for _, tag in proxy:GetTags() do
			proxy:RemoveTag(tag)
		end
		for key in proxy:GetAttributes() do
			proxy:SetAttribute(key, nil)
		end
		return proxy
	end
	return nil
end

local function inFront(g: Glass, part: BasePart): boolean
	return (part.Position - g.frame.Position):Dot(g.frame.LookVector) > 0
end

-- Only anchored, opaque residence parts in front of the dry face can be
-- scenery. A wall or return between the mirror and the fitting excludes it.
local function sample(g: Glass, parent: Instance): Scenery
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = { g.root }
	overlap.MaxParts = Rules.RoomParts * 4 -- leave room for hidden and edge-on fittings
	local centre = g.frame * CFrame.new(0, 0, -DEPTH / 2)
	local nearby = workspace:GetPartBoundsInBox(centre, Vector3.new(2 * DEPTH, DEPTH, DEPTH), overlap)
	local origin = g.frame.Position + g.frame.LookVector * g.part.Size.Z
	local copies: Scenery = {}
	local count = 0
	-- Prefer the room envelope and larger furniture before the small fittings.
	table.sort(nearby, function(a, b)
		return a.Size.Magnitude > b.Size.Magnitude
	end)
	for _, part in nearby do
		if count >= Rules.RoomParts then
			break
		end
		if part == g.part or not part.Anchored or part.Transparency > 0 or not inFront(g, part) then
			continue
		end
		-- Query the centre of a union directly. Its collision hull need
		-- not coincide with the visible surface of a rounded cushion.
		local point = if part:IsA("Part") then part:GetClosestPointOnSurface(centre.Position) else part.Position
		local ray = point - origin
		if ray:Dot(g.frame.LookVector) <= 0 or ray.Magnitude > DEPTH then
			continue
		end
		local hit = workspace:Raycast(origin, ray, g.rays)
		if hit ~= nil and hit.Instance ~= part then
			continue
		end
		local proxy = fitting(part)
		if proxy == nil then
			continue
		end
		local source = part.CFrame
		proxy.Anchored = true
		proxy.CFrame = pose(g.frame, source)
		proxy.Parent = parent
		copies[part] = { proxy = proxy, source = source }
		count += 1
	end
	return copies
end

-- The mirror frame is fixed for this mount. Moving the eye changes the
-- crop, while only a change to a fitting's own frame changes its pose.
local function updateScenery(g: Glass, scenery: Scenery)
	for part, copy in scenery do
		if not part:IsDescendantOf(g.root) or not inFront(g, part) then
			scenery[part] = nil
			copy.proxy:Destroy()
			continue
		end
		local source = part.CFrame
		if source ~= copy.source then
			copy.proxy.CFrame = pose(g.frame, source)
			copy.source = source
		end
	end
end

-- Use individual body mesh and accessory handles. No gameplay descendants,
-- scripts, attachments, sounds, tools, prompts or interaction tags enter the
-- viewport. First-person LocalTransparencyModifier must not hide the face.
local function replica(part: BasePart): BasePart
	local proxy: BasePart = if part.Archivable then part:Clone() else Instance.new("Part")
	if not part.Archivable then
		proxy.Name = part.Name
		proxy.Size = part.Size
		proxy.Color = part.Color
		proxy.Transparency = part.Transparency
	end
	for _, tag in proxy:GetTags() do
		proxy:RemoveTag(tag)
	end
	for _, child in proxy:GetChildren() do
		if child:IsA("DataModelMesh") or child:IsA("Decal") or child:IsA("SurfaceAppearance") then
			child:ClearAllChildren()
		else
			child:Destroy()
		end
	end
	proxy.Anchored = true
	proxy.LocalTransparencyModifier = 0
	return proxy
end

local function dressed(avatar: Model, frame: CFrame, parent: Instance): Copies
	local body = Instance.new("Model")
	body.Name = NAME.Body
	local copies: Copies = {}
	local count = 0
	local function add(part: BasePart)
		if part.Transparency < 1 and count < Rules.BodyParts then
			local proxy = replica(part)
			proxy.CFrame = pose(frame, part.CFrame)
			proxy.Parent = body
			copies[part] = proxy
			count += 1
		end
	end
	-- Body before accessories, even when the accessory array fills the budget.
	local human = avatar:FindFirstChildOfClass(HUMANOID) :: Humanoid?
	if human ~= nil then
		local poseRig = Instance.new("Humanoid")
		poseRig.RigType = human.RigType
		poseRig.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		poseRig.RequiresNeck = false
		poseRig.Parent = body
	end
	for _, child in avatar:GetChildren() do
		if child:IsA("BasePart") then
			add(child)
		elseif
			child.Archivable and (child:IsA("Clothing") or child:IsA("ShirtGraphic") or child:IsA("CharacterMesh"))
		then
			local garment: Instance = child:Clone()
			garment:ClearAllChildren()
			garment.Parent = body
		end
	end
	for _, accessory in avatar:GetChildren() do
		if accessory:IsA("Accessory") then
			for _, handle in accessory:GetChildren() do
				if handle:IsA("BasePart") then
					add(handle)
				end
			end
		end
	end
	body.Parent = parent
	return copies
end

local function lens(g: Glass, camera: Camera, view: ViewportFrame, eye: Vector3): boolean
	local size = g.part.Size
	local fov, x, y, width, height = Rules.projection(size.X, size.Y, eye.X, eye.Y, -eye.Z)
	if fov == nil then
		return false
	end
	camera.FieldOfView = fov
	camera.CFrame = CFrame.fromMatrix(eye, -Vector3.xAxis, Vector3.yAxis)
	view.Size = UDim2.fromScale(width, height)
	view.Position = UDim2.fromScale(x, y)
	return true
end

local function mount(g: Glass, avatar: Model): Scene
	local scope = Scope.new()
	local life = Fusion.scoped(Fusion)
	scope:add(function()
		Fusion.doCleanup(life)
	end)
	local gui = life:New("SurfaceGui")({
		Name = NAME.GUI,
		Adornee = g.part,
		Face = FRONT,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = PIXELS,
		AlwaysOnTop = false,
		ClipsDescendants = true,
		LightInfluence = 0,
		Parent = g.part,
	}) :: SurfaceGui
	local camera = life:New("Camera")({}) :: Camera
	local view = life:New("ViewportFrame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		CurrentCamera = camera,
		BackgroundColor3 = g.part.Color,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Ambient = Kit.SkyArt.Deep,
		LightColor = Kit.SkyArt.MoonNight,
		LightDirection = Vector3.new(-1, -1, 1),
		Parent = gui,
	}) :: ViewportFrame
	camera.Parent = view
	local world = life:New("WorldModel")({ Name = NAME.Room, Parent = view }) :: WorldModel
	local scenery = sample(g, world)
	local copies = dressed(avatar, g.frame, world)
	scope:add(RunService.RenderStepped:Connect(function()
		local current = workspace.CurrentCamera
		if current == nil then
			gui.Enabled = false
			return
		end
		gui.Enabled = lens(g, camera, view, g.frame:PointToObjectSpace(current.CFrame.Position))
		if gui.Enabled then
			for part, proxy in copies do
				proxy.CFrame = pose(g.frame, part.CFrame)
			end
			updateScenery(g, scenery)
		end
	end))
	return { glass = g, avatar = avatar, scope = scope }
end

function Mirror.new(owner: Scope.Scope): Controller
	local mirrors: { [BasePart]: Glass } = {}
	local scene: Scene? = nil
	local say = SayOnce.new(warn)
	local function clear()
		if scene ~= nil then
			scene.scope:clean()
			scene = nil
		end
	end
	owner:add(clear)
	local function add(part: BasePart)
		local root = part:FindFirstAncestor(Kit.Residence.Root)
		if root == nil or part:GetAttribute(Names.Attr.Face) ~= FRONT.Name then
			say(NAME.GUI, "ResidenceMediaMirror: missing residence root or unsupported glass face")
			return
		end
		local rays = RaycastParams.new()
		rays.FilterType = Enum.RaycastFilterType.Include
		rays.FilterDescendantsInstances = { root }
		mirrors[part] =
			{ part = part, frame = part.CFrame * CFrame.new(0, 0, -part.Size.Z / 2), root = root, rays = rays }
	end
	local function remove(part: BasePart)
		if scene ~= nil and scene.glass.part == part then
			clear()
		end
		mirrors[part] = nil
	end
	local function update(avatar: Model?, camera: Camera?)
		local head = if avatar ~= nil then avatar:FindFirstChild(HEAD) else nil
		if avatar == nil or camera == nil or head == nil or not head:IsA("BasePart") then
			clear()
			return
		end
		local chosen: Glass? = nil
		local nearest = math.huge
		for _, g in mirrors do
			local distance = candidate(g, head.Position, camera)
			if distance ~= nil and distance < nearest then
				chosen, nearest = g, distance
			end
		end
		if scene ~= nil and (scene.glass ~= chosen or scene.avatar ~= avatar) then
			clear()
		end
		if scene == nil and chosen ~= nil then
			local mounted = mount(chosen, avatar)
			scene = mounted
			mounted.scope:add(avatar.ChildAdded:Connect(clear))
			mounted.scope:add(avatar.ChildRemoved:Connect(clear))
		end
	end
	return { add = add, remove = remove, update = update }
end

return table.freeze(Mirror)
