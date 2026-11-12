--!strict
-- WorkToolsPress: what a work tool's use press sends (brief 61 item 88; mech-design.md section 2 "The use press",
-- "A wrong tool", "Holds are held uses"), WorkTools' part. It acts on WorkToolsRules.press's act: a wrong tool plays
-- Kit.Food.Hand.Sounds.Spot for this player only and sends nothing; Do sends (WorkNames.Request.Do, verb, id); a held
-- step sends (Hold, verb, id) at the begin and its one Do at the release, the cap (holdSeconds, WorkView's offerHold) or
-- the tool going away, whichever is first (WorkHoldPress's latch); a right or wrong MATCH sends (Match, plate, ticket),
-- a wrong one blinking both; the bell sends (Call, ticket), ticket nil for a ring with no tray to call. A press that sends nothing for a reason warns once per
-- reason. Holding tells who reads a held use (LineHudView's rim) when one begins and ends.
--
--   WorkToolsPress.new(scope, deps) -> Press
--     deps.rules        WorkToolsRules' rules
--     deps.send(...)    WorkState.send
--     deps.holdSeconds(offer) -> number   a held step's cap
--     deps.blink(plateKey, ticketKey)     a wrong MATCH's blink
--     deps.changed()    the picked plate may have changed (the outline redraws)
--   press.press(key, r, heldTool, input)  a use press on key (r: what it takes now; nil sends nothing); input is
--                                         WorkToolsRules.holdBy's for the press's input
--   press.release(input)                  an input ended (WorkToolsRules.holdBy's for it): the held use it began, if
--                                         any, ends (its Do goes)
--   press.stop()                          the tool went away: a held use ends (its Do goes)
--   press.two                             the PASS's two-step state (WorkToolsRules.twoStep), for prune and the outline
--   press.Holding.changed                 RBXScriptSignal fired with (key: string?, startedAt: number?) as a held use
--                                         begins (its target's key, os.clock() at the begin) and ends (nil, nil)
--   press.Holding.get() -> (string?, number?)   the held use's key and begin, or nil, nil
-- Types: Press, Holding, Deps, Input. ModuleScript at ReplicatedStorage.DalbitPlayer.WorkToolsPress. Mirror of
-- studio/player/client/WorkToolsPress.luau.
local SoundService = game:GetService("SoundService")

local Kit = require("../DalbitShared/Kit")
local SayOnce = require("../DalbitShared/SayOnce")
local Scope = require("../DalbitShared/Scope")
local WorkClientNames = require("./WorkClientNames")
local WorkGearNames = require("../DalbitWork/WorkGearNames")
local WorkGearRules = require("../DalbitWork/WorkGearRules")
local WorkHoldPress = require("./WorkHoldPress")
local WorkNames = require("../DalbitWork/WorkNames")
local WorkToolsRules = require("./WorkToolsRules")

local WorkToolsPress = {}

export type Input = InputObject | Enum.UserInputType | Enum.KeyCode
export type Holding = { changed: RBXScriptSignal, get: () -> (string?, number?) }
export type Deps = {
	rules: WorkToolsRules.Rules,
	send: (action: string, ...any) -> (),
	holdSeconds: (offer: WorkToolsRules.Offer) -> number,
	blink: (plateKey: string, ticketKey: string) -> (),
	changed: () -> (),
}
export type Press = {
	press: (key: string?, r: WorkToolsRules.Resolved?, heldTool: string?, input: Input) -> (),
	release: (input: Input) -> (),
	stop: () -> (),
	two: WorkToolsRules.TwoStep,
	Holding: Holding,
}

type Held = { key: string, verb: string, id: string, input: Input, at: number }

local MODULE = WorkClientNames.Warn .. "WorkToolsPress: "
local REQUEST, TARGET, ACT = WorkNames.Request, WorkGearNames.Target, WorkToolsRules.Act
local SPOT = Kit.Food.Hand.Sounds.Spot

-- the soft tick, made on first use; nil (warned once) while Kit names no asset for it
local function tickSound(scope: Scope.Scope, say: SayOnce.Say): () -> ()
	local sound: Sound? = nil
	return function()
		if sound == nil then
			local asset = Kit.Sound.Assets[SPOT]
			if asset == nil then
				say(SPOT, MODULE .. "no Kit.Sound.Assets." .. SPOT .. ": a wrong tool is silent")
				return
			end
			local s = Instance.new("Sound")
			s.SoundId = "rbxassetid://" .. asset.id
			s.Volume = asset.volume
			s.Parent = SoundService
			sound = scope:add(s)
		end
		SoundService:PlayLocalSound(sound :: Sound)
	end
end

function WorkToolsPress.new(scope: Scope.Scope, deps: Deps): Press
	local say = SayOnce.new(warn)
	local tick = tickSound(scope, say)
	local two = deps.rules.twoStep()
	local latch = WorkHoldPress.new()
	local holdingEvent = scope:add(Instance.new("BindableEvent"))
	local held: Held? = nil
	local serial = 0

	local function endHold()
		local h = held
		held = nil
		if h ~= nil then
			holdingEvent:Fire(nil, nil)
			if latch.finish() then
				deps.send(REQUEST.Do, h.verb, h.id)
			end
		end
	end

	local function beginHold(key: string, offer: WorkToolsRules.Offer, input: Input)
		endHold()
		latch.began()
		serial += 1
		local mine = serial
		local at = os.clock()
		held = { key = key, verb = offer.verb, id = offer.id, input = input, at = at }
		deps.send(REQUEST.Hold, offer.verb, offer.id)
		holdingEvent:Fire(key, at)
		task.delay(deps.holdSeconds(offer), function()
			if serial == mine then
				endHold()
			end
		end)
	end

	local function act(key: string, r: WorkToolsRules.Resolved, a: WorkToolsRules.Action, input: Input)
		if a.act == ACT.Wrong then
			tick()
		elseif a.act == ACT.Do then
			deps.send(REQUEST.Do, a.verb, a.id)
		elseif a.act == ACT.Hold and r.offer ~= nil then
			beginHold(key, r.offer, input)
		elseif a.act == ACT.Match and a.plate ~= nil and a.ticket ~= nil then
			deps.send(REQUEST.Match, a.plate, a.ticket)
			if a.right ~= true then
				deps.blink(
					WorkGearRules.targetKey(TARGET.Plate, tostring(a.plate)),
					WorkGearRules.targetKey(TARGET.Ticket, tostring(a.ticket))
				)
			end
		elseif a.act == ACT.Call then
			deps.send(REQUEST.Call, a.ticket)
		elseif a.why ~= nil then
			say(a.why, MODULE .. "a press on " .. key .. " sends nothing (" .. a.why .. ")")
		end
	end

	local press = {} :: Press
	press.two = two
	press.Holding = {
		changed = holdingEvent.Event,
		get = function(): (string?, number?)
			local h = held
			if h == nil then
				return nil, nil
			end
			return h.key, h.at
		end,
	}

	function press.press(key: string?, r: WorkToolsRules.Resolved?, heldTool: string?, input: Input)
		if key == nil or r == nil or heldTool == nil then
			return -- nothing in reach to take: a press on nothing sends nothing
		end
		act(key, r, deps.rules.press(r, heldTool, two), input)
		deps.changed()
	end

	function press.release(input: Input)
		local h = held
		if h ~= nil and h.input == input then
			endHold()
		end
	end

	press.stop = endHold
	scope:add(endHold)
	return press
end

return table.freeze(WorkToolsPress)
