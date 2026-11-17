--!strict
-- The PlayKit's seat-response rules (brief 70 item 2; docs/ops/gates.md "Seat-response test in Play mode"): the pass
-- decision of one grill table's response to being sat at, on plain numbers so the offline test drives it. PlayKitSeat
-- (the Play glue) records the assembly's parts at rest, seated and after leaving, and hands the records here with the
-- Kit's values. Server only.
--   PlayKitSeatRules.NAMES           the check names (Check.<c>) a verdict's rows carry
--   PlayKitSeatRules.TOLERANCE       the largest deviation read as none, in studs or colour units: the reply's own
--                                    precision (PlayKitJson.DECIMALS), so a deviation under it can't show in a reply
--   PlayKitSeatRules.SETTLE_PAD      seconds waited past the tween's length before a record (gates.md: TWEEN_TIME + 1),
--                                    so the last frame has landed
--   PlayKitSeatRules.settle(tweenTime) -> number    the seconds to wait before a record
--   PlayKitSeatRules.judge(params, rest, seated, back) -> Verdict
--     params   { shift, hood, headBottom?, light? }: shift is the Kit's response signed in world Y (the vent's
--              +VENT_RISE, the hood's -HOOD_DROP), hood whether the assembly is a hood (its rod keeps its top, its
--              parts drop) or a vent (its posts keep their bottoms, its parts rise), headBottom the seated head's
--              lowest world Y (vent only: its risen top must stay below it), light { seated, rest } colours when the
--              hood has a light
--     rest, seated, back   Snapshot of the assembly at rest, seated and after leaving
--   Snapshot { parts: { PartRec }, light: Colour? }; PartRec { name, y, halfY, stretch }: a part's world Y centre, half
--   its vertical extent (its bounding box) and whether it stretches (a post or rod) instead of moving; the three
--   snapshots list the same parts in the same order. Colour is { r, g, b } in 0 to 1.
--   Verdict { pass, checks: { Check } }; Check { name, pass, value, want }: moved (the worst deviation of any part's top
--   and bottom from where the response puts it, want 0), shift (the union's moving edge, the top for a vent and the
--   bottom for a hood, against the shift), returned (the worst deviation from rest after leaving, want 0), parts (the
--   count of parts the snapshots don't share, want 0), clearance (vent: the head's bottom minus the risen top, pass when
--   above 0), lightSeated and lightBack (the colour's worst component deviation, want 0; a snapshot with no colour fails).
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_seat_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitSeatRules. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitSeatRules.luau.

local PlayKitJson = require("./PlayKitJson")

export type PartRec = { name: string, y: number, halfY: number, stretch: boolean }
export type Colour = { number }
export type Snapshot = { parts: { PartRec }, light: Colour? }
export type Params = {
	shift: number,
	hood: boolean,
	headBottom: number?,
	light: { seated: Colour, rest: Colour }?,
}
export type Check = { name: string, pass: boolean, value: number, want: number }
export type Verdict = { pass: boolean, checks: { Check } }

local NAMES = table.freeze({
	Check = table.freeze({
		Moved = "moved",
		Shift = "shift",
		Returned = "returned",
		Parts = "parts",
		Clearance = "clearance",
		LightSeated = "lightSeated",
		LightBack = "lightBack",
	}),
})
local TOLERANCE = 10 ^ -PlayKitJson.DECIMALS
local SETTLE_PAD = 1

local PlayKitSeatRules = {}
PlayKitSeatRules.NAMES = NAMES
PlayKitSeatRules.TOLERANCE = TOLERANCE
PlayKitSeatRules.SETTLE_PAD = SETTLE_PAD

function PlayKitSeatRules.settle(tweenTime: number): number
	return tweenTime + SETTLE_PAD
end

local function top(p: PartRec): number
	return p.y + p.halfY
end

local function bottom(p: PartRec): number
	return p.y - p.halfY
end

-- where the response puts a part's top and bottom, as changes from rest: a moving part's both edges go by the shift; a
-- stretching part's fixed end stays (the rod's top, a post's bottom) and its other end goes by the shift
local function expectedEdges(p: PartRec, shift: number, hood: boolean): (number, number)
	if not p.stretch then
		return shift, shift
	elseif hood then
		return 0, shift
	end
	return shift, 0
end

local function sharedParts(a: Snapshot, b: Snapshot): number
	return math.min(#a.parts, #b.parts)
end

local function worstMove(rest: Snapshot, now: Snapshot, shift: number, hood: boolean): number
	local worst = 0
	for i = 1, sharedParts(rest, now) do
		local r, n = rest.parts[i], now.parts[i]
		local wantTop, wantBottom = expectedEdges(r, shift, hood)
		worst = math.max(worst, math.abs(top(n) - top(r) - wantTop), math.abs(bottom(n) - bottom(r) - wantBottom))
	end
	return worst
end

-- the union's top and bottom (a union by bounding box)
local function extent(s: Snapshot): (number, number)
	local hi, lo = -math.huge, math.huge
	for _, p in s.parts do
		hi = math.max(hi, top(p))
		lo = math.min(lo, bottom(p))
	end
	return hi, lo
end

-- the worst component's difference; a missing colour is never close
local function colourGap(a: Colour?, b: Colour): number
	if a == nil then
		return math.huge
	end
	local worst = 0
	for i = 1, math.max(#a, #b) do
		worst = math.max(worst, math.abs((a[i] or 0) - (b[i] or 0)))
	end
	return worst
end

local function row(name: string, value: number, want: number, pass: boolean): Check
	return { name = name, pass = pass, value = value, want = want }
end

local function deviationRow(name: string, value: number): Check
	return row(name, value, 0, value <= TOLERANCE)
end

function PlayKitSeatRules.judge(params: Params, rest: Snapshot, seated: Snapshot, back: Snapshot): Verdict
	local checks: { Check } = {}
	local unmatched = math.abs(#rest.parts - #seated.parts) + math.abs(#rest.parts - #back.parts)
	table.insert(checks, deviationRow(NAMES.Check.Parts, unmatched))
	table.insert(checks, deviationRow(NAMES.Check.Moved, worstMove(rest, seated, params.shift, params.hood)))
	local restTop, restBottom = extent(rest)
	local seatedTop, seatedBottom = extent(seated)
	local edge = if params.hood then seatedBottom - restBottom else seatedTop - restTop
	table.insert(checks, row(NAMES.Check.Shift, edge, params.shift, math.abs(edge - params.shift) <= TOLERANCE))
	table.insert(checks, deviationRow(NAMES.Check.Returned, worstMove(rest, back, 0, params.hood)))
	if not params.hood and params.headBottom ~= nil then
		local clearance = params.headBottom - seatedTop
		table.insert(checks, row(NAMES.Check.Clearance, clearance, 0, clearance > 0))
	end
	local light = params.light
	if light ~= nil then
		table.insert(checks, deviationRow(NAMES.Check.LightSeated, colourGap(seated.light, light.seated)))
		table.insert(checks, deviationRow(NAMES.Check.LightBack, colourGap(back.light, light.rest)))
	end
	local pass = true
	for _, c in checks do
		pass = pass and c.pass
	end
	return { pass = pass, checks = checks }
end

return table.freeze(PlayKitSeatRules)
