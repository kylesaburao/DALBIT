--!strict
-- TipsyClient owns drink state. HudHost places the meter above movement controls.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Fusion = require("../Packages/Fusion")
local Kit = require("../DalbitShared/Kit")
local Host = require("./HudHost")
local HudTween = require("./HudTween")
local Regions = require("./HudRegions")
local Grid = require("./HudIconShapes").Grid
local PlayerNames = require("./PlayerNames")
local Rules = require("./TipsyIndicatorRules")
local View = require("./TipsyIndicatorView")
local Tipsy = require("./TipsyClient")

local player = Players.LocalPlayer
local D, T = Kit.Display, Kit.Food.Tipsy
local IND = T.Indicator
local PHOTO = Kit.PhotoMode.Attribute
local scope = Fusion.scoped(Fusion)
local gui = scope:New("ScreenGui")({
	Name = script.Name,
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.None,
	Parent = player:WaitForChild(PlayerNames.Roblox.PlayerGui),
}) :: ScreenGui
local level = scope:Value(Tipsy.level())
local amount = scope:Value(Tipsy.amount())
local fade = scope:Value(1)
local bright = scope:Value(false)
local reduced = scope:Value(player:GetAttribute(T.ReduceMotion) == true)
local tween, setFade = HudTween.new(scope, Fusion.peek(fade), IND.Fade)
table.insert(
	scope,
	player:GetAttributeChangedSignal(T.ReduceMotion):Connect(function()
		local on = player:GetAttribute(T.ReduceMotion) == true
		reduced:set(on)
		if on then
			bright:set(false)
		end
	end)
)
local root = View.mount(scope, {
	sizes = {
		glyph = D.IconSmall,
		gap = IND.RingGap,
		stroke = Rules.stroke(D.IconStroke, D.Hairline, D.IconSmall, Grid),
		dot = IND.Dot,
		dotGap = IND.DotGap,
		dotsGap = IND.DotsGap,
		dots = #T.Steps,
	},
	segments = IND.Segments,
	level = level,
	amount = amount,
	fade = scope:Computed(function(use)
		return if use(reduced) then use(fade) else use(tween)
	end),
	bright = bright,
})
root.Visible = false
root.Parent = gui
local scale = scope:New("UIScale")({ Parent = root }) :: UIScale
local active, showing = false, false
local step: RBXScriptConnection? = nil
local function sample()
	amount:set(Tipsy.amount())
end
local function follow()
	if active and root.Visible and gui.Enabled then
		if step == nil then
			sample()
			step = RunService.Heartbeat:Connect(sample)
		end
	elseif step ~= nil then
		step:Disconnect()
		step = nil
	end
end
local fadeTurn = 0
local function show(on: boolean)
	fadeTurn += 1
	local mine = fadeTurn
	active = on
	showing = true
	local target = if on then 0 else 1
	fade:set(target)
	setFade(target)
	if not on then
		sample()
		task.delay(if Fusion.peek(reduced) then 0 else IND.Fade, function()
			if mine == fadeTurn and not active then
				showing = false
				Host.invalidate()
			end
		end)
	end
	follow()
	Host.invalidate()
end
local turn = 0
local function change(nextLevel: number)
	local before = Fusion.peek(level)
	level:set(nextLevel)
	turn += 1
	local mine = turn
	local pulse = Rules.brighten(before, nextLevel, player:GetAttribute(T.ReduceMotion) == true)
	bright:set(pulse)
	if pulse then
		task.delay(IND.BrightenEase + IND.Brighten, function()
			if mine == turn then
				bright:set(false)
			end
		end)
	end
end
table.insert(
	scope,
	Host.claim(gui.Name, function(screen)
		if not showing or player:GetAttribute(PHOTO) == true then
			return nil
		end
		return {
			region = Regions.Region.Corner,
			priority = Host.Priority.Status,
			visible = true,
			size = {
				w = math.ceil(root.Size.X.Offset * screen.scale),
				h = math.ceil(root.Size.Y.Offset * screen.scale),
			},
		}
	end, function(box, screen)
		root.Visible = box ~= nil
		if box ~= nil then
			scale.Scale = screen.scale
			root.Position = UDim2.fromOffset(box.x, box.y)
		end
		follow()
	end)
)
table.insert(scope, player:GetAttributeChangedSignal(PHOTO):Connect(Host.invalidate))
table.insert(scope, gui:GetPropertyChangedSignal("Enabled"):Connect(follow))
table.insert(scope, Tipsy.changed(change))
table.insert(scope, Tipsy.activeChanged(show))
table.insert(
	scope,
	script.Destroying:Connect(function()
		active = false
		fadeTurn += 1
		turn += 1
		follow()
		Fusion.doCleanup(scope)
	end)
)
if Fusion.peek(amount) > 0 then
	show(true)
end
