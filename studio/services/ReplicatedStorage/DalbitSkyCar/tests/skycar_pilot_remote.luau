--!strict
-- Offline tests for the screens' client of the pilot remote (ReplicatedStorage.DalbitSkyCar.SkyCarPilotRemote; brief 69).
-- They catch: a verb sent under the wrong name or with an argument it shouldn't carry (SEND AWAY of the sender's own car
-- carries none; staff's carries the car number), a reply that doesn't reach its listeners parsed, a malformed payload
-- that reaches a screen instead of being dropped, and a disconnected listener that still hears. Test data only, no Kit.
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_remote.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarPilotNames = require("../SkyCarPilotNames")
local SkyCarPilotRemote = require("../SkyCarPilotRemote")

local VERB, REPLY = SkyCarPilotNames.Verb, SkyCarPilotNames.Reply

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, message: string)
	if not cond then
		error(message, 2)
	end
end

-- a wire that records what is fired and lets the test play the server's replies
local function wire()
	local sent: { { verb: string, arg: number? } } = {}
	local listener: ((reply: unknown, a: unknown, b: unknown) -> ())? = nil
	local w: SkyCarPilotRemote.Wire = {
		warn = function() end,
		fire = function(verb: string, arg: number?)
			table.insert(sent, { verb = verb, arg = arg })
		end,
		listen = function(fn)
			listener = fn
			return function()
				listener = nil
			end
		end,
	}
	local function reply(kind: unknown, a: unknown, b: unknown)
		local fn = listener
		if fn ~= nil then
			fn(kind, a, b)
		end
	end
	return w, sent, reply
end

test("each client call fires its verb, SEND AWAY with the car only when staff sends another's", function()
	local w, sent = wire()
	local client = SkyCarPilotRemote.link(w)
	client.summon()
	client.sendAway(nil)
	client.sendAway(7)
	client.lock()
	client.unlock()
	client.exit()
	client.askSection()
	client.askRows()
	local want =
		{ VERB.Summon, VERB.SendAway, VERB.SendAway, VERB.Lock, VERB.Unlock, VERB.Exit, VERB.Section, VERB.Rows }
	check(#sent == #want, "sent " .. #sent)
	for i, verb in want do
		check(sent[i].verb == verb, "call " .. i .. " sent " .. sent[i].verb)
	end
	check(sent[2].arg == nil and sent[3].arg == 7, "the send-away car argument is wrong")
end)

test("a Section reply reaches its listener typed, and a car of nil is allowed", function()
	local w, _, reply = wire()
	local client = SkyCarPilotRemote.link(w)
	local got: SkyCarPilotRemote.Section? = nil
	client.onSection(function(s)
		got = s
	end)
	reply(REPLY.Section, { summon = "Wait", wait = 24, readyAt = 100.5, getVip = false, sendAway = true }, nil)
	local s = got
	check(
		s ~= nil and s.summon == "Wait" and s.wait == 24 and s.readyAt == 100.5 and s.sendAway and s.car == nil,
		"section lost"
	)
end)

test("Rows and Failed replies reach their listeners", function()
	local w, _, reply = wire()
	local client = SkyCarPilotRemote.link(w)
	local rows: { SkyCarPilotRemote.Row }? = nil
	local refusal: SkyCarPilotRemote.Failed? = nil
	client.onRows(function(r)
		rows = r
	end)
	client.onFailed(function(f)
		refusal = f
	end)
	reply(REPLY.Rows, { { car = 3, plate = "VIP", pilot = "Sora", riders = 2 } }, nil)
	reply(REPLY.Failed, VERB.Summon, SkyCarPilotNames.Reason.NoSpot)
	local r, f = rows, refusal
	check(r ~= nil and #r == 1 and r[1].car == 3 and r[1].pilot == "Sora" and r[1].riders == 2, "rows lost")
	check(f ~= nil and f.what == VERB.Summon and f.reason == SkyCarPilotNames.Reason.NoSpot, "failed lost")
end)

test("a malformed reply is dropped, not shown", function()
	local w, _, reply = wire()
	local client = SkyCarPilotRemote.link(w)
	local heard = 0
	client.onSection(function()
		heard += 1
	end)
	client.onRows(function()
		heard += 1
	end)
	client.onFailed(function()
		heard += 1
	end)
	reply(REPLY.Section, { summon = "Ready" }, nil)
	reply(REPLY.Rows, { { car = "x" } }, nil)
	reply(REPLY.Failed, 5, nil)
	reply("Unknown", {}, nil)
	check(heard == 0, "a malformed reply reached a screen " .. heard .. " times")
end)

test("a disconnected listener hears nothing more", function()
	local w, _, reply = wire()
	local client = SkyCarPilotRemote.link(w)
	local heard = 0
	local stop = client.onFailed(function()
		heard += 1
	end)
	reply(REPLY.Failed, VERB.Summon, SkyCarPilotNames.Reason.Busy)
	stop()
	reply(REPLY.Failed, VERB.Summon, SkyCarPilotNames.Reason.Busy)
	check(heard == 1, "heard " .. heard)
end)

test("closing one client disconnects its whole wire and leaves another live", function()
	local one, _, replyOne = wire()
	local two, _, replyTwo = wire()
	local first, second = SkyCarPilotRemote.link(one), SkyCarPilotRemote.link(two)
	local heard = 0
	first.onRows(function()
		heard += 1
	end)
	second.onRows(function()
		heard += 1
	end)
	replyOne(REPLY.Rows, {}, nil)
	first.disconnect()
	replyOne(REPLY.Rows, {}, nil)
	replyTwo(REPLY.Rows, {}, nil)
	second.disconnect()
	check(heard == 2, "stale or missing wire notifications " .. heard)
end)

print(passed .. " passed, " .. #failed .. " failed")
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, ", "))
end
