--!strict
-- The rail and Sprint share a glass disc and inset ring. Sprint prints the action on its face.
-- The rail face takes its physical diameter and symbol from HudLook.screen, capped
-- by its EdgeSlot hit box. HudRail positions that box and restores the art and
-- input when the host releases an occlusion. EdgeDiscRules.look owns each state:
--   - unavailable (its client says so: the photo disc in a lift car, the settings disc until the server's values
--     arrive): the ring Disabled and the icon Disabled, no hover, no motion, not Active or Interactable;
--   - lit (its panel open): the ring Lit (or the accent colour passed in: DANCE's violet) and the icon Primary, still
--     unless EdgeDisc.level drives it; no hover label, even under the mouse, so the label never covers the open
--     panel's controls (it comes back if the panel closes while the mouse is still on the disc);
--   - focused or hovered by the mouse at rest (MouseEnter while a mouse is the last input; a touch never hovers): the ring at
--     HoverRingTransparency, the icon Primary, and the label shown as a Small HudChips pill RowGap left of the rail's
--     outer edge, centred on it (HudLayout.hoverLabel), fading in and out over HudLook.screen.TintSeconds;
--     whether the label shows is EdgeDiscRules.look's; its words stand in EdgeDiscRules.labelWidth's box, and the
--     pill is not Visible once hidden (EdgeDiscRules.labelShown), so a hidden label covers no panel under it;
--   - at rest: the ring Rest and the rail icon or face label Primary, its glow by its motion (HudNames.Motion): Still,
--     or Breathe (BreathePeriod) and Pulse (PulsePeriod), where a faint second ring just outside the disc (brief 36
--     answer 14: a glow is a faint second ring, no blur) rises to RuleTransparency and back while the ring rises to
--     HoverRingTransparency and back, on looping sine tweens (no per-frame callback); Still while the player's reduce
--     motion (the LocalPlayer attribute Kit.House.ReduceMotion) is on, followed as it changes.
-- The hover ends on MouseLeave, and also when root's Visible turns false or root leaves the DataModel (which fire no
-- MouseLeave): the label hides and the ring goes back to its state's look.
-- HudRail keeps both the hit box and face hidden until the host supplies a slot.
-- Every connection is on the disc's own instances or held until root's Destroying, so root:Destroy()
-- (EdgeDisc.destroy) ends them.
-- API:
--   EdgeDisc.new(parent, opts) -> Disc: opts `name` (root's Name: its Kit.Display.EdgeButtons name), `icon` (a
--     HudIcons name), `label` (hover words, printed on the face if icon is omitted), `accent?` (the lit ring's colour), `onActivated?` (the
--     press), `eligible?` (the feature still requests its rail disc). `root` is a TextButton with no words.
--   EdgeDisc.lit(disc, on): lit (its panel open) or not: state Lit or Rest.
--   EdgeDisc.state(disc, state): its HudNames.State (Rest, Lit as lit; Unavailable dimmed and not pressable).
--   EdgeDisc.motion(disc, motion): its glow at rest (HudNames.Motion).
--   EdgeDisc.level(disc, level?): an outside level 0..1 drives the ring and glow instead of the motion, set at once on
--     each call (DANCE's disc with the club's swell, brief 27), the glow ring from clear (0) to RuleTransparency (1)
--     (EdgeDiscRules.glowAt):
--       - at rest, in the resting ring's colour with the glow Led: the ring from RingTransparency (its rest look, 0) to
--         RingLitTransparency (its lit look, 1);
--       - lit, in the lit ring's colour (the accent when given, else RingLit) with the glow in that colour too: the ring
--         from HoverRingTransparency (0) to RingLitTransparency (fully lit, 1) (EdgeDiscRules.ringFloor).
--     Hovered, unavailable or under reduce motion (EdgeDiscRules.driven) the disc shows that look and holds still. nil
--     hands the disc back to EdgeDisc.motion at rest and the still lit look while lit. A call while the level already
--     drives writes the two transparencies only (no tween, nothing allocated).
--   EdgeDisc.destroy(disc).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EdgeDisc. Mirror of studio/player/client/EdgeDisc.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Fusion = require("../Packages/Fusion")
local HudFocus = require("./HudFocus")
local HudRail = require("./HudRail")
local EdgeIcons = require("./EdgeIcons")
local EdgeDiscRules = require("./EdgeDiscRules")
local HudChips = require("./HudChips")
local HudIcons = require("./HudIcons")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local PlayerNames = require("./PlayerNames")

-- the shared modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
local SHARED = PlayerNames.Shared
local shared = ReplicatedStorage:WaitForChild(SHARED.Folder)
local P = require(shared:WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(shared:WaitForChild(P.Kit)) :: KitT
local Scope = require("../DalbitShared/Scope")

local N = HudLook.Name
local Ring = EdgeDiscRules.Ring
local State = HudNames.State
-- the icon's text role for each state EdgeDiscRules.look gives it
local ICON_ROLE: { [HudNames.State]: string } = {
	[State.Lit] = HudText.Role.Primary,
	[State.Rest] = HudText.Role.Secondary,
	[State.Unavailable] = HudText.Role.Disabled,
}
local CLEAR = 1 -- a fully clear line or face (Roblox's transparency scale)
local CENTRE = Vector2.new(0.5, 0.5)
local PROPERTY = table.freeze({ State = "GuiState", Visible = "Visible", Size = "Size" })
local MOUSE: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseButton3] = true,
	[Enum.UserInputType.MouseWheel] = true,
}

local EdgeDisc = {}

export type Options = {
	name: string,
	icon: string?,
	label: string,
	accent: Color3?,
	onActivated: (() -> ())?,
	eligible: (() -> boolean)?,
}

export type Disc = {
	root: TextButton,
	art: Frame,
	rail: boolean,
	ring: UIStroke,
	glow: UIStroke,
	icon: Frame?,
	words: TextLabel?,
	pill: HudChips.Pill?,
	accent: Color3?,
	state: HudNames.State,
	hovered: boolean,
	focused: boolean,
	fadeTask: thread?,
	tint: Tween?,
	rest: HudNames.Motion,
	reduce: boolean,
	level: number?,
	breaths: { Tween },
	scope: Scope.Scope,
}

local function fade(): TweenInfo
	return TweenInfo.new(HudLook.screen(false).TintSeconds)
end

local function stopBreath(disc: Disc)
	for _, t in disc.breaths do
		t:Cancel()
	end
	table.clear(disc.breaths)
end

-- a looping sine tween of `inst`'s Transparency to `to` and back, one cycle per `period` seconds
local function breathe(disc: Disc, inst: UIStroke, to: number, period: number)
	local info = TweenInfo.new(period / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	local t = TweenService:Create(inst, info, { Transparency = to })
	t:Play()
	table.insert(disc.breaths, t)
end

-- the ring and glow for the outside level, when one drives the disc now (EdgeDiscRules.driven); true when it did
local function paintLevel(disc: Disc): boolean
	local level = disc.level
	if level == nil or not EdgeDiscRules.driven(disc.state, disc.hovered or disc.focused, disc.reduce) then
		return false
	end
	local floor =
		EdgeDiscRules.ringFloor(disc.state, HudLook.number(N.RingTransparency), HudLook.number(N.HoverRingTransparency))
	local ring, glow = EdgeDiscRules.glowAt(
		level,
		floor,
		HudLook.number(N.RingLitTransparency),
		CLEAR,
		HudLook.number(N.RuleTransparency)
	)
	disc.ring.Transparency = ring
	disc.glow.Transparency = glow
	return true
end

-- the disc's look now (EdgeDiscRules.look), its icon and hover label faded over `tween` when given
local function apply(disc: Disc, tween: TweenInfo?)
	stopBreath(disc)
	local look = EdgeDiscRules.look(disc.state, disc.hovered or disc.focused, disc.rest, disc.reduce, disc.rail)
	if disc.reduce then
		tween = nil
	end
	local theme = HudLook.screen(false)
	local pressed = disc.root.GuiState == Enum.GuiState.Press
	local color = if pressed
		then theme.EndHover
		elseif look.ring == Ring.Lit or look.ring == Ring.Hover then theme.EndRest
		else theme.Glass
	if disc.tint ~= nil then
		disc.tint:Cancel()
		disc.tint = nil
	end
	if tween ~= nil then
		local tint = TweenService:Create(disc.art, tween, { BackgroundColor3 = color })
		disc.tint = tint
		tint:Play()
	else
		disc.art.BackgroundColor3 = color
	end
	local pill = disc.pill
	if pill ~= nil and pill.shown ~= look.label then
		if disc.fadeTask ~= nil then
			task.cancel(disc.fadeTask)
			disc.fadeTask = nil
		end
		HudChips.show(pill, look.label, tween)
		-- a hidden label leaves the screen once its fade ends (EdgeDiscRules.labelShown), so it covers nothing under it
		pill.root.Visible = EdgeDiscRules.labelShown(look.label, tween ~= nil)
		if not look.label and tween ~= nil then
			disc.fadeTask = task.delay(tween.Time, function()
				disc.fadeTask = nil
				pill.root.Visible = EdgeDiscRules.labelShown(pill.shown, false)
			end)
		end
	end
	if look.ring == Ring.Unavailable then
		HudText.ringRole(disc.ring, HudText.RingRole.Disabled)
	elseif look.ring == Ring.Lit then
		HudText.ringRole(disc.ring, HudText.RingRole.Lit)
		if disc.accent ~= nil then
			disc.ring.Color = disc.accent
		end
	else
		HudText.ringRole(disc.ring, HudText.RingRole.Rest)
		disc.ring.Transparency = theme.RingTransparency
		if look.ring == Ring.Hover then
			disc.ring.Transparency = HudLook.number(N.HoverRingTransparency)
		end
	end
	if disc.icon ~= nil then
		HudIcons.tint(disc.icon, ICON_ROLE[look.icon], tween)
	elseif disc.words ~= nil then
		HudText.role(
			disc.words,
			if look.icon == State.Unavailable then HudText.Role.Disabled else HudText.Role.Primary,
			tween
		)
	end
	-- the glow in the lit ring's colour while lit (a level drives it there), else Led
	disc.glow.Color = if look.ring == Ring.Lit then disc.ring.Color else HudLook.color(N.Led)
	disc.glow.Transparency = CLEAR
	if paintLevel(disc) then
		return
	end
	local period = EdgeDiscRules.period(look.motion, HudLook.number(N.BreathePeriod), HudLook.number(N.PulsePeriod))
	if period ~= nil then
		breathe(disc, disc.glow, HudLook.number(N.RuleTransparency), period)
		breathe(disc, disc.ring, HudLook.number(N.HoverRingTransparency), period)
	end
end

-- the disc's drawing inside root, `size` across to the ring's outer edge: the glass face (HudLayout.discFace across),
-- its ring drawn just outside the face (a UIStroke round a border draws outside it), the glow ring just outside the
-- disc and its UIScale
local function face(
	root: TextButton,
	size: number,
	scope: Scope.Scope,
	rail: boolean
): (Frame, UIStroke, UIStroke, UIScale)
	local width = HudLook.number(N.RingWidth)
	local inner = HudLayout.discFace(size, width)
	local tree = Fusion.scoped(Fusion)
	scope:add(function()
		Fusion.doCleanup(tree)
	end)
	local art = tree:New("Frame")({}) :: Frame
	art.AnchorPoint = CENTRE
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.Size = UDim2.fromOffset(inner, inner)
	art.BackgroundColor3 = HudLook.screen(false).Glass
	art.BackgroundTransparency = HudLook.screen(false).GlassTransparency
	art.BorderSizePixel = 0
	HudLook.corner(art)
	local ring = HudText.ring(art, HudText.RingRole.Rest)
	local halo = tree:New("Frame")({}) :: Frame
	halo.AnchorPoint = CENTRE
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.Size = UDim2.fromOffset(size, size) -- the disc's outer edge: the glow's line draws just outside it
	halo.BackgroundTransparency = CLEAR
	halo.BorderSizePixel = 0
	HudLook.corner(halo)
	local glow = HudLook.stroke(halo, HudLook.color(N.Led), CLEAR, width)
	halo.Parent = art
	local scale = tree:New("UIScale")({}) :: UIScale
	scale.Parent = art
	art.Parent = root
	-- the drawing follows root's size in offset px (its diameter at the HUD scale)
	local function follow()
		local px = root.Size.Y.Offset
		scale.Scale = if px > 0 then px / size else 1
	end
	if not rail then
		scope:add(root:GetPropertyChangedSignal(PROPERTY.Size):Connect(follow))
		follow()
	end
	return art, ring, glow, scale
end

-- whether the disc may be hovered now (EdgeDiscRules.hoverable)
local function hoverable(disc: Disc): boolean
	return EdgeDiscRules.hoverable(disc.state, disc.root.Visible, disc.root:IsDescendantOf(game))
end

-- the hover ends: the label hidden and the ring back to its state's look (apply)
local function unhover(disc: Disc)
	if disc.hovered then
		disc.hovered = false
		apply(disc, fade())
	end
end

-- the hover: the ring and, at rest, the label (apply), while a mouse is the last input; cleared when root is hidden or
-- leaves the game, which fire no MouseLeave
local function hover(disc: Disc)
	local root = disc.root
	HudChips.focus(root)
	disc.scope:add(root.SelectionGained:Connect(function()
		disc.focused = true
		apply(disc, fade())
	end))
	disc.scope:add(root.SelectionLost:Connect(function()
		disc.focused = false
		apply(disc, fade())
	end))
	disc.scope:add(root:GetPropertyChangedSignal(PROPERTY.State):Connect(function()
		apply(disc, fade())
	end))
	disc.scope:add(root.MouseEnter:Connect(function()
		if MOUSE[UserInputService:GetLastInputType()] == true and hoverable(disc) then
			disc.hovered = true
			apply(disc, fade())
		end
	end))
	disc.scope:add(root.MouseLeave:Connect(function()
		unhover(disc)
	end))
	local function check()
		if not hoverable(disc) then
			unhover(disc)
		end
	end
	disc.scope:add(root:GetPropertyChangedSignal(PROPERTY.Visible):Connect(check))
	disc.scope:add(root.AncestryChanged:Connect(check))
end

-- reduce motion followed on the LocalPlayer
local function followReduce(disc: Disc)
	local player = Players.LocalPlayer
	if player == nil then
		warn("EdgeDisc: no LocalPlayer, so " .. disc.root.Name .. " ignores reduce motion")
		return
	end
	local name: string = Kit.House.ReduceMotion
	disc.reduce = player:GetAttribute(name) == true
	disc.scope:add(player:GetAttributeChangedSignal(name):Connect(function()
		disc.reduce = player:GetAttribute(name) == true
		apply(disc)
	end))
end

local function symbol(
	art: Frame,
	name: string,
	label: string,
	size: number,
	rail: boolean
): (Frame, HudChips.Pill, (number) -> ())
	local icon = HudIcons.new(art, name, {
		glyph = EdgeIcons.Art[name],
		size = if rail then HudLook.screen(false).Symbol else HudNames.IconSize.Default,
		role = HudText.Role.Secondary,
	})
	icon.AnchorPoint = CENTRE
	icon.Position = UDim2.fromScale(0.5, 0.5)
	local pill = HudChips.pill(art, { text = label, size = HudNames.PillSize.Small })
	-- the words' own box, a whole px wider than they are (EdgeDiscRules.labelWidth), never the engine's exact fit
	pill.label.AutomaticSize = Enum.AutomaticSize.None
	pill.label.Size = UDim2.new(0, EdgeDiscRules.labelWidth(label, HudLook.number(N.LabelTextSize)), 1, 0)
	pill.root.AnchorPoint = Vector2.new(1, 0.5)
	-- from the face's right edge, which stands the ring's width inside the disc's
	local ringW = HudLook.number(N.RingWidth)
	local fromFace = HudLayout.hoverLabel(size, HudLook.number(N.RowGap)) - ringW
	local function dock(distance: number)
		pill.root.Position = UDim2.new(EdgeDiscRules.labelAnchor(distance, art.AbsoluteSize.X), -fromFace, 0.5, 0)
	end
	dock(0)
	HudChips.show(pill, false)
	pill.root.Visible = EdgeDiscRules.labelShown(false, false)
	return icon, pill, dock
end

function EdgeDisc.new(parent: Instance?, opts: Options): Disc
	local rail = table.find(string.split(Kit.Display.EdgeButtons, ","), opts.name) ~= nil
	local hit = HudLook.number(N.ButtonSize)
	local size = if rail then HudLook.screen(false).Disc else hit
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	root.Name = opts.name
	root.Size = UDim2.fromOffset(hit, hit)
	root.BackgroundTransparency = CLEAR
	root.BorderSizePixel = 0
	local scope = Scope.new()
	local art, ring, glow, scale = face(root, size, scope, rail)
	local icon: Frame? = nil
	local pill: HudChips.Pill? = nil
	local words: TextLabel? = nil
	local dock: ((number) -> ())? = nil
	if opts.icon ~= nil then
		icon, pill, dock = symbol(art, opts.icon, opts.label, size, rail)
	else
		-- Place words outside the glass UIScale so action sizes stay in physical pixels.
		local label: TextLabel =
			HudText.new("TextLabel", root, { text = opts.label, pixels = HudLook.screen(false).Action })
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		words = label
	end
	local disc: Disc = {
		root = root,
		art = art,
		rail = rail,
		ring = ring,
		glow = glow,
		icon = icon,
		words = words,
		pill = pill,
		accent = opts.accent,
		state = State.Rest,
		hovered = false,
		focused = false,
		fadeTask = nil,
		tint = nil,
		rest = HudNames.Motion.Still,
		reduce = false,
		level = nil,
		breaths = {},
		scope = scope,
	}
	-- the disc's connections and glow tweens end with root
	scope:add(function()
		stopBreath(disc)
		if disc.tint ~= nil then
			disc.tint:Cancel()
		end
		if disc.fadeTask ~= nil then
			task.cancel(disc.fadeTask)
		end
	end)
	scope:add(root.Destroying:Connect(function()
		scope:clean()
	end))
	hover(disc)
	followReduce(disc)
	local onActivated = opts.onActivated
	if onActivated ~= nil then
		scope:add(HudFocus.bind(root, onActivated))
	end
	if rail then
		art.Visible = false
		root.Active = false
		root.Interactable = false
		root.Selectable = false
		scope:add(HudRail.mount(opts.name, root, function(shown, compact)
			art.Visible = shown
			root.Active = shown and disc.state ~= State.Unavailable
			root.Interactable = root.Active
			if not shown and disc.hovered then
				unhover(disc)
			end
			root.Selectable = root.Interactable
			local px = root.AbsoluteSize.Y
			if px > 0 then
				scale.Scale = EdgeDiscRules.artScale(root.Size.Y.Offset, px, size, HudLook.screen(compact).Disc)
			end
		end, dock, opts.eligible))
	end
	apply(disc)
	root.Parent = parent
	return disc
end

function EdgeDisc.state(disc: Disc, state: HudNames.State)
	if disc.state == state then
		return
	end
	disc.state = state
	local pressable = state ~= State.Unavailable
	disc.root.Active = pressable and disc.art.Visible
	disc.root.Interactable = disc.root.Active
	disc.root.Selectable = disc.root.Interactable
	if not pressable and disc.hovered then
		unhover(disc) -- re-applies the look too
		return
	end
	apply(disc, fade())
end

function EdgeDisc.lit(disc: Disc, on: boolean)
	EdgeDisc.state(disc, if on then State.Lit else State.Rest)
end

function EdgeDisc.motion(disc: Disc, motion: HudNames.Motion)
	if disc.rest ~= motion then
		disc.rest = motion
		apply(disc)
	end
end

function EdgeDisc.level(disc: Disc, level: number?)
	local had = disc.level ~= nil
	disc.level = level
	if had and level ~= nil then
		paintLevel(disc)
	elseif had or level ~= nil then
		apply(disc)
	end
end

function EdgeDisc.destroy(disc: Disc)
	disc.root:Destroy()
end

return table.freeze(EdgeDisc)
