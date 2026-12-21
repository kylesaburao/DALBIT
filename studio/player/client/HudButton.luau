--!strict
-- The house Button (brief 61 items 112, 177, 179 and 184; docs/ui-spec/moonlight-hud/components.md section 3
-- "Button"), a Fusion component: every pressable word or icon in a HUD panel. Six roles (HudNames.Role), one height
-- (Kit.Display.ButtonHeight), five widths (HudNames.Width), four states (HudNames.ButtonState). Its maths and looks are
-- ButtonRoles' (pure, offline tested): a role's look (ButtonRoles.look, Spend and Robux filled with `main`), its width
-- and face, a state's paint, press and pulse, the hover and press tints. Its face and ring are painted by HudChips.dress
-- and its gamepad focus ring by HudChips.focus, each in the role's look; every text is HudText's, every value
-- Kit.Display's through HudLook.
-- API (HudProps.ButtonApi):
--   HudButton.Button(scope, { spec: UsedAs<HudTypes.ButtonSpec>, width, compact? }) -> TextButton   the hit box, which
--       follows the spec state (its role and `main`, words, price, icon, key, state and press all in place):
--       - the hit box: ButtonHeight tall and as wide as the width rule (ButtonRoles.width: Stack StackWidth, Half the
--         stack less RowGap halved, Row RowActionWidth, Fit its icon, words and key cap RowGap apart plus ChipPaddingX
--         each side, never under ButtonHeight: an icon alone is a ButtonHeight square; Panel its parent's full width,
--         the lift-slot Pane's content, which its Pane sizes to at least ButtonRoles.width's Panel width from
--         ButtonRoles.panelContent of Kit.Lifts.Hud.Width, so its words are never cut); it sinks every press, and runs
--         the spec's onActivated only in a state that takes one (Rest, Lit);
--       - face: the role's fill and RingWidth ring (HudChips.ring: inside the face's edge, so the drawn face
--         is the box and stacked faces stand RowGap apart), fully round, ButtonHeight tall, or ButtonCompactHeight when
--         `compact` (inside a SlotPill only, item 179.1), centred in the hit box;
--       - a `clock` (an Unavailable button only, ButtonRoles.state's clock): a VALUE-tier text at the Secondary role, 55
--         percent, after the words and key cap, the countdown to when the button returns;
--       - the words: the Action tier's size (Kit.Display.TierActionSize, item 179.3) in the role's text role for the
--         state, centred, or after the icon (IconSize S) when there is one, one line cut short at the end; a `price`
--         (an AmountSpec on any role, HudAmountRules' words) follows them: Robux as words by
--         Kit.MoonPanel.RobuxActionFormat (BUY R$ 199, GIFT R$ 199), MOON as the Amount run (the coin, then the figure,
--         Amount.into at the words' size and role) by Kit.MoonPanel.SpendActionFormat (UNLOCK, the coin, 2,500), the words
--         HudAmountRules.action's;
--         a `key` cap (HudChips.key) after them, its drawn width the one the width rule keeps for it, painted for the
--         face by HudChips.keyFace (ink on a solid face, the words' role there; else Primary);
--       - hover and press (the root's GuiState): HighlightTransparency and SelectedFillTransparency tints over the face,
--         InvertInk over a filled face, Led otherwise; a hover lifts a weaker ring to HoverRingTransparency;
--       - states: Rest, Lit, Unavailable (the glass, the Disabled ring and words; no press) or Pending (no press; after
--         Kit.Display.PendingDelay a HudPulse outline pulses inside the face's edge, over the tint so the face's own
--         ring stays apart, in the role's ring colour, or on a filled face in InvertInk RingWidth further in, inside the
--         face's ring, so it shows on the fill (ButtonRoles.pending); steady with the player's reduce motion on); a new
--         state ends a pending wait or pulse, a spec change that keeps the state leaves it running.
-- A Fit width is laid out at once at the house estimate (HudLayout.estimateWidth at TextAdvanceEstimate), then again
-- once HudText.width has measured the words (a MOON price measured as its words, MOON written out, never narrower than
-- the run). A spec's fault (main on a role it doesn't fill) warns once while it lasts. A view holds at most one filled button: ButtonRoles.looks and
-- ButtonRoles.oneFilled check a view's specs. Everything the button holds is cleaned with scope.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudButton. Mirror of studio/player/client/HudButton.luau in the
-- project folder.
local Players = game:GetService("Players")

local Amount = require("./Amount")
local AmountRules = require("./AmountRules")
local ButtonRoles = require("./ButtonRoles")
local Fusion = require("../Packages/Fusion")
local HudFocus = require("./HudFocus")
local HudFontMetrics = require("./HudFontMetrics")
local HudAmountRules = require("./HudAmountRules")
local HudChips = require("./HudChips")
local HudIcons = require("./HudIcons")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudPulse = require("./HudPulse")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypeRules = require("./HudTypeRules")
local HudTypes = require("./HudTypes")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")

local peek, Children, OnEvent, OnChange = Fusion.peek, Fusion.Children, Fusion.OnEvent, Fusion.OnChange
local N = HudLook.Name
local Interaction = ButtonRoles.Interaction
local WARN = "DalbitPlayer.HudButton: "

-- a button's drawn parts and what it shows now
type Button = {
	corners: { UICorner },
	screen: HudLook.Screen?,
	pixels: number?,
	root: TextButton,
	face: Frame,
	tint: Frame,
	outline: Frame, -- the pending outline's box: the face, or inset inside its ring on a filled face
	ring: UIStroke,
	ringColor: Color3?,
	content: Frame,
	words: TextLabel,
	cap: UISizeConstraint, -- the words' room
	icon: Frame?,
	iconName: string?,
	key: HudChips.Key?,
	keyText: string?,
	clock: TextLabel?, -- an Unavailable button's clock after its words
	clockText: string?,
	look: HudNames.ButtonRole,
	state: HudNames.ButtonState,
	shown: string, -- the words drawn
	width: HudNames.Width,
	interaction: ButtonRoles.Interaction,
	live: boolean, -- false once its scope is cleaned
	drawn: number, -- the words' draw count: a measure that ends after a newer draw is dropped
	pending: Scope.Scope, -- the pending wait and pulse, cleaned by any state change
	warned: string?, -- the spec's fault last warned of
}

-- a text size's px: Kit.Display's <Size>TextSize
local SIZE_SUFFIX = "TextSize"
local ACCENT_RING_REST = 0.4 -- the six-tenths outline in the approved dance sheet
local CLEAR = 1 -- a fully clear face (Roblox's transparency scale)
local Z = table.freeze({ Tint = 1, Content = 2 }) -- the tint under the face's content
local LAYOUT = table.freeze({ Icon = 0, Words = 1, Key = 2, Clock = 3 })
local EVENT = table.freeze({ Activated = "Activated" })
local PROP = table.freeze({ GuiState = "GuiState" })

local INTERACTION: { [Enum.GuiState]: ButtonRoles.Interaction } = {
	[Enum.GuiState.Hover] = Interaction.Hover,
	[Enum.GuiState.Press] = Interaction.Press,
}

local WORDS: HudAmountRules.ActionWords = Kit.MoonPanel

local function sizes(): ButtonRoles.Sizes
	return {
		buttonHeight = HudLook.number(N.ButtonHeight),
		compactHeight = HudLook.number(N.ButtonCompactHeight),
		stackWidth = HudLook.number(N.StackWidth),
		rowGap = HudLook.number(N.RowGap),
		rowActionWidth = HudLook.number(N.RowActionWidth),
		chipPaddingX = HudLook.number(N.ChipPaddingX),
		panelWidth = ButtonRoles.panelContent(
			Kit.Lifts.Hud.Width,
			HudLook.number(N.RingWidth),
			HudLook.number(N.PanelPadding)
		),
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

-- the words a spec shows: its text, then its price (HudAmountRules.action: a MOON price marked, for Amount.into)
local function wordsOf(spec: HudTypes.ButtonSpec): string
	return HudAmountRules.action(if spec.text ~= nil then spec.text else "", spec.price, WORDS)
end

-- the face's paint, the words' role and the tint for the button's look, state and pointer
local function paint(button: Button)
	local tokens = HudLook.role(button.look)
	local st = ButtonRoles.state(button.state)
	local role = HudChips.dress(button.face, button.ring, button.look, st.paint)
	if button.ringColor ~= nil and button.look == HudNames.ButtonRole.Secondary and st.presses then
		button.ring.Color = button.ringColor
		button.ring.Transparency = math.min(button.ring.Transparency, ACCENT_RING_REST)
	end
	HudChips.focus(button.root, button.look)
	HudText.role(button.words, role)
	if button.icon ~= nil then
		HudIcons.tint(button.icon, role)
	end
	if button.key ~= nil then
		HudChips.keyFace(button.key, button.look, st.paint)
	end
	local over = ButtonRoles.interact(tokens, button.ring.Transparency, button.interaction, st.presses, tints())
	button.ring.Transparency = over.ring
	button.tint.BackgroundColor3 = HudLook.color(if over.ink then N.InvertInk else N.Led)
	button.tint.BackgroundTransparency = over.tint
end

-- the hit box's width for `wordsPx` of words, and the words' room inside it
local function fit(button: Button, wordsPx: number)
	local S = sizes()
	if button.screen ~= nil then
		S.buttonHeight = button.screen.Target
	end
	local parts: { number } = {}
	if button.icon ~= nil then
		table.insert(parts, HudLook.iconPx(HudNames.IconSize.S))
	end
	local hasWords = button.words.Visible
	-- A physical Fit has a measured width. AutomaticSize with AtEnd can round
	-- the text box below that width and truncate a short word such as CLOSE.
	if hasWords and button.width == HudNames.Width.Fit and button.screen ~= nil then
		wordsPx = HudTypeRules.boxOf(wordsPx)
		button.words.AutomaticSize = Enum.AutomaticSize.None
		button.words.Size = UDim2.new(0, wordsPx, 1, 0)
		button.words.TextTruncate = Enum.TextTruncate.None
	end
	if hasWords then
		table.insert(parts, wordsPx)
	end
	local key = button.key
	if key ~= nil then
		table.insert(parts, key.root.Size.X.Offset)
	end
	local content = ButtonRoles.contentWidth(parts, S.rowGap)
	local w = math.ceil(ButtonRoles.width(button.width, S, content))
	local panel = button.width == HudNames.Width.Panel
	-- a Panel fills its Pane's content, which is never narrower than its width rule
	button.root.Size = if panel then UDim2.new(1, 0, 0, S.buttonHeight) else UDim2.fromOffset(w, S.buttonHeight)
	-- a Fit or a Panel is as wide as its words, so they are never cut; a fixed width cuts them at its room
	local room = w - 2 * S.chipPaddingX - (content - (if hasWords then wordsPx else 0))
	local most = if button.width == HudNames.Width.Fit or panel then math.huge else math.max(room, 0)
	button.cap.MaxSize = Vector2.new(most, math.huge)
end

-- the words drawn and the width laid out: at the estimate now, at the measure once it returns (Fit only)
local function draw(button: Button)
	button.drawn += 1
	local mine = button.drawn
	local size = actionSize()
	if button.pixels ~= nil then
		HudText.pixels(button.words, button.pixels)
	end
	Amount.into(button.words, button.shown, HudType.look(HudNames.Tier.Action))
	local words = AmountRules.plain(button.shown)
	button.words.Visible = words ~= ""
	if button.pixels ~= nil then
		fit(button, HudFontMetrics.width(HudText.upper(words), button.pixels))
		return
	end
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

-- the content's row direction: centred, or from the left after an icon with words
local function align(button: Button, spec: HudTypes.ButtonSpec)
	local layout = button.content:FindFirstChildWhichIsA("UIListLayout")
	if layout ~= nil then
		local fromLeft = spec.icon ~= nil and button.shown ~= ""
		layout.HorizontalAlignment = if fromLeft then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center
	end
end

-- the icon and key cap the spec asks for, made or ended when they change; whether either changed
local function parts(button: Button, spec: HudTypes.ButtonSpec): boolean
	local changed = spec.icon ~= button.iconName or spec.key ~= button.keyText
	if spec.icon ~= button.iconName then
		if button.icon ~= nil then
			button.icon:Destroy()
			button.icon = nil
		end
		if spec.icon ~= nil then
			local glyph = HudIcons.new(button.content, spec.icon, { size = HudNames.IconSize.S })
			glyph.LayoutOrder = LAYOUT.Icon
			button.icon = glyph
		end
		button.iconName = spec.icon
	end
	if spec.key ~= button.keyText then
		if button.key ~= nil then
			HudChips.destroy(button.key)
			button.key = nil
		end
		if spec.key ~= nil then
			local keyCap = HudChips.key(button.content, spec.key)
			keyCap.root.LayoutOrder = LAYOUT.Key
			button.key = keyCap
		end
		button.keyText = spec.key
	end
	-- the clock: only an Unavailable button carries it (ButtonRoles.state's clock)
	local state: HudNames.ButtonState = if spec.state ~= nil then spec.state else HudNames.ButtonState.Rest
	local clock = if ButtonRoles.state(state).clock then spec.clock else nil
	if clock ~= button.clockText then
		if button.clock ~= nil then
			button.clock:Destroy()
			button.clock = nil
		end
		if clock ~= nil then
			local size: string = HudType.look(HudNames.Tier.Value).size
			local role: string = HudText.Role.Secondary
			local label: TextLabel =
				HudText.new("TextLabel", button.content, { text = clock, size = size, role = role })
			label.LayoutOrder = LAYOUT.Clock
			label.AutomaticSize = Enum.AutomaticSize.XY
			button.clock = label
		end
		button.clockText = clock
		changed = true
	end
	return changed
end

-- what is wrong with a spec, or nil
local function fault(spec: HudTypes.ButtonSpec): string?
	if spec.main == true and spec.role ~= HudNames.Role.Primary and not ButtonRoles.takesMain(spec.role) then
		return "main fills Spend and Robux only; a " .. spec.role .. " button keeps its own look"
	end
	return nil
end

-- a spec's fault warned of once while it lasts
local function checkSpec(button: Button, spec: HudTypes.ButtonSpec)
	local now = fault(spec)
	if now ~= nil and now ~= button.warned then
		warn(WARN .. now)
	end
	button.warned = now
end

-- a new state: the pending wait and pulse end, and a Pending starts its wait
local function setState(button: Button, state: HudNames.ButtonState)
	button.pending:clean()
	button.state = state
	if not ButtonRoles.state(state).pending then
		return
	end
	local waiting = true
	button.pending:add(function()
		waiting = false
	end)
	task.delay(HudLook.number(N.PendingDelay), function()
		if not waiting or not button.live then
			return
		end
		local look =
			ButtonRoles.pending(HudLook.role(button.look), HudLook.color(N.InvertInk), HudLook.number(N.RingWidth))
		if look.outline then
			button.outline.Size = UDim2.new(1, -2 * look.inset, 1, -2 * look.inset)
			local stop = HudPulse.outline(button.outline, look.colour, still())
			button.pending:add(stop)
		end
	end)
end

-- the spec applied: parts, look, words and width, state
local function apply(button: Button, spec: HudTypes.ButtonSpec)
	checkSpec(button, spec)
	local reshaped = parts(button, spec)
	button.look = ButtonRoles.look(spec.role, spec.main)
	local shown = wordsOf(spec)
	local style = button.screen
	if style ~= nil then
		local main = ButtonRoles.filled(HudLook.role(button.look))
		local pixels = if spec.role == HudNames.Role.Tertiary or spec.state == HudNames.ButtonState.Unavailable
			then style.Meta
			elseif main then style.Action
			else style.Support
		reshaped = reshaped or pixels ~= button.pixels
		button.pixels = pixels
		local radius = if main then UDim.new(0, style.ControlRadius) else UDim.new(0.5, 0)
		for _, corner in button.corners do
			corner.CornerRadius = radius
		end
	end
	-- the first apply, new words or a new icon or key cap lay the width out anew
	if button.drawn == 0 or reshaped or shown ~= button.shown then
		button.shown = shown
		draw(button)
	end
	align(button, spec)
	local state: HudNames.ButtonState = if spec.state ~= nil then spec.state else HudNames.ButtonState.Rest
	if state ~= button.state then
		setState(button, state)
	end
	paint(button)
end

-- the face: centred in the hit box, `h` tall, its tint (with the pending outline's box over it) and its content row
-- inside
local function face(scope: HudProps.Scope, h: number): (Frame, Frame, Frame, UIStroke, Frame, { UICorner })
	local S = sizes()
	local outline = scope:New("Frame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundTransparency = CLEAR,
	}) :: Frame
	local outlineCorner = HudLook.corner(outline)
	local tint = scope:New("Frame")({
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundTransparency = CLEAR,
		ZIndex = Z.Tint,
		[Children] = { outline },
	}) :: Frame
	local tintCorner = HudLook.corner(tint)
	local content = scope:New("Frame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = CLEAR,
		ZIndex = Z.Content,
		[Children] = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, S.rowGap),
			}),
			scope:New("UIPadding")({
				PaddingLeft = UDim.new(0, S.chipPaddingX),
				PaddingRight = UDim.new(0, S.chipPaddingX),
			}),
		},
	}) :: Frame
	local f = scope:New("Frame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 0, 0, h),
		BorderSizePixel = 0,
		[Children] = { tint, content },
	}) :: Frame
	local faceCorner = HudLook.corner(f)
	return f, tint, content, HudChips.ring(f), outline, { faceCorner, tintCorner, outlineCorner }
end

-- the words: one line at the Action size, as wide as they are up to their room (the constraint, which fit sets), cut
-- short at the end
local function wordsLabel(scope: HudProps.Scope, content: Frame): (TextLabel, UISizeConstraint)
	local opts: HudText.Options = { text = "", size = actionSize() }
	local t: TextLabel = HudText.new("TextLabel", nil, opts)
	t.Size = UDim2.fromScale(0, 1)
	t.AutomaticSize = Enum.AutomaticSize.X
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.LayoutOrder = LAYOUT.Words
	local cap = scope:New("UISizeConstraint")({ Parent = t }) :: UISizeConstraint
	t.Parent = content
	table.insert(scope, t)
	return t, cap
end

local function Button(scope: HudProps.Scope, props: HudProps.ButtonProps): TextButton
	local S = sizes()
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	table.insert(scope, root)
	local f, tint, content, ring, outline, corners = face(scope, ButtonRoles.faceHeight(S, props.compact))
	local words, cap = wordsLabel(scope, content)
	local button: Button = {
		screen = nil,
		pixels = nil,
		root = root,
		face = f,
		tint = tint,
		outline = outline,
		corners = corners,
		ring = ring,
		ringColor = props.ringColor,
		content = content,
		words = words,
		cap = cap,
		icon = nil,
		iconName = nil,
		key = nil,
		keyText = nil,
		clock = nil,
		clockText = nil,
		look = HudNames.ButtonRole.Secondary,
		state = HudNames.ButtonState.Rest,
		shown = "",
		width = props.width,
		interaction = Interaction.Idle,
		live = true,
		drawn = 0,
		pending = Scope.new(),
		warned = nil,
	}
	table.insert(scope, function()
		button.live = false
		button.pending:clean()
	end)
	local function activate()
		if ButtonRoles.state(button.state).presses then
			local spec: HudTypes.ButtonSpec = peek(props.spec)
			spec.onActivated()
		end
	end
	local compact = props.screenCompact
	if compact ~= nil then
		table.insert(scope, HudFocus.bind(root, activate))
		scope:Observer(compact):onBind(function()
			local style = HudLook.screen(peek(compact))
			button.screen = style
			f.Size = UDim2.new(1, 0, 0, style.Target)
			if button.drawn > 0 then
				apply(button, peek(props.spec))
			end
		end)
	end
	scope:Hydrate(root)({
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Active = true, -- it sinks every press in every state; the state decides whether one acts
		Size = UDim2.fromOffset(S.buttonHeight, S.buttonHeight),
		[Children] = { f },
		[OnEvent(EVENT.Activated)] = if compact == nil then activate else nil,
		[OnChange(PROP.GuiState)] = function(gui: Enum.GuiState)
			local now: ButtonRoles.Interaction? = INTERACTION[gui]
			button.interaction = if now ~= nil then now else Interaction.Idle
			paint(button)
		end,
	})
	scope:Observer(props.spec):onBind(function()
		apply(button, peek(props.spec))
	end)
	return root
end

local HudButton: HudProps.ButtonApi = table.freeze({ Button = Button })

return HudButton
