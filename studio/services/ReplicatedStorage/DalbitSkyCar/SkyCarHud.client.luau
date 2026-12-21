--!strict
-- Scheduled passenger HUD. Only the destination picker requests focus.
-- Keep a press pending through clock ticks, until a reply, new action or
-- the configured timeout. Only a visible ride owns the prompt keys.
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local Fusion = require("../Packages/Fusion")
local HousePromptRules = require("../DalbitPlayer/HousePromptRules")
local HudProps = require("../DalbitPlayer/HudProps")
local HudViewport = require("../DalbitPlayer/HudViewport")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local SkyCarHudModel = require("./SkyCarHudModel")
local SkyCarHudState = require("./SkyCarHudState")
local SkyCarHudView = require("./SkyCarHudView")
local SkyCarInputKind = require("./SkyCarInputKind")
local peek = Fusion.peek

local SkyCarTravel = require("./SkyCarTravel")
local D = Kit.Display
local WORDS, HUD = Kit.SkyCar.Words, Kit.SkyCar.Hud
local Kind, Verb = SkyCarHudView.Kind, SkyCarHudView.Verb
local ACTION = "DalbitSkyCarHudAction"
local model = SkyCarHudState.model
local life = Scope.new()
local scope: HudProps.Scope = Fusion.scoped(Fusion)

-- the RIDE prompt's keys: a ProximityPrompt's own, read from one never parented
local keys = Instance.new("ProximityPrompt")
local KEYBOARD, GAMEPAD = keys.KeyboardKeyCode, keys.GamepadKeyCode
keys:Destroy()
-- the key cap for the last input: the key on a keyboard, the button on a gamepad, none on touch
local function capOf(inputNow: HousePromptRules.Input): string?
	local text, isKey = HousePromptRules.cap(inputNow, KEYBOARD.Name, GAMEPAD.Name, Kit.Player.PromptTapWord)
	return if isKey then text else nil
end

local NONE = SkyCarHudView.show(nil, nil, nil, WORDS, HUD.Words, HUD.Clock)

local show = scope:Value(NONE)
local origin = scope:Value("")
local progress = scope:Value(0)
local live = false
local firstCap: string? = capOf(SkyCarInputKind.of(UserInputService:GetLastInputType()))
local cap = scope:Value(firstCap)
local pending = scope:Value(nil :: number?)

-- ---------------------------------------------------------------- the presses

local appeared = 0 -- os.clock() the current action appeared
local actionId = "" -- the current action: a new one restarts ConfirmGuard
local pendingTurn = 0 -- the latest press; an older press's PendingMax ends nothing

local function send(a: SkyCarHudView.Act)
	if a.verb == Verb.Go then
		SkyCarHudModel.go(model)
	elseif a.verb == Verb.Skip then
		SkyCarHudModel.skip(model)
	elseif a.verb == Verb.Ride then
		SkyCarHudModel.ride(model)
	elseif a.key ~= nil then
		SkyCarHudModel.choose(model, a.key)
	end
end

-- the action at `i` pressed: ignored within ConfirmGuard of its appearing (by design, no warning) or while one waits
local function press(i: number)
	local a = peek(show).acts[i]
	if not live or a == nil or a.notice ~= nil or peek(pending) ~= nil or os.clock() - appeared < D.ConfirmGuard then
		return
	end
	pendingTurn += 1
	local turn = pendingTurn
	pending:set(i)
	task.delay(HUD.PendingMax, function()
		if pendingTurn == turn then
			pending:set(nil)
		end
	end)
	send(a)
end

local slot = SkyCarTravel.new(scope, {
	show = show,
	cap = cap,
	pending = pending,
	origin = origin,
	progress = progress,
	press = press,
	back = function()
		SkyCarHudModel.closePick(model)
	end,
})
local function onKey(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if UserInputService:GetFocusedTextBox() ~= nil then
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin then
		press(1)
	end
	return Enum.ContextActionResult.Sink
end

local bound = false
local function bind(on: boolean)
	if on == bound then
		return
	end
	bound = on
	if on then
		local high = Enum.ContextActionPriority.High.Value
		ContextActionService:BindActionAtPriority(ACTION, onKey, false, high, KEYBOARD, GAMEPAD)
	else
		ContextActionService:UnbindAction(ACTION)
	end
end
life:add(function()
	bind(false)
end)
-- the result's hold: SkipFailHold after it came, the model clears it (unless a newer one came)
local heldResult: SkyCarHudModel.Press? = nil
local resultTurn = 0
local function holdResult()
	local result = model.result
	if result == heldResult then
		return
	end
	heldResult = result
	resultTurn += 1
	local turn = resultTurn
	if result ~= nil then
		task.delay(HUD.SkipFailHold, function()
			if resultTurn == turn then
				SkyCarHudModel.clearResult(model)
			end
		end)
	end
end

local function onModel()
	local s = SkyCarHudView.show(model.view, model.pick, model.result, WORDS, HUD.Words, HUD.Clock)
	local first = s.acts[1]
	local id = s.kind .. (if first ~= nil then first.verb .. first.text else "")
	if id ~= actionId or (model.result ~= nil and model.result ~= heldResult) then
		pendingTurn += 1
		pending:set(nil)
	end
	if id ~= actionId then
		actionId = id
		appeared = os.clock()
	end
	holdResult()
	live = s.kind ~= Kind.None
	origin:set(model.origin)
	progress:set(model.progress)
	show:set(s)
	bind(s.kind == Kind.Ride and peek(slot.visible))
end
scope:Observer(slot.visible):onChange(function()
	bind(peek(slot.visible) and peek(show).kind == Kind.Ride)
end)
local connection = SkyCarHudModel.onChanged(model, onModel)
life:add(function()
	connection:Disconnect()
end)
local function updateCap()
	cap:set(capOf(SkyCarInputKind.of(UserInputService:GetLastInputType())))
end
life:add(UserInputService.LastInputTypeChanged:Connect(updateCap))
for _, watch in HudViewport.watch(updateCap) do
	life:add(watch)
end
onModel()
life:add(script.Destroying:Connect(function()
	pendingTurn += 1
	resultTurn += 1
	life:clean()
	Fusion.doCleanup(scope)
end))
