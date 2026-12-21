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
--   ButtonSpec      a Button (HudButton): its role, `main` (Spend and Robux filled), words, a price, a HudIcons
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
--   ListRowSpec     one ListRow: a pick row (its name and META detail, pressed whole), an action row (its name, a
--                   META count, an Amount and, in the list's action column, a Row button or META words) or a fact row
--                   (a META label and its VALUE number, never pressed); ListColumns an action list's column widths;
--                   ListSpec the list and its pick
--   Plate           a plate role (HudText.PlateRole): Panel or Solid
--   PaneSpec        a Pane: its layout, fixed height, plate and whether it is nested (an EdgePanel's body: no plate
--                   or padding of its own); PaneSlots the frames a Pane hands its groups; PaneParts one state's group
--                   heights and PaneGaps the spacing, for its one height; PaneOffsets a state's block tops and
--                   PanePlan the height and every state's tops; PaneFade a faded Pane's front layer (HudPaneRules)
--   CardSpec        a Card in a grid; CardTokens Kit's transparencies and CardLook a state's look (HudCardRules)
--   SlotPart        a SlotPill's words: Heading (HEADING words), Meta (a META label), Value (a VALUE clock), Amount;
--                   SlotPillSpec what a slot shows, SlotConfirm its Status confirm pair; SlotRow its one row's sizes
--                   and SlotSizes Kit's (HudSlotPillRules)
-- APIs of the pure modules (components.md section 7): ActionStackRulesApi, PaneRulesApi, CardRulesApi,
-- SlotPillRulesApi. The Fusion components' APIs are HudProps'.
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
	price: AmountSpec?, -- a price (any role) after the words: BUY R$ 199, GIFT R$ 199; UNLOCK, the coin, 2,500
	icon: string?, -- a HudIcons.Name glyph at IconSize.S before the words; alone, a square ButtonHeight button
	key: string?, -- a KeyCap after the words
	clock: string?, -- Unavailable only: a VALUE clock at 55 percent after the words, a countdown to when it returns
	state: HudNames.ButtonState?, -- default Rest
	onActivated: () -> (),
}

export type ToggleSpec = { label: string, detail: string?, on: boolean, onChange: (boolean) -> () }

export type SliderSpec = {
	label: string,
	value: number,
	min: number,
	max: number,
	step: number,
	format: (number) -> string,
	onChange: (number) -> (),
}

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
	balance: number?, -- available MOON beside the page count
	parent: string?,
	icon: string?,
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
	-- an action row (GOALS): its values end on the list's one right edge
	count: string?, -- a META count
	amount: AmountSpec?, -- an Amount after the count
	action: ButtonSpec?, -- a Row button in the list's action column
	tag: string?, -- META words in the action column (DONE) where there is no action
	-- a fact row (STATS, EVENTS): the name a META label, its VALUE number on the right edge, never pressed
	value: string?,
}

-- an action list's column widths, px: its count's, its reward's and its action column's (0: none); HudListRules.columns
export type ListColumns = { count: number, amount: number, action: number }

export type ListSpec = { rows: { ListRowSpec }, onPick: (index: number) -> () }

-- containers

export type Plate = "Panel" | "Solid"

export type PaneSpec = {
	layout: HudNames.PaneLayout,
	height: number, -- fixed: the tallest of its states
	plate: Plate?, -- default Panel (day and night glass)
	nested: boolean?, -- an EdgePanel's body: no plate and no padding of its own
}

export type PaneSlots = { header: GuiObject, preview: GuiObject, price: GuiObject, stack: GuiObject }

-- one state's group heights in a Pane, px at ReferenceHeight (HudPaneRules.height)
export type PaneParts = { header: number, preview: number, price: number, stack: number }

-- the spacing a Pane's height is worked out from, px at ReferenceHeight (padding: PanelPadding, 0 when nested)
export type PaneGaps = { sectionGap: number, blockGap: number, padding: number }

-- one state's blocks' tops, px down from the Pane's top at ReferenceHeight (HudPaneRules.offsets)
export type PaneOffsets = { header: number, preview: number, price: number, stack: number }

-- a Pane's one height and each state's block tops, in the states' order (HudPaneRules.plan)
export type PanePlan = { height: number, offsets: { PaneOffsets } }

-- a faded Pane's layers (HudPaneRules.fade): the front layer's number and the key of the words it shows (nil: none)
export type PaneFade = { front: number, key: string? }

export type CardSpec = {
	preview: Instance,
	name: string,
	amount: AmountSpec?,
	tag: string?,
	state: HudNames.PickState,
	onActivated: () -> (),
}

-- Kit.Display's transparencies a Card's look is worked out from (HudCardRules.look): its rings at rest, lit and
-- disabled, the hover ring, its resting face (TrackFillTransparency) and the press tint
export type CardTokens = {
	ringRest: number,
	ringLit: number,
	ringDisabled: number,
	hoverRing: number,
	face: number,
	press: number,
}

-- a Card's look in a state under the pointer: the ring's and face's transparencies, the name's and amount's strengths,
-- whether it takes a press
export type CardLook = {
	ring: number,
	face: number,
	name: HudNames.Strength,
	amount: HudNames.Strength,
	presses: boolean,
}

export type SlotPart =
	{ kind: "Heading", text: string }
	| { kind: "Meta", text: string }
	| { kind: "Value", text: string }
	| { kind: "Amount", amount: AmountSpec }

-- a confirm pair in a SlotPill (Status only, item 178.8): the keep (SECONDARY, left, focused) and the commit, two
-- compact Row halves RowGap apart
export type SlotConfirm = { keep: ButtonSpec, commit: ButtonSpec }

export type SlotPillSpec = {
	words: { SlotPart }, -- HEADING words, META labels, VALUE clocks, Amounts: one group, RowGap apart
	icon: string?, -- Toast: its HudIcons glyph at IconSize.S before the words
	actions: { ButtonSpec }?, -- Emergency, Status: at most one, compact; Bar: up to two Row, keep first; Toast: none
	confirm: SlotConfirm?, -- Status only, in its action's place: a confirm pair (item 178.8)
	tag: string?, -- Status: the goal message, a Tag RowGap off the pill
	seconds: number?, -- the slot clears itself when this runs out
}

-- the modules' APIs

export type ActionStackRulesApi = {
	height: (slots: number, buttonHeight: number, rowGap: number) -> number,
	check: (rows: { StackRow }, slots: number) -> (boolean, string?),
}

export type PaneRulesApi = {
	height: (layout: HudNames.PaneLayout, parts: PaneParts, gaps: PaneGaps) -> number,
	fixed: (layout: HudNames.PaneLayout, states: { PaneParts }, gaps: PaneGaps) -> number,
	offsets: (layout: HudNames.PaneLayout, parts: PaneParts, gaps: PaneGaps) -> PaneOffsets,
	plan: (layout: HudNames.PaneLayout, states: { PaneParts }, gaps: PaneGaps) -> PanePlan,
	width: (layout: HudNames.PaneLayout, gaps: PaneGaps, stackWidth: number) -> number?,
	scale: (s: number, panelMinScale: number) -> number,
	layers: number,
	fade: (state: PaneFade, key: string?, still: boolean, time: number) -> (PaneFade, number?),
	goal: (layer: number, front: number) -> number,
	focusReach: (focusGap: number, ringWidth: number) -> number,
	clearsFocus: (padding: number, focusGap: number, ringWidth: number) -> boolean,
}

export type CardRulesApi = {
	look: (state: HudNames.PickState, interaction: "Idle" | "Hover" | "Press", tokens: CardTokens) -> CardLook,
}

-- a SlotPill's one row, px at ReferenceHeight (HudSlotPillRules.row): its padding at each end, the gap between its
-- words, between the words and the actions and between two actions, its action faces' height and their nest (the
-- clear room round a face in the round end), its width and height, and its box's height (Status: with the reserved
-- Tag row above)
export type SlotRow = {
	padLeft: number,
	padRight: number,
	wordGap: number,
	groupGap: number,
	actionGap: number,
	face: number,
	nest: number,
	width: number,
	height: number,
	box: number,
}

-- Kit.Display's sizes a SlotPill's row is worked out from, px at ReferenceHeight
export type SlotSizes = {
	buttonHeight: number,
	compactHeight: number,
	toastHeight: number,
	barHeight: number,
	tagHeight: number,
	sectionGap: number,
	rowGap: number,
}

export type SlotPillRulesApi = {
	height: (slot: HudNames.Slot, sizes: SlotSizes) -> number,
	most: (slot: HudNames.Slot) -> number,
	compact: (slot: HudNames.Slot) -> boolean,
	width: (slot: HudNames.Slot, pair: boolean) -> HudNames.Width,
	actions: (spec: SlotPillSpec) -> { ButtonSpec },
	check: (slot: HudNames.Slot, spec: SlotPillSpec) -> (boolean, string?),
	shape: (slot: HudNames.Slot, spec: SlotPillSpec?) -> string?,
	row: (slot: HudNames.Slot, words: { number }, actions: { number }, sizes: SlotSizes) -> SlotRow,
}

return table.freeze({})
