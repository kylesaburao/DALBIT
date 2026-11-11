--!strict
-- WorkTools: the work tools on this client (brief 61 item 88; mech-design.md section 2 "The use press", "Targets",
-- "A wrong tool", "Holds are held uses", and section 5). Thin glue over WorkToolsRules (what a press does), WorkGearRules
-- (the aim's pick) and WorkToolsWord (the hover word). Live while a work Tool is out: a Tool on the character with
-- WorkGearNames.Attr.Gear true, its key Attr.Tool.
--   The aim: the pick boxes under workspace[WorkGearNames.Folder] (BaseParts with Attr.TargetKind and Attr.TargetId),
-- each read through WorkToolsRules.resolve against the State's offers (WorkGearRules.offerFor) and PASS; only those
-- with a current use are candidates, centred on the box (or on the offer's point for a Table or the LiftRack). Mouse:
-- the cursor's ray (over UI, none). Touch: the tapped target, no assist. Gamepad: the screen centre's ray with the
-- assist (WorkGearConfig.Aim.Tolerance), and a flick of the right stick from rest (past Kit.PhotoMode.PadDeadzone)
-- steps the aim to the next live target along the screen's row (the stick also turns the camera; the stepped target
-- holds until it leaves reach or the centre's own pick moves while the stick rests). Reach: WorkConfig.Client
-- .StationReach from the character. The pick runs on RenderStepped while a work Tool is out, and no longer.
--   The use press (left click, a tap on the world, the gamepad's Kit.Food.Tools.Hotbar.Gamepad.Use), through InputGate
-- (photo mode or a click UI took sends nothing): a wrong tool plays Kit.Food.Hand.Sounds.Spot locally and sends
-- nothing; else WorkState.send's existing requests: Do (verb, id); a held step's Hold at the begin and one Do at the
-- release, the cap (WorkView's offerHold) or the Tool going away, whichever is first (WorkHoldPress); CLOTH on a plate
-- picks it (kept outlined), then CLOTH on a ticket sends Match (plate, ticket), a wrong one blinking both outlines for
-- WorkConfig.Client.Flash; any tool on the bell sends Call for the last right MATCH's ticket. On touch a held step
-- begins with the touch on its target and a tap's press goes on TouchTap, so a camera drag sends nothing.
--   The outline: one HandOutline (Kit.Food.Hand's brass at HandGlow's levels), its pick Highlight on the aimed target
-- and its top Highlight on the picked plate or a blink's second target, so at most two are enabled. A Highlight goes on
-- the pick box's parent when that is a Model (the prop), else on the box.
--   The hover word (WorkToolsWord): the offer's word (WorkView's offerWord), a plate's or ticket's dish, or the bell's
-- CALL, over the aimed target; on touch over the target just tapped.
--   WorkTools.get() -> Tools        made once, on the first call, for the client's life (WorkToolsStart calls it)
--   tools.Aimed.changed             RBXScriptSignal fired with (key: string?) when the aimed target's key changes
--   tools.Aimed.get() -> string?    the aimed target's key (WorkGearRules.targetKey), nil when none
-- Types: Aimed, Tools. ModuleScript at ReplicatedStorage.DalbitPlayer.WorkTools. Mirror of
-- studio/player/client/WorkTools.luau.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local HandOutline = require("../DalbitFood/HandOutline")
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
local WorkHoldPress = require("./WorkHoldPress")
local WorkState = require("./WorkState")
local WorkToolsRules = require("./WorkToolsRules")
local WorkToolsWord = require("./WorkToolsWord")
local WorkView = require("./WorkView")

local WorkTools = {}

export type Aimed = { changed: RBXScriptSignal, get: () -> string? }
export type Tools = { Aimed: Aimed }

type Box = { key: string?, resolved: WorkToolsRules.Resolved?, centre: { number }, conns: { RBXScriptConnection } }
type Hold = { verb: string, id: string, input: Enum.UserInputType | Enum.KeyCode }

local MODULE = WorkClientNames.Warn .. "WorkTools: "
local CLASS = table.freeze({ Tool = "Tool", BasePart = "BasePart", Model = "Model", Humanoid = "Humanoid" })
local MODE = table.freeze({ Mouse = "Mouse", Touch = "Touch", Gamepad = "Gamepad" })
local ATTR, TARGET, REQUEST = WorkGearNames.Attr, WorkGearNames.Target, WorkNames.Request
local ACT, KIND = WorkToolsRules.Act, WorkToolsRules.Kind
local H = Kit.Food.Hand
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

local function make(): Tools
	local player = Players.LocalPlayer
	local state = WorkState.get()
	local T, view = state.T, state.rules
	local say = SayOnce.new(warn)
	local scope = Scope.new()
	local offerFor: (offers: { WorkToolsRules.Offer }, key: string) -> WorkToolsRules.Offer? = WorkGearRules.offerFor
	local rules = WorkToolsRules.new({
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
	local outline = HandOutline.new(H)
	scope:add(function()
		outline:destroy()
	end)
	local word = WorkToolsWord.new(player:WaitForChild(PlayerNames.Roblox.PlayerGui), Kit.Display, scope)
	local aimedEvent = scope:add(Instance.new("BindableEvent"))
	local USE = Enum.KeyCode:FromName(Kit.Food.Tools.Hotbar.Gamepad.Use)
	if USE == nil then
		warn(MODULE .. "no Enum.KeyCode for Kit.Food.Tools.Hotbar.Gamepad.Use: the gamepad's use press does nothing")
	end

	-- ------------------------------------------------------------ the State: offers and the PASS
	local offers: { WorkToolsRules.Offer } = {}
	local pass: WorkToolsRules.PassLite? = nil
	local plateWords: { [number]: string } = {}
	local ticketWords: { [number]: string? } = {}
	local two = rules.twoStep()
	local boxes: { [BasePart]: Box } = {}
	local partByKey: { [string]: BasePart? } = {}

	local function resolveAll()
		table.clear(partByKey)
		for part, box in boxes do
			local key = box.key
			box.resolved = if key ~= nil then rules.resolve(key, offers, pass) else nil
			if key ~= nil and box.resolved ~= nil and partByKey[key] == nil then
				partByKey[key] = part
			end
		end
	end

	-- an offer as the use press reads it. WorkView.OfferRaw carries no tool or target yet (WorkView's offersOf keeps
	-- id, verb, step, at and hold), so every offer reads as target-less and keeps its prompt until it does
	local function offerOf(o: WorkView.OfferRaw): WorkToolsRules.Offer
		return { id = o.id, verb = o.verb, step = o.step, at = o.at, hold = o.hold, tool = nil, target = nil }
	end

	local function readState()
		local v = state.view()
		local job = if v ~= nil and v.shift ~= nil then v.job else nil
		table.clear(offers)
		if job ~= nil then
			for _, o in job.offers do
				table.insert(offers, offerOf(o))
			end
		end
		local p = if job ~= nil then view.pass(job.pass, two.picked, state.dishes) else nil
		table.clear(plateWords)
		table.clear(ticketWords)
		pass = nil
		if p ~= nil then
			local lite: WorkToolsRules.PassLite = { plates = {}, tickets = {} }
			for _, plate in p.plates do
				table.insert(lite.plates, { id = plate.id })
				plateWords[plate.id] = plate.word
			end
			for _, ticket in p.tickets do
				table.insert(lite.tickets, { id = ticket.id })
				ticketWords[ticket.id] = ticket.word
			end
			pass = lite
		end
		rules.prune(two, pass)
		resolveAll()
	end

	-- ------------------------------------------------------------ the pick boxes
	local function readKey(part: BasePart, box: Box)
		local kind, id = part:GetAttribute(ATTR.TargetKind), part:GetAttribute(ATTR.TargetId)
		if type(kind) ~= "string" then
			box.key = nil
		else
			box.key = WorkGearRules.targetKey(kind, if type(id) == "string" then id else nil)
		end
	end
	local function addBox(inst: Instance)
		if not inst:IsA(CLASS.BasePart) or boxes[inst :: BasePart] ~= nil then
			return
		end
		local part = inst :: BasePart
		local box: Box = { key = nil, resolved = nil, centre = { 0, 0, 0 }, conns = {} }
		local function changed()
			readKey(part, box)
			resolveAll()
		end
		table.insert(box.conns, part:GetAttributeChangedSignal(ATTR.TargetKind):Connect(changed))
		table.insert(box.conns, part:GetAttributeChangedSignal(ATTR.TargetId):Connect(changed))
		boxes[part] = box
		changed()
	end
	local function dropBox(inst: Instance)
		local box = boxes[inst :: BasePart]
		if box == nil then
			return
		end
		for _, c in box.conns do
			c:Disconnect()
		end
		boxes[inst :: BasePart] = nil
		resolveAll()
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local watched = false
	local function watchFolder(folder: Instance)
		if watched then
			return
		end
		watched = true
		params.FilterDescendantsInstances = { folder }
		scope:add(folder.DescendantAdded:Connect(addBox))
		scope:add(folder.DescendantRemoving:Connect(dropBox))
		for _, d in folder:GetDescendants() do
			addBox(d)
		end
	end
	local found = workspace:FindFirstChild(WorkGearNames.Folder)
	if found ~= nil then
		watchFolder(found)
	end
	scope:add(workspace.ChildAdded:Connect(function(c: Instance)
		if c.Name == WorkGearNames.Folder then
			watchFolder(c)
		end
	end))
	scope:add(function()
		for part in boxes do
			dropBox(part)
		end
	end)

	-- ------------------------------------------------------------ the tool out and the character
	local heldTool: string? = nil
	local root: BasePart? = nil
	local mode: string = modeOf(UserInputService:GetLastInputType()) or MODE.Mouse
	local overUi = false

	-- the aim's reused records, so the frame's pick makes no tables
	local candidates: { WorkGearRules.Candidate } = {}
	local pool: { WorkGearRules.Candidate } = {}
	local ray: WorkGearRules.Ray = { origin = { 0, 0, 0 }, dir = { 0, 0, 0 } }
	local opts: WorkGearRules.PickOpts =
		{ assist = false, tolerance = WorkGearConfig.Aim.Tolerance, reach = T.StationReach, from = { 0, 0, 0 } }

	local function setVec(v: { number }, p: Vector3)
		v[1], v[2], v[3] = p.X, p.Y, p.Z
	end

	-- the key a ray from the viewport point (x, y) picks, with the gamepad's assist or not
	local function pickAt(x: number, y: number, assist: boolean): string?
		local camera = workspace.CurrentCamera
		local r = root
		if camera == nil or r == nil or not watched then
			return nil
		end
		local unit = camera:ViewportPointToRay(x, y)
		local length = (camera.CFrame.Position - r.Position).Magnitude + T.StationReach
		local hit = workspace:Raycast(unit.Origin, unit.Direction * length, params)
		local hitPart = if hit ~= nil then hit.Instance else nil
		setVec(ray.origin, unit.Origin)
		setVec(ray.dir, unit.Direction)
		setVec(opts.from, r.Position)
		opts.assist = assist
		local n = 0
		for part, box in boxes do
			local resolved, key = box.resolved, box.key
			if resolved ~= nil and key ~= nil and (assist or part == hitPart) then
				n += 1
				local rec = pool[n]
				if rec == nil then
					rec = { key = key, center = box.centre, hit = false }
					pool[n] = rec
				end
				setVec(box.centre, part.Position)
				rec.key, rec.center, rec.hit = key, rules.centre(resolved, box.centre), part == hitPart
				candidates[n] = rec
			end
		end
		for i = #candidates, n + 1, -1 do
			candidates[i] = nil
		end
		return WorkGearRules.pick(candidates, ray, opts)
	end

	-- ------------------------------------------------------------ the aimed target, its outline and its word
	local aimedKey: string? = nil
	local blinking = false

	local function adornee(part: BasePart?): Instance?
		if part == nil then
			return nil
		end
		local parent = part.Parent
		if parent ~= nil and parent:IsA(CLASS.Model) then
			return parent
		end
		return part
	end

	local function wordOf(r: WorkToolsRules.Resolved?): string?
		if r == nil then
			return nil
		end
		local offer = r.offer
		if offer ~= nil then
			return view.offerWord(offer)
		elseif r.kind == KIND.Bell then
			return T.Call
		end
		local id = r.id
		if id == nil then
			return nil
		end
		return if r.kind == KIND.Plate then plateWords[id] else ticketWords[id]
	end

	local function drawOutline()
		if blinking then
			return
		end
		local aimedPart = if aimedKey ~= nil then partByKey[aimedKey] else nil
		outline:pick(adornee(aimedPart), H.GlowBright)
		local picked = two.picked
		local plate = if picked ~= nil then partByKey[WorkGearRules.targetKey(TARGET.Plate, tostring(picked))] else nil
		outline:top(adornee(if plate ~= aimedPart then plate else nil), H.GlowDim)
	end

	local function setAimed(key: string?)
		if key == aimedKey then
			return
		end
		aimedKey = key
		local part = if key ~= nil then partByKey[key] else nil
		local box = if part ~= nil then boxes[part] else nil
		word.show(part, wordOf(if box ~= nil then box.resolved else nil))
		drawOutline()
		aimedEvent:Fire(key)
	end

	local function blink(a: string, b: string)
		blinking = true
		outline:pick(adornee(partByKey[a]), H.GlowBright)
		outline:top(adornee(partByKey[b]), H.GlowBright)
		task.delay(T.Flash, function()
			blinking = false
			drawOutline()
		end)
	end

	-- ------------------------------------------------------------ the gamepad's step along a row
	local override: string? = nil
	local overrideBase: string? = nil
	local lastBase: string? = nil
	local stickRest = true

	local function inReach(key: string): boolean
		local part, r = partByKey[key], root
		local box = if part ~= nil then boxes[part] else nil
		if box == nil or box.resolved == nil or r == nil then
			return false
		end
		local c = rules.centre(box.resolved, box.centre)
		return (Vector3.new(c[1], c[2], c[3]) - r.Position).Magnitude <= T.StationReach
	end

	local function stepRow(dir: number)
		local camera = workspace.CurrentCamera
		if camera == nil then
			return
		end
		local row: { { key: string, x: number } } = {}
		for key, part in partByKey do
			if part ~= nil then
				local at, onScreen = camera:WorldToViewportPoint(part.Position)
				if onScreen and inReach(key) then
					table.insert(row, { key = key, x = at.X })
				end
			end
		end
		table.sort(row, function(a, b)
			return a.x < b.x
		end)
		local ordered: { string } = {}
		for _, e in row do
			table.insert(ordered, e.key)
		end
		override = rules.step(ordered, aimedKey, dir)
		overrideBase = lastBase
	end

	local function aimNow(): string?
		if InputGate.photo(player:GetAttribute(Kit.PhotoMode.Attribute)) then
			return nil
		end
		if mode == MODE.Touch then
			local k = aimedKey
			return if k ~= nil and partByKey[k] ~= nil then k else nil
		elseif mode == MODE.Gamepad then
			local camera = workspace.CurrentCamera
			if camera == nil then
				return nil
			end
			local size = camera.ViewportSize
			lastBase = pickAt(size.X * HALF, size.Y * HALF, true)
			local o = override
			if o ~= nil and (not inReach(o) or (stickRest and lastBase ~= overrideBase)) then
				override, o = nil, nil
			end
			return if o ~= nil then o else lastBase
		end
		if overUi then
			return nil
		end
		local at = UserInputService:GetMouseLocation()
		return pickAt(at.X, at.Y, false)
	end

	-- ------------------------------------------------------------ the press
	local latch = WorkHoldPress.new()
	local holding: Hold? = nil
	local holdSerial = 0
	local tick: Sound? = nil

	local function playTick()
		if tick == nil then
			local asset = Kit.Sound.Assets[H.Sounds.Spot]
			if asset == nil then
				say(H.Sounds.Spot, MODULE .. "no Kit.Sound.Assets." .. H.Sounds.Spot .. ": a wrong tool is silent")
				return
			end
			local s = Instance.new("Sound")
			s.SoundId = "rbxassetid://" .. asset.id
			s.Volume = asset.volume
			s.Parent = SoundService
			tick = scope:add(s)
		end
		SoundService:PlayLocalSound(tick :: Sound)
	end

	local function endHold()
		local h = holding
		holding = nil
		if h ~= nil and latch.finish() then
			state.send(REQUEST.Do, h.verb, h.id)
		end
	end

	local function beginHold(offer: WorkToolsRules.Offer, input: Enum.UserInputType | Enum.KeyCode)
		endHold()
		latch.began()
		holdSerial += 1
		local mine = holdSerial
		holding = { verb = offer.verb, id = offer.id, input = input }
		state.send(REQUEST.Hold, offer.verb, offer.id)
		task.delay(view.offerHold(offer), function()
			if holdSerial == mine then
				endHold()
			end
		end)
	end

	local function resolvedOf(key: string?): WorkToolsRules.Resolved?
		local part = if key ~= nil then partByKey[key] else nil
		local box = if part ~= nil then boxes[part] else nil
		return if box ~= nil then box.resolved else nil
	end

	local function press(key: string?, input: Enum.UserInputType | Enum.KeyCode)
		local r = resolvedOf(key)
		if r == nil or heldTool == nil then
			return -- nothing in reach to take: a press on nothing sends nothing
		end
		local a = rules.press(r, heldTool, two)
		if a.act == ACT.Wrong then
			playTick()
		elseif a.act == ACT.Do then
			state.send(REQUEST.Do, a.verb, a.id)
		elseif a.act == ACT.Hold and r.offer ~= nil then
			beginHold(r.offer, input)
		elseif a.act == ACT.Match and a.plate ~= nil and a.ticket ~= nil then
			state.send(REQUEST.Match, a.plate, a.ticket)
			if a.right ~= true then
				blink(
					WorkGearRules.targetKey(TARGET.Plate, tostring(a.plate)),
					WorkGearRules.targetKey(TARGET.Ticket, tostring(a.ticket))
				)
			end
		elseif a.act == ACT.Call then
			state.send(REQUEST.Call, a.ticket)
		elseif a.why ~= nil then
			say(a.why, MODULE .. "a press on " .. tostring(key) .. " sends nothing (" .. a.why .. ")")
		end
		drawOutline()
	end

	-- ------------------------------------------------------------ input
	local toolScope = Scope.new()
	scope:add(function()
		toolScope:clean()
	end)

	local function reaches(processed: boolean): boolean
		return heldTool ~= nil and InputGate.reaches(processed, player:GetAttribute(Kit.PhotoMode.Attribute))
	end

	scope:add(UserInputService.LastInputTypeChanged:Connect(function(t: Enum.UserInputType)
		local m = modeOf(t)
		if m ~= nil then
			mode = m
		end
	end))
	scope:add(UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			overUi = processed
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 and heldTool ~= nil then
			local wasRest = stickRest
			local dir, rest = rules.flick(stickRest, input.Position.X, input.Position.Y, Kit.PhotoMode.PadDeadzone)
			stickRest = rest
			if rest and not wasRest then
				overrideBase = lastBase
			end
			if dir ~= 0 then
				stepRow(dir)
			end
		end
	end))
	scope:add(UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not reaches(processed) then
			return -- no tool out, a UI or photo mode has it
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 then
			press(pickAt(input.Position.X, input.Position.Y, false), t)
		elseif t == Enum.UserInputType.Touch then
			-- a held step begins with the touch on its target; a tap's press waits for TouchTap
			local key = pickAt(input.Position.X, input.Position.Y, false)
			local r = resolvedOf(key)
			if r ~= nil and r.held then
				setAimed(key)
				press(key, t)
			end
		elseif USE ~= nil and input.KeyCode == USE then
			press(aimedKey, USE)
		end
	end))
	scope:add(UserInputService.InputEnded:Connect(function(input: InputObject)
		local h = holding
		if h ~= nil and (h.input == input.UserInputType or h.input == input.KeyCode) then
			endHold()
		end
	end))
	scope:add(UserInputService.TouchTap:Connect(function(positions: { Vector2 }, processed: boolean)
		local at: Vector2? = positions[1]
		if at == nil or not reaches(processed) then
			return
		end
		local key = pickAt(at.X, at.Y, false)
		setAimed(key)
		local r = resolvedOf(key)
		if r ~= nil and not r.held then
			press(key, Enum.UserInputType.Touch)
		end
	end))

	-- ------------------------------------------------------------ the tool out
	local function stow()
		toolScope:clean()
		endHold()
		heldTool, override = nil, nil
		setAimed(nil)
	end

	local function equip(tool: Tool)
		stow()
		local key = tool:GetAttribute(ATTR.Tool)
		if type(key) ~= "string" then
			say(tool.Name, MODULE .. "work Tool " .. tool.Name .. " has no " .. ATTR.Tool .. " key: it presses nothing")
			return
		end
		heldTool = key
		toolScope:add(RunService.RenderStepped:Connect(function()
			setAimed(aimNow())
		end))
		toolScope:add(tool.AncestryChanged:Connect(function()
			if tool.Parent ~= player.Character then
				stow()
			end
		end))
	end

	local function isWork(inst: Instance): boolean
		return inst:IsA(CLASS.Tool) and inst:GetAttribute(ATTR.Gear) == true
	end

	local charScope = Scope.new()
	scope:add(function()
		charScope:clean()
	end)
	local function onCharacter(character: Model)
		charScope:clean()
		stow()
		local humanoid = character:FindFirstChildOfClass(CLASS.Humanoid) :: Humanoid?
		root = if humanoid ~= nil then humanoid.RootPart else nil
		charScope:add(character.ChildAdded:Connect(function(c: Instance)
			if isWork(c) then
				equip(c :: Tool)
			elseif c:IsA(CLASS.Humanoid) then
				root = (c :: Humanoid).RootPart
			end
		end))
		for _, c in character:GetChildren() do
			if isWork(c) then
				equip(c :: Tool)
			end
		end
	end
	scope:add(player.CharacterAdded:Connect(onCharacter))
	scope:add(player.CharacterRemoving:Connect(function()
		charScope:clean()
		stow()
		root = nil
	end))
	if player.Character ~= nil then
		onCharacter(player.Character)
	end

	scope:add(state.changed:Connect(readState))
	readState()

	return {
		Aimed = {
			changed = aimedEvent.Event,
			get = function(): string?
				return aimedKey
			end,
		},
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
