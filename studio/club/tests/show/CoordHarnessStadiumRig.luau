--!strict
-- The stadium coordination harness's rig (brief 85 round 2; not a suite): the fixture instances the stadium's renderers
-- bind, made from the client plan's rows (SeoulShowPlan.Production.Fixtures) on CoordHarnessStadiumRoblox's fakes, with
-- no production build. Only what the renderers read is made, at each row's plan position in the world through the
-- venue's frame (VenueFrame.toWorld, the frame RigStadium hands its rig):
--   - a head (family Head): the model named by its BindingKey holding the Display part and model Pan (Pivot attribute)
--     holding model Tilt (Pivot) holding the Lens, whose SpotLight and two Beams (the core the narrower) run from its
--     Origin attachment along the lens's X axis to its End attachment. The lens's X axis points straight down, the built
--     rest's aim; the pivots carry no yaw (the build's turns each head to its row's Yaw, which only moves where a tilted
--     head's beam lands);
--   - a laser (family Laser): the model named by its BindingKey holding the Lens with its Origin attachment and one Beam
--     per plan beam (Production.LaserBeams) to the attachments TargetPrefix .. k, built straight down;
--   - an LED bar (family LedBar): the model named by its BindingKey holding the Lens with a SurfaceLight, off;
--   - the LED walls: one run model per wall of SeoulRoom.fixtures (each a plan ArchDomain), tagged VenueNames.Tag.Fixture
--     with the venue's VenueNames.Attr.Venue, one part per column carrying StadiumStrips.Names' ShowDomain and
--     ShowSample, under a Folder beside the rig.
-- Every fixture model carries StadiumRigNames.Attr's Id, Family, Group and Sector from its row. The rig model carries
-- VenueNames.Tag.Rig and the venue's Attr.Venue. Haze cabinets, washes, speakers, reveals and the ring steel aren't made:
-- their renderers warn and skip them.
--   CoordHarnessStadiumRig.build(deps) -> Rig
--     deps.env the fake Roblox, deps.plan SeoulShowPlan, deps.place the venue's frame (VenueFrame.Place), deps.parent
--     the rig's zone model, deps.walls SeoulRoom.fixtures' LED walls, deps.stripNames StadiumStrips.Names, deps.venueId
--   Rig: { model, heads, lasers, bars by key, runs by wall key (each { part by column }) }
local BuildNames = require("../../../build/BuildNames")
local StadiumRigNames = require("../../client/StadiumRigNames")
local VenueFrame = require("../../client/VenueFrame")
local VenueNames = require("../../client/VenueNames")
local CoordHarnessStadiumRoblox = require("./CoordHarnessStadiumRoblox")

type Fake = CoordHarnessStadiumRoblox.Fake

local R = BuildNames.Rig
local A = StadiumRigNames.Attr
local PIVOT = BuildNames.Motion.Pivot

-- the harness's own sizes for parts no check reads the size of (studs)
local CLASS = table.freeze({
	Model = "Model",
	Folder = "Folder",
	Part = "Part",
	SpotLight = "SpotLight",
	SurfaceLight = "SurfaceLight",
	Attachment = "Attachment",
	Beam = "Beam",
})
local LENS_REACH = 20 -- a built beam's length along its lens's X axis
local PAN_RISE = 1 -- the Pan pivot's height over the Tilt's
local CORE_WIDTH, GLOW_WIDTH = 0.5, 1 -- the core beam is the narrower
local BUILT_TRANSPARENCY = 0.85 -- a lens's and a panel's built Transparency
local WALLS_FOLDER = "CoordHarnessLedWalls"
local DOWN_TURN = -math.pi / 2 -- the turn about Z that points a lens's X axis straight down

export type Deps = {
	env: CoordHarnessStadiumRoblox.Env,
	plan: any,
	place: VenueFrame.Place,
	parent: Fake,
	walls: { { key: string, cols: number } },
	stripNames: { ShowDomain: string, ShowSample: string },
	venueId: string,
}
export type Rig = {
	model: Fake,
	heads: { [string]: Fake },
	lasers: { [string]: Fake },
	bars: { [string]: Fake },
	runs: { [string]: { Fake } },
}

local CoordHarnessStadiumRig = {}

local function worldOf(deps: Deps, p: { x: number, y: number, z: number }): Fake
	local x, y, z = VenueFrame.toWorld(deps.place, p.x, p.y, p.z)
	return deps.env.v3(x, y, z)
end

local function fixtureModel(deps: Deps, row: any, parent: Fake): Fake
	local m = deps.env.new(CLASS.Model, row.BindingKey, parent)
	m:SetAttribute(A.Id, row.Id)
	m:SetAttribute(A.Family, row.Family)
	m:SetAttribute(A.Group, row.Group)
	m:SetAttribute(A.Sector, row.Sector)
	return m
end

local function lensPart(env: CoordHarnessStadiumRoblox.Env, parent: Fake, frame: Fake): Fake
	local white = env.color(1, 1, 1)
	return env.new(CLASS.Part, R.Lens, parent, { CFrame = frame, Transparency = BUILT_TRANSPARENCY, Color = white })
end

local function beam(env: CoordHarnessStadiumRoblox.Env, name: string, parent: Fake, a0: Fake, a1: Fake, width: number)
	return env.new(CLASS.Beam, name, parent, {
		Attachment0 = a0,
		Attachment1 = a1,
		Width0 = width,
		Width1 = width,
		Enabled = false,
		Transparency = nil,
		Color = nil,
		Brightness = 1,
		LightEmission = 1,
		LightInfluence = 0,
		ZOffset = 0,
		Texture = "",
		Segments = 1,
		FaceCamera = true,
	})
end

local function head(deps: Deps, row: any, parent: Fake): Fake
	local env = deps.env
	local m = fixtureModel(deps, row, parent)
	local at = worldOf(deps, row.Position)
	local pan = env.new(CLASS.Model, R.Pan, m)
	pan:SetAttribute(PIVOT, env.cframe(at + env.v3(0, PAN_RISE, 0)))
	local tilt = env.new(CLASS.Model, R.Tilt, pan)
	tilt:SetAttribute(PIVOT, env.cframe(at))
	env.new(CLASS.Part, StadiumRigNames.Display, m, {
		CFrame = env.cframe(at + env.v3(0, PAN_RISE, 0)),
		Transparency = BUILT_TRANSPARENCY,
		Color = env.color(1, 1, 1),
	})
	local frame = env.cframe(at) * env.globals.CFrame.Angles(0, 0, DOWN_TURN)
	local lens = lensPart(env, tilt, frame)
	env.new(CLASS.SpotLight, CLASS.SpotLight, lens, { Enabled = false, Brightness = 0, Angle = 30, Range = 60 })
	local origin = env.new(CLASS.Attachment, R.Origin, lens, { Position = env.v3(0, 0, 0) })
	local stop = env.new(CLASS.Attachment, R.End, lens, { Position = env.v3(LENS_REACH, 0, 0) })
	beam(env, R.Core, lens, origin, stop, CORE_WIDTH)
	beam(env, R.Glow, lens, origin, stop, GLOW_WIDTH)
	return m
end

local function laser(deps: Deps, row: any, parent: Fake): Fake
	local env = deps.env
	local m = fixtureModel(deps, row, parent)
	local lens = lensPart(env, m, env.cframe(worldOf(deps, row.Position)))
	local origin = env.new(CLASS.Attachment, R.Origin, lens, { Position = env.v3(0, 0, 0) })
	for k = 1, deps.plan.Production.LaserBeams do
		local target = env.new(
			CLASS.Attachment,
			StadiumRigNames.TargetPrefix .. k,
			lens,
			{ Position = env.v3(0, -LENS_REACH, 0) }
		)
		beam(env, CLASS.Beam .. k, lens, origin, target, CORE_WIDTH)
	end
	return m
end

local function bar(deps: Deps, row: any, parent: Fake): Fake
	local env = deps.env
	local m = fixtureModel(deps, row, parent)
	local lens = lensPart(env, m, env.cframe(worldOf(deps, row.Position)))
	env.new(CLASS.SurfaceLight, CLASS.SurfaceLight, lens, { Enabled = false, Brightness = 1, Angle = 90, Range = 20 })
	return m
end

local function walls(deps: Deps, rig: Rig)
	local env = deps.env
	local folder = env.new(CLASS.Folder, WALLS_FOLDER, deps.parent)
	for _, wall in deps.walls do
		local run = env.new(CLASS.Model, wall.key, folder)
		run:SetAttribute(VenueNames.Attr.Venue, deps.venueId)
		env.tag(run, VenueNames.Tag.Fixture)
		local parts: { Fake } = {}
		for col = 1, wall.cols do
			local p = env.new(CLASS.Part, wall.key .. "/" .. col, run, {
				CFrame = env.cframe(env.v3(0, 0, 0)),
				Transparency = BUILT_TRANSPARENCY,
				Color = env.color(1, 1, 1),
			})
			p:SetAttribute(deps.stripNames.ShowDomain, wall.key)
			p:SetAttribute(deps.stripNames.ShowSample, col)
			parts[col] = p
		end
		rig.runs[wall.key] = parts
	end
end

function CoordHarnessStadiumRig.build(deps: Deps): Rig
	local env = deps.env
	local model = env.new(CLASS.Model, R.Model, deps.parent)
	model:SetAttribute(VenueNames.Attr.Venue, deps.venueId)
	env.tag(model, VenueNames.Tag.Rig)
	local rig: Rig = { model = model, heads = {}, lasers = {}, bars = {}, runs = {} }
	local family = deps.plan.Production.Names.Family
	for _, row in deps.plan.Production.Fixtures do
		if row.Family == family.Head then
			rig.heads[row.BindingKey] = head(deps, row, model)
		elseif row.Family == family.Laser then
			rig.lasers[row.BindingKey] = laser(deps, row, model)
		elseif row.Family == family.LedBar then
			rig.bars[row.BindingKey] = bar(deps, row, model)
		end
	end
	walls(deps, rig)
	return rig
end

return table.freeze(CoordHarnessStadiumRig)
