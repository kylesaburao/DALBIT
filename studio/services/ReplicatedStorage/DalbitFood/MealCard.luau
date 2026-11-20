--!strict
-- The meal card (brief 74 item 13), a Fusion component: a glass card in the world over a table's grill showing the
-- meal's summary, the table's totals alone (MealSummaryRules.rows in the Card view: a player's own MOON never shows
-- here, decision 23). A BillboardGui in the player's GUI, adorned to the grill Part and Kit.Food.Eat.Summary.CardLift
-- studs over it (its underside), seen within Summary.CardDistance studs. Its size is in world studs (the BillboardGui's
-- Size is scale, so the card is an object over the table that shrinks as the player walks away): Summary.CardWidth across,
-- MealCardRules.fit tall (under the hood, Summary.CardClearance). Its content is laid out in Summary.CardDesignWidth by
-- MealCardRules.height design px and a UIScale fits it to the card's drawn size. A glass plate (HudText.plate) with Kit.Display.PanelPadding round it, the title (Summary.Words.Title, quiet) over the
-- rows (SummaryRows: label quiet at the left, value lit at the right). All text is in-world text (FoodWorldText).
--
--   MealCard.Card(scope, props) -> BillboardGui   cleaned with scope; the BillboardGui is parented to props.parent
--       props.adornee   the grill Part the card floats over
--       props.parent    the player's GUI (PlayerGui)
--       props.summary   MealSummaryRules.Summary (its moon is not read)
--       props.hidden    a state of whether the card is held off (photo mode)
--       props.fade      a state of the card's transparency 0 to 1 (MealCardRules.fade)
-- Values: Kit.Food.Eat.Summary (CardLift, CardClearance, CardDistance, CardWidth, CardDesignWidth, Words), Kit.Display (PanelPadding, LabelHeight, RowGap,
-- SectionGap).
-- The plate sits in a CanvasGroup so the fade covers its text.
-- ModuleScript at ReplicatedStorage.DalbitFood.MealCard. Mirror of studio/services/ReplicatedStorage/DalbitFood/MealCard.luau.
local Fusion = require("../Packages/Fusion")
local FoodWorldText = require("./FoodWorldText")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")
local Kit = require("../DalbitShared/Kit")
local MealCardRules = require("./MealCardRules")
local MealSummaryRules = require("./MealSummaryRules")
local SummaryRows = require("./SummaryRows")

type Scope = HudProps.Scope
type UsedAs<T> = HudProps.UsedAs<T>

export type Props = {
	adornee: Instance,
	parent: Instance,
	summary: MealSummaryRules.Summary,
	hidden: UsedAs<boolean>,
	fade: UsedAs<number>,
}

local Children = Fusion.Children
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local NAME = table.freeze({
	Card = "MealCard",
	Plate = "Plate",
	Fit = "Fit",
	Canvas = "Canvas",
	Title = "Title",
	Body = "Body",
	Rows = "Rows",
})

local function Card(scope: Scope, props: Props): BillboardGui
	local S, D = Kit.Food.Eat.Summary, Kit.Display
	local rows = MealSummaryRules.rows(props.summary, S.Words, "Card")
	local sizes: MealCardRules.Sizes =
		{ padding = D.PanelPadding, rowHeight = D.LabelHeight, rowGap = D.RowGap, gap = D.SectionGap }
	local width, height = S.CardDesignWidth, MealCardRules.height(#rows, sizes)
	local studsW, studsH = MealCardRules.fit(width, height, S.CardWidth, S.CardLift, S.CardClearance)
	local inner = width - 2 * sizes.padding
	local title =
		FoodWorldText.Label(scope, { text = S.Words.Title, size = HudText.Size.Label, role = HudText.Role.Secondary })
	title.Name = NAME.Title
	title.Size = UDim2.fromOffset(inner, sizes.rowHeight)
	local list = SummaryRows.Rows(scope, { rows = rows, rowHeight = sizes.rowHeight, gap = sizes.rowGap })
	list.Name = NAME.Rows
	list.Position = UDim2.fromOffset(0, sizes.rowHeight + sizes.gap)
	list.Size = UDim2.fromOffset(inner, height - 2 * sizes.padding - sizes.rowHeight - sizes.gap)
	local body: { Fusion.Child } = { title, list }
	local plate = scope:New("Frame")({
		Name = NAME.Plate,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, D.CornerRadius) }),
			scope:New("Frame")({
				Name = NAME.Body,
				BackgroundTransparency = CLEAR,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(sizes.padding, sizes.padding),
				Size = UDim2.fromOffset(inner, height - 2 * sizes.padding),
				[Children] = body,
			}),
		},
	}) :: Frame
	HudText.plate(plate, HudText.PlateRole.Panel)
	local canvas = scope:New("CanvasGroup")({
		Name = NAME.Canvas,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(width, height),
		GroupTransparency = props.fade,
		[Children] = { scope:New("UIScale")({ Name = NAME.Fit }), plate },
	}) :: CanvasGroup
	local fit = canvas:FindFirstChild(NAME.Fit) :: UIScale
	local gui = scope:New("BillboardGui")({
		Name = NAME.Card,
		Adornee = props.adornee,
		StudsOffset = Vector3.new(0, S.CardLift + studsH / 2, 0),
		MaxDistance = S.CardDistance,
		Size = UDim2.fromScale(studsW, studsH),
		LightInfluence = 0,
		AlwaysOnTop = false,
		ResetOnSpawn = false,
		Enabled = scope:Computed(function(use): boolean
			return not use(props.hidden)
		end),
		Parent = props.parent,
		[Children] = { canvas },
	}) :: BillboardGui
	-- the plate is `width` design px wide; its drawn width is the billboard's AbsoluteSize
	local function refit()
		if gui.AbsoluteSize.X > 0 then
			fit.Scale = gui.AbsoluteSize.X / width
		end
	end
	table.insert(scope, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit))
	refit()
	return gui
end

return table.freeze({ Card = Card })
