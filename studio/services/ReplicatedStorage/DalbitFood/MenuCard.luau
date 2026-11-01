--!strict
-- The ordering card (brief 31 6b3-F "ordering cards"): one item as a card, shared by the MENU panel's item list
-- (MenuRows) and the MOON panel's SHOP (ReplicatedStorage.DalbitPlayer.MoonShopTab). It knows no item: the caller gives
-- the item's model builder, its name, what a tap does and fills the card's footer with its own controls or line. In the
-- lift HUD's language: a flush Button-glass card, CornerRadius round, with a ring in a ring role; RowGap inside it the
-- picture (the item's model in a ViewportFrame), its name in one Label row (Primary, cut at its end), then the footer
-- (MenuCardLayout.box). A MENU card (a box made with a text block, a spec with `english`) shows its name at the spec's
-- nameSize, or namePx when MenuCardText shrank it to fit one row (nameWidth wide, so its tag stands after it), and its
-- English line on one row under it (Secondary, Label). Every text
-- through HudText.
-- The picture: built once the card enters the scroller's window (MenuCardLayout.visible), one ViewportFrame a card; the
-- model is built once per key and kept as a template the cards clone. Still at Kit.Food.Menu.Card's three-quarter view
-- (Yaw, Pitch, FieldOfView, Fill: MenuCardLayout.distance, offset); while the cursor or a finger is over the card it
-- turns at TurnSpeed (a RenderStepped connection that lives only while it is over the card) and is back at the still
-- view when it leaves; still for a player with reduce motion on (the attribute Kit.Motion.ReduceMotion). An item with
-- no model shows the caller's fallback, or a plain ringed square (Kit.Food.Menu.GlyphSize, GlyphWeight, Led at LedDim:
-- the menu glyphs' plain square). A builder that errors warns once for its key and shows the fallback.
-- The tap: a clear button over the picture and the name (over the whole card with `wholeCard`, under the footer, whose
-- controls take their own taps).
--
--   MenuCard.new(deps) -> Cards      deps: HudText (ReplicatedStorage.DalbitPlayer.HudText), look (Kit.Display by name),
--                                    Kit (ReplicatedStorage.DalbitShared.Kit), scroller (the ScrollingFrame the cards
--                                    scroll in), player (the local player)
--   cards.box(contentW, columns, footerH, text?) -> MenuCardLayout.Box   a card's boxes, `columns` across contentW
--                                    less a RingWidth either side (`text`: a MENU card's text block, MenuCardLayout.Text)
--   cards.grid(box, columns) -> Frame   an unparented frame across its parent, as tall as its cards, laying them
--                                    `columns` a row RowGap apart, RingWidth in from its edges so no ring is clipped by
--                                    the scroller (the caller parents it)
--   cards.card(grid, box, spec) -> Card   one card in the grid made with `box`, at LayoutOrder spec.order
--   Spec: key (the model's template key), name, order, build () -> Model? (the item's model, parented anywhere),
--         tap () -> (), fallback ((picture: Frame) -> ())?, wholeCard boolean?, english string?, namePx number?,
--         nameWidth number?, nameSize string? (a HudText size; Label without)
--   Card: frame, picture (the caller may lay a mark on it), nameRow (the name's row), name (its TextLabel), footer (the
--         caller's), box, ring(role) (Kit.Display's
--         ring roles)
--   cards.clear()                    every card's connections and pending pictures, ended when the list is made again
--                                    (the caller destroys the frames); the templates stay
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuCard. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuCard.luau in the project folder.
local RunService = game:GetService("RunService")

local MenuCardLayout = require("./MenuCardLayout")
local Scope = require("./Scope")

local MenuCard = {}

local LABEL, BUTTON = "TextLabel", "TextButton" -- HudText's classes
local RING_REST = "Rest" -- Kit.Display's ring role at rest
local PRIMARY, SECONDARY, LABEL_SIZE = "Primary", "Secondary", "Label" -- HudText's role and size names
-- the instances a card is made of
local NAMES = table.freeze({
	Grid = "Cards",
	Card = "Card",
	Picture = "Picture",
	View = "View",
	Camera = "Camera",
	Name = "Name",
	Footer = "Footer",
	English = "English",
	Tap = "Tap",
	Mark = "Mark",
})
-- the properties a card watches to build its picture once it scrolls into view
local PROPS = table.freeze({
	Canvas = "CanvasPosition",
	Window = "AbsoluteWindowSize",
	Position = "AbsolutePosition",
})
local UNDER, OVER = 1, 2 -- ZIndex: the tap under the footer's controls

export type Spec = {
	key: string,
	name: string,
	order: number,
	build: () -> Model?,
	tap: () -> (),
	fallback: ((picture: Frame) -> ())?,
	wholeCard: boolean?,
	english: string?,
	nameSize: string?,
	namePx: number?,
	nameWidth: number?,
}

export type Card = {
	frame: Frame,
	picture: Frame,
	nameRow: Frame,
	name: TextLabel,
	footer: Frame,
	box: MenuCardLayout.Box,
	ring: (role: string) -> (),
}

export type Deps = {
	HudText: any,
	look: (name: string) -> any,
	Kit: any,
	scroller: ScrollingFrame,
	player: Player,
}

export type Cards = {
	box: (contentW: number, columns: number, footerH: number, text: MenuCardLayout.Text?) -> MenuCardLayout.Box,
	grid: (box: MenuCardLayout.Box, columns: number) -> Frame,
	card: (grid: Frame, box: MenuCardLayout.Box, spec: Spec) -> Card,
	clear: () -> (),
}

-- a card waiting for its picture: built once it is in the scroller's window
type View = { camera: Camera?, centre: CFrame?, distance: number }
type Pending = { frame: Frame, picture: Frame, box: MenuCardLayout.Box, spec: Spec, view: View }

local function blank(parent: Instance?, name: string, position: UDim2, size: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Position = position
	f.Size = size
	f.Parent = parent
	return f
end

function MenuCard.new(deps: Deps): Cards
	local HudText, look, Kit, scroller, player = deps.HudText, deps.look, deps.Kit, deps.scroller, deps.player
	local C = Kit.Food.Menu.Card
	local S = { RowGap = look("RowGap"), LabelHeight = look("LabelHeight") }
	local cornerR: number, glyphSize: number = look("CornerRadius"), Kit.Food.Menu.GlyphSize
	local ringWidth: number = look("RingWidth")
	local reduceMotion: string = Kit.Motion.ReduceMotion
	local scope = Scope.new() -- the list's: hovers, watchers, pending pictures
	local templates: { [string]: Model } = {} -- key -> its model
	local modelless: { [string]: boolean } = {} -- the keys whose builder made none
	local warned: { [string]: boolean } = {}
	local pending: { Pending } = {}
	local watching, queued = false, false

	local function corner(inst: GuiObject, radius: UDim)
		local c = Instance.new("UICorner")
		c.CornerRadius = radius
		c.Parent = inst
	end

	-- the plain ringed square of an item with no model
	local function mark(picture: Frame)
		local m = blank(picture, NAMES.Mark, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(glyphSize, glyphSize))
		m.AnchorPoint = Vector2.new(0.5, 0.5)
		corner(m, UDim.new(0, cornerR))
		local line = Instance.new("UIStroke")
		line.Thickness = look("GlyphWeight")
		line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		line.Color = look("Led")
		line.Transparency = look("LedDim")
		line.Parent = m
	end

	-- the template for a key: built once (in pcall: a builder that errors warns once and has none)
	local function template(spec: Spec): Model?
		local t: Model? = templates[spec.key]
		if t ~= nil or modelless[spec.key] == true then
			return t
		end
		local ok, built = pcall(spec.build)
		local model: Model? = if ok then built else nil
		if not ok and not warned[spec.key] then
			warned[spec.key] = true
			warn("MenuCard: the model of " .. spec.key .. " failed to build: " .. tostring(built))
		end
		if model ~= nil then
			model.Parent = nil
			templates[spec.key] = model
		else
			modelless[spec.key] = true
		end
		return model
	end

	-- the camera at `yaw` round the model
	local function aim(view: View, yaw: number)
		local camera, centre = view.camera, view.centre
		if camera == nil or centre == nil then
			return
		end
		local x, y, z = MenuCardLayout.offset(view.distance, yaw, C)
		camera.CFrame = CFrame.lookAt(centre * Vector3.new(x, y, z), centre.Position)
	end

	-- the picture: the template's copy in a ViewportFrame at the still view, or the fallback
	local function build(p: Pending)
		local model = template(p.spec)
		if model == nil then
			if p.spec.fallback ~= nil then
				p.spec.fallback(p.picture)
			else
				mark(p.picture)
			end
			return
		end
		local viewport = Instance.new("ViewportFrame")
		viewport.Name = NAMES.View
		viewport.BackgroundTransparency = 1
		viewport.BorderSizePixel = 0
		viewport.Size = UDim2.fromScale(1, 1)
		local camera = Instance.new("Camera")
		camera.Name = NAMES.Camera
		camera.FieldOfView = C.FieldOfView
		camera.Parent = viewport
		viewport.CurrentCamera = camera
		local copy = model:Clone()
		local box, size = copy:GetBoundingBox()
		copy.Parent = viewport
		viewport.Parent = p.picture
		p.view.camera = camera
		p.view.centre = CFrame.new(box.Position) * copy:GetPivot().Rotation
		p.view.distance = MenuCardLayout.distance(size.X, size.Y, size.Z, p.box.innerW / p.box.pictureH, C)
		aim(p.view, C.Yaw)
	end

	-- every pending card now in the scroller's window gets its picture
	local function check()
		queued = false
		local top = scroller.AbsolutePosition.Y
		local bottom = top + scroller.AbsoluteWindowSize.Y
		for i = #pending, 1, -1 do
			local p = pending[i]
			local y = p.frame.AbsolutePosition.Y
			if p.frame.Parent == nil then
				table.remove(pending, i)
			elseif MenuCardLayout.visible(y, y + p.frame.AbsoluteSize.Y, top, bottom) then
				table.remove(pending, i)
				build(p)
			end
		end
	end
	local function queue()
		if not queued then
			queued = true
			task.defer(check)
		end
	end
	local function watch(inst: Instance, prop: string)
		scope:add(inst:GetPropertyChangedSignal(prop):Connect(queue))
	end

	-- turning while the cursor or a finger is over the card: one RenderStepped connection, only while over it
	local function hover(frame: Frame, tap: GuiButton, view: View)
		local stepping: RBXScriptConnection? = nil
		local function stop()
			if stepping ~= nil then
				stepping:Disconnect()
				stepping = nil
				aim(view, C.Yaw)
			end
		end
		local function start()
			if stepping ~= nil or view.camera == nil or player:GetAttribute(reduceMotion) == true then
				return
			end
			local t0 = os.clock()
			stepping = RunService.RenderStepped:Connect(function()
				aim(view, MenuCardLayout.turn(os.clock() - t0, C))
			end)
		end
		scope:add(stop)
		scope:add(frame.MouseEnter:Connect(start))
		scope:add(frame.MouseLeave:Connect(stop))
		scope:add(tap.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				start()
			end
		end))
		scope:add(tap.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				stop()
			end
		end))
	end

	local function boxOf(
		contentW: number,
		columns: number,
		footerH: number,
		text: MenuCardLayout.Text?
	): MenuCardLayout.Box
		return MenuCardLayout.box(MenuCardLayout.width(contentW - 2 * ringWidth, columns, S), footerH, C, S, text)
	end

	local function grid(box: MenuCardLayout.Box, columns: number): Frame
		local g = blank(nil, NAMES.Grid, UDim2.new(), UDim2.fromScale(1, 0))
		g.AutomaticSize = Enum.AutomaticSize.Y
		local cells = Instance.new("UIGridLayout")
		cells.SortOrder = Enum.SortOrder.LayoutOrder
		cells.FillDirectionMaxCells = columns
		cells.CellSize = UDim2.fromOffset(box.width, box.height)
		cells.CellPadding = UDim2.fromOffset(S.RowGap, S.RowGap)
		cells.Parent = g
		local inset = Instance.new("UIPadding")
		local ring = UDim.new(0, ringWidth)
		inset.PaddingLeft, inset.PaddingRight, inset.PaddingTop, inset.PaddingBottom = ring, ring, ring, ring
		inset.Parent = g
		watch(g, PROPS.Position)
		return g
	end

	local function card(g: Frame, box: MenuCardLayout.Box, spec: Spec): Card
		local frame = blank(g, NAMES.Card, UDim2.new(), UDim2.fromOffset(box.width, box.height))
		frame.LayoutOrder = spec.order
		frame.BackgroundColor3 = look("Button")
		frame.BackgroundTransparency = look("ButtonTransparency")
		corner(frame, UDim.new(0, cornerR))
		local ring = HudText.ring(frame, RING_REST)
		local pad = box.pad
		local picture =
			blank(frame, NAMES.Picture, UDim2.fromOffset(pad, box.pictureY), UDim2.fromOffset(box.innerW, box.pictureH))
		picture.ClipsDescendants = true
		local nameRow =
			blank(frame, NAMES.Name, UDim2.fromOffset(pad, box.nameY), UDim2.fromOffset(box.innerW, box.nameH))
		local nameSize = if spec.nameSize ~= nil then spec.nameSize else LABEL_SIZE
		local name = HudText.new(LABEL, nameRow, { text = spec.name, size = nameSize, role = PRIMARY }) :: TextLabel
		name.Size = if spec.nameWidth ~= nil then UDim2.new(0, spec.nameWidth, 1, 0) else UDim2.fromScale(1, 1)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextTruncate = Enum.TextTruncate.AtEnd
		if spec.namePx ~= nil and spec.namePx ~= name.TextSize then
			HudText.scale(name, spec.namePx / name.TextSize) -- shrunk to fit one row (MenuCardText.name)
		end
		local english = spec.english
		if english ~= nil and box.englishH > 0 then
			local row = blank(
				frame,
				NAMES.English,
				UDim2.fromOffset(pad, box.englishY),
				UDim2.fromOffset(box.innerW, box.englishH)
			)
			local line = HudText.new(LABEL, row, { text = english, size = LABEL_SIZE, role = SECONDARY }) :: TextLabel
			line.Size = UDim2.fromScale(1, 1)
			line.TextXAlignment = Enum.TextXAlignment.Left
			line.TextTruncate = Enum.TextTruncate.AtEnd
		end
		local tap = HudText.new(BUTTON, nil, { text = "" }) :: TextButton
		tap.Name = NAMES.Tap
		tap.AutoButtonColor = false
		tap.BackgroundTransparency = 1
		tap.ZIndex = UNDER
		tap.Size = if spec.wholeCard == true
			then UDim2.fromScale(1, 1)
			else UDim2.fromOffset(box.width, box.englishY + box.englishH)
		tap.Parent = frame
		local footer =
			blank(frame, NAMES.Footer, UDim2.fromOffset(pad, box.footerY), UDim2.fromOffset(box.innerW, box.footerH))
		footer.ZIndex = OVER
		scope:add(tap.Activated:Connect(spec.tap))
		local p: Pending = { frame = frame, picture = picture, box = box, spec = spec, view = { distance = 0 } }
		hover(frame, tap, p.view)
		table.insert(pending, p)
		if not watching then
			watching = true
			watch(scroller, PROPS.Canvas)
			watch(scroller, PROPS.Window)
		end
		queue()
		return {
			frame = frame,
			picture = picture,
			nameRow = nameRow,
			name = name,
			footer = footer,
			box = box,
			ring = function(role: string)
				HudText.ringRole(ring, role)
			end,
		}
	end

	local function clear()
		scope:clean()
		table.clear(pending)
		watching, queued = false, false
	end

	return { box = boxOf, grid = grid, card = card, clear = clear }
end

return table.freeze(MenuCard)
