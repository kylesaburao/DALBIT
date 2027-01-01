--!strict
-- Local moving artwork on the actual output faces. Television carries a
-- drifting boat beneath layered hills. The cinema shows a skyline train.
-- The noraebang TV draws a history of the backing player's
-- measured level and position. No microphone capture or song text.
local Fusion = require("../Packages/Fusion")
local Kit = require("./Kit")
local N = require("./Residence93Names")
local Reel = require("./Residence93Reel")
local Audio = require("./ResidenceMediaAudio")
local Rules = require("./ResidenceMediaRules")

local SKY = Kit.SkyArt
local INK: Color3 = SKY.K
local MOON: Color3 = SKY.Moon
local BLUE: Color3 = SKY.Indigo
local NIGHT = INK:Lerp(BLUE, SKY.Ink6)
local HALF = Vector2.new(0.5, 0.5)
local RADIUS = UDim.new(0.5, 0)
local SAMPLES = 36 -- the visible recording level history
local TICK = 1 / 12 -- limited animation cadence on in-world displays
local TRAIN_SECONDS, BOAT_SECONDS = 14, 32
local WIDTH = 768 -- fixed canvas width, height follows the actual fitted panel
local GUI_NAME = "ResidencePicture"
type Life = Fusion.Scope<typeof(Fusion)>
type Step = (age: number, reduce: boolean, meter: Audio.Meter?) -> ()
type Show = { life: Life, paint: Step, start: number }
export type Displays = {
	add: (BasePart) -> (),
	remove: (BasePart) -> (),
	update: (Vector3?, Audio.Meter?) -> (),
}
local Displays = {}

local function rect(life: Life, parent: Instance, color: Color3, x: number, y: number, w: number, h: number): Frame
	return life:New("Frame")({
		BackgroundColor3 = color,
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(w, h),
		Parent = parent,
	}) :: Frame
end

local function round(life: Life, frame: Frame)
	life:New("UICorner")({ CornerRadius = RADIUS, Parent = frame })
end

local function wash(life: Life, parent: Instance, top: Color3, bottom: Color3)
	life:New("UIGradient")({ Color = ColorSequence.new(top, bottom), Rotation = 90, Parent = parent })
end

local function sky(life: Life, canvas: Frame, aspect: number, x: number, y: number)
	wash(life, canvas, NIGHT, BLUE)
	for i = 1, 18 do
		local px = (i * 0.327) % 1
		local star = rect(life, canvas, SKY.Paper, px, 0.06 + (i * 0.137) % 0.29, 0.003, 0.003 * aspect)
		star.BackgroundTransparency = SKY.Ink4
	end
	for i = 2, 0, -1 do
		local d = 0.19 + i * 0.05
		local disc = rect(life, canvas, MOON, x, y, d / aspect, d)
		disc.AnchorPoint = HALF
		disc.BackgroundTransparency = if i == 0 then 0 else SKY.Ink1
		round(life, disc)
	end
end

local function shore(life: Life, canvas: Frame, y: number)
	local water = rect(life, canvas, Color3.new(1, 1, 1), 0, y, 1, 1 - y)
	wash(life, water, NIGHT:Lerp(BLUE, SKY.Ink5), INK)
	for i = 1, 17 do
		local glint = rect(life, water, SKY.Paper, (i * 0.456) % 1, (i * 0.32) % 1, 0.025, 0.008)
		glint.BackgroundTransparency = SKY.Ink2
	end
end

local function river(life: Life, canvas: Frame, aspect: number): Step
	local moonX = 0.68
	sky(life, canvas, aspect, moonX, 0.26)
	for row = 1, 2 do
		local color = if row == 1 then BLUE:Lerp(INK, SKY.Ink4) else NIGHT
		for i = 0, 5 do
			local hill = rect(life, canvas, color, i / 5, 0.66 + 0.08 * row + 0.09 * math.cos(i + row), 0.5, 0.62)
			hill.AnchorPoint = HALF
			hill.Rotation = i * 8 - 20
			round(life, hill)
		end
	end
	shore(life, canvas, 0.66)
	local gold: { Frame } = {}
	for i = 1, 9 do
		local band = rect(life, canvas, MOON, moonX, 0.665 + i * 0.026, (10 - i) * 0.008, 0.006)
		band.AnchorPoint = HALF
		band.BackgroundTransparency = SKY.Ink5
		table.insert(gold, band)
	end
	local width = 0.14
	local hull = rect(life, canvas, INK, 0, 0.83, width, 0.021)
	round(life, hull)
	rect(life, hull, INK, 0.42, -5, 0.027, 5)
	local silk = rect(life, hull, SKY.Paper, 0.45, -4.42, 0.32, 3.82)
	silk.Rotation = -8
	round(life, silk)
	rect(life, hull, MOON, 0.16, -0.52, 0.05, 0.44)
	return function(age, reduce)
		local t = if reduce then 0 else age
		hull.Position = UDim2.fromScale(Rules.crossing(age, BOAT_SECONDS, width, reduce), 0.83 + 0.007 * math.sin(t))
		for i, band in gold do
			band.Position = UDim2.fromScale(moonX + 0.012 * math.sin(i + t), band.Position.Y.Scale)
		end
	end
end

local function train(life: Life, canvas: Frame, aspect: number): Step
	sky(life, canvas, aspect, 0.33, 0.25)
	for i = 0, 20 do
		local h = 0.16 + (i * 0.138) % 0.21
		local block = rect(life, canvas, NIGHT:Lerp(INK, i % 2), i / 21, 0.74 - h, 1 / 21, h)
		rect(life, block, SKY.Ochre, 0.15, 0.1, 0.2, 0.05)
		rect(life, block, BLUE, 0.66, 0.32, 0.18, 0.16)
	end
	-- Slender observation tower, foreground railway and the line of piers.
	rect(life, canvas, INK, 0.762, 0.15, 0.007, 0.53)
	rect(life, canvas, INK, 0.747, 0.26, 0.037, 0.06)
	rect(life, canvas, MOON, 0.747, 0.27, 0.037, 0.009)
	shore(life, canvas, 0.74)
	for i = 0, 6 do
		rect(life, canvas, INK, i / 6, 0.68, 0.014, 0.155)
	end
	rect(life, canvas, INK, 0, 0.68, 1, 0.027)
	local width = 0.44
	local cars = rect(life, canvas, SKY.Paper, 0, 0.62, width, 0.056)
	round(life, cars)
	for i = 1, 14 do
		rect(life, cars, NIGHT, (i - 0.36) / 15, 0.16, 0.047, 0.55)
		rect(life, cars, MOON, (i - 0.3) / 15, 0.22, 0.04, 0.32)
	end
	rect(life, cars, SKY.Pavilion, 0.05, 0.78, 0.9, 0.1)
	return function(age, reduce)
		cars.Position = UDim2.fromScale(Rules.crossing(age, TRAIN_SECONDS, width, reduce), 0.62)
	end
end

local function sound(life: Life, canvas: Frame): Step
	wash(life, canvas, NIGHT, INK)
	local bars: { Frame } = {}
	local trace: { number } = table.create(SAMPLES, 0)
	for i = 1, SAMPLES do
		local x = (i - 0.5) / SAMPLES
		local bar = rect(life, canvas, BLUE:Lerp(MOON, x), 0.1 + 0.8 * x, 0.48, 0.48 / SAMPLES, 0.01)
		bar.AnchorPoint = HALF
		round(life, bar)
		bars[i] = bar
	end
	local rail = rect(life, canvas, NIGHT, 0.1, 0.86, 0.8, 0.008)
	local played = rect(life, rail, MOON, 0, 0, 0, 1)
	return function(_, reduce, meter)
		local progress = if meter ~= nil then Rules.progress(meter.player.TimePosition, meter.player.TimeLength) else 0
		played.Size = UDim2.fromScale(progress, 1)
		table.move(trace, 2, SAMPLES, 1)
		local rms = if meter ~= nil then meter.analyzer.RmsLevel else 0
		trace[SAMPLES] = math.clamp(math.sqrt(rms), 0, 1)
		for i, bar in bars do
			local amount = if reduce then (if i / SAMPLES <= progress then 0.35 else 0) else trace[i]
			bar.Size = UDim2.fromScale(bar.Size.X.Scale, 0.012 + amount * 0.58)
		end
	end
end

local function show(part: BasePart, kind: string, epoch: number, fullHeight: number): Show
	local life = Fusion.scoped(Fusion)
	local oled = kind == N.Device.TV and part:HasTag(N.Tag.Fabric)
	if oled then
		fullHeight = part.Size.X * Reel.height / Reel.width
	end
	local aspect = part.Size.X / fullHeight
	local gui = life:New("SurfaceGui")({
		Name = GUI_NAME,
		Adornee = part,
		Face = Enum.NormalId.Front,
		AlwaysOnTop = false,
		ClipsDescendants = true,
		LightInfluence = 0,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(WIDTH, WIDTH / aspect),
		Parent = part,
	}) :: SurfaceGui
	local canvas = rect(life, gui, Color3.new(1, 1, 1), 0, 0, 1, 1)
	if oled or kind == N.Device.Cinema then
		-- The cinema image stays registered to the fixed head. OLED pixels
		-- travel with the lower rail, revealing the image from below.
		if oled then
			canvas.AnchorPoint = Vector2.new(0, 1)
			canvas.Position = UDim2.fromScale(0, 1)
		end
		local function roll()
			local height = part.Size.Y
			gui.Enabled = if oled
				then part:GetAttribute(N.Attr.Active) == true
					and height > fullHeight * Reel.leader / Reel.height + Kit.Detail.JOINT_TOL
				else Rules.screenVisible(height, fullHeight, Kit.Detail.JOINT_TOL)
			canvas.Size = UDim2.fromScale(1, fullHeight / height)
		end
		table.insert(life, part:GetPropertyChangedSignal("Size"):Connect(roll))
		if oled then
			table.insert(life, part:GetAttributeChangedSignal(N.Attr.Active):Connect(roll))
		end
		roll()
	end
	local frame = if kind == N.Device.Karaoke
		then sound(life, canvas)
		elseif kind == N.Device.Cinema then train(life, canvas, aspect)
		else river(life, canvas, aspect)
	return { life = life, paint = frame, start = epoch }
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Scope = require("./Scope")

function Displays.new(owner: Scope.Scope): Displays
	local screens: { [BasePart]: string } = {}
	local rollers: { [BasePart]: number } = {}
	local running: { [BasePart]: Show } = {}
	local meter: Audio.Meter? = nil
	local drawing: RBXScriptConnection? = nil
	local elapsed = TICK
	local function paint(dt: number)
		elapsed += dt
		if elapsed < TICK then
			return
		end
		elapsed %= TICK
		local now = workspace:GetServerTimeNow()
		local reduce = Players.LocalPlayer:GetAttribute(Kit.Motion.ReduceMotion) == true
		for _, picture in running do
			picture.paint(now - picture.start, reduce, meter)
		end
	end
	local function stop(part: BasePart)
		local picture = running[part]
		if picture ~= nil then
			running[part] = nil
			Fusion.doCleanup(picture.life)
		end
		if next(running) == nil and drawing ~= nil then
			drawing:Disconnect()
			drawing = nil
		end
	end
	local function update(ear: Vector3?, audio: Audio.Meter?)
		meter = audio
		for part, kind in screens do
			local start = part:GetAttribute(N.Attr.Start)
			if
				ear ~= nil
				and (ear - part.Position).Magnitude <= Audio.Range
				and part:GetAttribute(N.Attr.Active) == true
				and type(start) == "number"
			then
				local picture = running[part]
				if picture == nil then
					if kind ~= N.Device.Cinema then
						running[part] = show(part, kind, start, part.Size.Y)
					else
						for button, height in rollers do
							local target = button:FindFirstChild(N.Ref.Target)
							if target ~= nil and target:IsA("ObjectValue") and target.Value == part then
								running[part] = show(part, kind, start, height)
								break
							end
						end
					end
				else
					picture.start = start
				end
			else
				stop(part)
			end
		end
		if next(running) ~= nil and drawing == nil then
			drawing = RunService.RenderStepped:Connect(paint)
		end
	end
	owner:add(function()
		update(nil, nil)
	end)
	return {
		add = function(part: BasePart)
			local kind = part:GetAttribute(N.Attr.Kind)
			if type(kind) == "string" and Rules.Screen[kind] == true then
				screens[part] = kind
			elseif kind == N.Slide.Screen then
				local travel = part:GetAttribute(N.Attr.Travel)
				if typeof(travel) == "Vector3" then
					rollers[part] = travel.Magnitude
				end
			end
		end,
		remove = function(part: BasePart)
			screens[part] = nil
			rollers[part] = nil
			stop(part)
		end,
		update = update,
	}
end

return table.freeze(Displays)
