--!strict
-- ECLIPSE's fit-out (phase 5c1; split from Build/init): zone Lower.Eclipse, the DJ platform, the light rig and its
-- ClubRig script, the club's furniture, and the layouts its props read. Owned by the Build's owner (studio/build).
--   ZonesClub.zones: Common.Registry                its part of Build.ZONES; Build/init merges it
--   ZonesClub.CLUB_RIG_TUNING                       the ClubRig script's tuning attributes (Build.CLUB_RIG_TUNING)
--   ZonesClub.champagneWall(), loungeFloor()        the champagne wall's arguments and the sunken lounge's floor
--   ZonesClub.clubTeaLights(kind, t, i)             where a table's tea lights stand
-- The rig's script is the Build's template child (BuildNames.Templates.ClubRig), cloned from script.Parent.
-- ModuleScript at ServerStorage.DalbitBuild.Build.ZonesClub. Mirror of studio/build/Build/ZonesClub.luau in the project
-- folder.
local Kit = require("../Kit")
local BuildNames = require("../BuildNames")
local PlaceNames = require("../PlaceNames")
local Club = require("./Club")
local ClubLasers = require("./ClubLasers")
local Fitout = require("./Fitout")
local Furniture = require("./Furniture")
local OnFrame = require("./OnFrame")
local Common = require("./Common")
local Systems = require("./Systems")
local ZonesLowerBars = require("./ZonesLowerBars")

local Plan, D = Kit.Plan, Kit.Detail
local child, F, G, PLATE, rect, CLUB_SOUND, MULLION_IN, inMullions, zL, ALL_SIDES, CLUB_STOOL, CLUB_TOP, CLUB_LEDGE, CLUB_SEATING =
	Common.child,
	Common.F,
	Common.G,
	Common.PLATE,
	Common.rect,
	Common.CLUB_SOUND,
	Common.MULLION_IN,
	Common.inMullions,
	Common.zL,
	Common.ALL_SIDES,
	Common.CLUB_STOOL,
	Common.CLUB_TOP,
	Common.CLUB_LEDGE,
	Common.CLUB_SEATING
local vipLevels = Systems.vipLevels
local lowerBars, lowerBar, booth, vipTablePlaces =
	ZonesLowerBars.lowerBars, ZonesLowerBars.lowerBar, ZonesLowerBars.booth, ZonesLowerBars.vipTablePlaces

type Rect = Common.Rect

local Zones: Common.Registry = { Lower = {} }

-- ECLIPSE's VIP booths (A11): black frames, ClubLeather cushions with welts, tufted back pads, brass-inlaid
-- cap rails, lit toe recesses, the A7 table on a turned pedestal
local CLUB_BOOTH = {
	frame = F.ClubFurniture,
	back = F.ClubFurniture,
	cushion = F.ClubSeat,
	table = F.ClubFurniture,
	pad = F.ClubSeat,
	tuft = F.ClubPiping,
	rail = { finish = F.ClubFurniture, inlay = F.ClubTrim },
	plinth = { line = F.ClubLine, light = "Led" },
	welt = F.ClubPiping,
	top = CLUB_TOP,
	trim = F.ClubTrim,
}

-- The club DJ's plinth top, and the console's rect and top on the plinth.
local function clubConsole()
	local zP = zL + Plan.DJ_PLINTH
	return zP, rect(Plan.DJ_CLUB), zP + Plan.COUNTER_Z
end

-- A model built by a Club constructor, parented into `parent` and yielded on, as Kit.chunk's flush does.
local function flushModel(m: Instance, parent: Instance): Instance
	m.Parent = parent
	task.wait()
	return m
end

-- The part of the VIP ledge (world box lo..hi, its top at lo.Y) a moving head whose tilt axis is at `origin`
-- can light within `range` (its Range times HEAD_VIP_REACH): the ledge's top within the head's reach (the
-- horizontal radius sqrt(range^2 - height^2) round the point under it), as an axis-aligned box. Of the two boxes that keep the
-- ledge's whole extent along one axis (clipped to the reach) and limit the other until the far corners are in
-- reach, the larger. Asserts that the reach meets the ledge. Returns the box's corners lo, hi (world).
local function vipReach(origin: Vector3, lo: Vector3, hi: Vector3, range: number): (Vector3, Vector3)
	local up = origin.Y - lo.Y
	assert(range > up, "Build: a VIP head's Range does not reach down to the VIP ledge")
	local r = math.sqrt(range * range - up * up)
	local c = Vector2.new(origin.X, origin.Z)
	local nearest = Vector2.new(math.clamp(c.X, lo.X, hi.X), math.clamp(c.Y, lo.Z, hi.Z))
	assert((nearest - c).Magnitude < r, "Build: a VIP head's reach misses the VIP ledge")
	-- the corners and the origin by axis name, so the two axes' turns read one table
	local at: { [string]: number } = { X = origin.X, Z = origin.Z }
	local lower: { [string]: number } = { X = lo.X, Z = lo.Z }
	local upper: { [string]: number } = { X = hi.X, Z = hi.Z }
	local best: { Vector3 }?, bestArea: number? = nil, nil
	for _, axes in { { "X", "Z" }, { "Z", "X" } } do
		local k, o = axes[1], axes[2]
		local k0, k1 = math.max(lower[k], at[k] - r), math.min(upper[k], at[k] + r)
		local far = math.max(math.abs(k0 - at[k]), math.abs(k1 - at[k]))
		local reach = math.sqrt(math.max(r * r - far * far, 0))
		local o0, o1 = math.max(lower[o], at[o] - reach), math.min(upper[o], at[o] + reach)
		local area = (k1 - k0) * (o1 - o0)
		if k1 > k0 and o1 > o0 and not (bestArea and bestArea >= area) then
			local b0, b1 = { Y = lo.Y }, { Y = hi.Y }
			b0[k], b1[k], b0[o], b1[o] = k0, k1, o0, o1
			best, bestArea = { Vector3.new(b0.X, b0.Y, b0.Z), Vector3.new(b1.X, b1.Y, b1.Z) }, area
		end
	end
	assert(best, "Build: no box of the VIP ledge lies within a VIP head's reach")
	return best[1], best[2]
end

-- ECLIPSE's light rig and club detail (phase 5c1, Club): the flush door's HWA face (LED frame,
-- violet leak, plaque) in DoorFace; the pit's lit nosings; the VIP ceiling speaker pair aimed at the
-- ledge's middle at ear height and the service bar's wall speaker (its lowest point at CLUB_RIG_MIN_Z)
-- aimed at the bar's front; the haze machines on the DJ platform, aimed at the pit centre. Then the Rig
-- model (streamed whole): the halo (Plan.HALO_OUTER and HALO_INNER, its underside at HALO_Z) with the moving
-- heads and strobes on its rings, the corona (Plan.CORONA) flush under the ceiling round it with its lights
-- (Plan.CORONA_LIGHTS), the colour wash's haze over the pit (item 17: Wash, its band HAZE_WASH_LO to _HI), the
-- line arrays on their cables aimed at the pit centre, the LED wall behind the DJ and
-- the console's LED face, the lasers (built dark: the laser engine's on their mounts once its sets are live, else
-- the two on the DJ stacks fanned toward the pit centre), the north
-- glass's LED lines, and the ClubRig motion script (driven by the club's set, so Systems.Sound comes first;
-- breathing the halo's glow with the set's swell and the corona's with the halo's; firing the lasers on bursts;
-- sweeping the VIP ledge with the heads marked Vip; reaching the door's leak through the ObjectValue Door and the VIP
-- dance inlay through VipDance).
-- The club's haze (item 17) into m, each box a Club.hazeBox. The colour wash (Haze, ClubRig drives it): a column
-- over the pit dn, half a puff in from its rim, from HAZE_WASH_LO to HAZE_WASH_HI, at HAZE_WASH_DENSITY and
-- HAZE_WASH_T; round it HAZE_RINGS rings HAZE_SIZE wide (each four boxes: north and south across, west and east
-- between), from half a puff over the club's floor, each HAZE_RING_FALL as dense and as opaque as the one inside, so
-- the haze thins past the rim with no edge. The white mist (Mist, steady): the rest of the club's plan, club, half a
-- puff in from its walls and glass, outside the pit and the vestibule, at HAZE_MIST_DENSITY and HAZE_MIST_T in
-- LightColorLed at HAZE_MIST_BRIGHTNESS. Every box's rate is its density times its plan area.
local function washHaze(m: Instance, dn: Rect, club: Rect)
	local h = D.HAZE_SIZE / 2
	local zFloor, zTop = Plan.Z_LOWER + h, D.HAZE_WASH_HI
	local function area(r: Rect): number
		return (r[3] - r[1]) * (r[4] - r[2])
	end
	local function wash(r: Rect, z0: number, k: number)
		local f = D.HAZE_RING_FALL ^ k
		Club.hazeBox(
			m,
			"Haze",
			r,
			z0,
			zTop,
			D.HAZE_WASH_DENSITY * f * area(r),
			1 - (1 - D.HAZE_WASH_T) * f,
			Kit.LightColorUv,
			D.HAZE_WASH_BRIGHTNESS,
			false
		)
	end
	wash({ dn[1] + h, dn[2] + h, dn[3] - h, dn[4] - h }, D.HAZE_WASH_LO, 0)
	for k = 1, D.HAZE_RINGS do
		local i, o = D.HAZE_SIZE * (k - 1), D.HAZE_SIZE * k
		local a = { dn[1] - i, dn[2] - i, dn[3] + i, dn[4] + i }
		local b = { dn[1] - o, dn[2] - o, dn[3] + o, dn[4] + o }
		for _, r in
			{
				{ b[1], a[4], b[3], b[4] },
				{ b[1], b[2], b[3], a[2] },
				{ b[1], a[2], a[1], a[4] },
				{ a[3], a[2], b[3], a[4] },
			}
		do
			wash(r, zFloor, k)
		end
	end
	local c = { club[1] + h, club[2] + h, club[3] - h, club[4] - h }
	local v = Plan.VESTIBULE
	local vx = v[3] + h
	for _, r in
		{
			{ c[1], c[2], c[3], dn[2] },
			{ c[1], dn[4], c[3], c[4] },
			{ dn[3], dn[2], c[3], dn[4] },
			{ vx, dn[2], dn[1], dn[4] },
			{ c[1], dn[2], vx, v[2] - h },
			{ c[1], v[4] + h, vx, dn[4] },
		}
	do
		Club.hazeBox(
			m,
			"Mist",
			r,
			zFloor,
			zTop,
			D.HAZE_MIST_DENSITY * area(r),
			D.HAZE_MIST_T,
			Kit.LightColorLed,
			D.HAZE_MIST_BRIGHTNESS,
			true
		)
	end
end

-- The ClubRig script's tuning attributes (Build.ClubRig and RaveRig read them): placeless values only, so the Build's
-- last step leaves them as they are (Build/OnFrame.luau); a world point, CFrame, direction or height the rig needs
-- goes on the script under its own BuildNames.Rig name and in OnFrame.CARRY.
local CLUB_RIG_TUNING = table.freeze({
	PanSpeed = D.HEAD_PAN_SPEED,
	TiltSpeed = D.HEAD_TILT_SPEED,
	SpeedMin = D.HEAD_SPEED_MIN,
	TiltMax = D.HEAD_TILT_MAX,
	ScanPeriod = D.HEAD_SCAN_PERIOD,
	ScanRatio = D.HEAD_SCAN_RATIO,
	SpreadMin = D.HEAD_SPREAD_MIN,
	VipPeriod = D.HEAD_VIP_PERIOD,
	HeadMin = D.HEAD_MIN,
	HeadFlash = D.HEAD_FLASH,
	HeadBrightness = Kit.Light.ClubHead.Brightness,
	White = Kit.LightColorLed,
	LensWhite = F.ClubLens[2],
	WashA = Kit.LightColorUv,
	WashB = Kit.LightColorBlue,
	LensA = F.ClubUv[2],
	LensB = F.ClubBlue[2],
	WashAngle = D.WASH_ANGLE,
	WashRange = D.WASH_RANGE,
	WashLevel = D.WASH_LEVEL,
	WashLens = D.WASH_LENS,
	BurstAngle = Kit.Light.ClubHead.Angle,
	CoreTurn = D.WASH_CORE_TURN,
	CoreSharp = D.WASH_CORE_SHARP,
	PhraseMin = D.WASH_PHRASE_MIN * D.WASH_BAR,
	PhraseMax = D.WASH_PHRASE_MAX * D.WASH_BAR,
	WashFade = D.WASH_FADE_BARS * D.WASH_BAR,
	BeamT = D.BEAM_T,
	BeamGlowT = D.BEAM_GLOW_T,
	BeamGlowW = D.BEAM_GLOW_W,
	BeamClear = D.BEAM_HEAD_CLEAR,
	LensR = D.HEAD_LENS_R,
	HazeBrightness = D.HAZE_WASH_BRIGHTNESS,
	BeamCoreW = D.BEAM_CORE_W,
	HazeBurst = D.HAZE_WASH_BURST,
	BeamSoft = D.HEAD_BEAM_SOFT,
	BeamSwell = D.HEAD_BEAM_SWELL,
	BeamEase = D.HEAD_BEAM_EASE,
	ParBrightness = Kit.Light.ClubPar.Brightness,
	BeamCapLength = D.BEAM_CAP_LEN,
	BeamFadeSteps = D.BEAM_FADE_STEPS,
	FlashOn = D.FLASH_ON,
	StrobeBrightness = Kit.Light.ClubStrobe.Brightness,
	LevelSmooth = D.LEVEL_SMOOTH,
	PeakFall = D.CLUB_PEAK_FALL,
	Quiet = D.CLUB_QUIET,
	DropFast = D.DROP_FAST,
	DropSlow = D.DROP_SLOW,
	DropRatio = D.DROP_RATIO,
	DropTime = D.DROP_TIME,
	DropCooldown = D.DROP_COOLDOWN,
	Dim = D.LED_DIM,
	LedMode = D.LED_MODE,
	LedWave = D.LED_WAVE,
	LedBrightness = Kit.Light.ClubLedWall.Brightness,
	LaserFan = D.LASER_FAN,
	LaserTilt = D.LASER_TILT,
	LaserTiltPeriod = D.LASER_TILT_PERIOD,
	LaserRise = D.LASER_RISE,
	LaserMax = D.LASER_MAX_REACH,
	LaserSweep = D.LASER_SWEEP,
	LaserPeriod = D.LASER_PERIOD,
	GlassChase = D.GLASS_LINE_CHASE,
	MotionSmooth = D.MOTION_SMOOTH,
	LedSmooth = D.LED_SMOOTH,
	HeadEase = D.HEAD_EASE,
	ClockResync = D.CLOCK_RESYNC,
	LedBase = D.LED_BASE,
	LedKnee = D.LED_KNEE,
	LedPeak = D.LED_PEAK,
	HeadRange = Kit.Light.ClubHead.Range,
	LeakBrightness = Kit.Light.ClubDoorLeak.Brightness,
	GlowMin = D.HALO_GLOW_MIN,
	LevelLo = D.HALO_LEVEL_LO,
	LevelHi = D.HALO_LEVEL_HI,
	SwellTau = D.HALO_SWELL_TAU,
	CoronaGlow = D.CORONA_GLOW,
	CoronaBrightness = Kit.Light.Corona.Brightness,
	LaserFade = D.LASER_FADE,
	LaserT = D.LASER_T,
	BurstRatio = D.CLUB_BURST_RATIO,
	BurstSwell = D.CLUB_BURST_SWELL,
	BurstHold = D.CLUB_BURST_HOLD,
	BurstCool = D.CLUB_BURST_COOL,
})

local function clubRig(f)
	local zC = Plan.Z_LOWER_CEIL
	local dn = Plan.DANCE
	local pitX, pitY = (dn[1] + dn[3]) / 2, (dn[2] + dn[4]) / 2
	local zVip = vipLevels()
	local zP, console, zConsole = clubConsole()
	-- the club's walls and glass in plan: the lasers' beams end on them at rest
	local clubBox =
		{ Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y + Plan.PARTITION_T, PLATE - MULLION_IN, PLATE - MULLION_IN }
	local cd = Plan.CLUB_DOOR
	local m, flush = Kit.chunk("DoorFace")
	local leak = Club.doorFace(m, "y", Plan.INT_X, -1, cd[1], cd[2], zL, zL + Plan.DOOR_H, Plan.CLUB_DOOR_PLAQUE)
	flush(f)
	m, flush = Kit.chunk("PitNosings")
	Club.pitNosings(m, dn, Plan.DANCE_STEP, zL, zL - Plan.PIT_DEPTH / 2, Plan.PIT_RAILS, D.FINISH_T)
	-- the nosings are locked with the steps they edge
	Kit.structural(m)
	flush(f)
	m, flush = Kit.chunk("Speakers")
	local v = Plan.VIP_LEDGE
	local vipAim = { (v[1] + v[3]) / 2, (v[2] + v[4]) / 2, zVip + D.SOUND_Z }
	for i, q in Plan.CLUB_VIP_SPEAKERS do
		Club.ceilingSpeaker("VipSpeaker_" .. i, q[1], q[2], zC, vipAim).Parent = m
	end
	local bs, sb = Plan.CLUB_BAR_SPEAKER, Plan.SERVICE_BAR
	Club.wallSpeaker("BarSpeaker", bs[1], bs[2], Plan.CLUB_RIG_MIN_Z, { sb[3], bs[2], zL + D.SOUND_Z }).Parent = m
	local ws, wa = Plan.CLUB_SW_SPEAKER, Plan.CLUB_SW_SOUND
	Club.wallSpeaker("SwSpeaker", ws[1], ws[2], Plan.CLUB_RIG_MIN_Z, { wa[1], wa[2], zL + D.SOUND_Z }).Parent = m
	local cs, ca = Plan.CLUB_SW_CORNER_SPEAKER, Plan.CLUB_SW_CORNER_SOUND
	Club.wallSpeaker("SwCornerSpeaker", cs[1], cs[2], Plan.CLUB_RIG_MIN_Z, { ca[1], ca[2], zL + D.SOUND_Z }).Parent = m
	flush(f)
	m, flush = Kit.chunk("Haze")
	-- on the club floor in front of the south speakers (the DJs' way into the booth is the gap beside it), then on
	-- the platform beside the console's north end, each aimed at the pit
	local hazes = {}
	for _, q in Plan.CLUB_HAZE_FLOOR do
		table.insert(hazes, { q[1], q[2], zL })
	end
	for _, q in Plan.CLUB_HAZE do
		table.insert(hazes, { q[1], q[2], zP })
	end
	for i, q in hazes do
		Club.hazeMachine("Haze_" .. i, q[1], q[2], q[3], Club.toward(q[1], q[2], pitX, pitY), true).Parent = m
	end
	flush(f)
	-- the rig, streamed to a client whole (StreamingEnabled is on), so its script starts with every piece
	local rig, flushRig = Kit.chunk("Rig")
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local RN = BuildNames.Rig
	rig:SetAttribute(RN.Cue, RN.CueDefault)
	-- the rig's show venue and tag (docs/detail-notes/show-control/venues.md section 2): ECLIPSE's
	rig:SetAttribute(RN.Venue, Kit.ShowVenues.eclipse.Id)
	rig:AddTag(RN.Tag)
	flushRig(f)
	local rings = {
		{
			oval = Plan.HALO_OUTER,
			heads = Plan.HALO_OUTER_HEADS,
			strobes = Plan.HALO_OUTER_STROBES,
			cables = Plan.HALO_OUTER_CABLES,
			pars = Plan.WASH_PARS,
			floods = D.HALO_FLOODS,
		},
		{
			oval = Plan.HALO_INNER,
			heads = Plan.HALO_INNER_HEADS,
			strobes = Plan.HALO_INNER_STROBES,
			cables = Plan.HALO_INNER_CABLES,
		},
	}
	Club.halo(rig, rings, D.HALO_Z, zC)
	Club.corona(rig, Plan.CORONA, Plan.CORONA_LIGHTS, zC)
	m, flush = Kit.chunk("Wash")
	washHaze(m, dn, clubBox)
	flush(rig)
	for i, q in Plan.CLUB_ARRAYS do
		flushModel(Club.lineArray("Array_" .. i, q[1], q[2], D.HALO_Z, zC, pitX, pitY), rig)
	end
	-- the LED wall: CLUB_LED_WALL_T deep against the east glass, its glass side MULLION_D/2 in from the
	-- glass line, from the DJ plinth to the speaker stacks' top
	local lw = Plan.CLUB_LED_WALL
	m, flush = Kit.chunk("LedWall")
	Club.ledWall(
		m,
		"y",
		lw[2],
		lw[4],
		lw[3] - D.MULLION_D / 2,
		-1,
		zP,
		zP + Plan.SPEAKER_H,
		D.LED_PANEL,
		"ClubLedWall",
		Plan.CLUB_LED_WALL_T - 2 * D.CLUB_LINE
	)
	flush(rig)
	-- the console's LED face on its pit side, under its LED strip and over its kick
	m, flush = Kit.chunk("LedFace")
	Club.ledWall(
		m,
		"y",
		console[2] + D.KICK_D,
		console[4] - D.KICK_D,
		console[1],
		-1,
		zP + D.KICK_H,
		zConsole - D.GLOW_W - D.LED_GAP,
		D.LED_FACE_PANEL
	)
	flush(rig)
	-- the lasers: the laser engine's twelve on their mounts (Build/ClubLasers) once Kit's Booth and Walls sets are both
	-- live (the rule LaserVenueInput.eclipseLive reads), else today's two on the stacks for ClubRig's sweep
	local laserSets, laserSet = Kit.ShowVenues.eclipse.Rig.Sets, Kit.LaserRigNames.Set
	if laserSets[laserSet.Booth].Live and laserSets[laserSet.Walls].Live then
		m, flush = Kit.chunk(RN.EngineLasers)
		ClubLasers.eclipse(m, zP + Plan.SPEAKER_H, zC)
	else
		m, flush = Kit.chunk(RN.Lasers)
		for i, q in Plan.CLUB_LASERS do
			Club.laser(
				"Laser_" .. i,
				q[1],
				q[2],
				zP + Plan.SPEAKER_H,
				Club.toward(q[1], q[2], pitX, pitY),
				clubBox,
				D.LASER_MIN_Z,
				zC
			).Parent =
				m
		end
	end
	flush(rig)
	-- the north glass's mullions and sill along ECLIPSE, from its west wall to the east glass's sill
	m, flush = Kit.chunk("GlassLines")
	Club.glassLines(m, "x", PLATE - G, -1, Plan.INT_X + Plan.INT_WALL, PLATE - MULLION_IN, G, Plan.FIN_STEP, zL, zC)
	flush(rig)
	local motion = script.Parent[BuildNames.Templates.ClubRig]:Clone()
	local inner = { dn[1] + Plan.DANCE_STEP, dn[2] + Plan.DANCE_STEP, dn[3] - Plan.DANCE_STEP, dn[4] - Plan.DANCE_STEP }
	local function box(r, z)
		local a, b = Kit.world(r[1], r[2], z), Kit.world(r[3], r[4], z)
		return a:Min(b), a:Max(b)
	end
	local pitMin, pitMax = box(inner, zL - Plan.PIT_DEPTH)
	local vipMin, vipMax = box(v, zVip)
	-- the VIP sweep: the HEAD_VIP_HEADS heads nearest the VIP ledge's middle in plan (ties to the lower angle),
	-- numbered as Club.halo numbers them (on through the rings in order), each sweeping the part of the ledge it
	-- can light (vipReach), written on the head as its box (OnFrame.box): VipBox and VipSize
	local vipMid = Vector2.new((v[1] + v[3]) / 2, (v[2] + v[4]) / 2)
	local near = {}
	for _, ring in rings do
		for _, deg in ring.heads do
			local x, y = Club.oval(ring.oval, math.rad(deg))
			table.insert(near, { n = #near + 1, deg = deg, d = (Vector2.new(x, y) - vipMid).Magnitude })
		end
	end
	table.sort(near, function(p, q)
		if p.d ~= q.d then
			return p.d < q.d
		end
		return p.deg < q.deg
	end)
	for k = 1, D.HEAD_VIP_HEADS do
		local head = rig.Heads["Head_" .. near[k].n]
		local lo, hi = vipReach(
			head.Pan.Tilt:GetAttribute(BuildNames.Motion.Pivot).Position,
			vipMin,
			vipMax,
			Kit.Light.ClubHead.Range * D.HEAD_VIP_REACH
		)
		local vipBox, vipSize = OnFrame.box(lo, hi)
		head:SetAttribute(BuildNames.Rig.VipBox, vipBox)
		head:SetAttribute(BuildNames.Rig.VipSize, vipSize)
	end
	for k, val in CLUB_RIG_TUNING do
		motion:SetAttribute(k, val)
	end
	local R = BuildNames.Rig
	motion:SetAttribute(R.LaserMinY, Kit.world(0, 0, D.LASER_MIN_Z).Y)
	local pitBox, pitSize = OnFrame.box(pitMin, pitMax)
	motion:SetAttribute(R.PitBox, pitBox)
	motion:SetAttribute(R.PitSize, pitSize)
	-- VipDance: the VIP dance inlay Systems.Lower built in this zone's system folder (none in a zone built alone);
	-- DjLight: the DJ front light on the console (RaveRig drives it)
	local platform = f:FindFirstChild(BuildNames.Pieces.DjPlatform)
	local consoleBody = if platform ~= nil then platform:FindFirstChild(BuildNames.Pieces.Console) else nil
	local sound = child(
		child(assert(f.Parent, "clubRig: a zone outside its system").Parent, BuildNames.Sound.Folder),
		PlaceNames.SoundPrefix .. CLUB_SOUND[1]
	)
	local refs: { [string]: Instance? } = {
		[R.Music] = child(sound, CLUB_SOUND[2]),
		[R.Door] = leak,
		[R.VipDance] = f.Parent:FindFirstChild(BuildNames.Pieces.VipDance),
		[R.DjLight] = if consoleBody ~= nil then consoleBody:FindFirstChild(BuildNames.Pieces.DjFront) else nil,
	}
	for k, val in refs do
		local ref = Instance.new("ObjectValue")
		ref.Name = k
		ref.Value = val
		ref.Parent = motion
	end
	motion.Enabled = true
	motion.Parent = rig
end

-- The VIP champagne wall's arguments for Club.bottleWall and Club.bottleWallSpots: on the partition's
-- ECLIPSE face over VIP_CHAMPAGNE_WALL, from BACKLIT_GAP over the booths' cap rails.
local function champagneWall()
	local c = Plan.PARTITION_Y + Plan.PARTITION_T
	local w = Plan.VIP_CHAMPAGNE_WALL
	return "x", w[1], w[2], c, 1, vipLevels() + D.BOOTH_BACK_H + D.CAP_RAIL_T + D.BACKLIT_GAP, D.CHAMPAGNE_ROWS
end

-- The sunken lounge's floor.
local function loungeFloor()
	return zL - Plan.CLUB_LOUNGE_DROP
end

-- Where each ECLIPSE table's tea lights stand, for the TeaLights props and the table pucks beside them (one owner,
-- so the two can't drift apart): kind "cocktail" (t a CLUB_BANQUETTE_TABLES entry: one at its centre), "coffee" (t
-- a CLUB_SOFA_GROUPS entry: two along it, half its half-length out from its centre) or "rail" (t a VIP_RAIL_TABLE
-- entry, i its index: one at each stool, on the table's middle line). Returns a list of plan {x, y}.
local function clubTeaLights(kind: string, t: { number }, i: number?): { { number } }
	if kind == "cocktail" then
		return { { t[1], t[2] } }
	elseif kind == "coffee" then
		local h = Plan.CLUB_COFFEE_HALF[1] / 2
		return { { t[1] - h, t[2] }, { t[1] + h, t[2] } }
	end
	local out: { { number } } = {}
	for _, x in Plan.VIP_RAIL_STOOLS[assert(i, "clubTeaLights: a rail table without its index")] do
		table.insert(out, { x, (t[2] + t[4]) / 2 })
	end
	return out
end

-- A sofa's ends along it (Fitout.loungeBanquette's lo and hi): the one facing the city across a U's foot
-- runs under the side sofas' ends, a corner CLUB_SOFA_D long at each end; a side sofa's open (north) end
-- is an arm.
local function sofaEnds(s)
	if s[5] == Plan.FACE_N then
		return Plan.CLUB_SOFA_D, Plan.CLUB_SOFA_D
	end
	return nil, "arm"
end

-- ECLIPSE's furniture and dressing (phase 5c1; the furniture families of Furniture and Fitout): the
-- coat check (rail, hangers, coats) and the security podium in the vestibule, the photo wall; leaning
-- ledges on the pit's west and north rail runs (on posts) and on the wall lines (on brackets), drink-ledge
-- rings round C2 and C3; high-tops with counter stools and standing tops; the lounge banquettes along the
-- glass and in the west alcove (toe-lit, shelved, tufted) with cocktail tables; the sunken lounge's sofas
-- round lit coffee tables, its step's lit nosings and the mirror panels in its north bays; the VIP rail
-- tables with bar stools, the host stand, the restroom door and the champagne wall; the acoustic panels. Every
-- table carries its pucks (item 15, Club.tablePuck) in its own chunk: one at a high-top's or standing top's centre,
-- one beside each tea light (clubTeaLights) on the low tables and the VIP rail tables, away from the guests.
local function clubFurniture(f)
	local zVip = vipLevels()
	local zTop = zL + Plan.COUNTER_Z
	-- the vestibule
	local vs = Plan.VESTIBULE
	local m, flush = Kit.chunk("CoatCheck")
	Club.coatCheck(m, rect(Plan.COAT_CHECK), "S", zL, vs[4] - Plan.VESTIBULE_WALL, {
		body = F.ClubFurniture,
		top = F.ClubTop,
		trim = F.ClubTrim,
		coats = F.Coats,
	})
	flush(f)
	local LECTERN = { body = F.ClubFurniture, top = F.ClubTop, trim = F.ClubTrim, screen = F.ClubLens }
	m, flush = Kit.chunk("SecurityPodium")
	Club.lectern(m, rect(Plan.SECURITY_PODIUM), "W", zL, LECTERN)
	flush(f)
	m, flush = Kit.chunk("PhotoWall")
	local pw = Plan.PHOTO_WALL
	local paxis, pout = Club.faceAxis(pw[3])
	Club.photoWall(
		m,
		paxis,
		pw[1],
		pw[2],
		vs[2] + Plan.VESTIBULE_WALL,
		pout,
		zL,
		zL + Plan.DOOR_H,
		{ panel = F.ClubPlaque, halo = F.ClubLine, mark = F.ClubTrim, markInner = F.ClubFurniture },
		"ClubPhoto"
	)
	flush(f)
	-- leaning ledges and the column rings
	for i, s in Plan.PIT_LEDGES do
		m, flush = Kit.chunk("PitLedge_" .. i)
		local face = s[1] == s[3] and Plan.FACE_W or Plan.FACE_N
		Fitout.ledge(m, s[1], s[2], s[3], s[4], face, zL, CLUB_LEDGE, { posts = true, setDown = true })
		flush(f)
	end
	for i, s in Plan.CLUB_WALL_LEDGES do
		m, flush = Kit.chunk("WallLedge_" .. i)
		Fitout.ledge(m, s[1], s[2], s[3], s[4], s[5], zL, CLUB_LEDGE, { setDown = true })
		flush(f)
	end
	for _, c in Plan.CLUB_COL_RINGS do
		m, flush = Kit.chunk("ColumnRing_" .. c[1] .. "_" .. c[2])
		Fitout.ledgeRing(m, c[1], c[2], Plan.COL_R, Plan.CLUB_COL_RING_R, zL, CLUB_LEDGE, { setDown = true })
		flush(f)
	end
	-- high-tops with their stools, and the standing tops
	local hightop =
		{ field = F.ClubTop, border = F.ClubFurniture, inlay = F.ClubTrim, frame = F.ClubFurniture, trim = F.ClubTrim }
	local stool = { kind = "counter", finishes = CLUB_STOOL, zSeat = zL + Plan.BAR_SEAT_Z }
	for i, t in Plan.CLUB_HIGHTOPS do
		m, flush = Kit.chunk("HighTop_" .. i)
		Furniture.highTop(
			m,
			"HighTop",
			t[1],
			t[2],
			Plan.CLUB_HIGHTOP_R,
			zL,
			zTop,
			hightop,
			{ stools = Plan.CLUB_HIGHTOP_STOOLS[i], stool = stool }
		)
		Club.tablePuck(m, t[1], t[2], zTop, { "TablePuck" })
		flush(f)
	end
	for i, t in Plan.CLUB_STANDING_TOPS do
		m, flush = Kit.chunk("StandingTop_" .. i)
		Furniture.highTop(m, "StandingTop", t[1], t[2], Plan.CLUB_HIGHTOP_R, zL, zTop, hightop)
		Club.tablePuck(m, t[1], t[2], zTop, { "TablePuck" })
		flush(f)
	end
	-- the lounge banquettes (their glass-side backs inside the mullions) and their cocktail tables
	local zLow = zL + Plan.LOUNGE_TABLE_H
	local cocktail = {
		top = CLUB_TOP,
		collar = F.ClubTrim,
		spider = F.ClubFurniture,
		base = { r = Plan.CLUB_COCKTAIL_R / 2, trim = F.ClubTrim },
	}
	for i, b in Plan.CLUB_BANQUETTES do
		m, flush = Kit.chunk("Banquette_" .. i)
		Fitout.loungeBanquette(
			m,
			inMullions({ b[1], b[2], b[3], b[4] }),
			b[5],
			zL,
			Plan.CLUB_BANQUETTE_SEATS[i],
			CLUB_SEATING,
			{
				backD = Plan.CLUB_BANQUETTE_BACK,
				tuft = true,
				shelf = true,
				toe = { line = F.ClubLine, light = "Led" },
			}
		)
		for _, t in Plan.CLUB_BANQUETTE_TABLES[i] do
			Fitout.roundTable(
				m,
				t[1],
				t[2],
				Plan.CLUB_COCKTAIL_R,
				zL,
				zLow,
				D.LOUNGE_TOP_T,
				F.ClubFurniture,
				nil,
				cocktail
			)
			for _, q in clubTeaLights("cocktail", t) do
				local x, y = Club.puckBeside(q[1], q[2], b[5])
				Club.tablePuck(m, x, y, zLow, { "TablePuckLow", "TablePuckUp" })
			end
		end
		flush(f)
	end
	-- the sunken lounge: sofas round lit coffee tables, the step's nosings, mirrors in the north bays
	local zLg = loungeFloor()
	local covers = {}
	for i, s in Plan.CLUB_SOFAS do
		m, flush = Kit.chunk("Sofa_" .. i)
		local lo, hi = sofaEnds(s)
		Fitout.loungeBanquette(m, { s[1], s[2], s[3], s[4] }, s[5], zLg, Plan.CLUB_SOFA_SEATS[i], CLUB_SEATING, {
			backD = Plan.CLUB_SOFA_D - Plan.CLUB_BANQUETTE_SEAT,
			tuft = true,
			throws = true,
			lo = lo,
			hi = hi,
		})
		table.insert(covers, { s[1], s[2], s[3], s[4] })
		flush(f)
	end
	local ch = Plan.CLUB_COFFEE_HALF
	for i, g in Plan.CLUB_SOFA_GROUPS do
		m, flush = Kit.chunk("CoffeeTable_" .. i)
		Fitout.loungeTable(
			m,
			{ g[1] - ch[1], g[2] - ch[2], g[1] + ch[1], g[2] + ch[2] },
			zLg,
			zLg + Plan.LOUNGE_TABLE_H,
			F.ClubFurniture,
			{ top = CLUB_TOP, glow = { line = F.ClubLine, light = "Led" }, trim = F.ClubTrim }
		)
		-- toward the U's open north side (its foot sofa faces north)
		for _, q in clubTeaLights("coffee", g) do
			local x, y = Club.puckBeside(q[1], q[2], Plan.FACE_N)
			Club.tablePuck(m, x, y, zLg + Plan.LOUNGE_TABLE_H, { "TablePuckLow", "TablePuckUp" })
		end
		flush(f)
	end
	m, flush = Kit.chunk("LoungeNosings")
	Club.rimLines(m, Plan.CLUB_LOUNGE, zL, { "S", "W", "E" }, covers)
	-- the nosings are locked with the steps they edge
	Kit.structural(m)
	flush(f)
	m, flush = Kit.chunk("Mirrors")
	local lg = Plan.CLUB_LOUNGE
	Club.mirrorPanels(
		m,
		"x",
		PLATE - G,
		-1,
		lg[1],
		lg[3],
		G,
		Plan.FIN_STEP,
		zL,
		Plan.Z_LOWER_CEIL,
		D.MIRROR_EVERY,
		F.ClubMirror
	)
	flush(f)
	-- the VIP ledge: rail tables with their stools facing the pit, the host stand, the restroom door, the
	-- champagne wall over the booths
	for i, t in Plan.VIP_RAIL_TABLE do
		m, flush = Kit.chunk("VipRailTable_" .. i)
		Fitout.counterTable(
			m,
			rect(t),
			zVip,
			zVip + Plan.COUNTER_Z,
			{ top = CLUB_TOP, frame = F.ClubFurniture, trim = F.ClubTrim },
			{ foot = "S" }
		)
		for j, x in Plan.VIP_RAIL_STOOLS[i] do
			Furniture.stool(
				m,
				"Stool_" .. j,
				x,
				Plan.VIP_RAIL_STOOL_Y,
				Plan.FACE_N,
				zVip,
				zVip + Plan.BAR_SEAT_Z,
				"bar",
				CLUB_STOOL
			)
		end
		-- toward the rail (the stools face north)
		for _, q in clubTeaLights("rail", t, i) do
			local x, y = Club.puckBeside(q[1], q[2], Plan.FACE_N)
			Club.tablePuck(m, x, y, zVip + Plan.COUNTER_Z, { "TablePuck" })
		end
		flush(f)
	end
	m, flush = Kit.chunk("VipHostStand")
	Club.lectern(m, rect(Plan.VIP_HOST_STAND), "S", zVip, LECTERN, { lamp = true })
	flush(f)
	m, flush = Kit.chunk("VipRestroomDoor")
	local rd = Plan.VIP_RESTROOM_DOOR
	Club.decorDoor(
		m,
		"x",
		rd[1],
		rd[2],
		Plan.PARTITION_Y + Plan.PARTITION_T,
		1,
		zVip,
		zVip + Plan.DOOR_H,
		{ casing = F.ClubFurniture, leaf = F.ClubDoor, trim = F.ClubTrim },
		"VIP"
	)
	-- a door that never opens is cladding on the partition: structure, locked
	Kit.structural(m)
	flush(f)
	m, flush = Kit.chunk("ChampagneWall")
	local ax, a0, a1, c, out, z0, rows = champagneWall()
	Club.bottleWall(m, ax, a0, a1, c, out, z0, rows, { frame = F.ClubFurniture, glow = F.ClubLine }, "BackBarLed")
	flush(f)
	-- acoustic panels on the wall faces, from above the ledges, banquettes and booth backs to ACOUSTIC_TOP
	m, flush = Kit.chunk("AcousticPanels")
	for _, r in Plan.CLUB_ACOUSTIC_RUNS do
		local axis, o = Club.faceAxis(r[5])
		local along = axis == "x" and { r[1], r[3] } or { r[2], r[4] }
		Club.acousticPanels(
			m,
			axis,
			along[1],
			along[2],
			axis == "x" and r[2] or r[1],
			o,
			zL + D.BOOTH_BACK_H,
			zL + D.ACOUSTIC_TOP,
			F.ClubAcoustic
		)
	end
	flush(f)
end

-- ECLIPSE (F14-F16): the DJ's black plinth, console (white strip on its pit face), speaker stacks and booth
-- monitors; the two black VIP booths on the ledge; a white strip on top of each VIP rail; the black
-- service bar (Fitout.block, white strip on its front) with its stools and back-bar; the coat-check
-- counter and the security podium; then the light rig and club detail (clubRig).
function Zones.Lower.Eclipse(f)
	local m, flush = Kit.chunk(BuildNames.Pieces.DjPlatform)
	local zP, console, zConsole = clubConsole()
	local p = inMullions(Plan.DJ_PLATFORM)
	-- the plinth is a raised floor: structure, locked; the console, stacks and monitors stay editable
	Kit.structural(Kit.box(m, "Plinth", p[1], p[2], zL, p[3], p[4], zP, F.ClubFurniture))
	Fitout.block(m, BuildNames.Pieces.Console, console, zP, zConsole, F.ClubFurniture, { kick = ALL_SIDES, led = "W" })
	-- the DJ front light (brief 18 item 38) on the console's DJ side, lighting the DJs' faces; RaveRig drives it
	Kit.light(m:FindFirstChild(BuildNames.Pieces.Console), BuildNames.Pieces.DjFront, Fitout.SIDE_FACE.E)
	for i, q in Plan.DJ_CLUB_SPEAKERS do
		Club.speakerStack("Speaker_" .. i, inMullions(q), zP, zP + Plan.SPEAKER_H, "W").Parent = m
	end
	-- a booth monitor at each end of the console on the DJ's side, turned toward the deck spot (Kit.ClubLife.B2B.Deck)
	local djx, djy = table.unpack(Kit.ClubLife.B2B.Deck)
	for i, y in { console[2] + D.MONITOR_W / 2, console[4] - D.MONITOR_W / 2 } do
		local x = console[3] + D.MONITOR_D / 2
		Club.monitor("Monitor_" .. i, x, y, zP, Club.toward(x, y, djx, djy)).Parent = m
	end
	flush(f)
	local zVip, zRail = vipLevels()
	for _, x0 in Plan.VIP_BOOTH_X do
		m, flush = Kit.chunk("VipBooth_" .. x0)
		local r = booth(x0, Plan.VIP_BOOTH_Y)
		Fitout.booth(m, r, "S", zVip, CLUB_BOOTH)
		-- the champagne tower's place (phase 6b2, Kit.Bars.Tower): an Attachment on the table's top (vipTablePlaces)
		local c = vipTablePlaces(x0)
		local part = m:FindFirstChildWhichIsA("BasePart")
		local at = Instance.new("Attachment")
		at.Name = Kit.Bars.Tower.PlaceName
		local zTop = zVip + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T
		at.CFrame = part.CFrame:ToObjectSpace(CFrame.new(Kit.world(c[1], c[2], zTop)))
		at.Parent = part
		flush(f)
	end
	m, flush = Kit.chunk("VipRailStrips")
	for _, pts in Club.vipRailLines() do
		local r = Club.vipStripRun(pts, zRail)
		for _, strip in Kit.run(m, r.name, r.points, r.section, r.finish, r.opts) do
			if strip.Name == r.name then
				Kit.light(strip, "RailStrip")
			end
		end
	end
	flush(f)
	lowerBar(f, "ServiceBar", lowerBars().Service)
	clubFurniture(f)
	clubRig(f)
end

return {
	CLUB_RIG_TUNING = CLUB_RIG_TUNING,
	zones = Zones,
	champagneWall = champagneWall,
	loungeFloor = loungeFloor,
	clubTeaLights = clubTeaLights,
}
