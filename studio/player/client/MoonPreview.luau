--!strict
-- The MOON panel's item previews (brief 61 S3; note n1 "Live previews", "Inputs" and "Motion"; the boards Shop, Owned,
-- Inputs, Album and States C, D, J, K, L, M and O): one Preview per panel, which mounts an item's preview into a frame
-- (the pane's preview or a grid card's picture) and keeps the live budget. What an item previews as, the budget's
-- order, the framing, the turn and the glow's arithmetic are MoonPreviewRules'; this draws them.
--   MoonPreview.new(gui, look, V) -> Preview   gui: the panel's ScreenGui (the Studio live count is its attribute); look:
--       the panel's MoonLook; V: Kit.MoonPanel's preview tokens (MoonPreviewRules.Tokens)
--   preview.mount(frame, spec, role) -> Handle   spec: MoonPreviewRules.spec's; role: MoonPreviewRules.Role. The handle
--       lives until handle.destroy() or until `frame` is destroyed, and holds every connection it makes
--   preview.setMode(mode)        the panel's MoonLayout.Mode: the budget is LivePreviewsWide or LivePreviewsCompact
--   preview.liveCount() -> number   the previews moving now (Studio also writes it to gui's NAMES.LiveCount attribute)
--   preview.destroy()            every handle, the album's living cards and the preview's connections
--   handle.setView(view)         ON ME, ON SHOW or ON TABLE, one of the spec's views: the scene is built again
--   handle.live(on)              asks to move (the pane, or a card while hovered or focused) or to hold its last frame;
--                                the budget decides (MoonPreviewRules.arbiter)
--   handle.turnBy(degrees)       turns the view round the item now (a caller's input; drag and the stick are built in)
--   handle.filter(id?)           PHOTO EXTRAS: a Kit.PhotoMode.Filters id shown on the sample shot, nil for none
--   handle.keepClear(px)         the band at the frame's foot (px in the frame's own units; 0 by default) the scene keeps
--                                out of: the picture stands above it and the item is framed in what is left, so it never
--                                draws behind the pane's views' track (MoonItemPaneRules.views' `clear`; item 188.2)
--   handle.destroy()
-- The scene. A ViewportFrame filling the picture (the frame above its kept-clear band) with a WorldModel and its own Camera at the shop card's lens
-- (Kit.Food.Menu.Card, MoonPreviewRules.camera). ON SHOW is the item on show (ProfileParts.display), ON TABLE the item
-- as it sits at the place (ProfileParts.flair), ON ME a copy of the local character with the item worn
-- (ProfileParts.wear in place of whatever the character wears in its slot), every scripts, sound, billboard and effect
-- tag taken off the copy. Items build from their meshes when ProfileMeshes has them. A dance or an emote loops its animation on the copy's Animator; a title is its words over the
-- copy's head in the world face (a BillboardGui doesn't draw in a ViewportFrame); PHOTO EXTRAS is the copy as a sample
-- shot, tinted by the chosen filter's Tint (a ColorCorrectionEffect doesn't reach a ViewportFrame either); a STORE entry
-- is its icon, or the house glyph of its kind until its icon is uploaded (brief 61 Q9); an ALBUM star is its living
-- card (LivingCard). A preview that can't build warns once per reason and shows what it can.
-- The lit look. A ViewportFrame draws Neon flat, so a glowing item's Neon parts take a lighter colour
-- (MoonPreviewRules.lift) and PreviewGlowLayers round frames in that colour sit behind the view round the lit parts'
-- drawn rect (MoonPreviewRules.screenBox, glowLayers), following them as the view turns (brief 61 Q8: no image).
-- Motion. One RenderStepped connection, connected only while a preview moves or the right stick is held: a live preview
-- turns once every PreviewTurnSeconds and plays its animation; a held one keeps its last frame (its animation paused).
-- With reduce motion on (the player's Kit.Motion.ReduceMotion attribute) nothing turns or plays until dragged. The
-- pane's preview turns with a mouse or touch drag across it and with the right stick.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPreview. Mirror of studio/player/client/MoonPreview.luau in the
-- project folder.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Fusion = require("../Packages/Fusion")
local Catalogue = require("../DalbitShared/Catalogue")
local CelebNames = require("../DalbitCeleb/CelebNames")
local Kit = require("../DalbitShared/Kit")
local LivingCard = require("../DalbitCeleb/LivingCard")
local MenuCardLayout = require("../DalbitFood/MenuCardLayout")
local ProfileMeshes = require("../DalbitProfile/ProfileMeshes")
local ProfileParts = require("../DalbitProfile/ProfileParts")
local SayOnce = require("../DalbitShared/SayOnce")
local Scope = require("../DalbitShared/Scope")

local HudIcons = require("./HudIcons")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonNames = require("./MoonNames")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonPreviewRules = require("./MoonPreviewRules")
local PhotoExtrasRules = require("./PhotoExtrasRules")

local MoonPreview = {}

type Spec = MoonPreviewRules.Spec
type View = MoonPreviewRules.View
type Role = MoonPreviewRules.Role
type Tokens = MoonPreviewRules.Tokens
type Vec = MoonPreviewRules.Vec
type Box = MoonPreviewRules.Box

export type Handle = MoonPreviewRules.Handle
export type Preview = MoonPreviewRules.Preview

local KIND, VIEW, ROLE, SOURCE =
	MoonPreviewRules.Kind, MoonPreviewRules.View, MoonPreviewRules.Role, MoonPreviewRules.Source
local MODULE = "MoonPreview"
-- the instances a preview is made of, and the attribute Studio's live count is published as (plan section 8)
local NAMES = table.freeze({
	Picture = "Preview",
	Glow = "Glow",
	View = "View",
	Camera = "Camera",
	World = "World",
	Title = "Title",
	Icon = "Icon",
	Head = "Head",
	Root = "HumanoidRootPart",
	LiveCount = "MoonPreviewLive",
})
-- the classes the preview tells apart
local CLASS = table.freeze({
	Frame = "Frame",
	ImageLabel = "ImageLabel",
	TextLabel = "TextLabel",
	Viewport = "ViewportFrame",
	Camera = "Camera",
	World = "WorldModel",
	Model = "Model",
	Animation = "Animation",
	Animator = "Animator",
	Humanoid = "Humanoid",
	BasePart = "BasePart",
	-- what a character's copy loses: its scripts, sounds, billboards (the title), force field and emitters, none of
	-- which belongs in a still picture (and a LocalScript under PlayerGui would run)
	Strip = { "BaseScript", "Sound", "BillboardGui", "ForceField", "ParticleEmitter" },
})
local PROPS = table.freeze({ AbsoluteSize = "AbsoluteSize", Visible = "Visible", Enabled = "Enabled" })
local ASSET_PREFIX = "rbxassetid://" -- an uploaded asset's content URI, before its id
local NEUTRAL_TINT = Color3.new(1, 1, 1) -- a ViewportFrame's ImageColor3 with no filter (as photo mode's neutral)
local CENTRE = Vector2.new(0.5, 0.5)
local BOTTOM_CENTRE = Vector2.new(0.5, 1) -- a title stands on the point over the head
local CORNERS = 8 -- a part's box corners, which the glow's rect is drawn round
local Z_GLOW, Z_VIEW, Z_TITLE = MoonPreviewRules.Layer.Glow, MoonPreviewRules.Layer.View, MoonPreviewRules.Layer.Title
local TRACK_FADE = 0 -- seconds: a preview's loop starts at once, with no blend from the copy's pose
-- the house glyph a STORE entry shows until its icon is uploaded (brief 61 Q9)
local GLYPH: { [MoonPreviewRules.Source]: string } = table.freeze({
	[SOURCE.Pack] = HudIcons.Name.moon,
	[SOURCE.Pass] = HudIcons.Name.badge,
	[SOURCE.Moment] = HudIcons.Name.sparkle,
	[SOURCE.Item] = HudIcons.Name.star,
	[SOURCE.Star] = HudIcons.Name.star,
})

-- one built scene: the view, its camera's lens and the box it frames, the eye and target as last aimed, its glow and
-- title, its animation (the Vec tables are made with the scene and written in place as it turns)
type Scene = {
	view: ViewportFrame,
	camera: Camera,
	lens: MoonPreviewRules.Camera,
	box: Box,
	eye: Vec,
	target: Vec,
	titlePoint: Vec,
	glowFrames: { Frame },
	glowLayers: { MoonPreviewRules.Layer },
	glowParts: { BasePart },
	glowPoints: { Vec },
	title: TextLabel?,
	head: BasePart?,
	track: AnimationTrack?,
}
-- a mount's lifetime (its own Scope behind two plain functions, so the mount's record holds no generic method)
type Life = { add: (item: Scope.Item) -> (), clean: () -> () }

local function life(): Life
	local scope = Scope.new()
	return {
		add = function(item: Scope.Item)
			scope:add(item)
		end,
		clean = function()
			scope:clean()
		end,
	}
end

-- one mounted preview
type Mounted = {
	id: string,
	frame: GuiObject,
	spec: Spec,
	role: Role,
	view: View?,
	scope: Life,
	sceneScope: Life,
	scene: Scene?,
	picture: GuiObject?,
	clear: number,
	living: LivingCard.Handle?,
	yaw: number,
	live: boolean,
}

local player = Players.LocalPlayer
local say = SayOnce.new(warn)
local card = Kit.Food.Menu.Card

local function blank(class: string, parent: Instance, name: string, z: number): GuiObject
	local g = Instance.new(class) :: GuiObject
	g.Name = name
	g.BackgroundTransparency = 1
	g.BorderSizePixel = 0
	g.Size = UDim2.fromScale(1, 1)
	g.ZIndex = z
	g.Parent = parent
	return g
end

local function toVec(v: Vector3): Vec
	return { x = v.X, y = v.Y, z = v.Z }
end

-- a model's box in the world (every model here stands at the world's origin, unturned)
local function boxOf(model: Model): Box
	local cf, size = model:GetBoundingBox()
	return { lo = toVec(cf.Position - size / 2), hi = toVec(cf.Position + size / 2) }
end

-- ---------------------------------------------------------------- building

-- every Neon part of an item lifted toward white, and its glow parts; nothing in the model keeps the effects' tag, so
-- ProfileFxClient leaves the preview's colours alone
local function dress(model: Instance, V: Tokens, glow: boolean): { BasePart }
	local lit: { BasePart } = {}
	for _, d in model:GetDescendants() do
		d:RemoveTag(Kit.Profile.Effects.Tag)
		if glow and d:IsA(CLASS.BasePart) and (d :: BasePart).Material == Enum.Material.Neon then
			local p = d :: BasePart
			local r, g, b = MoonPreviewRules.lift(p.Color.R, p.Color.G, p.Color.B, V)
			p.Color = Color3.new(r, g, b)
			table.insert(lit, p)
		end
	end
	return lit
end

-- a still copy of the local character at the origin facing -Z, without what doesn't belong in a picture; nil (warned)
-- without a character or when it won't copy
local function avatar(): Model?
	local character = player.Character
	if character == nil then
		say("character", MODULE .. ": no character yet; ON ME shows nothing until there is one")
		return nil
	end
	local archivable = character.Archivable
	character.Archivable = true
	local ok, copied = pcall(character.Clone, character)
	character.Archivable = archivable
	local copy: Model? = if ok and copied ~= nil and copied:IsA(CLASS.Model) then copied :: Model else nil
	if copy == nil then
		say("copy", MODULE .. ": the character didn't copy: " .. tostring(copied))
		return nil
	end
	for _, d in copy:GetDescendants() do
		for _, class in CLASS.Strip do
			if d:IsA(class) then
				d:Destroy()
				break
			end
		end
	end
	local root = copy:FindFirstChild(NAMES.Root)
	if root ~= nil and root:IsA(CLASS.BasePart) then
		(root :: BasePart).Anchored = true
	end
	local humanoid = copy:FindFirstChildOfClass(CLASS.Humanoid)
	if humanoid ~= nil and humanoid:IsA(CLASS.Humanoid) then
		(humanoid :: Humanoid).DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	copy:PivotTo(CFrame.identity)
	return copy
end

-- the item worn on a copy of the character: the copy, the item's model and the box framing both (the item with the
-- rig part it is worn on); nil without a character
local function wearing(id: string): (Model?, Model?, Box?)
	local copy = avatar()
	local spec = ProfileParts.spec(Catalogue, id)
	if copy == nil or spec == nil then
		return copy, nil, nil
	end
	local worn = copy:FindFirstChild(string.format(Kit.Profile.Parts.Model, spec.slot))
	if worn ~= nil then
		worn:Destroy()
	end
	local ok, item = pcall(function(): Model?
		local model = ProfileParts.wear(copy, id, Kit, Catalogue, ProfileMeshes.session())
		return model
	end)
	local part = copy:FindFirstChild(spec.on)
	if not ok or item == nil or part == nil or not part:IsA(CLASS.BasePart) then
		say("wear:" .. id, MODULE .. ": " .. id .. " didn't wear: " .. tostring(item))
		return copy, nil, nil
	end
	item.Parent = copy
	local p = part :: BasePart
	local partBox: Box = { lo = toVec(p.Position - p.Size / 2), hi = toVec(p.Position + p.Size / 2) }
	return copy, item, MoonPreviewRules.union(boxOf(item), partBox)
end

-- the item on show or at the table, in pcall: nil (warned) when it has none or its builder fails
local function shown(id: string, view: View): Model?
	local meshes = ProfileMeshes.session()
	local ok, model
	if view == VIEW.OnTable then
		ok, model = pcall(ProfileParts.flair, id, Kit, Catalogue, meshes)
	else
		ok, model = pcall(ProfileParts.display, id, Kit, Catalogue, meshes)
	end
	if not ok or model == nil then
		say("show:" .. id .. view, MODULE .. ": " .. id .. " has no " .. view .. " model: " .. tostring(model))
		return nil
	end
	model:PivotTo(CFrame.identity)
	return model
end

-- the scene's model for the mount's view: the model, the item's part of it (whose Neon glows) and the box it frames
local function modelFor(m: Mounted): (Model?, Model?, Box?)
	local spec = m.spec
	if spec.kind == KIND.Wearable and m.view == VIEW.OnMe then
		local copy, item, box = wearing(spec.key)
		if item ~= nil then
			return copy, item, box
		end
		if copy ~= nil then
			copy:Destroy()
		end
		local model = shown(spec.key, VIEW.OnShow)
		return model, model, if model ~= nil then boxOf(model) else nil
	elseif spec.kind == KIND.Wearable or spec.kind == KIND.TableItem then
		local model = shown(spec.key, m.view or VIEW.OnShow)
		return model, model, if model ~= nil then boxOf(model) else nil
	end
	local copy = avatar()
	return copy, nil, if copy ~= nil then boxOf(copy) else nil
end

-- a dance's or an emote's loop on the copy's Animator, playing or paused
local function loop(copy: Model, spec: Spec): AnimationTrack?
	local found = copy:FindFirstChildOfClass(CLASS.Humanoid)
	if spec.anim == nil or found == nil then
		say("anim:" .. spec.key, MODULE .. ": " .. spec.key .. " has no animation or rig to play it on; it shows still")
		return nil
	end
	local humanoid = found :: Instance
	local animator: Animator
	local had = humanoid:FindFirstChildOfClass(CLASS.Animator)
	if had ~= nil and had:IsA(CLASS.Animator) then
		animator = had :: Animator
	else
		animator = Instance.new(CLASS.Animator) :: Animator
		animator.Parent = humanoid
	end
	local animation = Instance.new(CLASS.Animation) :: Animation
	animation.AnimationId = ASSET_PREFIX .. tostring(spec.anim)
	local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
	if not ok then
		say("load:" .. spec.key, MODULE .. ": " .. spec.key .. "'s animation didn't load: " .. tostring(loaded))
		return nil
	end
	local track = loaded :: AnimationTrack
	track.Looped = true
	track:Play(TRACK_FADE)
	return track
end

-- the glow behind the view: PreviewGlowLayers round frames in the lit colour, and 8 corner points a lit part
local function glowOf(picture: GuiObject, lit: { BasePart }, look: MoonLook.Look, V: Tokens, scene: Scene)
	if #lit == 0 then
		return
	end
	local holder = blank(CLASS.Frame, picture, NAMES.Glow, Z_GLOW)
	scene.glowLayers = MoonPreviewRules.glowLayers(V)
	for _, layer in scene.glowLayers do
		local f = Instance.new(CLASS.Frame) :: Frame
		f.Name = NAMES.Glow
		f.BorderSizePixel = 0
		f.AnchorPoint = CENTRE
		f.BackgroundColor3 = lit[1].Color
		f.BackgroundTransparency = layer.transparency
		look.corner(f, look.round)
		f.Parent = holder
		table.insert(scene.glowFrames, f)
	end
	scene.glowParts = lit
	for _ = 1, CORNERS * #lit do
		table.insert(scene.glowPoints, { x = 0, y = 0, z = 0 })
	end
end

-- a title's words over the copy's head, in the world face its billboard has (aimed each time the view turns)
local function titleOf(picture: GuiObject, copy: Model, words: string): (BasePart?, TextLabel?)
	local head = copy:FindFirstChild(NAMES.Head)
	if head == nil or not head:IsA(CLASS.BasePart) then
		say("head", MODULE .. ": the character's copy has no head; a title shows without its words")
		return nil, nil
	end
	local title = HudText.new(CLASS.TextLabel, picture, {
		text = words,
		size = HudText.Size.Label,
		face = HudText.Face.World,
	}) :: TextLabel
	title.Name = NAMES.Title
	title.AutomaticSize = Enum.AutomaticSize.XY
	title.AnchorPoint = BOTTOM_CENTRE
	title.ZIndex = Z_TITLE
	return head :: BasePart, title
end

-- ---------------------------------------------------------------- the preview's state

-- one preview's state, shared by its mounts, its input and its stepping
type State = {
	scope: Scope.Scope,
	look: MoonLook.Look,
	V: Tokens,
	gui: Instance,
	isStudio: boolean,
	arbiter: MoonPreviewRules.Arbiter,
	mounted: { [string]: Mounted },
	living: LivingCard.Living?,
	stepping: RBXScriptConnection?,
	drag: Mounted?,
	stickX: number,
	serial: number,
}

local function reduced(): boolean
	return player:GetAttribute(Kit.Motion.ReduceMotion) == true
end

-- the scene's aspect: its picture's (the frame above the kept-clear band), else the frame's
local function aspectOf(m: Mounted): number
	local picture = m.picture
	local size = if picture ~= nil then picture.AbsoluteSize else m.frame.AbsoluteSize
	return if size.X > 0 and size.Y > 0 then size.X / size.Y else 1
end

-- the glow's frames round the lit parts' drawn rect, the corners written into the scene's own points
local function placeGlow(scene: Scene, aspect: number, V: Tokens)
	local i = 0
	for _, p in scene.glowParts do
		local cf, half = p.CFrame, p.Size / 2
		for sx = -1, 1, 2 do
			for sy = -1, 1, 2 do
				for sz = -1, 1, 2 do
					i += 1
					local w = cf * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)
					local q = scene.glowPoints[i]
					q.x, q.y, q.z = w.X, w.Y, w.Z
				end
			end
		end
	end
	local found, u0, v0, u1, v1 =
		MoonPreviewRules.screenBox(scene.glowPoints, scene.eye, scene.target, scene.lens.FieldOfView, aspect)
	for k, f in scene.glowFrames do
		f.Visible = found
		if found then
			local share = scene.glowLayers[k].share * V.PreviewGlowSpread
			f.Position = UDim2.fromScale((u0 + u1) / 2, (v0 + v1) / 2)
			f.Size = UDim2.fromScale((u1 - u0) * share, (v1 - v0) * share)
		end
	end
end

-- the camera at the mount's yaw, and the glow and the title following what it sees
local function aim(m: Mounted, V: Tokens)
	local scene = m.scene
	if scene == nil then
		return
	end
	local aspect = aspectOf(m)
	local eye, target = scene.eye, scene.target
	eye.x, eye.y, eye.z, target.x, target.y, target.z =
		MoonPreviewRules.frame(scene.box, aspect, m.yaw, scene.lens, MenuCardLayout)
	scene.camera.CFrame = CFrame.lookAt(Vector3.new(eye.x, eye.y, eye.z), Vector3.new(target.x, target.y, target.z))
	if #scene.glowFrames > 0 then
		placeGlow(scene, aspect, V)
	end
	local title, head = scene.title, scene.head
	if title ~= nil and head ~= nil then
		local top, q = head.Position, scene.titlePoint
		q.x, q.y, q.z = top.X, top.Y + Kit.Profile.Title.Offset, top.Z
		local u, v = MoonPreviewRules.project(q, eye, target, scene.lens.FieldOfView, aspect)
		title.Position = UDim2.fromScale(u, v)
	end
end

-- whether anything moves each frame: a live preview while reduce motion is off, or the right stick held
local function needsStep(state: State): boolean
	local steering = math.abs(state.stickX) >= state.V.PreviewStickDeadzone
	local still = reduced()
	for _, m in state.mounted do
		if m.live and m.scene ~= nil and (not still or (steering and m.role == ROLE.Pane)) then
			return true
		end
	end
	return false
end

local function step(state: State, dt: number)
	local V = state.V
	local stick = MoonPreviewRules.stickDegrees(state.stickX, dt, V)
	local still = reduced()
	for _, m in state.mounted do
		if m.scene ~= nil then
			local turn = MoonPreviewRules.motion(m.live, still)
			local steered = m.live and stick ~= 0 and m.role == ROLE.Pane
			if turn then
				m.yaw = MoonPreviewRules.advance(m.yaw, dt, V)
			end
			if steered then
				m.yaw = MoonPreviewRules.advance(m.yaw + stick, 0, V)
			end
			if turn or steered then
				aim(m, V)
			end
		end
	end
end

local function updateStepping(state: State)
	if needsStep(state) then
		if state.stepping == nil then
			state.stepping = RunService.RenderStepped:Connect(function(dt: number)
				step(state, dt)
			end)
		end
		return
	end
	local stepping = state.stepping
	if stepping then
		stepping:Disconnect()
		state.stepping = nil
	end
end

-- a mount's animation and living card as its live flag and reduce motion say
local function applyMotion(m: Mounted)
	local _, animate = MoonPreviewRules.motion(m.live, reduced())
	local scene = m.scene
	if scene ~= nil and scene.track ~= nil then
		scene.track:AdjustSpeed(if animate then 1 else 0)
	end
	if m.living ~= nil then
		m.living.setLive(m.live)
	end
end

-- the arbiter's changes applied to the mounts
local function apply(state: State, changes: { MoonPreviewRules.Change })
	for _, c in changes do
		local m = state.mounted[c.id]
		if m ~= nil then
			m.live = c.live
			applyMotion(m)
		end
	end
	if state.isStudio then
		state.gui:SetAttribute(NAMES.LiveCount, state.arbiter.count())
	end
	updateStepping(state)
end

-- ---------------------------------------------------------------- mounting

-- the picture across the frame above its kept-clear band
local function sizePicture(m: Mounted)
	local picture = m.picture
	if picture ~= nil then
		picture.Size = UDim2.new(1, 0, 1, -m.clear)
	end
end

-- the scene of a mount's view: a picture over its frame above the kept-clear band with the viewport, its glow, title and
-- loop; framed again when the picture's size changes
local function buildScene(state: State, m: Mounted)
	m.sceneScope.clean()
	m.scene = nil
	m.picture = nil
	local spec = m.spec
	local model, item, box = modelFor(m)
	local picture = blank(CLASS.Frame, m.frame, NAMES.Picture, Z_GLOW)
	m.sceneScope.add(picture)
	m.picture = picture
	sizePicture(m)
	m.sceneScope.add(picture:GetPropertyChangedSignal(PROPS.AbsoluteSize):Connect(function()
		aim(m, state.V)
	end))
	if model == nil or box == nil then
		return
	end
	local view = blank(CLASS.Viewport, picture, NAMES.View, Z_VIEW) :: ViewportFrame
	view.ImageColor3 = NEUTRAL_TINT
	local lens = MoonPreviewRules.camera(m.view, card, state.V)
	local camera = Instance.new(CLASS.Camera) :: Camera
	camera.Name = NAMES.Camera
	camera.FieldOfView = lens.FieldOfView
	camera.Parent = view
	view.CurrentCamera = camera
	local scene: Scene = {
		view = view,
		camera = camera,
		lens = lens,
		box = box,
		eye = { x = 0, y = 0, z = 0 },
		target = { x = 0, y = 0, z = 0 },
		titlePoint = { x = 0, y = 0, z = 0 },
		glowFrames = {},
		glowLayers = {},
		glowParts = {},
		glowPoints = {},
	}
	local lit = dress(model, state.V, item == model and spec.glow)
	if item ~= nil and item ~= model then
		lit = dress(item, state.V, spec.glow)
	end
	glowOf(picture, lit, state.look, state.V, scene)
	local world = Instance.new(CLASS.World) :: WorldModel
	world.Name = NAMES.World
	model.Parent = world
	world.Parent = view
	if spec.kind == KIND.Dance or spec.kind == KIND.Emote then
		scene.track = loop(model, spec)
	elseif spec.kind == KIND.Title and spec.words ~= nil then
		scene.head, scene.title = titleOf(picture, model, spec.words)
	end
	m.scene = scene
	aim(m, state.V)
	applyMotion(m)
end

-- a STORE entry's icon, or its kind's house glyph until the icon is uploaded
local function iconOf(m: Mounted)
	local spec = m.spec
	if spec.icon ~= nil then
		local image = blank(CLASS.ImageLabel, m.frame, NAMES.Icon, Z_VIEW) :: ImageLabel
		m.sceneScope.add(image)
		image.Image = ASSET_PREFIX .. tostring(spec.icon)
		image.ScaleType = Enum.ScaleType.Fit
		return
	end
	local glyph = HudIcons.new(m.frame, GLYPH[spec.source], { size = HudNames.IconSize.L })
	m.sceneScope.add(glyph)
	glyph.AnchorPoint = CENTRE
	glyph.Position = UDim2.fromScale(CENTRE.X, CENTRE.Y)
end

-- The social board uses a flat, diagonal engraving for the shop grid.
-- Keep product detail interactive with the catalogue's actual 3D model.
local STICKS = table.freeze({
	chopsticks_lacquer = { 0x302426, 0xeda775 },
	chopsticks_red_lacquer = { 0xa83439, 0xffc778 },
	chopsticks_bangjja_brass = { 0xc79250, 0xffe1a0 },
	chopsticks_najeon = { 0x0f1216, 0x88e1dc },
	chopsticks_titanium_2100 = { 0x87949e, 0xdde8f0 },
	gold_moon_chopsticks = { 0xc79250, 0xffe1a0 },
	obsidian_chopsticks = { 0x0c0c11, 0xbbcfff },
})
local function colour(value: number): Color3
	return Color3.fromHex(string.format("%06x", value))
end
local function engraving(m: Mounted, finish: { number })
	local scope = Fusion.scoped(Fusion)
	m.sceneScope.add(function()
		Fusion.doCleanup(scope)
	end)
	-- The board's engraving is 92 units long with the handles 14 apart.
	local height = 92
	local ink, trim = colour(finish[1]), colour(finish[2])
	local scene = scope:New("Frame")({
		Parent = m.frame,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Rotation = -43,
	}) :: Frame
	local function paint(x: number, y: number, w: number, h: number, tint: Color3, angle: number?)
		scope:New("Frame")({
			Parent = scene,
			AnchorPoint = CENTRE,
			Position = UDim2.fromScale(0.5 + x / height, (y + h / 2) / height),
			Size = UDim2.fromScale(w / height, h / height),
			Rotation = angle or 0,
			BackgroundColor3 = tint,
			BorderSizePixel = 0,
		})
	end
	for _, x in { -7, 7 } do
		paint(x, 0, 8, 30, ink)
		paint(x, 30, 6, 31, ink)
		paint(x, 61, 4, 31, ink)
		paint(x - 2, 1, 1, 27, ink:Lerp(NEUTRAL_TINT, 0.5))
		paint(x - 1, 35, 1, 48, ink:Lerp(NEUTRAL_TINT, 0.5))
		for _, y in { 8, 11, 25 } do
			paint(x, y, 8, 2, trim)
		end
		paint(x, 16, 5, 5, trim, 45)
	end
end

local function fill(state: State, m: Mounted)
	local kind = m.spec.kind
	local finish: { number }? = STICKS[m.spec.key]
	if m.role == ROLE.Card and finish ~= nil then
		engraving(m, finish)
	elseif kind == KIND.Icon then
		iconOf(m)
	elseif kind == KIND.Card then
		local living = state.living
		if living == nil then
			living = LivingCard.new({ Kit = Kit, player = player })
			state.living = living
		end
		local opts: LivingCard.Opts = { side = CelebNames.Face.Front, hover = m.role == ROLE.Card }
		local handle = (living :: LivingCard.Living).mount(m.frame, m.spec.key, opts)
		m.living = handle
		m.sceneScope.add(handle.destroy)
		applyMotion(m)
	else
		buildScene(state, m)
	end
end

-- a handle on a mounted preview
local function handleOf(state: State, m: Mounted): Handle
	local destroyed = false
	return {
		setView = function(view: View)
			if table.find(m.spec.views, view) == nil then
				say("view:" .. m.spec.key .. view, MODULE .. ": " .. m.spec.key .. " has no " .. view .. " view")
			elseif view ~= m.view and not destroyed then
				m.view = view
				buildScene(state, m)
			end
		end,
		live = function(on: boolean)
			if not destroyed then
				apply(state, state.arbiter.want(m.id, m.role, on))
			end
		end,
		turnBy = function(degrees: number)
			m.yaw = MoonPreviewRules.advance(m.yaw + degrees, 0, state.V)
			aim(m, state.V)
		end,
		keepClear = function(px: number)
			if destroyed or px == m.clear then
				return
			end
			m.clear = px
			sizePicture(m)
			aim(m, state.V)
		end,
		filter = function(id: string?)
			local scene = m.scene
			if m.spec.kind ~= KIND.PhotoFilters or scene == nil then
				return
			end
			local entry = if id ~= nil then Kit.PhotoMode.Filters[id] else nil
			if id ~= nil and entry == nil then
				say("filter:" .. id, MODULE .. ": no photo filter " .. id .. "; the sample shot shows none")
			end
			scene.view.ImageColor3 = if entry ~= nil
				then PhotoExtrasRules.effects(entry, NEUTRAL_TINT).correction.TintColor
				else NEUTRAL_TINT
		end,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			if state.drag == m then
				state.drag = nil
			end
			state.mounted[m.id] = nil
			m.scope.clean()
			m.sceneScope.clean()
			apply(state, state.arbiter.drop(m.id))
		end,
	}
end

-- Pane and card frames can move between lanes. Rebind only when the ancestor chain changes.
local function watchVisibility(state: State, m: Mounted)
	local bindings = Scope.new()
	local isShown = true
	local function refresh()
		local node: Instance? = m.frame
		while node ~= nil and node ~= state.gui do
			if node:IsA(MoonNames.Class.GuiObject) and not (node :: GuiObject).Visible then
				break
			end
			node = node.Parent
		end
		local visible = node == state.gui and (state.gui :: ScreenGui).Enabled and state.gui.Parent ~= nil
		if visible ~= isShown then
			isShown = visible
			if not isShown and state.drag == m then
				state.drag = nil
			end
			apply(state, state.arbiter.visible(m.id, isShown))
		end
	end
	local function bind()
		bindings:clean()
		local node: Instance? = m.frame
		while node ~= nil and node ~= state.gui do
			if node:IsA(MoonNames.Class.GuiObject) then
				bindings:add(node:GetPropertyChangedSignal(PROPS.Visible):Connect(refresh))
			end
			node = node.Parent
		end
		refresh()
	end
	m.scope.add(function()
		bindings:clean()
	end)
	m.scope.add(state.gui:GetPropertyChangedSignal(PROPS.Enabled):Connect(refresh))
	m.scope.add(m.frame.AncestryChanged:Connect(bind))
	bind()
end

-- the mount's own connections: its frame's size (the framing) and destruction, and the pane's drag starting on a
-- press over it
local function watch(state: State, m: Mounted, handle: Handle)
	m.scope.add(m.frame:GetPropertyChangedSignal(PROPS.AbsoluteSize):Connect(function()
		aim(m, state.V)
	end))
	m.scope.add(m.frame.Destroying:Connect(handle.destroy))
	watchVisibility(state, m)
	if m.role == ROLE.Pane then
		m.scope.add(m.frame.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				state.drag = m
			end
		end))
	end
end

-- the preview's input: a drag's movement and end, the right stick, reduce motion turning on or off
local function listen(state: State)
	local V = state.V
	state.scope:add(UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			state.stickX = input.Position.X
			updateStepping(state)
			return
		end
		local m, kind = state.drag, input.UserInputType
		if m ~= nil and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch) then
			local degrees = MoonPreviewRules.dragDegrees(input.Delta.X, m.frame.AbsoluteSize.X, V)
			m.yaw = MoonPreviewRules.advance(m.yaw + degrees, 0, V)
			aim(m, V)
		end
	end))
	state.scope:add(UserInputService.InputEnded:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			state.drag = nil
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			state.stickX = 0
			updateStepping(state)
		end
	end))
	state.scope:add(player:GetAttributeChangedSignal(Kit.Motion.ReduceMotion):Connect(function()
		for _, m in state.mounted do
			applyMotion(m)
		end
		updateStepping(state)
	end))
end

-- every mount and connection ended
local function teardown(state: State)
	for id, m in table.clone(state.mounted) do
		m.scope.clean()
		m.sceneScope.clean()
		state.mounted[id] = nil
	end
	local stepping = state.stepping
	if stepping ~= nil then
		stepping:Disconnect()
		state.stepping = nil
	end
	local living = state.living
	if living ~= nil then
		living.destroy()
		state.living = nil
	end
	state.drag = nil
	state.scope:clean()
end

function MoonPreview.new(gui: Instance, look: MoonLook.Look, V: Tokens): Preview
	local state: State = {
		scope = Scope.new(),
		look = look,
		V = V,
		gui = gui,
		isStudio = RunService:IsStudio(),
		arbiter = MoonPreviewRules.arbiter(V.LivePreviewsWide),
		mounted = {},
		stickX = 0,
		serial = 0,
	}
	listen(state)
	return {
		mount = function(frame: GuiObject, spec: Spec, role: Role): Handle
			state.serial += 1
			local scope, sceneScope = life(), life()
			local m: Mounted = {
				id = tostring(state.serial),
				frame = frame,
				spec = spec,
				role = role,
				view = MoonPreviewRules.view(spec, role),
				scope = scope,
				sceneScope = sceneScope,
				clear = 0,
				yaw = card.Yaw,
				live = false,
			}
			state.mounted[m.id] = m
			local handle = handleOf(state, m)
			watch(state, m, handle)
			fill(state, m)
			return handle
		end,
		setMode = function(mode: MoonLayout.Mode)
			apply(state, state.arbiter.setCap(MoonPreviewRules.cap(mode, V)))
		end,
		liveCount = function(): number
			return state.arbiter.count()
		end,
		destroy = function()
			teardown(state)
		end,
	}
end

return MoonPreview
