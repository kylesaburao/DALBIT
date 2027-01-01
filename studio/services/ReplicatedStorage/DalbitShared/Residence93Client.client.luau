--!strict
-- One client lifetime per streamed tag. Motion only steps near the camera.
-- Screen-space aim disambiguates small adjacent buttons while retaining the
-- house prompt system for keyboard, touch and gamepad activation.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Scope = require("./Scope")
local N = require("./Residence93Names")
local Rules = require("./Residence93Rules")
local Effects = require("./Residence93Effects")
local Rest = require("./Residence93Rest")
local Gate = require("./ProximityGate")
local Kit = require("./Kit")

local A, Tag = N.Attr, N.Tag
local PLAYER = Players.LocalPlayer
local SCAN = Kit.ClientGate.Ambient.ScanInterval
local REACH, RANGE = Kit.Seats.Distance, Kit.Motion.Range
local owner = Scope.new()
type Bind = (scope: Scope.Scope, inst: Instance) -> ()
type Effect = { part: BasePart, awake: boolean?, wake: (boolean) -> (), step: ((number) -> ())? }
local effects: { [Effect]: boolean } = {}
local moving: { [Effect]: boolean } = {}
local buttons: { [ProximityPrompt]: Attachment } = {}
local nearby: { [ProximityPrompt]: Attachment } = {}
local lights: { [Instance]: () -> () } = {}
local daylight = Rules.daylight(Lighting:GetSunDirection().Y)

local function active(inst: Instance): boolean
	local world = workspace:FindFirstChild(Kit.WorldRoots.Dalbit)
	local home = if world ~= nil then world:FindFirstChild(Kit.Residence.Root) else nil
	return home ~= nil and inst:IsDescendantOf(home)
end

local function stream(tag: string, bind: Bind)
	local live: { [Instance]: () -> () } = {}
	local function add(inst: Instance)
		if live[inst] == nil and active(inst) then
			local scope = Scope.new()
			live[inst] = function()
				scope:clean()
			end
			bind(scope, inst)
		end
	end
	local function remove(inst: Instance)
		local clean = live[inst]
		if clean ~= nil then
			live[inst] = nil
			clean()
		end
	end
	owner:add(function()
		for inst in live do
			remove(inst)
		end
	end)
	owner:add(CollectionService:GetInstanceRemovedSignal(tag):Connect(remove))
	owner:add(CollectionService:GetInstanceAddedSignal(tag):Connect(add))
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
end

local function dimmer(scope: Scope.Scope, inst: Instance)
	local set: (level: number) -> ()
	local full = inst:GetAttribute(A.Full)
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
			local nextLevel = Rules.level(scene, if type(manual) == "number" then manual else nil, daylight)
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

-- A streamed grip can arrive ahead of its target. Only controls with
-- local circuits are operable without a loaded target.
local function available(point: Attachment): boolean
	local button = point.Parent
	if button == nil or not active(button) then
		return false
	end
	local kind = button:GetAttribute(A.Kind)
	if type(kind) == "string" and Rules.Kinds.control[kind] ~= nil then
		return true
	end
	local ref = button:FindFirstChild(N.Ref.Target)
	local target = if ref ~= nil and ref:IsA("ObjectValue") then ref.Value else nil
	return target ~= nil and active(target)
end

local function scan(camera: Camera)
	table.clear(nearby)
	local body = PLAYER.Character
	local root = if body ~= nil then body.PrimaryPart else nil
	if root ~= nil then
		for prompt, point in buttons do
			if (point.WorldPosition - root.Position).Magnitude <= REACH + Kit.Seats.Reach then
				nearby[prompt] = point
			else
				prompt.MaxActivationDistance = 0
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

local function focus(camera: Camera)
	local body = PLAYER.Character
	local root = if body ~= nil then body.PrimaryPart else nil
	if root == nil then
		return
	end
	local cursor = if Input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		then Input:GetMouseLocation()
		else camera.ViewportSize / 2
	local best, selected = math.huge, nil :: ProximityPrompt?
	for p, point in nearby do
		local delta = point.WorldPosition - root.Position
		if p.Enabled and delta.Magnitude <= REACH and available(point) then
			local pixel, visible = camera:WorldToViewportPoint(point.WorldPosition)
			local score = (Vector2.new(pixel.X, pixel.Y) - cursor).Magnitude
			if visible and score < best then
				best, selected = score, p
			end
		end
	end
	for p in nearby do
		local distance = if p == selected then REACH else 0
		if p.MaxActivationDistance ~= distance then
			p.MaxActivationDistance = distance
		end
	end
end

stream(Tag.Light, dimmer)
stream(Tag.Glow, dimmer)
stream(Tag.Water, function(scope, inst)
	if inst:IsA("BasePart") then
		Effects.water(inst, scope, watch)
	end
end)
stream(Tag.Device, function(scope, inst)
	if inst:IsA("BasePart") then
		Effects.device(inst, scope, watch)
	end
end)
stream(Tag.Rest, function(scope, inst)
	if inst:IsA("Seat") then
		Rest.bind(scope, inst)
	end
end)
stream(Tag.Choice, function(scope, inst)
	if inst:IsA("ProximityPrompt") then
		local function refresh()
			inst.MaxActivationDistance = if inst:GetAttribute(A.Occupant) == PLAYER.UserId then REACH else 0
		end
		scope:add(inst:GetAttributeChangedSignal(A.Occupant):Connect(refresh))
		refresh()
	end
end)
stream(Tag.Prompt, function(scope, inst)
	local point = inst.Parent
	if inst:IsA("ProximityPrompt") and point ~= nil and point:IsA("Attachment") then
		buttons[inst] = point
		inst.MaxActivationDistance = 0
		scope:add(function()
			buttons[inst], nearby[inst] = nil, nil
			inst.MaxActivationDistance = REACH
		end)
	end
end)

local last = -math.huge
owner:add(RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local now = os.clock()
	if Gate.due(now, last, SCAN) then
		last = now
		scan(camera)
		local auto = Rules.daylight(Lighting:GetSunDirection().Y)
		if auto ~= daylight then
			daylight = auto
			for _, apply in lights do
				apply()
			end
		end
	end
	if next(nearby) ~= nil then
		focus(camera)
	end
	for effect in moving do
		if effect.step ~= nil then
			effect.step(now)
		end
	end
end))
owner:add(script.Destroying:Connect(function()
	owner:clean()
end))
