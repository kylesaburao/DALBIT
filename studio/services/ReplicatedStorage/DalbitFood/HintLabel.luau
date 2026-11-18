--!strict
-- The eating hint's label (brief 74 item 14), a Fusion component: a small glass pill in the world standing beside its
-- subject (the tool in the hand, else the head), the hint's words lit inside. A BillboardGui in the player's GUI,
-- adorned to the subject and Kit.Settings.Hints.Lift studs over it, as wide as its words (`width`, measured by the
-- caller: HudText.width in the world face) and the pill's side padding, Kit.Display.ChipHeight tall. In-world text, so
-- FoodWorldText's; the pill is HudText.plate's glass in the Panel role, fully round. Held off while photo mode is on.
--
--   HintLabel.Label(scope, props) -> BillboardGui   cleaned with scope; the BillboardGui is parented to props.parent
--       props.adornee  the BasePart it stands over
--       props.parent   the player's GUI (PlayerGui)
--       props.text     the hint's words (a state or a string)
--       props.width    the words' width in px (HudText.width, Size.Label, Face.World)
--       props.hidden   a state of whether it is held off (photo mode)
-- Values: Kit.Settings.Hints (Lift), Kit.Display (ChipHeight, ChipPaddingX).
-- ModuleScript at ReplicatedStorage.DalbitFood.HintLabel. Mirror of studio/services/ReplicatedStorage/DalbitFood/HintLabel.luau.
local Fusion = require("../Packages/Fusion")
local FoodWorldText = require("./FoodWorldText")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")
local Kit = require("../DalbitShared/Kit")

type Scope = HudProps.Scope
type UsedAs<T> = HudProps.UsedAs<T>

export type Props = {
	adornee: BasePart,
	parent: Instance,
	text: UsedAs<string>,
	width: number,
	hidden: UsedAs<boolean>,
}

local Children = Fusion.Children
local NAME = table.freeze({ Hint = "EatingHint", Pill = "Pill" })
local FULLY_ROUND = UDim.new(0.5, 0)

local function Label(scope: Scope, props: Props): BillboardGui
	local D = Kit.Display
	local width, height = props.width + 2 * D.ChipPaddingX, D.ChipHeight
	local words = FoodWorldText.Label(scope, { text = props.text, size = HudText.Size.Label })
	words.Size = UDim2.new(1, -2 * D.ChipPaddingX, 1, 0)
	words.Position = UDim2.fromOffset(D.ChipPaddingX, 0)
	local inside: { Fusion.Child } = { scope:New("UICorner")({ CornerRadius = FULLY_ROUND }), words }
	local pill = scope:New("Frame")({
		Name = NAME.Pill,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		[Children] = inside,
	}) :: Frame
	HudText.plate(pill, HudText.PlateRole.Panel)
	return scope:New("BillboardGui")({
		Name = NAME.Hint,
		Adornee = props.adornee,
		StudsOffset = Vector3.new(0, Kit.Settings.Hints.Lift, 0),
		Size = UDim2.fromOffset(width, height),
		LightInfluence = 0,
		AlwaysOnTop = true,
		ResetOnSpawn = false,
		Enabled = scope:Computed(function(use): boolean
			return not use(props.hidden)
		end),
		Parent = props.parent,
		[Children] = { pill },
	}) :: BillboardGui
end

return table.freeze({ Label = Label })
