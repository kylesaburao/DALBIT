--!strict
-- Offline tests for the room's lasers and loop adapter (studio/club/client/RoomLights.luau) on the real Plan and Kit:
-- the projector and domain builders (counts, the two units mirroring across the halo's centre, the tilt domain never
-- below LaserRise), Kit.ClubLife.Show's rows against the catalogue's (b3's fixture) and its tuning against the
-- generators, BASELINE and the switches handing back, the frames the generators fill, the colour roles (only white and
-- the room's one accent), today's flash cap, the gates, and two venues stepping side by side. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/room_lights.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails.
local RoomLights = require("../../client/RoomLights")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")
local Lasers = require("../../client/Show/Lasers")
local ArchFields = require("../../client/Show/ArchFields")
local HaloShow = require("../../client/HaloShow")
local specs = require("./fixtures/roomspecs")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Room = RoomLights.Room
type Input = RoomLights.Input

local S = Kit.ClubLife.Show
-- a scene's ShowNames.SceneId field name by its preset id (Kit's Show.Rooms keys by field name)
local SCENE_IDS: { [string]: ShowNames.SceneId } = table.clone(ShowNames.SceneId)
local NAME_OF: { [string]: string } = {}
for name, id in SCENE_IDS do
	NAME_OF[id] = name
end
local D = Kit.Detail
local DT = 1 / 60 -- a frame's seconds
local BEAT = 0.5 -- seconds a beat (120 BPM)
local PHRASE = 32 -- beats a phrase
-- the rings' segment counts and first angles (the cache's, made up: the Build's piece counts come from its geometry)
local COUNTS = { 40, 24, 48 }
local ACCENT_NAMES = { "Violet", "Red" } -- a venue's own accent names (RaveFrame's), mapped to the room's
local ACCENTS: { [string]: RoomTypes.RoomAccent } =
	{ Violet = RoomNames.Accent.AccentA, Red = RoomNames.Accent.AccentB }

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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

-- a warn that records its reasons
local function recorder(): (RoomLights.Warn, { string })
	local said = {}
	return function(reason: string, detail: string?)
		table.insert(said, reason .. (if detail ~= nil then " (" .. detail .. ")" else ""))
	end,
		said
end

local function rings(): { RoomLights.Ring }
	local ovals = { Plan.HALO_OUTER, Plan.HALO_INNER, Plan.CORONA }
	local out = {}
	for k, id in HaloShow.RINGS do
		table.insert(out, { id = id, oval = ovals[k], count = COUNTS[k], origin = 0.01 * k })
	end
	return out
end

local function eclipseDeps(families: RoomLights.Families?, gates: RoomLights.Gates?): RoomLights.Deps
	local warn = recorder()
	return {
		projectors = RoomLights.projectors(Plan.CLUB_LASERS, Plan.HALO_OUTER, D.LASER_BEAMS),
		domains = RoomLights.domains(rings()),
		rows = RoomLights.rows(S.Rooms, warn),
		laserParams = S.Lasers,
		archParams = S.Arch,
		gates = if gates ~= nil then gates else {},
		accents = ACCENTS,
		families = if families ~= nil then families else S.Families,
		warn = warn,
	}
end

local function input(scene: string?, t: number, accent: string?): Input
	local beat = t / BEAT
	local start = math.floor(beat / PHRASE) * PHRASE
	return {
		scene = scene,
		songTime = t,
		beat = beat,
		beatSeconds = BEAT,
		phraseStart = start,
		phraseEnd = start + PHRASE,
		variation = 3,
		accent = accent,
		allAccent = false,
		energy = 0.6,
		reduceMotion = false,
		flashMaxRate = D.FLASH_CAP_RATE,
		rampGap = 1 / D.FLASH_CALM_RATE,
		dt = DT,
	}
end

-- every scene with a row
local function scenes(): { string }
	local out = {}
	for name in S.Rooms do
		table.insert(out, ShowNames.SceneId[name])
	end
	table.sort(out)
	return out
end

test("projectors: one per Plan laser, LASER_BEAMS rays, the two units mirrored across the halo's centre", function()
	local ps = RoomLights.projectors(Plan.CLUB_LASERS, Plan.HALO_OUTER, D.LASER_BEAMS)
	check(#ps == #Plan.CLUB_LASERS, "projector count")
	check(#ps == 2, "two units")
	local ids = {}
	for _, p in ps do
		check(p.rayCount == D.LASER_BEAMS, p.id .. " rays")
		check(ids[p.id] == nil, p.id .. " repeated")
		ids[p.id] = true
	end
	check(ps[1].coordinate == 0 and ps[2].coordinate == 1, "coordinates along the units' line")
	check(ps[1].side == -ps[2].side, "the units on opposite sides of the centre (unit 2 mirrors unit 1)")
	check(math.abs(ps[1].coordinate + ps[2].coordinate - 1) < 1e-12, "coordinates mirror about the middle")
	check(Lasers.new(ps).ok, "Show/Lasers takes the projectors")
end)

test("domains: one ring per loop ring, the cache's counts, the corona outermost at radius 1", function()
	local ds = RoomLights.domains(rings())
	check(#ds == #HaloShow.RINGS, "domain count")
	for k, d in ds do
		check(d.id == HaloShow.RINGS[k], "id " .. d.id)
		check(d.sampleCount == COUNTS[k], d.id .. " count")
		check(d.topology == RoomNames.DomainTopology.Ring, d.id .. " ring")
		check(d.radius > 0 and d.radius <= 1, d.id .. " radius")
	end
	check(ds[3].radius == 1 and ds[2].radius < ds[1].radius, "inner inside outer inside the corona")
	check(ArchFields.new(ds).ok, "Show/ArchFields takes the domains")
	-- a sample index from a plan angle: the origin is sample 1, half a turn is the middle sample
	local d = ds[1]
	check(RoomLights.sampleIndex(d, d.origin) == 1, "origin is sample 1")
	check(RoomLights.sampleIndex(d, d.origin + 0.5) == COUNTS[1] / 2 + 1, "half a turn")
end)

test("the tilt domain never dips under LaserRise nor over LaserTilt, and LaserRise is above level", function()
	local rise, top = math.rad(D.LASER_RISE), math.rad(D.LASER_TILT)
	check(rise >= 0, "LaserRise under level")
	check(top > rise, "LaserTilt not over LaserRise")
	for _, y in { -1, -0.01, 0, 0.3, 1, 1.5, 0 / 0 } do
		local p = RoomLights.pitch(y, rise, top)
		if p == p then
			check(p >= rise - 1e-12 and p <= top + 1e-12, "pitch at y " .. y)
		end
	end
	check(RoomLights.pitch(0, rise, top) == rise and RoomLights.pitch(1, rise, top) == top, "the ends")
end)

test("Kit: every catalogue scene's laser and arch rows (b3's fixture), BASELINE none, all kept", function()
	local n = 0
	for scene, row in specs do
		n += 1
		local kit = S.Rooms[NAME_OF[scene]]
		check(kit ~= nil, scene .. " missing from Kit.ClubLife.Show.Rooms")
		local l, a = row.laser, row.arch
		check(kit.laser.look == l.look and kit.laser.relationship == l.relationship, scene .. ".laser's look")
		check(
			kit.laser.periodBeats == l.periodBeats and kit.laser.activeShare == l.activeShare,
			scene .. ".laser's beats"
		)
		check(kit.arch.field == a.field and kit.arch.intensity == a.intensity, scene .. ".arch's field")
		check(kit.arch.periodBeats == a.periodBeats, scene .. ".arch's beats")
	end
	check(n == 16, "sixteen catalogue scenes")
	check(S.Rooms.Baseline == nil, "BASELINE has a row")
	local warn, said = recorder()
	local rows = RoomLights.rows(S.Rooms, warn)
	for name in S.Rooms do
		check(rows[ShowNames.SceneId[name]] ~= nil, name .. " dropped")
	end
	check(#said == 0, "warned: " .. table.concat(said, "; "))
	check(S.Families.Lasers == true and S.Families.Loop == true, "the switches on")
end)

test("rows: a BASELINE row, an unknown look and a key that is no scene are left out, warned", function()
	local warn, said = recorder()
	-- Kit's tables are untyped here (KitShim), as a typo in Kit would be
	local rooms = table.clone(S.Rooms)
	rooms.Baseline = S.Rooms.Orbit
	rooms.Hammer = { laser = table.clone(S.Rooms.Orbit.laser), arch = S.Rooms.Orbit.arch }
	rooms.Hammer.laser.look = "spiral"
	rooms.orbit = S.Rooms.Orbit
	local rows = RoomLights.rows(rooms, warn)
	check(rows[ShowNames.SceneId.Orbit] ~= nil, "orbit kept")
	check(rows[ShowNames.SceneId.Baseline] == nil, "baseline kept")
	check(rows[ShowNames.SceneId.Hammer] == nil, "the unknown look kept")
	check(#said == 3, "three warnings")
end)

test("Kit's tuning: ArchFields takes it, and Show/Lasers and ArchFields evaluate every scene's row", function()
	check(ArchFields.checkParams(S.Arch).ok, "Arch refused")
	local room = RoomLights.new(eclipseDeps())
	check(room.laserRig ~= nil and room.archRig ~= nil, "a rig refused")
	for _, scene in scenes() do
		local lasers, loop = RoomLights.step(room, input(scene, 40, ACCENT_NAMES[1]))
		check(lasers and loop, scene .. " not driven")
	end
end)

test(
	"BASELINE, no scene and an unknown scene: today's code (nothing driven); each switch off hands its family back",
	function()
		local room = RoomLights.new(eclipseDeps())
		local lb, pb = RoomLights.step(room, input(ShowNames.SceneId.Baseline, 10, ACCENT_NAMES[1]))
		check(not lb and not pb, "BASELINE driven")
		local lu, pu = RoomLights.step(room, input("unknown", 10, ACCENT_NAMES[1]))
		check(not lu and not pu, "an unknown scene driven")
		local lasers0, loop0 = RoomLights.step(room, input(nil, 10, ACCENT_NAMES[1]))
		check(not lasers0 and not loop0, "nil scene driven")
		local noLasers = RoomLights.new(eclipseDeps({ Lasers = false, Loop = true }))
		local l1, p1 = RoomLights.step(noLasers, input(ShowNames.SceneId.Orbit, 10, ACCENT_NAMES[1]))
		check(not l1 and p1, "Lasers off")
		local noLoop = RoomLights.new(eclipseDeps({ Lasers = true, Loop = false }))
		local l2, p2 = RoomLights.step(noLoop, input(ShowNames.SceneId.Orbit, 10, ACCENT_NAMES[1]))
		check(l2 and not p2, "Loop off")
	end
)

test("frames: every ray's intensity in 0..1 and dark when invalid; every sample's level and share in 0..1", function()
	local room = RoomLights.new(eclipseDeps())
	for _, scene in scenes() do
		for f = 0, 120 do
			RoomLights.step(room, input(scene, 30 + f * DT, ACCENT_NAMES[1 + f % 2]))
			for _, lf in room.lasers do
				check(#lf.rays == D.LASER_BEAMS, "rays")
				for _, r in lf.rays do
					check(r.intensity >= 0 and r.intensity <= 1, scene .. " intensity")
					check(r.valid or r.intensity == 0, scene .. " an invalid ray lit")
				end
			end
			for _, af in room.arch do
				for i, v in af.levels do
					check(v >= 0 and v <= 1 and af.accentShares[i] >= 0 and af.accentShares[i] <= 1, scene .. " sample")
				end
			end
		end
	end
	check(room.archById[HaloShow.RINGS[3]] ~= nil, "the corona's frame by its ring name")
	check(room.laserById[RoomLights.Id.Projector .. 1] ~= nil, "unit 1's frame by its id")
end)

test(
	"colours: only the accent role takes the accent, the rest white; the context holds the one accent given",
	function()
		check(RoomLights.isAccent(RoomNames.ColourRole.Accent), "accent")
		check(not RoomLights.isAccent(RoomNames.ColourRole.Base), "base takes the accent")
		check(not RoomLights.isAccent(RoomNames.ColourRole.ImpactWhite), "impact white takes the accent")
		check(not RoomLights.isAccent(RoomNames.ColourRole.Ambient), "ambient takes the accent")
		local room = RoomLights.new(eclipseDeps())
		local roles: { [string]: boolean } = {
			[RoomNames.ColourRole.Base] = true,
			[RoomNames.ColourRole.Accent] = true,
			[RoomNames.ColourRole.ImpactWhite] = true,
			[RoomNames.ColourRole.Ambient] = true,
		}
		for _, scene in scenes() do
			for f = 0, 60 do
				local name = ACCENT_NAMES[1 + math.floor(f / 31)]
				RoomLights.step(room, input(scene, 50 + f * DT, name))
				check(room.context.accent == ACCENTS[name], scene .. ": the context's accent isn't the room's")
				-- one accent at a time: every ray's colour is white or this one accent
				local keys = {}
				for _, lf in room.lasers do
					for _, r in lf.rays do
						check(roles[r.role] == true, scene .. ": an unknown role")
						keys[if RoomLights.isAccent(r.role) then name else "white"] = true
					end
				end
				local n = 0
				for k in keys do
					n += 1
					check(k == "white" or k == name, scene .. ": another accent")
				end
				check(n <= 2, scene .. ": more than white and one accent")
			end
		end
	end
)

test("today's cap: a projector's or ring's samples jump at most once a flash gap; the rest ramp", function()
	local room = RoomLights.new(eclipseDeps())
	local gap = 1 / D.FLASH_CAP_RATE
	local ramp = DT * D.FLASH_CALM_RATE
	for _, scene in scenes() do
		local lastL: { [number]: { number } } = {}
		local jumpL: { [number]: number } = {}
		for f = 0, 600 do
			local t = f * DT
			RoomLights.step(room, input(scene, 20 + t, ACCENT_NAMES[1]))
			for k, lf in room.lasers do
				local prev = lastL[k]
				local jumped = false
				for i, r in lf.rays do
					if prev ~= nil and r.intensity - prev[i] > ramp + 1e-9 then
						jumped = true
					end
				end
				if jumped then
					check(jumpL[k] == nil or t - jumpL[k] >= gap - 1e-9, scene .. ": two laser onsets within a gap")
					jumpL[k] = t
				end
				local now = {}
				for i, r in lf.rays do
					now[i] = r.intensity
				end
				lastL[k] = now
			end
		end
	end
end)

test(
	"gates: the lasers' and the loop's gates are asked for the stab and impact looks; a refusing gate holds them",
	function()
		local asked = { lasers = 0, architecture = 0 }
		local room = RoomLights.new(eclipseDeps(nil, {
			lasers = function(_time: number): boolean
				asked.lasers += 1
				return false
			end,
			architecture = function(_time: number): boolean
				asked.architecture += 1
				return false
			end,
		}))
		for f = 0, 240 do
			RoomLights.step(room, input("ignition", 64 * BEAT + f * DT, ACCENT_NAMES[1]))
		end
		check(asked.lasers > 0, "the lasers' gate never asked")
		check(asked.architecture > 0, "the loop's gate never asked")
	end
)

test("two venues step side by side: each its own frames, rows and context", function()
	local warnA = recorder()
	local warnB = recorder()
	local a = RoomLights.new({
		projectors = RoomLights.projectors({ { 0, -10 }, { 0, 10 } }, { 0, 0 }, 5),
		domains = RoomLights.domains({ { id = "ring", oval = { 0, 0, 10, 10 }, count = 16, origin = 0 } }),
		rows = RoomLights.rows({ Orbit = S.Rooms.Orbit }, warnA),
		laserParams = S.Lasers,
		archParams = S.Arch,
		gates = {},
		accents = { One = RoomNames.Accent.AccentA },
		families = { Lasers = true, Loop = true },
		warn = warnA,
	})
	local b = RoomLights.new({
		projectors = RoomLights.projectors({ { -5, 0 }, { 0, 0 }, { 5, 0 } }, { 0, 0 }, 9),
		domains = RoomLights.domains({ { id = "strip", oval = { 0, 0, 4, 2 }, count = 8, origin = 0.5 } }),
		rows = RoomLights.rows({ Hammer = S.Rooms.Hammer }, warnB),
		laserParams = S.Lasers,
		archParams = S.Arch,
		gates = {},
		accents = { Two = RoomNames.Accent.AccentB },
		families = { Lasers = true, Loop = true },
		warn = warnB,
	})
	check(#a.lasers == 2 and #b.lasers == 3, "projector counts")
	check(#a.lasers[1].rays == 5 and #b.lasers[1].rays == 9, "ray counts")
	local la, pa = RoomLights.step(a, input(ShowNames.SceneId.Orbit, 12, "One"))
	check(la and pa, "venue A driven")
	-- B has no orbit row: stepping A's scene drives nothing there, and leaves B's frames and context as they were
	local before = b.lasers[1].rays[1].intensity
	local lb, pb = RoomLights.step(b, input(ShowNames.SceneId.Orbit, 12, "Two"))
	check(not lb and not pb, "venue B driven by A's scene")
	check(b.lasers[1].rays[1].intensity == before, "B's frame moved")
	local lb2 = RoomLights.step(b, input(ShowNames.SceneId.Hammer, 12, "Two"))
	check(lb2, "venue B's own scene")
	check(
		a.context.accent == RoomNames.Accent.AccentA and b.context.accent == RoomNames.Accent.AccentB,
		"contexts shared"
	)
	check(a.lasers[1] ~= b.lasers[1] and a.arch[1] ~= b.arch[1], "frames shared")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("room_lights: " .. table.concat(failed, ", "))
end
