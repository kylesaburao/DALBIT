--!strict
-- LaserPlanRig: a venue's record, its contract LaserPlan's header (rig): its layout, spans, beam cap and every shape's
-- members (SHAPES, each ready shape at its level, LaserDraw.isReady, and the venue sweep; a venue shape's leave out the
-- lasers that can never light it, LaserVenueShapes.canLight). LaserPlan re-exports rig, so callers name it
-- LaserPlan.rig. Allocation: rig builds the record. State: none.
-- Pure: no Roblox API, no Kit. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserPlanRig. Mirror of
-- studio/club/client/Show/Laser/LaserPlanRig.luau. Test: studio/club/tests/show/laser_engine.luau.
local LaserDraw = require("./LaserDraw")
local LaserField = require("./LaserField")
local LaserFit = require("./LaserFit")
local LaserNames = require("./LaserNames")
local LaserVenueShapes = require("./LaserVenueShapes")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Rig = LaserDraw.Rig
type Shape = LaserNames.Shape
type Level = LaserNames.Level

local SHAPE = LaserNames.Shape
local LEVEL = LaserNames.Level

local LaserPlanRig = {}

local whole = LaserFit.whole

-- every ready shape at its level (LaserDraw.isReady), and the venue sweep (item 39), in key order: the shapes a venue's
-- record holds
local SHAPES: { { level: Level, shape: Shape } } = {}
for shape: Shape, level: Level in LaserNames.LevelOf do
	if LaserDraw.isReady(shape) then
		table.insert(SHAPES, table.freeze({ level = level, shape = shape }))
	end
end
table.insert(SHAPES, table.freeze({ level = LEVEL.Venue, shape = SHAPE.Sweep }))
table.sort(SHAPES, function(a, b): boolean
	return LaserDraw.key(a.level, a.shape) < LaserDraw.key(b.level, b.shape)
end)
table.freeze(SHAPES)

-- a shape's members from the layout (the header): its candidates (the core for a roof shape, else the live lasers),
-- less, at the venue level, each laser that can never light the shape (LaserVenueShapes.canLight), before any thinning
local function membersOf(layout: LaserField.Layout, level: Level, shape: Shape): LaserDraw.Members
	local candidates: { number } = if whole(level, shape) then layout.core else layout.order
	local members: { number } = {}
	for _, i in candidates do
		if level ~= LEVEL.Venue or LaserVenueShapes.canLight(shape, layout, i) then
			table.insert(members, i)
		end
	end
	local most = 0
	for _, i in members do
		local _, n = LaserField.fanBeams(layout, i)
		most = math.max(most, n)
	end
	if (level == LEVEL.Venue and LaserVenueShapes.OneBeam[shape] == true) or LaserDraw.oneBeam(shape) then
		most = math.min(most, 1)
	end
	local out: LaserDraw.Members = { level = level, shape = shape, members = table.freeze(members), perEmitter = most }
	return table.freeze(out)
end

function LaserPlanRig.rig(input: LaserDraw.RigInput): ShowTypes.Outcome<Rig>
	local cap = input.tuning.BeamCap[input.venue]
	if cap == nil or #input.spans > #input.emitters then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	-- each emitter's window, its span, which put holds targets to (brief 55 items 30 and 31)
	local windows: { [number]: LaserField.Window } = {}
	for i, span in input.spans do
		if span ~= nil then
			windows[i] = span
		end
	end
	local layout =
		LaserField.layout(input.emitters, input.anchors, input.rig, input.names, input.shapes, input.warn, windows)
	if #layout.order == 0 then
		input.warn("the venue has no live laser; the engine declines it, which keeps its own looks", input.venue)
		return { ok = false, reason = ShowNames.Reason.Infeasible }
	end
	local members: { [string]: LaserDraw.Members } = {}
	for _, c in SHAPES do
		members[LaserDraw.key(c.level, c.shape)] = membersOf(layout, c.level, c.shape)
	end
	local rig: Rig = {
		venue = input.venue,
		layout = layout,
		spans = input.spans,
		cap = cap,
		members = table.freeze(members),
		tuning = input.tuning,
		barBeats = input.barBeats,
		warn = input.warn,
	}
	return { ok = true, value = rig }
end

return table.freeze(LaserPlanRig)
