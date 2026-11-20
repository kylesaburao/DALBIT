--!strict
-- The MOON panel's WRAPS tab (brief 74 items 6 and 8): the wrap book as a Fusion tree of the house components, registered
-- with MoonTabs by the food client (WrapsClient; the goals' own pattern). A heading row (WRAP BOOK at the left, the count
-- "n OF 20" at the right) over the 20 classics' cards (HudCard) in Kit.Food.Wraps.Tab.ColumnsWide or ColumnsCompact
-- columns, RowGap apart, as wide as the panel's inside shared out and Kit.Food.Wraps.Tab.CardHeight (Kit.MoonPanel's
-- CompactCardHeight on a compact panel) tall. A found classic's card shows its wrap (WrapPicture) over its name; a locked one the same wrap as
-- a black silhouette over LOCKED, Unavailable (dimmed, no press). The tab is pane-sized (MoonTabs' Pane sizing: the
-- panel's width and the content's height). It draws from the book as it stands (a state of the found ids, WrapsClient's)
-- and draws again whenever the book changes while the tab is shown.
--   WrapsTab.new(found) -> Tab    found: a state of { [classicId]: boolean } (the classics the player has found)
--   tab.render(body, draw)        MoonTabs' render: draws the tab box `body` (already cleared) from draw (MoonLook.Draw)
-- Values: Kit.Food.Wraps (Classics, Tab), Kit.Display (PanelPadding, RowGap, SectionGap, LabelHeight), Kit.MoonPanel
-- (CompactCardHeight; draw.V).
-- ModuleScript at ReplicatedStorage.DalbitFood.WrapsTab. Mirror of studio/services/ReplicatedStorage/DalbitFood/WrapsTab.luau.
local Fusion = require("../Packages/Fusion")
local HudCard = require("../DalbitPlayer/HudCard")
local HudNames = require("../DalbitPlayer/HudNames")
local HudProps = require("../DalbitPlayer/HudProps")
local HudType = require("../DalbitPlayer/HudType")
local HudTypes = require("../DalbitPlayer/HudTypes")
local Kit = require("../DalbitShared/Kit")
local MoonLayout = require("../DalbitPlayer/MoonLayout")
local MoonLook = require("../DalbitPlayer/MoonLook")
local WrapPicture = require("./WrapPicture")
local WrapRules = require("./WrapRules")

type Scope = HudProps.Scope

export type Found = { [string]: boolean }
export type Tab = { render: (body: Frame, draw: MoonLook.Draw) -> () }

local Children, peek = Fusion.Children, Fusion.peek
local Tier, PickState, Align = HudNames.Tier, HudNames.PickState, HudNames.Align
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local NAME = table.freeze({ Tab = "WrapsTab", Header = "Header", Grid = "Grid" })

local function text(scope: Scope, tier: HudNames.Tier, words: string, align: HudNames.Align?): TextLabel
	return HudType.Label(scope, { spec = { tier = tier, text = words, align = align } :: HudTypes.TextSpec })
end

-- the heading row: the title at its left, the count at its right
local function header(scope: Scope, count: number, total: number, width: number): Frame
	local words = Kit.Food.Wraps.Tab.Words
	local title = text(scope, Tier.Heading, words.Title)
	local figure = text(scope, Tier.Meta, string.format(words.Count, count, total), Align.Right)
	figure.AnchorPoint = Vector2.new(1, 0.5)
	figure.Position = UDim2.fromScale(1, 0.5)
	title.AnchorPoint = Vector2.new(0, 0.5)
	title.Position = UDim2.fromScale(0, 0.5)
	local parts: { Fusion.Child } = { title, figure }
	return scope:New("Frame")({
		Name = NAME.Header,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(width, Kit.Display.LabelHeight),
		[Children] = parts,
	}) :: Frame
end

local function card(scope: Scope, row: WrapRules.BookRow, seed: number, size: Vector2): TextButton
	local W = Kit.Food.Wraps.Tab
	local spec: HudTypes.CardSpec = {
		preview = WrapPicture.Picture(scope, { seed = seed, found = row.found, aspect = size.X / size.Y }),
		name = if row.found then row.name else W.Words.Locked,
		state = if row.found then PickState.Rest else PickState.Unavailable,
		onActivated = function() end,
	}
	return HudCard.Card(scope, { spec = spec, size = size })
end

local function newTab(found: Fusion.Value<Found>): Tab
	local function render(body: Frame, draw: MoonLook.Draw)
		local scope: Scope = Fusion.scoped(Fusion)
		local D, V, W = Kit.Display, draw.V, Kit.Food.Wraps.Tab
		local compact = draw.mode ~= MoonLayout.Mode.Wide
		local columns = if compact then W.ColumnsCompact else W.ColumnsWide
		local gap = D.RowGap
		local inside = draw.state.panelW - 2 * D.PanelPadding
		local size = Vector2.new(
			math.floor((inside - (columns - 1) * gap) / columns),
			if compact then V.CompactCardHeight else W.CardHeight
		)
		local rows = WrapRules.book(peek(found), Kit.Food.Wraps.Classics)
		local count = 0
		local cards: { Fusion.Child } = {
			scope:New("UIGridLayout")({
				SortOrder = Enum.SortOrder.LayoutOrder,
				CellSize = UDim2.fromOffset(size.X, size.Y),
				CellPadding = UDim2.fromOffset(gap, gap),
			}),
		}
		for i, row in rows do
			count += if row.found then 1 else 0
			local made = card(scope, row, i, size)
			made.LayoutOrder = i
			table.insert(cards, made)
		end
		local grid = scope:New("Frame")({
			Name = NAME.Grid,
			BackgroundTransparency = CLEAR,
			BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.fromOffset(inside, 0),
			LayoutOrder = 2,
			[Children] = cards,
		}) :: Frame
		local top = header(scope, count, #rows, inside)
		top.LayoutOrder = 1
		local parts: { Fusion.Child } = {
			scope:New("UIListLayout")({
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, D.SectionGap),
			}),
			top,
			grid,
		}
		local root = scope:New("Frame")({
			Name = NAME.Tab,
			BackgroundTransparency = CLEAR,
			BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.fromOffset(inside, 0),
			[Children] = parts,
		}) :: Frame
		-- the book changing while the tab is shown draws it again; the drawing's scope ends with its root
		scope:Observer(found):onChange(function()
			draw.render()
		end)
		table.insert(
			scope,
			root.Destroying:Connect(function()
				Fusion.doCleanup(scope)
			end)
		)
		draw.look.place(root, body)
	end
	return { render = render }
end

return table.freeze({ new = newTab })
