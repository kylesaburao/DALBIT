--!strict
-- The sky car HUD's model (brief 68; docs/detail-notes/68/runtime.md "The rider"; the boards docs/ui-spec/sky-car-hud/,
-- rules R1 and R12; item 65): what the UI loop's HUD binds to and nothing else. It holds the local rider's current view
-- (SkyCarRide.view's, set by SkyCarClient as it changes), the pick view's destinations while the landed panel's RIDE has
-- opened it, the last press, a result the server answered, the screen place the HUD takes, and the rider's presses,
-- which SkyCarClient turns into the remote's verbs. Pure Luau, no Roblox API, so the offline test drives it; every
-- listener goes when its connection is disconnected.
--   SkyCarHudModel.new(slot, actions) -> Model
--       slot: the lift HUD's place, which the sky car HUD shares (item 65): Kit.Lifts.Hud's Side, SmallBelow and
--       SmallBottom, as LiftHudLayout.place reads them (the lift HUD claims no HudRegions region of its own).
--       actions: what each press does (SkyCarClient's: the remote's Go, Skip and Pick).
--   model.view: View?          the rider's view; nil shows no HUD (R1: a view only for a seated rider)
--   model.pick: { Dest }?      the pick view's destinations while the landed panel's RIDE has it open; it shows only
--                              with a view, and closes when the view goes or changes kind
--   model.pressed: Press?      the last press: its verb (SkyCarHudView.Verb: Go, Skip, Ride, Choose) and a Choose's bay
--   model.result: Press?       the press the server answered Failed, shown in the label's place (or the pick row's)
--                              until clearResult; it goes when the view goes or changes kind
--   model.slot: Slot
--   model.origin, model.progress   departure name and fraction flown at the current server clock tick
--   SkyCarHudModel.setView(model, view, origin?, duration?)      the view; Changed fires only when it differs (its kind, title, words,
--                                            clock, bay, destinations or whether the car carried the rider here)
--   SkyCarHudModel.openPick(model, dests), .closePick(model)   the pick view; Changed fires when it opens or closes
--   SkyCarHudModel.fail(model, verb)         the server's Failed for a remote verb (SkyCarNames.Verb): the last press
--                                            it answers (Go for Go, Skip for Skip, Ride or Choose for Pick) becomes the
--                                            result; Changed fires, so a waiting press ends. A Failed no press matches
--                                            changes nothing
--   SkyCarHudModel.clearResult(model)        the result's hold is over: Changed fires when there was one
--   SkyCarHudModel.onChanged(model, fn) -> Connection          fn(model) after each change; Connection:Disconnect()
--   SkyCarHudModel.go(model)                 RIDE NOW (answer 23)
--   SkyCarHudModel.skip(model)               SKIP (answer 1)
--   SkyCarHudModel.ride(model)               the landed panel's RIDE TO (or RIDE, which opens the pick view)
--   SkyCarHudModel.choose(model, key)        a destination picked on the pick view: the pick is sent
-- Types: Slot, Actions, Press, Model, Connection; View and Dest are SkyCarRide's.
-- Test: tests/skycar_hud_model.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarHudModel. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHudModel.luau.
local SkyCarHudView = require("./SkyCarHudView")
local SkyCarNames = require("./SkyCarNames")
local SkyCarRide = require("./SkyCarRide")

type View = SkyCarRide.View
type Dest = SkyCarRide.Dest

export type Slot = { Side: string, SmallBelow: number, SmallBottom: number }
export type Actions = {
	go: () -> (),
	skip: () -> (),
	ride: () -> (),
	choose: (key: string) -> (),
}
-- a press: its SkyCarHudView.Verb (Go, Skip, Ride, Choose), and a Choose's bay key
export type Press = { verb: SkyCarHudView.Verb, key: string? }
export type Model = {
	view: View?,
	origin: string,
	progress: number,
	pick: { Dest }?,
	pressed: Press?,
	result: Press?,
	slot: Slot,
	actions: Actions,
	listeners: { (Model) -> () },
}
export type Connection = { Disconnect: (Connection) -> () }

local PRESS = SkyCarHudView.Verb
local VERB = SkyCarNames.Verb
-- the presses each remote verb answers
local ANSWERS: { [string]: { [string]: boolean } } = {
	[VERB.Go] = { [PRESS.Go] = true },
	[VERB.Skip] = { [PRESS.Skip] = true },
	[VERB.Pick] = { [PRESS.Ride] = true, [PRESS.Choose] = true },
}

local SkyCarHudModel = {}

function SkyCarHudModel.new(slot: Slot, actions: Actions): Model
	return {
		origin = "",
		progress = 0,
		view = nil,
		pick = nil,
		pressed = nil,
		result = nil,
		slot = slot,
		actions = actions,
		listeners = {},
	}
end

local function changed(model: Model)
	-- a copy, so a listener that disconnects while it runs skips no other
	for _, fn in table.clone(model.listeners) do
		fn(model)
	end
end

local function sameDests(a: { Dest }, b: { Dest }): boolean
	if #a ~= #b then
		return false
	end
	for i, d in a do
		if d.key ~= b[i].key or d.name ~= b[i].name then
			return false
		end
	end
	return true
end

-- every field a view shows, its kind's own included
local function sameView(a: View?, b: View?): boolean
	if a == nil or b == nil then
		return a == b
	elseif a.kind ~= b.kind or a.title ~= b.title then
		return false
	elseif SkyCarRide.clock(a) ~= SkyCarRide.clock(b) then
		return false
	elseif a.kind == SkyCarRide.Kind.Countdown and b.kind == SkyCarRide.Kind.Countdown then
		return a.text == b.text
	elseif a.kind == SkyCarRide.Kind.Flying and b.kind == SkyCarRide.Kind.Flying then
		return a.text == b.text
	elseif a.kind == SkyCarRide.Kind.Waiting and b.kind == SkyCarRide.Kind.Waiting then
		return a.text == b.text
	elseif a.kind == SkyCarRide.Kind.Landed and b.kind == SkyCarRide.Kind.Landed then
		return a.text == b.text and a.dest == b.dest and a.flown == b.flown and sameDests(a.dests, b.dests)
	elseif a.kind == SkyCarRide.Kind.Pick and b.kind == SkyCarRide.Kind.Pick then
		return sameDests(a.dests, b.dests)
	end
	return false
end

function SkyCarHudModel.setView(model: Model, view: View?, departure: string?, duration: number?)
	local origin, progress = "", 0
	if view ~= nil then
		if view.kind == SkyCarRide.Kind.Landed then
			if view.flown then
				origin, progress = model.origin, 1
			end
		else
			origin = departure or ""
			if view.kind == SkyCarRide.Kind.Flying and duration ~= nil and duration > 0 and view.seconds ~= nil then
				progress = math.clamp(1 - view.seconds / duration, 0, 1)
			end
		end
	end
	if sameView(model.view, view) and model.origin == origin and model.progress == progress then
		return
	end
	model.origin, model.progress = origin, progress
	local was = model.view
	if view == nil or was == nil or was.kind ~= view.kind then
		-- a result and an open pick view belong to the view they came from
		model.pick, model.result, model.pressed = nil, nil, nil
	end
	model.view = view
	changed(model)
end

function SkyCarHudModel.openPick(model: Model, dests: { Dest })
	model.pick = dests
	changed(model)
end

function SkyCarHudModel.closePick(model: Model)
	if model.pick == nil then
		return
	end
	model.pick = nil
	changed(model)
end

function SkyCarHudModel.fail(model: Model, verb: string)
	local pressed, answers = model.pressed, ANSWERS[verb]
	if pressed == nil or answers == nil or answers[pressed.verb] ~= true then
		return
	end
	model.result = pressed
	model.pressed = nil
	changed(model)
end

function SkyCarHudModel.clearResult(model: Model)
	if model.result == nil then
		return
	end
	model.result = nil
	changed(model)
end

function SkyCarHudModel.onChanged(model: Model, fn: (Model) -> ()): Connection
	table.insert(model.listeners, fn)
	local connection: Connection = {
		Disconnect = function(_self: Connection)
			local at = table.find(model.listeners, fn)
			if at ~= nil then
				table.remove(model.listeners, at)
			end
		end,
	}
	return connection
end

function SkyCarHudModel.go(model: Model)
	model.pressed = { verb = PRESS.Go, key = nil }
	model.actions.go()
end

function SkyCarHudModel.skip(model: Model)
	model.pressed = { verb = PRESS.Skip, key = nil }
	model.actions.skip()
end

function SkyCarHudModel.ride(model: Model)
	model.pressed = { verb = PRESS.Ride, key = nil }
	model.actions.ride()
end

function SkyCarHudModel.choose(model: Model, key: string)
	model.pressed = { verb = PRESS.Choose, key = key }
	model.actions.choose(key)
end

return table.freeze(SkyCarHudModel)
