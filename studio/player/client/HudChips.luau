--!strict
-- The HUD spec's chips, actions, cancel buttons, pills, tags and key caps (docs/detail-notes/36/hud-components.md,
-- "HudChips"; docs/ui-spec/moonlight-hud/docs/design-system.md 5.2 to 5.4, 5.9, 5.10, 5.15 and section 6). Every look
-- value is Kit.Display's through HudLook, every text a HudText text, every state a HudNames name. Sizes are px at
-- ReferenceHeight: put a component under its panel's UIScale. A handle's connections are on its own instances, so
-- `handle.root:Destroy()` (HudChips.destroy) ends them; callbacks never fire for a value set by code.
-- API:
--   HudChips.chip(parent, opts) -> Chip: opts `text?`, `icon?` (a HudIcons name, IconSize.S), `kind` (ChipKind,
--     default Chip), `state` (State, default Rest), `accent?` (a Color3 replacing the lit LED: the ring while lit and
--     the fill), `fill?` (true: the accent at AccentFillTransparency inside), `ink?` (true: an InvertInk face instead
--     of the glass), `height?` (px; default the role's Height, Secondary's ChipHeight), `size?` (the label's
--     HudText.Size; default Chip), `key?` (a HudChips.key cap after the label, RowGap apart: photo mode's UP [E]),
--     `face?` (the label's HudText.Face; default Hud; World for an in-world chip, the tablet's MENU button; the key cap
--     and icon keep theirs), `keep?` (a HudText.Keep reason, as a pill's: a chip showing a player's name keeps its
--     case, also through HudChips.text), `onActivated?`.
--     `maxWidth?` (px, a Chip only): the chip grows to fit its words up to maxWidth, past which it stays maxWidth wide and
--     its label is cut short at its end (one line, TextTruncate AtEnd), the side padding, icon and key cap kept inside.
--     `pressable?` (true: an Unavailable chip keeps its Unavailable look but still takes a press and fires onActivated,
--     an unowned item that opens the shop; default false, an Unavailable chip takes no press).
--     `role?` (a HudNames.ButtonRole, default Secondary, the Led ring): the chip's face, text roles, ring, gamepad
--     focus ring and default height are its role's (Kit.Display's Button<Role><Token>, HudLook.role,
--     ButtonRoles.paint); `accent`, `fill`, `ink` and `height` given win over the role's; a Cancel keeps its own look
--     in any role.
--     `root` is a TextButton; `icon` and `key` are the drawn icon and cap when asked for. Corners fully round.
--     Shapes: Chip `height` tall, ChipPaddingX each side of its label, as wide as its content (AutomaticSize X);
--     RowAction RowActionWidth wide (or `width?` px: a row actions' column sized to its widest label), label centred;
--     Footer and Cancel its parent's width, label centred (Cancel: the CancelFill face, its ring the spec's matching
--     border drawn over that fill, HudLayout.over of the fill on itself, so it reads as a lighter edge; the label lit);
--     Square `height` square, an icon only. On RowAction, Footer and Cancel the label fills the chip's width less
--     ChipPaddingX each side and any icon and key cap (with their gaps), its words centred on one line and cut short at
--     the end when too long (TextTruncate AtEnd), so a long label never spills.
--     States, each the role's (ButtonRoles.paint): Rest its rest ring and text (Secondary's: ring Rest, text
--     Secondary); Lit its lit ring (or the accent) and text (Secondary's: ring Lit, text Primary); Unavailable, for
--     every role, the glass with the ring and text Disabled; it still sinks a press (Active), so the press never
--     reaches the world under it, but fires onActivated only when `pressable`. No hover change (the spec has none on
--     chips). A key cap's ring follows the state in the role's ring colour: Rest at its own KeyRingTransparency, Lit at
--     RingLitTransparency (or the accent), Unavailable the Disabled ring; its label stays Primary. Gamepad focus: the
--     chip's SelectionImageObject is its role's focus ring, a RingWidth line in the role's Focus colour ButtonFocusGap
--     px outside it, filled with the Focus colour at SelectedFillTransparency on a role with no face (Tertiary;
--     ButtonRoles.focusFill). Every role works the same way: SpendMain and RobuxMain (the filled main spends) and
--     Primary are MainButtonHeight tall by their tokens.
--   HudChips.state(chip, state, tween?), HudChips.fill(chip, on), HudChips.text(chip | pill, text).
--   HudChips.dress(root, ring, role, state, tween?) -> text role: a button drawn outside HudChips.chip (a MoonLook
--     chip) painted in a role and state: its face and ring (ButtonRoles.paint) and its gamepad focus ring; it returns
--     the text role its words take, for the caller's HudText.role.
--   HudChips.ring(parent) -> UIStroke: a button's RingWidth ring in the Rest ring role, drawn inside parent's edge
--     (ButtonRoles.RingInside: the drawn face is its box, so stacked faces stand RowGap apart), for HudChips.dress or
--     HudChips.state to paint; every chip, HudButton and hand-drawn button face takes its ring here.
--   HudChips.focus(root, role?, inside?, radius?): any button's gamepad focus ring in a role (default Secondary: the Led
--     ring), as a chip's: a selection track's option, a MOON card; `inside` draws its line just inside root's edge
--     instead (an option in a list that scrolls flush to its lane, where a ring outside would be clipped); `radius`
--     (root's corner radius, px: a Card's CornerRadius) gives it corners concentric with root's, else it is fully round.
--   HudChips.pending(chip, still) -> stop: the chip's ring pulses (HudPulse.ring; the accent, else the role's ring
--     colour) until stop, which repaints the ring for the chip's state at once; `still` holds it steady. Meanwhile
--     HudChips.state leaves the ring to the pulse (its text, face and key ring still update), and the label and fill
--     never change for it. A new pending on the same chip ends the last one. stop is safe to call twice and after the
--     chip is destroyed.
--   HudChips.pair(parent, optsA, optsB) -> (Chip, Chip, Frame): two chips (kind default Footer) in equal halves
--     RowGap apart, in a transparent row ChipHeight tall and its parent's width.
--   HudChips.pill(parent, opts) -> Pill: `text`, `size` (PillSize: Small PillSmallHeight with the label size and
--     ChipPaddingX, Large ChipHeight with the chip size and PillLargePaddingX, Toast PillToastHeight as Large with no
--     ring: a toast is never a button), `icon?`, `keep?` (a HudText.Keep reason). The glass face (Button at
--     ButtonTransparency), the resting ring (none on a Toast). HudChips.show(pill, shown, tween?).
--   HudChips.tag(parent, text, opts?) -> Tag: TagHeight tall, a Hairline ring at RingTransparency, the label size in
--     Secondary. `opts.keep?` (a HudText.Keep reason, as a pill's) lets a tag holding a player's name keep its case;
--     `opts.padX?` (px) sets its words' inset from its round ends (default TagPaddingX; the MOON index's NEW pill);
--     `opts.icon?` (a HudIcons name) draws that glyph at the words' size (LabelTextSize) in their role, TightGap before
--     them (the MOON header's SAVING OFF); `tag.icon` is it, and hiding the words (tag.label.Visible) leaves it alone;
--     `opts.role?` (a HudText.Role) sets the words' role (default Secondary; the sky car's plate in Primary); `opts.ring`
--     false draws no ring (the sky car's VIP ONLY).
--   HudChips.key(parent, key, opts?) -> Key: a key cap, its box HousePromptRules.keyCap's (KeyCapSize square, wider
--     only for words past KeyPaddingX each side, by the HUD face's measured advances, HudFontMetrics), KeyCapRadius
--     corners, a ring at KeyRingTransparency drawn inside the box's edge, so the drawn cap is its box (`strong`: the
--     Strong ring role, over a busy scene), the label size in Primary, centred.
--   HudChips.keyFace(key, role, state, tween?): repaints a key cap for the face of a button in `role` and `state`: its
--     words in ButtonRoles.keyRole's text role (on a solid face the face's own, ink on the Led face; else Primary; an
--     Unavailable face's own dim role, so the cap dims with its button) and
--     its ring that role's colour at KeyRingTransparency; HudButton calls it with every paint.
--   HudChips.destroy(handle).
-- Icons are HudIcons' at IconSize.S, before the label, in the label's text role (a pill's fades with it).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudChips. Mirror of studio/player/client/HudChips.luau in the project
-- folder.
local TweenService = game:GetService("TweenService")

local ButtonRoles = require("./ButtonRoles")
local HousePromptRules = require("./HousePromptRules")
local HudFontMetrics = require("./HudFontMetrics")
local HudIcons = require("./HudIcons")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudPulse = require("./HudPulse")
local HudNames = require("./HudNames")
local HudText = require("./HudText")

local N = HudLook.Name
local State, ChipKind, PillSize, ButtonRole = HudNames.State, HudNames.ChipKind, HudNames.PillSize, HudNames.ButtonRole

local HudChips = {}

export type ChipOptions = {
	text: string?,
	icon: string?,
	kind: HudNames.ChipKind?,
	state: HudNames.State?,
	accent: Color3?,
	fill: boolean?,
	ink: boolean?,
	height: number?,
	size: string?,
	key: string?,
	face: HudText.Face?,
	keep: string?,
	maxWidth: number?,
	pressable: boolean?,
	width: number?,
	role: HudNames.ButtonRole?,
	onActivated: (() -> ())?,
}

export type Chip = {
	root: TextButton,
	label: TextLabel,
	icon: Frame?,
	key: Key?,
	ring: UIStroke,
	kind: HudNames.ChipKind,
	state: HudNames.State,
	accent: Color3?,
	filled: boolean,
	ink: boolean,
	pressable: boolean,
	role: HudNames.ButtonRole,
	activated: RBXScriptConnection,
	pending: (() -> ())?, -- the stop of the pending pulse on its ring, while one runs (HudChips.pending)
}

export type PillOptions = {
	text: string,
	size: HudNames.PillSize,
	icon: string?,
	keep: string?,
}

export type Pill = {
	root: Frame,
	label: TextLabel,
	icon: Frame?,
	ring: UIStroke?,
	size: HudNames.PillSize,
	shown: boolean,
}

export type Tag = { root: Frame, label: TextLabel, ring: UIStroke, icon: Frame? }

export type TagOptions = { keep: string?, padX: number?, icon: string?, role: string?, ring: boolean? }

export type KeyOptions = { strong: boolean? }

export type Key = { root: Frame, label: TextLabel, ring: UIStroke }

-- each state's text role and ring role
local TEXT_ROLE: { [HudNames.State]: string } = table.freeze({
	[State.Rest] = HudText.Role.Secondary,
	[State.Lit] = HudText.Role.Primary,
	[State.Unavailable] = HudText.Role.Disabled,
})

-- a face or line fully clear (a component hidden, a highlight off)
local CLEAR = 1

-- the icon `name` (a HudIcons name) at IconSize.S in `role`, first in root's row; nil when no icon is asked for
local function iconOf(root: GuiObject, name: string?, role: string): Frame?
	if name == nil then
		return nil
	end
	local icon = HudIcons.new(root, name, { size = HudNames.IconSize.S, role = role })
	icon.LayoutOrder = 0
	return icon
end

-- props tweened over `tween` when given, else `apply` (which writes the same values at once)
local function paint(inst: Instance, props: { [string]: any }, tween: TweenInfo?, apply: () -> ())
	if tween ~= nil then
		TweenService:Create(inst, tween, props):Play()
	else
		apply()
	end
end

-- a ring's colour and transparency, faded over `tween` when given
local function paintRing(ring: UIStroke, colour: Color3, alpha: number, tween: TweenInfo?)
	paint(ring, { Color = colour, Transparency = alpha }, tween, function()
		ring.Color = colour
		ring.Transparency = alpha
	end)
end

-- a GuiObject's background colour and transparency, faded over `tween` when given
local function paintFace(gui: GuiObject, colour: Color3, alpha: number, tween: TweenInfo?)
	paint(gui, { BackgroundColor3 = colour, BackgroundTransparency = alpha }, tween, function()
		gui.BackgroundColor3 = colour
		gui.BackgroundTransparency = alpha
	end)
end

-- a horizontal row inside `root`: its content centred, RowGap apart (the spacing system's small step, an icon to its
-- label), inset `padX` px from both sides when given
local function row(root: GuiObject, padX: number?): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, HudLook.number(N.RowGap))
	layout.Parent = root
	if padX ~= nil then
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, padX)
		pad.PaddingRight = UDim.new(0, padX)
		pad.Parent = root
	end
	return layout
end

-- a label as wide as its words, its row's height
local function label(parent: GuiObject, opts: HudText.Options): TextLabel
	local t: TextLabel = HudText.new("TextLabel", nil, opts)
	t.Size = UDim2.fromScale(0, 1)
	t.AutomaticSize = Enum.AutomaticSize.X
	t.Parent = parent
	return t
end

-- the look an unavailable button takes in every role: the glass, the Disabled ring and text
local function offLook(): ButtonRoles.Off
	return {
		face = HudLook.color(N.Button),
		faceTransparency = HudLook.number(N.ButtonTransparency),
		ring = HudLook.color(N.RingDisabled),
		ringTransparency = HudLook.number(N.RingDisabledTransparency),
		text = HudText.Role.Disabled,
	}
end

-- a role's face, text role and ring in a state
local function rolePaint(role: HudNames.ButtonRole, state: HudNames.State): ButtonRoles.Paint
	return ButtonRoles.paint(HudLook.role(role), state, offLook())
end

-- the gamepad focus ring: root's SelectionImageObject, a round frame ButtonFocusGap px outside root (`inside`: root's
-- own size, the line inside its edge) with a RingWidth line in the role's Focus colour, its face the role's focus fill
-- (ButtonRoles.focusFill); with `radius` (root's corner radius, px) its corners are that radius and the gap, so it
-- runs concentric round a cornered root; made once, then only repainted
local function focusRing(root: GuiObject, tokens: ButtonRoles.Tokens, inside: boolean?, radius: number?)
	local colour = tokens.focus
	local fill = ButtonRoles.focusFill(tokens, HudLook.number(N.SelectedFillTransparency))
	local shown: GuiObject? = root.SelectionImageObject
	local line = if shown ~= nil then shown:FindFirstChildWhichIsA("UIStroke") else nil
	if shown ~= nil and line ~= nil then
		line.Color = colour
		shown.BackgroundColor3 = colour
		shown.BackgroundTransparency = fill
		return
	end
	local gap = if inside == true then 0 else HudLook.number(N.ButtonFocusGap)
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = colour
	frame.BackgroundTransparency = fill
	frame.BorderSizePixel = 0
	frame.Size = UDim2.new(1, 2 * gap, 1, 2 * gap)
	frame.Position = UDim2.fromOffset(-gap, -gap)
	HudLook.corner(frame, if radius ~= nil then radius + gap else nil)
	local ring = HudLook.stroke(frame, colour, HudLook.number(N.RingLitTransparency), HudLook.number(N.RingWidth))
	if inside == true then
		ring.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	end
	root.SelectionImageObject = frame
end

-- a chip's face colour and transparency for its kind, fill, ink and its role's look
local function face(chip: Chip, look: ButtonRoles.Paint): (Color3, number)
	if chip.kind == ChipKind.Cancel then
		return HudLook.color(N.Led), HudLook.number(N.CancelFillTransparency)
	end
	if chip.filled and chip.accent ~= nil then
		return chip.accent, HudLook.number(N.AccentFillTransparency)
	end
	if chip.ink then
		return HudLook.color(N.InvertInk), HudLook.number(N.ButtonTransparency)
	end
	return look.fill, look.fillTransparency
end

-- a key cap's ring for its chip's state, in its role's ring colour (the cap's own key ring at rest)
local function paintKeyRing(chip: Chip, look: ButtonRoles.Paint, tween: TweenInfo?)
	local key = chip.key
	if key == nil then
		return
	end
	if chip.state == State.Lit then
		local colour = if chip.accent ~= nil then chip.accent else look.ring
		paintRing(key.ring, colour, HudLook.number(N.RingLitTransparency), tween)
	elseif chip.state == State.Rest then
		paintRing(key.ring, look.ring, HudLook.number(N.KeyRingTransparency), tween)
	else
		HudText.ringRole(key.ring, HudText.RingRole.Disabled, tween)
	end
end

-- a chip's own ring for its kind, state and role
local function paintChipRing(chip: Chip, tween: TweenInfo?)
	local state = chip.state
	if chip.kind == ChipKind.Cancel and state ~= State.Unavailable then
		local fill = HudLook.number(N.CancelFillTransparency)
		paintRing(chip.ring, HudLook.color(N.Led), HudLayout.over(fill, fill), tween)
	elseif state == State.Lit and chip.accent ~= nil then
		paintRing(chip.ring, chip.accent, HudLook.number(N.RingLitTransparency), tween)
	else
		local look = rolePaint(chip.role, state)
		paintRing(chip.ring, look.ring, look.ringTransparency, tween)
	end
end

function HudChips.state(chip: Chip, state: HudNames.State, tween: TweenInfo?)
	assert(TEXT_ROLE[state] ~= nil, "HudChips: no state " .. tostring(state))
	chip.state = state
	local usable = state ~= State.Unavailable
	-- no state touches the button's input (its Active, set once by HudChips.chip, and its Interactable, which a caller
	-- may own: a drawn chip that takes none), so a press on an Unavailable chip is still sunk, never falling through to
	-- the world under it (the food hand), and a refresh never touches a button's input between a press's down and up;
	-- the Activated handler (HudChips.chip) acts only while usable or pressable
	local cancel = chip.kind == ChipKind.Cancel
	local look = rolePaint(chip.role, state)
	local role = if cancel then (if usable then HudText.Role.Primary else TEXT_ROLE[state]) else look.text
	HudText.role(chip.label, role, tween)
	if chip.icon ~= nil then
		HudIcons.tint(chip.icon, role, tween)
	end
	if chip.pending == nil then -- a new tween on the ring would end the pulse; its stop repaints it
		paintChipRing(chip, tween)
	end
	paintKeyRing(chip, look, tween)
	local colour, alpha = face(chip, look)
	paintFace(chip.root, colour, alpha, tween)
end

function HudChips.ring(parent: Instance): UIStroke
	local ring = HudText.ring(parent, HudText.RingRole.Rest)
	if ButtonRoles.RingInside then
		ring.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	end
	return ring
end

function HudChips.dress(
	root: GuiObject,
	ring: UIStroke,
	role: HudNames.ButtonRole,
	state: HudNames.State,
	tween: TweenInfo?
): string
	local tokens = HudLook.role(role)
	local look = ButtonRoles.paint(tokens, state, offLook())
	paintFace(root, look.fill, look.fillTransparency, tween)
	paintRing(ring, look.ring, look.ringTransparency, tween)
	focusRing(root, tokens)
	return look.text
end

function HudChips.focus(root: GuiObject, role: HudNames.ButtonRole?, inside: boolean?, radius: number?)
	focusRing(root, HudLook.role(if role ~= nil then role else ButtonRole.Secondary), inside, radius)
end

function HudChips.pending(chip: Chip, still: boolean): () -> ()
	local last = chip.pending
	if last ~= nil then
		last()
	end
	local colour = if chip.accent ~= nil then chip.accent else HudLook.role(chip.role).ring
	local stopPulse = HudPulse.ring(chip.ring, colour, still)
	local stop: () -> ()
	stop = function()
		stopPulse()
		if chip.pending == stop then
			chip.pending = nil
			paintChipRing(chip)
		end
	end
	chip.pending = stop
	return stop
end

function HudChips.fill(chip: Chip, on: boolean)
	if on and chip.accent == nil then
		warn("HudChips.fill: a chip without an accent has no fill; its face stays the glass")
	end
	chip.filled = on
	local colour, alpha = face(chip, rolePaint(chip.role, chip.state))
	chip.root.BackgroundColor3 = colour
	chip.root.BackgroundTransparency = alpha
end

function HudChips.text(handle: Chip | Pill, text: string)
	HudText.text(handle.label, text)
end

-- a chip's size for its kind, `h` px tall (a RowAction `w` px wide); ChipPaddingX inside a Chip's sides (the others
-- centre their label)
local function shape(root: TextButton, kind: HudNames.ChipKind, h: number, w: number)
	if kind == ChipKind.Chip then
		root.Size = UDim2.fromOffset(0, h)
		root.AutomaticSize = Enum.AutomaticSize.X
		row(root, HudLook.number(N.ChipPaddingX))
	elseif kind == ChipKind.RowAction then
		root.Size = UDim2.fromOffset(w, h)
		row(root)
	elseif kind == ChipKind.Square then
		root.Size = UDim2.fromOffset(h, h)
		row(root)
	else
		root.Size = UDim2.new(1, 0, 0, h)
		row(root)
	end
end

-- the px a chip's row keeps beside its label: ChipPaddingX each side, the icon and the key cap (its drawn width) with
-- their gaps
local function besideLabel(chip: Chip): number
	local gap = HudLook.number(N.RowGap)
	local kept = 2 * HudLook.number(N.ChipPaddingX)
	if chip.icon ~= nil then
		kept += HudLook.iconPx(HudNames.IconSize.S) + gap
	end
	local key = chip.key
	if key ~= nil then
		kept += key.root.Size.X.Offset + gap
	end
	return kept
end

-- the label on one line, its text cut short at its end when it runs out of room
local function truncate(words: TextLabel)
	words.TextWrapped = false
	words.TextTruncate = Enum.TextTruncate.AtEnd
end

-- caps a Chip at `maxWidth` px: the root's MaxSize, and the label's MaxSize the room left beside it
local function capWidth(chip: Chip, maxWidth: number)
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(maxWidth, math.huge)
	cap.Parent = chip.root
	local fit = Instance.new("UISizeConstraint")
	fit.MaxSize = Vector2.new(math.max(maxWidth - besideLabel(chip), 0), math.huge)
	fit.Parent = chip.label
	truncate(chip.label)
end

-- a fixed-width kind's label (RowAction, Footer, Cancel): the chip's width less the room beside it, its words centred
-- in it and cut short at the end, so a long label never spills past the chip
local function fitWidth(chip: Chip)
	chip.label.AutomaticSize = Enum.AutomaticSize.None
	chip.label.Size = UDim2.new(1, -besideLabel(chip), 1, 0)
	truncate(chip.label)
end

function HudChips.chip(parent: Instance?, opts: ChipOptions): Chip
	local kind: HudNames.ChipKind = if opts.kind ~= nil then opts.kind else ChipKind.Chip
	local role: HudNames.ButtonRole = if opts.role ~= nil then opts.role else ButtonRole.Secondary
	if kind == ChipKind.Cancel and role ~= ButtonRole.Secondary then
		warn("HudChips.chip: a Cancel keeps its own look; its role " .. role .. " is left out")
	end
	local tokens = HudLook.role(role)
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	root.BorderSizePixel = 0
	root.Active = true -- it sinks every press in every state (HudChips.state)
	if opts.width ~= nil and kind ~= ChipKind.RowAction then
		warn("HudChips.chip: width applies to a RowAction only; this kind keeps its own width")
	end
	local w = if opts.width ~= nil then opts.width else HudLook.number(N.RowActionWidth)
	shape(root, kind, if opts.height ~= nil then opts.height else tokens.height, w)
	focusRing(root, tokens)
	HudLook.corner(root)
	local icon = iconOf(root, opts.icon, TEXT_ROLE[State.Rest])
	local onActivated = opts.onActivated
	local size = if opts.size ~= nil then opts.size else HudText.Size.Chip
	local words = label(
		root,
		{ text = if opts.text ~= nil then opts.text else "", size = size, face = opts.face, keep = opts.keep }
	)
	words.LayoutOrder = 1
	words.Visible = kind ~= ChipKind.Square
	local key: Key? = nil
	if opts.key ~= nil and kind ~= ChipKind.Square then
		local cap = HudChips.key(root, opts.key)
		cap.root.LayoutOrder = 2
		key = cap
	elseif opts.key ~= nil then
		warn("HudChips.chip: a Square chip draws an icon only; its key cap is left out")
	end
	local chip: Chip
	chip = {
		root = root,
		label = words,
		icon = icon,
		key = key,
		ring = HudChips.ring(root),
		kind = kind,
		state = State.Rest,
		accent = opts.accent,
		filled = opts.fill == true,
		ink = opts.ink == true,
		pressable = opts.pressable == true,
		role = role,
		activated = root.Activated:Connect(function()
			if (chip.state ~= State.Unavailable or chip.pressable) and onActivated ~= nil then
				onActivated()
			end
		end),
	}
	if chip.filled and chip.accent == nil then
		warn("HudChips.chip: fill without an accent; its face stays the glass")
	end
	if opts.maxWidth ~= nil then
		if kind == ChipKind.Chip then
			capWidth(chip, opts.maxWidth)
		else
			warn("HudChips.chip: maxWidth applies to a Chip only; this kind keeps its own width")
		end
	end
	if kind ~= ChipKind.Chip and kind ~= ChipKind.Square then
		fitWidth(chip)
	end
	HudChips.state(chip, if opts.state ~= nil then opts.state else State.Rest)
	root.Parent = parent
	return chip
end

function HudChips.pair(parent: Instance?, optsA: ChipOptions, optsB: ChipOptions): (Chip, Chip, Frame)
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = CLEAR
	frame.BorderSizePixel = 0
	frame.Size = UDim2.new(1, 0, 0, HudLook.number(N.ChipHeight))
	local half = HudLook.number(N.RowGap) / 2
	local chips = {}
	for i, opts in { optsA, optsB } do
		local o = table.clone(opts)
		o.kind = if o.kind ~= nil then o.kind else ChipKind.Footer
		local chip = HudChips.chip(frame, o)
		chip.root.Size = UDim2.new(0.5, -half, 1, 0)
		chip.root.AutomaticSize = Enum.AutomaticSize.None
		chip.root.Position = if i == 1 then UDim2.new() else UDim2.new(0.5, half, 0, 0)
		chips[i] = chip
	end
	frame.Parent = parent
	return chips[1], chips[2], frame
end

-- each pill size's height
local PILL_HEIGHT: { [HudNames.PillSize]: string } = table.freeze({
	[PillSize.Small] = N.PillSmallHeight,
	[PillSize.Large] = N.ChipHeight,
	[PillSize.Toast] = N.PillToastHeight,
})

function HudChips.pill(parent: Instance?, opts: PillOptions): Pill
	local small = opts.size == PillSize.Small
	local large = not small -- Large and Toast: the chip text size and PillLargePaddingX
	local root = Instance.new("Frame")
	root.BorderSizePixel = 0
	root.BackgroundColor3 = HudLook.color(N.Button)
	root.BackgroundTransparency = HudLook.number(N.ButtonTransparency)
	root.Size = UDim2.fromOffset(0, HudLook.number(PILL_HEIGHT[opts.size]))
	root.AutomaticSize = Enum.AutomaticSize.X
	HudLook.corner(root)
	row(root, HudLook.number(if large then N.PillLargePaddingX else N.ChipPaddingX))
	local icon = iconOf(root, opts.icon, HudText.Role.Primary)
	local keep = opts.keep
	local words = label(root, {
		text = opts.text,
		size = if large then HudText.Size.Chip else HudText.Size.Label,
		keep = keep,
	})
	words.LayoutOrder = 1
	local pill: Pill = {
		root = root,
		label = words,
		icon = icon,
		ring = if opts.size == PillSize.Toast then nil else HudText.ring(root, HudText.RingRole.Rest),
		size = opts.size,
		shown = true,
	}
	root.Parent = parent
	return pill
end

function HudChips.show(pill: Pill, shown: boolean, tween: TweenInfo?)
	pill.shown = shown
	local faceAlpha = if shown then HudLook.number(N.ButtonTransparency) else CLEAR
	paintFace(pill.root, pill.root.BackgroundColor3, faceAlpha, tween)
	local ring = pill.ring
	if ring ~= nil and shown then
		HudText.ringRole(ring, HudText.RingRole.Rest, tween)
	elseif ring ~= nil then
		paintRing(ring, ring.Color, CLEAR, tween)
	end
	HudText.show(pill.label, shown, tween)
	if pill.icon ~= nil then
		if shown then
			HudIcons.tint(pill.icon, HudText.Role.Primary, tween)
		else
			local colour = HudLook.textLook(HudText.Role.Primary)
			HudIcons.tint(pill.icon, colour, CLEAR, tween)
		end
	end
end

-- a clear Frame `height` tall, as wide as its content, inset padX each side
local function capsule(height: number, padX: number): (Frame, UIListLayout)
	local root = Instance.new("Frame")
	root.BorderSizePixel = 0
	root.BackgroundTransparency = CLEAR
	root.Size = UDim2.fromOffset(0, height)
	root.AutomaticSize = Enum.AutomaticSize.X
	return root, row(root, padX)
end

function HudChips.tag(parent: Instance?, text: string, opts: TagOptions?): Tag
	local padX = if opts ~= nil and opts.padX ~= nil then opts.padX else HudLook.number(N.TagPaddingX)
	local root, layout = capsule(HudLook.number(N.TagHeight), padX)
	HudLook.corner(root)
	local ring =
		HudLook.stroke(root, HudLook.color(N.Led), HudLook.number(N.RingTransparency), HudLook.number(N.Hairline))
	local keep = if opts ~= nil then opts.keep else nil
	local role = if opts ~= nil and opts.role ~= nil then opts.role else HudText.Role.Secondary
	if opts ~= nil and opts.ring == false then
		ring.Enabled = false
	end
	local words = label(root, { text = text, size = HudText.Size.Label, role = role, keep = keep })
	words.LayoutOrder = 2
	local glyph = if opts ~= nil then opts.icon else nil
	local icon: Frame? = nil
	if glyph ~= nil then
		local made =
			HudIcons.new(root, glyph, { size = HudLook.number(N.LabelTextSize), role = HudText.Role.Secondary })
		made.LayoutOrder = 1
		layout.Padding = UDim.new(0, HudLook.number(N.TightGap))
		icon = made
	end
	root.Parent = parent
	return { root = root, label = words, ring = ring, icon = icon }
end

-- the cap's box is set from its words (HousePromptRules.keyCap, the width its callers reserve), never left to the
-- engine's AutomaticSize, padding and least size. The width is math.ceil, not HudTypeRules.boxOf: a one-letter key stays the
-- square KeyCapSize the boards draw (boxOf's slack widens W past it)
function HudChips.key(parent: Instance?, key: string, opts: KeyOptions?): Key
	local textW = HudFontMetrics.width(HudText.upper(key), HudLook.number(N.LabelTextSize))
	local w, h = HousePromptRules.keyCap(math.ceil(textW), HudLook.number(N.KeyCapSize), HudLook.number(N.KeyPaddingX))
	local root = Instance.new("Frame")
	root.BorderSizePixel = 0
	root.BackgroundTransparency = CLEAR
	root.Size = UDim2.fromOffset(w, h)
	HudLook.corner(root, HudLook.number(N.KeyCapRadius))
	local ring: UIStroke
	if opts ~= nil and opts.strong == true then
		ring = HudText.ring(root, HudText.RingRole.Strong)
	else
		local width = HudLook.number(N.RingWidth)
		ring = HudLook.stroke(root, HudLook.color(N.Led), HudLook.number(N.KeyRingTransparency), width)
	end
	ring.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	local words: TextLabel =
		HudText.new("TextLabel", root, { text = key, size = HudText.Size.Label, role = HudText.Role.Primary })
	words.Size = UDim2.fromScale(1, 1)
	root.Parent = parent
	return { root = root, label = words, ring = ring }
end

function HudChips.keyFace(key: Key, role: HudNames.ButtonRole, state: HudNames.State, tween: TweenInfo?)
	local facePaint = rolePaint(role, state)
	-- an Unavailable face dims its key cap with it (its paint's own text role); a solid face's cap takes the face's
	local textRole = if state == State.Unavailable
		then facePaint.text
		else ButtonRoles.keyRole(facePaint, HudText.Role.Primary)
	HudText.role(key.label, textRole, tween)
	local colour, dim = HudLook.textLook(textRole)
	local ring = HudLook.number(N.KeyRingTransparency)
	paintRing(key.ring, colour, if state == State.Unavailable then math.max(ring, dim) else ring, tween)
end

function HudChips.destroy(handle: Chip | Pill | Tag | Key)
	handle.root:Destroy()
end

return HudChips
