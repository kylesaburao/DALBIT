--!strict
-- LaserFieldLayout: a venue's layout, built once per rig, its contract LaserField's header (the layout's fields, layout
-- and facingOf): the live emitters in azimuth order, their mirror partners, neighbour groups and core, the meeting
-- points' height, each emitter's place for the sync modes (syncPlace, below) and the output buffer every shape writes.
-- LaserField re-exports layout and facingOf, so callers name them LaserField.x.
-- syncPlace (LaserFieldTypes.SyncPlace, brief 76 items 1, 14 and 20), each live emitter's by index, from its azimuth
-- about the floor's centre measured from the sync axis: the way the audience faces the stage from its front, the
-- layout's axis (layout.axisX, axisY: toward the stage point); a centre stage (its point over the floor's centre, the
-- stadium's) has no such line, so its front is its main DJ set's facing (anchors.front) and the axis that turned half a
-- turn:
--   side      1 on the left of the axis, -1 on the right, as seen from in front of the stage facing it; an emitter on
--             the axis takes 1 as its pair's primary (or alone) and -1 as the other of its pair
--   waveRank  0 .. its place round the room, counter-clockwise from the axis (ties by id)
--   quarter   the kaleidoscope's sign: the four quarters the axis and the line square to it cut, half-open
--             counter-clockwise from the axis, take 1, -1, 1, -1 in turn, so neighbouring quarters are mirror images and
--             opposite ones turned half a turn; within its quarter an emitter's place counts from the square line
--             inward, and its counterparts are the emitters at the same place in the other three quarters. One whose
--             place is past the smallest quarter's count has no counterpart: 0, dark
-- Pure: no Roblox API, no Kit, no random source. Allocation: layout builds the layout. State: none beyond the layout a
-- caller holds. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserFieldLayout. Mirror of
-- studio/club/client/Show/Laser/LaserFieldLayout.luau. Test: studio/club/tests/show/laser_headroom.luau.
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserHeadroom = require("./LaserHeadroom")
local RigTypes = require("../../RigTypes")

type Anchors = RigTypes.Anchors
type Emitter = RigTypes.Emitter
type Point = RigTypes.Point
type Beam = LaserFieldTypes.Beam
type Layout = LaserFieldTypes.Layout
type Tuning = LaserFieldTypes.Tuning
type Warn = LaserFieldTypes.Warn
type Window = LaserFieldTypes.Window

local TURN = 2 * math.pi
local QUARTER = TURN / 4
-- the kaleidoscope quarters' signs, counter-clockwise from the axis (the header)
local QUARTER_SIGNS = table.freeze({ 1, -1, 1, -1 })
-- a share of a distance within which two emitters stand equally near (plan rounding)
local TIE_SHARE = 1e-6

local LaserFieldLayout = {}

-- the live emitters' indices in azimuth order about a point (ties by id, so the order is the same every run)
local function byAzimuth(emitters: { Emitter }, indices: { number }, azimuth: { number })
	table.sort(indices, function(a: number, b: number): boolean
		if azimuth[a] ~= azimuth[b] then
			return azimuth[a] < azimuth[b]
		end
		return emitters[a].id < emitters[b].id
	end)
end

-- the neighbour groups: live emitters by cluster, each in azimuth order, the groups in azimuth order of their centres
local function groupsOf(layout: Layout, cx: number, cy: number)
	local byCluster: { [string]: number } = {}
	for _, i in layout.order do
		local key = layout.emitters[i].cluster
		local g = byCluster[key]
		if g == nil then
			g = #layout.groups + 1
			byCluster[key] = g
			layout.groups[g] = {}
		end
		table.insert(layout.groups[g], i)
		layout.groupOf[i] = g
		layout.slot[i] = #layout.groups[g]
	end
	local groupAzimuth: { number } = {}
	for g, members in layout.groups do
		local x, y, z, top = 0, 0, 0, -math.huge
		for _, i in members do
			local p = layout.emitters[i].position
			x, y, z, top = x + p.x, y + p.y, z + p.z, math.max(top, p.z)
		end
		layout.groupTop[g] = top
		local n = #members
		layout.groupCentre[g] = { x = x / n, y = y / n, z = z / n }
		groupAzimuth[g] = math.atan2(y / n - cy, x / n - cx) % TURN
		table.insert(layout.groupOrder, g)
	end
	table.sort(layout.groupOrder, function(a: number, b: number): boolean
		return groupAzimuth[a] < groupAzimuth[b]
	end)
end

-- the venue's core (the layout's header)
local function coreOf(layout: Layout)
	local count = 0
	for _, name in { layout.names.Set.Centre, layout.names.Set.Booth } do
		local set = layout.rig.Sets[name]
		if set ~= nil then
			count += if set.Count ~= nil then set.Count else 0
			for _, i in layout.order do
				if layout.emitters[i].set == name then
					table.insert(layout.core, i)
				end
			end
		end
	end
	if #layout.core > 0 or count == 0 then
		return
	end
	if #layout.order == 0 then
		layout.warn("the venue has no live emitters; its core is empty")
		return
	end
	-- the core sets aren't live (item 64: today's rig): the stand-in of the header, the expected state, not a fault
	local stage = layout.anchors.stage
	local near = table.clone(layout.order)
	local function distance(i: number): number
		local p = layout.emitters[i].position
		return (p.x - stage.x) ^ 2 + (p.y - stage.y) ^ 2
	end
	table.sort(near, function(a: number, b: number): boolean
		local da, db = distance(a), distance(b)
		if da ~= db then
			return da < db
		end
		return layout.emitters[a].id < layout.emitters[b].id
	end)
	-- every emitter as near as the last one counted joins, so a ring of equals stands in whole and keeps its symmetry
	local reach = distance(near[math.min(count, #near)]) * (1 + TIE_SHARE)
	for _, i in near do
		if distance(i) <= reach then
			table.insert(layout.core, i)
		end
	end
	byAzimuth(layout.emitters, layout.core, layout.azimuth)
end

-- each live emitter's partner by index, where both are live and name each other
local function partnersOf(layout: Layout)
	local index: { [string]: number } = {}
	for i, e in layout.emitters do
		index[e.id] = i
	end
	for i, e in layout.emitters do
		local j = if e.partner ~= nil then index[e.partner] else nil
		local paired = j ~= nil and j ~= i and layout.live[i] and layout.live[j]
		if paired and j ~= nil and layout.emitters[j].partner == e.id then
			layout.partner[i] = j
			layout.primary[i] = i < j
		else
			layout.primary[i] = true
		end
	end
end

-- the sync modes' axis (the header): the layout's, else, with the stage point over the floor's centre, the way the
-- audience faces the stage from its front (anchors.front turned half a turn); +x, warned, with neither
local function syncAxis(layout: Layout): (number, number)
	local stage, centre = layout.anchors.stage, layout.anchors.floorCentre
	if stage.x ~= centre.x or stage.y ~= centre.y then
		return layout.axisX, layout.axisY
	end
	local front = layout.anchors.front
	if front == nil then
		layout.warn(
			"the stage point stands over the floor's centre and the anchors name no stage front; sync counts from +x"
		)
		return layout.axisX, layout.axisY
	end
	return -math.cos(front), -math.sin(front)
end

-- the side of the axis (ax, ay) emitter i stands on (the header), its pair splitting a tie on the axis
local function sideOf(layout: Layout, i: number, ax: number, ay: number): number
	local p, c = layout.emitters[i].position, layout.anchors.floorCentre
	local dx, dy = p.x - c.x, p.y - c.y
	local cross = ax * dy - ay * dx
	if math.abs(cross) > TIE_SHARE * math.sqrt(dx * dx + dy * dy) then
		return if cross > 0 then 1 else -1
	end
	return if layout.primary[i] then 1 else -1
end

-- the emitters of each quarter (the header) by place, from the square line inward (ties by id)
local function byPlace(layout: Layout, members: { number }, angle: { [number]: number })
	local function inward(i: number): number
		local t = (angle[i] - QUARTER) % (2 * QUARTER)
		return math.min(t, 2 * QUARTER - t)
	end
	table.sort(members, function(a: number, b: number): boolean
		local da, db = inward(a), inward(b)
		if da ~= db then
			return da < db
		end
		return layout.emitters[a].id < layout.emitters[b].id
	end)
end

-- the sync modes' places (the header), once per layout
local function syncPlaceOf(layout: Layout): LaserFieldTypes.SyncPlace
	local place: LaserFieldTypes.SyncPlace = { side = {}, waveRank = {}, quarter = {} }
	local ax, ay = syncAxis(layout)
	local from = math.atan2(ay, ax)
	local round = table.clone(layout.order)
	local angle: { [number]: number } = {}
	for _, i in round do
		angle[i] = (layout.azimuth[i] - from) % TURN
		place.side[i] = sideOf(layout, i, ax, ay)
	end
	table.sort(round, function(a: number, b: number): boolean
		if angle[a] ~= angle[b] then
			return angle[a] < angle[b]
		end
		return layout.emitters[a].id < layout.emitters[b].id
	end)
	local quarters: { { number } } = { {}, {}, {}, {} }
	for rank, i in round do
		place.waveRank[i] = rank - 1
		table.insert(quarters[math.min(math.floor(angle[i] / QUARTER), #QUARTER_SIGNS - 1) + 1], i)
	end
	local least = math.huge
	for _, members in quarters do
		least = math.min(least, #members)
	end
	for q, members in quarters do
		byPlace(layout, members, angle)
		for k, i in members do
			place.quarter[i] = if k <= least then QUARTER_SIGNS[q] else 0
		end
	end
	return place
end

-- the meeting points' height (item 79: reached level or from below): the stage point's, raised in a venue with a ring
-- rig to its highest live lens under the rig's lowest underside, so every such lens reaches it level or from below and
-- its ray carries on up
local function meetHeight(layout: Layout): number
	local z, under = layout.anchors.stage.z, layout.bounds.rigLow
	if under == nil then
		return z
	end
	for _, i in layout.order do
		local lens = layout.emitters[i].position.z
		if lens < under and not layout.emitters[i].stage then
			z = math.max(z, lens)
		end
	end
	return z
end

-- brief 51 item 93: Out and Down lenses are built facing out and fire inward (LaserScan), so they face the bowl's
-- centre; every other class faces its built yaw
function LaserFieldLayout.facingOf(emitter: Emitter, names: RigTypes.KitNames, centre: Point): number
	local aim = emitter.aim
	if aim == names.Aim.Out or aim == names.Aim.Down then
		local p = emitter.position
		return math.atan2(centre.y - p.y, centre.x - p.x)
	end
	return emitter.yaw
end

function LaserFieldLayout.layout(
	emitters: { Emitter },
	anchors: Anchors,
	rig: RigTypes.KitRig,
	names: RigTypes.KitNames,
	tuning: Tuning,
	warn: Warn,
	windows: { [number]: Window }?
): Layout
	local cx, cy = anchors.floorCentre.x, anchors.floorCentre.y
	local ax, ay = anchors.stage.x - cx, anchors.stage.y - cy
	local axis = math.sqrt(ax * ax + ay * ay)
	local across = rig.Mirror.Rule == names.Mirror.Across
	if across and axis <= 0 then
		warn("the rig mirrors Across but its stage point stands over the floor's centre; its pairs turn Round instead")
		across = false
	end
	local layout: Layout = {
		syncPlace = { side = {}, waveRank = {}, quarter = {} },
		emitters = emitters,
		beams = {},
		live = {},
		partner = {},
		primary = {},
		azimuth = {},
		order = {},
		facing = {},
		facingX = {},
		facingY = {},
		member = {},
		oneBeam = false,
		core = {},
		groups = {},
		groupOrder = {},
		groupOf = {},
		slot = {},
		groupCentre = {},
		groupTop = {},
		meetZ = anchors.stage.z,
		windows = if windows ~= nil then windows else {},
		shift = 0,
		anchors = anchors,
		bounds = LaserHeadroom.bounds(anchors, rig.Clearance),
		across = across,
		axisX = if axis > 0 then ax / axis else 1,
		axisY = if axis > 0 then ay / axis else 0,
		names = names,
		rig = rig,
		tuning = tuning,
		warn = warn,
	}
	for i, e in emitters do
		local set = rig.Sets[e.set]
		layout.live[i] = set ~= nil and set.Live
		layout.member[i] = false
		layout.azimuth[i] = math.atan2(e.position.y - cy, e.position.x - cx) % TURN
		local facing = LaserFieldLayout.facingOf(e, names, anchors.floorCentre)
		layout.facing[i], layout.facingX[i], layout.facingY[i] = facing, math.cos(facing), math.sin(facing)
		local beams: { Beam } = {}
		for k = 1, e.beams do
			local p = e.position
			beams[k] = { x = p.x, y = p.y, z = p.z, lit = false, hit = false }
		end
		layout.beams[i] = beams
		if layout.live[i] then
			table.insert(layout.order, i)
		end
	end
	byAzimuth(emitters, layout.order, layout.azimuth)
	partnersOf(layout)
	groupsOf(layout, cx, cy)
	coreOf(layout)
	layout.syncPlace = syncPlaceOf(layout)
	layout.meetZ = meetHeight(layout)
	return layout
end

return table.freeze(LaserFieldLayout)
