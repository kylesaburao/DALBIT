--!strict
-- Offline tests of JobPress's presses on the work tools (brief 61 item 88; mech-design.md sections 2 and 3): the tool
-- check (the right tool, a wrong one, an offer with no tool, no tool out), RUN as two presses, TAKE TRAY calling
-- StaffBus.carry, DELIVER calling StaffBus.setDown, a hold's closing Do with the tool gone, a hold ended ungraded, the
-- bell (any tool rings it; it calls only the player's own matched tray on the pass), and an unconverted verb (MIX)
-- pressed with no tool. Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitWork/tests/jobpress.luau studio/services/ServerScriptService/DalbitWork/JobPress.luau studio/services/ServerScriptService/DalbitWork/Jobs.luau
-- The Luau command line can't give a required module globals, so JobPress comes in as text and loads here behind a fake
-- environment: its pure requires (JobRules, WorkGearRules, the names, npc Service) are the real modules, its Roblox ones
-- (JobOffers, LineHooks, LinePress, PlayerBody, the tableside seams) fakes that record what they are asked.
local pressSrc, jobsSrc = ...
assert(jobsSrc ~= nil, "pass Jobs.luau source (see the header)")
assert(pressSrc ~= nil, "pass JobPress.luau's source (see the header)")

local JobRules = require("../../../ReplicatedStorage/DalbitWork/JobRules")
local LineRules = require("../../../ReplicatedStorage/DalbitLine/LineRules")
local WorkGearNames = require("../../../ReplicatedStorage/DalbitWork/WorkGearNames")
local WorkGearRules = require("../../../ReplicatedStorage/DalbitWork/WorkGearRules")
local WorkNames = require("../../../ReplicatedStorage/DalbitWork/WorkNames")
local WorkPaths = require("../WorkPaths")
local Service = require("../../../../npc/Service")

local Kind, Offer, Request, Verb = WorkNames.Kind, WorkNames.Offer, WorkNames.Request, WorkNames.Verb
local T, Target, key = WorkGearNames.Tool, WorkGearNames.Target, WorkGearRules.targetKey

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
		return true
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a: unknown, b: unknown, what: string?)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(b), tostring(a)), 2)
	end
end

-- a point whose difference from any other is 0 studs: every offer is in reach
local POINT: any = setmetatable({}, {
	__sub = function()
		return { Magnitude = 0 }
	end,
})
local ZONE, ROLE = "Kitchen", "Runner"
local LIFT_LOAD, SET_DOWN = 11, 22 -- the fake Kit.Npc.Anim ids, told apart by the gesture fake

-- the module's Roblox side: requires by instance path give the real pure modules, by string the fakes
local function harness(): any
	local h: any = {
		now = 0,
		tool = nil,
		offers = {},
		carried = {},
		laid = {},
		unloaded = {},
		gestures = {},
		done = {},
		said = {},
		holdEnded = 0,
	}
	local function path(name: string): any
		return setmetatable({ name = name }, {
			__index = function(t: any, k: string): any
				return path(t.name .. "." .. k)
			end,
		})
	end
	local byPath: { [string]: any } = {
		["ReplicatedStorage.DalbitLine.LineRules"] = LineRules,
		["ReplicatedStorage.DalbitWork.JobRules"] = JobRules,
		["ReplicatedStorage.DalbitWork.WorkGearNames"] = WorkGearNames,
		["ReplicatedStorage.DalbitWork.WorkGearRules"] = WorkGearRules,
		["ReplicatedStorage.DalbitWork.WorkNames"] = WorkNames,
	}
	local q: any = { jobs = {} }
	local k: any = { q = q, tickets = {} }
	h.q, h.k = q, k
	local fakes: { [string]: any } = {
		["./JobOffers"] = {
			queueOf = function(): (any, any)
				return k, q
			end,
			offers = function(): any
				return h.offers
			end,
		},
		["./JobTypes"] = {},
		["./LineHooks"] = {
			stopped = function() end,
			began = function() end,
			holdBegan = function()
				h.holdBegan = true
			end,
			holdEnded = function()
				h.holdEnded += 1
			end,
			step = function(_: any, step: string): boolean
				h.stepped = step
				return true
			end,
		},
		["./LinePress"] = {
			stamp = function() end,
			holdStep = function(offers: any, verb: any, id: any, stepVerb: string, _: any): string?
				for _, o in offers do
					if o.id == id and o.verb == verb and verb == stepVerb then
						return o.step
					end
				end
				return nil
			end,
		},
		["./PlayerBody"] = {
			rootOf = function(): any
				return { Position = POINT }
			end,
			bow = function(_: any, id: number)
				table.insert(h.gestures, id)
			end,
		},
		["./TablesideHooks"] = { stopped = function() end },
		["./TablesidePress"] = {
			is = function(): boolean
				return false
			end,
		},
		["./WorkPaths"] = WorkPaths,
	}
	local env: any = {
		type = type,
		table = table,
		string = string,
		os = os,
		math = math,
		pcall = pcall,
		tostring = tostring,
		setmetatable = setmetatable,
		game = {
			GetService = function(_: any, service: string): any
				return path(service)
			end,
		},
		workspace = {
			GetServerTimeNow = function(): number
				return h.now
			end,
		},
		require = function(m: any): any
			local got = if type(m) == "string" then fakes[m] else byPath[m.name]
			assert(
				got ~= nil,
				"JobPress requires an unfaked module: " .. tostring(if type(m) == "string" then m else m.name)
			)
			return got
		end,
	}
	local chunk, err = loadstring(pressSrc, "JobPress")
	assert(chunk ~= nil, tostring(err))
	setfenv(chunk, env)
	h.JobPress = chunk()
	h.loadEnv, h.fakes, h.byPath = env, fakes, byPath
	h.player = { UserId = 1 }
	h.p = {
		player = h.player,
		verbs = { [Verb.Run] = true, [Verb.Carry] = true, [Verb.Plate] = true, [Verb.Mix] = true, [Verb.Cook] = true },
		role = ROLE,
		zones = { [ZONE] = true },
		steppedAt = 0,
		lineAt = 0,
	}
	local roles = { [ROLE] = true }
	h.env = {
		ctx = {
			W = { StationReach = 1, ReachSlack = 1, Client = {}, Pass = {}, Cook = {}, Bar = { Recipes = {} } },
			Kit = {
				Npc = {
					JobRoles = { [Kind.Lift] = roles, [Kind.Carry] = roles, [Kind.Plate] = roles, [Kind.Cook] = roles },
					Anim = { LiftLoad = LIFT_LOAD, TraySetDown = SET_DOWN },
				},
				Food = { Kitchen = { Zone = ZONE } },
				Sound = { Assets = {} },
			},
			say = function(reason: string)
				table.insert(h.said, reason)
			end,
			kitchen = function(): any
				return k
			end,
			Service = Service,
			KitchenModule = {
				get = function(_: any, id: number): any
					return k.tickets[id]
				end,
				STATE = { Ready = "Ready", Plating = "Plating", Plated = "Plated", Loading = "Loading" },
			},
			menu = {},
			done = function(_: any, verb: string)
				table.insert(h.done, verb)
			end,
			team = { hand = function() end },
			front = {
				press = function(): boolean?
					return nil
				end,
				claimOrder = function(): any
					return nil
				end,
			},
			StaffBus = {
				carry = function(_: any, id: number): boolean
					table.insert(h.carried, id)
					return true
				end,
				setDown = function(_: any, id: number): boolean?
					table.insert(h.laid, id)
					h.heldAtSetDown = h.p.ticket
					return true
				end,
				unload = function(id: number)
					table.insert(h.unloaded, id)
				end,
			},
			heldTool = function(): string?
				return h.tool
			end,
		},
		stations = {
			station = function(): any
				return { Position = POINT }
			end,
			tableAt = function(): any
				return POINT
			end,
			numberOf = function(): number?
				return nil
			end,
		},
		players = { [h.player] = h.p },
		called = {},
		passSeed = 1,
	}
	-- an open job of kind for ticket id on the queue, its ticket on the kitchen
	function h.post(kind: string, id: number, ticket: any?)
		table.insert(q.jobs, { kind = kind, ticket = id, zone = ZONE, posted = 0, priority = 0 })
		local t = ticket or {}
		t.id = id
		t.job = q.jobs[#q.jobs]
		k.tickets[id] = t
	end
	function h.press(verb: string, a: unknown, b: unknown): boolean
		return h.JobPress.request(h.env, h.player, verb, a, b)
	end
	return h
end

test("host earns a greeting only for another present player or a waiting party", function()
	local Staff = require("../../../../npc/Staff")
	local h = harness()
	local m = Staff.newHost(0)
	local other, party = {}, { size = 3 }
	local waiting: { [any]: boolean } = { [other] = true, [party] = true, [h.player] = true }
	local guests, size = 0, nil :: number?
	h.env.ctx.Kit.Npc.Anim.Bow = 33
	h.env.ctx.W.Client.NoGuest = "empty"
	h.p.verbs[Verb.Greet] = true
	h.offers = { { id = Offer.Greet, verb = Offer.Greet, at = POINT } }
	h.env.ctx.StaffBus.greet = function(taker: any): number?
		size = Staff.takeGuest(m, taker, function(guest: any): boolean
			return waiting[guest] == true
		end, function(p: any): boolean
			if p ~= party then
				return false
			end
			guests += p.size
			return true
		end)
		return size
	end
	local function press(count: number, expected: number?)
		eq(h.press(Request.Do, Offer.Greet, Offer.Greet), true)
		eq(size, expected)
		eq(#h.done, count)
		eq(#h.gestures, count)
	end

	for _ = 1, 3 do
		Staff.crossCore(m, h.player, h.player, true, false, true)
		eq(#m.queue, 0)
		press(0, nil)
	end
	Staff.crossCore(m, other, h.player, true, false, false) -- descending out of the lobby
	eq(#m.queue, 0)
	Staff.crossCore(m, h.player, nil, true, false, true)
	Staff.updateHost(m, 0, { GreetTime = 1 })
	Staff.arrive(m, {}, {})
	press(0, nil)
	eq(m.deadline, nil)
	Staff.arrive(m, other, nil)
	Staff.updateHost(m, 0, { GreetTime = 1 })
	waiting[other] = false
	Staff.arrive(m, h.player, nil)
	press(0, nil)
	waiting[other] = true
	Staff.crossCore(m, other, h.player, true, false, true)
	press(1, 0)
	local refused = {}
	waiting[refused] = true
	Staff.arrive(m, refused, refused)
	Staff.arrive(m, party, party)
	press(2, party.size)
	press(2, nil)
	eq(guests, party.size)
	eq(h.done[1], Verb.Greet)
end)

local function deliverOffer(ticket: number): any
	return {
		id = string.format(WorkNames.OfferId.Deliver, tostring(ticket)),
		verb = Offer.Deliver,
		at = POINT,
		tool = T.Tray,
		target = key(Target.Table),
		ticket = ticket,
	}
end

test("tool check: the offer's tool takes it; a wrong tool, or none out, takes nothing", function()
	-- catches a press the server takes with the wrong tool, or with no work tool out
	local h = harness()
	h.post(Kind.Carry, 5, { lane = ZONE })
	local o =
		{ id = key(Target.PassTray), verb = Offer.Carry, at = POINT, tool = T.Tray, target = key(Target.PassTray) }
	h.offers = { o }
	h.tool = T.Knife
	eq(h.press(Request.Do, o.verb, o.id), false, "a wrong tool")
	eq(h.p.job, nil, "nothing taken")
	h.tool = nil
	eq(h.press(Request.Do, o.verb, o.id), false, "no tool out")
	eq(h.p.job, nil, "nothing taken")
	eq(h.q.jobs[1].staff, nil, "the job still open")
	h.tool = T.Tray
	eq(h.press(Request.Do, o.verb, o.id), true, "the right tool")
	eq(h.p.job, h.q.jobs[1], "taken")
end)

test("tool check: COOK names no tool, but a work tool must be out", function()
	-- catches a COOK taken bare-handed, or one refused for a tool it does not name
	local h = harness()
	h.post(Kind.Cook, 7)
	local o = { id = Offer.Cook, verb = Offer.Cook, at = POINT, target = key(Target.Slip) }
	h.offers = { o }
	eq(h.press(Request.Do, o.verb, o.id), false, "no tool out")
	eq(h.p.job, nil)
	h.tool = T.Ladle
	eq(h.press(Request.Do, o.verb, o.id), true, "any kitchen tool")
	eq(h.done[1], Verb.Cook, "taken (nothing on it cooks, so done at the rail)")
end)

test("tool check: a hold begins only with the step's tool", function()
	-- catches a held step (SIMMER) begun with the wrong tool
	local h = harness()
	h.p.cook = { method = "Stew", i = 2 }
	local o = {
		id = "s",
		verb = Offer.Step,
		at = POINT,
		step = "Simmer",
		tool = T.Ladle,
		target = key(Target.Food, "7"),
	}
	h.offers = { o }
	h.tool = T.Knife
	eq(h.press(Request.Hold, o.verb, o.id), false, "the knife")
	eq(h.holdBegan, nil)
	h.tool = T.Ladle
	eq(h.press(Request.Hold, o.verb, o.id), true, "the ladle")
	eq(h.holdBegan, true)
end)

test("the cook's times: stepAt at each step's press, holdAt from the hold until its Do", function()
	-- catches a pot that keeps its hold after the release, or a FLIP timed from the take instead of the FRY
	local h = harness()
	h.post(Kind.Cook, 7)
	h.q.jobs[1].staff = h.player
	h.p.job, h.p.ticket = h.q.jobs[1], 7
	h.p.cook = { method = "Fry", i = 1 }
	h.env.ctx.W.Cook = { Methods = { Fry = { steps = { "Fry", "Flip", "Plate" }, station = "Grill" } }, Holds = {} }
	h.tool = T.Spatula
	local function stepOffer(step: string, i: number): any
		local id = string.format(WorkNames.OfferId.Step, "7", i)
		return { id = id, verb = Offer.Step, at = POINT, step = step, tool = T.Spatula, target = key(Target.Food, "7") }
	end
	h.now = 10
	h.offers = { stepOffer("Fry", 1) }
	eq(h.press(Request.Do, Offer.Step, h.offers[1].id), true)
	eq(h.p.cook.i, 2, "FRY done")
	eq(h.p.stepAt, 10, "FLIP's clock starts at the FRY")
	h.now = 12
	h.offers = { stepOffer("Flip", 2) }
	eq(h.press(Request.Hold, Offer.Step, h.offers[1].id), true)
	eq(h.p.holdAt, 12, "the hold's begin")
	h.now = 15
	eq(h.press(Request.Do, Offer.Step, h.offers[1].id), true)
	eq(h.p.holdAt, nil, "cleared by its Do")
	eq(h.p.stepAt, 15, "PLATE's clock")
end)

test("a hold's closing Do is graded wherever the tool is now; a tool switched mid-hold is its release", function()
	-- catches the server refusing the release Do once the tool's reparent arrives first (JOB-R1-5): the pot kept
	-- simmering (holdAt set) and THE LINE never hearing the step
	local h = harness()
	h.post(Kind.Cook, 7)
	h.q.jobs[1].staff = h.player
	h.p.job, h.p.ticket = h.q.jobs[1], 7
	h.p.cook = { method = "Stew", i = 1 }
	h.env.ctx.W.Cook = { Methods = { Stew = { steps = { "Simmer", "Plate" }, station = "Hob" } }, Holds = {} }
	local id = string.format(WorkNames.OfferId.Step, "7", 1)
	local o =
		{ id = id, verb = Offer.Step, at = POINT, step = "Simmer", tool = T.Ladle, target = key(Target.Food, "7") }
	h.offers = { o }
	h.tool = T.Ladle
	h.now = 20
	eq(h.press(Request.Hold, o.verb, o.id), true, "the hold begins with the ladle")
	h.tool = nil -- stowed: the Tool's reparent reaches the server before the Do
	h.now = 23
	eq(h.press(Request.Do, o.verb, o.id), true, "the closing Do is taken")
	eq(h.stepped, "Simmer", "THE LINE grades it")
	eq(h.p.cook.i, 2, "the step advances")
	eq(h.p.holdAt, nil, "the hold ends")
	h.tool = T.Knife
	h.offers = { { id = "p", verb = Offer.Step, at = POINT, step = "Plate", tool = T.Ladle, target = o.target } }
	eq(h.press(Request.Do, Offer.Step, "p"), false, "with no hold, a step still needs its tool")
	eq(h.p.cook.i, 2)
end)

test("a hold the server ends without a grade tells LineHooks: an out-of-reach closing Do, the job dropped", function()
	-- catches a hold cleared with no word to THE LINE (JOB-R1-5's gap), so its hold start outlives the hold
	local h = harness()
	h.post(Kind.Cook, 7)
	h.q.jobs[1].staff = h.player
	h.p.job, h.p.ticket = h.q.jobs[1], 7
	h.p.cook = { method = "Stew", i = 1 }
	h.env.ctx.W.Cook = { Methods = { Stew = { steps = { "Simmer", "Plate" }, station = "Hob" } }, Holds = {} }
	local id = string.format(WorkNames.OfferId.Step, "7", 1)
	local o =
		{ id = id, verb = Offer.Step, at = POINT, step = "Simmer", tool = T.Ladle, target = key(Target.Food, "7") }
	h.offers = { o }
	h.tool = T.Ladle
	eq(h.press(Request.Hold, o.verb, o.id), true)
	o.at = nil -- the cook walked out of reach
	eq(h.press(Request.Do, o.verb, o.id), true, "the closing Do is taken")
	eq(h.p.holdAt, nil, "the hold ends")
	eq(h.stepped, nil, "ungraded")
	eq(h.holdEnded, 1, "THE LINE hears the hold end")
	o.at = POINT
	eq(h.press(Request.Hold, o.verb, o.id), true)
	eq(h.press(Request.Do, o.verb, o.id), true, "a graded close")
	eq(h.stepped, "Simmer")
	eq(h.holdEnded, 1, "a graded close is LineHooks.step's, not an ungraded end")
	o.step = "Plate"
	eq(h.press(Request.Hold, o.verb, o.id), true)
	h.JobPress.drop(h.p)
	eq(h.holdEnded, 2, "a dropped job's hold is told too")
	h.JobPress.drop(h.p)
	eq(h.holdEnded, 2, "with no hold, nothing")
end)

test("an unconverted verb (MIX) is pressed with no tool out", function()
	-- catches the tool check reaching a job still on its prompt (the bars until slice 2)
	local h = harness()
	h.offers = { { id = Offer.Mix, verb = Offer.Mix, at = POINT } }
	h.tool = nil
	eq(h.press(Request.Do, Offer.Mix, Offer.Mix), true)
	eq(h.p.mix ~= nil, true, "the mixer opens")
	h.post(Kind.Plate, 8, { state = "Ready", lane = ZONE })
	h.tool = T.Cloth
	eq(h.press(Request.Match, 8, 8), false, "MATCH blocked while mixing")
	eq(h.q.jobs[1].staff, nil)
	eq(h.press(Request.Close, nil, nil), true)
	eq(h.press(Request.Match, 8, 8), true)
	eq(#h.said, 0, "nothing said")
end)

test("RUN: TRAY on the matched tray takes its Lift job and boards; TRAY on the rack loads it", function()
	-- catches a RUN finished in one press, the wrong ticket taken, or a load with no LiftLoad gesture
	local h = harness()
	h.post(Kind.Lift, 3)
	h.post(Kind.Lift, 9)
	local first = key(Target.PassTray, "9")
	h.offers = { { id = first, verb = Offer.Run, at = POINT, tool = T.Tray, target = first, ticket = 9 } }
	h.tool = T.Tray
	eq(h.press(Request.Do, Offer.Run, first), true)
	eq(h.p.ticket, 9, "the pressed tray's ticket, not the oldest")
	eq(h.p.job.kind, Kind.Lift)
	eq(h.carried[1], 9, "its boards in hand")
	eq(#h.done, 0, "not finished yet")
	local lift = h.p.job
	h.post(Kind.Plate, 8, { state = "Ready", lane = ZONE })
	h.tool = T.Cloth
	h.offers = {}
	eq(h.press(Request.Match, 8, 8), false, "MATCH cannot replace RUN")
	eq(h.p.job, lift)
	eq(lift.staff, h.player)
	eq(h.q.jobs[3].staff, nil, "plate is still available")
	eq(h.p.ticket, 9)
	eq(#h.done, 0)
	h.tool = T.Tray
	local rack = key(Target.LiftRack)
	h.offers = { { id = Offer.Run, verb = Offer.Run, at = POINT, tool = T.Tray, target = rack, ticket = 9 } }
	eq(h.press(Request.Do, Offer.Run, Offer.Run), true)
	eq(h.done[1], Verb.Run, "finished as a RUN")
	eq(h.p.job, nil)
	eq(h.gestures[1], LIFT_LOAD)
	eq(#h.laid, 0, "the rack's load is TrayCarry's, not a set-down")
end)

test("TAKE TRAY: carry holds the set; at the rack the tray comes off the car first; DELIVER sets it down", function()
	-- catches a carry never called, a pass press taking a lower tray, or a delivery with no set-down
	local h = harness()
	h.post(Kind.Carry, 4, { lift = true, lane = ZONE })
	h.post(Kind.Carry, 6, { lift = false, lane = ZONE })
	h.tool = T.Tray
	local pass = key(Target.PassTray)
	h.offers = { { id = pass, verb = Offer.Carry, at = POINT, tool = T.Tray, target = pass } }
	eq(h.press(Request.Do, Offer.Carry, pass), true)
	eq(h.p.ticket, 6, "the pass's tray, not the lower one")
	eq(h.carried[1], 6)
	eq(#h.unloaded, 0, "nothing off the car")
	local d = deliverOffer(6)
	h.offers = { d }
	eq(h.press(Request.Do, d.verb, d.id), true)
	eq(h.done[1], Verb.Carry, "the Carry finished")
	eq(h.laid[1], 6, "set down")
	eq(h.heldAtSetDown, 6, "set down while the Carry is still the player's")
	eq(h.gestures[1], SET_DOWN)
	local rack = key(Target.LiftRack)
	h.offers = { { id = rack, verb = Offer.Carry, at = POINT, tool = T.Tray, target = rack } }
	eq(h.press(Request.Do, Offer.Carry, rack), true)
	eq(h.p.ticket, 4)
	eq(h.unloaded[1], 4, "off the rack")
	eq(h.carried[2], 4, "then held")
end)

test("DELIVER credits only the current worker on a verified ticket once", function()
	for _, mode in { "ok", "failed", "self", "stale", "reassigned", "exit", "cancel", "npc" } do
		local h = harness()
		local diner = if mode == "self" then h.player else { UserId = 2 }
		local ticket: any = { lift = false, lane = ZONE, owner = diner }
		h.post(Kind.Carry, 6, ticket)
		local pass = key(Target.PassTray)
		h.tool = T.Tray
		h.offers = { { id = pass, verb = Offer.Carry, at = POINT, tool = T.Tray, target = pass } }
		h.press(Request.Do, Offer.Carry, pass)
		local count = 0
		h.env.ctx.fed = function(worker: any, recipient: any, id: number)
			eq(worker, h.player)
			eq(recipient, diner)
			eq(id, 6)
			eq(ticket.job.done, true)
			count += 1
		end
		h.env.ctx.StaffBus.setDown = function(): (boolean, any)
			if mode == "reassigned" then
				ticket.job.staff = diner
			elseif mode == "exit" then
				h.env.players[h.player] = nil
			elseif mode == "cancel" then
				h.k.tickets[6] = nil
			elseif mode == "npc" then
				return true, nil
			end
			return mode ~= "failed", { ticket = if mode == "stale" then {} else ticket, diner = diner }
		end
		local d = deliverOffer(6)
		h.offers = { d }
		h.press(Request.Do, d.verb, d.id)
		h.press(Request.Do, d.verb, d.id)
		eq(count, if mode == "ok" then 1 else 0, mode)
		if mode == "failed" then
			eq(h.done[1], Verb.Carry, "ordinary carry fallback preserved")
		end
	end
end)

test("a bar lane's Carry stays on its prompt: no carry on the take, no set-down on the delivery", function()
	-- catches a drink pushed through the player's tray hand before slice 2 converts the bars
	local h = harness()
	h.post(Kind.Carry, 12, { lift = false, lane = "SomeBar" })
	h.offers = { { id = Offer.Carry, verb = Offer.Carry, at = POINT } }
	h.tool = nil
	eq(h.press(Request.Do, Offer.Carry, Offer.Carry), true, "taken with no tool")
	eq(h.p.ticket, 12)
	eq(#h.carried, 0, "no carry")
	h.offers =
		{ { id = string.format(WorkNames.OfferId.Deliver, "12"), verb = Offer.Deliver, at = POINT, ticket = 12 } }
	eq(h.press(Request.Do, Offer.Deliver, h.offers[1].id), true, "delivered with no tool")
	eq(h.done[1], Verb.Carry)
	eq(#h.laid, 0, "no set-down")
	eq(#h.gestures, 0, "no gesture")
end)

test("the untargeted TAKE TRAY takes only a bar lane's Carry, never a kitchen tray", function()
	-- catches the bar lane's prompt taking the oldest kitchen tray bare-handed, past the TRAY check
	local h = harness()
	h.post(Kind.Carry, 6, { lift = false, lane = ZONE })
	h.post(Kind.Carry, 12, { lift = false, lane = "SomeBar" })
	h.offers = { { id = Offer.Carry, verb = Offer.Carry, at = POINT } }
	h.tool = nil
	eq(h.press(Request.Do, Offer.Carry, Offer.Carry), true)
	eq(h.p.ticket, 12, "the bar's drink, not the older kitchen tray")
	eq(h.q.jobs[1].staff, nil, "the kitchen tray still open")
	eq(#h.carried, 0, "no carry")
	local only = harness()
	only.post(Kind.Carry, 6, { lift = false, lane = ZONE })
	only.post(Kind.Carry, 4, { lift = true, lane = ZONE })
	only.offers = { { id = Offer.Carry, verb = Offer.Carry, at = POINT } }
	only.press(Request.Do, Offer.Carry, Offer.Carry)
	eq(only.p.job, nil, "with only kitchen trays posted, nothing taken")
	eq(#only.carried, 0, "nothing carried")
	eq(#only.unloaded, 0, "nothing off the rack")
end)

test("the bell: any player with any work tool out rings it, at any time; with no tool out, nothing", function()
	-- catches a ring refused to a worker with no PASS verb or before their own MATCH (brief 61 item 150.2), or one made
	-- bare-handed
	local h = harness()
	h.p.verbs = { [Verb.Carry] = true } -- a SERVER: no PASS verb
	h.tool = T.Tray
	eq(h.press(Request.Call, nil), true, "a server's tray rings it")
	eq(h.said[1], "bell", "it rings (the harness's bell has no sound, so it says so)")
	eq(next(h.env.called), nil, "nothing called")
	h.tool = nil
	eq(h.press(Request.Call, nil), false, "no tool out")
	eq(#h.said, 1, "no second ring")
end)

test("CALL marks only the player's own matched tray while it is on the pass (JOB-R1-6)", function()
	-- catches a call trusting any ticket id the kitchen has: a Ready ticket no one matched, another's tray, a missing
	-- ticket, or a tray already gone from the pass
	local h = harness()
	h.env.ctx.W.Pass.CallGlow = 1 -- the fake config's glow, any positive seconds
	h.tool = T.Cloth
	eq(h.press(Request.Call, 8), true, "a ticket the kitchen lacks: still a ring")
	eq(h.env.called[8], nil, "but no call")
	h.post(Kind.Plate, 8, { state = "Ready", lane = ZONE })
	eq(h.press(Request.Call, 8), true)
	eq(h.env.called[8], nil, "a Ready ticket not yet matched is not called")
	h.post(Kind.Carry, 9, { state = "Plated", lane = ZONE })
	eq(h.press(Request.Call, 9), true)
	eq(h.env.called[9], nil, "a tray this player did not match is not called")
	eq(h.press(Request.Match, 8, 8), true, "the player's own MATCH")
	h.k.tickets[8].state = "Plating" -- the plate finished; the kitchen has not moved the ticket on yet
	eq(h.press(Request.Call, 8), true)
	assert(h.env.called[8] ~= nil, "called right after the match")
	h.env.called[8] = nil
	h.k.tickets[8].state = "Plated"
	eq(h.press(Request.Call, 8), true)
	assert(h.env.called[8] ~= nil, "called under the lamps")
	h.env.called[8] = nil
	h.k.tickets[8].state = "Loading"
	eq(h.press(Request.Call, 8), true, "off the pass: still a ring")
	eq(h.env.called[8], nil, "but no call")
end)

test("a guest MIX closes without pay if the claim expired, and pays once when served", function()
	for _, live in { false, true } do
		local h = harness()
		local ctx = h.env.ctx
		local method = "test method"
		ctx.W.Bar.Methods = { method }
		ctx.W.Bar.MaxTaps = 1
		ctx.W.Client.LineSeconds = 1
		ctx.front.claimOrder = function()
			return "test order"
		end
		ctx.front.served = function(player: any, drink: string)
			eq(player, h.player)
			eq(drink, "test order")
			return live
		end
		h.offers = { { id = Offer.Mix, verb = Offer.Mix, at = POINT } }
		eq(h.press(Request.Do, Offer.Mix, Offer.Mix), true)
		eq(h.press(Request.Mix, {}, method), true)
		eq(h.p.mix, nil)
		eq(h.p.result ~= nil, live)
		eq(h.press(Request.Mix, {}, method), false)
		eq(#h.done, if live then 1 else 0)
	end
end)

test("MATCH needs the CLOTH", function()
	-- catches a PASS match made with another tool or none
	local h = harness()
	h.post(Kind.Plate, 8, { state = "Ready", lane = ZONE })
	h.tool = T.Tray
	eq(h.press(Request.Match, 8, 8), false, "the tray")
	eq(#h.done, 0)
	h.tool = T.Cloth
	eq(h.press(Request.Match, 8, 8), true, "the cloth")
	eq(h.done[1], Verb.Plate)
end)

local WorkRules = require("../../../ReplicatedStorage/DalbitWork/WorkRules")
for _, mode in { "timeout", "cancel", "shift", "cover" } do
	test("Jobs releases a held RUN: " .. mode, function()
		local h = harness()
		local ctx = h.env.ctx
		local roster = { { role = ROLE, name = "staff" } }
		ctx.Kit.Npc.Staff = roster
		ctx.Kit.Npc.JobRoles[Kind.Order] = {}
		ctx.Kit.Npc.ActTime = {}
		ctx.Kit.Food.Kitchen.Bar = { Role = "other" }
		ctx.W.HoldSeconds = 3
		ctx.W.CoverSeconds = 4
		ctx.W.Client.LineSeconds = 2
		ctx.front.start = function(p: any)
			h.p = p
		end
		ctx.front.step = function() end
		ctx.front.stop = function() end
		ctx.held = function()
			return if mode == "cover" then { staff = true } else {}
		end
		ctx.KitchenModule.rail = function()
			return {}
		end
		ctx.StaffBus.setPlayerTickets = function() end
		h.byPath["ReplicatedStorage.DalbitWork.WorkRules"] = WorkRules
		h.byPath["ReplicatedStorage.DalbitWork.WorkConfig"] = {}
		h.fakes["./JobStations"] = {
			new = function()
				return h.env.stations
			end,
		}
		h.fakes["./JobPress"] = h.JobPress
		h.loadEnv.next = next
		h.loadEnv.task = {
			delay = function(_: number, fn: (any) -> (), job: any)
				h.finish = function()
					fn(job)
				end
			end,
		}
		local m, err = loadstring(jobsSrc)
		assert(m ~= nil, tostring(err))
		setfenv(m, h.loadEnv)
		local jobs = m().new(ctx)
		jobs.start(h.player, { jobs = { Verb.Plate, Verb.Run } }, roster[1])
		h.post(Kind.Lift, 9)
		local lift = h.q.jobs[1]
		local first = key(Target.PassTray, "9")
		h.offers = { { id = first, verb = Offer.Run, at = POINT, tool = T.Tray, target = first, ticket = 9 } }
		h.tool = T.Tray
		eq(jobs.view(h.player).pass ~= nil, true)
		eq(jobs.request(h.player, Request.Do, Offer.Run, first), true)
		h.offers = {}
		eq(jobs.view(h.player).pass, nil)
		h.tool = T.Cloth
		h.post(Kind.Plate, 8, { state = "Ready", lane = ZONE })
		eq(jobs.request(h.player, Request.Match, 8, 8), false)
		eq(h.q.jobs[2].staff, nil)
		Service.dropTicket(h.q, 8)
		local now = h.p.steppedAt + ctx.W.HoldSeconds + ctx.W.CoverSeconds
		if mode == "cancel" then
			Service.dropTicket(h.q, 9)
		end
		if mode == "shift" then
			jobs.stop(h.player)
		else
			jobs.step(now)
		end
		eq(h.p.job, nil)
		if mode == "cover" then
			eq(lift.staff ~= nil and lift.staff ~= h.player, true)
			h.finish()
			h.finish()
			eq(#h.q.jobs, 0)
			eq(lift.done, true)
		elseif mode == "cancel" then
			eq(#h.q.jobs, 0)
		else
			eq(lift.staff, nil)
			eq(#h.q.jobs, 1)
		end
		if mode ~= "shift" then
			eq(jobs.view(h.player).pass ~= nil, true)
		end
	end)
end

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("jobpress tests failed: " .. table.concat(failed, ", "))
end
