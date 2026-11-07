--!strict
-- What stops a stadium laser's beam (brief 46 items 3 and 6): for StadiumRig, the raycast filter for each laser and the
-- streaming limit for a cast with no hit (BeamLimit). Roblox glue over the plan's rows and the rig's tree.
-- The choice: one ray per beam, on one Exclude RaycastParams per own-pylon value. The rig's line-array and PA modules
-- are fixture models under the rig (the rig's groups, FixtureFamily the plan's Names.Family.Speaker), so a params can't
-- exclude the rig whole. Each one's list is:
--   every child of the rig's groups but the Speaker fixtures (a group holding no Speaker fixture, whole);
--   the laser's own pylon's Speaker fixtures (the plan row's Pylon by BindingKey, the model's name);
--   the laser's own compound, whose lattice the lens sits in: the section's (the rig's parent) child named
--     StadiumRigNames.CompoundPrefix with its Pylon in CompoundDigits;
--   the extra folder (the cones'). The haze's cells have CanQuery off, so its folder needs no entry;
--   every character and the NPC body folders (BeamCast.characters).
-- So the rig's steel (the section's child StadiumRigNames.FrameModel: rings, ring lines, hangers, columns, the PA's
-- steel), a roof, tower, wall, floor, another compound or a speaker stops the beam. A beam stops on every ring, its own
-- lens's ring beyond the lens too: no lens stands inside the steel, so nothing there can stop a beam at its lens. Fixture
-- bodies (heads, LED bars, strips, other lasers' lenses) never stop one: they are small, and some move. A ring laser
-- (Pylon 0, Production's NO_PYLON) has no own speakers or compound. With no plan a laser's pylon is unknown: the whole rig
-- and every compound are excluded, so no beam stops at its own lens, and no speaker or pylon stops one either, warned once.
--   StadiumLaserStops.new(deps) -> Stops
--     deps.root the rig model, deps.folder the extra excluded folder (nil: none), deps.plan the venue's plan (its
--     BindingKey to Pylon map, and with deps.dryZone the limit: nil, warned once with the reason, runs with no limit),
--     deps.bodies the NPC body folders' names, deps.warn StadiumRig's warnOnce
--   StadiumLaserStops.invalidate(stops)
--     the lists are out of date (a fixture or a compound streamed, a character or body folder arrived): each is built
--     again at its next paramsFor
--   StadiumLaserStops.paramsFor(stops, name) -> RaycastParams
--     the params for the laser whose model is named name
--   StadiumLaserStops.ringOf(stops, name) -> number?
--     the plan ring (Production.Rings' index, the limit's) the laser named name hangs on: its row's Mount is that ring's
--     Id. nil for a laser on no ring, or with no plan
--   StadiumLaserStops.classOf(stops, inst) -> LaserLatch.Class
--     what a beam's ray stopped on (inst the RaycastResult's Instance, nil: none), for the renderer's hit test (brief 51
--     item 92): LaserLatch.Hit.Steel inside the rig's steel (the section's child StadiumRigNames.FrameModel), .Pylon
--     inside a pylon's compound (a section child named with StadiumRigNames.CompoundPrefix), else .Clear (a roof, tower,
--     wall, the stands, the floor, a speaker, or no hit)
--   stops.limit: BeamLimit.Limit?
-- Allocation per frame: none; the lists when streaming changes them. State: each Stops record's own; the module holds
-- none. ModuleScript at ReplicatedStorage.DalbitClub.StadiumLaserStops. Mirror of
-- studio/club/client/StadiumLaserStops.luau. Test: studio/club/tests/stadium_render_lasers.luau.
local BeamCast = require("./BeamCast")
local BeamLimit = require("./BeamLimit")
local LaserLatch = require("./LaserLatch")
local StadiumRigNames = require("./StadiumRigNames")

local A = StadiumRigNames.Attr
local NO_PYLON = 0 -- a fixture row's Pylon when it isn't a pylon fixture (the plan's; pylons count from 1)

-- the plan fields this reads (the venue's SeoulShowPlan)
export type Plan = {
	Root: { z: number },
	Production: {
		Names: { Family: { Speaker: string } },
		Rings: { BeamLimit.RingRow },
		Fixtures: { { BindingKey: string, Pylon: number, Mount: string } },
		Spots: { Floor: { Centre: { x: number, y: number }, Z: number } },
	},
	Roof: { DryZone: { Polygons: { { BeamLimit.Point } }, ZMax: number, ZTop: number } }?,
}
-- the DryZone module's API this reads (ReplicatedStorage.DalbitSky.DryZone)
export type DryZone = { inside: BeamLimit.Inside }
export type Warn = (key: string, message: string) -> ()
export type Deps = {
	root: Instance,
	folder: Instance?,
	plan: Plan?,
	dryZone: DryZone?,
	bodies: { string },
	warn: Warn,
}
export type Stops = {
	root: Instance,
	folder: Instance?,
	bodies: { string },
	pylonOf: { [string]: number }?,
	-- each laser's plan ring by BindingKey
	rings: { [string]: number },
	speaker: string?,
	limit: BeamLimit.Limit?,
	-- the lists' generation, and each params with the generation it was last listed at
	generation: number,
	params: { [number]: RaycastParams },
	listed: { [number]: number },
}

local StadiumLaserStops = {}

-- the limit from the plan's dry zone and floor, or nil, warned
local function limitOf(plan: Plan, dryZone: DryZone?, warn: Warn): BeamLimit.Limit?
	if dryZone == nil then
		warn("limit", "no DryZone module; an unstreamed roof, tower or ring doesn't stop a laser's beam")
		return nil
	end
	local roof = plan.Roof
	if roof == nil then
		warn("limit", "the plan has no Roof; an unstreamed roof, tower or ring doesn't stop a laser's beam")
		return nil
	end
	local floor = plan.Production.Spots.Floor
	return BeamLimit.new({
		rings = plan.Production.Rings,
		polygons = roof.DryZone.Polygons,
		zMax = roof.DryZone.ZMax,
		zTop = roof.DryZone.ZTop,
		ground = plan.Root.z,
		inside = dryZone.inside,
		centreX = floor.Centre.x,
		centreY = floor.Centre.y,
		floorZ = floor.Z,
	})
end

function StadiumLaserStops.new(deps: Deps): Stops
	local plan = deps.plan
	local stops: Stops = {
		root = deps.root,
		folder = deps.folder,
		bodies = deps.bodies,
		pylonOf = nil,
		rings = {},
		speaker = nil,
		limit = nil,
		generation = 0,
		params = {},
		listed = {},
	}
	if plan == nil then
		deps.warn(
			"stops",
			"no plan: a laser's own pylon is unknown, so no speaker or pylon stops a beam, and an unstreamed roof "
				.. "or tower doesn't"
		)
		return stops
	end
	local pylonOf: { [string]: number } = {}
	for _, row in plan.Production.Fixtures do
		pylonOf[row.BindingKey] = row.Pylon
	end
	stops.pylonOf = pylonOf
	local ringIndex: { [string]: number } = {}
	for i, ring in plan.Production.Rings do
		ringIndex[ring.Id] = i
	end
	for _, row in plan.Production.Fixtures do
		stops.rings[row.BindingKey] = ringIndex[row.Mount]
	end
	stops.speaker = plan.Production.Names.Family.Speaker
	stops.limit = limitOf(plan, deps.dryZone, deps.warn)
	return stops
end

function StadiumLaserStops.invalidate(stops: Stops)
	stops.generation += 1
end

local function isSpeaker(stops: Stops, inst: Instance): boolean
	return inst:GetAttribute(A.Family) == stops.speaker
end

-- the rig's part of pylon own's list: every child of its groups but the Speaker fixtures not on that pylon
local function listRig(stops: Stops, pylonOf: { [string]: number }, own: number, list: { Instance })
	for _, group in stops.root:GetChildren() do
		local members = group:GetChildren()
		local holdsSpeaker = false
		for _, m in members do
			holdsSpeaker = holdsSpeaker or isSpeaker(stops, m)
		end
		if holdsSpeaker then
			for _, m in members do
				if not isSpeaker(stops, m) or (own ~= NO_PYLON and pylonOf[m.Name] == own) then
					table.insert(list, m)
				end
			end
		else
			table.insert(list, group)
		end
	end
end

-- every compound in the section
local function listCompounds(section: Instance, list: { Instance })
	local prefix = StadiumRigNames.CompoundPrefix
	for _, c in section:GetChildren() do
		if string.sub(c.Name, 1, #prefix) == prefix then
			table.insert(list, c)
		end
	end
end

-- pylon own's Exclude list (the header's); a compound streamed out isn't listed, since nothing can hit it
local function listOf(stops: Stops, own: number): { Instance }
	local list: { Instance } = {}
	local folder, pylonOf, section = stops.folder, stops.pylonOf, stops.root.Parent
	if folder ~= nil then
		table.insert(list, folder)
	end
	BeamCast.characters(list, stops.bodies)
	if pylonOf == nil then
		table.insert(list, stops.root)
		if section ~= nil then
			listCompounds(section, list)
		end
		return list
	end
	listRig(stops, pylonOf, own, list)
	local name = StadiumRigNames.CompoundPrefix .. string.format(StadiumRigNames.CompoundDigits, own)
	local compound = if section ~= nil and own ~= NO_PYLON then section:FindFirstChild(name) else nil
	if compound ~= nil then
		table.insert(list, compound)
	end
	return list
end

function StadiumLaserStops.paramsFor(stops: Stops, name: string): RaycastParams
	local pylonOf = stops.pylonOf
	local found = if pylonOf ~= nil then pylonOf[name] else nil
	local own = if found ~= nil then found else NO_PYLON
	local existing: RaycastParams? = stops.params[own]
	local params = if existing ~= nil then existing else RaycastParams.new()
	if existing == nil then
		params.FilterType = Enum.RaycastFilterType.Exclude
		stops.params[own] = params
	end
	if stops.listed[own] ~= stops.generation then
		stops.listed[own] = stops.generation
		params.FilterDescendantsInstances = listOf(stops, own)
	end
	return params
end

function StadiumLaserStops.classOf(stops: Stops, inst: Instance?): LaserLatch.Class
	local section = stops.root.Parent
	local x = inst
	while x ~= nil and x.Parent ~= section do
		x = x.Parent
	end
	if x == nil or section == nil then
		return LaserLatch.Hit.Clear
	end
	if x.Name == StadiumRigNames.FrameModel then
		return LaserLatch.Hit.Steel
	end
	if string.find(x.Name, StadiumRigNames.CompoundPrefix, 1, true) == 1 then
		return LaserLatch.Hit.Pylon
	end
	return LaserLatch.Hit.Clear
end

function StadiumLaserStops.ringOf(stops: Stops, name: string): number?
	return stops.rings[name]
end

return table.freeze(StadiumLaserStops)
