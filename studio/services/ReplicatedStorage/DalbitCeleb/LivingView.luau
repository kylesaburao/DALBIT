--!strict
-- The living portrait in a card's screen (docs/DIRECTOR-HANDOFF.md "Next session's scope", answers 1, 2, 5, 9, 11, 13):
-- a ViewportFrame holding a WorldModel with a clone of the star's portrait template (CelebPortraits'), framed head and
-- shoulders (LivingFrame.crop on its Head and UpperTorso), its pose (Kit.Celeb.Living.Portraits) looped on the clone's
-- Animator, a glass shimmer over it (a UIGradient band whose offset follows the tilt) and the blink (a closed-eye face
-- swap on a timer, only where the template carries CelebNames.Attr.ClosedFace). LivingCard drives it; it knows nothing
-- of hover, sides or reduce motion beyond the state it is given.
--
--   LivingView.new(screen, template, starId, aspect, L) -> View   the view in `screen` (a GuiObject; the view fills it,
--       at its ZIndex), `aspect` the screen's width over height (studs), L Kit.Celeb.Living. The viewport goes into
--       `screen` before the pose loads, so the clone's Animator loads and plays it in the DataModel
--   view.motion(moving)             moving: the pose plays and the blink runs; otherwise the pose holds its first frame
--       and the face is open. A call that changes nothing does nothing
--   view.tilt(tilt, still)          the camera's swing and the shimmer for a tilt in degrees (LivingFrame's sign);
--       still (reduce motion): the still view and no shimmer. Cheap: a held card's script calls it every frame
--   view.destroy()                  the viewport, its clone, its track and its timers gone
-- A pose whose id is 0 (not uploaded) stands at the rest pose; LivingCard warns once per pose. Exactly one pose track
-- plays on the clone's Animator: it is loaded and played once per view, and a track of the same animation already
-- playing there as it loads is stopped and destroyed first, with a warning.
-- ModuleScript at ReplicatedStorage.DalbitCeleb.LivingView. Mirror of
-- studio/services/ReplicatedStorage/DalbitCeleb/LivingView.luau in the project folder.
local CelebNames = require("./CelebNames")
local LivingFrame = require("./LivingFrame")
local MenuCardLayout = require("../DalbitFood/MenuCardLayout")
local Scope = require("../DalbitShared/Scope")

local LivingView = {}

export type View = {
	motion: (moving: boolean) -> (),
	tilt: (tilt: number, still: boolean) -> (),
	destroy: () -> (),
	hasPose: boolean,
}

local N, CLASS = CelebNames.Inst, CelebNames.Class
local HEAD, TORSO = "Head", "UpperTorso" -- the R15 rig's parts the crop reads (Roblox's names)

-- the clone's parts unanchored but its root (the template's PrimaryPart, which NpcLooks sets; the Humanoid's RootPart
-- only fills once the clone is in a world), so the Animator's joints move them
local function loosen(model: Model, humanoid: Humanoid?)
	local root = model.PrimaryPart
	if root == nil and humanoid ~= nil then
		root = humanoid.RootPart
	end
	if root == nil then
		warn("LivingView: " .. model.Name .. " has no root part; the portrait may fall out of frame")
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == root
		end
	end
end

-- the camera's aim at the crop's centre: distance away, yaw round from the front, L.Pitch above level
local function aimer(camera: Camera, centre: CFrame, distance: number, L: any): (yaw: number) -> ()
	return function(yaw: number)
		local x, y, z = MenuCardLayout.offset(distance, yaw, L)
		camera.CFrame = CFrame.lookAt((centre * CFrame.new(x, y, z)).Position, centre.Position)
	end
end

-- the crop's centre (in the world of the viewport) and the camera's distance; nil without a Head and UpperTorso
local function crop(model: Model, aspect: number, L: any): (CFrame?, number)
	local head, torso = model:FindFirstChild(HEAD), model:FindFirstChild(TORSO)
	if not (head ~= nil and head:IsA("BasePart") and torso ~= nil and torso:IsA("BasePart")) then
		return nil, 0
	end
	local pivot = model:GetPivot()
	local h, t = pivot:PointToObjectSpace(head.Position), pivot:PointToObjectSpace(torso.Position)
	local cy, distance = LivingFrame.crop(
		h.Y + head.Size.Y / 2,
		t.Y + torso.Size.Y / 2,
		torso.Size.Y,
		torso.Size.X,
		torso.Size.Z,
		aspect,
		L
	)
	return pivot * CFrame.new(t.X, cy, t.Z), distance
end

-- the shimmer band over the screen: its gradient, whose offset follows the tilt
local function shimmer(parent: GuiObject, L: any): (Frame, UIGradient)
	local S = L.shimmer
	local band = Instance.new("Frame")
	band.Name = N.Shimmer
	band.BackgroundColor3 = S.color
	band.BorderSizePixel = 0
	band.Size = UDim2.fromScale(1, 1)
	band.ZIndex = parent.ZIndex
	local g = Instance.new("UIGradient")
	local half = S.width / 2
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - half, 1),
		NumberSequenceKeypoint.new(0.5, S.alpha),
		NumberSequenceKeypoint.new(0.5 + half, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Rotation = S.rotation
	g.Parent = band
	band.Parent = parent
	return band, g
end

-- the viewport with its camera and world, lit as L.light
local function viewport(screen: GuiObject, L: any): (ViewportFrame, Camera, WorldModel)
	local v = Instance.new("ViewportFrame")
	v.Name = N.View
	v.BackgroundTransparency = 1
	v.BorderSizePixel = 0
	v.Size = UDim2.fromScale(1, 1)
	v.ZIndex = screen.ZIndex
	v.Ambient = L.light.ambient
	v.LightColor = L.light.color
	v.LightDirection = L.light.direction
	local camera = Instance.new("Camera")
	camera.Name = N.Camera
	camera.FieldOfView = L.FieldOfView
	camera.Parent = v
	v.CurrentCamera = camera
	local world = Instance.new("WorldModel")
	world.Name = N.World
	world.Parent = v
	return v, camera, world
end

-- any track of `animationId` already playing on the Animator stopped and destroyed, so the pose plays alone
local function clearPlaying(animator: Animator, animationId: string, starId: string)
	for _, t in animator:GetPlayingAnimationTracks() do
		if t.Animation.AnimationId == animationId then
			warn("LivingView: " .. starId .. "'s Animator already played its pose; that track is stopped")
			t:Stop(0)
			t:Destroy()
		end
	end
end

-- the pose's track on the clone's Animator, looped; nil without an id or an Animator
local function track(humanoid: Humanoid?, starId: string, L: any, scope: Scope.Scope): AnimationTrack?
	local name: string? = L.Portraits[starId]
	local id: number? = if name ~= nil then L.Anim[name] else nil
	local animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass(CLASS.Animator) :: Animator? else nil
	if id == nil or id == 0 or animator == nil then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.Name = N.Animation
	anim.AnimationId = CelebNames.AssetPrefix .. tostring(id)
	scope:add(anim)
	clearPlaying(animator, anim.AnimationId, starId)
	local ok, res = pcall(animator.LoadAnimation, animator, anim)
	if not ok then
		warn("LivingView: " .. starId .. "'s pose didn't load (" .. tostring(res) .. "); it stands at rest")
		return nil
	end
	local t: AnimationTrack = res
	t.Looped = true
	t.Priority = Enum.AnimationPriority.Action
	scope:add(function()
		t:Stop(0)
		t:Destroy()
	end)
	return t
end

-- the blink: the face decal's texture swapped to closed for L.blink.shut every L.blink.every seconds while running
local function blinker(model: Model, L: any): ((on: boolean) -> ())?
	local closed = model:GetAttribute(CelebNames.Attr.ClosedFace)
	local head = model:FindFirstChild(HEAD)
	local decal = if head ~= nil then head:FindFirstChildOfClass(CLASS.Decal) :: Decal? else nil
	if type(closed) ~= "string" or decal == nil then
		return nil
	end
	local open = decal.Texture
	local rng = Random.new()
	local thread: thread? = nil
	local function step()
		thread = task.delay(LivingFrame.blinkGap(rng:NextNumber(), L), function()
			decal.Texture = closed
			thread = task.delay(L.blink.shut, function()
				decal.Texture = open
				step()
			end)
		end)
	end
	return function(on: boolean)
		if thread ~= nil then
			task.cancel(thread)
			thread = nil
		end
		decal.Texture = open
		if on then
			step()
		end
	end
end

function LivingView.new(screen: GuiObject, template: Model, starId: string, aspect: number, L: any): View
	local scope = Scope.new()
	local v, camera, world = viewport(screen, L)
	scope:add(v)
	local model = template:Clone()
	local humanoid = model:FindFirstChildOfClass(CLASS.Humanoid) :: Humanoid?
	loosen(model, humanoid)
	model.Parent = world
	local centre, distance = crop(model, aspect, L)
	if centre == nil then
		warn("LivingView: " .. starId .. "'s template has no Head and UpperTorso; the view frames its box")
		local box, size = model:GetBoundingBox()
		centre, distance = box, MenuCardLayout.distance(size.X, size.Y, size.Z, aspect, L)
	end
	local aim = aimer(camera, centre :: CFrame, distance, L)
	local blink = blinker(model, L)
	local band, gradient = shimmer(v, L)
	-- in the DataModel before the pose loads: the Animator loads and plays it there, once
	v.Parent = screen
	local pose = track(humanoid, starId, L, scope)
	if pose ~= nil then
		pose:Play(0)
		pose:AdjustSpeed(0)
	end
	local moving = false
	local view: View
	view = {
		hasPose = pose ~= nil,
		motion = function(on: boolean)
			if on == moving then
				return
			end
			moving = on
			if pose ~= nil then
				if not on then
					pose.TimePosition = 0
				end
				pose:AdjustSpeed(if on then 1 else 0)
			end
			if blink ~= nil then
				blink(on)
			end
		end,
		tilt = function(tilt: number, still: boolean)
			aim(LivingFrame.yaw(starId, tilt, still, L))
			band.Visible = not still
			gradient.Offset = Vector2.new(if still then 0 else LivingFrame.shimmer(tilt, L), 0)
		end,
		destroy = function()
			if blink ~= nil then
				blink(false)
			end
			scope:clean()
		end,
	}
	view.tilt(0, false)
	return view
end

return table.freeze(LivingView)
