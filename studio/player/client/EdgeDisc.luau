--!strict
-- The right-edge disc (docs/detail-notes/36/hud-components.md "EdgeDisc"; the HUD spec's panels 01 and 02 and
-- design-system 5.8), and the one disc look every other icon disc takes (Sprint's RUN disc): a ButtonSize circle (its
-- outer edge the ring's, as the spec's 64 px disc includes its ring: the glass button face, Button at
-- ButtonTransparency, HudLayout.discFace across, with its RingWidth ring drawn just outside it) and an IconRegular
-- HudIcons icon, its look by EdgeDiscRules.look:
--   - unavailable (its client says so: the photo disc in a lift car, the settings disc until the server's values
--     arrive): the ring Disabled and the icon Disabled, no hover, no motion, not Active or Interactable;
--   - lit (its panel open): the ring Lit (or the accent colour passed in: DANCE's violet) and the icon Primary, still
--     unless EdgeDisc.level drives it; no hover label, even under the mouse, so the label never covers the open
--     panel's controls (it comes back if the panel closes while the mouse is still on the disc);
--   - hovered by the mouse at rest (MouseEnter while a mouse is the last input; a touch never hovers): the ring at
--     HoverRingTransparency, the icon Primary, and the label shown as a Small HudChips pill RowGap left of the disc's
--     outer edge, centred on it (HudLayout.hoverLabel), fading in and out over the HUDs' fade (Kit.Settings.Client.FadeTime);
--     whether the label shows is EdgeDiscRules.look's; its words stand in EdgeDiscRules.labelWidth's box, and the
--     pill is not Visible once hidden (EdgeDiscRules.labelShown), so a hidden label covers no panel under it;
--   - at rest: the ring Rest and the icon in the Secondary text role, its glow by its motion (HudNames.Motion): Still,
--     or Breathe (BreathePeriod) and Pulse (PulsePeriod), where a faint second ring just outside the disc (brief 36
--     answer 14: a glow is a faint second ring, no blur) rises to RuleTransparency and back while the ring rises to
--     HoverRingTransparency and back, on looping sine tweens (no per-frame callback); Still while the player's reduce
--     motion (the LocalPlayer attribute Kit.House.ReduceMotion) is on, followed as it changes.
-- The hover ends on MouseLeave, and also when root's Visible turns false or root leaves the DataModel (which fire no
-- MouseLeave): the label hides and the ring goes back to its state's look.
-- Sizes are px at ReferenceHeight. The caller places `root` (Position, AnchorPoint) and may size it in screen px
-- (`root.Size` in offset px, as EdgeSlot.place gives: its diameter at the HUD scale): the disc's drawing follows
-- root.Size.Y's offset over ButtonSize through its own UIScale, so a disc under a panel's UIScale keeps root at
-- ButtonSize. Every connection is on the disc's own instances or held until root's Destroying, so root:Destroy()
-- (EdgeDisc.destroy) ends them.
-- API:
--   EdgeDisc.new(parent, opts) -> Disc: opts `name` (root's Name: its Kit.Display.EdgeButtons name), `icon` (a
--     HudIcons name), `label` (the hover label's words), `accent?` (the lit ring's colour), `onActivated?` (the
--     press). `root` is a TextButton with no words.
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
	icon: string,
	label: string,
	accent: Color3?,
	onActivated: (() -> ())?,
}

export type Disc = {
	root: TextButton,
	ring: UIStroke,
	glow: UIStroke,
	icon: Frame,
	pill: HudChips.Pill,
	accent: Color3?,
	state: HudNames.State,
	hovered: boolean,
	rest: HudNames.Motion,
	reduce: boolean,
	level: number?,
	breaths: { Tween },
	scope: Scope.Scope,
}

local function fade(): TweenInfo
	return TweenInfo.new(Kit.Settings.Client.FadeTime)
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
	if level == nil or not EdgeDiscRules.driven(disc.state, disc.hovered, disc.reduce) then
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
	local look = EdgeDiscRules.look(disc.state, disc.hovered, disc.rest, disc.reduce)
	if disc.pill.shown ~= look.label then
		HudChips.show(disc.pill, look.label, tween)
		-- a hidden label leaves the screen once its fade ends (EdgeDiscRules.labelShown), so it covers nothing under it
		disc.pill.root.Visible = EdgeDiscRules.labelShown(look.label, tween ~= nil)
		if not look.label and tween ~= nil then
			task.delay(tween.Time, function()
				disc.pill.root.Visible = EdgeDiscRules.labelShown(disc.pill.shown, false)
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
		if look.ring == Ring.Hover then
			disc.ring.Transparency = HudLook.number(N.HoverRingTransparency)
		end
	end
	HudIcons.tint(disc.icon, ICON_ROLE[look.icon], tween)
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
local function face(root: TextButton, size: number, scope: Scope.Scope): (Frame, UIStroke, UIStroke)
	local width = HudLook.number(N.RingWidth)
	local inner = HudLayout.discFace(size, width)
	local art = Instance.new("Frame")
	art.AnchorPoint = CENTRE
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.Size = UDim2.fromOffset(inner, inner)
	art.BackgroundColor3 = HudLook.color(N.Button)
	art.BackgroundTransparency = HudLook.number(N.ButtonTransparency)
	art.BorderSizePixel = 0
	HudLook.corner(art)
	local ring = HudText.ring(art, HudText.RingRole.Rest)
	local halo = Instance.new("Frame")
	halo.AnchorPoint = CENTRE
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.Size = UDim2.fromOffset(size, size) -- the disc's outer edge: the glow's line draws just outside it
	halo.BackgroundTransparency = CLEAR
	halo.BorderSizePixel = 0
	HudLook.corner(halo)
	local glow = HudLook.stroke(halo, HudLook.color(N.Led), CLEAR, width)
	halo.Parent = art
	local scale = Instance.new("UIScale")
	scale.Parent = art
	art.Parent = root
	-- the drawing follows root's size in offset px (its diameter at the HUD scale)
	local function follow()
		local px = root.Size.Y.Offset
		scale.Scale = if px > 0 then px / size else 1
	end
	scope:add(root:GetPropertyChangedSignal("Size"):Connect(follow))
	follow()
	return art, ring, glow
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
	disc.scope:add(root:GetPropertyChangedSignal("Visible"):Connect(check))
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

function EdgeDisc.new(parent: Instance?, opts: Options): Disc
	local size = HudLook.number(N.ButtonSize)
	local root: TextButton = HudText.new("TextButton", nil, { text = "" })
	root.Name = opts.name
	root.Size = UDim2.fromOffset(size, size)
	root.BackgroundTransparency = CLEAR
	root.BorderSizePixel = 0
	local scope = Scope.new()
	local art, ring, glow = face(root, size, scope)
	local icon = HudIcons.new(art, opts.icon, { size = HudNames.IconSize.Default, role = HudText.Role.Secondary })
	icon.AnchorPoint = CENTRE
	icon.Position = UDim2.fromScale(0.5, 0.5)
	local pill = HudChips.pill(art, { text = opts.label, size = HudNames.PillSize.Small })
	-- the words' own box, a whole px wider than they are (EdgeDiscRules.labelWidth), never the engine's exact fit
	pill.label.AutomaticSize = Enum.AutomaticSize.None
	pill.label.Size = UDim2.new(0, EdgeDiscRules.labelWidth(opts.label, HudLook.number(N.LabelTextSize)), 1, 0)
	pill.root.AnchorPoint = Vector2.new(1, 0.5)
	-- from the face's right edge, which stands the ring's width inside the disc's
	local ringW = HudLook.number(N.RingWidth)
	local fromFace = HudLayout.hoverLabel(size, HudLook.number(N.RowGap)) - ringW
	pill.root.Position = UDim2.new(1, -fromFace, 0.5, 0)
	HudChips.show(pill, false)
	pill.root.Visible = EdgeDiscRules.labelShown(false, false)
	local disc: Disc = {
		root = root,
		ring = ring,
		glow = glow,
		icon = icon,
		pill = pill,
		accent = opts.accent,
		state = State.Rest,
		hovered = false,
		rest = HudNames.Motion.Still,
		reduce = false,
		level = nil,
		breaths = {},
		scope = scope,
	}
	-- the disc's connections and glow tweens end with root
	scope:add(function()
		stopBreath(disc)
	end)
	scope:add(root.Destroying:Connect(function()
		scope:clean()
	end))
	hover(disc)
	followReduce(disc)
	local onActivated = opts.onActivated
	if onActivated ~= nil then
		scope:add(root.Activated:Connect(function()
			onActivated()
		end))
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
	disc.root.Active = pressable
	disc.root.Interactable = pressable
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
