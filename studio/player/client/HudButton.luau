--!strict
-- The house Button (brief 61 items 112, 177 and 179; docs/ui-spec/moonlight-hud/components.md section 3 "Button"):
-- every pressable word or icon in a HUD panel. Six roles (HudNames.Role), one height (Kit.Display.ButtonHeight), four
-- widths (HudNames.Width), four states (HudNames.ButtonState). Its maths and looks are ButtonRoles' (pure, offline
-- tested): a role's look (ButtonRoles.look, Spend and Robux filled with `main`), its width and face, a state's paint,
-- press and pulse, the hover and press tints. Its face and ring are painted by HudChips.dress and its gamepad focus ring
-- by HudChips.focus, each in the role's look; every text is HudText's, every value Kit.Display's through HudLook.
-- API (HudTypes.ButtonApi):
--   HudButton.new(parent, spec: HudTypes.ButtonSpec, width, compact?) -> Button   the button in parent (you set
--       Position, AnchorPoint and LayoutOrder on `root`):
--       - root, the hit box: ButtonHeight tall and as wide as the width rule (ButtonRoles.width: Stack StackWidth, Half
--         the stack less RowGap halved, Row RowActionWidth, Fit its icon, words and key cap RowGap apart plus
--         ChipPaddingX each side, never under ButtonHeight: an icon alone is a ButtonHeight square); it sinks every
--         press, and runs spec.onActivated only in a state that takes one (Rest, Lit);
--       - face: the role's fill and RingWidth ring, fully round, ButtonHeight tall, or ButtonCompactHeight when
--         `compact` (inside a SlotPill only, item 179.1), centred in the hit box;
--       - the words: the Action tier's size (Kit.Display.TierActionSize, item 179.3) in the role's text role for the
--         state, centred, or after the icon (IconSize S) when there is one, one line cut short at the end; a Robux
--         `price` (an AmountSpec, HudAmountRules' words) follows them by Kit.MoonPanel.RobuxActionFormat (BUY R$ 199);
--         a `key` cap (HudChips.key) after them;
--       - hover and press (the root's GuiState): HighlightTransparency and SelectedFillTransparency tints over the face,
--         InvertInk over a filled face, Led otherwise; a hover lifts a weaker ring to HoverRingTransparency.
--   HudButton.setState(button, state)   Rest, Lit, Unavailable (the glass, the Disabled ring and words; no press) or
--       Pending (no press; after Kit.Display.PendingDelay a HudPulse outline pulses inside the face's edge, on the
--       tint so the face's own ring stays apart, steady with the player's reduce motion on); any state change ends a
--       pending wait or pulse
--   HudButton.setText(button, text)     new words (the price kept after them), the Fit width laid out anew
-- A Fit width is laid out at once at the house estimate (HudLayout.estimateWidth at TextAdvanceEstimate), then again
-- once HudText.width has measured the words. A view holds at most one filled button: ButtonRoles.looks and
-- ButtonRoles.oneFilled check a view's specs. Everything a button holds ends when its root is destroyed.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudButton. Mirror of studio/player/client/HudButton.luau in the
-- project folder.
local Players = game:GetService("Players")

local AmountRules = require("./AmountRules")
local ButtonRoles = require("./ButtonRoles")
local HudAmountRules = require("./HudAmountRules")
local HudChips = require("./HudChips")
local HudIcons = require("./HudIcons")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudPulse = require("./HudPulse")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

local N = HudLook.Name
local Interaction = ButtonRoles.Interaction
local WARN = "DalbitPlayer.HudButton: "

export type Button = {
	root: TextButton,
	face: Frame,
	tint: Frame,
	ring: UIStroke,
	words: TextLabel,
	cap: UISizeConstraint, -- the words' room
	icon: Frame?,
	key: HudChips.Key?,
	look: HudNames.ButtonRole,
	state: HudNames.ButtonState,
	text: string?,
	price: HudTypes.AmountSpec?,
	width: HudNames.Width,
	interaction: ButtonRoles.Interaction,
	live: boolean, -- false once its root is destroyed
	drawn: number, -- the words' draw count: a measure that ends after a newer draw is dropped
	scope: Scope.Scope, -- the button's lifetime, cleaned when its root is destroyed
	pending: Scope.Scope, -- the pending wait and pulse, cleaned by any state change
}

-- a text size's px: Kit.Display's <Size>TextSize
local SIZE_SUFFIX = "TextSize"
-- the root's property its pointer state is read from
local PROP = table.freeze({ GuiState = "GuiState" })
local CLEAR = 1 -- a fully clear face (Roblox's transparency scale)
local Z = table.freeze({ Tint = 1, Content = 2 }) -- the tint under the face's content
local LAYOUT = table.freeze({ Icon = 0, Words = 1, Key = 2 })

local INTERACTION: { [Enum.GuiState]: ButtonRoles.Interaction } = {
	[Enum.GuiState.Hover] = Interaction.Hover,
	[Enum.GuiState.Press] = Interaction.Press,
}

local WORDS: HudAmountRules.Words = Kit.MoonPanel
local ACTION_FORMAT: string = Kit.MoonPanel.RobuxActionFormat

local function sizes(): ButtonRoles.Sizes
	return {
		buttonHeight = HudLook.number(N.ButtonHeight),
		compactHeight = HudLook.number(N.ButtonCompactHeight),
		stackWidth = HudLook.number(N.StackWidth),
		rowGap = HudLook.number(N.RowGap),
		rowActionWidth = HudLook.number(N.RowActionWidth),
		chipPaddingX = HudLook.number(N.ChipPaddingX),
	}
end

local function tints(): ButtonRoles.Tints
	return {
		hover = HudLook.number(N.HighlightTransparency),
		press = HudLook.number(N.SelectedFillTransparency),
		hoverRing = HudLook.number(N.HoverRingTransparency),
	}
end

-- whether the player has reduce motion on (the pending pulse holds steady)
local function still(): boolean
	local player = Players.LocalPlayer
	return player ~= nil and player:GetAttribute(Kit.House.ReduceMotion) == true
end

local function actionSize(): HudNames.TextSizeName
	return HudType.look(HudNames.Tier.Action).size
end

-- the words a button shows: its text, then a price's words (RobuxActionFormat), or either alone
local function wordsOf(button: Button): string
	local text = if button.text ~= nil then button.text else ""
	local price = button.price
	if price == nil then
		return text
	end
	local priced = AmountRules.plain(HudAmountRules.words(price, WORDS))
	return if text == "" then priced else string.format(ACTION_FORMAT, text, priced)
end

-- the face's paint, the words' role and the tint for the button's state and pointer
local function paint(button: Button)
	local tokens = HudLook.role(button.look)
	local st = ButtonRoles.state(button.state)
	local role = HudChips.dress(button.face, button.ring, button.look, st.paint)
	HudText.role(button.words, role)
	if button.icon ~= nil then
		HudIcons.tint(button.icon, role)
	end
	local over = ButtonRoles.interact(tokens, button.ring.Transparency, button.interaction, st.presses, tints())
	button.ring.Transparency = over.ring
	button.tint.BackgroundColor3 = HudLook.color(if over.ink then N.InvertInk else N.Led)
	button.tint.BackgroundTransparency = over.tint
end

-- the hit box's width for `wordsPx` of words, and the words' room inside it
local function fit(button: Button, wordsPx: number)
	local S = sizes()
	local parts: { number } = {}
	if button.icon ~= nil then
		table.insert(parts, HudLook.iconPx(HudNames.IconSize.S))
	end
	local hasWords = button.words.Visible
	if hasWords then
		table.insert(parts, wordsPx)
	end
	if button.key ~= nil then
		table.insert(parts, HudLook.number(N.KeyCapSize))
	end
	local content = ButtonRoles.contentWidth(parts, S.rowGap)
	local w = math.ceil(ButtonRoles.width(button.width, S, content))
	button.root.Size = UDim2.fromOffset(w, S.buttonHeight)
	-- a Fit is as wide as its words, so they are never cut; a fixed width cuts them at its room
	local room = w - 2 * S.chipPaddingX - (content - (if hasWords then wordsPx else 0))
	local most = if button.width == HudNames.Width.Fit then math.huge else math.max(room, 0)
	button.cap.MaxSize = Vector2.new(most, math.huge)
end

-- the words drawn and the width laid out: at the estimate now, at the measure once it returns (Fit only)
local function draw(button: Button)
	button.drawn += 1
	local mine = button.drawn
	local words = wordsOf(button)
	HudText.text(button.words, words)
	button.words.Visible = words ~= ""
	local size = actionSize()
	local px = HudLook.number(size .. SIZE_SUFFIX)
	fit(button, HudLayout.estimateWidth(HudText.upper(words), px, HudLook.number(N.TextAdvanceEstimate)))
	if button.width ~= HudNames.Width.Fit or words == "" then
		return
	end
	task.spawn(function()
		local measured = HudText.width(words, size)
		if button.live and mine == button.drawn then
			fit(button, measured)
		end
	end)
end

-- the face: centred in the hit box, `h` tall, its tint and its content row inside
local function face(root: TextButton, h: number): (Frame, Frame, Frame, UIStroke)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.new(1, 0, 0, h)
	f.BorderSizePixel = 0
	HudLook.corner(f)
	local ring = HudText.ring(f, HudText.RingRole.Rest)
	local tint = Instance.new("Frame")
	tint.Size = UDim2.fromScale(1, 1)
	tint.BorderSizePixel = 0
	tint.BackgroundTransparency = CLEAR
	tint.ZIndex = Z.Tint
	HudLook.corner(tint)
	tint.Parent = f
	local content = Instance.new("Frame")
	content.Size = UDim2.fromScale(1, 1)
	content.BackgroundTransparency = CLEAR
	content.ZIndex = Z.Content
	content.Parent = f
	f.Parent = root
	return f, tint, content, ring
end

-- the content's row: centred, or from the left after an icon; RowGap apart, ChipPaddingX each side
local function row(content: Frame, fromLeft: boolean)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = if fromLeft then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, HudLook.number(N.RowGap))
	layout.Parent = content
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, HudLook.number(N.ChipPaddingX))
	pad.PaddingRight = UDim.new(0, HudLook.number(N.ChipPaddingX))
	pad.Parent = content
end

-- the words: one line at the Action size, as wide as they are up to their room (the constraint, which fit sets), cut
-- short at the end
local function wordsLabel(content: Frame): (TextLabel, UISizeConstraint)
	local opts: HudText.Options = { text = "", size = actionSize() }
	local t: TextLabel = HudText.new("TextLabel", nil, opts)
	t.Size = UDim2.fromScale(0, 1)
	t.AutomaticSize = Enum.AutomaticSize.X
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.LayoutOrder = LAYOUT.Words
	local cap = Instance.new("UISizeConstraint")
	cap.Parent = t
	t.Parent = content
	return t, cap
end

local function checkSpec(spec: HudTypes.ButtonSpec)
	local Role = HudNames.Role
	if spec.main == true and spec.role ~= Role.Primary and not ButtonRoles.takesMain(spec.role) then
		warn(WARN .. "main fills Spend and Robux only; a " .. spec.role .. " button keeps its own look")
	end
	if spec.price ~= nil and spec.role ~= Role.Robux then
		warn(WARN .. "a price belongs on a Robux button; this " .. spec.role .. " button shows it as words")
	end
end

local function setState(button: Button, state: HudNames.ButtonState)
	button.pending:clean()
	button.state = state
	paint(button)
	if not ButtonRoles.state(state).pending then
		return
	end
	local waiting = true
	button.pending:add(function()
		waiting = false
	end)
	task.delay(HudLook.number(N.PendingDelay), function()
		if not waiting then
			return
		end
		local look = ButtonRoles.pending(HudLook.role(button.look), HudLook.color(N.InvertInk))
		if look.outline then
			local stop = HudPulse.outline(button.tint, look.colour, still())
			button.pending:add(stop)
		end
	end)
end

local function setText(button: Button, text: string)
	button.text = text
	draw(button)
end

-- the hit box and its lifetime: presses, the pointer's state, the end
local function wire(button: Button, onActivated: () -> ())
	local root = button.root
	local scope = button.scope
	scope:add(root.Activated:Connect(function()
		if ButtonRoles.state(button.state).presses then
			onActivated()
		end
	end))
	scope:add(root:GetPropertyChangedSignal(PROP.GuiState):Connect(function()
		local now: ButtonRoles.Interaction? = INTERACTION[root.GuiState]
		button.interaction = if now ~= nil then now else Interaction.Idle
		paint(button)
	end))
	scope:add(function()
		button.live = false
		button.pending:clean()
	end)
	root.Destroying:Once(function()
		scope:clean()
	end)
end

local function new(parent: Instance, spec: HudTypes.ButtonSpec, width: HudNames.Width, compact: boolean?): Button
	checkSpec(spec)
	local S = sizes()
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	root.BackgroundTransparency = CLEAR
	root.BorderSizePixel = 0
	root.Active = true -- it sinks every press in every state; the state decides whether one acts
	root.Size = UDim2.fromOffset(S.buttonHeight, S.buttonHeight)
	local f, tint, content, ring = face(root, ButtonRoles.faceHeight(S, compact))
	local hasText = spec.text ~= nil and spec.text ~= ""
	row(content, spec.icon ~= nil and (hasText or spec.price ~= nil))
	local icon: Frame? = nil
	if spec.icon ~= nil then
		local glyph = HudIcons.new(content, spec.icon, { size = HudNames.IconSize.S })
		glyph.LayoutOrder = LAYOUT.Icon
		icon = glyph
	end
	local words, cap = wordsLabel(content)
	local key: HudChips.Key? = nil
	if spec.key ~= nil then
		local keyCap = HudChips.key(content, spec.key)
		keyCap.root.LayoutOrder = LAYOUT.Key
		key = keyCap
	end
	local look: HudNames.ButtonRole = ButtonRoles.look(spec.role, spec.main)
	HudChips.focus(root, look)
	local button: Button = {
		root = root,
		face = f,
		tint = tint,
		ring = ring,
		words = words,
		cap = cap,
		icon = icon,
		key = key,
		look = look,
		state = HudNames.ButtonState.Rest,
		text = spec.text,
		price = spec.price,
		width = width,
		interaction = Interaction.Idle,
		live = true,
		drawn = 0,
		scope = Scope.new(),
		pending = Scope.new(),
	}
	wire(button, spec.onActivated)
	draw(button)
	setState(button, if spec.state ~= nil then spec.state else HudNames.ButtonState.Rest)
	root.Parent = parent
	return button
end

local HudButton: HudTypes.ButtonApi<Button> = table.freeze({ new = new, setState = setState, setText = setText })

return HudButton
