--!strict
-- The house Fusion components' props and constructors (brief 61 items 179 and 184; docs/ui-spec/moonlight-hud/
-- components.md sections 2 to 4 and 7; docs/ops/rules.md "UI is built with Fusion"): one signature set the Hud*
-- components implement and the screens call. Types only, no values. It requires Fusion (ReplicatedStorage.Packages.
-- Fusion) for its state types, so pure *Rules modules and offline tests take the records of HudTypes instead.
-- A component is a function (scope, props) -> its root Instance. Its props hold state (UsedAs: a plain value or a Fusion
-- state object): the component follows every change of a state it was given, and keeps nothing a caller must set
-- again. Everything it makes is cleaned with `scope` (Fusion.doCleanup). A caller places the root with
-- scope:Hydrate(root)({ LayoutOrder = ..., Position = ..., AnchorPoint = ... }) or by parenting it under a layout.
-- Types:
--   Scope           a Fusion scope holding Fusion's constructors (Fusion.scoped(Fusion))
--   UsedAs<T>       a T or a Fusion state object of T
--   TextFit, TextProps, AmountProps, ButtonProps, ToggleProps, NoticeProps, StackProps, PriceProps, HeaderProps,
--   ListProps, PaneProps, PaneLayer, FadedPaneProps<T>, EdgePanelProps, CardProps, SlotPillProps
-- APIs: TypeApi (HudType), AmountApi (HudAmount), ButtonApi (HudButton), ToggleApi (HudToggle), NoticeApi (HudNotice),
-- ActionStackApi (HudActionStack), PriceBlockApi (HudPriceBlock), PaneHeaderApi (HudPaneHeader), ListApi (HudList),
-- PaneApi (HudPane), EdgePanelApi (HudEdgePanel), CardApi (HudCard), SlotPillApi (HudSlotPill).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudProps. Mirror of studio/player/client/HudProps.luau in the project
-- folder.
local EdgeSlot = require("./EdgeSlot")
local Fusion = require("../Packages/Fusion")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

export type Scope = Fusion.Scope<typeof(Fusion)>
export type UsedAs<T> = Fusion.UsedAs<T>

-- primitives and controls

-- fit: one line that steps down a tier before it cuts (HudTypeRules.fit) in `width` px at ReferenceHeight, or, with
-- no width, in the width its parent lays it out at
export type TextFit = { width: UsedAs<number>? }
export type TextProps = { spec: UsedAs<HudTypes.TextSpec>, fit: TextFit?, compact: UsedAs<boolean>? }

export type AmountProps = { compact: UsedAs<boolean>?, spec: UsedAs<HudTypes.AmountSpec> }

-- width and compact are the placing group's and fixed for the button's life
export type ButtonProps = {
	ringColor: Color3?,
	spec: UsedAs<HudTypes.ButtonSpec>,
	width: HudNames.Width,
	compact: boolean?,
	screenCompact: UsedAs<boolean>?,
}

export type EndCapProps = { button: GuiButton, compact: UsedAs<boolean>, content: Fusion.Child, right: boolean? }
export type ToggleProps = { spec: UsedAs<HudTypes.ToggleSpec>, compact: UsedAs<boolean>? }

export type SliderProps = {
	accent: Color3?,
	active: UsedAs<boolean>?,
	spec: UsedAs<HudTypes.SliderSpec>,
	compact: UsedAs<boolean>,
}
export type TrackProps = {
	accent: Color3?,
	labels: { string },
	selected: UsedAs<number>,
	onPick: (number) -> (),
	compact: UsedAs<boolean>,
}

-- groups

export type NoticeProps = { compact: UsedAs<boolean>?, spec: UsedAs<HudTypes.NoticeSpec> }

-- slots fixes the stack's height for its life; rows swap in place
export type StackProps = { slots: number, rows: UsedAs<{ HudTypes.StackRow }> }

export type PriceProps = { spec: UsedAs<HudTypes.PriceSpec> }

export type HeaderProps = { accent: Color3?, spec: UsedAs<HudTypes.HeaderSpec>, compact: UsedAs<boolean>? }

-- the caller owns the rows' states (a pick sets its own row Selected); onPick fires for a row that takes a press
-- columns: an action list's column widths when lists share them (a GOALS group's sections); else the list's own
export type ListProps = {
	rows: UsedAs<{ HudTypes.ListRowSpec }>,
	onPick: (index: number) -> (),
	columns: HudTypes.ListColumns?,
}

-- containers

-- a Pane's layout and nesting are fixed for its life; each slot takes a group's root (an Instance or Fusion children)
export type PaneProps = {
	layout: HudNames.PaneLayout,
	height: UsedAs<number>, -- the tallest of its states (HudPaneRules.fixed), px at ReferenceHeight
	plate: HudTypes.Plate?, -- default Panel
	nested: boolean?, -- an EdgePanel's body: no plate, corners or padding of its own
	scale: UsedAs<number>?, -- the HUD scale; laid out at max(PanelMinScale, s); nil when nested
	width: UsedAs<number>?, -- the Slot layout's width, px at ReferenceHeight (its screen's); the others ignore it
	header: Fusion.Child?,
	preview: Fusion.Child?,
	price: Fusion.Child?,
	stack: Fusion.Child?,
}

-- one text layer of a faded Pane: each slot's child, as a Pane's
export type PaneLayer = { header: Fusion.Child?, preview: Fusion.Child?, price: Fusion.Child?, stack: Fusion.Child? }

-- a faded Pane (HudPane.Faded): a Pane with its own plate whose words stand in two layers that cross-fade when the
-- words' key changes (HudPaneRules.fade); layout, height, plate, scale and width as a Pane's
export type FadedPaneProps<T> = {
	layout: HudNames.PaneLayout,
	height: UsedAs<number>,
	plate: HudTypes.Plate?,
	scale: UsedAs<number>?,
	width: UsedAs<number>?,
	words: UsedAs<T>, -- what the layers draw; the front layer follows it
	key: (words: T) -> string?, -- the words' state: a new one cross-fades, nil is none (the Pane appears or goes)
	still: () -> boolean, -- read at each cross-fade: true (the player's reduce motion) makes it a cut
	time: number, -- the cross-fade's seconds
	layer: (scope: Scope, words: UsedAs<T>) -> PaneLayer, -- builds one layer's groups on its own words
}

-- an EdgePanel's disc name is fixed for its life; its size is per tab set
export type EdgePanelProps = {
	compact: UsedAs<boolean>?,
	bodyHeight: UsedAs<number>?,
	tabsVisible: UsedAs<boolean>?, -- defaults to compact on a scrolling panel
	footer: Fusion.Child?,
	footerHeight: UsedAs<number>?, -- fixed below the scrolling body, zero hides
	onScrollFrame: ((ScrollingFrame) -> ())?, -- once on construction, owned by this scope
	player: Player,
	name: string, -- its disc's name in Kit.Display.EdgeButtons
	width: UsedAs<number>,
	height: UsedAs<number>,
	scale: UsedAs<number>,
	header: Fusion.Child?,
	tabs: Fusion.Child?,
	body: Fusion.Child?,
	onOpen: ((boolean) -> ())?,
}

-- a Card's size is its grid's cell, the same for every card
export type CardProps = { spec: UsedAs<HudTypes.CardSpec>, size: UsedAs<Vector2> }

-- a SlotPill's slot is fixed for its life; a nil spec hides it
export type SlotPillProps = { compact: UsedAs<boolean>?, slot: HudNames.Slot, spec: UsedAs<HudTypes.SlotPillSpec?> }

-- the components' APIs

export type TypeApi = {
	Label: (scope: Scope, props: TextProps) -> TextLabel,
	look: (tier: HudNames.Tier, strength: HudNames.Strength?) -> HudTypes.TierLook,
}

export type AmountApi = { Amount: (scope: Scope, props: AmountProps) -> Frame }

export type ButtonApi = { Button: (scope: Scope, props: ButtonProps) -> TextButton }

export type SliderApi = { Slider: (scope: Scope, props: SliderProps) -> TextButton }
export type TrackApi = { Track: (scope: Scope, props: TrackProps) -> (Frame, { TextButton }) }
export type ToggleApi = { Toggle: (scope: Scope, props: ToggleProps) -> TextButton }

export type NoticeApi = { Notice: (scope: Scope, props: NoticeProps) -> Frame }

export type ActionStackApi = { ActionStack: (scope: Scope, props: StackProps) -> Frame }

export type PriceBlockApi = { PriceBlock: (scope: Scope, props: PriceProps) -> Frame }

export type PaneHeaderApi = { PaneHeader: (scope: Scope, props: HeaderProps) -> Frame }

export type ListApi = { List: (scope: Scope, props: ListProps) -> ScrollingFrame }

export type PaneApi = {
	Pane: (scope: Scope, props: PaneProps) -> Frame,
	Faded: <T>(scope: Scope, props: FadedPaneProps<T>) -> Frame,
	front: (pane: GuiObject) -> GuiObject?,
}

-- the panel's root and its EdgeSlot.Panel (open, close, toggle, isOpen: the disc calls toggle)
export type EdgePanelApi = { EdgePanel: (scope: Scope, props: EdgePanelProps) -> (Frame, EdgeSlot.Panel) }

export type CardApi = { Card: (scope: Scope, props: CardProps) -> TextButton }

export type SlotPillApi = { SlotPill: (scope: Scope, props: SlotPillProps) -> Frame }

return table.freeze({})
