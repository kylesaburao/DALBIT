--!strict
-- The food system's in-world text as a Fusion component (brief 74 items 13 and 14: the tablet's summary rows, the meal card
-- and the hint label). A world display keeps the sign type (HudText.Face.World, Kit.Display.LabelFont), not the screen
-- HUD's face, and is made through HudText like every text, so its words, size and role are Kit.Display's. The label
-- follows its words and its role as Fusion states; it never wraps and is cut at its end (one row per display).
--
--   FoodWorldText.Label(scope, props) -> TextLabel   cleaned with scope; the caller sizes and places it
--       props.text    the words (a state or a string), shown in capitals
--       props.size    a HudText.Size name
--       props.role    a HudText.Role name or a state of one (default Primary)
--       props.align   an Enum.TextXAlignment (default Center)
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodWorldText. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodWorldText.luau.
local Fusion = require("../Packages/Fusion")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")

type Scope = HudProps.Scope
type UsedAs<T> = HudProps.UsedAs<T>

export type Props = {
	text: UsedAs<string>,
	size: string,
	role: UsedAs<string>?,
	align: Enum.TextXAlignment?,
}

local peek = Fusion.peek

local FoodWorldText = {}

function FoodWorldText.Label(scope: Scope, props: Props): TextLabel
	local role: UsedAs<string> = if props.role ~= nil then props.role else HudText.Role.Primary
	local label: TextLabel = HudText.new("TextLabel", nil, {
		text = peek(props.text),
		size = props.size,
		role = peek(role),
		face = HudText.Face.World,
	})
	table.insert(scope, label)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextXAlignment = if props.align ~= nil then props.align else Enum.TextXAlignment.Center
	local shown = scope:Computed(function(use): string
		return use(props.text)
	end)
	local look = scope:Computed(function(use): string
		return use(role)
	end)
	scope:Observer(shown):onBind(function()
		HudText.text(label, peek(shown))
	end)
	scope:Observer(look):onBind(function()
		HudText.role(label, peek(look))
	end)
	return label
end

return table.freeze(FoodWorldText)
