--!strict
-- The tipsy indicator (brief 37 answers 116, 117, 120 to 123 and 127 to 129), on each client: a small quiet mark of
-- the local player's tipsy state in the HUD's look (docs/detail-notes/36/hud-components.md), drawn with the shared
-- components and placed by the pure TipsyIndicatorRules.
--   - the glass: the HUD icon set's glass (HudIcons) at Kit.Display.IconSmall, at the resting text strength (HudText's
--     Secondary role), no plate behind it;
--   - the ring: a thin line round the glass, its stroke the glass's own, that is the tipsy meter (the meter's amount,
--     0 sober to 1 at SPINNING's full shots): it fills clockwise from the top as drinks count and drains smoothly as
--     they wear off, drawn as Indicator.Segments short round-ended bars (HudIcons' segment pieces, so HudIcons.tint
--     tints it) of which the amount's share shows; at the glass's strength;
--   - the dots: one per level (#Kit.Food.Tipsy.Steps) in a row under the ring, Indicator.Dot across, a reached level's
--     lit (Primary), the rest Disabled.
-- It stands in the screen's bottom-left corner, Kit.Display.ScreenMargin in from both edges at the HUD scale
-- (SettingsRules.scale of the screen's height), clear of the right-edge discs, the hotbar and the menu's order bar. It
-- appears (fading in over Indicator.Fade) at the first counted drink and fades out when the player is fully sober; the
-- ring is sampled each frame only while the indicator shows. As a dot lights or goes out the glass and ring brighten to
-- full (Primary) over Indicator.BrightenEase, hold Indicator.Brighten and settle back, off under REDUCE MOTION (the
-- player attribute Kit.Food.Tipsy.ReduceMotion). Not interactive: nothing in it takes input, and it has no label.
-- Hidden in photo mode like every HUD: photo mode turns its ScreenGui off with the rest (PhotoRules.hold), so this script
-- never sets the gui's Enabled; it pauses its frame step while Kit.PhotoMode.Attribute is set on the LocalPlayer.
-- Data: ReplicatedStorage.DalbitPlayer.TipsyClient (the tipsy area's): level() and changed() for the dots, and the
-- meter (`meter` below: amount() and activeChanged()).
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.TipsyIndicator. Mirror of
-- studio/player/client/TipsyIndicator.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local PlayerNames = require("./PlayerNames")

local NAMES = table.freeze({
	Kit = "Kit",
	Gui = "TipsyIndicator",
	Root = "Indicator",
	Ring = "Ring",
	Dots = "Dots",
	AbsoluteSize = "AbsoluteSize", -- the ScreenGui's property the HUD scale follows
})
-- the shared Kit's type from its static path; the runtime require below waits for it by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

local Kit = require(ReplicatedStorage:WaitForChild(PlayerNames.Shared.Folder):WaitForChild(NAMES.Kit)) :: KitT
local HudIcons = require("./HudIcons")
local HudIconShapes = require("./HudIconShapes")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local SettingsRules = require("./SettingsRules")
local TipsyClient = require("./TipsyClient")
local Rules = require("./TipsyIndicatorRules")

local RULES = Kit.Food.Tipsy
local IND = RULES.Indicator
local D = Kit.Display
local TOP = #RULES.Steps
local REDUCE: string = RULES.ReduceMotion
local PHOTO: string = Kit.PhotoMode.Attribute
local SEGMENTS: number = IND.Segments
local FADE = TweenInfo.new(IND.Fade)
local EASE = TweenInfo.new(IND.BrightenEase)
local REST, LIT, OFF = HudText.Role.Secondary, HudText.Role.Primary, HudText.Role.Disabled
local CENTRE = Vector2.new(0.5, 0.5)

-- ---------------------------------------------------------------- the meter
-- The tipsy meter: amount() 0 sober to 1 at SPINNING's full shots (per-frame safe), and activeChanged(fn), fn(true) at
-- the first counted drink and fn(false) when the shots clear, not called on subscribing. TipsyClient's amount and
-- activeChanged (the tipsy area's) are not on main yet; until they are, a stand-in from whole levels
-- (TipsyIndicatorRules.levelAmount) shows TIPSY and up but not the shots below it.
type Meter = {
	amount: () -> number,
	activeChanged: (fn: (active: boolean) -> ()) -> () -> (),
}
local standIn: Meter = {
	amount = function(): number
		return Rules.levelAmount(TipsyClient.level(), TipsyClient.decayProgress(), TOP)
	end,
	activeChanged = function(fn: (active: boolean) -> ()): () -> ()
		local last = TipsyClient.level() > 0
		return TipsyClient.changed(function(level: number)
			if (level > 0) ~= last then
				last = level > 0
				fn(last)
			end
		end)
	end,
}
local meter: Meter = standIn -- TipsyClient once it carries amount and activeChanged

-- ---------------------------------------------------------------- the drawing
local player = Players.LocalPlayer
local stroke = Rules.stroke(D.IconStroke, D.Hairline, D.IconSmall, HudIconShapes.Grid)
local layout = Rules.layout({
	glyph = D.IconSmall,
	gap = IND.RingGap,
	stroke = stroke,
	dot = IND.Dot,
	dotGap = IND.DotGap,
	dotsGap = IND.DotsGap,
	dots = TOP,
})

local gui = Instance.new("ScreenGui")
gui.Name = NAMES.Gui
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other HUD GUIs

-- the whole indicator, faded as one; it starts hidden
local root = Instance.new("CanvasGroup")
root.Name = NAMES.Root
root.AnchorPoint = Vector2.new(0, 1)
root.Size = UDim2.fromOffset(layout.width, layout.height)
root.BackgroundTransparency = 1
root.BorderSizePixel = 0
root.GroupTransparency = 1
root.Visible = false
root.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = root

local glass = HudIcons.new(root, HudIcons.Name.glass, { size = HudNames.IconSize.S, role = REST })
glass.AnchorPoint = CENTRE
glass.Position = UDim2.fromOffset(layout.centreX, layout.centreY)

-- the ring's bars, inside a box the ring's centre stands in (HudIcons' segment pieces, so HudIcons.tint tints them)
local ring = Instance.new("Frame")
ring.Name = NAMES.Ring
ring.Size = UDim2.fromOffset(layout.width, layout.height)
ring.BackgroundTransparency = 1
ring.BorderSizePixel = 0
local restColour, restTransparency = HudLook.textLook(REST)
local bars: { Frame } = table.create(SEGMENTS)
for i = 1, SEGMENTS do
	local x, y, length, rotation = Rules.segment(i, SEGMENTS, layout.radius, stroke)
	local bar = Instance.new("Frame")
	bar.Name = HudIcons.Child.Segment
	bar.AnchorPoint = CENTRE
	bar.Position = UDim2.fromOffset(layout.centreX + x, layout.centreY + y)
	bar.Size = UDim2.fromOffset(length, stroke)
	bar.Rotation = rotation
	bar.BackgroundColor3 = restColour
	bar.BackgroundTransparency = restTransparency
	bar.BorderSizePixel = 0
	bar.Visible = false
	HudLook.corner(bar)
	bar.Parent = ring
	bars[i] = bar
end
ring.Parent = root

local dotsBox = Instance.new("Frame")
dotsBox.Name = NAMES.Dots
dotsBox.Size = UDim2.fromOffset(layout.width, layout.height)
dotsBox.BackgroundTransparency = 1
dotsBox.BorderSizePixel = 0
local dots: { Frame } = table.create(TOP)
for i = 1, TOP do
	local dot = Instance.new("Frame")
	dot.Name = HudIcons.Child.Dot
	dot.AnchorPoint = CENTRE
	dot.Position = UDim2.fromOffset(layout.dotX[i], layout.dotsY)
	dot.Size = UDim2.fromOffset(IND.Dot, IND.Dot)
	dot.BorderSizePixel = 0
	HudLook.corner(dot)
	dot.Parent = dotsBox
	dots[i] = dot
end
dotsBox.Parent = root

gui.Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui)

-- the HUD scale on this screen, and the corner ScreenMargin in at it
local function place()
	local s = SettingsRules.scale(gui.AbsoluteSize.Y, D)
	scale.Scale = s
	root.Position = UDim2.new(0, D.ScreenMargin * s, 1, -D.ScreenMargin * s)
end

-- ---------------------------------------------------------------- the state
local active = false -- the meter is above 0 (the indicator shows or is fading in)
local photo = player:GetAttribute(PHOTO) == true
local level = TipsyClient.level()
local shown = 0 -- the ring's bars showing
local fadeTurn, brightTurn = 0, 0 -- each fade and brighten's turn: a later one cancels an earlier one's delayed step
local step: RBXScriptConnection? = nil

-- the ring at the meter's amount: only the bars between the old and new count change
local function sample()
	local n = Rules.lit(meter.amount(), SEGMENTS)
	if n == shown then
		return
	end
	for i = math.min(n, shown) + 1, math.max(n, shown) do
		bars[i].Visible = i <= n
	end
	shown = n
end

-- the frame step runs while the indicator shows and photo mode is off
local function follow()
	local running = step
	if active and not photo then
		if running == nil then
			sample()
			step = RunService.Heartbeat:Connect(sample)
		end
	elseif running ~= nil then
		running:Disconnect()
		step = nil
	end
end

local function show(on: boolean)
	active = on
	fadeTurn += 1
	local turn = fadeTurn
	if on then
		root.Visible = true
	else
		sample() -- the ring empties as it fades (the frame step stops below)
	end
	TweenService:Create(root, FADE, { GroupTransparency = if on then 0 else 1 }):Play()
	if not on then
		task.delay(IND.Fade, function()
			if turn == fadeTurn then
				root.Visible = false
			end
		end)
	end
	follow()
end

local function paintDots()
	for i, dot in dots do
		local colour, transparency = HudLook.textLook(if Rules.dotLit(i, level) then LIT else OFF)
		dot.BackgroundColor3 = colour
		dot.BackgroundTransparency = transparency
	end
end

-- the glass and ring to full, held, then back to rest
local function brighten()
	brightTurn += 1
	local turn = brightTurn
	HudIcons.tint(glass, LIT, EASE)
	HudIcons.tint(ring, LIT, EASE)
	task.delay(IND.BrightenEase + IND.Brighten, function()
		if turn == brightTurn then
			HudIcons.tint(glass, REST, EASE)
			HudIcons.tint(ring, REST, EASE)
		end
	end)
end

local function onLevel(new: number)
	local old = level
	level = new
	paintDots()
	if Rules.brighten(old, new, player:GetAttribute(REDUCE) == true) then
		brighten()
	end
end

-- ---------------------------------------------------------------- wiring
local ends: { () -> () } = {
	meter.activeChanged(show),
	TipsyClient.changed(onLevel),
}
local connections: { RBXScriptConnection } = {
	gui:GetPropertyChangedSignal(NAMES.AbsoluteSize):Connect(place),
	player:GetAttributeChangedSignal(PHOTO):Connect(function()
		photo = player:GetAttribute(PHOTO) == true
		follow()
	end),
}
local function stop()
	for _, c in connections do
		c:Disconnect()
	end
	for _, disconnect in ends do
		disconnect()
	end
	local running = step
	if running ~= nil then
		running:Disconnect()
		step = nil
	end
	gui:Destroy()
end
table.insert(connections, script.Destroying:Connect(stop))

place()
paintDots()
if meter.amount() > 0 then
	show(true)
end
