--!strict
-- Offline tests for the work tools' use press rules (studio/player/client/WorkToolsRules.luau) over the real
-- WorkGearRules and names: which offer a pick box takes, a wrong tool, a held step, PASS's two-step MATCH (a right and a
-- wrong one), the bell's ticket, the big targets' centres, the right stick's step along a row, and what
-- input a held use ends on. Run from the repo root:
--     luau studio/player/tests/work_tools.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local WorkToolsRules = require("../client/WorkToolsRules")
local WorkGearRules = require("../../services/ReplicatedStorage/DalbitWork/WorkGearRules")
local WorkGearNames = require("../../services/ReplicatedStorage/DalbitWork/WorkGearNames")
local WorkNames = require("../../services/ReplicatedStorage/DalbitWork/WorkNames")

local passed = 0
local failed: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local T, Tool, O = WorkGearNames.Target, WorkGearNames.Tool, WorkNames.Offer
local Act, Kind, Why = WorkToolsRules.Act, WorkToolsRules.Kind, WorkToolsRules.Why
local HELD_STEP, TAP_STEP = "Simmer", "Slice"
local key = WorkGearRules.targetKey

local rules = WorkToolsRules.new({
	gear = WorkGearRules :: any,
	target = T :: any,
	request = WorkNames.Request :: any,
	match = function(plate: number, ticket: number): boolean
		return plate == ticket
	end,
	held = function(step: string): boolean
		return step == HELD_STEP
	end,
	big = { T.Table, T.LiftRack },
})

local AT, TABLE_AT = { 1, 2, 3 }, { 10, 0, 10 }
local offers: { WorkToolsRules.Offer } = {
	{ id = "Cook", verb = O.Cook, at = AT, target = T.Slip },
	{ id = "Step:a:7", verb = O.Step, step = TAP_STEP, at = AT, tool = Tool.Knife, target = key(T.Food, "7") },
	{ id = "Step:b:8", verb = O.Step, step = HELD_STEP, at = AT, tool = Tool.Ladle, target = key(T.Food, "8") },
	{ id = "Deliver:t1", verb = O.Deliver, at = TABLE_AT, tool = Tool.Tray, target = key(T.Table, "t1") },
	{ id = "Grill:t2", verb = O.Grill, at = AT },
}
local pass: WorkToolsRules.PassLite = { plates = { { id = 3 }, { id = 4 } }, tickets = { { id = 3 }, { id = 4 } } }

test("an id-less offer takes any pick box of its kind; an offer with no target takes none", function()
	local r = rules.resolve(key(T.Slip, "12"), offers, nil)
	assert(r ~= nil and r.kind == Kind.Offer and r.offer ~= nil and r.offer.id == "Cook")
	assert(rules.resolve(key(T.Food, "9"), offers, nil) == nil)
	assert(rules.resolve("Nope:1", offers, nil) == nil)
end)

test("any tool on a slip is COOK; the step's own tool is a Do, another tool is Wrong", function()
	local two = rules.twoStep()
	local slip = assert(rules.resolve(T.Slip, offers, nil))
	assert(rules.press(slip, Tool.Cloth, two).act == Act.Do)
	local food = assert(rules.resolve(key(T.Food, "7"), offers, nil))
	local a = rules.press(food, Tool.Knife, two)
	assert(a.act == Act.Do and a.verb == O.Step and a.id == "Step:a:7")
	assert(rules.press(food, Tool.Ladle, two).act == Act.Wrong)
	assert(rules.press(food, nil, two).act == Act.Wrong)
end)

test("a fresh offer on the same food repaints without another aimed-key event", function()
	local aim: WorkToolsRules.AimState = {}
	local food = key(T.Food, "7")
	local first = assert(rules.resolve(food, offers, nil))
	local repaint, changed = WorkToolsRules.updateAim(aim, food, first)
	assert(repaint and changed, "initial aim missing")
	assert(not WorkToolsRules.updateAim(aim, food, first), "unchanged aim repainted")
	local nextStep = table.clone(offers[3])
	nextStep.target = food
	local second = assert(rules.resolve(food, { nextStep }, nil))
	repaint, changed = WorkToolsRules.updateAim(aim, food, second)
	assert(repaint and not changed and aim.resolved == second, "same food failed to refresh")
	repaint, changed = WorkToolsRules.updateAim(aim, nil, nil)
	assert(repaint and changed and aim.resolved == nil, "stale resolution")
end)

test("a held step is a Hold press", function()
	local r = assert(rules.resolve(key(T.Food, "8"), offers, nil))
	assert(r.held)
	local a = rules.press(r, Tool.Ladle, rules.twoStep())
	assert(a.act == Act.Hold and a.id == "Step:b:8")
end)

test("plates and tickets exist only on this player's PASS", function()
	assert(rules.resolve(key(T.Plate, "3"), offers, nil) == nil)
	assert(rules.resolve(key(T.Plate, "9"), offers, pass) == nil)
	assert(rules.resolve(key(T.Plate, "x"), offers, pass) == nil)
	assert(rules.resolve(key(T.Plate, "3.5"), offers, pass) == nil)
	local r = assert(rules.resolve(key(T.Ticket, "4"), offers, pass))
	assert(r.kind == Kind.Ticket and r.id == 4)
	assert(assert(rules.resolve(T.Bell, offers, pass)).kind == Kind.Bell)
end)

test("MATCH: CLOTH picks a plate, CLOTH on a ticket matches it; a wrong tool changes nothing", function()
	local two = rules.twoStep()
	local plate = assert(rules.resolve(key(T.Plate, "3"), offers, pass))
	local ticket = assert(rules.resolve(key(T.Ticket, "3"), offers, pass))
	assert(rules.press(plate, Tool.Tray, two).act == Act.Wrong and two.picked == nil)
	assert(rules.press(ticket, Tool.Cloth, two).why == Why.NoPick)
	assert(rules.press(plate, Tool.Cloth, two).act == Act.Pick and two.picked == 3)
	local a = rules.press(ticket, Tool.Cloth, two)
	assert(a.act == Act.Match and a.plate == 3 and a.ticket == 3 and a.right == true)
	assert(two.picked == nil and two.matched == 3)
end)

test("a wrong MATCH is sent, unpicks and leaves the last right match", function()
	local two = rules.twoStep()
	two.matched = 3
	local plate = assert(rules.resolve(key(T.Plate, "4"), offers, pass))
	rules.press(plate, Tool.Cloth, two)
	local a = rules.press(assert(rules.resolve(key(T.Ticket, "3"), offers, pass)), Tool.Cloth, two)
	assert(a.act == Act.Match and a.right == false and two.picked == nil and two.matched == 3)
end)

test("a second CLOTH on the picked plate unpicks it", function()
	local two = rules.twoStep()
	local plate = assert(rules.resolve(key(T.Plate, "4"), offers, pass))
	rules.press(plate, Tool.Cloth, two)
	assert(rules.press(plate, Tool.Cloth, two).act == Act.Unpick and two.picked == nil)
end)

test("the bell is every worker's: it resolves with no PASS and rings with any tool", function()
	-- catches a bell only PASS workers can aim at or ring (brief 61 item 150.2: any player with any tool rings it)
	local bell = assert(rules.resolve(T.Bell, offers, nil), "no PASS: the bell still resolves")
	assert(bell.kind == Kind.Bell)
	local ring = rules.press(bell, Tool.Tray, rules.twoStep())
	assert(ring.act == Act.Call and ring.ticket == nil, "a server's TRAY rings it and calls no tray")
end)

test("the root is the Humanoid's RootPart, else the character's HumanoidRootPart once it arrives (JOB-R1-7)", function()
	-- catches a root left nil when the HumanoidRootPart arrives after the Humanoid (every aim and reach then empty)
	local hrp = {}
	assert(WorkToolsRules.rootOf(nil, nil) == nil, "neither yet")
	assert(WorkToolsRules.rootOf(hrp, nil) == hrp, "the Humanoid's RootPart")
	assert(WorkToolsRules.rootOf(nil, hrp) == hrp, "the Humanoid has no RootPart yet; the part has arrived")
	local other = {}
	assert(WorkToolsRules.rootOf(hrp, other) == hrp, "the Humanoid's RootPart first")
end)

test("the bell rings with any tool at any time; it calls the last right match's ticket only", function()
	-- catches a bell that stays silent before this player's own MATCH (brief 61 item 150.2)
	local two = rules.twoStep()
	local bell = assert(rules.resolve(T.Bell, offers, pass))
	local ring = rules.press(bell, Tool.Knife, two)
	assert(ring.act == Act.Call, "no match yet: it still rings")
	assert(ring.ticket == nil, "and calls no tray")
	two.matched = 4
	local a = rules.press(bell, Tool.Knife, two)
	assert(a.act == Act.Call and a.ticket == 4, "a matched tray: it rings and calls it")
end)

test("prune drops a picked plate gone from the PASS, and both with no PASS", function()
	local two = rules.twoStep()
	two.picked, two.matched = 9, 4
	rules.prune(two, pass)
	assert(two.picked == nil and two.matched == 4)
	two.picked = 3
	rules.prune(two, nil)
	assert(two.picked == nil and two.matched == nil)
end)

test("a big target's centre is the offer's point, any other the box's", function()
	local box = { 0, 0, 0 }
	local tableR = assert(rules.resolve(key(T.Table, "t1"), offers, nil))
	assert(rules.centre(tableR, box) == TABLE_AT)
	local food = assert(rules.resolve(key(T.Food, "7"), offers, nil))
	assert(rules.centre(food, box) == box)
end)

test("the stick steps once per flick from rest, horizontally only", function()
	local dead = 0.2
	local d, rest = rules.flick(true, 0.9, 0.1, dead)
	assert(d == 1 and rest == false)
	d, rest = rules.flick(rest, 0.95, 0, dead)
	assert(d == 0 and rest == false)
	d, rest = rules.flick(rest, 0.1, 0.1, dead)
	assert(d == 0 and rest == true)
	d = rules.flick(rest, -0.5, 0.1, dead)
	assert(d == -1)
	d = rules.flick(true, 0.3, 0.8, dead)
	assert(d == 0)
end)

test("a step moves along the row and holds at its ends", function()
	local row = { "a", "b", "c" }
	assert(rules.step(row, "b", 1) == "c")
	assert(rules.step(row, "c", 1) == "c")
	assert(rules.step(row, "a", -1) == "a")
	assert(rules.step(row, "z", 1) == "a")
	assert(rules.step(row, nil, -1) == "c")
	assert(rules.step({}, "a", 1) == nil)
end)

-- catches: lifting any other finger ending a touch hold early (JOB-R1-4): every touch has one UserInputType
test("holdBy: a touch is its own input; a key, a gamepad button and a mouse button are their key", function()
	local TOUCH, MOUSE, KEYBOARD, PAD = "Touch", "MouseButton1", "Keyboard", "Gamepad1"
	local NONE, E, R2 = "None", "E", "ButtonR2"
	local thumb, finger = { name = "thumb" }, { name = "finger" }
	local function by(object: any, kind: string, code: string): any
		return WorkToolsRules.holdBy(object, kind, code, TOUCH, NONE)
	end
	assert(by(thumb, TOUCH, NONE) == thumb, "a touch keeps its own InputObject")
	assert(by(finger, TOUCH, NONE) ~= by(thumb, TOUCH, NONE), "another finger's end is not the hold's")
	assert(by({}, MOUSE, NONE) == MOUSE, "a mouse button: its UserInputType")
	assert(by({}, KEYBOARD, E) == E, "a key: its KeyCode")
	assert(by({}, PAD, R2) == R2, "a gamepad button: its KeyCode")
	assert(by({}, KEYBOARD, E) == by({}, KEYBOARD, E), "a key's end is the hold's whatever its InputObject")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
