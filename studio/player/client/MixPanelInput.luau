--!strict
-- MixPanelInput: every way the DJ drives the hall player DJ panel (docs/detail-notes/61/dj-workflow.md "The inputs",
-- "Loading and cueing", "Beatmatching", "Hot cues"): mouse and touch presses and drags on the frames MixPanelView makes, the
-- keys of MixConfig.Keys and a pad's buttons through ContextActionService, and the gamepad's focus grid. Roblox glue over
-- MixPanelInputRules (the arithmetic), MixPanelNames.focusGraph and MixJogRules (a jog's two halves are two focus stops on
-- a pad, A holding that half's nudge; brief 61 item 156, the States board's PAD FOCUS); it hands every request to the DJ's
-- local layer through deps (MixEngine's press, set and stamp, as the panel binds them) and keeps no state a caller needs.
-- Every verb is chosen from deps.getState(), the merged state, so a second press inside one round trip sees the first.
--   MixPanelInput.new(deps) -> Input
--     deps.view, deps.scope, deps.now() (the server time), deps.press(request) (a discrete press: applied at once and sent),
--     deps.set(request) -> boolean (a continuous value applied at once; false: refused, nothing changes),
--     deps.stamp(key) (the throttled send of that control's latest value, MixNames.controlKey),
--     deps.getState(), deps.setHeadphone(deck, on, level), deps.available(name) (MixPanelAccess.available as the client binds
--     it: a control it refuses takes no press, key, stick or focus; the client also refuses every one while the LEAVE
--     confirm is up),
--     deps.panel (PanelHooks: close, toggle, toggleMore, toggleList, toggleInvite, listOpen, setTab, leave, isOpen),
--     deps.page (MixPanelPage: a deck button's press goes to it first, for TOOLS, BACK, SIZE and QUANTIZE; LOOP, HALVE, DOUBLE
--     and the jump arrows then send at its deck's shared size and QUANTIZE)
--   input.onFrame(name, frame, entry)    pass to MixPanelView.new as onCreate: connects a frame's pointer input once
--   input.setLayout(result)              the elements now on screen (the focus grid follows them)
--   input.setOpen(open)                  binds the keys while the panel is open (and releases every held control on close)
--   input.phones(deck) -> boolean, input.phonesLevel() -> number    the local HEADPHONE state, for the view
--   input.destroy()
-- The jog (brief 61 items 205 and 209): a press inside the top (Rules.jogPoint) holds the deck (ScrubHold) and the track follows the
-- hand's turn (Scrub, a continuous target time, then ScrubRelease on lift); a press on the edge nudges the tempo from the
-- accumulated turn (Rules.jogNudge). A knob drag turns it by up or right, and past the knob's edge its mark follows the
-- pointer's angle (Rules.knobAngleValue). Click to set (items 227 to 230, MixKnobAimRules and MixPanelKnobAim): over a knob or
-- its ring margin a ghost stem shows; a mouse press jumps the knob to that angle (fine held: no jump) and the drag carries on
-- from it; a touch shows the ghost while the finger is down and a lift inside the tap slop sets the knob there. Presses are
-- taken at the panel level, since a ring margin lies outside the knob's frame.
-- Keys work only while no TextBox has focus and are bound above the house prompts (the emote wheel's page keys bind one
-- above Roblox's High; these bind two) returning Sink. Continuous controls (knobs, faders, the crossfader, the tempo fader)
-- apply at once and send at MixConfig.Rate.ControlHz, the latest value only. HEADPHONE and HEADPHONE LEVEL never leave the
-- client. HYPE, like a pad, shows pressed while it is held (view.holdPad). LOAD opens the deck's track list
-- (MixPanelLists); picking a row sends the Load.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelInput. Mirror of studio/player/client/MixPanelInput.luau.
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local DeckMath = require("../DalbitMix/DeckMath")
local HudLook = require("./HudLook")
local MixConfig = require("../DalbitMix/MixConfig")
local MixJogRules = require("../DalbitMix/MixJogRules")
local MixKnobAimRules = require("../DalbitMix/MixKnobAimRules")
local MixPanelKnobAim = require("./MixPanelKnobAim")
local MixScrubRules = require("../DalbitMix/MixScrubRules")
local MixNames = require("../DalbitMix/MixNames")
local MixPanelInputRules = require("../DalbitMix/MixPanelInputRules")
local MixPanelLayout = require("../DalbitMix/MixPanelLayout")
local MixPanelNames = require("../DalbitMix/MixPanelNames")
local MixPanelPage = require("./MixPanelPage")
local MixPanelView = require("./MixPanelView")
local MixState = require("../DalbitMix/MixState")
local Scope = require("../DalbitShared/Scope")

local Rules = MixPanelInputRules
local Element, DeckPart, ChannelPart = MixPanelNames.Element, MixPanelNames.DeckPart, MixPanelNames.ChannelPart
local Kind, Tab = MixPanelNames.Kind, MixPanelNames.Tab
local TargetKind, JogZone = Rules.Kind, Rules.JogZone
local Verb, Deck = MixNames.Verb, MixNames.Deck
local InputKind = MixPanelNames.InputKind
local MODULE = "MixPanelInput"
local ACTION_PREFIX = "MixPanel"
local PRIORITY = Enum.ContextActionPriority.High.Value + 2 -- over the emote wheel's page keys, which sit one over High
local FINE_KEYS = { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl, Enum.KeyCode.LeftMeta, Enum.KeyCode.RightMeta }
local TAB_OF = table.freeze({
	[Element.TabDeckA] = Tab.DeckA,
	[Element.TabMixer] = Tab.Mixer,
	[Element.TabDeckB] = Tab.DeckB,
})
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
	scope: Scope.Scope,
	now: () -> number,
	press: (MixPanelInputRules.Request) -> (),
	set: (MixPanelInputRules.Request) -> boolean,
	stamp: (string) -> (),
	getState: () -> MixState.MixState?,
	setHeadphone: (string, boolean, number) -> (),
	available: (string) -> boolean,
	panel: PanelHooks,
	page: MixPanelPage.Page, -- the TOOLS page's state and the decks' shared size and QUANTIZE
}
export type Input = {
	onFrame: (string, GuiObject, MixPanelLayout.Entry) -> (),
	setLayout: (MixPanelLayout.Result) -> (),
	setOpen: (boolean) -> (),
	phones: (string) -> boolean,
	phonesLevel: () -> number,
	destroy: () -> (),
}

type PadHold = { name: string, cleared: boolean, timer: thread? }

type Drag = {
	name: string,
	target: MixPanelInputRules.Target,
	entry: MixPanelLayout.Entry,
	frame: GuiObject,
	start: Vector2,
	startValue: number,
	turn: MixPanelInputRules.JogTurn?, -- a jog drag's hand angle and nudge
	zone: string?, -- a jog drag's zone at the press (JogZone)
	angular: boolean, -- a knob drag past the knob's edge: its mark follows the pointer's angle
	aim: number?, -- a touch on a knob: the value a tap sets (a drag past the tap slop drops it)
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

local CLEAR_EXTRA_KEYS = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift }

-- the clear gesture on a hot cue pad: Shift, Ctrl or Cmd held (or a gamepad's LB)
local function clearHeld(): boolean
	for _, key in CLEAR_EXTRA_KEYS do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return fineHeld()
end

local function newInput(deps: Deps): Input
	local view = deps.view
	local scope = deps.scope
	local throttle = Rules.newThrottle()
	local drags: { [InputObject]: Drag } = {}
	local present: { [string]: boolean } = {}
	local entries: { [string]: MixPanelLayout.Entry } = {}
	local clickState: MixPanelInputRules.DoubleClick? = nil
	local knobAim = MixPanelKnobAim.new({
		view = view,
		entries = function()
			return entries
		end,
		available = deps.available,
		isOpen = deps.panel.isOpen,
	})
	local phonesOn: { [string]: boolean } = { [Deck.A] = false, [Deck.B] = false }
	local level = MixConfig.Audio.HeadphoneLevel
	local focus: string? = nil
	local jogSide: MixJogRules.Side? = nil -- the focused half while the focus is on a jog
	local padHold: PadHold? = nil -- a gamepad's A held on a hot cue pad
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

	local function press(verb: string, id: string)
		deps.press(Rules.press(verb, id, deps.now()))
	end

	-- A control's new value: applied at once through the DJ's local layer, shown, and queued for the server (latest wins).
	local function apply(name: string, value: number, fine: boolean)
		local target = Rules.target(name)
		if target == nil then
			return
		end
		if target.part == Element.HeadphoneLevel then
			level = value
			view.setValue(name, value)
			for _, id in Deck.Ids do
				deps.setHeadphone(id, phonesOn[id], level)
			end
			return
		end
		local request, shown = Rules.continuous(name, value, fine, deps.now())
		if request == nil or not deps.set(request) then
			return
		end
		view.setValue(name, shown)
		Rules.put(throttle, Rules.keyOf(request), shown)
		setDriver(true)
	end

	local function flush(now: number)
		for _, sent in Rules.take(throttle, now) do
			deps.stamp(sent.key)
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
		deps.press(Rules.padPress(id, index, deck, clear, deps.now()))
	end

	local function beginDeckButton(target: MixPanelInputRules.Target)
		local id = target.deck
		local deck = if id ~= nil then deckState(id) else nil
		if id == nil or deck == nil then
			return
		end
		lastDeck = id
		if target.part == DeckPart.Load then
			deps.panel.toggleList(id)
			return
		end
		-- the page's own buttons act on the panel alone; a flip moves a gamepad's focus to where the page puts it
		local hadFocus = focus ~= nil
		local flip = deps.page.press(target.part, id)
		if flip ~= nil then
			local to = flip.focus
			if hadFocus and to ~= nil and present[to] == true then
				focus = to
				jogSide = nil
				view.setFocus(focus, nil)
			end
			return
		end
		local request = Rules.deckPress(target.part, id, deck, deps.now(), deps.page.settings(id))
		if request == nil then
			return
		end
		if target.part == DeckPart.Cue then
			cueHeld[id] = request[MixNames.Field.Verb] == Verb.CueHold
		end
		deps.press(request)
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
			deps.press(Rules.plain(Verb.Hype))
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
		elseif name == Element.Hype then
			view.holdPad(name, true, false) -- HYPE shows pressed at once (brief 61 item 193.5); the cheer stays the server's
			beginShared(name)
		elseif target.kind == TargetKind.Deck then
			beginDeckButton(target)
		elseif target.kind == TargetKind.Channel and target.part == ChannelPart.Headphone and target.deck ~= nil then
			togglePhones(target.deck)
		elseif target.kind == TargetKind.Shared then
			beginShared(name)
		end
	end

	local function endPadHold(name: string, target: MixPanelInputRules.Target)
		local hold = padHold
		padHold = nil
		if hold == nil then
			return
		end
		if hold.timer ~= nil then
			task.cancel(hold.timer :: thread)
		end
		if not hold.cleared then
			beginPad(target, false)
		end
		view.holdPad(name, false, true)
	end

	local function endButton(name: string)
		local target = Rules.target(name)
		if target ~= nil and target.kind == TargetKind.Deck then
			endDeckButton(target)
		elseif target ~= nil and (target.kind == TargetKind.Pad or name == Element.Hype) then
			view.holdPad(name, false, false)
		end
	end

	local function releaseNudge(drag: Drag, id: string)
		local turn = drag.turn
		if turn ~= nil and turn.verb ~= nil then
			turn.verb = nil
			press(Verb.NudgeRelease, id)
		end
	end

	-- the platter's top follows the hand: the scrub target is the deck's merged position moved by the hand's turn since the
	-- last move, sent as a continuous control (latest wins)
	local function scrubTo(id: string, degrees: number)
		local deck = deckState(id)
		if deck == nil then
			return
		end
		local now = deps.now()
		local target = MixScrubRules.follow(
			DeckMath.position(deck, now, nil),
			degrees,
			HudLook.number(MixJogRules.Name.JogTurnSeconds)
		)
		local request = Rules.scrub(id, target, now)
		if deps.set(request) then
			Rules.put(throttle, Rules.keyOf(request), target)
			setDriver(true)
		end
	end

	local function jogMove(drag: Drag, id: string, turn: MixPanelInputRules.JogTurn, pos: Vector2)
		local centre = drag.frame.AbsolutePosition + drag.frame.AbsoluteSize / 2
		local half = math.min(drag.frame.AbsoluteSize.X, drag.frame.AbsoluteSize.Y) / 2
		local _, angle, usable = Rules.jogPoint(centre.X, centre.Y, pos.X, pos.Y, half)
		if not usable then
			return
		end
		local degrees = Rules.jogTurn(turn, angle)
		if drag.zone == JogZone.Top then
			scrubTo(id, degrees)
			return
		end
		local step = Rules.jogNudge(turn, degrees)
		if step.release then
			press(Verb.NudgeRelease, id)
		end
		if step.press ~= nil then
			press(step.press, id)
		end
	end

	local function dragMove(drag: Drag, pos: Vector2)
		local entry, fine = drag.entry, fineHeld()
		if entry.kind == Kind.Knob then
			local abs, size = drag.frame.AbsolutePosition, drag.frame.AbsoluteSize
			local centre = abs + size / 2
			local radius = math.min(size.X, size.Y) / 2
			if drag.aim ~= nil then
				if MixKnobAimRules.isTap(radius, (pos - drag.start).Magnitude) then
					return -- a finger still inside the tap slop: the ghost stays and a lift jumps
				end
				drag.aim = nil
				knobAim.hide()
			end
			drag.angular = drag.angular or Rules.knobOutside(centre.X, centre.Y, pos.X, pos.Y, radius)
			if drag.angular then
				apply(drag.name, Rules.knobAngleValue(centre.X, centre.Y, pos.X, pos.Y), false)
			else
				apply(
					drag.name,
					Rules.knobDrag(drag.startValue, pos.X - drag.start.X, pos.Y - drag.start.Y, fine),
					fine
				)
			end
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
			local turn = drag.turn
			if turn ~= nil then
				jogMove(drag, drag.target.deck, turn, pos)
			end
		end
	end

	local function endDrag(input: InputObject)
		local drag = drags[input]
		if drag == nil then
			return
		end
		drags[input] = nil
		if drag.entry.kind == Kind.Knob and drag.touch then
			knobAim.hide()
			if drag.aim ~= nil then
				apply(drag.name, drag.aim, false) -- a tap sets the knob where the ghost showed
			end
		end
		if drag.padTimer ~= nil then
			task.cancel(drag.padTimer :: thread)
		end
		if drag.target.kind == TargetKind.Pad and drag.touch and not drag.cleared then
			beginPad(drag.target, false)
		end
		if drag.entry.kind == Kind.Jog and drag.target.deck ~= nil then
			releaseNudge(drag, drag.target.deck)
			if drag.zone == JogZone.Top then
				flush(math.huge) -- the last scrub value goes before the release
				press(Verb.ScrubRelease, drag.target.deck)
			end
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

	-- a press where a knob aims: a touch shows the ghost and waits for its lift or a drag; a mouse jumps the knob to the aimed
	-- value (not with fine held) and the drag carries on from there (MixKnobAimRules.drag is knobDrag from the jumped value)
	local function knobPress(hit: MixPanelKnobAim.Hit, input: InputObject, pos: Vector2)
		local name = hit.name
		local entry, target, dial = entries[name], Rules.target(name), view.dial(name)
		if entry == nil or target == nil or dial == nil or resetValue(name, entry) then
			return
		end
		local touch = input.UserInputType == Enum.UserInputType.Touch
		local drag: Drag = {
			name = name,
			target = target,
			entry = entry,
			frame = dial,
			start = pos,
			startValue = view.value(name),
			turn = nil,
			zone = nil,
			angular = false,
			aim = if touch then hit.value else nil,
			padTimer = nil,
			cleared = false,
			touch = touch,
		}
		if touch then
			knobAim.ghost(InputKind.Touch, hit, true)
		else
			knobAim.hide()
			local jump = MixKnobAimRules.pressValue(hit.value, fineHeld())
			if jump ~= nil then
				apply(name, jump, false)
				drag.startValue = view.value(name)
			end
		end
		drags[input] = drag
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
					turn = nil,
					zone = nil,
					angular = false,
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
			beginButton(name, clearHeld())
			drags[input] = {
				name = name,
				target = target,
				entry = { rect = entry.rect, kind = Kind.Button, role = entry.role, interactive = true },
				frame = frame,
				start = Vector2.zero,
				startValue = 0,
				turn = nil,
				zone = nil,
				angular = false,
				padTimer = nil,
				cleared = false,
				touch = false,
			}
			return
		end
		if drags[input] ~= nil then
			return -- the panel-level press (below) already took it
		end
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		if entry.kind == Kind.Knob then
			local hit = knobAim.at(pos)
			if hit ~= nil then
				knobPress(hit, input, pos)
				return
			end
			frame = view.dial(name) or frame -- a press on a knob's label turns it from the dial's centre
		end
		if resetValue(name, entry) then
			return
		end
		local abs, size = frame.AbsolutePosition, frame.AbsoluteSize
		local drag: Drag = {
			name = name,
			target = target,
			entry = entry,
			frame = frame,
			start = pos,
			startValue = view.value(name),
			turn = nil,
			zone = nil,
			angular = false,
			padTimer = nil,
			cleared = false,
			touch = input.UserInputType == Enum.UserInputType.Touch,
		}
		if entry.kind == Kind.Jog and target.deck ~= nil then
			local zone, angle =
				Rules.jogPoint(abs.X + size.X / 2, abs.Y + size.Y / 2, pos.X, pos.Y, math.min(size.X, size.Y) / 2)
			drag.turn, drag.zone = Rules.newJogTurn(angle), zone
			if zone == JogZone.Top then
				press(Verb.ScrubHold, target.deck)
			end
		end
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

	scope:add(UserInputService.InputBegan:Connect(function(input: InputObject)
		if not isPointer(input) or drags[input] ~= nil then
			return
		end
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		local hit = knobAim.at(pos) -- a press in a knob's ring margin lands outside its frame
		if hit ~= nil then
			knobPress(hit, input, pos)
		end
	end))
	scope:add(UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseMovement and next(drags) == nil then
			knobAim.ghost(InputKind.Mouse, knobAim.at(Vector2.new(input.Position.X, input.Position.Y)), false)
		end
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
			if target ~= nil and target.kind == TargetKind.Pad and not clearHeld() then
				-- a held A acts on release, or clears after the hold, as a touch does
				if down then
					view.holdPad(focus :: string, true, true)
					local name = focus :: string
					padHold = { name = name, cleared = false, timer = nil }
					local hold = padHold :: PadHold
					hold.timer = task.delay(MixConfig.HotCue.ClearHoldSeconds, function()
						hold.cleared = true
						beginPad(target, true)
					end)
				else
					endPadHold(focus :: string, target)
				end
				return
			end
			if down then
				beginButton(focus, clearHeld())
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
			knobAim.hide()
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
		-- Esc closes an open list (or the leave prompt) through the panel's close, as B does; with none open it passes, so the
		-- Roblox menu keeps Esc
		bind(ACTION_PREFIX .. Enum.KeyCode.Escape.Name, function(_, state, _)
			if not deps.panel.listOpen() or typing() then
				return Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Begin then
				deps.panel.close()
			end
			return sunk()
		end, Enum.KeyCode.Escape)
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
