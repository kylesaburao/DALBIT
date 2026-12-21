--!strict
-- Mount the landscape tablet on its Screen part's Top face. TabletFace owns
-- each content page. Restoring the physical menu lines belongs to this mount.
local FoodModelKit = require("./FoodModelKit")
local Fusion = require("../Packages/Fusion")
local TabletLayout = require("./TabletLayout")
local TabletFace = require("./TabletFace")
local TabletScreen = require("./TabletScreen")
local HudText = require("../DalbitPlayer/HudText")
local TabletDraw = {}
local Size = HudText.Size
local CLEAR = 1
export type Icon = (parent: GuiObject, glyph: string, px: number) -> GuiObject
export type Deps = { icon: Icon?, glyphSize: number? }
export type Fit = { S: TabletLayout.Sizes, widest: number }
export type Drawn = { show: (TabletScreen.Content) -> (), destroy: () -> () }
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

function TabletDraw.new(screen: BasePart, parent: Instance, kit: any, deps: Deps, fit: Fit): Drawn
	local S = fit.S
	local pps = TabletLayout.pixelsPerStud(screen.Size.X, screen.Size.Z, S, fit.widest)
	local w, h = screen.Size.X * pps, screen.Size.Z * pps
	local face = TabletLayout.topFace(w, h)
	local life = Fusion.scoped(Fusion)
	local gui = life:New("SurfaceGui")({
		Name = kit.Food.Tablet.GuiName,
		Face = Enum.NormalId.Top,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = pps,
		ResetOnSpawn = false,
		Adornee = screen,
		Parent = parent,
	})
	local root = life:New("Frame")({
		Name = "Root",
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(face.cx, face.cy),
		Size = UDim2.fromOffset(face.w, face.h),
		Rotation = face.rotation,
		Parent = gui,
	}) :: Frame
	local warned = false
	local contentScope: Fusion.Scope<typeof(Fusion)>? = nil
	local drawn = {} :: Drawn
	function drawn.show(c: TabletScreen.Content)
		if contentScope ~= nil then
			Fusion.doCleanup(contentScope)
		end
		local scope = Fusion.scoped(Fusion)
		contentScope = scope
		local placed = TabletLayout.place(c, w, h, S)
		if not placed.fits and not warned then
			warned = true
			warn("TabletDraw: " .. screen:GetFullName() .. ": the " .. c.screen .. " screen is taller than its body")
		end
		TabletFace.content(scope, root, c, placed, deps.icon)
		rows(screen, kit, true)
	end
	function drawn.destroy()
		if contentScope ~= nil then
			Fusion.doCleanup(contentScope)
			contentScope = nil
		end
		Fusion.doCleanup(life)
		rows(screen, kit, false)
	end
	return drawn
end

return TabletDraw
