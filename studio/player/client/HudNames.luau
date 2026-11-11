--!strict
-- The shared HUD components' names (docs/detail-notes/36/hud-components.md, "HudNames"): every state, kind, size and
-- motion a component takes, so no caller writes one out. Pure Luau: no Roblox API, no requires.
--   HudNames.State.<s>     a chip's, row action's, footer's, key's, disc ring's and text's state: Rest, Lit, Unavailable
--   HudNames.ChipKind.<k>  HudChips.chip's shapes: Chip (a pill as wide as its label), RowAction (RowActionWidth, label
--                          centred), Footer (its parent's width, label centred), Cancel (footer-shaped, the cancel
--                          fill), Square (ChipHeight square, an icon only)
--   HudNames.PillSize.<p>  HudChips.pill's two sizes: Small (PillSmallHeight, the label text size), Large (ChipHeight,
--                          the chip text size)
--   HudNames.Motion.<m>    an edge disc's ring: Still, Breathe (BreathePeriod), Pulse (PulsePeriod)
--   HudNames.IconSize.<i>  an icon's size: S (IconSmall), M (IconMedium), Default (IconRegular), L (IconLarge)
--   HudNames.ButtonRole.<r>  a button's semantic role (brief 61 item 112; its look is Kit.Display's
--                          Button<Role><Token>, ButtonRoles): Primary (the view's one main action), Secondary (the
--                          default: the Led ring), Tertiary (minor or navigation: words only), Spend (spends MOON),
--                          Robux (spends Robux, its R$ price on it), Danger (risky or irreversible)
--   HudNames.Attr.<a>      instance attributes: PromptOff (a ProximityPrompt's; true = the house prompt renderer leaves
--                          it alone), PromptHouse (a ProximityPrompt's house mark, set on the client only by
--                          HousePrompts: true = restyled by it, false = given back to Roblox's style)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudNames. Mirror of studio/player/client/HudNames.luau in the project
-- folder.

export type State = "Rest" | "Lit" | "Unavailable"
export type ChipKind = "Chip" | "RowAction" | "Footer" | "Cancel" | "Square"
export type PillSize = "Small" | "Large"
export type Motion = "Still" | "Breathe" | "Pulse"
export type IconSize = "S" | "M" | "Default" | "L"
export type ButtonRole = "Primary" | "Secondary" | "Tertiary" | "Spend" | "Robux" | "Danger"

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

local PillSize: { Small: PillSize, Large: PillSize } = table.freeze({
	Small = "Small" :: PillSize,
	Large = "Large" :: PillSize,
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
} =
	table.freeze({
		Primary = "Primary" :: ButtonRole,
		Secondary = "Secondary" :: ButtonRole,
		Tertiary = "Tertiary" :: ButtonRole,
		Spend = "Spend" :: ButtonRole,
		Robux = "Robux" :: ButtonRole,
		Danger = "Danger" :: ButtonRole,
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
	Attr = Attr,
})
