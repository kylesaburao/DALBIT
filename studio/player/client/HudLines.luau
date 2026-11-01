--!strict
-- The HUD spec's rule, highlighted row and LED announcement strip (docs/detail-notes/36/hud-components.md,
-- "HudLines"; docs/ui-spec/moonlight-hud/docs/design-system.md 5.11, 5.16 and 5.19). Every look value is
-- Kit.Display's through HudLook, every text a HudText text. Sizes are px at ReferenceHeight: put a line under its
-- panel's UIScale.
-- API:
--   HudLines.rule(parent, opts?) -> Frame: a Hairline line in Led at RuleTransparency, its parent's width;
--     `vertical` (true: Hairline wide) with `length?` px tall (default LabelHeight, a heading row's).
--   HudLines.highlight(parent) -> Frame: the highlighted row, Led at HighlightTransparency, CornerRadius corners,
--     RowGap above and below its content and ChipPaddingX each side, as tall as its content (AutomaticSize Y). Its
--     -ChipPaddingX side margin is built in (Position and Size reach ChipPaddingX past its parent's content on both
--     sides), so the row's text stays on the panel's text edge; under a parent UIListLayout (which ignores Position)
--     set that layout's HorizontalAlignment to Center. Put the row's content inside it. HudLines.lit(row, on): the
--     fill shown or clear.
--   HudLines.strip(parent, opts?) -> Strip: the LED announcement strip, StripHeight tall and as wide as its words
--     (StripPaddingX each side), Glass at GlassTransparency with no ring, a Hairline bottom line in Led at
--     RingLitTransparency and a faint second line beside it inside the strip as its glow (StripGlowTransparency); the
--     label size in Primary, one line truncated at its end (`strip.label`; a UISizeConstraint on root cuts it); opts `text?`, `keep?` (a HudText.Keep reason: Typed for the staff banner). HudLines.text(strip, text).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudLines. Mirror of studio/player/client/HudLines.luau in the project
-- folder.
local HudLook = require("./HudLook")
local HudText = require("./HudText")

local N = HudLook.Name

local HudLines = {}

export type RuleOptions = { vertical: boolean?, length: number? }

export type StripOptions = { text: string?, keep: string? }

export type Strip = { root: Frame, label: TextLabel, line: Frame, glow: Frame }

-- a fill fully clear (a highlight off, a frame that only holds others)
local CLEAR = 1

-- a borderless Frame of `colour` at `alpha`
local function fill(colour: Color3, alpha: number): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour
	f.BackgroundTransparency = alpha
	return f
end

function HudLines.rule(parent: Instance?, opts: RuleOptions?): Frame
	local line = fill(HudLook.color(N.Led), HudLook.number(N.RuleTransparency))
	local hair = HudLook.number(N.Hairline)
	if opts ~= nil and opts.vertical == true then
		local length = if opts.length ~= nil then opts.length else HudLook.number(N.LabelHeight)
		line.Size = UDim2.fromOffset(hair, length)
	else
		line.Size = UDim2.new(1, 0, 0, hair)
	end
	line.Parent = parent
	return line
end

function HudLines.highlight(parent: Instance?): Frame
	local padX, padY = HudLook.number(N.ChipPaddingX), HudLook.number(N.RowGap)
	local row = fill(HudLook.color(N.Led), HudLook.number(N.HighlightTransparency))
	row.Size = UDim2.new(1, 2 * padX, 0, 0)
	row.Position = UDim2.fromOffset(-padX, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	HudLook.corner(row, HudLook.number(N.CornerRadius))
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, padX)
	pad.PaddingRight = UDim.new(0, padX)
	pad.PaddingTop = UDim.new(0, padY)
	pad.PaddingBottom = UDim.new(0, padY)
	pad.Parent = row
	row.Parent = parent
	return row
end

function HudLines.lit(row: Frame, on: boolean)
	row.BackgroundTransparency = if on then HudLook.number(N.HighlightTransparency) else CLEAR
end

function HudLines.strip(parent: Instance?, opts: StripOptions?): Strip
	local o: StripOptions = if opts ~= nil then opts else {}
	local hair = HudLook.number(N.Hairline)
	local root = fill(HudLook.color(N.Glass), HudLook.number(N.GlassTransparency))
	root.Size = UDim2.fromOffset(0, HudLook.number(N.StripHeight))
	root.AutomaticSize = Enum.AutomaticSize.X
	local keep = o.keep
	local words: TextLabel = HudText.new("TextLabel", nil, {
		text = if o.text ~= nil then o.text else "",
		size = HudText.Size.Label,
		role = HudText.Role.Primary,
		keep = keep,
	})
	words.Size = UDim2.fromScale(0, 1)
	words.AutomaticSize = Enum.AutomaticSize.X
	words.TextTruncate = Enum.TextTruncate.AtEnd -- one line: a size limit on root cuts long words with an ellipsis
	local inset = Instance.new("UIPadding") -- the words' inset; the lines below span the whole strip
	inset.PaddingLeft = UDim.new(0, HudLook.number(N.StripPaddingX))
	inset.PaddingRight = UDim.new(0, HudLook.number(N.StripPaddingX))
	inset.Parent = words
	words.Parent = root
	local led = HudLook.color(N.Led)
	local line = fill(led, HudLook.number(N.RingLitTransparency))
	line.Size = UDim2.new(1, 0, 0, hair)
	line.Position = UDim2.new(0, 0, 1, -hair)
	line.Parent = root
	local glow = fill(led, HudLook.number(N.StripGlowTransparency))
	glow.Size = UDim2.new(1, 0, 0, hair)
	glow.Position = UDim2.new(0, 0, 1, -2 * hair) -- just above the line, inside root (a clipping CanvasGroup keeps it)
	glow.Parent = root
	root.Parent = parent
	return { root = root, label = words, line = line, glow = glow }
end

function HudLines.text(strip: Strip, text: string)
	HudText.text(strip.label, text)
end

return HudLines
