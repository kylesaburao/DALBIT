--!strict
-- The sky car panel (brief 68 items 65, 73 and 82; docs/ui-spec/sky-car-hud/ Main section 2, Parts and Metrics section 8),
-- a Fusion component composed only from the house components: one faded Slot Pane (HudPane.Faded, the lift slot), whose
-- two text layers cross-fade the words when the show's stage changes (a cut under the player's reduce motion), each
-- layer holding the header, a Rule
-- (HudLines.rule) and the stack of rows, each a Panel-wide Button (HudButton) or, where its press was refused, a Notice
-- (HudNotice) in the Button's place (the boards' R12). The header: the title (HudType, TITLE, fitted to the
-- content width: a long name steps down a tier, then cuts, HudTypeRules.fit) on its ListLineHeight line; for a ride,
-- TightGap under it, the status row, ValueRowHeight tall: the label (META, or HEADING at full strength for a result)
-- standing left in its fixed slot, the clock (VALUE) standing right in its fixed slot, both on the row's foot, so
-- neither moves as the words or the digits change (R5). The pick view shows the title alone.
--   SkyCarHudPanel.Panel(scope, props) -> Frame   the Pane, cleaned with scope; the caller places and shows it
--       props.show     SkyCarHudView.Show (a state): the words; a new stage cross-fades them, the same stage changes
--                      the front layer in place
--       props.size     SkyCarHudLayout.Size (a state): the sheet and the slots
--       props.spec     SkyCarHudLayout.Spec: the status row's place, a view's header and stack heights
--       props.scale    the HUD scale (a state); the Pane lays out at max(PanelMinScale, it)
--       props.rows     (scope, show) -> the stack's rows for one layer's show (a state), one per action: its Button
--                      spec, and a Notice spec that takes the Button's place while set; a new count rebuilds the stack, a
--                      new spec changes its row in place
--       props.still    () -> boolean: the player's reduce motion, read at each change of stage
--       props.time     the cross-fade's seconds
--   SkyCarHudPanel.firstButton(panel) -> GuiObject?   the front layer's first row's Button (the pick view's gamepad focus,
--       R4)
--   SkyCarHudPanel.front(panel) -> GuiObject?         the front layer (HudPane.front): where a held focus belongs
-- Kit values (Kit.Display, through props.spec): ListLineHeight, TightGap, ValueRowHeight, RowGap, ButtonHeight.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarHudPanel. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHudPanel.luau.
local Fusion = require("../Packages/Fusion")
local HudButton = require("../DalbitPlayer/HudButton")
local HudLines = require("../DalbitPlayer/HudLines")
local HudNames = require("../DalbitPlayer/HudNames")
local HudNotice = require("../DalbitPlayer/HudNotice")
local HudPane = require("../DalbitPlayer/HudPane")
local HudProps = require("../DalbitPlayer/HudProps")
local HudType = require("../DalbitPlayer/HudType")
local HudTypes = require("../DalbitPlayer/HudTypes")
local SkyCarHudLayout = require("./SkyCarHudLayout")
local SkyCarHudView = require("./SkyCarHudView")

type Scope = HudProps.Scope
type UsedAs<T> = HudProps.UsedAs<T>

-- a stack row: its Button, and the Notice that stands in its place while set
export type Row = { button: HudTypes.ButtonSpec, notice: HudTypes.NoticeSpec? }
type Show = SkyCarHudView.Show
export type Props = {
	show: UsedAs<Show>,
	size: UsedAs<SkyCarHudLayout.Size>,
	spec: SkyCarHudLayout.Spec,
	scale: UsedAs<number>,
	rows: (scope: Scope, show: UsedAs<Show>) -> UsedAs<{ Row }>,
	still: () -> boolean,
	time: number,
}

local Tier, Align = HudNames.Tier, HudNames.Align
local Children = Fusion.Children
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local NAME = table.freeze({
	Header = "Header",
	Status = "Status",
	Label = "Label",
	Clock = "Clock",
	Stack = "Stack",
	Row = "Row",
	GuiButton = "GuiButton", -- the class a row's Button is
	GuiObject = "GuiObject", -- the class a row is
})
local FOOT_LEFT, FOOT_RIGHT = Vector2.new(0, 1), Vector2.new(1, 1)

-- a clear frame
local function clear(scope: Scope, name: string, props: { [any]: any }): Frame
	props.Name = name
	props.BackgroundTransparency = CLEAR
	props.BorderSizePixel = 0
	return scope:New("Frame")(props) :: Frame
end

-- a text standing on its slot's foot, at its left or right end
local function footed(scope: Scope, label: TextLabel, right: boolean): TextLabel
	scope:Hydrate(label)({
		AnchorPoint = if right then FOOT_RIGHT else FOOT_LEFT,
		Position = UDim2.fromScale(if right then 1 else 0, 1),
	})
	return label
end

-- the status row: the label's slot at the left, the clock's at the right
local function statusRow(scope: Scope, props: Props, show: UsedAs<Show>): Frame
	local label = HudType.Label(scope, {
		spec = scope:Computed(function(use): HudTypes.TextSpec
			local s = use(show)
			return { tier = if s.result then Tier.Heading else Tier.Meta, text = s.label }
		end),
	})
	local clock = HudType.Label(scope, {
		spec = scope:Computed(function(use): HudTypes.TextSpec
			return { tier = Tier.Value, text = use(show).clock, align = Align.Right }
		end),
	})
	local sp = props.spec
	return clear(scope, NAME.Status, {
		Position = UDim2.fromOffset(0, sp.ListLineHeight + sp.TightGap),
		Size = UDim2.new(1, 0, 0, sp.ValueRowHeight),
		Visible = scope:Computed(function(use): boolean
			return use(show).kind == SkyCarHudView.Kind.Ride
		end),
		[Children] = {
			clear(scope, NAME.Label, {
				Size = scope:Computed(function(use): UDim2
					return UDim2.new(0, use(props.size).labelW, 1, 0)
				end),
				[Children] = { footed(scope, label, false) },
			}),
			clear(scope, NAME.Clock, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = scope:Computed(function(use): UDim2
					return UDim2.new(0, use(props.size).clockW, 1, 0)
				end),
				[Children] = { footed(scope, clock, true) },
			}),
		},
	})
end

-- the header: the title on its line, then the status row
local function header(scope: Scope, props: Props, show: UsedAs<Show>): Frame
	local title = HudType.Label(scope, {
		spec = scope:Computed(function(use): HudTypes.TextSpec
			return { tier = Tier.Title, text = use(show).title }
		end),
		fit = {
			width = scope:Computed(function(use): number
				return use(props.size).contentW
			end),
		},
	})
	scope:Hydrate(title)({ Size = UDim2.new(1, 0, 0, props.spec.ListLineHeight) })
	local parts: { Instance } = { title, statusRow(scope, props, show) }
	return clear(scope, NAME.Header, {
		Size = scope:Computed(function(use): UDim2
			local ride = use(show).kind == SkyCarHudView.Kind.Ride
			return UDim2.new(1, 0, 0, SkyCarHudLayout.header(ride, props.spec))
		end),
		[Children] = parts,
	})
end

-- a row standing in while the stack is rebuilt to a shorter count
local function idle(): Row
	return { button = { role = HudNames.Role.Secondary, text = "", onActivated = function() end }, notice = nil }
end
local NO_NOTICE: HudTypes.NoticeSpec = table.freeze({ kind = HudNames.NoticeKind.Failed, text = "" })

-- one row: its Button, and its Notice in the same place, one shown at a time
local function row(scope: Scope, props: Props, rowsNow: UsedAs<{ Row }>, i: number): Frame
	local spec = scope:Computed(function(use): Row
		local rows = use(rowsNow)
		return if rows[i] ~= nil then rows[i] else idle()
	end)
	local button = HudButton.Button(scope, {
		spec = scope:Computed(function(use): HudTypes.ButtonSpec
			return use(spec).button
		end),
		width = HudNames.Width.Panel,
	})
	local noticed = scope:Computed(function(use): boolean
		return use(spec).notice ~= nil
	end)
	scope:Hydrate(button)({
		Visible = scope:Computed(function(use): boolean
			return not use(noticed)
		end),
	})
	local notice = HudNotice.Notice(scope, {
		spec = scope:Computed(function(use): HudTypes.NoticeSpec
			local n = use(spec).notice
			return if n ~= nil then n else NO_NOTICE
		end),
	})
	scope:Hydrate(notice)({ Visible = noticed })
	local parts: { Instance } = { button, notice }
	return clear(scope, NAME.Row, {
		LayoutOrder = i,
		Size = UDim2.new(1, 0, 0, props.spec.ButtonHeight),
		[Children] = parts,
	})
end

-- the stack: one row per action, RowGap apart; rebuilt only when the count changes
local function stack(scope: Scope, props: Props, show: UsedAs<Show>): Frame
	local rowsNow = props.rows(scope, show)
	local count = scope:Computed(function(use): number
		return #use(rowsNow)
	end)
	local buttons = scope:Computed(function(use, inner: Scope): { Instance }
		local out: { Instance } = {}
		for i = 1, use(count) do
			table.insert(out, row(inner, props, rowsNow, i))
		end
		return out
	end)
	local parts: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, props.spec.RowGap),
		}),
		buttons,
	}
	return clear(scope, NAME.Stack, {
		Size = scope:Computed(function(use): UDim2
			return UDim2.new(1, 0, 0, SkyCarHudLayout.stack(use(count), props.spec))
		end),
		[Children] = parts,
	})
end

-- the stage a show's words belong to: a new one cross-fades them
local function stageOf(s: Show): string?
	return s.stage
end

local function Panel(scope: Scope, props: Props): Frame
	return HudPane.Faded(scope, {
		layout = HudNames.PaneLayout.Slot,
		height = scope:Computed(function(use): number
			return use(props.size).sheetH
		end),
		width = scope:Computed(function(use): number
			return use(props.size).sheetW
		end),
		scale = props.scale,
		words = props.show,
		key = stageOf,
		still = props.still,
		time = props.time,
		layer = function(layerScope: Scope, show: UsedAs<Show>): HudProps.PaneLayer
			local rule = HudLines.rule(nil)
			table.insert(layerScope, rule)
			return {
				header = header(layerScope, props, show),
				preview = rule,
				stack = stack(layerScope, props, show),
			}
		end,
	})
end

local function front(panel: GuiObject): GuiObject?
	return HudPane.front(panel)
end

-- the front layer's first row (the Pane's own slot is named Stack too, so a row is found by its own name and its
-- parent's)
local function firstButton(panel: GuiObject): GuiObject?
	local layer = front(panel)
	if layer == nil then
		return nil
	end
	for _, d in layer:GetDescendants() do
		local parent = d.Parent
		local isRow = d.Name == NAME.Row and parent ~= nil and parent.Name == NAME.Stack and d:IsA(NAME.GuiObject)
		if isRow and (d :: GuiObject).LayoutOrder == 1 then
			return d:FindFirstChildWhichIsA(NAME.GuiButton) :: GuiObject?
		end
	end
	return nil
end

return table.freeze({ Panel = Panel, firstButton = firstButton, front = front })
