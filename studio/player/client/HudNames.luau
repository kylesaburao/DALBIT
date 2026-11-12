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
--   HudNames.Attr.<a>      instance attributes: PromptOff (a ProximityPrompt's; true = the house prompt renderer leaves
--                          it alone), PromptHouse (a ProximityPrompt's house mark, set on the client only by
--                          HousePrompts: true = restyled by it, false = given back to Roblox's style)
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

local Attr = table.freeze({
	PromptOff = "PromptOff",
	PromptHouse = "PromptHouse",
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
	Attr = Attr,
})
