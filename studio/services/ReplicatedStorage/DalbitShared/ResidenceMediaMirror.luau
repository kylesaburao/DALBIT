--!strict
-- One nearby, unobstructed vanity or full-length glass per client. A reflected
-- camera crop shows the local avatar and a bounded sample of actual fittings
-- visible from the dry side. Only the local rig enters the viewport, with
-- clothing and joints intact. Its connections and replicas die together.
local RunService = game:GetService("RunService")
local Fusion = require("../Packages/Fusion")
local Roblox = require("../DalbitPlayer/PlayerNames").Roblox
local Kit = require("./Kit")
local Names = require("./Residence93Names")
local Rules = require("./ResidenceMediaRules")
local Scope = require("./Scope")
local SayOnce = require("./SayOnce")

local RANGE = 2 * Kit.Plan.AVATAR_H -- within two body lengths of the glass
local DEPTH = RANGE
local GRID = 3 -- sample the centre of each third of the pane in both directions
local FRONT = Enum.NormalId.Front
local PIXELS = 72 -- mirror pixels per stud, before the off-axis crop
local MAX_SCALE = 3 -- bound each render axis to a pane and one pane of overscan per side
local HEAD = Kit.Food.Hand.Head
local NAME = table.freeze({ GUI = "Reflection", Body = "Dressing", Room = "Room" })
local LEFT, RIGHT = "Left", "Right"
local ENGINE_PREFIX = "RBX"
local PROP = table.freeze({ Transparency = "Transparency", Enabled = "Enabled" })
local Mirror = {}

type Joint = Motor6D | AnimationConstraint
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

local function exposed(g: Glass, point: Vector3, target: Vector3): boolean
	local toward = target - point
	if toward:Dot(g.frame.LookVector) >= 0 then
		return false
	end
	local hit = workspace:Raycast(point, toward, g.rays)
	return hit == nil or hit.Instance == g.part
end

-- At close range the camera can see just the upper portion of a tall
-- mirror. Try the point nearest the player's aim if the centre is out of
-- view. Both the head and the camera must see the same point on the pane.
local function visiblePoint(g: Glass, camera: Camera, eye: Vector3): Vector3?
	local _, onScreen = camera:WorldToViewportPoint(g.frame.Position)
	if onScreen then
		return g.frame.Position
	end
	local direction = g.frame:VectorToObjectSpace(camera.CFrame.LookVector)
	if direction.Z <= 0 then
		return nil
	end
	local at = eye - direction * (eye.Z / direction.Z)
	local half = g.part.Size / 2
	local point = g.frame * Vector3.new(math.clamp(at.X, -half.X, half.X), math.clamp(at.Y, -half.Y, half.Y), 0)
	local _, visible = camera:WorldToViewportPoint(point)
	return if visible then point else nil
end

local function candidate(g: Glass, head: Vector3, camera: Camera): number?
	local dist = (head - g.frame.Position).Magnitude
	if dist > RANGE then
		return nil
	end
	local eye = g.frame:PointToObjectSpace(camera.CFrame.Position)
	local size = g.part.Size
	if Rules.projection(size.X, size.Y, eye.X, eye.Y, -eye.Z) == nil then
		return nil
	end
	local target = visiblePoint(g, camera, eye)
	return if target ~= nil
			and exposed(g, head, target)
			and exposed(g, camera.CFrame.Position, target)
		then dist
		else nil
end

-- Engine attributes such as avatar refinement data are readable on a clone
-- but only CoreScripts may change them. Remove gameplay state before parenting.
local function strip(item: Instance)
	for _, tag in item:GetTags() do
		item:RemoveTag(tag)
	end
	for key in item:GetAttributes() do
		if string.sub(key, 1, #ENGINE_PREFIX) ~= ENGINE_PREFIX then
			item:SetAttribute(key, nil)
		end
	end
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
		strip(proxy)
		return proxy
	end
	return nil
end

local function inFront(g: Glass, part: BasePart): boolean
	return (part.Position - g.frame.Position):Dot(g.frame.LookVector) > 0
end

local function eligible(g: Glass, part: BasePart): boolean
	return part ~= g.part and part.Anchored and part.Transparency == 0 and inFront(g, part)
end

-- Trace the reflected view first. A capped broad-phase query can fill up
-- with the vanity's small fittings before reaching the wall behind the
-- viewer. Only the first surface hit by each dry-side ray can contribute.
local function throughPane(g: Glass, eye: Vector3, add: (BasePart) -> ())
	local virtual = g.frame * reflect(eye)
	local size = g.part.Size
	local offset = g.frame.LookVector * Kit.Detail.JOINT_TOL
	for i = 1, GRID do
		for j = 1, GRID do
			local x = ((i - 0.5) / GRID - 0.5) * size.X
			local y = ((j - 0.5) / GRID - 0.5) * size.Y
			local point = g.frame * Vector3.new(x, y, 0)
			local hit = workspace:Raycast(point + offset, (point - virtual).Unit * DEPTH, g.rays)
			if hit ~= nil and eligible(g, hit.Instance) then
				add(hit.Instance)
			end
		end
	end
end

-- Fill the remaining places with nearby visible fittings for parallax.
local function sample(g: Glass, parent: Instance, eye: Vector3): Scenery
	local copies: Scenery = {}
	local count = 0
	local function add(part: BasePart)
		if copies[part] ~= nil or count >= Rules.RoomParts then
			return
		end
		local proxy = fitting(part)
		if proxy == nil then
			return
		end
		local source = part.CFrame
		proxy.Anchored = true
		proxy.CFrame = pose(g.frame, source)
		proxy.Parent = parent
		copies[part] = { proxy = proxy, source = source }
		count += 1
	end
	throughPane(g, eye, add)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = { g.root }
	overlap.MaxParts = Rules.RoomParts * 4 - GRID * GRID -- one shared ray budget, including hidden fittings
	local centre = g.frame * CFrame.new(0, 0, -DEPTH / 2)
	local nearby = workspace:GetPartBoundsInBox(centre, Vector3.new(2 * DEPTH, DEPTH, DEPTH), overlap)
	local origin = g.frame.Position + g.frame.LookVector * g.part.Size.Z
	-- Prefer the room envelope and larger furniture before the small fittings.
	table.sort(nearby, function(a, b)
		return a.Size.Magnitude > b.Size.Magnitude
	end)
	for _, part in nearby do
		if count >= Rules.RoomParts then
			break
		end
		if copies[part] ~= nil or not eligible(g, part) then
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
		add(part)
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

-- The wrapping solver needs the actual connected body, its scale values,
-- cages and complete accessories. Keep only appearance and rig descendants
-- before the copy enters PlayerGui. Reject joints to tools or the live world.
local function internal(body: Model, a: Instance?, b: Instance?): boolean
	return a ~= nil and b ~= nil and a:IsDescendantOf(body) and b:IsDescendantOf(body)
end

local function visual(body: Model, item: Instance): boolean
	if item:IsA("AnimationConstraint") or item:IsA("RigidConstraint") then
		return internal(body, item.Attachment0, item.Attachment1)
	elseif item:IsA("Motor6D") or item:IsA("Weld") or item:IsA("WeldConstraint") then
		return internal(body, item.Part0, item.Part1)
	end
	return item:IsA("Attachment")
		or item:IsA("Bone")
		or item:IsA("WrapLayer")
		or item:IsA("WrapTarget")
		or item:IsA("SurfaceAppearance")
		or item:IsA("DataModelMesh")
		or item:IsA("FaceControls")
		or item:IsA("BodyColors")
		or item:IsA("Clothing")
		or item:IsA("ShirtGraphic")
		or item:IsA("CharacterMesh")
		or item:IsA("NumberValue")
		or item:IsA("StringValue")
		or item:IsA("Vector3Value")
		or item:IsA("Accessory")
		or item:IsA("Folder")
end

local function prepare(body: Model, root: BasePart)
	strip(body)
	local count = 0
	for _, child in body:GetChildren() do
		if child:IsA("BasePart") then
			count += 1
		elseif not (child:IsA("Humanoid") or visual(body, child)) then
			child:Destroy()
		end
	end
	for _, d in body:GetDescendants() do
		if not d:IsDescendantOf(body) then
			continue
		end
		strip(d)
		if d:IsA("BasePart") then
			if d.Parent ~= body then
				count += 1
				local parent = d.Parent
				if count > Rules.BodyParts or parent == nil or not parent:IsA("Accessory") then
					d:Destroy()
					continue
				end
			end
			d.Anchored = d == root
			d.CanCollide = false
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.RequiresNeck = false
			d.EvaluateStateMachine = false
		elseif not visual(body, d) then
			d:Destroy()
		end
	end
end

-- The reflected root reverses local X. Exchange anatomical sides and
-- conjugate each joint's motion by that same reversal. Native joint mounts
-- keep the avatar's proportions and move its skinned garments together.
local function opposite(name: string): string
	if string.sub(name, 1, #LEFT) == LEFT then
		return RIGHT .. string.sub(name, #LEFT + 1)
	elseif string.sub(name, 1, #RIGHT) == RIGHT then
		return LEFT .. string.sub(name, #RIGHT + 1)
	end
	return name
end

local function flipX(v: Vector3): Vector3
	return Vector3.new(-v.X, v.Y, v.Z)
end

local function animate(avatar: Model, body: Model, scope: Scope.Scope)
	local source: { [string]: Joint } = {}
	for _, joint in avatar:GetDescendants() do
		if joint:IsA("Motor6D") or joint:IsA("AnimationConstraint") then
			source[joint.Name] = joint
		end
	end
	local links: { [Joint]: Joint } = {}
	for _, joint in body:GetDescendants() do
		if joint:IsA("Motor6D") or joint:IsA("AnimationConstraint") then
			links[joint] = source[opposite(joint.Name)] or source[joint.Name]
		end
	end
	local function apply()
		for joint, live in links do
			local t = live.Transform
			local transform = CFrame.fromMatrix(flipX(t.Position), -flipX(t.RightVector), flipX(t.UpVector))
			if joint:IsA("Motor6D") then
				joint.Transform = transform
			else
				(joint :: AnimationConstraint).Transform = transform
			end
		end
	end
	apply()
	scope:add(RunService.PreSimulation:Connect(apply))
end

local function dressed(
	avatar: Model,
	frame: CFrame,
	parent: WorldModel,
	scope: Scope.Scope,
	say: SayOnce.Say
): (() -> ())?
	local origin = avatar:FindFirstChild(Roblox.HumanoidRootPart) or avatar.PrimaryPart
	if origin == nil or not origin:IsA("BasePart") then
		say(HEAD, "ResidenceMediaMirror: waiting for character root")
		return nil
	end
	local archivable = avatar.Archivable
	avatar.Archivable = true
	local ok, body = pcall(function(): Model?
		return avatar:Clone()
	end)
	avatar.Archivable = archivable
	if not ok or body == nil then
		say(NAME.Body, "ResidenceMediaMirror: could not copy local avatar")
		return nil
	end
	local root = body:FindFirstChild(origin.Name)
	if root == nil or not root:IsA("BasePart") then
		say(Roblox.HumanoidRootPart, "ResidenceMediaMirror: no copied root")
		body:Destroy()
		return nil
	end
	body.Name = NAME.Body
	prepare(body, root)
	animate(avatar, body, scope)
	local function follow()
		root.CFrame = pose(frame, origin.CFrame)
	end
	body.Parent = parent
	follow()
	return follow
end

-- The server hides separate shoes in place. Their wrap must stop masking
-- the foot even if the player crosses the threshold with this pane active.
local function footwear(avatar: Model, scope: Scope.Scope, clear: () -> ())
	for _, item in avatar:GetChildren() do
		if
			item:IsA("Accessory")
			and (
				item.AccessoryType == Enum.AccessoryType.LeftShoe
				or item.AccessoryType == Enum.AccessoryType.RightShoe
			)
		then
			for _, part in item:GetDescendants() do
				if part:IsA("BasePart") then
					scope:add(part:GetPropertyChangedSignal(PROP.Transparency):Connect(clear))
				elseif part:IsA("WrapLayer") then
					scope:add(part:GetPropertyChangedSignal(PROP.Enabled):Connect(clear))
				end
			end
		end
	end
end

local function lens(g: Glass, gui: SurfaceGui, camera: Camera, view: ViewportFrame, eye: Vector3): boolean
	local size = g.part.Size
	local fov, x, y, width, height, depth = Rules.projection(size.X, size.Y, eye.X, eye.Y, -eye.Z)
	if fov == nil then
		return false
	end
	camera.FieldOfView = fov
	camera.CFrame = CFrame.fromMatrix(Vector3.new(eye.X, eye.Y, -depth), -Vector3.xAxis, Vector3.yAxis)
	gui.PixelsPerStud = PIXELS * math.min(1, MAX_SCALE / math.max(width, height))
	view.Size = UDim2.fromScale(width, height)
	view.Position = UDim2.fromScale(x, y)
	return true
end

local function mount(g: Glass, avatar: Model, host: PlayerGui, currentCamera: Camera, say: SayOnce.Say): Scene?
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
		ResetOnSpawn = false,
		Enabled = false,
		Parent = host,
	}) :: SurfaceGui
	local camera = life:New("Camera")({}) :: Camera
	local view = life:New("ViewportFrame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = g.part.Color,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Ambient = Kit.SkyArt.Deep,
		LightColor = Kit.SkyArt.MoonNight,
		LightDirection = Vector3.new(-1, -1, 1),
		Parent = gui,
	}) :: ViewportFrame
	camera.Parent = view
	view.CurrentCamera = camera
	local eye = g.frame:PointToObjectSpace(currentCamera.CFrame.Position)
	gui.Enabled = lens(g, gui, camera, view, eye)
	local world = life:New("WorldModel")({ Name = NAME.Room, Parent = view }) :: WorldModel
	local follow = dressed(avatar, g.frame, world, scope, say)
	if follow == nil then
		scope:clean()
		return nil
	end
	local scenery = sample(g, world, camera.CFrame.Position)
	scope:add(RunService.RenderStepped:Connect(function()
		local current = workspace.CurrentCamera
		if current == nil then
			gui.Enabled = false
			return
		end
		local nextEye = g.frame:PointToObjectSpace(current.CFrame.Position)
		if not gui.Enabled or eye ~= nextEye then
			eye = nextEye
			gui.Enabled = lens(g, gui, camera, view, eye)
		end
		if gui.Enabled then
			follow()
			updateScenery(g, scenery)
		end
	end))
	return { glass = g, avatar = avatar, scope = scope }
end

function Mirror.new(owner: Scope.Scope, player: Player): Controller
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
			local host = player:FindFirstChildOfClass(Roblox.PlayerGui) :: PlayerGui?
			if host == nil then
				say(Roblox.PlayerGui, "ResidenceMediaMirror: awaiting PlayerGui for the visible mirror")
				return
			end
			local mounted = mount(chosen, avatar, host, camera, say)
			if mounted == nil then
				return
			end
			scene = mounted
			footwear(avatar, mounted.scope, clear)
			mounted.scope:add(avatar.ChildAdded:Connect(clear))
			mounted.scope:add(avatar.ChildRemoved:Connect(clear))
		end
	end
	return { add = add, remove = remove, update = update }
end

return table.freeze(Mirror)
