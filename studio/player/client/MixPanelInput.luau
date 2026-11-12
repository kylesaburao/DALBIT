--!strict
-- MixPanelInput: every way the DJ drives the hall player DJ panel (docs/detail-notes/61/dj-workflow.md "The inputs",
-- "Loading and cueing", "Beatmatching", "Hot cues"): mouse and touch presses and drags on the frames MixPanelView makes, the
-- keys of MixConfig.Keys and a pad's buttons through ContextActionService, and the gamepad's focus grid. Roblox glue over
-- MixPanelInputRules (the arithmetic), MixPanelNames.focusGraph and MixJogRules (a jog's two halves are two focus stops on
-- a pad, A holding that half's nudge; brief 61 item 156, the States board's PAD FOCUS); it sends requests through
-- deps.send and keeps no state a caller needs.
--   MixPanelInput.new(deps) -> Input
--     deps.view, deps.holds (MixPanelInputRules.Hold), deps.scope, deps.now() (the server time), deps.send(request),
--     deps.getState(), deps.setHeadphone(deck, on, level), deps.available(name) (MixPanelAccess.available as the client binds
--     it: a control it refuses takes no press, key, stick or focus; the client also refuses every one while the LEAVE
--     confirm is up),
--     deps.panel (PanelHooks: close, toggle, toggleMore, toggleList, toggleInvite, listOpen, setTab, leave, isOpen)
--   input.onFrame(name, frame, entry)    pass to MixPanelView.new as onCreate: connects a frame's pointer input once
--   input.setLayout(result)              the elements now on screen (the focus grid follows them)
--   input.setOpen(open)                  binds the keys while the panel is open (and releases every held control on close)
--   input.phones(deck) -> boolean, input.phonesLevel() -> number    the local HEADPHONE state, for the view
--   input.destroy()
-- Keys work only while no TextBox has focus and are bound above the house prompts (the emote wheel's page keys bind one
-- above Roblox's High; these bind two) returning Sink. Continuous controls (knobs, faders, the crossfader, the tempo fader)
-- send at MixConfig.Rate.ControlHz, the latest value only, and the DJ's own value is held Press.LocalHoldSeconds. HEADPHONE
-- and HEADPHONE LEVEL never leave the client. LOAD opens the deck's track list (MixPanelLists); picking a row sends the Load.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelInput. Mirror of studio/player/client/MixPanelInput.luau.
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local DeckMath = require("../DalbitMix/DeckMath")
local MixConfig = require("../DalbitMix/MixConfig")
local MixJogRules = require("../DalbitMix/MixJogRules")
local MixNames = require("../DalbitMix/MixNames")
local MixPanelInputRules = require("../DalbitMix/MixPanelInputRules")
local MixPanelLayout = require("../DalbitMix/MixPanelLayout")
local MixPanelNames = require("../DalbitMix/MixPanelNames")
local MixPanelView = require("./MixPanelView")
local MixState = require("../DalbitMix/MixState")
local Scope = require("../DalbitShared/Scope")

local Rules = MixPanelInputRules
local Element, DeckPart, ChannelPart = MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.ChannelPart
local Kind, Tab = MixPanelNames.Kind, MixPanelNames.Tab
local TargetKind = Rules.Kind
local Verb, Deck = MixNames.Verb, MixNames.Deck
local MODULE = "MixPanelInput"
local ACTION_PREFIX = "MixPanel"
local PRIORITY = Enum.ContextActionPriority.High.Value + 2 -- over the emote wheel's page keys, which sit one over High
local FINE_KEYS = { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl, Enum.KeyCode.LeftMeta, Enum.KeyCode.RightMeta }
local TAB_OF = table.freeze({
	[Element.TabDeckA] = Tab.DeckA,
	[Element.TabMixer] = Tab.Mixer,
	[Element.TabDeckB] = Tab.DeckB,
})
local STEP_UP, STEP_DOWN = 1, -1
-- the deck control a key stands for, whose access it follows (the nudges are the jog's)
local keyPart: { [string]: string } = {}
keyPart[Verb.Cue] = DeckPart.Cue
keyPart[Verb.Play] = DeckPart.Play
local KEY_PART = table.freeze(keyPart)
-- the D-pad's moves: MixPanelNames.focusGraph's link names, and each one's step across a row (-1 left, 1 right)
local DIRECTION = table.freeze({ Up = "Up", Down = "Down", Left = "Left", Right = "Right" })
local ACROSS = table.freeze({ [DIRECTION.Left] = -1, [DIRECTION.Right] = 1 })

export type PanelHooks = {
	close: () -> (),
	toggle: () -> (),
	toggleMore: () -> (),
	toggleList: (string) -> (), -- LOAD: the deck's track list opens or closes
	toggleInvite: () -> (), -- INVITE B2B: the guest picker opens or closes
	listOpen: () -> boolean, -- a track list or the guest picker is open: the pad's A and D-pad then drive the list's own rows
	setTab: (string) -> (),
	leave: () -> (),
	isOpen: () -> boolean,
}
export type Deps = {
	view: MixPanelView.View,
	holds: MixPanelInputRules.Hold,
	scope: Scope.Scope,
	now: () -> number,
	send: (MixPanelInputRules.Request) -> (),
	getState: () -> MixState.MixState?,
	setHeadphone: (string, boolean, number) -> (),
	available: (string) -> boolean,
	panel: PanelHooks,
}
export type Input = {
	onFrame: (string, GuiObject, MixPanelLayout.Entry) -> (),
	setLayout: (MixPanelLayout.Result) -> (),
	setOpen: (boolean) -> (),
	phones: (string) -> boolean,
	phonesLevel: () -> number,
	destroy: () -> (),
}

type Drag = {
	name: string,
	target: MixPanelInputRules.Target,
	entry: MixPanelLayout.Entry,
	frame: GuiObject,
	start: Vector2,
	startValue: number,
	lastAngle: number,
	nudge: string?,
	padTimer: thread?,
	cleared: boolean,
	touch: boolean,
}

local MixPanelInput = {}

local function isPointer(input: InputObject): boolean
	local kind = input.UserInputType
	return kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch
end

local function fineHeld(): boolean
	for _, key in FINE_KEYS do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL1)
end

local function newInput(deps: Deps): Input
	local view = deps.view
	local scope = deps.scope
	local throttle = Rules.newThrottle()
	local drags: { [InputObject]: Drag } = {}
	local present: { [string]: boolean } = {}
	local entries: { [string]: MixPanelLayout.Entry } = {}
	local clickState: MixPanelInputRules.DoubleClick? = nil
	local phonesOn: { [string]: boolean } = { [Deck.A] = false, [Deck.B] = false }
	local level = MixConfig.Audio.HeadphoneLevel
	local focus: string? = nil
	local jogSide: MixJogRules.Side? = nil -- the focused half while the focus is on a jog
	local lastDeck = Deck.A
	local open = false
	local bound: { string } = {}
	local driver: { connection: RBXScriptConnection? } = { connection = nil }
	local held: { [string]: { dir: number, start: number, at: number } } = {} -- crossfader keys held
	local stick, leftTrigger, rightTrigger = 0, 0, 0
	local cueHeld: { [string]: boolean } = {}
	local warned: { [string]: boolean } = {}
	local setDriver: (boolean) -> ()

	local function warnOnce(reason: string)
		if not warned[reason] then
			warned[reason] = true
			warn(`{MODULE}: {reason}`)
		end
	end

	local function deckState(id: string): MixState.DeckState?
		local state = deps.getState()
		if state == nil then
			return nil
		end
		return state.decks[id]
	end

	local function sendNow(request: MixPanelInputRules.Request)
		deps.send(request)
	end

	local function press(verb: string, id: string)
		sendNow(Rules.press(verb, id, deps.now()))
	end

	-- A control's new value: shown, held against replication, and queued for the server (continuous, latest wins).
	local function apply(name: string, value: number, fine: boolean)
		local target = Rules.target(name)
		if target == nil then
			return
		end
		local now = deps.now()
		if target.part == Element.HeadphoneLevel then
			level = value
			view.setValue(name, value)
			for _, id in Deck.Ids do
				deps.setHeadphone(id, phonesOn[id], level)
			end
			return
		end
		local shown, sent = value, value
		if target.part == DeckPart.TempoFader then
			sent = Rules.tempoFromFader(value, fine)
			shown = Rules.faderFromTempo(sent)
		end
		view.setValue(name, shown)
		Rules.hold(deps.holds, name, shown, now)
		Rules.put(throttle, name, sent)
		setDriver(true)
	end

	local function requestFor(name: string, value: number): MixPanelInputRules.Request?
		local target = Rules.target(name)
		if target == nil then
			return nil
		end
		if target.part == Element.Crossfader then
			return Rules.crossfader(value)
		elseif target.kind == TargetKind.Channel and target.deck ~= nil then
			return Rules.channel(target.deck, target.part, value)
		elseif target.part == DeckPart.TempoFader and target.deck ~= nil then
			return Rules.tempo(target.deck, value, deps.now())
		end
		return nil
	end

	local function flush(now: number)
		for _, sent in Rules.take(throttle, now) do
			local request = requestFor(sent.key, sent.value)
			if request ~= nil then
				sendNow(request)
			end
		end
	end

	local function drive(dt: number)
		local now = deps.now()
		local fine = fineHeld()
		local crossOk = deps.available(Element.Crossfader)
		for _, key in held do
			if crossOk then
				apply(Element.Crossfader, Rules.crossfaderHeld(key.start, key.dir, now - key.at, fine), fine)
			end
		end
		local triggers = rightTrigger - leftTrigger
		if triggers ~= 0 and crossOk then
			apply(Element.Crossfader, Rules.stickStep(view.value(Element.Crossfader), triggers, dt, fine), fine)
		end
		if stick ~= 0 and focus ~= nil then
			local entry = entries[focus]
			if entry ~= nil and (entry.kind == Kind.Knob or entry.kind == Kind.Fader) and deps.available(focus) then
				apply(focus, Rules.stickStep(view.value(focus), stick, dt, fine), fine)
			end
		end
		flush(now)
		if next(held) == nil and rightTrigger == leftTrigger and stick == 0 and #throttle.order == 0 then
			setDriver(false)
		end
	end

	setDriver = function(on: boolean)
		local current = driver.connection
		if on then
			if current == nil then
				driver.connection = RunService.Heartbeat:Connect(drive)
			end
			return
		end
		if current ~= nil then
			current:Disconnect()
			driver.connection = nil
		end
	end
	scope:add(function()
		setDriver(false)
	end)

	local function togglePhones(id: string)
		phonesOn[id] = not phonesOn[id]
		deps.setHeadphone(id, phonesOn[id], level)
	end

	local function beginPad(target: MixPanelInputRules.Target, clear: boolean)
		local id, index = target.deck, target.pad
		local deck = if id ~= nil then deckState(id) else nil
		if id == nil or index == nil or deck == nil then
			return
		end
		local verb = Rules.padVerb(deck.hotCues[index] ~= nil, deck.playing, clear)
		sendNow(Rules.pad(verb, id, index, deps.now()))
	end

	local function beginDeckButton(target: MixPanelInputRules.Target)
		local id = target.deck
		local deck = if id ~= nil then deckState(id) else nil
		if id == nil or deck == nil then
			return
		end
		lastDeck = id
		local part = target.part
		if part == DeckPart.Load then
			deps.panel.toggleList(id)
		elseif part == DeckPart.Play then
			press(Rules.playVerb(deck.playing), id)
		elseif part == DeckPart.Cue then
			local verb = Rules.cueVerb(deck.playing, DeckMath.position(deck, deps.now(), nil), deck.cue)
			cueHeld[id] = verb == Verb.CueHold
			press(verb, id)
		elseif part == DeckPart.Sync then
			press(Verb.Sync, id)
		elseif part == DeckPart.Loop4 or part == DeckPart.Loop8 then
			local verb = if part == DeckPart.Loop4 then Verb.Loop4 else Verb.Loop8
			press(if deck.loop ~= nil then Verb.LoopExit else verb, id)
		elseif part == DeckPart.TempoFineDown or part == DeckPart.TempoFineUp then
			local direction = if part == DeckPart.TempoFineUp then STEP_UP else STEP_DOWN
			local tempo = DeckMath.stepTempo(deck.tempo, direction, MixConfig.Tempo.TouchStep)
			sendNow(Rules.tempo(id, tempo, deps.now()))
		end
	end

	local function endDeckButton(target: MixPanelInputRules.Target)
		local id = target.deck
		if id ~= nil and target.part == DeckPart.Cue and cueHeld[id] == true then
			cueHeld[id] = false
			press(Verb.CueRelease, id)
		end
	end

	local function beginShared(name: string)
		if name == Element.Hype then
			sendNow(Rules.plain(Verb.Hype))
		elseif name == Element.More then
			deps.panel.toggleMore()
		elseif name == Element.MoreLeave then
			deps.panel.toggleMore()
			deps.panel.leave()
		elseif name == Element.MoreInvite then
			deps.panel.toggleInvite()
		elseif name == Element.DecksDisc then
			deps.panel.toggle()
		elseif TAB_OF[name] ~= nil then
			deps.panel.setTab(TAB_OF[name])
		end
	end

	-- A button pressed by any input: `clear` is the clear gesture (Ctrl or Cmd click, LB with A).
	local function beginButton(name: string, clear: boolean)
		local target = Rules.target(name)
		if target == nil or not deps.available(name) then
			return
		end
		if target.kind == TargetKind.Pad then
			view.holdPad(name, true, false)
			beginPad(target, clear)
		elseif target.kind == TargetKind.Deck then
			beginDeckButton(target)
		elseif target.kind == TargetKind.Channel and target.part == ChannelPart.Headphone and target.deck ~= nil then
			togglePhones(target.deck)
		elseif target.kind == TargetKind.Shared then
			beginShared(name)
		end
	end

	local function endButton(name: string)
		local target = Rules.target(name)
		if target ~= nil and target.kind == TargetKind.Deck then
			endDeckButton(target)
		elseif target ~= nil and target.kind == TargetKind.Pad then
			view.holdPad(name, false, false)
		end
	end

	local function releaseNudge(drag: Drag, id: string)
		if drag.nudge ~= nil then
			drag.nudge = nil
			press(Verb.NudgeRelease, id)
		end
	end

	local function dragMove(drag: Drag, pos: Vector2)
		local entry, fine = drag.entry, fineHeld()
		if entry.kind == Kind.Knob then
			apply(drag.name, Rules.knobDrag(drag.startValue, pos.Y - drag.start.Y, fine), fine)
		elseif entry.kind == Kind.Fader then
			local abs, size = drag.frame.AbsolutePosition, drag.frame.AbsoluteSize
			if size.X > size.Y then
				apply(
					drag.name,
					Rules.faderPointer(drag.startValue, drag.start.X, pos.X, abs.X, size.X, false, fine),
					fine
				)
			else
				apply(
					drag.name,
					Rules.faderPointer(drag.startValue, drag.start.Y, pos.Y, abs.Y, size.Y, true, fine),
					fine
				)
			end
		elseif entry.kind == Kind.Jog and drag.target.deck ~= nil then
			local centre = drag.frame.AbsolutePosition + drag.frame.AbsoluteSize / 2
			local angle = Rules.angleOf(centre.X, centre.Y, pos.X, pos.Y)
			local verb = Rules.jogVerb(Rules.turnDegrees(drag.lastAngle, angle))
			drag.lastAngle = angle
			if verb ~= drag.nudge then
				releaseNudge(drag, drag.target.deck)
				if verb ~= nil then
					drag.nudge = verb
					press(verb, drag.target.deck)
				end
			end
		end
	end

	local function endDrag(input: InputObject)
		local drag = drags[input]
		if drag == nil then
			return
		end
		drags[input] = nil
		if drag.padTimer ~= nil then
			task.cancel(drag.padTimer :: thread)
		end
		if drag.target.kind == TargetKind.Pad and drag.touch and not drag.cleared then
			beginPad(drag.target, false)
		end
		if drag.entry.kind == Kind.Jog and drag.target.deck ~= nil then
			releaseNudge(drag, drag.target.deck)
		end
		if drag.entry.kind == Kind.Button then
			endButton(drag.name)
		end
	end

	local function resetValue(name: string, entry: MixPanelLayout.Entry): boolean
		local target = Rules.target(name)
		if target == nil or entry.kind ~= Kind.Knob and target.part ~= DeckPart.TempoFader then
			return false
		end
		local hit, state = Rules.doubleClick(clickState, name, deps.now())
		clickState = state
		if hit then
			apply(name, MixConfig.Defaults.Knob, false)
		end
		return hit
	end

	local function onPointer(name: string, frame: GuiObject, entry: MixPanelLayout.Entry, input: InputObject)
		local target = Rules.target(name)
		if target == nil or not isPointer(input) or not deps.panel.isOpen() or not deps.available(name) then
			return
		end
		if entry.kind == Kind.Button or entry.kind == Kind.Overlay then
			if target.kind == TargetKind.Pad and input.UserInputType == Enum.UserInputType.Touch then
				local drag: Drag = {
					name = name,
					target = target,
					entry = entry,
					frame = frame,
					start = Vector2.new(input.Position.X, input.Position.Y),
					startValue = 0,
					lastAngle = 0,
					nudge = nil,
					padTimer = nil,
					cleared = false,
					touch = true,
				}
				view.holdPad(name, true, true) -- a touch: the pad acts on release, or clears on a long press
				drag.padTimer = task.delay(MixConfig.HotCue.ClearHoldSeconds, function()
					drag.cleared = true
					beginPad(target, true)
				end)
				drags[input] = drag
				return
			end
			beginButton(name, fineHeld())
			drags[input] = {
				name = name,
				target = target,
				entry = { rect = entry.rect, kind = Kind.Button, role = entry.role, interactive = true },
				frame = frame,
				start = Vector2.zero,
				startValue = 0,
				lastAngle = 0,
				nudge = nil,
				padTimer = nil,
				cleared = false,
				touch = false,
			}
			return
		end
		if resetValue(name, entry) then
			return
		end
		local abs, size = frame.AbsolutePosition, frame.AbsoluteSize
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		local drag: Drag = {
			name = name,
			target = target,
			entry = entry,
			frame = frame,
			start = pos,
			startValue = view.value(name),
			lastAngle = Rules.angleOf(abs.X + size.X / 2, abs.Y + size.Y / 2, pos.X, pos.Y),
			nudge = nil,
			padTimer = nil,
			cleared = false,
			touch = input.UserInputType == Enum.UserInputType.Touch,
		}
		drags[input] = drag
		if entry.kind == Kind.Fader and not fineHeld() then
			dragMove(drag, pos)
		end
	end

	local function onFrame(name: string, frame: GuiObject, entry: MixPanelLayout.Entry)
		if not entry.interactive then
			return
		end
		scope:add(frame.InputBegan:Connect(function(input: InputObject)
			onPointer(name, frame, entries[name] or entry, input)
		end))
	end

	scope:add(UserInputService.InputChanged:Connect(function(input: InputObject)
		for owner, drag in drags do
			local moves = input.UserInputType == Enum.UserInputType.MouseMovement
				and owner.UserInputType == Enum.UserInputType.MouseButton1
			if moves or input == owner then
				dragMove(drag, Vector2.new(input.Position.X, input.Position.Y))
			end
		end
	end))
	scope:add(UserInputService.InputEnded:Connect(function(input: InputObject)
		endDrag(input)
	end))

	-- ===== keys, pad and focus =====

	local function focusables(): { [string]: boolean }
		local out: { [string]: boolean } = {}
		for name, entry in entries do
			if entry.interactive and present[name] == true and deps.available(name) then
				out[name] = true
			end
		end
		return out
	end

	local function isJog(name: string?): boolean
		return name ~= nil and entries[name] ~= nil and entries[name].kind == Kind.Jog
	end

	local function moveFocus(direction: string)
		local graph = MixPanelNames.focusGraph(focusables())
		local from = focus
		local across = ACROSS[direction] or 0
		local inside: MixJogRules.Side? = if isJog(from) and jogSide ~= nil
			then MixJogRules.step(jogSide :: MixJogRules.Side, across)
			else nil
		if inside ~= nil then
			jogSide = inside -- the other half of the same jog
		elseif from == nil or graph[from] == nil then
			focus = if graph[Element.Crossfader] ~= nil then Element.Crossfader else next(graph)
		else
			local links = graph[from]
			local to = (links :: { [string]: string? })[direction]
			if to ~= nil then
				focus = to
			end
		end
		if focus ~= from then
			jogSide = if isJog(focus) then MixJogRules.entrySide(across) else nil
		end
		view.setFocus(focus, jogSide)
		local target = if focus ~= nil then Rules.target(focus) else nil
		if target ~= nil and target.deck ~= nil then
			lastDeck = target.deck
		end
	end

	local function focusDeck(): string
		local target = if focus ~= nil then Rules.target(focus) else nil
		if target ~= nil and target.deck ~= nil then
			return target.deck
		end
		return lastDeck
	end

	local function sunk(): Enum.ContextActionResult
		return Enum.ContextActionResult.Sink
	end

	local function typing(): boolean
		return UserInputService:GetFocusedTextBox() ~= nil
	end

	local function keyHandler(
		act: (boolean) -> ()
	): (string, Enum.UserInputState, InputObject) -> Enum.ContextActionResult
		return function(_, state, _)
			if typing() then
				return Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Begin then
				act(true)
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				act(false)
			end
			return sunk()
		end
	end

	local function bind(
		action: string,
		handler: (string, Enum.UserInputState, InputObject) -> Enum.ContextActionResult,
		...: Enum.KeyCode
	)
		ContextActionService:BindActionAtPriority(action, handler, false, PRIORITY, ...)
		table.insert(bound, action)
	end

	local function deckKey(id: string, verb: string, keyName: string)
		local code = Enum.KeyCode:FromName(keyName)
		if code == nil then
			warnOnce(`MixConfig names an unknown key {keyName}`)
			return
		end
		bind(
			ACTION_PREFIX .. id .. verb,
			keyHandler(function(down: boolean)
				local deck = deckState(id)
				if
					deck == nil or (down and not deps.available(MixPanelNames.deck(id, KEY_PART[verb] or DeckPart.Jog)))
				then
					return
				end
				if verb == Verb.Play then
					if down then
						press(Rules.playVerb(deck.playing), id)
					end
				elseif verb == Verb.Cue then
					if down then
						beginDeckButton({ kind = TargetKind.Deck, deck = id, part = DeckPart.Cue })
					else
						endDeckButton({ kind = TargetKind.Deck, deck = id, part = DeckPart.Cue })
					end
				else
					press(if down then verb else Verb.NudgeRelease, id)
				end
			end),
			code
		)
	end

	local function crossfaderKey(action: string, keyName: string, dir: number)
		local code = Enum.KeyCode:FromName(keyName)
		if code == nil then
			warnOnce(`MixConfig names an unknown key {keyName}`)
			return
		end
		bind(
			action,
			keyHandler(function(down: boolean)
				if down then
					held[action] = { dir = dir, start = view.value(Element.Crossfader), at = deps.now() }
					setDriver(true)
				else
					held[action] = nil
				end
			end),
			code
		)
	end

	local function padButtons()
		-- yieldsToList: with a list open the press passes through, so Roblox's own selection moves over and presses the list's rows
		local function button(code: Enum.KeyCode, act: (boolean) -> (), yieldsToList: boolean?)
			local handler = keyHandler(act)
			bind(ACTION_PREFIX .. code.Name, function(name, state, input)
				if yieldsToList == true and deps.panel.listOpen() then
					return Enum.ContextActionResult.Pass
				end
				return handler(name, state, input)
			end, code)
		end
		button(Enum.KeyCode.ButtonB, function(down: boolean)
			if down then
				deps.panel.close()
			end
		end)
		button(Enum.KeyCode.ButtonX, function(down: boolean)
			local id = focusDeck()
			if down and not deps.available(MixPanelNames.deck(id, DeckPart.Cue)) then
				return
			end
			if down then
				beginDeckButton({ kind = TargetKind.Deck, deck = id, part = DeckPart.Cue })
			else
				endDeckButton({ kind = TargetKind.Deck, deck = id, part = DeckPart.Cue })
			end
		end)
		button(Enum.KeyCode.ButtonY, function(down: boolean)
			local deck = deckState(focusDeck())
			if down and deck ~= nil and deps.available(MixPanelNames.deck(focusDeck(), DeckPart.Play)) then
				press(Rules.playVerb(deck.playing), focusDeck())
			end
		end)
		button(Enum.KeyCode.ButtonA, function(down: boolean)
			if focus == nil then
				return
			end
			local target = Rules.target(focus :: string)
			if
				jogSide ~= nil
				and target ~= nil
				and target.deck ~= nil
				and isJog(focus)
				and deps.available(focus :: string)
			then
				local verb = if MixJogRules.nudge(jogSide :: MixJogRules.Side) < 0 then Verb.NudgeDown else Verb.NudgeUp
				press(if down then verb else Verb.NudgeRelease, target.deck)
				return
			end
			if down then
				beginButton(focus, fineHeld())
			else
				endButton(focus)
			end
		end, true)
		for key, direction in
			{
				[Enum.KeyCode.DPadUp] = DIRECTION.Up,
				[Enum.KeyCode.DPadDown] = DIRECTION.Down,
				[Enum.KeyCode.DPadLeft] = DIRECTION.Left,
				[Enum.KeyCode.DPadRight] = DIRECTION.Right,
			}
		do
			button(key, function(down: boolean)
				if down then
					moveFocus(direction)
				end
			end, true)
		end
	end

	local function analog(code: Enum.KeyCode, onInput: (InputObject) -> ())
		bind(ACTION_PREFIX .. code.Name, function(_, _, input)
			onInput(input)
			return sunk()
		end, code)
	end

	local function unbindAll()
		for _, action in bound do
			ContextActionService:UnbindAction(action)
		end
		table.clear(bound)
	end

	local function releaseAll()
		table.clear(held)
		stick, leftTrigger, rightTrigger = 0, 0, 0
		for id, on in cueHeld do
			if on then
				cueHeld[id] = false
				press(Verb.CueRelease, id)
			end
		end
		for owner in drags do
			endDrag(owner)
		end
		flush(math.huge)
		setDriver(false)
	end

	local function setOpen(now: boolean)
		if now == open then
			return
		end
		open = now
		unbindAll()
		if not open then
			releaseAll()
			view.setFocus(nil)
			focus, jogSide = nil, nil
			return
		end
		for id, keys in MixConfig.Keys.Deck do
			for verb, keyName in keys do
				deckKey(id, verb, keyName)
			end
		end
		local cross = MixConfig.Keys.Crossfader
		crossfaderKey(ACTION_PREFIX .. "CrossLeft", cross.Left, -1)
		crossfaderKey(ACTION_PREFIX .. "CrossRight", cross.Right, 1)
		padButtons()
		analog(Enum.KeyCode.Thumbstick2, function(input: InputObject)
			stick = input.Position.Y
			setDriver(stick ~= 0)
		end)
		analog(Enum.KeyCode.ButtonL2, function(input: InputObject)
			leftTrigger = input.Position.Z
			setDriver(leftTrigger ~= 0)
		end)
		analog(Enum.KeyCode.ButtonR2, function(input: InputObject)
			rightTrigger = input.Position.Z
			setDriver(rightTrigger ~= 0)
		end)
	end

	local function setLayout(result: MixPanelLayout.Result)
		table.clear(present)
		table.clear(entries)
		for name, entry in result.elements do
			present[name] = true
			entries[name] = entry
		end
		if focus ~= nil and present[focus] ~= true then
			focus, jogSide = nil, nil
			view.setFocus(nil)
		end
	end

	scope:add(function()
		unbindAll()
	end)

	return {
		onFrame = onFrame,
		setLayout = setLayout,
		setOpen = setOpen,
		phones = function(id: string): boolean
			return phonesOn[id] == true
		end,
		phonesLevel = function(): number
			return level
		end,
		destroy = function()
			scope:clean()
		end,
	}
end

MixPanelInput.new = newInput

return MixPanelInput
