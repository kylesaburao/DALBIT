-- Offline tests for VipBooth's rules (the ECLIPSE VIP booths' hold, brief 61 item 32). Run from the repo root:
--     luau studio/npc/tests/vipbooth.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Each test names the
-- failure it catches. A seat is the plain table the rules read: { occupied, disabled, owner, ours }.
local VipSeats = require("../VipSeats")
local Claims = require("../Claims")
local VipBooth = require("../client/VipBooth")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local HOLD = { kind = "hold" }
local function seat(occupied: boolean, owner: any?, disabled: boolean?): VipBooth.Seat
	return { occupied = occupied, disabled = disabled == true, owner = owner, ours = owner == HOLD }
end

test("an empty booth with a VIP holder in the club is held (catches a booth left open to everyone)", function()
	eq(VipBooth.held({ seat(false), seat(false), seat(false) }, true), true)
end)

test("no VIP holder in the club holds nothing (catches a booth locked with nobody to hold it for)", function()
	eq(VipBooth.held({ seat(false), seat(false) }, false), false)
end)

test("a booth with one seat taken is not held (catches a seated player being moved or locked in)", function()
	eq(VipBooth.held({ seat(true), seat(false), seat(false) }, true), false)
end)

test("a seat held by an NPC party or a booking frees the booth from the hold (catches a stolen seat)", function()
	eq(VipBooth.held({ seat(false, { kind = "party" }), seat(false) }, true), false)
end)

test("the booth's own hold on its seats keeps it held (catches the hold dropping itself on re-evaluation)", function()
	eq(VipBooth.held({ seat(false, HOLD), seat(false, HOLD) }, true), true)
end)

test("a disabled seat counts as empty (catches a broken seat keeping the booth open)", function()
	eq(VipBooth.held({ seat(false, nil, true), seat(false) }, true), true)
end)

test("a booth with no seats is never held (catches a held flag on an unbuilt booth)", function()
	eq(VipBooth.held({}, true), false)
end)

test("a VIP holder is in the club only when inside the box (catches a VIP anywhere holding the booths)", function()
	eq(VipBooth.vipInClub({ { vip = true, inClub = false }, { vip = false, inClub = true } }), false)
	eq(VipBooth.vipInClub({ { vip = false, inClub = true }, { vip = true, inClub = true } }), true)
	eq(VipBooth.vipInClub({}), false)
end)

test("a held booth refuses a non-VIP, non-staff player and nobody else (catches staff or VIPs refused)", function()
	eq(VipBooth.maySit(true, false, false), false)
	eq(VipBooth.maySit(true, true, false), true)
	eq(VipBooth.maySit(true, false, true), true)
	eq(VipBooth.maySit(false, false, false), true)
end)

test(
	"the prompt reads Reserved exactly where the press is refused (catches a label and refusal that disagree)",
	function()
		for _, held in { true, false } do
			for _, vip in { true, false } do
				for _, staff in { true, false } do
					eq(VipBooth.reserved(held, vip, staff), not VipBooth.maySit(held, vip, staff))
				end
			end
		end
	end
)

test(
	"the club box is inclusive and three-dimensional (catches a player on a floor above counting as inside)",
	function()
		local lo, hi = { X = 0, Y = 0, Z = 0 }, { X = 10, Y = 10, Z = 10 }
		eq(VipBooth.inBox({ X = 5, Y = 5, Z = 5 }, lo, hi), true)
		eq(VipBooth.inBox({ X = 10, Y = 0, Z = 10 }, lo, hi), true)
		eq(VipBooth.inBox({ X = 5, Y = 5, Z = 11 }, lo, hi), false)
		eq(VipBooth.inBox({ X = -1, Y = 5, Z = 5 }, lo, hi), false)
	end
)

test("contact restoration tracks only our changes across repeated evaluations and release", function()
	for _, prior in { true, false } do
		local state: VipSeats.Registry<string, string, string> = VipSeats.new()
		local b = VipSeats.register(state, "chunk", "seat", "prompt", "test hold", function() end)
		local touch = VipSeats.apply(b, "seat", true, prior)
		eq(touch, false)
		eq(VipSeats.contact(state, b, "seat"), prior, "only replace our own suppression")
		eq(VipSeats.apply(b, "seat", true, touch), false)
		eq(Claims.owner("seat"), b.owner)
		eq(VipSeats.isClaim(b.owner, "test hold"), true)
		eq(VipSeats.isClaim(b.owner, "foreign"), false)
		eq(VipSeats.apply(b, "seat", false, false), prior)
		eq(VipSeats.contact(state, b, "seat"), false, "hold released")
		eq(Claims.owner("seat"), nil)
		eq(VipSeats.apply(b, "seat", false, false), false, "later external suppression preserved")
	end
end)

test("retirement disconnects watches, invalidates deferred work and ignores old prompt removal", function()
	local state: VipSeats.Registry<string, string, string> = VipSeats.new()
	local removed = 0
	local function disconnect()
		removed += 1
	end
	local old = VipSeats.register(state, "chunk", "seat", "old", "test hold", disconnect)
	old.queued = true
	eq(VipSeats.apply(old, "seat", true, true), false)
	eq(state.seatOf.old, "seat", "detached prompt still identifies seat")
	eq(VipSeats.apply(old, "seat", false, false), true)
	VipSeats.forget(state, "seat")
	eq(removed, 1)
	eq(next(state.booths), nil)
	local new = VipSeats.register(state, "chunk", "seat", "new", "test hold", disconnect)
	eq(VipSeats.current(state, old), false)
	eq(VipSeats.current(state, new), true)
	eq(state.seatOf.old, nil)
	eq(state.seatOf.new, "seat")
	eq(VipSeats.apply(new, "seat", true, true), false)
	eq(VipSeats.contact(state, old, "seat"), false, "late touch on retired seat")
	eq(VipSeats.contact(state, new, "seat"), true, "new seat has its own active plate")
	local foreign = {}
	Claims.release("seat", new.owner)
	Claims.claim("seat", foreign)
	eq(VipSeats.contact(state, new, "seat"), false, "claim transferred before queued evaluation")
	eq(VipSeats.apply(new, "seat", false, false), true)
	VipSeats.forget(state, "seat")
	eq(Claims.owner("seat"), foreign)
	Claims.release("seat", foreign)
	eq(removed, 2)
	eq(next(state.seatOf), nil)
	eq(next(state.boothOf), nil)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
