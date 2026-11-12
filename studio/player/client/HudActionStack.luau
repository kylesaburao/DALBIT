--!strict
-- The house ActionStack group (brief 61 items 175, 177, 179 and 184; docs/ui-spec/moonlight-hud/components.md section 4
-- "ActionStack"), a Fusion component: the only way buttons stand together in a container. StackWidth wide and
-- HudActionStackRules.height(slots) tall, fixed for its life; its slots are rows ButtonHeight tall, RowGap apart, from
-- the top (a UIListLayout), so a state with fewer rows leaves its room empty at the bottom. A row is One (a Stack
-- HudButton), Pair (two Half HudButtons RowGap apart, any two choices: the keep half on the left and first for the
-- gamepad, then the commit, the filled one if either is) or Notice (a HudNotice in the slot). A MOON CONFIRM half reads CONFIRM: the amount it
-- spends is the PriceBlock's above it (item 179.3).
-- API (HudProps.ActionStackApi):
--   HudActionStack.ActionStack(scope, { slots, rows: UsedAs<{ HudTypes.StackRow }> }) -> Frame   the rows follow the
--       state in place: a slot's buttons and notice follow their specs (words, role, state), and a slot is drawn anew
--       only when its row's kind changes. Rows that break HudActionStackRules.check warn with the rule (once while the
--       same rule stays broken); HudActionStackRules.shown's rows are drawn. Cleaned with scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudActionStack. Mirror of studio/player/client/HudActionStack.luau in
-- the project folder.
local Fusion = require("../Packages/Fusion")
local HudActionStackRules = require("./HudActionStackRules")
local HudButton = require("./HudButton")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudNotice = require("./HudNotice")
local HudProps = require("./HudProps")
local HudTypes = require("./HudTypes")

local peek, Children = Fusion.peek, Fusion.Children
local N = HudLook.Name
local Kind, Width = HudNames.StackRowKind, HudNames.Width
local CLEAR = 1 -- a fully clear frame (Roblox's transparency scale)
local WARN = "DalbitPlayer.HudActionStack: "
local EMPTY = "" -- an empty slot's kind
local SIDE = table.freeze({ Keep = 1, Commit = 2 }) -- a pair's halves: their order and gamepad order

-- the slot's row now, or nil when the state draws fewer rows
local function rowAt(rows: { HudTypes.StackRow }, i: number, slots: number): HudTypes.StackRow?
	return HudActionStackRules.shown(rows, slots)[i]
end

-- a button spec in a slot that follows its row; `fallback` while the row is briefly of another kind (the slot is then
-- about to be drawn anew)
local function buttonSpec(
	scope: HudProps.Scope,
	row: Fusion.UsedAs<HudTypes.StackRow?>,
	side: number,
	fallback: HudTypes.ButtonSpec
): Fusion.Computed<HudTypes.ButtonSpec>
	return scope:Computed(function(use): HudTypes.ButtonSpec
		local r: HudTypes.StackRow? = use(row)
		if r == nil then
			return fallback
		end
		local specs = HudActionStackRules.buttons(r)
		local spec = specs[side]
		return if spec ~= nil then spec else fallback
	end)
end

local function oneRow(
	scope: HudProps.Scope,
	row: Fusion.UsedAs<HudTypes.StackRow?>,
	first: HudTypes.ButtonSpec
): Instance
	return HudButton.Button(scope, { spec = buttonSpec(scope, row, SIDE.Keep, first), width = Width.Stack })
end

local function pairRow(
	scope: HudProps.Scope,
	row: Fusion.UsedAs<HudTypes.StackRow?>,
	keep: HudTypes.ButtonSpec,
	commit: HudTypes.ButtonSpec
): Instance
	local keepButton = HudButton.Button(scope, { spec = buttonSpec(scope, row, SIDE.Keep, keep), width = Width.Half })
	local commitButton =
		HudButton.Button(scope, { spec = buttonSpec(scope, row, SIDE.Commit, commit), width = Width.Half })
	scope:Hydrate(keepButton)({ LayoutOrder = SIDE.Keep, SelectionOrder = SIDE.Keep })
	scope:Hydrate(commitButton)({ LayoutOrder = SIDE.Commit, SelectionOrder = SIDE.Commit })
	return scope:New("Frame")({
		BackgroundTransparency = CLEAR,
		Size = UDim2.fromScale(1, 1),
		[Children] = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, HudLook.number(N.RowGap)),
			}),
			keepButton,
			commitButton,
		},
	})
end

local function noticeRow(
	scope: HudProps.Scope,
	row: Fusion.UsedAs<HudTypes.StackRow?>,
	first: HudTypes.NoticeSpec
): Instance
	local spec = scope:Computed(function(use): HudTypes.NoticeSpec
		local r: HudTypes.StackRow? = use(row)
		return if r ~= nil and r.kind == Kind.Notice then r.notice else first
	end)
	return HudNotice.Notice(scope, { spec = spec })
end

-- one slot: a ButtonHeight row whose content is drawn for its row's kind
local function slot(scope: HudProps.Scope, props: HudProps.StackProps, i: number): Frame
	local row = scope:Computed(function(use): HudTypes.StackRow?
		return rowAt(use(props.rows), i, props.slots)
	end)
	local kind = scope:Computed(function(use): string
		local r: HudTypes.StackRow? = use(row)
		return if r ~= nil then r.kind else EMPTY
	end)
	return scope:New("Frame")({
		BackgroundTransparency = CLEAR,
		LayoutOrder = i,
		Size = UDim2.new(1, 0, 0, HudLook.number(N.ButtonHeight)),
		[Children] = scope:Computed(function(use, inner: HudProps.Scope): Fusion.Child
			use(kind)
			local r: HudTypes.StackRow? = peek(row)
			if r == nil then
				return {}
			elseif r.kind == Kind.One then
				return oneRow(inner, row, r.button)
			elseif r.kind == Kind.Pair then
				return pairRow(inner, row, r.keep, r.commit)
			end
			return noticeRow(inner, row, r.notice)
		end),
	}) :: Frame
end

local function ActionStack(scope: HudProps.Scope, props: HudProps.StackProps): Frame
	local buttonHeight, rowGap = HudLook.number(N.ButtonHeight), HudLook.number(N.RowGap)
	local slots: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, rowGap),
		}),
	}
	for i = 1, props.slots do
		table.insert(slots, slot(scope, props, i))
	end
	local warned: string? = nil -- the rule last warned of, so a state change that keeps it broken warns no more
	scope:Observer(props.rows):onBind(function()
		local _, reason = HudActionStackRules.check(peek(props.rows), props.slots)
		if reason ~= nil and reason ~= warned then
			warn(WARN .. reason .. "; the first " .. props.slots .. " rows are drawn")
		end
		warned = reason
	end)
	return scope:New("Frame")({
		Name = script.Name,
		BackgroundTransparency = CLEAR,
		Size = UDim2.fromOffset(
			HudLook.number(N.StackWidth),
			HudActionStackRules.height(props.slots, buttonHeight, rowGap)
		),
		[Children] = slots,
	}) :: Frame
end

local HudActionStack: HudProps.ActionStackApi = table.freeze({ ActionStack = ActionStack })

return HudActionStack
