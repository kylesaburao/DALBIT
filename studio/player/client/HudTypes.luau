--!strict
-- The house component hierarchy's types (brief 61 item 179; docs/ui-spec/moonlight-hud/components.md sections 2 to 5
-- and 7): every component's spec records and its module's API, one signature set the Hud* modules implement and the
-- screens call. Types only: no values, no Roblox API, no requires but HudNames, so pure *Rules modules and their offline
-- tests can take these types. Names come from HudNames, sizes from Kit.Display through HudLook.
-- The Fusion components' props and constructors are HudProps' (they hold Fusion's state types, which these pure types
-- can't require); the records here are what those props carry.
-- Records:
--   TierLook        a text tier's text size name and text role (HudLook.tier, HudType.look)
--   TextSpec        a Text on a tier (HudType); `keep` is a HudText.Keep reason (a text kept in its own case)
--   AmountSpec      a currency and its number, one unit (HudAmount, item 171)
--   ButtonSpec      a Button (HudButton): its role, `main` (Spend and Robux filled), words, a Robux price, a HudIcons
--                   glyph name, a key hint, its state and its press
--   ToggleSpec      a Toggle (HudToggle)
--   StackRow        an ActionStack row: One (a Stack button), Pair (two halves: keep on the left, commit on the right,
--                   at most one filled and that one on the right), Notice (a result in the row's slot); StackSpec its
--                   slots (the fixed height) and rows
--   PriceMeta       a PriceBlock's META line: Left (the balance after), Need (the shortfall), Have (the balance),
--                   Becomes (the balance with a pack), Status (a word); PriceSpec the VALUE price (optional) and that
--                   line
--   HeaderSpec      a PaneHeader: its TITLE, a TERTIARY BACK, a META tag, one TERTIARY trailing button
--   NoticeSpec      a Notice: its kind, HEADING words and a META detail
--   ListRowSpec     one ListRow: a pick row (its name and META detail, pressed whole) or an action row (its name, a
--                   META count, an Amount and, in the list's action column, a Row button or a Tag); ListSpec the list
--                   and its pick
--   Plate           a plate role (HudText.PlateRole): Panel or Solid
--   PaneSpec        a Pane: its layout, fixed height and plate; PaneSlots the frames a Pane hands its groups
--   CardSpec        a Card in a grid
--   SlotPart        a SlotPill's words: Heading (HEADING words), Value (a VALUE clock), Amount; SlotPillSpec what a
--                   slot shows
-- APIs (components.md section 7) of the modules not yet Fusion components: ActionStackRulesApi (pure), PaneApi<P>,
-- CardApi<C>, SlotPillApi<P>. A module's API type takes its handle as a parameter (the record `new` returns).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudTypes. Mirror of studio/player/client/HudTypes.luau in the project
-- folder.
local HudNames = require("./HudNames")

type Tier = HudNames.Tier
type Strength = HudNames.Strength

export type TierLook = { size: HudNames.TextSizeName, role: HudNames.TextRole }

-- primitives

export type TextSpec = { tier: Tier, strength: Strength?, text: string, keep: string?, align: HudNames.Align? }

export type AmountSpec = {
	currency: HudNames.Currency,
	value: number, -- thousands commas; 10,000,000 and up as 10.0M
	tier: Tier, -- Figure, Title, Value or Meta
	strength: Strength?,
	sign: boolean?, -- a leading + or − (rewards, pay)
}

-- controls

export type ButtonSpec = {
	role: HudNames.Role,
	main: boolean?, -- Spend and Robux only: the view's main action, filled (Primary is always filled)
	text: string?, -- ACTION words
	price: AmountSpec?, -- a Robux price (any role) after the words: BUY R$ 199, GIFT R$ 199
	icon: string?, -- a HudIcons.Name glyph at IconSize.S before the words; alone, a square ButtonHeight button
	key: string?, -- a KeyCap after the words
	state: HudNames.ButtonState?, -- default Rest
	onActivated: () -> (),
}

export type ToggleSpec = { label: string, on: boolean, onChange: (boolean) -> () }

-- groups

export type NoticeSpec = { kind: HudNames.NoticeKind, text: string, detail: string? }

export type StackRow =
	{ kind: "One", button: ButtonSpec }
	| { kind: "Pair", keep: ButtonSpec, commit: ButtonSpec }
	| { kind: "Notice", notice: NoticeSpec }

export type StackSpec = { slots: number, rows: { StackRow } }

export type PriceMeta =
	{ kind: "Left", amount: AmountSpec }
	| { kind: "Need", amount: AmountSpec }
	| { kind: "Have", amount: AmountSpec }
	| { kind: "Becomes", amount: AmountSpec }
	| { kind: "Status", text: string }

export type PriceSpec = { price: AmountSpec?, meta: PriceMeta? } -- no price: the META line alone (a held pass)

export type HeaderSpec = {
	title: string, -- TITLE
	back: (() -> ())?, -- a TERTIARY Fit BACK at the left
	tag: string?, -- a META status word on the right content edge
	trailing: ButtonSpec?, -- one TERTIARY Fit button at the right
}

export type ListRowSpec = {
	name: string, -- VALUE, left
	detail: string?, -- a pick row's META detail, right
	keep: string?,
	state: HudNames.PickState,
	-- an action row (GOALS, STATS): its values end on the list's one right edge
	count: string?, -- a META count
	amount: AmountSpec?, -- an Amount after the count
	action: ButtonSpec?, -- a Row button in the list's action column
	tag: string?, -- a Tag in the action column (DONE) where there is no action
}

export type ListSpec = { rows: { ListRowSpec }, onPick: (index: number) -> () }

-- containers

export type Plate = "Panel" | "Solid"

export type PaneSpec = {
	layout: HudNames.PaneLayout,
	height: number, -- fixed: the tallest of its states
	plate: Plate?, -- default Panel (day and night glass)
}

export type PaneSlots = { header: GuiObject, preview: GuiObject, price: GuiObject, stack: GuiObject }

export type CardSpec = {
	preview: Instance,
	name: string,
	amount: AmountSpec?,
	tag: string?,
	state: HudNames.PickState,
	onActivated: () -> (),
}

export type SlotPart =
	{ kind: "Heading", text: string }
	| { kind: "Value", text: string }
	| { kind: "Amount", amount: AmountSpec }

export type SlotPillSpec = {
	words: { SlotPart }, -- HEADING words, VALUE clocks, Amounts
	actions: { ButtonSpec }?, -- Emergency, Status: at most one, compact; Bar: up to two Row, keep first; Toast: none
	tag: string?, -- Status: the goal message, a Tag RowGap off the pill
	seconds: number?, -- the slot clears itself when this runs out
}

-- the modules' APIs

export type ActionStackRulesApi = {
	height: (slots: number, buttonHeight: number, rowGap: number) -> number,
	check: (rows: { StackRow }, slots: number) -> (boolean, string?),
}

export type PaneApi<P> = { new: (parent: Instance, spec: PaneSpec) -> P }

export type CardApi<C> = { new: (parent: Instance, spec: CardSpec, size: Vector2) -> C }

export type SlotPillApi<P> = {
	show: (slot: HudNames.Slot, spec: SlotPillSpec) -> P,
	clear: (slot: HudNames.Slot) -> (),
}

return table.freeze({})
