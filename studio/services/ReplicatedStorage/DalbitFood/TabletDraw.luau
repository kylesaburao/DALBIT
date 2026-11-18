--!strict
-- Draws the table tablet's screen (brief 36 panel 12 and answer 18) on this client: TabletScreen.content placed by
-- TabletLayout across the landscape screen, on a SurfaceGui of this client's own on the tablet's lit Screen part (its
-- Top face). A Top face's canvas runs its width along the part's local Z (the screen's short side), so everything is
-- drawn in one root Frame the layout's size, centred on the canvas and turned a quarter (TabletLayout.topFace): the
-- layout lies along the screen's long side (local X), its top up the slab (local -Z), filling the face. A brass frame
-- rings the screen FrameInset in (Kit.Food.Tablet.FrameColor, Kit.Display.RingWidth thick, FrameRadius round).
-- In-world, so every text is HudText's in the world face (HudText.Face.World: LabelFont), and the sizes are the spacing
-- system's px at the screen's own pixels per stud (TabletLayout.pixelsPerStud over the measured
-- words: every tablet's text one size); the figure is HudText's Title size scaled to FigureSize. The header row's wordmark stands at its left and TABLE n at its right, quiet; MENU is a lit button
-- (HudChips' lit row action, RowActionWidth wide, its label in the world face; a drawing only, not clickable: the
-- tablet's prompt opens the MENU panel); the hint and the order line are quiet (the line cut at its end when it is
-- longer than the block); the message and the figure are lit. While it shows, the screen's faint menu rows are hidden
-- (no text over them).
-- A summary page's rows (the Rows part, brief 74 item 13) are SummaryRows', a Fusion subtree in the box: the label quiet
-- at its left, the value lit at its right, Kit.Display.LabelHeight tall, RowGap apart. Everything else here is hand-built
-- Instances: the frame, the header, the glyph, the button and the message, figure and lines.
-- The glyph comes from the dependency `icon` (TabletScreenClient passes the shared drawn icon set, ReplicatedStorage.
-- DalbitPlayer.HudIcons, mapped from TabletScreen.GLYPH) at `glyphSize` px. With no `icon` the glyph's column is left
-- out and the words take the body: this module draws no glyph of its own.
--
--   TabletDraw.sizes(kit, deps) -> Fit   the layout's sizes and the widest fixed word (Fit: { S, widest }), once per
--                                     client (it measures through HudText.width, which yields). The button is
--                                     Kit.Display.RowActionWidth wide; a summary page is Kit.Food.Eat.Summary.PageRows rows
--   TabletDraw.new(screen, parent, kit, deps, fit) -> Drawn   screen: the tablet's Screen part; parent: the player's
--                                     PlayerGui (the SurfaceGui is adorned to the screen); kit: Kit; deps: { icon?,
--                                     glyphSize? }; fit: TabletDraw.sizes' result
--   drawn.show(content)               draws `content` (TabletScreen.Content), replacing what was there
--   drawn.destroy()                   removes the SurfaceGui and brings the faint rows back
-- Values: Kit.Food.Eat.Summary.PageRows, Kit.Food.Tablet (GuiName, FrameColor, FrameInset, FrameRadius, FramePadding, Gap, FigureSize, FigureHeight,
-- MessageHeight and the words), Kit.Food.Models.Tablet.RowTransparency, Kit.Display (RowActionWidth, LabelHeight,
-- ChipHeight, TitleTextSize, RingWidth).
-- ModuleScript at ReplicatedStorage.DalbitFood.TabletDraw. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TabletDraw.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FoodModelKit = require("./FoodModelKit")
local Fusion = require("../Packages/Fusion")
local TabletLayout = require("./TabletLayout")
local SummaryRows = require("./SummaryRows")
local TabletScreen = require("./TabletScreen")

-- the player system's folder, its text helper and its shared chips, by name (their one definition here)
local PLAYER =
	table.freeze({ Folder = "DalbitPlayer", HudText = "HudText", HudChips = "HudChips", HudNames = "HudNames" })
type HudTextT = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
type HudChipsT = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips))
type HudNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.HudNames))
local playerFolder = ReplicatedStorage:WaitForChild(PLAYER.Folder)
local HudText = require(playerFolder:WaitForChild(PLAYER.HudText)) :: HudTextT
local HudChips = require(playerFolder:WaitForChild(PLAYER.HudChips)) :: HudChipsT
local HudNames = require(playerFolder:WaitForChild(PLAYER.HudNames)) :: HudNamesT

local TabletDraw = {}

-- glyph: one of TabletScreen.GLYPH
export type Icon = (parent: GuiObject, glyph: string, px: number) -> GuiObject
export type Deps = { icon: Icon?, glyphSize: number? }
export type Fit = { S: TabletLayout.Sizes, widest: number }
export type Drawn = { show: (TabletScreen.Content) -> (), destroy: () -> () }

local PART = TabletLayout.PART
local Role, Size = HudText.Role, HudText.Size
local CONTENT_NAME, FRAME_NAME, ROOT_NAME = "Content", "Frame", "Root"
local CLEAR = 1
local CENTRE = Vector2.new(0.5, 0.5)

-- a world text's width at a HudText size, scaled by `scale` (the figure's FigureSize over TitleTextSize)
local function measure(text: string, size: string, scale: number?): number
	return HudText.width(text, size, nil, HudText.Face.World) * (if scale ~= nil then scale else 1)
end

function TabletDraw.sizes(kit: any, deps: Deps): Fit
	local T, D = kit.Food.Tablet, kit.Display
	local S = TabletLayout.sizes(T, D, if deps.icon ~= nil then deps.glyphSize else nil, kit.Food.Eat.Summary.PageRows)
	-- the words every screen shows whatever the order: the order line is cut to the block instead
	local widest = math.max(
		D.RowActionWidth,
		measure(T.TapToOrder, Size.Label),
		measure(T.OnItsWay, Size.Message),
		measure(T.ThankYou, Size.Message),
		measure(T.Total, Size.Title, T.FigureSize / D.TitleTextSize)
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
	-- the landscape layout's root, turned onto the Top face's canvas
	local face = TabletLayout.topFace(w, h)
	local root = Instance.new("Frame")
	root.Name = ROOT_NAME
	root.BackgroundTransparency = CLEAR
	root.BorderSizePixel = 0
	root.AnchorPoint = CENTRE
	root.Position = UDim2.fromOffset(face.cx, face.cy)
	root.Size = UDim2.fromOffset(face.w, face.h)
	root.Rotation = face.rotation
	root.Parent = gui
	frameRing(root, TabletLayout.place({}, w, h, S).frame, kit)
	local warned = false
	local content: Frame? = nil
	local contentScope: Fusion.Scope<typeof(Fusion)>? = nil -- the Fusion subtrees of the content drawn now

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

	-- a world text filling its box, one row, cut at its end
	local function words(f: Frame, text: string, size: string, role: string, align: Enum.TextXAlignment?): TextLabel
		local label =
			HudText.new("TextLabel", f, { text = text, size = size, role = role, face = HudText.Face.World }) :: TextLabel
		label.Size = UDim2.fromScale(1, 1)
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.TextXAlignment = if align ~= nil then align else Enum.TextXAlignment.Center
		return label
	end

	-- the lit MENU button: HudChips' lit row action (RowActionWidth by ChipHeight, the box's own size) with its label in
	-- the world face; a drawing, so it takes no input (the tablet's prompt opens the MENU panel)
	local function button(f: Frame, text: string)
		local chip = HudChips.chip(f, {
			kind = HudNames.ChipKind.RowAction,
			state = HudNames.State.Lit,
			text = text,
			face = HudText.Face.World,
		})
		chip.root.Interactable = false
	end

	-- a summary page's rows (a Fusion subtree) in their box
	local function summaryRows(scope: Fusion.Scope<typeof(Fusion)>, f: Frame, entries: { TabletScreen.Row })
		local drawn = SummaryRows.Rows(scope, { rows = entries, rowHeight = D.LabelHeight, gap = D.RowGap })
		drawn.Parent = f
	end

	-- one part's drawing in its box
	local function part(scope: Fusion.Scope<typeof(Fusion)>, f: Frame, box: TabletLayout.Box, c: TabletScreen.Content)
		local p = box.part
		if p == PART.Wordmark then
			words(f, c.wordmark, Size.Label, Role.Secondary, Enum.TextXAlignment.Left)
		elseif p == PART.TableName and c.tableName ~= nil then
			words(f, c.tableName, Size.Label, Role.Secondary, Enum.TextXAlignment.Right)
		elseif p == PART.Glyph and c.glyph ~= nil and deps.icon ~= nil then
			deps.icon(f, c.glyph, box.w)
		elseif p == PART.Button and c.button ~= nil then
			button(f, c.button)
		elseif p == PART.Hint and c.hint ~= nil then
			words(f, c.hint, Size.Label, Role.Secondary)
		elseif p == PART.Message and c.message ~= nil then
			words(f, c.message, Size.Message, Role.Primary)
		elseif p == PART.Sub and c.sub ~= nil then
			words(f, c.sub, Size.Label, Role.Secondary)
		elseif p == PART.Rows and c.rows ~= nil then
			summaryRows(scope, f, c.rows)
		elseif p == PART.Figure and c.figure ~= nil then
			HudText.scale(words(f, c.figure, Size.Title, Role.Primary), T.FigureSize / D.TitleTextSize)
		end
	end

	local drawn = {} :: Drawn
	function drawn.show(c: TabletScreen.Content)
		if content ~= nil then
			content:Destroy()
		end
		if contentScope ~= nil then
			Fusion.doCleanup(contentScope)
		end
		local scope = Fusion.scoped(Fusion)
		contentScope = scope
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
			part(scope, frame(into, box), box, c)
		end
		into.Parent = root
		content = into
		rows(screen, kit, true)
	end
	function drawn.destroy()
		if contentScope ~= nil then
			Fusion.doCleanup(contentScope)
			contentScope = nil
		end
		gui:Destroy()
		content = nil
		rows(screen, kit, false)
	end
	return drawn
end

return TabletDraw
