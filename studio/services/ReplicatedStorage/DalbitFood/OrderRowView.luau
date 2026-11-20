--!strict
-- One tablet's order row in the world (brief 71; docs/detail-notes/71/order-row-design.md section 6), a Fusion tree: a
-- BillboardGui (Adornee the tablet's Screen part, in the player's PlayerGui, a fixed size in studs, always facing the
-- camera) holding a UIScale'd row Frame, in which each shown item is an OrderRowIcon and, past the cap, a +N chip
-- (HudChips) stands at the end. The existing AwayRingGui rings and HudChips are mounted inside the Fusion row as
-- components; the row's own size, scale and visibility are Fusion state.
--
--   OrderRowView.new(deps) -> View
--       deps.Kit        ReplicatedStorage.DalbitShared.Kit
--       deps.adornee    the tablet's Screen part
--       deps.gui        the player's PlayerGui
--       deps.lift       studs from the adornee's centre up to the row's centre
--       deps.modelOf    (item key) -> a model template or nil (the one builder's output; never baked here)
--   View.set(entries, now)   the tablet's decoded entries (OrderRowRules.decode): the row's icons are
--                            OrderRowRules.row's, up to Kit.Food.OrderRow.MaxIcons, the rest folded into +N
--   View.step(now, yaw)      each icon's ring, opacity and badge from the rules at server time `now`; the models at
--                            `yaw` degrees; a landed icon past its fade is dropped and the row closes up
--   View.destroy()
-- Sizes: the row is drawn at design px (an icon is `IconChips` chip heights across) and the UIScale makes that icon
-- IconStuds across in the world, from the BillboardGui's AbsoluteSize when it changes (OrderRowFit); the row is hidden
-- until a size is reported, and again while it reads 0, so it never draws at design size. Kit values: Food.OrderRow
-- (IconStuds, IconChips, GapStuds, MaxIcons, BadgeFraction, Look, LandedFlash, FadeSeconds, Hold), Display.ChipHeight.
-- ModuleScript at ReplicatedStorage.DalbitFood.OrderRowView. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/OrderRowView.luau in the project folder.
local Fusion = require("../Packages/Fusion")
local HudChips = require("../DalbitPlayer/HudChips")
local HudText = require("../DalbitPlayer/HudText")
local OrderRowFit = require("./OrderRowFit")
local OrderRowIcon = require("./OrderRowIcon")
local OrderRowRules = require("./OrderRowRules")

local OrderRowView = {}

export type Deps = {
	Kit: any,
	adornee: BasePart,
	gui: Instance,
	lift: number,
	modelOf: (item: string) -> Model?,
}
export type View = {
	set: (entries: { OrderRowRules.Entry }, now: number) -> (),
	step: (now: number, yaw: number) -> (),
	destroy: () -> (),
}

local Children, OnChange = Fusion.Children, Fusion.OnChange
local CLEAR, CENTRE = 1, 0.5
local NAME = table.freeze({ Gui = "OrderRow", Row = "Row", More = "More", MoreChip = "MoreChip" })
local MORE_ORDER = 1000 -- after every icon in the row's layout

type Slot = { icon: OrderRowIcon.Icon, data: OrderRowRules.Icon }

function OrderRowView.new(deps: Deps): View
	local Kit = deps.Kit
	local R = Kit.Food.OrderRow
	local side = R.IconChips * Kit.Display.ChipHeight
	local gapPx = R.GapStuds / R.IconStuds * side
	local scope = Fusion.scoped(Fusion)

	local slots = scope:Value(0) -- icons plus the +N chip: the row's cells
	local scale = scope:Value(1)
	local fitted = scope:Value(false) -- the engine has reported the billboard's size: until then the row is hidden
	local moreShown = scope:Value(false)

	local studsWide = scope:Computed(function(use): number
		local n = use(slots)
		return n * R.IconStuds + math.max(n - 1, 0) * R.GapStuds
	end)
	local designWide = scope:Computed(function(use): number
		local n = use(slots)
		return n * side + math.max(n - 1, 0) * gapPx
	end)

	local rowFrame = scope:New("Frame")({
		Name = NAME.Row,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(CENTRE, CENTRE),
		Position = UDim2.fromScale(CENTRE, CENTRE),
		Visible = fitted,
		Size = scope:Computed(function(use): UDim2
			return UDim2.fromOffset(use(designWide), side)
		end),
		[Children] = {
			scope:New("UIScale")({ Scale = scale }),
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, gapPx),
			}),
			scope:New("Frame")({
				Name = NAME.More,
				BackgroundTransparency = CLEAR,
				BorderSizePixel = 0,
				LayoutOrder = MORE_ORDER,
				Size = UDim2.fromOffset(side, side),
				Visible = moreShown,
			}),
		},
	}) :: Frame
	local moreHost = rowFrame:FindFirstChild(NAME.More) :: Frame
	local moreChip = HudChips.chip(
		moreHost,
		{ text = "", face = HudText.Face.World, size = HudText.Size.Control, height = R.BadgeFraction * side }
	)
	moreChip.root.Name = NAME.MoreChip
	moreChip.root.AnchorPoint = Vector2.new(CENTRE, CENTRE)
	moreChip.root.Position = UDim2.fromScale(CENTRE, CENTRE)

	local function fitTo(size: Vector2)
		local fit = OrderRowFit.fit(size.Y, side)
		if fit ~= nil then
			scale:set(fit)
		end
		fitted:set(fit ~= nil)
	end

	local board = scope:New("BillboardGui")({
		Name = NAME.Gui,
		Adornee = deps.adornee,
		Parent = deps.gui,
		AlwaysOnTop = false,
		LightInfluence = 0,
		ResetOnSpawn = false,
		Active = false,
		StudsOffsetWorldSpace = Vector3.new(0, deps.lift, 0),
		Size = scope:Computed(function(use): UDim2
			return UDim2.fromScale(use(studsWide), R.IconStuds)
		end),
		Enabled = scope:Computed(function(use): boolean
			return use(slots) > 0
		end),
		[OnChange("AbsoluteSize")] = fitTo,
		[Children] = rowFrame,
	}) :: BillboardGui
	fitTo(board.AbsoluteSize) -- a size the engine already holds raises no change

	local cfg = R
	local look = R.Look
	local LOOK: { [string]: OrderRowIcon.Look } = {
		Waiting = { lit = false, ring = look.WaitRing, icon = look.WaitDim },
		Cooking = { lit = false, ring = look.Rest, icon = look.Cooking },
		Lit = { lit = true, ring = look.Lit, icon = look.Lit },
	}
	local P = OrderRowRules.PHASE

	local entries: { OrderRowRules.Entry } = {}
	local shown: { [string]: Slot } = {}
	local order: { string } = {}

	local function rebuild(now: number)
		local row = OrderRowRules.row(entries, R.MaxIcons)
		-- an icon whose tickets all landed past their fade is dropped for good, so the row closes up once
		local goneItems: { [string]: boolean } = {}
		local any = false
		for _, data in row.shown do
			if OrderRowRules.gone(data, now, cfg) then
				goneItems[data.item] = true
				any = true
			end
		end
		if any then
			local live: { OrderRowRules.Entry } = {}
			for _, e in entries do
				if not goneItems[e.item] then
					table.insert(live, e)
				end
			end
			entries = live
			row = OrderRowRules.row(entries, R.MaxIcons)
		end
		local keep: { [string]: boolean } = {}
		table.clear(order)
		for i, data in row.shown do
			keep[data.item] = true
			local slot = shown[data.item]
			if slot == nil then
				slot = {
					icon = OrderRowIcon.new(rowFrame, { Kit = Kit, side = side, model = deps.modelOf(data.item) }),
					data = data,
				}
				shown[data.item] = slot
			end
			slot.data = data
			slot.icon.root.LayoutOrder = i
			table.insert(order, data.item)
		end
		for item, slot in shown do
			if not keep[item] then
				slot.icon.destroy()
				shown[item] = nil
			end
		end
		slots:set(#row.shown + (if row.more > 0 then 1 else 0))
		moreShown:set(row.more > 0)
		if row.more > 0 then
			HudChips.text(moreChip, "+" .. row.more)
		end
	end

	local view = {} :: View
	function view.set(next: { OrderRowRules.Entry }, now: number)
		entries = next
		rebuild(now)
	end
	function view.step(now: number, yaw: number)
		for _, item in order do
			if OrderRowRules.gone(shown[item].data, now, cfg) then
				rebuild(now)
				break
			end
		end
		for _, item in order do
			local slot = shown[item]
			local data = slot.data
			local flashing = data.flash ~= nil and now - (data.flash :: number) < R.LandedFlash
			local fraction = if flashing then 1 else OrderRowRules.fraction(data, now, cfg)
			local alpha = OrderRowRules.alpha(data, now, cfg)
			local l = if flashing
					or data.phase == P.Carrying
					or data.phase == P.Landed
				then LOOK.Lit
				elseif data.phase == P.Waiting then LOOK.Waiting
				else LOOK.Cooking
			slot.icon.set(fraction, alpha, l, data.count)
			slot.icon.aim(yaw)
		end
	end
	function view.destroy()
		for _, slot in shown do
			slot.icon.destroy()
		end
		table.clear(shown)
		Fusion.doCleanup(scope)
	end
	return view
end

return OrderRowView
