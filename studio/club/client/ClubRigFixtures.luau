--!strict
-- ECLIPSE's light rig: ClubRig's lookups, made once at start from the rig model's parts (Build.Club's fixtures, by
-- BuildNames.Rig's names), into one Fixtures record its parts read and none rewrites (each head's pose and its beams'
-- levels aside, which ClubRigHeads keeps on the head).
--   ClubRigFixtures.find(rig, script, clubLife, cfg) -> Fixtures
--     heads    the moving heads, by their number: each head's parts' offsets from its Pan and Tilt pivots (Motion.Pivot),
--              its lens, light and burst beams (the lens's Origin and End attachments, its Core and Glow beams), the aim
--              along its light's face, its VIP sweep (VipBox, VipSize), its plan angle round the heads' middle (the halo's
--              centre, for the wash's hot cores) and the floor its beams end over (the pit's until it aims elsewhere).
--              The floods (Kit.Detail.HALO_FLOODS: the last ClubLife RaveCone_Floods heads by number) leave the show
--              while Kit.ClubLife.Rave.Cones.Enabled is off: dark (no light, no beams, the lens unlit at Dim) and still
--     strobes  each fixture's lens, light and number (its model's, Build.Club's Strobe_n: the pattern slot's strobe n)
--     lasers   each laser's LaserSystem unit: its lens, its Origin and its beams by their Target's Index
--     laserAim the lasers' sweep (LaserAims.club of cfg)
--     walls    the LED walls (LedWall, LedFace): their panels with column and row, and the backing's light
--     lines, lineCount  the north glass's lines with their Order, and the highest Order
--     glows    the halo's glow lines (the parts named Glow in the Halo model)
--     coronaGlows, coronaLights  the corona's glow pieces and lights
--     wash, hazes, hazeBand, mists  the Wash model; every emitter named Haze in it (the column over the pit and its rings)
--              with its build rate, filled at once so joining mid-set needs no wait; the tallest haze box (the column the
--              accent's patches drift through); the white mist's emitters (Mist) with their build rate, brightness and
--              colour
--     pars     the wash's par cans: each lens, its light and number (its model's Par_n: the pattern slot's par n)
--   ClubRigFixtures.around(frame, origin, mid) -> number
--     origin's plan angle round mid (radians counter-clockwise from plan +x): the world offset in the plate's terms on
--     frame (BuildingFrame.worldVectorToPlate); find gives each head its angle on the Building's frame (Kit.Building)
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigFixtures. Mirror of studio/club/client/ClubRigFixtures.luau in the
-- project folder.
local ClubRigNames = require("./ClubRigNames")
local ClubRigConfig = require("./ClubRigConfig")
local CoordVenueLamps = require("./CoordVenueLamps")
local LaserAims = require("./LaserAims")
local LaserSystem = require("./LaserSystem")
local BuildNames = require("../DalbitShared/BuildNames")
local BuildingFrame = require("../DalbitShared/BuildingFrame")
local Kit = require("../DalbitShared/Kit")

type Config = ClubRigConfig.Config

local R = BuildNames.Rig
local PIVOT = BuildNames.Motion.Pivot

export type Pose = { part: BasePart, offset: CFrame }
export type Head = {
	index: number,
	panRest: CFrame,
	tiltOff: CFrame,
	origin: Vector3,
	panParts: { Pose },
	tiltParts: { Pose },
	lens: BasePart?,
	light: SpotLight?,
	phi: number,
	theta: number,
	vipBox: CFrame?,
	vipSize: Vector3?,
	beamFrom: Attachment?,
	beamTo: Attachment?,
	core: Beam?,
	glowBeam: Beam?,
	aim: Vector3?,
	around: number,
	floorY: number,
	-- written as the head moves (ClubRigHeads): its pan and tilt speeds, its beams' level step and colour
	panVel: number?,
	tiltVel: number?,
	beamLevel: number?,
	beamColor: Color3?,
	-- the pattern slot's hold (ClubRigHeads, brief 85): nil while the head isn't following the slot's planned pose, else
	-- a ClubRigHeads.Follow value (following; following with its over-cap step warned this run)
	slotFollow: string?,
}
-- number: its model's number (Build.Club's Strobe_n, Laser_n), the pattern slot's index for a strobe
export type Lamp = {
	part: BasePart,
	light: Light?,
	number: number?,
}
export type Panel = { part: BasePart, col: number, row: number }
export type Wall = { key: string, cols: number, rows: number, panels: { Panel }, light: Light? }
export type Line = { part: BasePart, order: number }
-- a haze emitter: its rate this frame (ClubRigHaze) and its build rate
export type Haze = { e: ParticleEmitter, rate: number, built: number }
export type Mist = { e: ParticleEmitter, rate: number, bright: number, color: ColorSequence }
-- number: its model's number (Build.Club's Par_n), the pattern slot's index
export type Par = { lens: BasePart, light: SpotLight?, number: number? }
export type Fixtures = {
	heads: { Head },
	strobes: { Lamp },
	lasers: { LaserSystem.Unit },
	laserAim: LaserAims.Club,
	walls: { Wall },
	lines: { Line },
	lineCount: number,
	glows: { BasePart },
	coronaGlows: { BasePart },
	coronaLights: { Light },
	wash: Instance?,
	hazes: { Haze },
	hazeBand: BasePart?,
	mists: { Mist },
	pars: { Par },
}

local ClubRigFixtures = {}

function ClubRigFixtures.around(frame: BuildingFrame.Frame, origin: Vector3, mid: Vector3): number
	local x, y = BuildingFrame.worldVectorToPlate(frame, origin.X - mid.X, 0, origin.Z - mid.Z)
	return math.atan2(y, x)
end

-- an attribute's value: any, as each holds its own kind (a number, a CFrame or a Vector3)
local function attr(x: Instance, name: string): any
	return x:GetAttribute(name)
end

local function partOf(x: Instance?): BasePart?
	if x ~= nil and x:IsA("BasePart") then
		return x
	end
	return nil
end

local function beamOf(x: Instance?): Beam?
	if x ~= nil and x:IsA("Beam") then
		return x
	end
	return nil
end

local function spotOf(x: Instance?): SpotLight?
	if x ~= nil and x:IsA("SpotLight") then
		return x
	end
	return nil
end

local function attachmentOf(x: Instance?): Attachment?
	if x ~= nil and x:IsA("Attachment") then
		return x
	end
	return nil
end

-- one head's record, or nil when it has no Pan holding a Tilt
local function headOf(h: Instance, count: number): Head?
	local pan = h:FindFirstChild(R.Pan)
	local tilt = if pan ~= nil then pan:FindFirstChild(R.Tilt) else nil
	if pan == nil or tilt == nil then
		return nil
	end
	local panRest: CFrame, tiltRest: CFrame = attr(pan, PIVOT), attr(tilt, PIVOT)
	local lens = partOf(tilt:FindFirstChild(R.Lens))
	local e: Head = {
		index = tonumber(string.match(h.Name, "%d+")) or count + 1,
		panRest = panRest,
		tiltOff = panRest:ToObjectSpace(tiltRest),
		origin = tiltRest.Position,
		panParts = {},
		tiltParts = {},
		lens = lens,
		light = if lens ~= nil then spotOf(lens:FindFirstChildOfClass(ClubRigNames.Class.SpotLight)) else nil,
		phi = 0,
		theta = 0,
		vipBox = attr(h, R.VipBox),
		vipSize = attr(h, R.VipSize),
		around = 0,
		floorY = 0,
	}
	-- its burst beams (item 17): the lens's Origin and End attachments, the Core and Glow beams
	if lens ~= nil then
		e.beamFrom, e.beamTo = attachmentOf(lens:FindFirstChild(R.Origin)), attachmentOf(lens:FindFirstChild(R.End))
		e.core, e.glowBeam = beamOf(lens:FindFirstChild(R.Core)), beamOf(lens:FindFirstChild(R.Glow))
		-- the shaft runs along the light's own face, in the lens's frame
		local light = e.light
		e.aim = Vector3.FromNormalId(if light ~= nil then light.Face else Enum.NormalId.Right)
	end
	for _, p in pan:GetDescendants() do
		if p:IsA("BasePart") then
			if p:IsDescendantOf(tilt) then
				table.insert(e.tiltParts, { part = p, offset = tiltRest:ToObjectSpace(p.CFrame) })
			else
				table.insert(e.panParts, { part = p, offset = panRest:ToObjectSpace(p.CFrame) })
			end
		end
	end
	return e
end

local function headsOf(rig: Instance, clubLife: Instance, cfg: Config): { Head }
	local heads: { Head } = {}
	local folder = rig:FindFirstChild(R.Heads)
	if folder == nil then
		warn("ClubRigFixtures: the rig has no " .. R.Heads .. "; no heads move")
		return heads
	end
	for _, h in folder:GetChildren() do
		local e = headOf(h, #heads)
		if e ~= nil then
			table.insert(heads, e)
		end
	end
	table.sort(heads, function(p, q)
		return p.index < q.index
	end)
	local L = ClubRigNames.Life
	local floods = 0
	if not clubLife:GetAttribute(L.ConeEnabled) then
		floods = attr(clubLife, L.ConeFloods) or 0
	end
	for _ = 1, math.min(floods, #heads) do
		local e = table.remove(heads) :: Head
		if e.light ~= nil then
			e.light.Enabled = false
		end
		if e.core ~= nil and e.glowBeam ~= nil then
			e.core.Enabled, e.glowBeam.Enabled = false, false
		end
		if e.lens ~= nil then
			e.lens.Transparency = cfg.dim
		end
	end
	local mid = Vector3.zero
	for _, e in heads do
		mid += e.origin / #heads
	end
	for _, e in heads do
		e.around = ClubRigFixtures.around(Kit.Building, e.origin, mid)
		e.floorY = cfg.pitBox.Position.Y - cfg.pitSize.Y / 2 + cfg.beamClear
	end
	return heads
end

local function lampsOf(container: Instance?): { Lamp }
	local out: { Lamp } = {}
	if container ~= nil then
		for _, m in container:GetChildren() do
			local lens = partOf(m:FindFirstChild(R.Lens))
			if lens ~= nil then
				table.insert(out, {
					part = lens,
					light = lens:FindFirstChildWhichIsA("Light"),
					number = CoordVenueLamps.numberOf(m.Name),
				})
			end
		end
	end
	return out
end

local function lasersOf(rig: Instance): { LaserSystem.Unit }
	local lasers: { LaserSystem.Unit } = {}
	for _, l in lampsOf(rig:FindFirstChild(R.Lasers)) do
		local beams: { LaserSystem.Bound } = {}
		for _, c in l.part:GetChildren() do
			local target = if c:IsA("Beam") then c.Attachment1 else nil
			local k = if target ~= nil then target:GetAttribute(R.Index) else nil
			if c:IsA("Beam") and target ~= nil and type(k) == "number" then
				beams[k] = { beam = c, target = target }
			end
		end
		local origin = attachmentOf(l.part:FindFirstChild(R.Origin))
		table.insert(lasers, LaserSystem.unit(l.part, if origin ~= nil then origin.Position else Vector3.zero, beams))
	end
	return lasers
end

local function wallsOf(rig: Instance): { Wall }
	local walls: { Wall } = {}
	for _, name in { ClubRigNames.Rig.LedWall, ClubRigNames.Rig.LedFace } do
		local m = rig:FindFirstChild(name)
		if m ~= nil then
			local backing = m:FindFirstChild(R.LedBacking)
			local w: Wall = {
				key = name,
				cols = attr(m, R.Cols),
				rows = attr(m, R.Rows),
				panels = {},
				light = if backing ~= nil then backing:FindFirstChildWhichIsA("Light") else nil,
			}
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") and p:GetAttribute(R.Col) then
					table.insert(w.panels, { part = p, col = attr(p, R.Col), row = attr(p, R.Row) })
				end
			end
			table.insert(walls, w)
		end
	end
	return walls
end

local function linesOf(rig: Instance): ({ Line }, number)
	local lines: { Line }, lineCount = {}, 1
	local glass = rig:FindFirstChild(R.GlassLines)
	if glass ~= nil then
		for _, p in glass:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute(R.Order) then
				table.insert(lines, { part = p, order = attr(p, R.Order) })
				lineCount = math.max(lineCount, attr(p, R.Order))
			end
		end
	end
	return lines, lineCount
end

-- the parts named Glow under model, and (with lights) its lights
local function glowsOf(model: Instance?, lights: { Light }?): { BasePart }
	local out: { BasePart } = {}
	if model ~= nil then
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Name == R.Glow then
				table.insert(out, p)
			elseif lights ~= nil and p:IsA("Light") then
				table.insert(lights, p)
			end
		end
	end
	return out
end

-- the Wash model's haze and mist emitters, each haze filled at once; the tallest haze box
local function hazesOf(fx: Fixtures)
	local wash = fx.wash
	if wash == nil then
		return
	end
	for _, e in wash:GetDescendants() do
		if e:IsA("ParticleEmitter") and e.Name == R.Mist then
			table.insert(fx.mists, { e = e, rate = e.Rate, bright = e.Brightness, color = e.Color })
		end
		if e:IsA("ParticleEmitter") and e.Name == R.Haze then
			table.insert(fx.hazes, { e = e, rate = e.Rate, built = e.Rate })
			local box = e.Parent
			local band = fx.hazeBand
			if box ~= nil and box:IsA("BasePart") and not (band ~= nil and band.Size.Y >= box.Size.Y) then
				fx.hazeBand = box
			end
			e.Enabled = true
			e:Emit(math.round(e.Rate * e.Lifetime.Max))
		end
	end
end

local function parsOf(rig: Instance, script: Instance): { Par }
	local pars: { Par } = {}
	for _, m in (rig:FindFirstChild(R.Pars) or script):GetChildren() do
		local lens = partOf(m:FindFirstChild(R.Lens))
		if lens ~= nil then
			table.insert(pars, {
				lens = lens,
				light = spotOf(lens:FindFirstChildOfClass(ClubRigNames.Class.SpotLight)),
				number = CoordVenueLamps.numberOf(m.Name),
			})
		end
	end
	return pars
end

function ClubRigFixtures.find(rig: Instance, script: Instance, clubLife: Instance, cfg: Config): Fixtures
	local heads = headsOf(rig, clubLife, cfg)
	local strobes = lampsOf(rig:FindFirstChild(R.Strobes))
	local lasers = lasersOf(rig)
	local walls = wallsOf(rig)
	local lines, lineCount = linesOf(rig)
	local glows = glowsOf(rig:FindFirstChild(R.Halo), nil)
	local coronaLights: { Light } = {}
	local coronaGlows = glowsOf(rig:FindFirstChild(R.Corona), coronaLights)
	local fx: Fixtures = {
		heads = heads,
		strobes = strobes,
		lasers = lasers,
		laserAim = LaserAims.club(cfg),
		walls = walls,
		lines = lines,
		lineCount = lineCount,
		glows = glows,
		coronaGlows = coronaGlows,
		coronaLights = coronaLights,
		wash = rig:FindFirstChild(R.Wash),
		hazes = {},
		hazeBand = nil,
		mists = {},
		pars = {},
	}
	hazesOf(fx)
	fx.pars = parsOf(rig, script)
	return fx
end

return table.freeze(ClubRigFixtures)
