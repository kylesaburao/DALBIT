--!strict
-- The shared HUD components' names (docs/detail-notes/36/hud-components.md, "HudNames"): every state, kind, size and
-- motion a component takes, so no caller writes one out. Pure Luau: no Roblox API, no requires.
--   HudNames.State.<s>     a chip's, row action's, footer's, key's, disc ring's and text's state: Rest, Lit, Unavailable
--   HudNames.ChipKind.<k>  HudChips.chip's shapes: Chip (a pill as wide as its label), RowAction (RowActionWidth, label
--                          centred), Footer (its parent's width, label centred), Cancel (footer-shaped, the cancel
--                          fill), Square (ChipHeight square, an icon only)
--   HudNames.PillSize.<p>  HudChips.pill's sizes: Small (PillSmallHeight, the label text size), Large (ChipHeight,
--                          the chip text size), Toast (PillToastHeight, as Large with no ring)
--   HudNames.Motion.<m>    an edge disc's ring: Still, Breathe (BreathePeriod), Pulse (PulsePeriod)
--   HudNames.IconSize.<i>  an icon's size: S (IconSmall), M (IconMedium), Default (IconRegular), L (IconLarge)
--   HudNames.ButtonRole.<r>  a button's semantic role (brief 61 item 112; its look is Kit.Display's
--                          Button<Role><Token>, ButtonRoles): Primary (the view's one main action), Secondary (the
--                          default: the Led ring), Tertiary (minor or navigation: words only), Spend (spends MOON),
--                          Robux (spends Robux, its R$ price on it), Danger (risky or irreversible), SpendMain and
--                          RobuxMain (Spend and Robux as the view's main action: filled in their colour, MainButtonHeight),
--                          SpendRing and RobuxRing (the MOON panel's ring spends: a full ring and words in their colour)
--   HudNames.TextSizeName.<s>  HudText's text sizes (Kit.Display's <Size>TextSize): Chip, Label, Title, Message,
--                          Control
--   HudNames.TextRole.<r>  HudText's text roles (Kit.Display.TextRoles): Primary, Secondary, Disabled, Inverted, Brass,
--                          Robux
-- The house component hierarchy's names (brief 61 item 179; docs/ui-spec/moonlight-hud/components.md, HudTypes their
-- types):
--   HudNames.Role.<r>      a Button's role, the six of components.md section 3: Primary, Secondary, Tertiary, Spend,
--                          Robux, Danger (ButtonRoles.look maps a role and its `main` to the ButtonRole look it draws)
--   HudNames.ButtonState.<s>  a Button's state: Rest, Lit, Unavailable, Pending (the outline pulses after PendingDelay)
--   HudNames.Width.<w>     a Button's width: Stack (StackWidth), Half (a pair row's half), Row (RowActionWidth), Fit (its
--                          words, at least ButtonHeight), Panel (the lift-slot Pane's content width, or its words
--                          where they are wider)
--   HudNames.Tier.<t>      a text tier (Kit.Display.TextTiers): Figure, Title, Value, Action, Heading, Meta, Control
--   HudNames.Strength.<s>  a tier's strength: Full (its own role), Rest (Secondary), Dim (Disabled)
--   HudNames.Align.<a>     a text's alignment: Left, Right
--   HudNames.Currency.<c>  an Amount's currency: Moon, Robux
--   HudNames.StackRowKind.<k>  an ActionStack row: One (a Stack button), Pair (keep and commit halves), Notice
--   HudNames.PriceMetaKind.<k>  a PriceBlock's META line: Left (the balance after), Need (the shortfall), Have (the
--                          balance), Becomes (the balance with a pack), Status
--   HudNames.NoticeKind.<k>  a Notice: Done, Failed, Info
--   HudNames.PickState.<s>  a ListRow's or Card's state: Rest, Selected, Unavailable
--   HudNames.PaneLayout.<l>  a Pane's layout: Tall (one column), Compact (header over columns), Slot (the lift slot's
--                          one column: header, preview, stack)
--   HudNames.Slot.<s>      a SlotPill's screen slot: Emergency, Status, Toast, Bar
--   HudNames.SlotPartKind.<k>  a SlotPill's words: Heading (HEADING words), Meta (a META label), Value (a VALUE
--                          clock), Amount
--   HudNames.Attr.<a>      instance attributes: PromptOff (a ProximityPrompt's; true = the house prompt renderer leaves
--                          it alone), PromptHouse (a ProximityPrompt's house mark, set on the client only by
--                          HousePrompts: true = restyled by it, false = given back to Roblox's style), PromptPending (a
--                          ProximityPrompt's, set on the client by whoever awaits an answer to its press: true = the house
--                          prompt renderer pulses the pending outline on its pill, until false or nil), HudPane (a
--                          GuiObject's: true = a pane, the box studio/gates/hud_overlap.luau holds its leaves inside)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudNames. Mirror of studio/player/client/HudNames.luau in the project
-- folder.

export type State = "Rest" | "Lit" | "Unavailable"
export type ChipKind = "Chip" | "RowAction" | "Footer" | "Cancel" | "Square"
export type PillSize = "Small" | "Large" | "Toast"
export type Motion = "Still" | "Breathe" | "Pulse"
export type IconSize = "S" | "M" | "Default" | "L"
export type ButtonRole =
	"Primary"
	| "Secondary"
	| "Tertiary"
	| "Spend"
	| "Robux"
	| "Danger"
	| "SpendMain"
	| "RobuxMain"
	| "SpendRing"
	| "RobuxRing"
export type TextSizeName = "Chip" | "Label" | "Title" | "Message" | "Control"
export type TextRole = "Primary" | "Secondary" | "Disabled" | "Inverted" | "Brass" | "Robux"
export type Role = "Primary" | "Secondary" | "Tertiary" | "Spend" | "Robux" | "Danger"
export type ButtonState = "Rest" | "Lit" | "Unavailable" | "Pending"
export type Width = "Stack" | "Half" | "Row" | "Fit" | "Panel"
export type Tier = "Figure" | "Title" | "Value" | "Action" | "Heading" | "Meta" | "Control"
export type Strength = "Full" | "Rest" | "Dim"
export type Align = "Left" | "Right"
export type Currency = "Moon" | "Robux"
export type StackRowKind = "One" | "Pair" | "Notice"
export type PriceMetaKind = "Left" | "Need" | "Have" | "Becomes" | "Status"
export type NoticeKind = "Done" | "Failed" | "Info"
export type PickState = "Rest" | "Selected" | "Unavailable"
export type PaneLayout = "Tall" | "Compact" | "Slot"
export type Slot = "Emergency" | "Status" | "Toast" | "Bar"
export type SlotPartKind = "Heading" | "Meta" | "Value" | "Amount"

local State: { Rest: State, Lit: State, Unavailable: State } = table.freeze({
	Rest = "Rest" :: State,
	Lit = "Lit" :: State,
	Unavailable = "Unavailable" :: State,
})

local ChipKind: { Chip: ChipKind, RowAction: ChipKind, Footer: ChipKind, Cancel: ChipKind, Square: ChipKind } =
	table.freeze({
		Chip = "Chip" :: ChipKind,
		RowAction = "RowAction" :: ChipKind,
		Footer = "Footer" :: ChipKind,
		Cancel = "Cancel" :: ChipKind,
		Square = "Square" :: ChipKind,
	})

local PillSize: { Small: PillSize, Large: PillSize, Toast: PillSize } = table.freeze({
	Small = "Small" :: PillSize,
	Large = "Large" :: PillSize,
	Toast = "Toast" :: PillSize,
})

local Motion: { Still: Motion, Breathe: Motion, Pulse: Motion } = table.freeze({
	Still = "Still" :: Motion,
	Breathe = "Breathe" :: Motion,
	Pulse = "Pulse" :: Motion,
})

local IconSize: { S: IconSize, M: IconSize, Default: IconSize, L: IconSize } = table.freeze({
	S = "S" :: IconSize,
	M = "M" :: IconSize,
	Default = "Default" :: IconSize,
	L = "L" :: IconSize,
})

local ButtonRole: {
	Primary: ButtonRole,
	Secondary: ButtonRole,
	Tertiary: ButtonRole,
	Spend: ButtonRole,
	Robux: ButtonRole,
	Danger: ButtonRole,
	SpendMain: ButtonRole,
	RobuxMain: ButtonRole,
	SpendRing: ButtonRole,
	RobuxRing: ButtonRole,
} =
	table.freeze({
		Primary = "Primary" :: ButtonRole,
		Secondary = "Secondary" :: ButtonRole,
		Tertiary = "Tertiary" :: ButtonRole,
		Spend = "Spend" :: ButtonRole,
		Robux = "Robux" :: ButtonRole,
		Danger = "Danger" :: ButtonRole,
		SpendMain = "SpendMain" :: ButtonRole,
		RobuxMain = "RobuxMain" :: ButtonRole,
		SpendRing = "SpendRing" :: ButtonRole,
		RobuxRing = "RobuxRing" :: ButtonRole,
	})

local TextSizeName: { Chip: TextSizeName, Label: TextSizeName, Title: TextSizeName, Message: TextSizeName, Control: TextSizeName } =
	table.freeze({
		Chip = "Chip" :: TextSizeName,
		Label = "Label" :: TextSizeName,
		Title = "Title" :: TextSizeName,
		Message = "Message" :: TextSizeName,
		Control = "Control" :: TextSizeName,
	})

local TextRole: {
	Primary: TextRole,
	Secondary: TextRole,
	Disabled: TextRole,
	Inverted: TextRole,
	Brass: TextRole,
	Robux: TextRole,
} =
	table.freeze({
		Primary = "Primary" :: TextRole,
		Secondary = "Secondary" :: TextRole,
		Disabled = "Disabled" :: TextRole,
		Inverted = "Inverted" :: TextRole,
		Brass = "Brass" :: TextRole,
		Robux = "Robux" :: TextRole,
	})

-- the component hierarchy's names, each typed as its union so a caller passes one with no cast
local Role: {
	Primary: Role,
	Secondary: Role,
	Tertiary: Role,
	Spend: Role,
	Robux: Role,
	Danger: Role,
} =
	table.freeze({
		Primary = "Primary" :: Role,
		Secondary = "Secondary" :: Role,
		Tertiary = "Tertiary" :: Role,
		Spend = "Spend" :: Role,
		Robux = "Robux" :: Role,
		Danger = "Danger" :: Role,
	})

local ButtonState: { Rest: ButtonState, Lit: ButtonState, Unavailable: ButtonState, Pending: ButtonState } =
	table.freeze({
		Rest = "Rest" :: ButtonState,
		Lit = "Lit" :: ButtonState,
		Unavailable = "Unavailable" :: ButtonState,
		Pending = "Pending" :: ButtonState,
	})

local Width: { Stack: Width, Half: Width, Row: Width, Fit: Width, Panel: Width } = table.freeze({
	Stack = "Stack" :: Width,
	Half = "Half" :: Width,
	Row = "Row" :: Width,
	Fit = "Fit" :: Width,
	Panel = "Panel" :: Width,
})

local Tier: {
	Figure: Tier,
	Title: Tier,
	Value: Tier,
	Action: Tier,
	Heading: Tier,
	Meta: Tier,
	Control: Tier,
} =
	table.freeze({
		Figure = "Figure" :: Tier,
		Title = "Title" :: Tier,
		Value = "Value" :: Tier,
		Action = "Action" :: Tier,
		Heading = "Heading" :: Tier,
		Meta = "Meta" :: Tier,
		Control = "Control" :: Tier,
	})

local Strength: { Full: Strength, Rest: Strength, Dim: Strength } = table.freeze({
	Full = "Full" :: Strength,
	Rest = "Rest" :: Strength,
	Dim = "Dim" :: Strength,
})

local Align: { Left: Align, Right: Align } = table.freeze({
	Left = "Left" :: Align,
	Right = "Right" :: Align,
})

local Currency: { Moon: Currency, Robux: Currency } = table.freeze({
	Moon = "Moon" :: Currency,
	Robux = "Robux" :: Currency,
})

-- the kinds of a tagged record (HudTypes.StackRow, PriceMeta), each typed as its own singleton so comparing a record's
-- kind with one narrows the record
local StackRowKind: { One: "One", Pair: "Pair", Notice: "Notice" } = table.freeze({
	One = "One" :: "One",
	Pair = "Pair" :: "Pair",
	Notice = "Notice" :: "Notice",
})

local PriceMetaKind: { Left: "Left", Need: "Need", Have: "Have", Becomes: "Becomes", Status: "Status" } = table.freeze({
	Left = "Left" :: "Left",
	Need = "Need" :: "Need",
	Have = "Have" :: "Have",
	Becomes = "Becomes" :: "Becomes",
	Status = "Status" :: "Status",
})

local NoticeKind: { Done: NoticeKind, Failed: NoticeKind, Info: NoticeKind } = table.freeze({
	Done = "Done" :: NoticeKind,
	Failed = "Failed" :: NoticeKind,
	Info = "Info" :: NoticeKind,
})

local PickState: { Rest: PickState, Selected: PickState, Unavailable: PickState } = table.freeze({
	Rest = "Rest" :: PickState,
	Selected = "Selected" :: PickState,
	Unavailable = "Unavailable" :: PickState,
})

local PaneLayout: { Tall: PaneLayout, Compact: PaneLayout, Slot: PaneLayout } = table.freeze({
	Tall = "Tall" :: PaneLayout,
	Compact = "Compact" :: PaneLayout,
	Slot = "Slot" :: PaneLayout,
})

local Slot: { Emergency: Slot, Status: Slot, Toast: Slot, Bar: Slot } = table.freeze({
	Emergency = "Emergency" :: Slot,
	Status = "Status" :: Slot,
	Toast = "Toast" :: Slot,
	Bar = "Bar" :: Slot,
})

local SlotPartKind: { Heading: SlotPartKind, Meta: SlotPartKind, Value: SlotPartKind, Amount: SlotPartKind } =
	table.freeze({
		Heading = "Heading" :: SlotPartKind,
		Meta = "Meta" :: SlotPartKind,
		Value = "Value" :: SlotPartKind,
		Amount = "Amount" :: SlotPartKind,
	})

local Attr = table.freeze({
	PromptOff = "PromptOff",
	PromptHouse = "PromptHouse",
	PromptPending = "PromptPending",
	HudPane = "HudPane",
})

return table.freeze({
	State = State,
	ChipKind = ChipKind,
	PillSize = PillSize,
	Motion = Motion,
	IconSize = IconSize,
	ButtonRole = ButtonRole,
	TextSizeName = TextSizeName,
	TextRole = TextRole,
	Role = Role,
	ButtonState = ButtonState,
	Width = Width,
	Tier = Tier,
	Strength = Strength,
	Align = Align,
	Currency = Currency,
	StackRowKind = StackRowKind,
	PriceMetaKind = PriceMetaKind,
	NoticeKind = NoticeKind,
	PickState = PickState,
	PaneLayout = PaneLayout,
	Slot = Slot,
	SlotPartKind = SlotPartKind,
	Attr = Attr,
})
