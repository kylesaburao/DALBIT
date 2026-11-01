--!strict
-- The LED screens on the city's towers (brief 34, docs/detail-notes/b5-features-design.md section 7, items 17 and 18),
-- on each client. The surfaces are the context build's (BuildNames.CityScreens, read from
-- ReplicatedStorage.DalbitShared.BuildNames): each an anchored part with the tag, its screen's key (Screen) and its
-- drawing face's Width and Height in studs, drawn on its Front face. As each tagged part streams in this script gives it
-- a self-lit SurfaceGui (Face Front, LightInfluence 0, ScreenConfig.Brightness; PixelsPerStud ScreenConfig.ShortSide
-- over the face's short side, by orientation), and destroys it as the part streams out.
-- Look: a black-glass field (Kit.Display's Glass at PlateSolidTransparency), a section MarginUnits of Kit.Display.Unit in
-- from its edge with PadUnits inside it, and the text inside the section through HudText (LabelFont, the Primary role,
-- capitals), so no text touches an edge. A landscape face (Width over Height) shows one row, never wrapped: each new
-- row is measured once (HudText.width at the Label size, in a pcall: a failed measure warns and is tried again at the
-- next redraw) and sized to the section's width and height, at most the engine's largest TextSize
-- (Kit.Lifts.Display.textMax). The portrait face (the Lotus Star's, the user's choice) shows one short word, its letters
-- stacked one a line like a Korean vertical sign, scaled to the section.
-- Content: every screen shows the same slot at once, ScreenConfig.Period seconds each on the server's clock
-- (ScreenContent): the time and the weather (the EVENTS tab's words: EventsRules on Kit.Events, Lighting.ClockTime and
-- RainLevel), the next event night counting down (NightCount.untilEvent on SkySync's night count, the sky's place by
-- CycleStart and HoldAt, on the clock under a staff event's own hold as NightCount.onClock says), the drone show while
-- one is live (DroneShow.live on SkySync's DronesStart and DronesEnd), and ads (ScreenConfig.Ads). It redraws every
-- ScreenConfig.Refresh seconds while any screen is streamed in, and not at all while none is.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.CityScreens. Mirror of
-- studio/sky/client/CityScreens.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local NightCount = require("./NightCount")
local DroneShow = require("./DroneShow")
local rainLevel = require("./RainLevel")
local ScreenConfig = require("./ScreenConfig")
local ScreenContent = require("./ScreenContent")
local O, ATTR = N.Other, N.Attr

type KitApi = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type BuildNamesApi = typeof(require(ReplicatedStorage.DalbitShared.BuildNames))
type HudTextApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
type EventsRulesApi = typeof(require(ReplicatedStorage.DalbitPlayer.EventsRules))
local shared = ReplicatedStorage:WaitForChild(O.DalbitShared)
local playerFolder = ReplicatedStorage:WaitForChild(O.DalbitPlayer)
local Kit = require(shared:WaitForChild(O.Kit)) :: KitApi
local BuildNames = require(shared:WaitForChild(O.BuildNames)) :: BuildNamesApi
local HudText = require(playerFolder:WaitForChild(O.HudText)) :: HudTextApi
local EventsRules = require(playerFolder:WaitForChild(O.EventsRules)) :: EventsRulesApi

local sync = ReplicatedStorage:WaitForChild(N.Inst.SkySync)
local CS = BuildNames.CityScreens

-- the house UI kit's values the screens use (Kit.Display, published on ReplicatedStorage.DalbitDisplay)
type Look = { Unit: number, Glass: Color3, PlateSolidTransparency: number, LabelTextSize: number }
local K = ReplicatedStorage:WaitForChild(O.DalbitDisplay):GetAttributes() :: Look
local margin, pad = ScreenConfig.MarginUnits * K.Unit, ScreenConfig.PadUnits * K.Unit

local A, EN = Kit.Atmosphere, Kit.Atmosphere.EventNights
local period, dusk, dawn = NightCount.cycle(A)
local E = Kit.Events
local TEXT_MAX = Kit.Lifts.Display.textMax -- px: the engine's largest TextSize

-- a screen streamed in: its SurfaceGui, its text, whether it stacks a word (portrait), its section's px inside the
-- padding and the row its text is sized for
type Screen = { gui: SurfaceGui, text: TextLabel, portrait: boolean, innerW: number, innerH: number, fitted: string? }
local screens: { [Instance]: Screen } = {}

-- the screen keys the build names
local known: { [string]: boolean } = {}
for _, key in CS.Screens do
	if type(key) == "string" then
		known[key] = true
	end
end

-- the seconds of running sky to the next event night's dusk, or nil while SkySync has no night count or clock yet
local function eventIn(now: number): number?
	local count, cycleStart = sync:GetAttribute(ATTR.NightCount), sync:GetAttribute(ATTR.CycleStart)
	if type(count) ~= "number" or type(cycleStart) ~= "number" then
		return nil
	end
	local cue = sync:GetAttribute(ATTR.Cue)
	local onClock = NightCount.onClock(
		sync:GetAttribute(ATTR.Event) == true,
		sync:GetAttribute(ATTR.EventLocked) == true,
		if type(cue) == "string" then cue else nil,
		A.Event.sky
	)
	local hold = sync:GetAttribute(ATTR.HoldAt)
	local holdAt = if not onClock and type(hold) == "number" then hold else nil
	return NightCount.untilEvent(count, NightCount.at(holdAt, cycleStart, now, period), period, dusk, dawn, EN.Cadence)
end

-- the sky's state now, as ScreenContent reads it
local function facts(now: number): ScreenContent.Facts
	return {
		clock = EventsRules.clock(Lighting.ClockTime, E),
		weather = EventsRules.weather(rainLevel(sync, now), E),
		eventIn = eventIn(now),
		eventOn = sync:GetAttribute(ATTR.Event) == true,
		drones = DroneShow.live(now, sync:GetAttribute(ATTR.DronesStart), sync:GetAttribute(ATTR.DronesEnd)),
	}
end

-- the landscape row last measured and its px width at the Label size
local measured: string? = nil
local measuredWidth = 0
local warnedMeasure = false -- a failed measure is warned of once
local function measure(line: string): boolean
	if line == measured then
		return true
	end
	local ok, width = pcall(HudText.width, line, HudText.Size.Label)
	if not ok or type(width) ~= "number" or width <= 0 then
		if not warnedMeasure then
			warnedMeasure = true
			warn(
				`CityScreens: could not measure the row "{line}" ({tostring(width)}); it keeps its size until a redraw can`
			)
		end
		return false
	end
	measured, measuredWidth = line, width
	return true
end

-- a landscape screen's text sized to the measured row: as large as fits the section, one row
local function fit(screen: Screen)
	local size = math.min(screen.innerW / measuredWidth * K.LabelTextSize, screen.innerH, TEXT_MAX)
	HudText.scale(screen.text, math.max(1, math.floor(size)) / K.LabelTextSize)
	screen.fitted = measured
end

local warnedCount = false -- the night count's absence is warned of once
local function draw()
	local now = workspace:GetServerTimeNow()
	local f = facts(now)
	if f.eventIn == nil and not warnedCount then
		warnedCount = true
		warn("CityScreens: SkySync has no night count or CycleStart yet; the event slot shows an ad until it does")
	end
	local n = ScreenContent.slot(now, ScreenConfig.Period)
	local line = ScreenContent.line(ScreenConfig, n, f)
	local stacked = ScreenContent.stack(ScreenContent.word(ScreenConfig, n, f))
	local sized = measure(line)
	for _, screen in screens do
		if screen.portrait then
			HudText.text(screen.text, stacked)
		else
			if sized and screen.fitted ~= line then
				fit(screen)
			end
			HudText.text(screen.text, line)
		end
	end
end

local ticking: thread? = nil -- the next redraw, while any screen is streamed in
local function tick()
	ticking = nil
	if next(screens) == nil then
		return
	end
	draw()
	ticking = task.delay(ScreenConfig.Refresh, tick)
end

-- the face's SurfaceGui: the field, the section inset by the margin with the padding inside, and the text
local function build(part: BasePart, width: number, height: number, portrait: boolean): Screen
	local short = if portrait then ScreenConfig.ShortSide.Portrait else ScreenConfig.ShortSide.Landscape
	local pps = short / math.min(width, height)
	local inset = 2 * (margin + pad)
	local gui = Instance.new("SurfaceGui")
	gui.Name = N.Inst.CityScreen
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.LightInfluence = 0 -- self-lit: an LED screen, not lettering lit by the city
	gui.Brightness = ScreenConfig.Brightness
	gui.ClipsDescendants = true
	local field = Instance.new("Frame")
	field.Size = UDim2.fromScale(1, 1)
	field.BackgroundColor3 = K.Glass
	field.BackgroundTransparency = K.PlateSolidTransparency
	field.BorderSizePixel = 0
	field.Parent = gui
	local section = Instance.new("Frame")
	section.Position = UDim2.fromOffset(margin, margin)
	section.Size = UDim2.new(1, -2 * margin, 1, -2 * margin)
	section.BackgroundTransparency = 1
	section.Parent = field
	local inside = Instance.new("UIPadding")
	inside.PaddingLeft, inside.PaddingRight = UDim.new(0, pad), UDim.new(0, pad)
	inside.PaddingTop, inside.PaddingBottom = UDim.new(0, pad), UDim.new(0, pad)
	inside.Parent = section
	-- the portrait's stacked letters scale to the section; the landscape row is sized by fit, never wrapped
	local opts = if portrait
		then { scaled = true, role = HudText.Role.Primary }
		else { size = HudText.Size.Label, role = HudText.Role.Primary }
	local text = HudText.new(N.Class.TextLabel, nil, opts) :: TextLabel
	text.Size = UDim2.fromScale(1, 1)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextYAlignment = Enum.TextYAlignment.Center
	text.Parent = section
	gui.Parent = part
	return {
		gui = gui,
		text = text,
		portrait = portrait,
		innerW = width * pps - inset,
		innerH = height * pps - inset,
		fitted = nil,
	}
end

-- a tagged part streamed in: its screen, drawn now, and the redraws running
local function add(inst: Instance)
	if screens[inst] ~= nil then
		return
	end
	if not inst:IsA("BasePart") then
		warn(`CityScreens: {inst:GetFullName()} carries the {CS.Tag} tag but is no part; it shows nothing`)
		return
	end
	local width, height = inst:GetAttribute(CS.Attr.Width), inst:GetAttribute(CS.Attr.Height)
	if type(width) ~= "number" or type(height) ~= "number" or width <= 0 or height <= 0 then
		warn(`CityScreens: {inst:GetFullName()} has no positive {CS.Attr.Width} and {CS.Attr.Height}; it shows nothing`)
		return
	end
	local key = inst:GetAttribute(CS.Attr.Screen)
	if type(key) ~= "string" or known[key] ~= true then
		warn(`CityScreens: {inst:GetFullName()}'s {CS.Attr.Screen} {tostring(key)} is not a screen the build names`)
	end
	screens[inst] = build(inst, width, height, height > width)
	if ticking == nil then
		tick()
	else
		draw()
	end
end

-- a tagged part streamed out (or untagged): its screen goes with it
local function remove(inst: Instance)
	local screen = screens[inst]
	if screen == nil then
		return
	end
	screens[inst] = nil
	screen.gui:Destroy()
	if next(screens) == nil and ticking ~= nil then
		task.cancel(ticking)
		ticking = nil
	end
end

local connections: { RBXScriptConnection } = {
	CollectionService:GetInstanceAddedSignal(CS.Tag):Connect(add),
	CollectionService:GetInstanceRemovedSignal(CS.Tag):Connect(remove),
}
for _, inst in CollectionService:GetTagged(CS.Tag) do
	add(inst)
end

-- this script's connections, its redraws and its screens end with it
table.insert(
	connections,
	script.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
		if ticking ~= nil then
			task.cancel(ticking)
			ticking = nil
		end
		for inst in screens do
			remove(inst)
		end
	end)
)
