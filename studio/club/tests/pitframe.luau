--!strict
-- Offline tests for ECLIPSE's moving heads on a turned building frame (brief 66 step 1b): ClubRigHeads.step's beam
-- floor (each head's floorY, its box's floor plus BeamClear) and scan targets, driven through the real module on the
-- Build's stamps carried by the real carrying code. The stamps are the Build's: the pit's box and each VIP head's ledge
-- box made by OnFrame.box from EclipseManifest's pit and VIP zones (the boxes the Build stamps as PitBox and VipBox),
-- and each head's tilt Pivot at its manifest position; a stand-in rig holding them is set on the TURNED frame by
-- OnFrame.set (its CARRY: a box's centre CFrame becomes F * it, its size placeless), F = BuildingFrame.cframe(TURNED,
-- Kit.Y0). Today's rig, set on the identity frame, keeps them as made. On the turned frame each head's floorY is
-- today's raised by the frame's rise, on the pit and on a VIP turn alike, and each scan target is today's carried by F,
-- inside the turned box. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/pitframe.luau kit studio/club/client/ClubRigHeads.luau studio/build/BuildingFrame.luau studio/build/Build/OnFrame.luau
-- The runner passes Kit's source and the three modules' in as `...`; each loads under studio/context/tests/seoul_mock's
-- stand-ins (a CFrame that keeps its turn), Kit as Mock.kit loads it. A head's pan rest records the offset turn() asks
-- it to take into the head's axes (the target less the head's origin), so the test reads each target as the module
-- chose it. It prints one line per test and ends with the totals; it exits with an error when a test fails. The frame,
-- the sample count and the frame step are the test's own.
local Mock = require("../../context/tests/seoul_mock")
local Plan = require("../../build/Plan")
local BuildNames = require("../../build/BuildNames")
local ClubRave = require("../client/ClubRave")
local EclipseManifest = require("../client/EclipseManifest")
local Names = require("../client/EclipseShowNames")

local kitSrc: string, headsSrc: string, frameSrc: string, onFrameSrc: string = ...
local Kit = Mock.kit(kitSrc)
local BuildingFrame = Mock.load(frameSrc, "BuildingFrame", {})
local OnFrame = Mock.load(onFrameSrc, "OnFrame", {
	["../BuildNames"] = BuildNames,
	["../Kit"] = Kit,
	["../BuildingFrame"] = BuildingFrame,
})
-- ClubRigFixtures and ClubRigState give ClubRigHeads its types alone; CoordVenueLamps (a slot role's colour, read only
-- with a rave bus) is never reached here
local ClubRigHeads = Mock.load(
	headsSrc,
	"ClubRigHeads",
	{ ClubRave = ClubRave, ClubRigFixtures = {}, ClubRigState = {}, CoordVenueLamps = {} }
)
-- the stand-ins' own constructors, as the loaded modules see them
local Vector3New = Mock.load("return Vector3.new", "Vector3", {})
local CFrameNew = Mock.load("return CFrame.new", "CFrame", {})
-- ClubRigHeads.step ends with one BulkMoveTo of the heads' parts: their poses are not under test
Mock.workspace.BulkMoveTo = function() end

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local TOL = 1e-9 -- studs: float error on a frame some 1,500 studs from the origin
local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(string.format("%s: expected %.12f, got %.12f", what, b, a), 2)
	end
end
local function nearV(a: any, b: any, what: string)
	near(a.X, b.X, what .. " X")
	near(a.Y, b.Y, what .. " Y")
	near(a.Z, b.Z, what .. " Z")
end

local IDENTITY = table.freeze({ plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 })
local TURNED = table.freeze({ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 })
local F = BuildingFrame.cframe(TURNED, Kit.Y0)
-- the turned frame's rise of a construction height: plate z = 0 goes from Kit.Y0 to TURNED.y0
local RISE = TURNED.y0 - Kit.Y0
-- the sampled times per half of the VIP period (the VIP turn, then the pit's)
local SAMPLES = 24
-- the frame step: one frame at 60 a second (the ease and speed caps read it; the targets do not)
local DT = 1 / 60

local D, R = Kit.Detail, BuildNames.Rig
local PIVOT = BuildNames.Motion.Pivot

-- the rig's build values ClubRigHeads.step reads, from the Kit values Build.CLUB_RIG_TUNING stamps on the ClubRig
-- script (the angles in radians, as ClubRigConfig keeps them), with the pit's box as the rig carries it
local function configOf(pitBox: any, pitSize: any): { [string]: any }
	return {
		panSpeed = math.rad(D.HEAD_PAN_SPEED),
		tiltSpeed = math.rad(D.HEAD_TILT_SPEED),
		speedMin = D.HEAD_SPEED_MIN,
		tiltMax = math.rad(D.HEAD_TILT_MAX),
		scanPeriod = D.HEAD_SCAN_PERIOD,
		scanRatio = D.HEAD_SCAN_RATIO,
		vipPeriod = D.HEAD_VIP_PERIOD,
		headMin = D.HEAD_MIN,
		headFlash = D.HEAD_FLASH,
		washLevel = D.WASH_LEVEL,
		washLens = D.WASH_LENS,
		coreTurn = D.WASH_CORE_TURN,
		coreSharp = D.WASH_CORE_SHARP,
		beamClear = D.BEAM_HEAD_CLEAR,
		headEase = D.HEAD_EASE,
		headRange = Kit.Light.ClubHead.Range,
		pitBox = pitBox,
		pitSize = pitSize,
	}
end

-- a zone's box corners as the stand-ins' Vector3s (a floor box: its halfExtents.y is 0)
local function corners(zone: any): (any, any)
	local c, h = zone.center, zone.halfExtents
	return Vector3New(c.x - h.x, c.y - h.y, c.z - h.z), Vector3New(c.x + h.x, c.y + h.y, c.z + h.z)
end

local manifest = EclipseManifest.build(Plan, Kit)
local zoneById: { [string]: any } = {}
for _, z in manifest.zones do
	zoneById[z.id] = z
end
local pitZone = zoneById[Names.Zone.Pit]
assert(pitZone ~= nil, "the manifest has no pit zone")

-- the stand-in rig as the Build stamps it in construction space: the ClubRig script's PitBox and PitSize, and each head
-- (by its number) with its tilt Pivot and, for a VIP head, its VipBox and VipSize
type Rig = { root: any, script: any, heads: { [number]: any }, numbers: { number } }
local function stampedRig(): Rig
	local root = Mock.new("Folder")
	local script = Mock.new("Script")
	script.Parent = root
	local pitBox, pitSize = OnFrame.box(corners(pitZone))
	script:SetAttribute(R.PitBox, pitBox)
	script:SetAttribute(R.PitSize, pitSize)
	local heads: { [number]: any } = {}
	local numbers: { number } = {}
	for _, f in manifest.fixtures do
		local n = tonumber(string.sub(f.bindingKey, #Names.HeadPrefix + 1))
		assert(n ~= nil, f.bindingKey .. ": no head number")
		local head = Mock.new("Folder")
		head.Parent = root
		head:SetAttribute(PIVOT, CFrameNew(f.position.x, f.position.y, f.position.z))
		if table.find(f.tags, Names.Tag.Vip) ~= nil then
			local vip = zoneById[EclipseManifest.vipZoneId(f.id)]
			assert(vip ~= nil, f.id .. ": a VIP head with no ledge zone")
			local vipBox, vipSize = OnFrame.box(corners(vip))
			head:SetAttribute(R.VipBox, vipBox)
			head:SetAttribute(R.VipSize, vipSize)
		end
		heads[n] = head
		table.insert(numbers, n)
	end
	table.sort(numbers)
	return { root = root, script = script, heads = heads, numbers = numbers }
end

-- the heads ClubRigHeads steps, from a rig's attributes, in number order (as ClubRig sorts them); each pan rest the
-- carried Pivot, recording into seen[i] the offset turn() asks it to take into the head's axes
type Driven = { state: { [string]: any }, seen: { [number]: any } }
local function drive(rig: Rig): Driven
	local seen: { [number]: any } = {}
	local heads = {}
	for i, n in rig.numbers do
		local h = rig.heads[n]
		local pivot = h:GetAttribute(PIVOT)
		local rest = setmetatable({}, {
			__index = function(_: any, k: string): any
				if k == "VectorToObjectSpace" then
					return function(_self: any, v: any): any
						seen[i] = v
						return pivot:VectorToObjectSpace(v)
					end
				end
				return pivot[k]
			end,
			__mul = function(_: any, b: any): any
				return pivot * b
			end,
		})
		table.insert(heads, {
			index = n,
			panRest = rest,
			tiltOff = CFrameNew(),
			origin = pivot.Position,
			panParts = {},
			tiltParts = {},
			phi = 0,
			theta = 0,
			vipBox = h:GetAttribute(R.VipBox),
			vipSize = h:GetAttribute(R.VipSize),
			around = 0,
			floorY = 0,
		})
	end
	local cfg = configOf(rig.script:GetAttribute(R.PitBox), rig.script:GetAttribute(R.PitSize))
	local state = {
		cfg = cfg,
		fx = { heads = heads },
		t = 0,
		dt = DT,
		hold = false,
		steady = true,
		move = 1,
		open = 0,
		spread = 1,
		headBoost = 1,
		headOn = {},
		headLit = {},
		off = false,
		breath = 1,
		glow = 1,
		parts = {},
		frames = {},
	}
	return { state = state, seen = seen }
end

local today = stampedRig()
local turned = stampedRig()
-- the Build's last step on each: at the identity frame it touches nothing
OnFrame.set(today.root, IDENTITY, Kit.Y0)
OnFrame.set(turned.root, TURNED, Kit.Y0)
local a, b = drive(today), drive(turned)
local heads0, heads1 = a.state.fx.heads, b.state.fx.heads
local VIP_PERIOD = D.HEAD_VIP_PERIOD

-- both rigs stepped at t; each head's floor and target on each
type Frame = { t: number, floor0: { number }, floor1: { number }, aim0: { any }, aim1: { any } }
local function stepAt(t: number): Frame
	a.state.t, b.state.t = t, t
	table.clear(a.seen)
	table.clear(b.seen)
	ClubRigHeads.step(a.state)
	ClubRigHeads.step(b.state)
	local out: Frame = { t = t, floor0 = {}, floor1 = {}, aim0 = {}, aim1 = {} }
	for i, e in heads0 do
		local e1 = heads1[i]
		assert(a.seen[i] ~= nil and b.seen[i] ~= nil, string.format("head %d not turned at %g s", e.index, t))
		out.floor0[i], out.floor1[i] = e.floorY, e1.floorY
		out.aim0[i], out.aim1[i] = e.origin + a.seen[i], e1.origin + b.seen[i]
	end
	return out
end
-- the samples: SAMPLES times in each half of the VIP period, the VIP turn's first
local vipFrames: { Frame }, pitFrames: { Frame } = {}, {}
for k = 0, SAMPLES - 1 do
	table.insert(vipFrames, stepAt(VIP_PERIOD / 2 * k / SAMPLES))
	table.insert(pitFrames, stepAt(VIP_PERIOD / 2 * (1 + k / SAMPLES)))
end

-- whether p lies in the box (centre CFrame box, size along its axes), its floor's height its own
local function inBox(box: any, size: any, p: any): boolean
	local q = box:PointToObjectSpace(p)
	local h = size / 2
	return math.abs(q.X) <= h.X + TOL and math.abs(q.Y) <= h.Y + TOL and math.abs(q.Z) <= h.Z + TOL
end

test("the stamps are carried: a box's centre is F times today's, its size today's", function()
	-- catches: a PitBox or VipBox left in construction terms on a turned Building (OnFrame's CARRY missing it)
	local s0, s1 = today.script, turned.script
	eq(OnFrame.kind(R.PitBox), "CFrame", "PitBox's kind")
	eq(OnFrame.kind(R.VipBox), "CFrame", "VipBox's kind")
	eq(OnFrame.kind(R.PitSize), nil, "PitSize's kind (placeless)")
	nearV(s1:GetAttribute(R.PitBox).Position, (F * s0:GetAttribute(R.PitBox)).Position, "PitBox")
	eq(s1:GetAttribute(R.PitSize), s0:GetAttribute(R.PitSize), "PitSize")
	local vips = 0
	for _, n in today.numbers do
		local v0 = today.heads[n]:GetAttribute(R.VipBox)
		if v0 ~= nil then
			nearV(
				turned.heads[n]:GetAttribute(R.VipBox).Position,
				(F * v0).Position,
				string.format("head %d VipBox", n)
			)
			vips += 1
		end
	end
	eq(vips, D.HEAD_VIP_HEADS, "VIP heads stamped")
end)

test("the pit's beam floor rises with the frame: each head's floorY is today's plus the rise", function()
	-- catches: a beam floor read off the box in construction terms (shafts ending under or over the turned pit floor)
	local cfg0, cfg1 = a.state.cfg, b.state.cfg
	local pit0 = cfg0.pitBox.Position.Y - cfg0.pitSize.Y / 2 + cfg0.beamClear
	for _, fr in pitFrames do
		for i, e in heads0 do
			local what = string.format("head %d at %g s", e.index, fr.t)
			near(fr.floor0[i], pit0, what .. ": today's floor over the pit")
			near(fr.floor1[i], fr.floor0[i] + RISE, what .. ": the turned floor")
		end
	end
	near(cfg1.pitBox.Position.Y - cfg0.pitBox.Position.Y, RISE, "the pit box's rise")
end)

test("a VIP turn's beam floor rises with the frame, and is the ledge's, not the pit's", function()
	-- catches: a VIP sweep's floor left in construction terms, or the VIP branch never taken (the test then vacuous)
	local cfg0 = a.state.cfg
	local vipFloors = 0
	for k, fr in vipFrames do
		for i, e in heads0 do
			local what = string.format("head %d at %g s", e.index, fr.t)
			near(fr.floor1[i], fr.floor0[i] + RISE, what .. ": the turned floor")
			if e.vipBox ~= nil then
				near(
					fr.floor0[i],
					e.vipBox.Position.Y - e.vipSize.Y / 2 + cfg0.beamClear,
					what .. ": the ledge's floor"
				)
				-- the same head's floor in the pit's half of the period
				local pitFloor = pitFrames[k].floor0[i]
				eq(math.abs(fr.floor0[i] - pitFloor) > TOL, true, what .. ": its VIP floor differs from its pit floor")
				vipFloors += 1
			end
		end
	end
	eq(vipFloors, D.HEAD_VIP_HEADS * SAMPLES, "VIP floors checked")
end)

test("the scan targets are today's carried by F, and land inside the turned boxes", function()
	-- catches: a scan built on world axes rather than the box's own (targets off the turned pit), or a target left in
	-- construction terms
	-- the targets found in their boxes, on the pit and on the VIP ledge, and those an unturned box would misplace
	local inside: { [boolean]: number } = { [false] = 0, [true] = 0 }
	local misread = 0
	local function check(fr: Frame, onVip: boolean)
		for i, e in heads0 do
			local e1 = heads1[i]
			local what = string.format("head %d at %g s", e.index, fr.t)
			local p0, p1 = fr.aim0[i], fr.aim1[i]
			nearV(p1, F * p0, what .. ": its target")
			local vip = onVip and e.vipBox ~= nil
			local box0 = if vip then e.vipBox else a.state.cfg.pitBox
			local size = if vip then e.vipSize else a.state.cfg.pitSize
			local box1 = if vip then e1.vipBox else b.state.cfg.pitBox
			-- the in-box check holds wherever today's target is in today's box (the range clamp may pull one out)
			if inBox(box0, size, p0) then
				eq(inBox(box1, size, p1), true, what .. ": inside its turned box")
				inside[vip] += 1
				-- today's offset from the box's centre read on world axes at the turned centre
				if not inBox(box1, size, box1.Position + (p0 - box0.Position)) then
					misread += 1
				end
			end
		end
	end
	for _, fr in vipFrames do
		check(fr, true)
	end
	for _, fr in pitFrames do
		check(fr, false)
	end
	eq(inside[false] > 0, true, "targets inside the pit's box")
	eq(inside[true] > 0, true, "targets inside a VIP ledge's box")
	eq(misread > 0, true, "targets an unturned box would misplace")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("pitframe: " .. table.concat(failed, ", "))
end
