--!strict
-- The player sky car's desktop panel (brief 69 items 18, 20, 40, 53, 54; the boards docs/ui-spec/player-sky-car/Pilot.dc.html
-- states 1 to 12), a Fusion component composed only from the house components: one Slot Pane (HudPane, the lift slot's)
-- with a header, a preview and a stack (SkyCarPilotHudLayout's anatomy):
--   Pilot       header: the title at the left and the state word at the right, on one ListLineHeight row; preview: the
--               facts (SPEED and HEIGHT, a META label at the left and a VALUE at the right, and while a clearance is
--               found a line of its own, META at the left, RowGap under HEIGHT's row); stack: the pair row, LOCK
--               and EXIT, two Half-width cells RowGap apart, each a Panel-wide Button (HudButton) with its key cap
--   Passenger   header: the title and, TightGap under it, the pilot's name in its own case (META, cut to the width
--               where it is longer); preview: the facts; no stack, no controls
--   SkyCarPilotHudPanel.Panel(scope, props) -> Frame   the Pane, cleaned with scope; the caller places it (the lift slot)
--       props.mode       "Pilot" or "Passenger", fixed for the panel's life
--       props.size       SkyCarPilotHudLayout.Size (the sheet and the width every state fits)
--       props.spec       SkyCarPilotHudLayout.Spec: the rows' heights and gaps
--       props.scale      the HUD scale (a state); the Pane lays out at max(PanelMinScale, it)
--       props.title, props.state, props.speed, props.height, props.clearance, props.pilot   the words (states): the
--                        title, the state word, the two readouts, the clearance line ("" hides it: it takes no room, and the
--                        Pane is SkyCarPilotHudLayout.Size.flatH tall instead of sheetH) and the pilot's name
--       props.labels     { speed: string, height: string } the facts' labels
--       props.lock, props.exit   the controls (states of SkyCarPilotHudView.Control)
--       props.onLock, props.onExit   a press; onExit also runs when EXIT looks Unavailable (item 53: the glue answers TOO HIGH)
-- Kit values (Kit.Display, through props.spec): ListLineHeight, TightGap, LabelHeight, ValueRowHeight, RowGap, ButtonHeight.
-- The Pane's top is fixed and its bottom moves with the line.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilotHudPanel. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHudPanel.luau.
local Fusion = require("../Packages/Fusion")
local HudButton = require("../DalbitPlayer/HudButton")
local HudNames = require("../DalbitPlayer/HudNames")
local HudPane = require("../DalbitPlayer/HudPane")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")
local HudType = require("../DalbitPlayer/HudType")
local HudTypes = require("../DalbitPlayer/HudTypes")
local SkyCarPilotHudLayout = require("./SkyCarPilotHudLayout")
local SkyCarPilotHudView = require("./SkyCarPilotHudView")

type Scope = HudProps.Scope
type UsedAs<T> = HudProps.UsedAs<T>
type Control = SkyCarPilotHudView.Control

export type Props = {
	mode: SkyCarPilotHudLayout.Mode,
	size: SkyCarPilotHudLayout.Size,
	spec: SkyCarPilotHudLayout.Spec,
	scale: UsedAs<number>,
	title: string,
	state: UsedAs<string>,
	speed: UsedAs<string>,
	height: UsedAs<string>,
	clearance: UsedAs<string>,
	pilot: UsedAs<string>,
	labels: { speed: string, height: string },
	lock: UsedAs<Control>,
	exit: UsedAs<Control>,
	onLock: () -> (),
	onExit: () -> (),
}

local Tier, Align = HudNames.Tier, HudNames.Align
local Children, OnEvent = Fusion.Children, Fusion.OnEvent
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local LOOK = SkyCarPilotHudView.Look
-- the house Button state of each control look
local BUTTON_STATE: { [string]: HudNames.ButtonState } = {
	[LOOK.Rest] = HudNames.ButtonState.Rest,
	[LOOK.Lit] = HudNames.ButtonState.Lit,
	[LOOK.Unavailable] = HudNames.ButtonState.Unavailable,
}
local NAME = table.freeze({
	Header = "Header",
	Facts = "Facts",
	Fact = "Fact",
	Note = "Note",
	Pair = "Pair",
	Half = "Half",
	Activated = "Activated",
})
local LEFT, RIGHT = Vector2.new(0, 0.5), Vector2.new(1, 0.5)

-- whether the clearance line has words (a state)
local function shown(use: Fusion.Use, props: Props): boolean
	return #use(props.clearance) > 0
end

-- a clear frame
local function clear(scope: Scope, name: string, props: { [any]: any }): Frame
	props.Name = name
	props.BackgroundTransparency = CLEAR
	props.BorderSizePixel = 0
	return scope:New("Frame")(props) :: Frame
end

-- a label standing at one end of its row, as wide as its words
local function ended(scope: Scope, label: TextLabel, right: boolean): TextLabel
	scope:Hydrate(label)({
		AnchorPoint = if right then RIGHT else LEFT,
		Position = UDim2.fromScale(if right then 1 else 0, 0.5),
	})
	return label
end

local function text(scope: Scope, tier: HudNames.Tier, words: UsedAs<string>, align: HudNames.Align?): TextLabel
	return HudType.Label(scope, {
		spec = scope:Computed(function(use): HudTypes.TextSpec
			return { tier = tier, text = use(words), align = align }
		end),
	})
end

-- the header: Pilot, the title and the state word on one row; Passenger, the title and the pilot's name under it
local function header(scope: Scope, props: Props): Frame
	local sp = props.spec.base
	local title = ended(scope, text(scope, Tier.Title, props.title), false)
	if props.mode == "Passenger" then
		local name = HudType.Label(scope, {
			spec = scope:Computed(function(use): HudTypes.TextSpec
				return { tier = Tier.Meta, text = use(props.pilot), keep = HudText.Keep.Typed }
			end),
			fit = { width = props.size.contentW },
		})
		scope:Hydrate(title)({ AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(0, 0) })
		scope:Hydrate(name)({
			Position = UDim2.fromOffset(0, sp.ListLineHeight + sp.TightGap),
			Size = UDim2.new(1, 0, 0, props.spec.LabelHeight),
		})
		local parts: { Instance } = { title, name }
		return clear(scope, NAME.Header, {
			Size = UDim2.new(1, 0, 0, sp.ListLineHeight + sp.TightGap + props.spec.LabelHeight),
			[Children] = parts,
		})
	end
	scope:Hydrate(title)({ Position = UDim2.fromScale(0, 0.5) })
	local state = ended(scope, text(scope, Tier.Meta, props.state, Align.Right), true)
	local parts: { Instance } = { title, state }
	return clear(scope, NAME.Header, { Size = UDim2.new(1, 0, 0, sp.ListLineHeight), [Children] = parts })
end

-- one fact: a META label at the left, a VALUE at the right edge
local function fact(scope: Scope, props: Props, label: string, value: UsedAs<string>, order: number): Frame
	local left = ended(scope, text(scope, Tier.Meta, label), false)
	local right = ended(scope, text(scope, Tier.Value, value, Align.Right), true)
	local parts: { Instance } = { left, right }
	return clear(scope, NAME.Fact, {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, props.spec.base.ValueRowHeight),
		[Children] = parts,
	})
end

-- the clearance line: its own row under HEIGHT's, shown only while it has words (a hidden row takes no room)
local function note(scope: Scope, props: Props, order: number): Frame
	local line = ended(scope, text(scope, Tier.Meta, props.clearance), false)
	local parts: { Instance } = { line }
	return clear(scope, NAME.Note, {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, props.spec.LabelHeight),
		Visible = scope:Computed(function(use): boolean
			return shown(use, props)
		end),
		[Children] = parts,
	})
end

local function facts(scope: Scope, props: Props): Frame
	local sp = props.spec.base
	local parts: { Fusion.Child } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, sp.RowGap),
		}),
		fact(scope, props, props.labels.speed, props.speed, 1),
		fact(scope, props, props.labels.height, props.height, 2),
		note(scope, props, 3),
	}
	return clear(scope, NAME.Facts, {
		Size = scope:Computed(function(use): UDim2
			local words = if shown(use, props) then SkyCarPilotHudLayout.noteHeight(props.spec) else 0
			return UDim2.new(1, 0, 0, 2 * sp.ValueRowHeight + sp.RowGap + words)
		end),
		[Children] = parts,
	})
end

-- one half of the pair row: a Panel-wide Button in a cell of its own width
local function half(scope: Scope, props: Props, control: UsedAs<Control>, press: () -> (), right: boolean): Frame
	local gap = props.spec.base.RowGap
	local button = HudButton.Button(scope, {
		spec = scope:Computed(function(use): HudTypes.ButtonSpec
			local c = use(control)
			return {
				role = HudNames.Role.Secondary,
				text = c.text,
				key = c.cap,
				state = BUTTON_STATE[c.state],
				onActivated = press,
			}
		end),
		width = HudNames.Width.Panel,
	})
	-- an Unavailable Button takes no press itself: a press on the EXIT that looks dim up high is still answered (item 53)
	scope:Hydrate(button)({
		[OnEvent(NAME.Activated)] = function()
			if Fusion.peek(control).state == LOOK.Unavailable then
				press()
			end
		end,
	})
	local parts: { Instance } = { button }
	return clear(scope, NAME.Half, {
		AnchorPoint = Vector2.new(if right then 1 else 0, 0),
		Position = UDim2.fromScale(if right then 1 else 0, 0),
		Size = UDim2.new(0.5, -gap / 2, 1, 0),
		[Children] = parts,
	})
end

local function pair(scope: Scope, props: Props): Frame
	local parts: { Instance } = {
		half(scope, props, props.lock, props.onLock, false),
		half(scope, props, props.exit, props.onExit, true),
	}
	return clear(scope, NAME.Pair, { Size = UDim2.new(1, 0, 0, props.spec.base.ButtonHeight), [Children] = parts })
end

local function Panel(scope: Scope, props: Props): Frame
	return HudPane.Pane(scope, {
		layout = HudNames.PaneLayout.Slot,
		width = props.size.sheetW,
		height = scope:Computed(function(use): number
			return if shown(use, props) then props.size.sheetH else props.size.flatH
		end),
		scale = props.scale,
		header = header(scope, props),
		preview = facts(scope, props),
		stack = if props.mode == "Pilot" then pair(scope, props) else nil,
	})
end

return table.freeze({ Panel = Panel })
