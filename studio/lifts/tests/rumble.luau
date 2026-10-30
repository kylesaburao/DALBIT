-- Offline tests for the lift ride's camera rumble (phase 5o: the pure module studio/lifts/client/Rumble.luau). Run from the
-- repo root:
--     luau studio/lifts/tests/rumble.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (Kit.Lifts.Rumble's shape, not its numbers), so the expectations don't move when Kit is tuned.
local Rumble = require("../client/Rumble")

local passed, failed = 0, {}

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local P = {
	RideFar = 9,
	JoltTime = 0.6, JoltCycles = 1.5, JoltMove = 0.05, JoltRoll = 0.15,
	RampIn = 1.5, RampOut = 1.5, RumbleFreq = 6, RumbleMove = 0.02, RumbleRoll = 0.08,
	SettleTime = 0.8, SettleMove = 0.03, SettleRoll = 0.05,
}
local FAR, NEAR = 9, 4 -- the rides' lengths: a far ride, the 150 and 151 hop
local DT = 1 / 60 -- a frame at 60 Hz

local function with(changes): { [string]: number }
	local p = table.clone(P)
	for k, v in changes do
		p[k] = v
	end
	return p
end

-- calls fn(t, x, y, roll) every frame from a second before the ride to a second after it
local function sweep(d: number, p, fn: (number, number, number, number) -> ())
	local t = -1
	while t <= d + 1 do
		fn(t, Rumble.at(t, d, p))
		t += DT
	end
end

-- root mean square of x and of roll over the ride
local function rms(d: number, p): (number, number)
	local sx, sr, n = 0, 0, 0
	sweep(d, p, function(t, x, _, roll)
		if t > 0 and t < d then
			sx += x * x
			sr += roll * roll
			n += 1
		end
	end)
	return math.sqrt(sx / n), math.sqrt(sr / n)
end

test("zero before the ride, at its start and end, and after it", function()
	for _, d in { FAR, NEAR } do
		for _, t in { -10, -1, -DT, 0, d, d + DT, d + 1, d + 100 } do
			local x, y, roll = Rumble.at(t, d, P)
			truthy(x == 0 and y == 0 and roll == 0, string.format("d=%g t=%g: %g %g %g", d, t, x, y, roll))
		end
	end
end)

test("bounded by the amplitudes", function()
	local ymax = P.JoltMove + P.RumbleMove + P.SettleMove
	local rmax = math.rad(P.JoltRoll + P.RumbleRoll + P.SettleRoll)
	for _, d in { FAR, NEAR } do
		local mx, my, mr = 0, 0, 0
		sweep(d, P, function(t, x, y, roll)
			mx, my, mr = math.max(mx, math.abs(x)), math.max(my, math.abs(y)), math.max(mr, math.abs(roll))
		end)
		truthy(mx <= P.RumbleMove, string.format("d=%g: |x| %g over %g", d, mx, P.RumbleMove))
		truthy(my <= ymax, string.format("d=%g: |y| %g over %g", d, my, ymax))
		truthy(mr <= rmax, string.format("d=%g: |roll| %g over %g", d, mr, rmax))
		truthy(mx > 0 and my > 0 and mr > 0, string.format("d=%g: no rumble at all", d))
	end
end)

test("continuous: no step between frames at 60 Hz past a small bound", function()
	-- the bound: a third of the jolt's drop and of its roll a frame (a snap would be the whole of one); the quickest
	-- frame, the jolt's first, moves about a quarter
	local STEP, ROLL_STEP = P.JoltMove / 3, math.rad(P.JoltRoll) / 3
	for _, d in { FAR, NEAR } do
		for _, phase in { 0, DT / 2, DT / 3 } do -- frames off the ride's start, so no sample lands on its ends
			local px, py, pr, ms, mr = 0, 0, 0, 0, 0
			local t = -1 + phase
			while t <= d + 1 do
				local x, y, roll = Rumble.at(t, d, P)
				ms = math.max(ms, math.abs(x - px), math.abs(y - py))
				mr = math.max(mr, math.abs(roll - pr))
				px, py, pr = x, y, roll
				t += DT
			end
			truthy(ms <= STEP, string.format("d=%g: a %g stud step over %g", d, ms, STEP))
			truthy(mr <= ROLL_STEP, string.format("d=%g: a %g rad roll step over %g", d, mr, ROLL_STEP))
		end
	end
end)

test("a far ride rumbles more than the 150 and 151 hop", function()
	local p = with({ JoltMove = 0, JoltRoll = 0, SettleMove = 0, SettleRoll = 0 })
	local fx, fr = rms(FAR, p)
	local nx, nr = rms(NEAR, p)
	truthy(fx > nx, string.format("x: far %g, near %g", fx, nx))
	truthy(fr > nr, string.format("roll: far %g, near %g", fr, nr))
	-- the rumble's peak strength is the ride's share of a far ride
	local peakFar, peakNear = 0, 0
	sweep(FAR, p, function(_, x)
		peakFar = math.max(peakFar, math.abs(x))
	end)
	sweep(NEAR, p, function(_, x)
		peakNear = math.max(peakNear, math.abs(x))
	end)
	truthy(peakNear <= P.RumbleMove * NEAR / P.RideFar, string.format("near peak %g over its share", peakNear))
end)

test("the jolt at the start, the settle at the end, nothing between", function()
	local p = with({ RumbleMove = 0, RumbleRoll = 0 })
	for _, d in { FAR, NEAR } do
		local joltPeak, settlePeak, firstY = 0, 0, nil
		sweep(d, p, function(t, x, y, roll)
			local inJolt, inSettle = t > 0 and t < P.JoltTime, t > d - P.SettleTime and t < d
			if not (inJolt or inSettle) then
				truthy(x == 0 and y == 0 and roll == 0, string.format("d=%g t=%g: %g %g %g", d, t, x, y, roll))
			end
			truthy(x == 0, string.format("d=%g t=%g: jolt or settle moved x", d, t))
			if inJolt then
				joltPeak = math.max(joltPeak, math.abs(y))
				if firstY == nil and y ~= 0 then
					firstY = y
				end
			elseif inSettle then
				settlePeak = math.max(settlePeak, math.abs(y))
			end
		end)
		truthy(firstY and firstY < 0, string.format("d=%g: the jolt does not start with a dip", d))
		truthy(joltPeak > P.JoltMove / 2 and joltPeak <= P.JoltMove, string.format("d=%g: jolt peak %g", d, joltPeak))
		-- the settle's deepest is SettleMove, half its time before the doors open
		local _, y = Rumble.at(d - P.SettleTime / 2, d, p)
		truthy(math.abs(y + P.SettleMove) < 1e-9, string.format("d=%g: settle at its middle %g", d, y))
		truthy(settlePeak <= P.SettleMove, string.format("d=%g: settle peak %g", d, settlePeak))
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("rumble tests failed: " .. table.concat(failed, ", "))
end
