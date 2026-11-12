--!strict
-- MixPanelPads: a hot cue pad's inside in the hall DJ panel (brief 61 BC-DJ-10; the Main, Tablet and States boards): its
-- number at Kit.Display.ChipTextSize and, set in the full panel, its cue time at LabelTextSize, RowGap apart and centred;
-- and the clear line, RingWidth tall on a dim track Look.ClearLineRise over the pad's foot and Look.PadRadius in from each
-- side (the States board), that runs across it over MixConfig.HotCue.ClearHoldSeconds while a touch long press would clear
-- the pad. Roblox glue over MixPanelInk.pad; every look value is Kit.Display's through HudLook,
-- every text HudText's. MixPanelView makes one per pad and paints its words in the button's text role.
--   MixPanelPads.new(button) -> Pad          the words row and the line inside button (whose own text stays empty)
--   MixPanelPads.layout(pad, scale)          the gap, the text sizes and the line's thickness at the panel's scale
--   MixPanelPads.render(pad, words, role)    shows MixPanelInk.Pad's words in a HudText role; the line runs while
--                                            words.progress, and is gone otherwise
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelPads. Mirror of studio/player/client/MixPanelPads.luau.
local TweenService = game:GetService("TweenService")

local HudLook = require("./HudLook")
local HudText = require("./HudText")
local MixConfig = require("../DalbitMix/MixConfig")
local MixPanelClientConfig = require("../DalbitMix/MixPanelClientConfig")
local MixPanelInk = require("../DalbitMix/MixPanelInk")

local Name = HudLook.Name
local CLEAR, OPAQUE = 1, 0
local CHILD = table.freeze({ Words = "Words", Number = "Number", Time = "Time", Track = "Track", Line = "Line" })
local ORDER = table.freeze({ Number = 1, Time = 2 })

export type Pad = {
	words: Frame,
	list: UIListLayout,
	number: TextLabel,
	time: TextLabel,
	track: Frame,
	line: Frame,
	running: Tween?,
	role: string?,
}

local MixPanelPads = {}

local function label(parent: Instance, size: string, order: number, name: string): TextLabel
	local t: TextLabel = HudText.new("TextLabel", nil, { size = size })
	t.Name = name
	t.AutomaticSize = Enum.AutomaticSize.X
	t.Size = UDim2.fromScale(0, 1)
	t.LayoutOrder = order
	t.Parent = parent
	return t
end

function MixPanelPads.new(button: TextButton): Pad
	HudText.text(button, "")
	local words = Instance.new("Frame")
	words.Name = CHILD.Words
	words.BackgroundTransparency = CLEAR
	words.Size = UDim2.fromScale(1, 1)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = words
	local number = label(words, HudText.Size.Chip, ORDER.Number, CHILD.Number)
	local time = label(words, HudText.Size.Label, ORDER.Time, CHILD.Time)
	words.Parent = button
	-- the clear line's track (the Disabled ring's strength) and the lit line that runs across it
	local track = Instance.new("Frame")
	track.Name = CHILD.Track
	track.BackgroundColor3 = HudLook.color(Name.Led)
	track.BackgroundTransparency = HudLook.number(Name.RingDisabledTransparency)
	track.BorderSizePixel = 0
	track.AnchorPoint = Vector2.new(0, 1)
	track.Visible = false
	track.Parent = button
	local line = Instance.new("Frame")
	line.Name = CHILD.Line
	line.BackgroundColor3 = HudLook.color(Name.Led)
	line.BackgroundTransparency = OPAQUE
	line.BorderSizePixel = 0
	line.Parent = track
	return {
		words = words,
		list = list,
		number = number,
		time = time,
		track = track,
		line = line,
		running = nil,
		role = nil,
	}
end

function MixPanelPads.layout(pad: Pad, scale: number)
	pad.list.Padding = UDim.new(0, HudLook.number(Name.RowGap) * scale)
	HudText.scale(pad.number, scale)
	HudText.scale(pad.time, scale)
	local look = MixPanelClientConfig.Look
	local inset = look.PadRadius * scale
	pad.track.Position = UDim2.new(0, inset, 1, -look.ClearLineRise * scale)
	pad.track.Size = UDim2.new(1, -2 * inset, 0, HudLook.number(Name.RingWidth) * scale)
end

local function runLine(pad: Pad, on: boolean)
	if on == (pad.running ~= nil) then
		return
	end
	if pad.running ~= nil then
		pad.running:Cancel()
		pad.running = nil
	end
	pad.line.Size = UDim2.fromScale(0, 1)
	pad.track.Visible = on
	if on then
		local info = TweenInfo.new(MixConfig.HotCue.ClearHoldSeconds, Enum.EasingStyle.Linear)
		local tween = TweenService:Create(pad.line, info, { Size = UDim2.fromScale(1, 1) })
		pad.running = tween
		tween:Play()
	end
end

function MixPanelPads.render(pad: Pad, words: MixPanelInk.Pad, role: string)
	HudText.text(pad.number, words.number)
	local time = words.time
	pad.time.Visible = time ~= nil
	if time ~= nil then
		HudText.text(pad.time, time)
	end
	if pad.role ~= role then
		pad.role = role
		HudText.role(pad.number, role)
		HudText.role(pad.time, role)
	end
	runLine(pad, words.progress)
end

return table.freeze(MixPanelPads)
