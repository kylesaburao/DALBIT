--!strict
-- The DANCE HUD's controls drawn to the HUD spec (docs/ui-spec/moonlight-hud/panels/05-dance.html's CSS: .tabs, .switch,
-- .chip.rowact, the lock icon, .rule), until b3's shared HUD components land in studio/player/client
-- (docs/detail-notes/36/hud-components.md). Each function here stands in for one of them with its shape, so the swap is
-- this module: replace each with the b3 shared component named on it. Sizes and strengths are DanceHudConfig's.
--
--   DanceHudControls.tabs(w, c, parent, width, opts) -> Tabs
--       a tab track `width` wide (LED fill and ring at the track's strengths, TrackRadius corners, TrackPadding inside
--       and between tabs), equal tabs TabHeight tall with no ring, labels at LabelTextSize; opts { labels, selected?,
--       accent, onSelect(index, label) }. Replace with b3 shared HudTracks.tabs when it lands.
--   DanceHudControls.select(tabs, index, c)  the selected tab solid accent with Primary text, the rest clear with
--       Secondary text. Replace with b3 shared HudTracks.select when it lands.
--   DanceHudControls.switch(w, c, parent, opts) -> Switch
--       a SwitchWidth x SwitchHeight switch (ring BorderThickness, SwitchThumb thumb as far in from its side as from the
--       top); opts { on, accent, onChange(on) }: a press asks onChange for the other state and leaves the look to
--       setOn. Replace with b3 shared HudInputs.switch when it lands.
--   DanceHudControls.setOn(switch, on, c)  on: the ring and thumb accent and full, the thumb right; off: the resting
--       ring, the thumb at ThumbRestTransparency, left. Replace with b3 shared HudInputs.setOn when it lands.
--   DanceHudControls.chip(w, c, parent, text, width) -> Chip
--       a chip ChipHeight tall and `width` wide (a UDim: RowActionWidth for a row action, the row for THROW), its ring
--       outward inside that box. Replace with b3 shared HudChips.chip (kind RowAction or Footer) when it lands.
--   DanceHudControls.lock(c, parent) -> Frame
--       the lock glyph (DanceHudLayout.LOCK) at IconSmall, its lines IconStroke wide in the Disabled role's
--       transparency, its body filled with the panel's ink over the shackle's lower half. Replace with b3 shared
--       HudIcons.new(parent, HudIcons.Name.lock, { size = HudNames.IconSize.S }) when it lands.
--   DanceHudControls.rule(w, c, parent) -> Frame
--       a Hairline line across its parent at RuleTransparency. Replace with b3 shared HudLines.rule when it
--       lands.
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudControls. Mirror of studio/club/client/DanceHudControls.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local DanceHudLayout = require("./DanceHudLayout")
local DanceHudWidgets = require("./DanceHudWidgets")
local HudText = require(ReplicatedStorage.DalbitPlayer.HudText)

local DanceHudControls = {}

type Config = DanceHudConfig.Config
type Widgets = DanceHudWidgets.Widgets

export type TabsOpts = {
	labels: { string },
	selected: number?,
	accent: Color3,
	onSelect: (index: number, label: string) -> (),
}
export type Tabs = { root: Frame, buttons: { TextButton }, accent: Color3, connections: { RBXScriptConnection } }
export type SwitchOpts = { on: boolean, accent: Color3, onChange: (on: boolean) -> () }
export type Switch = {
	root: TextButton,
	ring: UIStroke,
	thumb: Frame,
	innerW: number,
	innerH: number,
	accent: Color3,
	on: boolean,
	connections: { RBXScriptConnection },
}
export type Chip = { root: Frame, button: TextButton, stroke: UIStroke }

function DanceHudControls.select(tabs: Tabs, index: number, c: Config)
	for i, button in tabs.buttons do
		local on = i == index
		TweenService:Create(button, c.fade, { BackgroundTransparency = if on then 0 else 1 }):Play()
		HudText.role(button, if on then N.Role.Primary else N.Role.Secondary, c.fade)
	end
end

function DanceHudControls.tabs(w: Widgets, c: Config, parent: Instance, width: number, opts: TabsOpts): Tabs
	local height = DanceHudLayout.trackHeight(c.tabH, c.border, c.trackPad)
	local holder, track = w.ringed(parent, UDim2.fromOffset(width, height))
	track.BackgroundColor3 = c.ledColor
	track.BackgroundTransparency = c.trackFillAlpha
	w.corner(track, UDim.new(0, c.trackRadius))
	local ring = w.hairline(track)
	ring.Transparency = c.trackEdgeAlpha
	w.padding(track, c.trackPad, c.trackPad, c.trackPad)
	local list = w.stack(track)
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, c.trackPad)
	local tabW = DanceHudLayout.tabWidth(width, c.border, c.trackPad, #opts.labels, c.trackPad)
	local tabs: Tabs = { root = holder, buttons = {}, accent = opts.accent, connections = {} }
	for i, label in opts.labels do
		local b = HudText.new(N.Class.TextButton, nil, { text = label, size = N.Size.Label, role = N.Role.Secondary })
		b.Size = UDim2.fromOffset(tabW, c.tabH)
		b.BackgroundColor3 = opts.accent
		b.BackgroundTransparency = 1
		b.BorderSizePixel = 0
		b.LayoutOrder = i
		w.corner(b, DanceHudWidgets.ROUND)
		b.Parent = track
		tabs.buttons[i] = b
		table.insert(
			tabs.connections,
			b.Activated:Connect(function()
				opts.onSelect(i, label)
			end)
		)
	end
	local selected = opts.selected
	if selected ~= nil then
		DanceHudControls.select(tabs, selected, c)
	end
	return tabs
end

function DanceHudControls.setOn(switch: Switch, on: boolean, c: Config)
	switch.on = on
	local x = DanceHudLayout.thumbX(on, switch.innerW, switch.innerH, c.switchThumb)
	local y = (switch.innerH - c.switchThumb) / 2
	local ring = if on
		then { Color = switch.accent, Transparency = 0 }
		else { Color = c.ledColor, Transparency = c.hairAlpha }
	TweenService:Create(switch.ring, c.fade, ring):Play()
	TweenService:Create(switch.thumb, c.fade, {
		Position = UDim2.fromOffset(x, y),
		BackgroundTransparency = if on then 0 else c.thumbRestAlpha,
	}):Play()
end

function DanceHudControls.switch(w: Widgets, c: Config, parent: Instance, opts: SwitchOpts): Switch
	local root = HudText.new(N.Class.TextButton) :: TextButton
	root.Size = UDim2.fromOffset(c.switchW, c.switchH)
	root.BackgroundTransparency = 1
	local inner = Instance.new("Frame")
	inner.Position = UDim2.fromOffset(c.border, c.border)
	inner.Size = UDim2.new(1, -2 * c.border, 1, -2 * c.border)
	inner.BackgroundColor3 = c.panelColor
	inner.BackgroundTransparency = c.panelAlpha
	inner.BorderSizePixel = 0
	w.corner(inner, DanceHudWidgets.ROUND)
	local ring = w.hairline(inner)
	local thumb = Instance.new("Frame")
	thumb.Size = UDim2.fromOffset(c.switchThumb, c.switchThumb)
	thumb.BackgroundColor3 = c.ledColor
	thumb.BorderSizePixel = 0
	w.corner(thumb, DanceHudWidgets.ROUND)
	thumb.Parent = inner
	inner.Parent = root
	root.Parent = parent
	local switch: Switch = {
		root = root,
		ring = ring,
		thumb = thumb,
		innerW = c.switchW - 2 * c.border,
		innerH = c.switchH - 2 * c.border,
		accent = opts.accent,
		on = opts.on,
		connections = {},
	}
	table.insert(
		switch.connections,
		root.Activated:Connect(function()
			opts.onChange(not switch.on)
		end)
	)
	DanceHudControls.setOn(switch, opts.on, c)
	return switch
end

function DanceHudControls.chip(w: Widgets, c: Config, parent: Instance, text: string, width: UDim): Chip
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(width, UDim.new(0, c.chipH))
	holder.LayoutOrder = w.nextOrder()
	local button, stroke = w.pill(holder, text, UDim2.new(1, -2 * c.border, 1, -2 * c.border))
	button.Position = UDim2.fromOffset(c.border, c.border)
	holder.Parent = parent
	return { root = holder, button = button, stroke = stroke }
end

-- one of the lock's parts: its box on the lines' centres, the line drawn outward from a frame half a line inside
local function lockPart(c: Config, icon: Frame, box: DanceHudLayout.Box, z: number): Frame
	local half = c.iconStroke / 2
	local f = Instance.new("Frame")
	f.Position = UDim2.fromOffset(box.x + half, box.y + half)
	f.Size = UDim2.fromOffset(box.w - c.iconStroke, box.h - c.iconStroke)
	f.BackgroundColor3 = c.panelColor
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, math.max(0, box.r - half))
	corner.Parent = f
	local line = Instance.new("UIStroke")
	line.Color = c.ledColor
	line.Thickness = c.iconStroke
	line.Transparency = c.dimAlpha
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	line.Parent = f
	f.Parent = icon
	return f
end

function DanceHudControls.lock(c: Config, parent: Instance): Frame
	local icon = Instance.new("Frame")
	icon.Size = UDim2.fromOffset(c.iconS, c.iconS)
	icon.BackgroundTransparency = 1
	local parts = DanceHudLayout.lockParts(c.iconS)
	lockPart(c, icon, parts.shackle, 1)
	local body = lockPart(c, icon, parts.body, 2)
	body.BackgroundTransparency = c.panelAlpha -- the ink hides the shackle's lower half
	icon.Parent = parent
	return icon
end

function DanceHudControls.rule(w: Widgets, c: Config, parent: Instance): Frame
	local r = Instance.new("Frame")
	r.Size = UDim2.new(1, 0, 0, c.stroke)
	r.BackgroundColor3 = c.ledColor
	r.BackgroundTransparency = c.ruleAlpha
	r.BorderSizePixel = 0
	r.LayoutOrder = w.nextOrder()
	r.Parent = parent
	return r
end

return table.freeze(DanceHudControls)
