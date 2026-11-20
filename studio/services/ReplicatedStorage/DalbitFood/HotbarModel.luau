--!strict
-- A hotbar slot's 3D model (brief 37 answers 9, 42, 53, 146): the carried Tool's own visible parts, copied into a
-- ViewportFrame and seen as the menu cards see their models (MenuCard's view: MenuCardLayout.distance, offset and turn
-- on Kit.Food.Menu.Card's Yaw, Pitch, FieldOfView, Fill and TurnSpeed). A whole item's copy is the Tool's, so it shows
-- what the server shows: food smaller after a bite, a glass's drink lower after a sip (answer 53). A portion tool (its
-- copy rides a utensil: a part carries deps.utensil) shows its item's MENU model instead, deps.menu(the Tool's Name, its
-- item key), when the item has one (HotbarItem.menuPicture; answer 146), else its own copy. It is drawn again (once a
-- frame at most, deferred) whenever the Tool's parts or attributes change, or a dressed model in it shows another stage
-- (its deps.stage attribute: a bite's restage only shows and hides its meshes).
-- Still at the three-quarter view; it turns while `turn(true)` holds (the slot's hover, a finger on it), one
-- RenderStepped connection alive only then, and never for a player with reduce motion on (Kit.Motion.ReduceMotion).
-- The copy keeps only what draws: every BasePart of the Tool that isn't fully clear and isn't its utensil (a part with
-- the deps.utensil attribute set, Kit.Food.Tools.UtensilAttribute: the item alone, not its chopsticks or spoon),
-- anchored, with its meshes, decals and appearances; scripts and nested parts are dropped from each copy (a nested part
-- is copied on its own). The copy is seen in the item's own frame (HotbarItem.frame): the Tool's Handle's when it has
-- one, else its held copy's pivot (the Tool's child Model named deps.held), else, warned once per picture, the copy's
-- bounding box. The copy is moved so that frame sits at the origin before it is measured and framed, so every equip
-- and every put-away shows the item in the same pose, at the card view's Yaw and Pitch, however the hand left it.
--
--   HotbarModel.new(picture, deps) -> Picture   a clear ViewportFrame filling `picture`
--       deps.view           Kit.Food.Menu.Card (the card view's values)
--       deps.player         the LocalPlayer (its reduce motion attribute)
--       deps.reduceMotion   Kit.Motion.ReduceMotion, the attribute's name
--       deps.utensil        Kit.Food.Tools.UtensilAttribute, the attribute that marks a part left out
--       deps.held           Kit.Food.Eat.HeldName, the name of the Tool's held copy (its pivot is the item's frame)
--       deps.stage          Kit.Food.Mesh.StageAttribute, the stage a dressed model in the Tool shows
--       deps.menu(key)      the MENU model of the item with that key, a new copy each call (nil: the item has none)
--       deps.onBuilt(has)   called after each copy: whether the Tool had anything to draw (the slot shows a glyph if not)
--   model.show(tool)        copies `tool` now and follows its changes (replacing any Tool shown before)
--   model.turn(on)          turning on hover, or back at the still view
--   model.strength(share)   the model's strength, a share of full (HotbarRing.Ring's model)
--   model.destroy()         every connection ended and the viewport gone
-- ModuleScript at ReplicatedStorage.DalbitFood.HotbarModel. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HotbarModel.luau in the project folder.
local RunService = game:GetService("RunService")

local HotbarItem = require("./HotbarItem")
local MenuCardLayout = require("./MenuCardLayout")
local Scope = require("./Scope")

local HotbarModel = {}

-- the instances made here, and Roblox's own names read
local NAMES = table.freeze({ View = "View", Camera = "Camera", Copy = "Copy", Handle = "Handle" })
local CLASS = table.freeze({
	Part = "BasePart",
	Script = "LuaSourceContainer",
	Joint = "JointInstance",
	Constraint = "Constraint",
	Model = "Model",
})
local CLEAR = 1 -- a Transparency or ImageTransparency of 1: nothing drawn
local SQUARE = 1 -- the picture's width over its height: a slot's picture is square

export type View = {
	FieldOfView: number,
	Yaw: number,
	Pitch: number,
	Fill: number,
	TurnSpeed: number,
}

export type Deps = {
	view: View,
	player: Player,
	reduceMotion: string,
	utensil: string,
	held: string,
	stage: string,
	menu: (key: string) -> Model?,
	onBuilt: (has: boolean) -> (),
}

-- the warnings one picture has given
type Warned = { box: boolean }

export type Picture = {
	show: (tool: Tool) -> (),
	turn: (on: boolean) -> (),
	strength: (share: number) -> (),
	destroy: () -> (),
}

-- a drawing copy of one part: nothing that runs, joins or nests
local function copyOf(part: BasePart): BasePart?
	local c: BasePart? = part:Clone() -- nil for a part that isn't Archivable: it isn't drawn
	if c == nil then
		return nil
	end
	for _, d in c:GetDescendants() do
		if d:IsA(CLASS.Part) or d:IsA(CLASS.Script) or d:IsA(CLASS.Joint) or d:IsA(CLASS.Constraint) then
			d:Destroy()
		end
	end
	c.Anchored = true
	return c
end

-- the Tool's drawing copy in the item's frame (HotbarItem.frame, at the origin), its centre and its size (nil when
-- nothing in it draws), and whether it rides a utensil (a portion tool)
local function build(tool: Tool, utensil: string, held: string, warned: Warned): (Model?, CFrame?, Vector3?, boolean)
	local copy = Instance.new("Model")
	copy.Name = NAMES.Copy
	local any, portion = false, false
	for _, d in tool:GetDescendants() do
		local isUtensil = d:GetAttribute(utensil) == true
		portion = portion or (isUtensil and d:IsA(CLASS.Part))
		if d:IsA(CLASS.Part) and (d :: BasePart).Transparency < CLEAR and not isUtensil then
			local c = copyOf(d :: BasePart)
			if c ~= nil then
				c.Parent = copy
				any = true
			end
		end
	end
	if not any then
		copy:Destroy()
		return nil, nil, nil, portion
	end
	local found = tool:FindFirstChild(NAMES.Handle)
	local handle = if found ~= nil and found:IsA(CLASS.Part) then (found :: BasePart).CFrame else nil
	local carried = tool:FindFirstChild(held)
	local pivot = if carried ~= nil and carried:IsA(CLASS.Model) then (carried :: Model):GetPivot() else nil
	local frame, why = HotbarItem.frame(handle, pivot, (copy:GetBoundingBox()))
	if why ~= nil and not warned.box then
		warned.box = true
		warn("HotbarModel: " .. tool.Name .. ": " .. why)
	end
	-- the item's frame at the origin: the copy's place in the world no longer shows
	copy.WorldPivot = frame
	copy:PivotTo(CFrame.identity)
	local box, size = copy:GetBoundingBox()
	return copy, CFrame.new(box.Position), size, portion
end

-- a menu model's centre and size, turned as its bounding box
local function framed(model: Model): (Model, CFrame, Vector3)
	local box, size = model:GetBoundingBox()
	return model, CFrame.new(box.Position) * box.Rotation, size
end

function HotbarModel.new(picture: Frame, deps: Deps): Picture
	local C = deps.view
	local scope = Scope.new() -- the model's whole life
	local watching = Scope.new() -- the shown Tool's signals
	local staged = Scope.new() -- the stage signals of the dressed models in the Tool as last drawn
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = NAMES.View
	viewport.BackgroundTransparency = CLEAR
	viewport.BorderSizePixel = 0
	viewport.Size = UDim2.fromScale(1, 1)
	local camera = Instance.new("Camera")
	camera.Name = NAMES.Camera
	camera.FieldOfView = C.FieldOfView
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.Parent = picture
	scope:add(viewport)

	local copy: Model? = nil
	local centre: CFrame? = nil
	local distance = 0
	local yaw = C.Yaw
	local tool: Tool? = nil
	local queued = false
	local stepping: RBXScriptConnection? = nil
	local warned: Warned = { box = false }

	local rebuild: () -> ()

	local function aim()
		if centre == nil then
			return
		end
		local x, y, z = MenuCardLayout.offset(distance, yaw, C)
		camera.CFrame = CFrame.lookAt((centre :: CFrame) * Vector3.new(x, y, z), (centre :: CFrame).Position)
	end

	local function queue()
		if not queued then
			queued = true
			task.defer(rebuild)
		end
	end

	-- each dressed model in the Tool (one carrying deps.stage) draws again when its stage changes
	local function watchStages(shown: Tool)
		staged:clean()
		for _, d in shown:GetDescendants() do
			if d:IsA(CLASS.Model) and d:GetAttribute(deps.stage) ~= nil then
				staged:add(d:GetAttributeChangedSignal(deps.stage):Connect(queue))
			end
		end
	end

	rebuild = function()
		queued = false
		if copy ~= nil then
			copy:Destroy()
			copy = nil
		end
		local shown = tool
		if shown == nil or shown.Parent == nil then
			staged:clean()
			return
		end
		watchStages(shown)
		local made, at, size, portion = build(shown, deps.utensil, deps.held, warned)
		local menu = HotbarItem.menuPicture(portion, shown.Name, deps.menu)
		if menu ~= nil then
			if made ~= nil then
				made:Destroy()
			end
			made, at, size = framed(menu)
		end
		if made ~= nil and at ~= nil and size ~= nil then
			copy, centre = made, at
			distance = MenuCardLayout.distance(size.X, size.Y, size.Z, SQUARE, C)
			made.Parent = viewport
			aim()
		end
		deps.onBuilt(made ~= nil)
	end

	local model = {} :: Picture

	function model.show(t: Tool)
		watching:clean()
		tool = t
		watching:add(t.DescendantAdded:Connect(queue))
		watching:add(t.DescendantRemoving:Connect(queue))
		watching:add(t.AttributeChanged:Connect(queue))
		rebuild()
	end

	function model.turn(on: boolean)
		if not on or deps.player:GetAttribute(deps.reduceMotion) == true then
			if stepping ~= nil then
				stepping:Disconnect()
				stepping = nil
			end
			yaw = C.Yaw
			aim()
			return
		end
		if stepping ~= nil then
			return
		end
		local t0 = os.clock()
		stepping = RunService.RenderStepped:Connect(function()
			yaw = MenuCardLayout.turn(os.clock() - t0, C)
			aim()
		end)
	end

	function model.strength(share: number)
		viewport.ImageTransparency = CLEAR - math.clamp(share, 0, 1)
	end

	function model.destroy()
		model.turn(false)
		watching:clean()
		staged:clean()
		tool = nil
		scope:clean()
	end

	return model
end

return table.freeze(HotbarModel)
