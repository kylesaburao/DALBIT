--!strict
-- WorkTools: the work tools on this client (brief 61 item 88; mech-design.md section 2 "The use press", "Targets",
-- "A wrong tool", "Holds are held uses", and section 5). The wiring of its parts: WorkToolsRules (what a press does, pure),
-- WorkToolsAim (the pick boxes and the pick), WorkToolsPress (what a press sends, the held use) and WorkToolsMark (the
-- outline and the hover word). Live while a work Tool is out: a Tool on the character with WorkGearNames.Attr.Gear
-- true, its key Attr.Tool.
--   The State: the job's offers and this player's PASS (WorkView's pass), read again on each State; a box's key takes
-- what WorkToolsRules.resolve gives it.
--   The aim, on RenderStepped while a work Tool is out and no longer: mouse, the cursor's ray (over UI, none); touch,
-- the target last tapped, no assist; gamepad, the screen centre's ray with the assist, and a flick of the right stick
-- from rest (past WorkGearConfig.Aim.StickStep) steps the aim to the next live target along the screen's row (the
-- stick also turns the camera; the stepped target holds until it leaves reach or the centre's own pick moves while the
-- stick rests). Reach: WorkConfig.Client.StationReach from the character's root (WorkToolsRules.rootOf, read again as
-- each child arrives until there is one).
--   The use press, through InputGate (photo mode or a click UI took sends nothing): a left click at its point; on touch
-- a held step begins with the touch on its target and a tap's press goes on TouchTap, so a camera drag sends nothing;
-- the gamepad's Kit.Food.Tools.Hotbar.Gamepad.Use on the aimed target. The end of the input ends a held use.
--   The hover word: the offer's word (WorkView's offerWord), a plate's or ticket's dish, or the bell's CALL.
--   WorkTools.get() -> Tools        made once, on the first call, for the client's life (WorkToolsStart calls it)
--   tools.Aimed.changed             RBXScriptSignal fired with (key: string?) when the aimed target's key changes
--   tools.Aimed.get() -> string?    the aimed target's key (WorkGearRules.targetKey), nil when none
--   tools.Holding.changed           RBXScriptSignal fired with (key: string?, startedAt: number?) as a held use begins
--                                   (its target's key, os.clock() at the begin) and ends (nil, nil)
--   tools.Holding.get() -> (string?, number?)   the held use's key and begin, or nil, nil
-- Types: Aimed, Holding, Tools. ModuleScript at ReplicatedStorage.DalbitPlayer.WorkTools. Mirror of
-- studio/player/client/WorkTools.luau.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local InputGate = require("../DalbitFood/InputGate")
local JobRules = require("../DalbitWork/JobRules")
local Kit = require("../DalbitShared/Kit")
local LineRules = require("../DalbitLine/LineRules")
local SayOnce = require("../DalbitShared/SayOnce")
local Scope = require("../DalbitShared/Scope")
local WorkGearConfig = require("../DalbitWork/WorkGearConfig")
local WorkGearNames = require("../DalbitWork/WorkGearNames")
local WorkGearRules = require("../DalbitWork/WorkGearRules")
local WorkNames = require("../DalbitWork/WorkNames")
local PlayerNames = require("./PlayerNames")
local WorkClientNames = require("./WorkClientNames")
local WorkState = require("./WorkState")
local WorkToolsAim = require("./WorkToolsAim")
local WorkToolsMark = require("./WorkToolsMark")
local WorkToolsPress = require("./WorkToolsPress")
local WorkToolsRules = require("./WorkToolsRules")
local WorkView = require("./WorkView")

local WorkTools = {}

export type Aimed = { changed: RBXScriptSignal, get: () -> string? }
export type Holding = WorkToolsPress.Holding
export type Tools = { Aimed: Aimed, Holding: Holding }

type Live = {
	player: Player,
	state: WorkState.State,
	rules: WorkToolsRules.Rules,
	aim: WorkToolsAim.Aim,
	press: WorkToolsPress.Press,
	mark: WorkToolsMark.Mark,
	aimedEvent: BindableEvent,
	say: SayOnce.Say,
	use: Enum.KeyCode?,
	offers: { WorkToolsRules.Offer },
	pass: WorkToolsRules.PassLite?,
	plateWords: { [number]: string },
	ticketWords: { [number]: string? },
	heldTool: string?,
	root: BasePart?,
	mode: string,
	overUi: boolean,
	aimState: WorkToolsRules.AimState,
	override: string?,
	overrideBase: string?,
	lastBase: string?,
	stickRest: boolean,
	toolScope: Scope.Scope,
	charScope: Scope.Scope,
}

local MODULE = WorkClientNames.Warn .. "WorkTools: "
local CLASS = table.freeze({ Tool = "Tool", Humanoid = "Humanoid", BasePart = "BasePart" })
local ROBLOX = PlayerNames.Roblox
local MODE = table.freeze({ Mouse = "Mouse", Touch = "Touch", Gamepad = "Gamepad" })
local ATTR, TARGET, REQUEST = WorkGearNames.Attr, WorkGearNames.Target, WorkNames.Request
local KIND = WorkToolsRules.Kind
local HALF = 0.5 -- the viewport's centre, as a share of its size

local made: Tools? = nil

local function modeOf(t: Enum.UserInputType): string?
	if t == Enum.UserInputType.Touch then
		return MODE.Touch
	elseif t.Name:find(MODE.Gamepad) == 1 then
		return MODE.Gamepad
	elseif t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.MouseButton1 then
		return MODE.Mouse
	elseif t == Enum.UserInputType.Keyboard then
		return MODE.Mouse
	end
	return nil
end

-- ---------------------------------------------------------------- the State

-- an offer as the use press reads it: an offer with no target keeps its prompt and is never aimed at
local function offerOf(o: WorkView.OfferRaw): WorkToolsRules.Offer
	return { id = o.id, verb = o.verb, step = o.step, at = o.at, hold = o.hold, tool = o.tool, target = o.target }
end

local function pickedPart(l: Live): BasePart?
	local picked = l.press.two.picked
	return if picked ~= nil then l.aim.partOf(WorkGearRules.targetKey(TARGET.Plate, tostring(picked))) else nil
end

local function readPass(l: Live, raw: { [any]: any }?)
	local p = l.state.rules.pass(raw, l.press.two.picked, l.state.dishes)
	table.clear(l.plateWords)
	table.clear(l.ticketWords)
	l.pass = nil
	if p == nil then
		return
	end
	local lite: WorkToolsRules.PassLite = { plates = {}, tickets = {} }
	for _, plate in p.plates do
		table.insert(lite.plates, { id = plate.id })
		l.plateWords[plate.id] = plate.word
	end
	for _, ticket in p.tickets do
		table.insert(lite.tickets, { id = ticket.id })
		l.ticketWords[ticket.id] = ticket.word
	end
	l.pass = lite
end

local function readState(l: Live)
	local v = l.state.view()
	local job = if v ~= nil and v.shift ~= nil then v.job else nil
	table.clear(l.offers)
	if job ~= nil then
		for _, o in job.offers do
			table.insert(l.offers, offerOf(o))
		end
	end
	readPass(l, if job ~= nil then job.pass else nil)
	l.rules.prune(l.press.two, l.pass)
	l.aim.refresh()
	l.mark.picked(pickedPart(l))
end

-- ---------------------------------------------------------------- the aim

local function wordOf(l: Live, r: WorkToolsRules.Resolved?): string?
	if r == nil then
		return nil
	end
	local offer, id = r.offer, r.id
	if offer ~= nil then
		return l.state.rules.offerWord(offer)
	elseif r.kind == KIND.Bell then
		return l.state.T.Call
	elseif id == nil then
		return nil
	end
	return if r.kind == KIND.Plate then l.plateWords[id] else l.ticketWords[id]
end

local function setAimed(l: Live, key: string?)
	local resolved = l.aim.resolvedOf(key)
	local repaint, changed = WorkToolsRules.updateAim(l.aimState, key, resolved)
	if repaint then
		l.mark.aim(if key ~= nil then l.aim.partOf(key) else nil, wordOf(l, resolved))
	end
	if changed then
		l.aimedEvent:Fire(key)
	end
end

local function aimGamepad(l: Live): string?
	local camera = workspace.CurrentCamera
	if camera == nil then
		return nil
	end
	local size = camera.ViewportSize
	l.lastBase = l.aim.pickAt(size.X * HALF, size.Y * HALF, true, l.root)
	local o = l.override
	if o ~= nil and (not l.aim.inReach(o, l.root) or (l.stickRest and l.lastBase ~= l.overrideBase)) then
		l.override, o = nil, nil
	end
	return if o ~= nil then o else l.lastBase
end

local function aimNow(l: Live): string?
	if InputGate.photo(l.player:GetAttribute(Kit.PhotoMode.Attribute)) then
		return nil
	elseif l.mode == MODE.Touch then
		local k = l.aimState.aimedKey
		return if k ~= nil and l.aim.resolvedOf(k) ~= nil then k else nil
	elseif l.mode == MODE.Gamepad then
		return aimGamepad(l)
	elseif l.overUi then
		return nil
	end
	local at = UserInputService:GetMouseLocation()
	return l.aim.pickAt(at.X, at.Y, false, l.root)
end

local function onStick(l: Live, input: InputObject)
	local wasRest = l.stickRest
	local dir, rest = l.rules.flick(l.stickRest, input.Position.X, input.Position.Y, WorkGearConfig.Aim.StickStep)
	l.stickRest = rest
	if rest and not wasRest then
		l.overrideBase = l.lastBase
	end
	local camera = workspace.CurrentCamera
	if dir ~= 0 and camera ~= nil then
		l.override = l.rules.step(l.aim.row(camera, l.root), l.aimState.aimedKey, dir)
		l.overrideBase = l.lastBase
	end
end

-- ---------------------------------------------------------------- input

local function reaches(l: Live, processed: boolean): boolean
	return l.heldTool ~= nil and InputGate.reaches(processed, l.player:GetAttribute(Kit.PhotoMode.Attribute))
end

-- the target under an input's position. InputObject.Position and TouchTap positions are screen points, without the GUI
-- inset (the top bar) that pickAt's viewport points count (as GetMouseLocation's do), so the inset is added once, here.
local function pickAtInput(l: Live, position: Vector2 | Vector3): string?
	local inset = GuiService:GetGuiInset()
	return l.aim.pickAt(position.X + inset.X, position.Y + inset.Y, false, l.root)
end

local function pressKey(l: Live, key: string?, input: WorkToolsPress.Input)
	l.press.press(key, l.aim.resolvedOf(key), l.heldTool, input)
end

-- the input a held use ends on (WorkToolsRules.holdBy): a touch's own InputObject, else its key
local function holdBy(input: InputObject): WorkToolsPress.Input
	return WorkToolsRules.holdBy(input, input.UserInputType, input.KeyCode, Enum.UserInputType.Touch, Enum.KeyCode.None)
end

local function onBegan(l: Live, input: InputObject, processed: boolean)
	if not reaches(l, processed) then
		return -- no tool out, a UI or photo mode has it
	end
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 then
		pressKey(l, pickAtInput(l, input.Position), holdBy(input))
	elseif t == Enum.UserInputType.Touch then
		-- a held step begins with the touch on its target; a tap's press waits for TouchTap
		local key = pickAtInput(l, input.Position)
		local r = l.aim.resolvedOf(key)
		if r ~= nil and r.held then
			setAimed(l, key)
			pressKey(l, key, holdBy(input))
		end
	elseif l.use ~= nil and input.KeyCode == l.use then
		pressKey(l, l.aimState.aimedKey, holdBy(input))
	end
end

local function onTap(l: Live, positions: { Vector2 }, processed: boolean)
	local at: Vector2? = positions[1]
	if at == nil or not reaches(l, processed) then
		return
	end
	local key = pickAtInput(l, at)
	setAimed(l, key)
	local r = l.aim.resolvedOf(key)
	if r ~= nil and not r.held then
		pressKey(l, key, Enum.UserInputType.Touch)
	end
end

local function wireInput(l: Live, scope: Scope.Scope)
	scope:add(UserInputService.LastInputTypeChanged:Connect(function(t: Enum.UserInputType)
		l.mode = modeOf(t) or l.mode
	end))
	scope:add(UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			l.overUi = processed
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 and l.heldTool ~= nil then
			onStick(l, input)
		end
	end))
	scope:add(UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		onBegan(l, input, processed)
	end))
	scope:add(UserInputService.InputEnded:Connect(function(input: InputObject)
		l.press.release(holdBy(input))
	end))
	scope:add(UserInputService.TouchTap:Connect(function(positions: { Vector2 }, processed: boolean)
		onTap(l, positions, processed)
	end))
end

-- ---------------------------------------------------------------- the tool out and the character

local function stow(l: Live)
	l.toolScope:clean()
	l.press.stop()
	l.heldTool, l.override = nil, nil
	setAimed(l, nil)
end

local function equip(l: Live, tool: Tool)
	stow(l)
	local key = tool:GetAttribute(ATTR.Tool)
	if type(key) ~= "string" then
		l.say(tool.Name, MODULE .. "work Tool " .. tool.Name .. " has no " .. ATTR.Tool .. " key: it presses nothing")
		return
	end
	l.heldTool = key
	l.toolScope:add(RunService.RenderStepped:Connect(function()
		setAimed(l, aimNow(l))
	end))
	l.toolScope:add(tool.AncestryChanged:Connect(function()
		if tool.Parent ~= l.player.Character then
			stow(l)
		end
	end))
end

local function isWork(inst: Instance): boolean
	return inst:IsA(CLASS.Tool) and inst:GetAttribute(ATTR.Gear) == true
end

-- the character's root, read again as each child arrives (WorkToolsRules.rootOf), so the Humanoid and its root part
-- may come in either order
local function readRoot(l: Live, character: Model)
	local humanoid = character:FindFirstChildOfClass(CLASS.Humanoid) :: Humanoid?
	local named = character:FindFirstChild(ROBLOX.HumanoidRootPart)
	l.root = WorkToolsRules.rootOf(
		if humanoid ~= nil then humanoid.RootPart else nil,
		if named ~= nil and named:IsA(CLASS.BasePart) then named :: BasePart else nil
	)
end

local function onCharacter(l: Live, character: Model)
	l.charScope:clean()
	stow(l)
	readRoot(l, character)
	l.charScope:add(character.ChildAdded:Connect(function(c: Instance)
		if isWork(c) then
			equip(l, c :: Tool)
		elseif l.root == nil then
			readRoot(l, character)
		end
	end))
	for _, c in character:GetChildren() do
		if isWork(c) then
			equip(l, c :: Tool)
		end
	end
end

local function wireCharacter(l: Live, scope: Scope.Scope)
	scope:add(l.player.CharacterAdded:Connect(function(character: Model)
		onCharacter(l, character)
	end))
	scope:add(l.player.CharacterRemoving:Connect(function()
		l.charScope:clean()
		stow(l)
		l.root = nil
	end))
	local character = l.player.Character
	if character ~= nil then
		onCharacter(l, character)
	end
end

-- ---------------------------------------------------------------- made once

local function newRules(): WorkToolsRules.Rules
	local offerFor: (offers: { WorkToolsRules.Offer }, key: string) -> WorkToolsRules.Offer? = WorkGearRules.offerFor
	return WorkToolsRules.new({
		gear = {
			parseTarget = WorkGearRules.parseTarget,
			offerFor = offerFor,
			toolOk = WorkGearRules.toolOk,
			toolFor = WorkGearRules.toolFor,
		},
		target = TARGET,
		request = REQUEST,
		match = JobRules.match,
		held = function(step: string): boolean
			return LineRules.holdOf(step) ~= nil
		end,
		big = { TARGET.Table, TARGET.LiftRack },
	})
end

local function make(): Tools
	local player = Players.LocalPlayer
	local state = WorkState.get()
	local scope = Scope.new()
	local rules = newRules()
	local mark = WorkToolsMark.new(scope, player:WaitForChild(PlayerNames.Roblox.PlayerGui), state.T.Flash)
	-- the live record, set once its parts exist; a box found before then resolves to nothing until readState
	local live: Live? = nil
	local aim = WorkToolsAim.new(scope, {
		reach = state.T.StationReach,
		tolerance = WorkGearConfig.Aim.Tolerance,
		resolve = function(key: string): WorkToolsRules.Resolved?
			local now = live
			return if now ~= nil then rules.resolve(key, now.offers, now.pass) else nil
		end,
		centre = rules.centre,
	})
	local press = WorkToolsPress.new(scope, {
		rules = rules,
		send = state.send,
		holdSeconds = function(offer: WorkToolsRules.Offer): number
			return state.rules.offerHold(offer)
		end,
		blink = function(plateKey: string, ticketKey: string)
			mark.blink(aim.partOf(plateKey), aim.partOf(ticketKey))
		end,
		changed = function()
			local now = live
			if now ~= nil then
				mark.picked(pickedPart(now))
			end
		end,
	})
	local use = Enum.KeyCode:FromName(Kit.Food.Tools.Hotbar.Gamepad.Use)
	if use == nil then
		warn(MODULE .. "no Enum.KeyCode for Kit.Food.Tools.Hotbar.Gamepad.Use: the gamepad's use press does nothing")
	end
	local toolScope, charScope = Scope.new(), Scope.new()
	scope:add(function()
		toolScope:clean()
		charScope:clean()
	end)
	local l: Live = {
		player = player,
		state = state,
		rules = rules,
		aim = aim,
		press = press,
		mark = mark,
		aimedEvent = scope:add(Instance.new("BindableEvent")),
		say = SayOnce.new(warn),
		use = use,
		offers = {},
		pass = nil,
		plateWords = {},
		ticketWords = {},
		heldTool = nil,
		root = nil,
		mode = modeOf(UserInputService:GetLastInputType()) or MODE.Mouse,
		overUi = false,
		aimState = {},
		override = nil,
		overrideBase = nil,
		lastBase = nil,
		stickRest = true,
		toolScope = toolScope,
		charScope = charScope,
	}
	live = l
	wireInput(l, scope)
	wireCharacter(l, scope)
	scope:add(state.changed:Connect(function()
		readState(l)
	end))
	readState(l)
	return {
		Aimed = {
			changed = l.aimedEvent.Event,
			get = function(): string?
				return l.aimState.aimedKey
			end,
		},
		Holding = press.Holding,
	}
end

function WorkTools.get(): Tools
	local tools = made
	if tools == nil then
		tools = make()
		made = tools
	end
	return tools :: Tools
end

return table.freeze(WorkTools)
