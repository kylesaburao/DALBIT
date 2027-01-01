--!strict
-- One client lifetime per streamed tag. Motion only steps near the camera.
-- Screen-space aim disambiguates small adjacent buttons while retaining the
-- house prompt system for keyboard, touch and gamepad activation.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Scope = require("./Scope")
local N = require("./Residence93Names")
local Rules = require("./Residence93Rules")
local Night = require("./Residence93Night")
local Effects = require("./Residence93Effects")
local Swim = require("./Residence93Swim")
local Fabric = require("./Residence93Fabric")
local Stream = require("./Residence93Stream")
local Rest = require("./Residence93Rest")
local Gate = require("./ProximityGate")
local Kit = require("./Kit")

local A, Tag = N.Attr, N.Tag
local SKY = Kit.Atmosphere
local DUSK, DAWN = SKY.Keys[SKY.Night.from].ClockTime, SKY.Keys[SKY.Night.to].ClockTime
local PLAYER = Players.LocalPlayer
local SCAN = Kit.ClientGate.Ambient.ScanInterval
local REACH, RANGE = Kit.Seats.Distance, Kit.Motion.Range
local SCAN_REACH = REACH + Kit.Seats.Reach
local owner = Scope.new()
type Effect = { part: BasePart, awake: boolean?, wake: (boolean) -> (), step: ((number) -> ())? }
local effects: { [Effect]: boolean } = {}
local moving: { [Effect]: boolean } = {}
local buttons: { [ProximityPrompt]: Attachment } = {}
local nearby: { [ProximityPrompt]: Attachment } = {}
local focused: ProximityPrompt? = nil
local lights: { [Instance]: () -> () } = {}
local daylight = Rules.daylight(Lighting:GetSunDirection().Y)
local dark = Night.dark(Lighting.ClockTime, DUSK, DAWN)

local function dimmer(scope: Scope.Scope, inst: Instance)
	local set: (level: number) -> ()
	local full = inst:GetAttribute(A.Full)
	local isNightLight = inst:GetAttribute(A.NightLight) == true
	if inst:IsA("Light") then
		local bulb, base = inst, if type(full) == "number" then full else inst.Brightness
		local original = inst.Brightness
		scope:add(function()
			bulb.Brightness = original
		end)
		set = function(level)
			bulb.Brightness = base * level
		end
	elseif inst:IsA("BasePart") then
		local lens, base = inst, if typeof(full) == "Color3" then full else inst.Color
		local original = inst.Color
		scope:add(function()
			lens.Color = original
		end)
		set = function(level)
			lens.Color = Color3.new(base.R * level, base.G * level, base.B * level)
		end
	else
		warn("Residence93Client: invalid dimmer", inst:GetFullName())
		return
	end
	local current: number? = nil
	local function apply()
		local scene, manual = inst:GetAttribute(A.Scene), inst:GetAttribute(A.Level)
		if type(scene) == "string" then
			local override = if type(manual) == "number" then manual else nil
			local nextLevel = if isNightLight
				then Night.level(scene, override, dark)
				else Rules.level(scene, override, daylight)
			if current ~= nextLevel then
				current = nextLevel
				set(nextLevel)
			end
		end
	end
	scope:add(function()
		lights[inst] = nil
	end)
	scope:add(inst:GetAttributeChangedSignal(A.Scene):Connect(apply))
	scope:add(inst:GetAttributeChangedSignal(A.Level):Connect(apply))
	lights[inst] = apply
	apply()
end

local watch: Effects.Watch = function(scope, part, wake, step)
	local effect: Effect = { part = part, wake = wake, step = step }
	effects[effect] = true
	scope:add(function()
		effects[effect], moving[effect] = nil, nil
	end)
end

local function scan(camera: Camera)
	table.clear(nearby)
	local body = PLAYER.Character
	local root = if body ~= nil then body.PrimaryPart else nil
	if root ~= nil then
		local origin = root.Position
		for prompt, point in buttons do
			if (point.WorldPosition - origin).Magnitude <= SCAN_REACH then
				nearby[prompt] = point
			end
		end
	end
	for effect in effects do
		local distance = (camera.CFrame.Position - effect.part.Position).Magnitude
		local near = Gate.decide(effect.awake == true, distance, RANGE, REACH)
		if effect.awake ~= near then
			effect.awake = near
			effect.wake(near)
			if near and effect.step ~= nil then
				moving[effect] = true
			else
				moving[effect] = nil
			end
		end
	end
end

local function focus(camera: Camera): ProximityPrompt?
	local body = PLAYER.Character
	local root = if body ~= nil then body.PrimaryPart else nil
	if body == nil or root == nil then
		return nil
	end
	local origin = root.Position
	local cursor = if Input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		then Input:GetMouseLocation()
		else camera.ViewportSize / 2
	local best, selected = math.huge, nil :: ProximityPrompt?
	for p, point in nearby do
		local position = point.WorldPosition
		local delta = position - origin
		if p.Enabled and delta.Magnitude <= REACH then
			local pixel, visible = camera:WorldToViewportPoint(position)
			local score = (Vector2.new(pixel.X, pixel.Y) - cursor).Magnitude
			if visible and score < best and Stream.available(point, body, origin, delta) then
				best, selected = score, p
			end
		end
	end
	return selected
end

-- Controls bind hidden. Only the selected control has any reach, even
-- when a scan drops the last nearby point or the character disappears.
local function setFocus(selected: ProximityPrompt?)
	if selected == focused then
		return
	end
	if focused ~= nil then
		focused.MaxActivationDistance = 0
	end
	focused = selected
	if selected ~= nil then
		selected.MaxActivationDistance = REACH
	end
end

Stream.bind(owner, Tag.Fabric, Fabric.bind)
Stream.bind(owner, Tag.Light, dimmer)
Stream.bind(owner, Tag.Glow, dimmer)
Stream.bind(owner, Tag.Water, function(scope, inst)
	if inst:IsA("BasePart") then
		Effects.water(inst, scope, watch)
		Swim.bind(scope, inst)
	end
end)
Stream.bind(owner, Tag.Device, function(scope, inst)
	if inst:IsA("BasePart") then
		Effects.device(inst, scope, watch)
	end
end)
Stream.bind(owner, Tag.Rest, function(scope, inst)
	if inst:IsA("Seat") then
		Rest.bind(scope, inst)
	end
end)
Stream.seating(owner)
Stream.bind(owner, Tag.Prompt, function(scope, inst)
	local point = inst.Parent
	if inst:IsA("ProximityPrompt") and point ~= nil and point:IsA("Attachment") then
		buttons[inst] = point
		inst.MaxActivationDistance = 0
		scope:add(function()
			buttons[inst], nearby[inst] = nil, nil
			if focused == inst then
				focused = nil
			else
				inst.MaxActivationDistance = REACH
			end
		end)
	end
end)

local last = -math.huge
owner:add(RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if camera == nil then
		setFocus(nil)
		return
	end
	local now = os.clock()
	if Gate.due(now, last, SCAN) then
		last = now
		scan(camera)
		local auto = Rules.daylight(Lighting:GetSunDirection().Y)
		local night = Night.dark(Lighting.ClockTime, DUSK, DAWN)
		if auto ~= daylight or night ~= dark then
			daylight, dark = auto, night
			for _, apply in lights do
				apply()
			end
		end
	end
	setFocus(if next(nearby) ~= nil then focus(camera) else nil)
	for effect in moving do
		if effect.step ~= nil then
			effect.step(now)
		end
	end
end))
owner:add(script.Destroying:Connect(function()
	owner:clean()
end))
