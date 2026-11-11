--!strict
-- Offline test of the cook's HUD numbers (DalbitLine/LineHudRules.luau, brief 61 item 52): a hold's band and fill, a ring's band, the tick edges, FLIP's bar from the grill's stage times, the readings per kind, the payload check and
-- the glint decision. Every expectation is read from LineConfig and LineRules, so it moves with them. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitLine/tests/linehud.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local LineConfig = require("../LineConfig")
local LineNames = require("../LineNames")
local LineRules = require("../LineRules")
local LineHudRules = require("../LineHudRules")

local Band, Step, Kind, Mark = LineHudRules.Band, LineNames.Step, LineNames.Kind, LineNames.Mark
local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end
local EPS = 1e-9
local function near(a: number, b: number, what: string)
	if math.abs(a - b) > EPS then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end
local function state(step: string, since: number, cook: number?): LineNames.State
	return { step = step, kind = LineConfig.Kinds[step], since = since, station = nil, cookSeconds = cook }
end

test("a hold's band changes at the same seconds the server's mark does", function()
	for _, step in { Step.Simmer, Step.Steam, Step.Brew } do
		local b = LineConfig.Holds[step]
		local want = {
			[Mark.Perfect] = Band.Green,
			[Mark.Good] = Band.Amber,
			[Mark.Plain] = Band.Red,
		}
		for _, held in
			{
				b.greenFrom,
				(b.greenFrom + b.greenTo) / 2,
				b.greenTo,
				b.greenTo + 0.01,
				b.amberTo,
				b.amberTo + 0.01,
				b.capTo,
			}
		do
			local mark = LineRules.holdMark(step, held)
			eq(LineHudRules.holdBand(step, held), want[mark :: string], step .. " at " .. held)
		end
		eq(LineHudRules.holdBand(step, b.greenFrom - 0.01), Band.Neutral, step .. " before green")
		eq(LineHudRules.holdBand(step, 0), Band.Neutral, step .. " at zero")
	end
end)

test("a hold fills to its cap and no further", function()
	local cap = LineConfig.Holds[Step.Simmer].capTo
	near(LineHudRules.holdFill(Step.Simmer, 0), 0, "start")
	near(LineHudRules.holdFill(Step.Simmer, cap / 2), 0.5, "half")
	near(LineHudRules.holdFill(Step.Simmer, cap * 2), 1, "past the cap")
	near(LineHudRules.holdFill(Step.Simmer, -1), 0, "negative")
end)

test("a hold's ticks are its band edges as shares of the cap", function()
	local b, t = LineConfig.Holds[Step.Brew], LineHudRules.holdTicks(Step.Brew)
	eq(#t, 3, "three edges")
	near(t[1], b.greenFrom / b.capTo, "green from")
	near(t[2], b.greenTo / b.capTo, "green to")
	near(t[3], b.amberTo / b.capTo, "amber to")
end)

test("a ring's band follows the server's ring mark", function()
	local want = { [Mark.Perfect] = Band.Green, [Mark.Good] = Band.Amber, [Mark.Plain] = Band.Neutral }
	for _, step in { Step.Plate, Step.Assemble, Step.Scoop } do
		local b = LineConfig.Rings[step]
		for _, phase in { 0, b.amberFrom - 0.01, b.amberFrom, b.greenFrom - 0.01, b.greenFrom, b.greenTo } do
			eq(LineHudRules.ringBand(step, phase), want[LineRules.ringMark(step, phase)], step .. " at " .. phase)
		end
		local t = LineHudRules.ringTicks(step)
		eq(#t, 2, "two edges")
		near(t[1], b.amberFrom, "amber from")
		near(t[2], b.greenFrom, "green from")
	end
end)

test("FLIP's bar has the four stages in order, covering 0 to 1 without a gap", function()
	local bar, total = LineHudRules.flipBar(20)
	eq(#bar, 4, "segments")
	eq(bar[1].stage, "raw", "first")
	eq(bar[4].stage, "burnt", "last")
	near(bar[1].from, 0, "starts at 0")
	near(bar[4].to, 1, "ends at 1")
	for i = 2, 4 do
		near(bar[i].from, bar[i - 1].to, "segment " .. i .. " follows")
	end
	local s = LineConfig.FlipShares
	near(bar[1].to * total, s.BrowningAt * 20, "browning begins at its share of the cook seconds")
	near(bar[2].to * total, s.DoneAt * 20, "done begins at its share")
end)

test("FLIP's DONE segment is where flipMark says PERFECT", function()
	local cook = 12
	local bar, total = LineHudRules.flipBar(cook)
	local doneMid = (bar[3].from + bar[3].to) / 2 * total
	eq(LineRules.flipMark(0, doneMid, cook), Mark.Perfect, "inside the done segment")
	eq(LineRules.flipMark(0, bar[1].to * total / 2, cook), Mark.Plain, "inside the raw segment")
end)

test("a layout carries ticks for a ring, a bar for a gap with its cook seconds, neither without", function()
	eq(#LineHudRules.layout(state(Step.Simmer, 0)).ticks, 3, "hold ticks")
	eq(#LineHudRules.layout(state(Step.Plate, 0)).ticks, 2, "ring ticks")
	local withCook = LineHudRules.layout(state(Step.Flip, 0, 10))
	eq(withCook.kind, Kind.Gap, "gap")
	eq(#(withCook.bar :: any), 4, "bar")
	assert(withCook.barSeconds > 0, "bar seconds")
	local without = LineHudRules.layout(state(Step.Flip, 0))
	eq(without.bar, nil, "no bar")
	eq(#without.ticks, 0, "no ticks")
end)

test("readings: a hold by its held seconds, a ring by the server clock, a gap by its marker", function()
	local hold = state(Step.Simmer, 100)
	local band, fill =
		LineHudRules.reading(hold, LineHudRules.layout(hold), 999, LineConfig.Holds[Step.Simmer].greenFrom)
	eq(band, Band.Green, "hold band")
	assert(fill > 0 and fill < 1, "hold fill")
	local ring = state(Step.Plate, 10)
	local period = LineConfig.Rings[Step.Plate].period
	local rb, rf = LineHudRules.reading(ring, LineHudRules.layout(ring), 10 + period * 0.9, 0)
	eq(rb, Band.Green, "ring band")
	near(rf, 0.9, "ring phase")
	local gap = state(Step.Flip, 5, 10)
	local l = LineHudRules.layout(gap)
	local gb, gf = LineHudRules.reading(gap, l, 5 + l.barSeconds / 2, 0)
	eq(gb, Band.Neutral, "gap band")
	near(gf, 0.5, "gap marker")
	local _, past = LineHudRules.reading(gap, l, 5 + l.barSeconds * 3, 0)
	near(past, 1, "marker stops at the end")
	local bare = state(Step.Flip, 5)
	local _, none = LineHudRules.reading(bare, LineHudRules.layout(bare), 50, 0)
	near(none, 0, "no bar, no marker")
end)

test("a payload is accepted only when well formed and its kind agrees with the step's", function()
	assert(LineHudRules.accepts(state(Step.Simmer, 1)), "good hold")
	assert(LineHudRules.accepts(state(Step.Flip, 1, 8)), "good flip")
	assert(not LineHudRules.accepts(nil), "nil")
	assert(not LineHudRules.accepts({ step = Step.Simmer, kind = Kind.Ring, since = 1 }), "wrong kind")
	assert(not LineHudRules.accepts({ step = "Slice", kind = Kind.Hold, since = 1 }), "untimed step")
	assert(not LineHudRules.accepts({ step = Step.Simmer, kind = Kind.Hold, since = "1" }), "since not a number")
	assert(
		not LineHudRules.accepts({ step = Step.Flip, kind = Kind.Gap, since = 1, cookSeconds = 0 }),
		"cook seconds not positive"
	)
	assert(
		not LineHudRules.accepts({ step = Step.Flip, kind = Kind.Gap, since = 1, station = {} }),
		"station not an Instance"
	)
end)

test("a dish glints once, and only when its entry is marked", function()
	assert(LineHudRules.glintWanted(true, false), "marked, unseen")
	assert(not LineHudRules.glintWanted(true, true), "already seen")
	assert(not LineHudRules.glintWanted(nil, false), "unmarked")
	assert(not LineHudRules.glintWanted("yes", false), "not a boolean")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
