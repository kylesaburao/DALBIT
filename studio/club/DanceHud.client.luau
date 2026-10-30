-- Player dancing in ECLIPSE (phase 6e, README section 17): a dance button that shows only while the
-- local character's HumanoidRootPart is in the club (inside ClubMin..ClubMax and not inside the vestibule
-- VestibuleMin..VestibuleMax, checked every CheckInterval seconds); it opens a panel with the 8 moves, a
-- DANCE chip for random mode (a random uploaded move, then a different one every RandomMin..RandomMax
-- seconds, like the club's dancers; picking a move, STOP, tapping DANCE again or anything that stops a
-- dance ends it), a STOP chip, a speed slider (SliderMin..SliderMax in SliderStep steps) and a
-- camera-shake slider (ShakeSliderMin..ShakeSliderMax in ShakeSliderStep steps, starting at the local
-- player's attribute ClubShakeScale or, unset, ShakeSliderDefault) that sets ClubShakeScale (a number; 0 is
-- no shake; ClubShake reads it). Both sliders come from one helper and look alike. A move plays looped at
-- Action priority on the character's Animator and keeps playing while walking; jumping, leaving the club or
-- respawning stops it. A dance whose Anim_<Name> id is 0 (not uploaded yet) is shown disabled with a hint.
-- Look (ECLIPSE's own language, docs/detail-notes/6e-hud-design.md): near-black glass in the club's Black,
-- thin LedWhite hairlines like the halo's glow lines and the door's LED frame, the plaque's GothamMedium in
-- quiet uppercase with tracked headings, and UvViolet as the one accent, for the active state only. The
-- button is an eclipse: a dark disc with a thin bright rim that breathes with the club's Swell like the
-- halo's glow (from the halo's own GlowMin on the ClubRig script); with no Rig streamed in it stays full.
-- The GUI is built in code (ResetOnSpawn false) and scales with the viewport height. Every number and
-- colour comes from the attributes of ReplicatedStorage.ClubLife (Kit.ClubLife.Client; ClubLife publishes
-- them), the club box and the animation ids included. Mirror of studio/club/DanceHud.client.luau in the
-- project folder; Rojo maps it to ReplicatedStorage.DalbitClub.DanceHud (a Script, RunContext Client).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild("ClubLife")
local building = workspace:WaitForChild("Dalbit"):WaitForChild("Building")
local function cfg(name: string): any
	return life:GetAttribute(name)
end

-- The 8 dances in picker order: Anim_<key> attribute, display name.
local MOVES = {
	{ "Bounce", "Bounce" },
	{ "TwoStep", "Two-step" },
	{ "ArmSway", "Arm sway" },
	{ "FistPump", "Fist pump" },
	{ "Shuffle", "Shuffle" },
	{ "Jump", "Jump" },
	{ "Spin", "Spin" },
	{ "HandsUpWave", "Hands-up wave" },
}

local clubMin: Vector3, clubMax: Vector3 = cfg("ClubMin"), cfg("ClubMax")
local vestMin: Vector3, vestMax: Vector3 = cfg("VestibuleMin"), cfg("VestibuleMax")
local panelColor: Color3, ledColor: Color3, accent: Color3 = cfg("PanelColor"), cfg("LedColor"), cfg("AccentColor")
local gap: number, rowH: number, stroke: number = cfg("Gap"), cfg("RowHeight"), cfg("StrokeThickness")
local speed: number = cfg("SliderDefault")
local dimAlpha: number = cfg("DisabledTransparency")
local hairAlpha: number = cfg("HairlineTransparency")
local activeFill: number = cfg("ActiveFillTransparency")
local textSize: number, labelSize: number = cfg("TextSize"), cfg("LabelTextSize")
local buttonSize: number = cfg("ButtonSize")
local fade = TweenInfo.new(cfg("FadeTime"), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FONT = Enum.Font.GothamMedium -- the ECLIPSE plaque's and photo wall's font (Build.Club)
local ROUND = UDim.new(0.5, 0) -- a full round: discs and pills, ECLIPSE's halo and corona forms

local function animId(key: string): number
	return tonumber(life:GetAttribute("Anim_" .. key)) or 0
end

local function inBox(p: Vector3, lo: Vector3, hi: Vector3): boolean
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end
local function inside(p: Vector3): boolean
	return inBox(p, clubMin, clubMax) and not inBox(p, vestMin, vestMax)
end

-- Tracked capitals for headings: Roblox text has no letter spacing, so Tracking (a string) goes between
-- the letters.
local function tracked(text: string): string
	return table.concat(string.split(string.upper(text), ""), cfg("Tracking"))
end

-- GUI ------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "DanceHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local uiScale = Instance.new("UIScale")
uiScale.Parent = gui
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = camera and camera.ViewportSize.Y or cfg("ReferenceHeight")
	uiScale.Scale = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
end

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

-- An LED hairline round inst (resting at HairlineTransparency).
local function hairline(inst: GuiObject): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = ledColor
	s.Thickness = stroke
	s.Transparency = hairAlpha
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function sized(inst: TextLabel | TextButton, maxSize: number)
	inst.TextColor3 = ledColor
	inst.Font = FONT
	inst.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxSize
	c.Parent = inst
end

local function label(parent: Instance, text: string, size: UDim2, maxSize: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Text = text
	sized(l, maxSize)
	l.Parent = parent
	return l
end

-- A pill: clear glass with an LED hairline, its text in quiet capitals.
local function pill(parent: Instance, text: string, size: UDim2): (TextButton, UIStroke)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Text = string.upper(text)
	b.AutoButtonColor = false
	b.BackgroundColor3 = accent
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	sized(b, textSize)
	corner(b, ROUND)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, gap), UDim.new(0, gap)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, gap // 2), UDim.new(0, gap // 2)
	pad.Parent = b
	b.Parent = parent
	return b, hairline(b)
end

local function tween(inst: Instance, goal: { [string]: any })
	TweenService:Create(inst, fade, goal):Play()
end

-- The eclipse button: right edge, vertically centred, clear of the thumbstick (bottom left) and the jump
-- button (bottom right). A dark disc, "춤" over "DANCE", a thin rim (the corona).
local toggle = Instance.new("TextButton")
toggle.Text = ""
toggle.AutoButtonColor = false
toggle.Size = UDim2.fromOffset(buttonSize, buttonSize)
toggle.AnchorPoint = Vector2.new(1, 0.5)
toggle.Position = UDim2.new(1, -gap, 0.5, 0)
toggle.BackgroundColor3 = panelColor
toggle.BackgroundTransparency = cfg("PanelTransparency")
toggle.BorderSizePixel = 0
corner(toggle, ROUND)
toggle.Parent = gui
local rim = hairline(toggle)
rim.Transparency = 0
local toggleKo = label(toggle, "춤", UDim2.fromScale(1, 0.5), textSize)
toggleKo.AnchorPoint = Vector2.new(0.5, 1)
toggleKo.Position = UDim2.fromScale(0.5, 0.55)
local toggleEn = label(toggle, "DANCE", UDim2.fromScale(1, 0.25), labelSize)
toggleEn.AnchorPoint = Vector2.new(0.5, 0)
toggleEn.Position = UDim2.fromScale(0.5, 0.55)

local hint = label(gui, "Dances are not uploaded yet", UDim2.fromOffset(buttonSize * 3, rowH), labelSize)
hint.AnchorPoint = Vector2.new(1, 0)
hint.Position = UDim2.new(1, -gap, 0.5, buttonSize // 2 + gap)
hint.TextXAlignment = Enum.TextXAlignment.Right
hint.TextTransparency = dimAlpha
hint.Visible = false

-- The panel: a CanvasGroup (so it fades whole) holding the glass sheet, inset by the hairline's thickness
-- so the sheet's border stroke is not clipped.
local panel = Instance.new("CanvasGroup")
panel.Size = UDim2.fromOffset(cfg("PanelWidth"), 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.AnchorPoint = Vector2.new(1, 0.5)
panel.Position = UDim2.new(1, -(buttonSize + gap * 2), 0.5, 0)
panel.BackgroundTransparency = 1
panel.Visible = false
panel.Parent = gui
local inset = Instance.new("UIPadding")
inset.PaddingLeft, inset.PaddingRight = UDim.new(0, stroke), UDim.new(0, stroke)
inset.PaddingTop, inset.PaddingBottom = UDim.new(0, stroke), UDim.new(0, stroke)
inset.Parent = panel

local sheet = Instance.new("Frame")
sheet.Size = UDim2.fromScale(1, 0)
sheet.AutomaticSize = Enum.AutomaticSize.Y
sheet.BackgroundColor3 = panelColor
sheet.BackgroundTransparency = cfg("PanelTransparency")
sheet.BorderSizePixel = 0
corner(sheet, UDim.new(0, cfg("CornerRadius")))
hairline(sheet)
sheet.Parent = panel
local sheetPad = Instance.new("UIPadding")
sheetPad.PaddingLeft, sheetPad.PaddingRight = UDim.new(0, gap), UDim.new(0, gap)
sheetPad.PaddingTop, sheetPad.PaddingBottom = UDim.new(0, gap), UDim.new(0, gap)
sheetPad.Parent = sheet
local sheetList = Instance.new("UIListLayout")
sheetList.Padding = UDim.new(0, gap)
sheetList.SortOrder = Enum.SortOrder.LayoutOrder
sheetList.Parent = sheet

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- A row of two labels: the left one tracked capitals, the right one quieter.
local function row(left: string, right: string): (Frame, TextLabel, TextLabel)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, rowH)
	f.LayoutOrder = nextOrder()
	f.Parent = sheet
	local l = label(f, tracked(left), UDim2.fromScale(0.5, 1), labelSize)
	l.TextXAlignment = Enum.TextXAlignment.Left
	local r = label(f, right, UDim2.fromScale(0.5, 1), labelSize)
	r.Position = UDim2.fromScale(0.5, 0)
	r.TextXAlignment = Enum.TextXAlignment.Right
	r.TextTransparency = hairAlpha
	return f, l, r
end

-- One LED hairline across the sheet.
local function rule()
	local r = Instance.new("Frame")
	r.Size = UDim2.new(1, 0, 0, stroke)
	r.BackgroundColor3 = ledColor
	r.BackgroundTransparency = hairAlpha
	r.BorderSizePixel = 0
	r.LayoutOrder = nextOrder()
	r.Parent = sheet
end

row("Eclipse", "춤 DANCE")
rule()

local grid = Instance.new("Frame")
grid.BackgroundTransparency = 1
grid.Size = UDim2.new(1, 0, 0, 0)
grid.AutomaticSize = Enum.AutomaticSize.Y
grid.LayoutOrder = nextOrder()
grid.Parent = sheet
local gridLayout = Instance.new("UIGridLayout")
gridLayout.CellPadding = UDim2.fromOffset(gap, gap)
gridLayout.CellSize = UDim2.new(0.5, -gap // 2, 0, rowH)
gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
gridLayout.Parent = grid

local moveButtons = {}
for i, m in MOVES do
	local b, s = pill(grid, m[2], UDim2.new())
	b.LayoutOrder = i
	moveButtons[m[1]] = { button = b, stroke = s }
end

local randomButton, randomStroke = pill(sheet, "Dance", UDim2.new(1, 0, 0, rowH))
randomButton.LayoutOrder = nextOrder()
local stopButton = pill(sheet, "Stop", UDim2.new(1, 0, 0, rowH))
stopButton.LayoutOrder = nextOrder()

rule()

-- A slider: a tracked-capitals heading with its value (as "1.0×") on the right, then a dim LED rail with a
-- brighter LED fill and a small eclipse knob. Dragging snaps to step within min..max and calls onChange
-- with the new value; the knob is set directly so it follows the pointer.
local function slider(name: string, min: number, max: number, step: number, value: number, onChange: (number) -> ())
	local _, _, valueLabel = row(name, "")

	local track = Instance.new("TextButton")
	track.Text = ""
	track.AutoButtonColor = false
	track.Size = UDim2.new(1, 0, 0, rowH)
	track.BackgroundTransparency = 1
	track.LayoutOrder = nextOrder()
	track.Parent = sheet
	local rail = Instance.new("Frame")
	rail.AnchorPoint = Vector2.new(0, 0.5)
	rail.Position = UDim2.fromScale(0, 0.5)
	rail.Size = UDim2.new(1, 0, 0, stroke)
	rail.BackgroundColor3 = ledColor
	rail.BackgroundTransparency = dimAlpha
	rail.BorderSizePixel = 0
	rail.Parent = track
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = ledColor
	fill.BorderSizePixel = 0
	fill.Parent = rail
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(rowH // 2, rowH // 2)
	knob.BackgroundColor3 = panelColor
	knob.BorderSizePixel = 0
	corner(knob, ROUND)
	local knobRim = hairline(knob)
	knobRim.Transparency = 0
	knob.Parent = rail

	local function show(v: number)
		local fraction = (v - min) / (max - min)
		fill.Size = UDim2.fromScale(fraction, 1)
		knob.Position = UDim2.fromScale(fraction, 0.5)
		valueLabel.Text = string.format("%.1f×", v)
	end

	local dragging = false
	local function dragTo(x: number)
		local fraction = math.clamp((x - rail.AbsolutePosition.X) / math.max(rail.AbsoluteSize.X, 1), 0, 1)
		local v = math.clamp(math.round(fraction * (max - min) / step) * step + min, min, max)
		show(v)
		onChange(v)
	end
	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	track.InputBegan:Connect(function(input)
		if isPointer(input) then
			dragging = true
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isPointer(input) then
			dragging = false
		end
	end)

	show(value)
end

-- State ----------------------------------------------------------------------------------------

local humanoid: Humanoid? = nil
local animator: Animator? = nil
local track_: AnimationTrack? = nil
local playing: string? = nil
local randomOn = false
local randomRound = 0 -- bumped on each random pick, so only the latest pick's timer acts
local rng = Random.new()

-- Active (violet) or resting (LED hairline) look for a pill.
local function pillState(b: TextButton, s: UIStroke, active: boolean, ready: boolean)
	tween(s, { Color = active and accent or ledColor, Transparency = active and 0 or ready and hairAlpha or dimAlpha })
	tween(b, { BackgroundTransparency = active and activeFill or 1, TextTransparency = ready and 0 or dimAlpha })
end

local function refresh()
	local available = 0
	for _, m in MOVES do
		local entry = moveButtons[m[1]]
		local ready = animId(m[1]) ~= 0
		if ready then
			available += 1
		end
		entry.button.Active = ready
		pillState(entry.button, entry.stroke, playing == m[1] and not randomOn, ready)
	end
	local none = available == 0
	randomButton.Active = not none
	pillState(randomButton, randomStroke, randomOn, not none)
	hint.Visible = none and gui.Enabled
	toggle.Active = not none
	toggleKo.TextTransparency = none and dimAlpha or 0
	toggleEn.TextTransparency = none and dimAlpha or 0
	if none then
		panel.Visible = false
	end
	rim.Color = (panel.Visible or playing ~= nil) and accent or ledColor
end

local function showPanel(show: boolean)
	if show then
		panel.GroupTransparency = 1
		panel.Visible = true
		tween(panel, { GroupTransparency = 0 })
	else
		panel.Visible = false
	end
	refresh()
end

-- Stops the playing move only (random mode carries on to its next pick).
local function stopTrack()
	if track_ then
		track_:Stop()
		track_:Destroy()
		track_ = nil
	end
	playing = nil
end

-- Stops dancing altogether, random mode included.
local function stopDance()
	randomOn = false
	stopTrack()
	refresh()
end

local function play(key: string)
	if playing == key then
		stopDance()
		return
	end
	local id = animId(key)
	if id == 0 or not animator or not animator.Parent then
		return
	end
	stopTrack()
	local anim = Instance.new("Animation")
	anim.AnimationId = "rbxassetid://" .. id
	local t = animator:LoadAnimation(anim)
	anim:Destroy()
	t.Looped = true
	t.Priority = Enum.AnimationPriority.Action
	t:Play()
	t:AdjustSpeed(speed)
	track_ = t
	playing = key
	refresh()
end

-- Random mode: play a random uploaded move other than the current one (or keep the current one when it is
-- the only one), then pick again after RandomMin..RandomMax seconds.
local function randomPick()
	local choices = {}
	for _, m in MOVES do
		if animId(m[1]) ~= 0 and m[1] ~= playing then
			table.insert(choices, m[1])
		end
	end
	if #choices > 0 then
		play(choices[rng:NextInteger(1, #choices)])
	end
	randomRound += 1
	local round = randomRound
	task.delay(rng:NextNumber(cfg("RandomMin"), cfg("RandomMax")), function()
		if randomOn and round == randomRound then
			randomPick()
		end
	end)
end

-- The speed slider (it also sets a playing move's speed), then the camera-shake slider (it sets the local
-- player's ClubShakeScale, which ClubShake reads).
slider("Speed", cfg("SliderMin"), cfg("SliderMax"), cfg("SliderStep"), speed, function(v)
	speed = v
	if track_ then
		track_:AdjustSpeed(speed)
	end
end)
slider("Shake", cfg("ShakeSliderMin"), cfg("ShakeSliderMax"), cfg("ShakeSliderStep"),
	player:GetAttribute("ClubShakeScale") or cfg("ShakeSliderDefault"), function(v)
		player:SetAttribute("ClubShakeScale", v)
	end)

-- Input ----------------------------------------------------------------------------------------

for _, m in MOVES do
	moveButtons[m[1]].button.Activated:Connect(function()
		if randomOn then
			-- picking a move ends random mode; picking the move already playing keeps it on
			randomOn = false
			if playing == m[1] then
				refresh()
				return
			end
		end
		play(m[1])
	end)
end
stopButton.Activated:Connect(stopDance)
randomButton.Activated:Connect(function()
	if randomOn then
		stopDance()
	elseif randomButton.Active then
		randomOn = true
		randomPick()
		refresh()
	end
end)
toggle.Activated:Connect(function()
	if toggle.Active then
		showPanel(not panel.Visible)
	end
end)

-- Character ------------------------------------------------------------------------------------

local charConnections = {}
local function bind(character: Model)
	for _, c in charConnections do
		c:Disconnect()
	end
	table.clear(charConnections)
	stopDance()
	humanoid = character:WaitForChild("Humanoid") :: Humanoid
	animator = (humanoid :: Humanoid):WaitForChild("Animator") :: Animator
	table.insert(charConnections, (humanoid :: Humanoid).Jumping:Connect(function(active)
		if active then
			stopDance()
		end
	end))
	table.insert(charConnections, (humanoid :: Humanoid).Died:Connect(stopDance))
end

player.CharacterAdded:Connect(bind)
if player.Character then
	task.spawn(bind, player.Character)
end

-- The rim's breath -----------------------------------------------------------------------------

-- The club signal's owner: the ClubRig script in the Model named Rig (it streams in and out whole). The
-- rim glows like the halo's glow lines: the halo's GlowMin of full at no swell, full at full swell.
local clubRig: Instance? = nil
local function take(d: Instance)
	local m = d.Parent
	if d.Name == "ClubRig" and m and m:IsA("Model") and m.Name == "Rig" then
		clubRig = d
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
building.DescendantAdded:Connect(take)

local breath: RBXScriptConnection? = nil
local function breathe(on: boolean)
	if breath then
		breath:Disconnect()
		breath = nil
	end
	if on then
		breath = RunService.Heartbeat:Connect(function()
			local s = clubRig
			if s and not s:IsDescendantOf(workspace) then
				clubRig, s = nil, nil
			end
			local rig = s and s.Parent
			local glowMin = s and s:GetAttribute("GlowMin")
			local swell = rig and rig:GetAttribute("Swell")
			rim.Transparency = (glowMin and swell) and (1 - glowMin) * (1 - swell) or 0
		end)
	end
end

-- Presence -------------------------------------------------------------------------------------

rescale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end
refresh()

task.spawn(function()
	while true do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local here = root ~= nil and inside((root :: BasePart).Position)
		if here ~= gui.Enabled then
			gui.Enabled = here
			breathe(here)
			if not here then
				panel.Visible = false
				stopDance()
			end
			refresh()
		end
		task.wait(cfg("CheckInterval"))
	end
end)
