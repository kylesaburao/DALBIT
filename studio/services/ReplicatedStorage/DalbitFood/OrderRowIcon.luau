--!strict
-- One icon of the order row (brief 71; docs/detail-notes/71/order-row-design.md section 6): a square Frame holding the
-- menu item's own 3D model in a ViewportFrame, a round progress ring round it (AwayRingGui twice: the cooking pass at
-- rest strength and the carry pass lit, over an always-drawn track), and the count badge. The caller mounts the Frame
-- (OrderRowView puts it in the row) and drives it: set() from the rules' numbers each frame, aim() for the slow turn.
-- The model is a template the caller got from MenuCardFood (the one builder); this module clones it into its own
-- viewport and never builds or keeps a model of its own, so a change in FoodModels' output shows here unchanged.
--
--   OrderRowIcon.new(parent, deps) -> Icon
--       deps.Kit     ReplicatedStorage.DalbitShared.Kit
--       deps.side    the icon's side, px in the row's design size
--       deps.model   the item's model template, or nil (the icon shows its ring and badge alone)
--   Icon.root        the square Frame, parented to `parent`
--   Icon.set(fraction, alpha, look, count)
--       fraction 0..1 the ring's fill (OrderRowRules.fraction), alpha 1..0 the icon's opacity (OrderRowRules.alpha),
--       look the phase's look (Look), count the badge's number (shown over 1)
--   Icon.aim(yaw)    the viewport camera round the model at `yaw` degrees (MenuCardLayout.offset's frame)
--   Icon.destroy()
-- Look: lit (the carry colour, else the cooking one), ring (the progress ring's transparency at alpha 1), icon (the
-- model's transparency at alpha 1). Kit values: Food.Menu.Card (the camera), Food.OrderRow (RingFraction, ModelFill, BadgeFraction, Look), Display.RowGap.
-- ModuleScript at ReplicatedStorage.DalbitFood.OrderRowIcon. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/OrderRowIcon.luau in the project folder.
local AwayRingGui = require("./AwayRingGui")
local HudChips = require("../DalbitPlayer/HudChips")
local HudText = require("../DalbitPlayer/HudText")
local MenuCardLayout = require("./MenuCardLayout")
local OrderRowRules = require("./OrderRowRules")

local OrderRowIcon = {}

export type Look = { lit: boolean, ring: number, icon: number }
export type Deps = { Kit: any, side: number, model: Model? }
export type Icon = {
	root: Frame,
	set: (fraction: number, alpha: number, look: Look, count: number) -> (),
	aim: (yaw: number) -> (),
	destroy: () -> (),
}

local CLEAR, CENTRE = 1, 0.5
local NAME = table.freeze({
	Slot = "OrderIcon",
	Track = "Track",
	Rest = "RestRing",
	Lit = "LitRing",
	View = "View",
	Camera = "Camera",
	Badge = "Count",
	Backing = "Backing",
})
local FULL = 1 -- the track's fill
-- the viewport sits inside the ring: the ring's width on each side and again as a gap
local INSET_RINGS = 2

-- a transparency `base` scaled by an icon's opacity `alpha`
local function faded(base: number, alpha: number): number
	return 1 - (1 - base) * alpha
end

-- a full-size clear Frame in `parent`, named
local function holder(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = parent
	return f
end

local function strokesOf(frame: Frame): { UIStroke }
	local out: { UIStroke } = {}
	for _, d in frame:GetDescendants() do
		if d:IsA("UIStroke") then
			table.insert(out, d)
		end
	end
	return out
end

local function setStrokes(strokes: { UIStroke }, transparency: number)
	for _, s in strokes do
		s.Transparency = transparency
	end
end

function OrderRowIcon.new(parent: Instance, deps: Deps): Icon
	local Kit = deps.Kit
	local R = Kit.Food.OrderRow
	local C, L = Kit.Food.Menu.Card, R.Look
	local side = deps.side
	local width = R.RingFraction * side
	local cameraC = { FieldOfView = C.FieldOfView, Fill = R.ModelFill }
	local root = Instance.new("Frame")
	root.Name = NAME.Slot
	root.BackgroundTransparency = CLEAR
	root.BorderSizePixel = 0
	root.Size = UDim2.fromOffset(side, side)
	root.Parent = parent

	local trackHolder = holder(root, NAME.Track)
	AwayRingGui.build(trackHolder, side, width, L.Colour).apply(OrderRowRules.fillHalves(FULL))
	local trackStrokes = strokesOf(trackHolder)
	local restHolder = holder(root, NAME.Rest)
	local rest = AwayRingGui.build(restHolder, side, width, L.Colour)
	local restStrokes = strokesOf(restHolder)
	local litHolder = holder(root, NAME.Lit)
	local lit = AwayRingGui.build(litHolder, side, width, L.LitColour)
	local litStrokes = strokesOf(litHolder)

	local backing = Instance.new("Frame")
	backing.Name = NAME.Backing
	backing.BorderSizePixel = 0
	backing.BackgroundColor3 = L.Backing
	backing.AnchorPoint = Vector2.new(CENTRE, CENTRE)
	backing.Position = UDim2.fromScale(CENTRE, CENTRE)
	backing.Size = UDim2.new(1, -2 * width, 1, -2 * width)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(CENTRE, 0)
	round.Parent = backing
	backing.Parent = root

	local viewport: ViewportFrame? = nil
	local camera: Camera? = nil
	local centre: CFrame? = nil
	local distance = 0
	if deps.model ~= nil then
		local inset = INSET_RINGS * width
		local view = Instance.new("ViewportFrame")
		view.Name = NAME.View
		view.BackgroundTransparency = CLEAR
		view.BorderSizePixel = 0
		view.AnchorPoint = Vector2.new(CENTRE, CENTRE)
		view.Position = UDim2.fromScale(CENTRE, CENTRE)
		view.Size = UDim2.new(1, -2 * inset, 1, -2 * inset)
		local cam = Instance.new("Camera")
		cam.Name = NAME.Camera
		cam.FieldOfView = C.FieldOfView
		cam.Parent = view
		view.CurrentCamera = cam
		local copy = deps.model:Clone()
		local box, size = copy:GetBoundingBox()
		copy.Parent = view
		view.Parent = root
		viewport, camera = view, cam
		centre = CFrame.new(box.Position) * copy:GetPivot().Rotation
		distance = MenuCardLayout.distance(size.X, size.Y, size.Z, 1, cameraC)
	end

	local badge = HudChips.chip(
		root,
		{ text = "", face = HudText.Face.World, size = HudText.Size.Control, height = R.BadgeFraction * side }
	)
	badge.root.Name = NAME.Badge
	badge.root.AnchorPoint = Vector2.new(1, 1)
	badge.root.Position = UDim2.new(1, -Kit.Display.RowGap, 1, -Kit.Display.RowGap)
	badge.root.Visible = false
	local shownCount = 0

	local icon = {} :: Icon
	icon.root = root
	function icon.set(fraction: number, alpha: number, look: Look, count: number)
		local halves = OrderRowRules.fillHalves(fraction)
		rest.apply(halves)
		lit.apply(halves)
		restHolder.Visible, litHolder.Visible = not look.lit, look.lit
		backing.BackgroundTransparency = faded(L.BackingTransparency, alpha)
		setStrokes(trackStrokes, faded(L.Track, alpha))
		setStrokes(restStrokes, faded(look.ring, alpha))
		setStrokes(litStrokes, faded(look.ring, alpha))
		if viewport ~= nil then
			viewport.ImageTransparency = faded(look.icon, alpha)
		end
		if count ~= shownCount then
			shownCount = count
			HudChips.text(badge, tostring(count))
		end
		badge.root.Visible = count > 1 and alpha >= 1
	end
	function icon.aim(yaw: number)
		if camera == nil or centre == nil then
			return
		end
		local x, y, z = MenuCardLayout.offset(distance, yaw, C)
		camera.CFrame = CFrame.lookAt(centre * Vector3.new(x, y, z), centre.Position)
	end
	function icon.destroy()
		rest.destroy()
		lit.destroy()
		root:Destroy()
	end
	icon.aim(C.Yaw)
	return icon
end

return OrderRowIcon
