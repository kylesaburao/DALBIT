--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): RaveRig's cache of the club rig, read once each time a Rig streams in. It
-- reads the rig's parts and ClubRig's build attributes and writes nothing; RaveRig keeps and drives what it returns.
-- It uses no Roblox global (only the instances and values it is given), so the offline tests
-- (studio/club/tests/rave.luau) run it on their mock rig as it is.
--   RigCache.build(m, cs, rays, warn, flash, plateDir, engineLasers?) -> Cache
--     m the Rig model, cs its ClubRig script (the build attributes), rays the RaycastParams the lasers' rays use;
--     plateDir(wx, wz) a world direction's X and Z as the plate's x and y (BuildingFrame.worldVectorToPlate over the
--     Building's frame, the caller's), which turns the loop's world positions into plan angles and the cones' positions
--     into the plate's axes (ConePlaces);
--     warn(key, message) is called once per part it has to leave out (a laser with no lens part, a head with no tilt
--     pivot or number, a par with no lens, a wash with no haze emitter); flash the venue's Show.Flash (its MaxRate,
--     CalmRate and OnSeconds, not ClubRig's built attribute); engineLasers true while the laser engine draws the venue's lasers
--     (EclipseLasers: brief 55 items 5 and 12), so the cache holds no laser (lasers and units empty) and the rave
--     writes none
--   RigCache.gap(c, calm) -> number      the least time between flashes: c.slowGap with reduce motion on, else c.fastest
--   RigCache.flashRate(c, calm) -> number  the comfort policy's flash rate (Comfort.flashRate of c.flash)
--   Cache: flash as given, 1 / its MaxRate as fastest (the gate between flashes in normal play) and 1 / its CalmRate as
--     slowGap (reduce motion's gate, and the floor the counted beats keep), its OnSeconds as flashOn (a flash's lit time,
--     under fastest); the rig's values (ClubRig's: Dim, GlowMin,
--     CoronaGlow, CoronaBrightness, DropTime (a drop's flash time, in seconds) as dropTime, LaserT, the laser
--     angles in radians, LaserMax,
--     LaserMinY, BeamFadeSteps, the white and violet light and lens colours, VipPeriod, and the pit's box as the Build
--     stamps it: pitBox its centre and axes on the Building's frame, pitHalf half its size along them, pitY its floor's
--     world height), and its parts:
--       loop     the halo's and the corona's Glow parts, ring by ring in HaloShow.RINGS' order, each ring by its plan
--                angle u (0..1, counter-clockwise from plan +x about the halo's centre), with its index i in its ring
--                and its glow scale (the corona's CoronaGlow, else 1)
--       lights   the corona's lights, each at its carrier's u
--       lasers   the Lasers model's units in name order: each one's beams by their Target's Index
--       units    the same units' LaserSystem records (LaserSystem.unit on those beams), in that order, for LaserSystem's
--                calls
--       heads    each head by its number (Club's Head_<n>), at its tilt's Pivot, whether it is a VIP head (VipBox),
--                and its place round the rig (ConePlaces: side, pair, own, around); pars each by its lens and place
--       half, count  ConePlaces' places with and without Kit's Mirror
--       momentHeads, momentHeights  each head's distance in plan from the pit's middle (drop 0, set by RaveRig) and
--                its height over the pit's floor, for a special moment's lap (ClubRave.momentFactor)
--       haze     the pit's haze emitter the machines' puffs copy: the one in the tallest haze box of the Wash
--   The fields RaveRig keeps in it as it runs: each segment's and light's colour step and key, exclude (the rays' list),
--   momentAir; the units keep the beams' and lenses' colour keys.
-- ModuleScript at ReplicatedStorage.DalbitClub.RigCache. Mirror of studio/club/client/RigCache.luau in the project
-- folder.
local ClubRave = require("./ClubRave")
local Comfort = require("./Show/Comfort")
local HaloShow = require("./HaloShow")
local LaserSystem = require("./LaserSystem")
local ConePlaces = require("./ConePlaces")
local N = require("./RaveRigNames")

local RigCache = {}

local TURN = 2 * math.pi -- a full turn, in radians
-- HaloShow.RINGS: the halo's rings in build order (Club's Ring_<i>), then the corona
local HALO_RINGS = #HaloShow.RINGS - 1
local CORONA = HaloShow.RINGS[#HaloShow.RINGS]
-- a head's number in its name (Club's Head_<n>)
local DIGITS = "%d+"

-- a venue's Show.Flash: the two rates and a flash's lit time
export type FlashTimes = Comfort.FlashRates & { OnSeconds: number }
export type Ramp = { [string]: { [number]: Color3 } }
export type Segment = {
	part: BasePart,
	u: number,
	i: number,
	ring: string,
	scale: number,
	built: Color3,
	ramp: Ramp,
	step: number?,
	accent: string?,
}
export type CoronaLight = {
	light: Light,
	u: number,
	i: number,
	built: Color3,
	ramp: Ramp,
	step: number?,
	accent: string?,
}
export type Laser = { beams: { [number]: LaserSystem.Bound } }
export type Head =
	{ index: number, pos: Vector3, vip: boolean, side: number, pair: number?, own: number, around: number }
export type Par = { lens: BasePart, pos: Vector3, pair: number?, own: number }
export type Cache = {
	script: Instance,
	loop: { Segment },
	lights: { CoronaLight },
	lasers: { Laser },
	units: { LaserSystem.Unit },
	lasersModel: Instance?,
	exclude: { Instance },
	rays: RaycastParams,
	dim: number,
	glowMin: number,
	coronaGlow: number,
	coronaBright: number,
	flashOn: number,
	flash: FlashTimes,
	fastest: number,
	slowGap: number,
	dropTime: number,
	laserT: number,
	laserFan: number,
	laserRise: number,
	laserTilt: number,
	laserSweep: number,
	laserMax: number,
	laserMinY: number,
	steps: number,
	white: Color3,
	lensWhite: Color3,
	violet: Color3,
	violetLens: Color3,
	heads: { Head },
	pars: { Par },
	half: number,
	count: number,
	pitBox: CFrame,
	pitHalf: Vector3,
	pitY: number,
	momentHeads: { ClubRave.Head },
	momentHeights: { number },
	momentAir: number?,
	vipPeriod: number,
	haze: ParticleEmitter?,
}
export type Warn = (key: string, message: string) -> ()
export type PlateDir = (wx: number, wz: number) -> (number, number)

-- the rig's values (ClubRig's build attributes); the parts are added by the builders below
local function readRig(cs: Instance, rays: RaycastParams, flash: FlashTimes): Cache
	-- a build attribute: any, as each holds its own kind (a number, a Color3, a Vector3 or a CFrame)
	local function a(name: string): any
		return cs:GetAttribute(name)
	end
	local R = N.RigAttr
	local pitBox: CFrame, pitHalf: Vector3 = a(R.PitBox), a(R.PitSize) / 2
	return {
		script = cs,
		loop = {},
		lights = {},
		lasers = {},
		units = {},
		lasersModel = nil,
		exclude = {},
		rays = rays,
		dim = a(R.Dim),
		glowMin = a(R.GlowMin),
		coronaGlow = a(R.CoronaGlow),
		coronaBright = a(R.CoronaBrightness),
		flashOn = flash.OnSeconds,
		flash = flash,
		fastest = 1 / flash.MaxRate,
		slowGap = 1 / flash.CalmRate,
		dropTime = a(R.DropTime),
		laserT = a(R.LaserT),
		laserFan = math.rad(a(R.LaserFan)),
		laserRise = math.rad(a(R.LaserRise)),
		laserTilt = math.rad(a(R.LaserTilt)),
		laserSweep = math.rad(a(R.LaserSweep)),
		laserMax = a(R.LaserMax),
		laserMinY = a(R.LaserMinY),
		steps = a(R.BeamFadeSteps),
		-- the room's white and violet, ClubRig's own (lights and lenses)
		white = a(R.White),
		lensWhite = a(R.LensWhite),
		violet = a(R.WashA),
		violetLens = a(R.LensA),
		heads = {},
		pars = {},
		half = 0,
		count = 0,
		-- the pit's box the heads aim into (ClubRig's; its floor half its height under its centre), and the VIP sweep's
		-- period
		pitBox = pitBox,
		pitHalf = pitHalf,
		pitY = pitBox.Position.Y - pitHalf.Y,
		momentHeads = {},
		momentHeights = {},
		momentAir = nil,
		vipPeriod = a(R.VipPeriod),
		haze = nil,
	}
end

-- the Glow parts directly under a group (a halo ring or the corona)
local function glowsOf(group: Instance?): { BasePart }
	local out = {}
	if group ~= nil then
		for _, p in group:GetChildren() do
			if p:IsA("BasePart") and p.Name == N.Rig.Glow then
				table.insert(out, p)
			end
		end
	end
	return out
end

-- the halo's centre in plan (the mean of its rings' Glow parts; the origin with none)
local function centreOf(rings: { [string]: { BasePart } }): (number, number)
	local sum: Vector3? = nil
	local count = 0
	for i = 1, HALO_RINGS do
		for _, p in rings[HaloShow.RINGS[i]] do
			sum = if sum ~= nil then sum + p.Position else p.Position
			count += 1
		end
	end
	if sum == nil then
		return 0, 0
	end
	local mid = sum / count
	return mid.X, mid.Z
end

-- the loop's segments and the corona's lights
local function buildLoop(c: Cache, m: Model, plateDir: PlateDir)
	local halo, corona = m:FindFirstChild(N.Rig.Halo), m:FindFirstChild(N.Rig.Corona)
	local rings: { [string]: { BasePart } } = {}
	for i = 1, HALO_RINGS do
		rings[HaloShow.RINGS[i]] = glowsOf(if halo ~= nil then halo:FindFirstChild(N.Rig.RingPrefix .. i) else nil)
	end
	rings[CORONA] = glowsOf(corona)
	local midX, midZ = centreOf(rings)
	local function around(pos: Vector3): number
		local x, y = plateDir(pos.X - midX, pos.Z - midZ)
		return (math.atan2(y, x) / TURN) % 1
	end
	for _, name in HaloShow.RINGS do
		local list: { Segment } = {}
		local scale = if name == CORONA then c.coronaGlow else 1
		for _, p in rings[name] do
			table.insert(
				list,
				{ part = p, u = around(p.Position), i = 0, ring = name, scale = scale, built = p.Color, ramp = {} }
			)
		end
		table.sort(list, function(p: Segment, q: Segment): boolean
			return p.u < q.u
		end)
		for i, e in list do
			e.i = i
			table.insert(c.loop, e)
		end
	end
	if corona ~= nil then
		for _, l in corona:GetDescendants() do
			local carrier = l.Parent
			if l:IsA("Light") and carrier ~= nil and carrier:IsA("BasePart") then
				local u = around(carrier.Position)
				table.insert(c.lights, { light = l, u = u, i = #c.lights + 1, built = l.Color, ramp = {} })
			end
		end
	end
end

-- a laser's beams by their Target's Index
local function beamsOf(lens: BasePart): { [number]: LaserSystem.Bound }
	local beams: { [number]: LaserSystem.Bound } = {}
	for _, b in lens:GetChildren() do
		local target = if b:IsA("Beam") then b.Attachment1 else nil
		local k = if target ~= nil then target:GetAttribute(N.PartAttr.Index) else nil
		if b:IsA("Beam") and target ~= nil and type(k) == "number" then
			beams[k] = { beam = b, target = target }
		end
	end
	return beams
end

-- the lasers in name order
local function buildLasers(c: Cache, m: Model, warn: Warn)
	local lasers = m:FindFirstChild(N.Rig.Lasers)
	c.lasersModel = lasers
	if lasers == nil then
		return
	end
	local models = lasers:GetChildren()
	table.sort(models, function(p: Instance, q: Instance): boolean
		return p.Name < q.Name
	end)
	for _, lm in models do
		local lens = lm:FindFirstChild(N.Rig.Lens)
		if lens ~= nil and lens:IsA("BasePart") then
			local origin = lens:FindFirstChild(N.Rig.Origin)
			local at = if origin ~= nil and origin:IsA("Attachment") then origin else nil
			local beams = beamsOf(lens)
			table.insert(c.units, LaserSystem.unit(lens, if at ~= nil then at.Position else Vector3.zero, beams))
			table.insert(c.lasers, { beams = beams })
		else
			warn(N.Rig.Lasers .. lm.Name, "laser " .. lm.Name .. " has no lens part; it stays ClubRig's")
		end
	end
end

-- the children of the rig's group `name`, none when it is missing
local function groupOf(m: Model, name: string): { Instance }
	local group = m:FindFirstChild(name)
	return if group ~= nil then group:GetChildren() else {}
end

-- the heads (each by its number, at its tilt pivot) and the pars (each by its lens)
local function findCones(c: Cache, m: Model, warn: Warn)
	for _, h in groupOf(m, N.Rig.Heads) do
		local pan = h:FindFirstChild(N.Rig.Pan)
		local tilt = if pan ~= nil then pan:FindFirstChild(N.Rig.Tilt) else nil
		local pivot = if tilt ~= nil then tilt:GetAttribute(N.PartAttr.Pivot) :: CFrame? else nil
		local digits = string.match(h.Name, DIGITS)
		local index = if digits ~= nil then tonumber(digits) else nil
		if pivot ~= nil and index ~= nil then
			local vip = h:GetAttribute(N.PartAttr.VipBox) ~= nil
			table.insert(c.heads, { index = index, pos = pivot.Position, vip = vip, side = 0, own = 0, around = 0 })
		else
			warn(N.Rig.Heads .. h.Name, "head " .. h.Name .. " has no tilt pivot or number; the rave leaves it out")
		end
	end
	for _, pm in groupOf(m, N.Rig.Pars) do
		local lens = pm:FindFirstChild(N.Rig.Lens)
		if lens ~= nil and lens:IsA("BasePart") then
			table.insert(c.pars, { lens = lens, pos = lens.Position, own = 0 })
		else
			warn(N.Rig.Pars .. pm.Name, "par " .. pm.Name .. " has no lens part; the rave leaves it out")
		end
	end
end

-- a world position in the plate's axes, as ConePlaces takes it (turned by plateDir; the places are relative, so the
-- plate's origin doesn't count)
local function platePoint(pos: Vector3, plateDir: PlateDir): ConePlaces.Point
	local x, y = plateDir(pos.X, pos.Z)
	return { x = x, y = y, z = pos.Y }
end

-- the cones' places (ConePlaces, heads then pars, in the plate's axes) and the heads' distances and heights for a
-- moment's lap
local function buildCones(c: Cache, m: Model, warn: Warn, plateDir: PlateDir)
	findCones(c, m, warn)
	local points: { ConePlaces.Point } = {}
	for _, e in c.heads do
		table.insert(points, platePoint(e.pos, plateDir))
	end
	for _, e in c.pars do
		table.insert(points, platePoint(e.pos, plateDir))
	end
	local layout = ConePlaces.places(points)
	for k, e in c.heads do
		local place = layout.places[k]
		e.side, e.pair, e.own, e.around = place.side, place.pair, place.own, place.around
	end
	for k, e in c.pars do
		local place = layout.places[#c.heads + k]
		e.pair, e.own = place.pair, place.own
	end
	c.half, c.count = layout.half, layout.count
	for _, e in c.heads do
		-- the distance in plan from the pit's centre, the same on any turn of the Building
		local mid = c.pitBox.Position
		local dx, dz = e.pos.X - mid.X, e.pos.Z - mid.Z
		table.insert(c.momentHeads, { r = math.sqrt(dx * dx + dz * dz), drop = 0 })
		table.insert(c.momentHeights, e.pos.Y - c.pitY)
	end
end

-- the pit's haze emitter (the one in the tallest haze box: the column over the pit)
local function findHaze(c: Cache, m: Model, warn: Warn)
	local wash = m:FindFirstChild(N.Rig.Wash)
	if wash == nil then
		return
	end
	local tallest: BasePart? = nil
	for _, e in wash:GetDescendants() do
		local box = e.Parent
		if e:IsA("ParticleEmitter") and e.Name == N.Rig.Haze and box ~= nil and box:IsA("BasePart") then
			if tallest == nil or tallest.Size.Y < box.Size.Y then
				c.haze, tallest = e, box
			end
		end
	end
	if c.haze == nil then
		warn(N.Rig.Haze, "the wash has no haze emitter; the haze machines don't puff")
	end
end

function RigCache.gap(c: Cache, calm: boolean): number
	return if calm then c.slowGap else c.fastest
end

function RigCache.flashRate(c: Cache, calm: boolean): number
	return Comfort.flashRate(c.flash, calm)
end

function RigCache.build(
	m: Model,
	cs: Instance,
	rays: RaycastParams,
	warn: Warn,
	flash: FlashTimes,
	plateDir: PlateDir,
	engineLasers: boolean?
): Cache
	local c = readRig(cs, rays, flash)
	buildLoop(c, m, plateDir)
	if engineLasers == true then
		c.lasersModel = m:FindFirstChild(N.Rig.Lasers)
	else
		buildLasers(c, m, warn)
	end
	buildCones(c, m, warn, plateDir)
	findHaze(c, m, warn)
	return c
end

return table.freeze(RigCache)
