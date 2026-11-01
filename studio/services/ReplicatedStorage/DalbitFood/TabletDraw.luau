--!strict
-- Draws the table tablet's screen (brief 36 panel 12 and answer 18) on this client: TabletScreen.content placed by
-- TabletLayout across the landscape screen, on a SurfaceGui of this client's own on the tablet's lit Screen part (its
-- Top face). A brass frame rings the screen FrameInset in (Kit.Food.Tablet.FrameColor, Kit.Display.RingWidth thick,
-- FrameRadius round). In-world, so the type is the house sign type (PlaceWorldText) and the sizes are the spacing
-- system's px at the screen's own pixels per stud (TabletLayout.pixelsPerStud over the measured words: every tablet's
-- text one size). The header row's wordmark stands at its left and TABLE n at its right, quiet; MENU is a lit button
-- (Kit.Display's button face, its lit ring); the hint and the order line are quiet (the line cut at its end when it is
-- longer than the block); the message and the figure are lit. While it shows, the screen's faint menu rows are hidden
-- (no text over them).
-- The drawing seam: the glyph comes from the dependency `icon` (the shared drawn icon set, ReplicatedStorage.
-- DalbitPlayer.HudIcons, mapped from TabletScreen.GLYPH by the caller) at `glyphSize` px. With no `icon` the glyph's
-- column is left out and the words take the body: this module draws no glyph of its own.
--
--   TabletDraw.sizes(kit, deps) -> Fit   the layout's sizes and the widest fixed word (Fit: { S, widest }), once per
--                                     client. The button is Kit.Display.RowActionWidth wide; until Kit has it, as wide
--                                     as MENU and a chip's padding (warned once)
--   TabletDraw.new(screen, parent, kit, deps, fit) -> Drawn   screen: the tablet's Screen part; parent: the player's
--                                     PlayerGui (the SurfaceGui is adorned to the screen); kit: Kit; deps: { icon?,
--                                     glyphSize? }; fit: TabletDraw.sizes' result
--   drawn.show(content)               draws `content` (TabletScreen.Content), replacing what was there
--   drawn.destroy()                   removes the SurfaceGui and brings the faint rows back
-- Values: Kit.Food.Tablet (GuiName, FrameColor, FrameInset, FrameRadius, FramePadding, Gap, FigureSize, FigureHeight,
-- MessageHeight and the words), Kit.Food.Models.Tablet.RowTransparency, Kit.Detail.SIGN_FONT (measuring), Kit.Display
-- (RowActionWidth, ChipPaddingX, Unit, LabelHeight, LabelTextSize, ChipHeight, ChipTextSize, MessageTextSize, Button,
-- ButtonTransparency, RingLit, RingLitTransparency, RingWidth).
-- ModuleScript at ReplicatedStorage.DalbitFood.TabletDraw. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TabletDraw.luau in the project folder.
local FoodModelKit = require("./FoodModelKit")
local PlaceWorldText = require("./PlaceWorldText")
local TabletLayout = require("./TabletLayout")
local TabletScreen = require("./TabletScreen")

local TabletDraw = {}

export type Icon = (parent: GuiObject, glyph: TabletScreen.Glyph, px: number) -> GuiObject
export type Deps = { icon: Icon?, glyphSize: number? }
export type Fit = { S: TabletLayout.Sizes, widest: number }
export type Drawn = { show: (TabletScreen.Content) -> (), destroy: () -> () }

local PART, ROLE = TabletLayout.PART, PlaceWorldText.ROLE
local CONTENT_NAME, FRAME_NAME = "Content", "Frame"
local ROUND = UDim.new(0.5, 0)
local CLEAR = 1

-- the lit button's width: the row action's (Kit.Display.RowActionWidth); until Kit has it, MENU's width and a chip's
-- padding, on the grid, with a warning
local function buttonWidth(kit: any, measure: (string, number) -> number): number
	local T, D = kit.Food.Tablet, kit.Display
	if type(D.RowActionWidth) == "number" then
		return D.RowActionWidth
	end
	warn("TabletDraw: Kit.Display.RowActionWidth is missing; the MENU button is sized from its word")
	return math.ceil((measure(T.Menu, D.ChipTextSize) + 2 * D.ChipPaddingX) / D.Unit) * D.Unit
end

function TabletDraw.sizes(kit: any, deps: Deps): Fit
	local T, D = kit.Food.Tablet, kit.Display
	local function measure(text: string, px: number): number
		return PlaceWorldText.width(text, px, kit.Detail.SIGN_FONT)
	end
	local buttonW = buttonWidth(kit, measure)
	local S: TabletLayout.Sizes = {
		frameInset = T.FrameInset,
		edge = T.FrameInset + D.RingWidth + T.FramePadding,
		headerH = D.LabelHeight,
		gap = T.Gap,
		glyph = if deps.icon ~= nil then deps.glyphSize else nil,
		buttonW = buttonW,
		buttonH = D.ChipHeight,
		hintH = D.LabelHeight,
		messageH = T.MessageHeight,
		subH = D.LabelHeight,
		figureH = T.FigureHeight,
	}
	-- the words every screen shows whatever the order: the order line is cut to the block instead
	local widest = math.max(
		buttonW,
		measure(T.TapToOrder, D.LabelTextSize),
		measure(T.OnItsWay, D.MessageTextSize),
		measure(T.ThankYou, D.MessageTextSize),
		measure(T.Total, T.FigureSize)
	)
	return { S = S, widest = widest }
end

-- the faint menu rows set in the screen's face: hidden while the screen shows, back when it goes
local function rows(screen: BasePart, kit: any, hidden: boolean)
	local tablet = screen.Parent
	if tablet == nil then
		return
	end
	for _, row in tablet:GetChildren() do
		if row.Name == FoodModelKit.PART.ScreenRow and row:IsA("BasePart") then
			row.Transparency = if hidden then CLEAR else kit.Food.Models.Tablet.RowTransparency
		end
	end
end

-- the brass frame round the screen's content: a clear rounded Frame with its ring
local function frameRing(gui: Instance, rect: TabletLayout.Rect, kit: any)
	local T, D = kit.Food.Tablet, kit.Display
	local f = Instance.new("Frame")
	f.Name = FRAME_NAME
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(rect.x, rect.y)
	f.Size = UDim2.fromOffset(rect.w, rect.h)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, T.FrameRadius)
	corner.Parent = f
	local ring = Instance.new("UIStroke")
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Color = T.FrameColor
	ring.Thickness = D.RingWidth
	ring.Parent = f
	f.Parent = gui
end

function TabletDraw.new(screen: BasePart, parent: Instance, kit: any, deps: Deps, fit: Fit): Drawn
	local T, D = kit.Food.Tablet, kit.Display
	local S = fit.S
	local pps = TabletLayout.pixelsPerStud(screen.Size.X, screen.Size.Z, S, fit.widest)
	local w, h = screen.Size.X * pps, screen.Size.Z * pps
	local gui = Instance.new("SurfaceGui")
	gui.Name = T.GuiName
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.ResetOnSpawn = false
	gui.Adornee = screen
	gui.Parent = parent
	frameRing(gui, TabletLayout.place({}, w, h, S).frame, kit)
	local warned = false
	local content: Frame? = nil

	-- a box of the layout as a clear Frame
	local function frame(into: Instance, box: TabletLayout.Box): Frame
		local f = Instance.new("Frame")
		f.Name = box.part
		f.BackgroundTransparency = CLEAR
		f.BorderSizePixel = 0
		f.Position = UDim2.fromOffset(box.x, box.y)
		f.Size = UDim2.fromOffset(box.w, box.h)
		f.Parent = into
		return f
	end

	-- the lit MENU button: the button face, fully round, its lit ring, its word lit
	local function button(f: Frame, text: string)
		f.BackgroundColor3 = D.Button
		f.BackgroundTransparency = D.ButtonTransparency
		local corner = Instance.new("UICorner")
		corner.CornerRadius = ROUND
		corner.Parent = f
		local ring = Instance.new("UIStroke")
		ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		ring.Color = D.RingLit
		ring.Transparency = D.RingLitTransparency
		ring.Thickness = D.RingWidth
		ring.Parent = f
		PlaceWorldText.new(f, D, { text = text, px = D.ChipTextSize })
	end

	-- one part's drawing in its box
	local function part(f: Frame, box: TabletLayout.Box, c: TabletScreen.Content)
		local p = box.part
		if p == PART.Wordmark then
			PlaceWorldText.new(
				f,
				D,
				{ text = c.wordmark, px = D.LabelTextSize, role = ROLE.Secondary, align = Enum.TextXAlignment.Left }
			)
		elseif p == PART.TableName and c.tableName ~= nil then
			PlaceWorldText.new(
				f,
				D,
				{ text = c.tableName, px = D.LabelTextSize, role = ROLE.Secondary, align = Enum.TextXAlignment.Right }
			)
		elseif p == PART.Glyph and c.glyph ~= nil and deps.icon ~= nil then
			deps.icon(f, c.glyph, box.w)
		elseif p == PART.Button and c.button ~= nil then
			button(f, c.button)
		elseif p == PART.Hint and c.hint ~= nil then
			PlaceWorldText.new(f, D, { text = c.hint, px = D.LabelTextSize, role = ROLE.Secondary })
		elseif p == PART.Message and c.message ~= nil then
			PlaceWorldText.new(f, D, { text = c.message, px = D.MessageTextSize })
		elseif p == PART.Sub and c.sub ~= nil then
			PlaceWorldText.new(f, D, { text = c.sub, px = D.LabelTextSize, role = ROLE.Secondary })
		elseif p == PART.Figure and c.figure ~= nil then
			PlaceWorldText.new(f, D, { text = c.figure, px = T.FigureSize })
		end
	end

	local drawn = {} :: Drawn
	function drawn.show(c: TabletScreen.Content)
		if content ~= nil then
			content:Destroy()
		end
		local into = Instance.new("Frame")
		into.Name = CONTENT_NAME
		into.BackgroundTransparency = CLEAR
		into.BorderSizePixel = 0
		into.Size = UDim2.fromScale(1, 1)
		local placed = TabletLayout.place(c, w, h, S)
		if not placed.fits and not warned then
			warned = true
			warn("TabletDraw: " .. screen:GetFullName() .. ": the " .. c.screen .. " screen is taller than its body")
		end
		for _, box in placed.boxes do
			part(frame(into, box), box, c)
		end
		into.Parent = gui
		content = into
		rows(screen, kit, true)
	end
	function drawn.destroy()
		gui:Destroy()
		content = nil
		rows(screen, kit, false)
	end
	return drawn
end

return TabletDraw
