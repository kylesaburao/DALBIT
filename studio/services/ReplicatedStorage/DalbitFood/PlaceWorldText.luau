--!strict
-- The in-world text of the place and tablet displays (brief 36 answer 3): the table tablet's screen, the place label,
-- the switch note, the way-back disc and its caption. In-world displays keep the house sign type (Kit.Display.LabelFont
-- at LabelFontWeight), not the screen HUD's face, so these labels are made here instead of through HudText (which
-- draws screen text only). The colour is Kit.Display.Led, the transparency a text role's (Kit.Display's
-- TextPrimaryTransparency or TextSecondaryTransparency); one row, no scaling, no wrapping, cut at its end.
--
--   PlaceWorldText.ROLE               the roles: Primary (lit words), Secondary (quiet words)
--   PlaceWorldText.new(parent, D, opts) -> TextLabel   a label in `parent`, filling it; D is Kit.Display; opts: text,
--                                     px (its TextSize, design px), role (default Primary), align (a TextXAlignment,
--                                     default Center)
--   PlaceWorldText.text(label, text)  its words
--   PlaceWorldText.show(label, D, role, shown)   its role's transparency, or fully clear when not shown
--   PlaceWorldText.width(text, px, font) -> number   the px width of `text` at `px` in `font` (Kit.Detail.SIGN_FONT,
--                                     the sign type's Enum.Font, for sizing a display before it is drawn)
-- ModuleScript at ReplicatedStorage.DalbitFood.PlaceWorldText. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/PlaceWorldText.luau in the project folder.
local TextService = game:GetService("TextService")

local PlaceWorldText = {}

export type Role = "Primary" | "Secondary"
export type Opts = { text: string, px: number, role: Role?, align: Enum.TextXAlignment? }

PlaceWorldText.ROLE = table.freeze({ Primary = "Primary" :: Role, Secondary = "Secondary" :: Role })
local ROLE = PlaceWorldText.ROLE
local LABEL_NAME = "Words"
local CLEAR = 1

local function transparency(D: any, role: Role): number
	return if role == ROLE.Secondary then D.TextSecondaryTransparency else D.TextPrimaryTransparency
end

local function face(D: any): Font
	for _, weight in Enum.FontWeight:GetEnumItems() do
		if weight.Name == D.LabelFontWeight then
			return Font.new(D.LabelFont, weight)
		end
	end
	warn("PlaceWorldText: Kit.Display.LabelFontWeight " .. tostring(D.LabelFontWeight) .. " is no FontWeight")
	return Font.new(D.LabelFont)
end

function PlaceWorldText.new(parent: Instance, D: any, opts: Opts): TextLabel
	local role: Role = if opts.role ~= nil then opts.role else ROLE.Primary
	local label = Instance.new("TextLabel")
	label.Name = LABEL_NAME
	label.BackgroundTransparency = CLEAR
	label.BorderSizePixel = 0
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = face(D)
	label.TextSize = opts.px
	label.TextScaled = false
	label.TextWrapped = false
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextColor3 = D.Led
	label.TextTransparency = transparency(D, role)
	label.TextXAlignment = if opts.align ~= nil then opts.align else Enum.TextXAlignment.Center
	label.Text = opts.text
	label.Parent = parent
	return label
end

function PlaceWorldText.text(label: TextLabel, text: string)
	label.Text = text
end

function PlaceWorldText.show(label: TextLabel, D: any, role: Role, shown: boolean)
	label.TextTransparency = if shown then transparency(D, role) else CLEAR
end

-- a box wider than any one row of a display, for measuring
local UNBOUNDED = Vector2.new(math.huge, math.huge)

function PlaceWorldText.width(text: string, px: number, font: Enum.Font): number
	return TextService:GetTextSize(text, px, font, UNBOUNDED).X
end

return PlaceWorldText
