--!strict
-- Offline tests for ECLIPSE's room builder (studio/club/client/EclipseRoom.luau and EclipseRoomGeometry.luau) on the
-- real Plan and Kit: the halo's two rings and the corona cut into exactly Club.luau's pieces (its own ovalPieces, loaded
-- from Build/Club.luau's source), each ring domain's sample i the Glow part RigCache sorts i-th on the built rig, the
-- glass lines Club.glassLineRuns' runs with Build's arguments, the LED walls Club.ledWall's columns, the leak and the
-- VIP tiles; the fixtures map (EclipseRoom.fixtures) against the Build's own Club.ledWall (its Cols, Rows and each
-- panel's Col running south to north, so sample i is Col i), Club.glassLineRuns (sample i is Order i, west to east) and
-- Club.vipDanceFloor (sample i the i-th DanceTile made, columns then rows), its keys the bus's LED names; the rows, the
-- flash params and the events against Kit; and the venue's RoomShow compiling on every logged track through the venue
-- session (VenueTrack) with no warning. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/eclipse_room.luau kit studio/npc/tests/kit.luau studio/build/Build/Club.luau
-- The runner passes Kit's source, studio/npc/tests/kit.luau (the Roblox stubs' host, KitShim) and Club.luau's source in
-- as `...`. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local EclipseRoom = require("../../client/EclipseRoom")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local Geometry = require("../../client/EclipseRoomGeometry")
local EclipseManifest = require("../../client/EclipseManifest")
local HaloShow = require("../../client/HaloShow")
local RoomLights = require("../../client/RoomLights")
local RoomNames = require("../../client/Show/RoomNames")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackCues = require("../../client/Show/TrackCues")
local TrackData = require("../../client/Show/TrackData")
local VenueTrack = require("../../client/VenueTrack")
local ClubWarn = require("../../client/ClubWarn")
local ClubBlastsConfig = require("../../client/ClubBlastsConfig")
local ClubRigNames = require("../../client/ClubRigNames")
local RaveBuses = require("../../client/RaveBuses")
local BuildNames = require("../../../services/ReplicatedStorage/DalbitShared/BuildNames")
local kitSrc, stubsHostSrc, clubSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)
assert(type(clubSrc) == "string", "eclipse_room: pass studio/build/Build/Club.luau's source (see the header)")

local TOL = 1e-9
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

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(string.format("%s: expected %.12g, got %.12g", what, b, a), 2)
	end
end

-- Club.luau, loaded under the shims its module level needs (joints_club_test's), its local ovalPieces exposed to this
-- test by one line before its return; and its Fitout shim, which a test fills with the parts' recorder
local EXPOSE = "\nClub.ovalPiecesForTest = ovalPieces\nreturn Club"
local function loadClub(): (any, any)
	local body, n = string.gsub(clubSrc, "\nreturn Club%s*$", EXPOSE)
	assert(n == 1, "eclipse_room: Club.luau doesn't end with `return Club`")
	local enum: any
	enum = setmetatable({}, {
		__index = function(t: any, k: any): any
			local v = enum
			rawset(t, k, v)
			return v
		end,
	})
	local kitRef, fitout, props = {}, {}, {}
	local modules: { [any]: any } = { [kitRef] = Kit, [fitout] = {}, [props] = {} }
	local env: { [string]: any } = setmetatable({
		script = { Parent = { Parent = { Kit = kitRef }, Fitout = fitout, Props = props } },
		require = function(m: any): any
			return assert(modules[m], "eclipse_room: Club requires only Kit, Fitout and Props offline")
		end,
		CFrame = {
			Angles = function(): any
				return {}
			end,
		},
		Enum = enum,
	}, { __index = getfenv(1) }) :: any
	local chunk, err = loadstring(body, "Club")
	assert(chunk ~= nil, "eclipse_room: Club.luau does not compile: " .. tostring(err))
	setfenv(chunk, env)
	return chunk(), modules[fitout]
end
local Club, Fitout = loadClub()
local D = Kit.Detail

local warnings: { string } = {}
local function collect(message: string)
	table.insert(warnings, message)
end
local ROOM = EclipseRoom.build(Plan, Kit, collect)
local DOMAINS: { [string]: ShowTypes.Vec3 | any } = {}
for _, dom in ROOM.arch.domains do
	DOMAINS[dom.id] = dom
end

local OVALS = { Plan.HALO_OUTER, Plan.HALO_INNER, Plan.CORONA }

test("the builder warns nothing on Kit's values", function()
	eq(#warnings, 0, "warnings (" .. table.concat(warnings, "; ") .. ")")
end)

test("each ring is cut into Club.luau's own pieces", function()
	for k, o in OVALS do
		local want = Club.ovalPiecesForTest(o)
		local got = Geometry.pieces(o, D)
		eq(#got, #want, HaloShow.RINGS[k] .. " pieces")
		for j, pc in want do
			local g = got[j]
			near(g.p[1], pc.p[1], "piece x")
			near(g.p[2], pc.p[2], "piece y")
			near(g.L, pc.L, "piece L")
			near(g.yaw, pc.yaw, "piece yaw")
			near(g.ta, pc.ta, "piece ta")
			near(g.tb, pc.tb, "piece tb")
		end
	end
end)

-- each Glow part's world position as Club.halo and Club.corona place it (Kit.world: X = x, Z = -y), from Club's pieces
local function glowWorld(k: number): { { number } }
	local out = {}
	for _, pc in Club.ovalPiecesForTest(OVALS[k]) do
		local r = math.rad(pc.yaw)
		local a, b
		if k < #OVALS then
			local w, g = D.HALO_W, D.CLUB_LINE
			a, b = (w / 2 * pc.ta + pc.L - w / 2 * pc.tb) / 2, w / 2 + g / 2
		else
			local w = D.GLOW_W
			a, b = (-w / 2 * pc.ta + pc.L + w / 2 * pc.tb) / 2, 0
		end
		local x = pc.p[1] + a * math.cos(r) - b * math.sin(r)
		local y = pc.p[2] + a * math.sin(r) + b * math.cos(r)
		table.insert(out, { x, -y })
	end
	return out
end

-- the pieces' indices in the order their parts sort by plan angle u about (cx, cy), and the sorted u's
local function sortedBy(points: { { number } }, u: (q: { number }) -> number): ({ number }, { number })
	local order: { number } = {}
	for j in points do
		table.insert(order, j)
	end
	table.sort(order, function(a: number, b: number): boolean
		return u(points[a]) < u(points[b])
	end)
	local us: { number } = {}
	for _, j in order do
		table.insert(us, u(points[j]))
	end
	return order, us
end

test("each ring domain's sample i is RigCache's segment i on the built rig", function()
	local worlds = { glowWorld(1), glowWorld(2), glowWorld(3) }
	-- RigCache's centre: the mean of both halo rings' Glow parts, in world X and Z, and its plan angle round it
	local sx, sz, n = 0, 0, 0
	for k = 1, 2 do
		for _, q in worlds[k] do
			sx, sz, n = sx + q[1], sz + q[2], n + 1
		end
	end
	local midX, midZ = sx / n, sz / n
	local function rigU(q: { number }): number
		return (math.atan2(-(q[2] - midZ), q[1] - midX) / (2 * math.pi)) % 1
	end
	-- the builder's own parts and centre (EclipseRoomGeometry)
	local own = { Geometry.haloGlows(OVALS[1], D), Geometry.haloGlows(OVALS[2], D), Geometry.coronaGlows(OVALS[3], D) }
	local halo = table.clone(own[1])
	table.move(own[2], 1, #own[2], #halo + 1, halo)
	local cx, cy = Geometry.centre(halo)
	local function ownU(q: { number }): number
		return Geometry.around(cx, cy, q[1], q[2])
	end
	for k, name in HaloShow.RINGS do
		local rigOrder, us = sortedBy(worlds[k], rigU)
		local ownOrder = sortedBy(own[k], ownU)
		local dom = DOMAINS[name]
		assert(dom ~= nil, name .. ": no domain")
		eq(dom.topology, RoomNames.DomainTopology.Ring, name .. " topology")
		eq(dom.sampleCount, #us, name .. " samples")
		near(dom.origin, us[1], name .. " origin")
		eq(dom.direction, 1, name .. " direction (u rising, as RigCache sorts)")
		for i, j in rigOrder do
			eq(ownOrder[i], j, name .. " segment " .. i .. "'s piece")
		end
	end
end)

test("the path domains have the Build's counts", function()
	local Dm = EclipseRoom.Domain
	local G, mullionIn = Plan.GLASS_IN, Plan.GLASS_IN + D.MULLION_D / 2
	local runs = Club.glassLineRuns(
		"x",
		Plan.PLATE - G,
		-1,
		Plan.INT_X + Plan.INT_WALL,
		Plan.PLATE - mullionIn,
		G,
		Plan.FIN_STEP,
		0,
		1
	)
	eq(DOMAINS[Dm.Glass].sampleCount, #runs, "glass lines")
	-- Club.ledWall's columns: as near the pitch as fill the wall inside its mullion frame
	local lw, console = Plan.CLUB_LED_WALL, Plan.DJ_CLUB
	local wall = math.max(1, math.round((lw[4] - D.MULLION - (lw[2] + D.MULLION)) / D.LED_PANEL))
	local f0, f1 = console[2] + D.KICK_D, console[4] - D.KICK_D
	local face = math.max(1, math.round((f1 - D.MULLION - (f0 + D.MULLION)) / D.LED_FACE_PANEL))
	eq(DOMAINS[Dm.LedWall].sampleCount, wall, "LED wall columns")
	eq(DOMAINS[Dm.LedFace].sampleCount, face, "LED face columns")
	eq(DOMAINS[Dm.Leak].sampleCount, 1, "door leak")
	eq(DOMAINS[Dm.Vip].sampleCount, Plan.VIP_DANCE_TILES[1] * Plan.VIP_DANCE_TILES[2], "VIP tiles")
	for _, id in { Dm.LedWall, Dm.LedFace, Dm.Glass, Dm.Leak, Dm.Vip } do
		local dom = DOMAINS[id]
		eq(dom.topology, RoomNames.DomainTopology.Path, id .. " topology")
		assert(dom.radius >= 0 and dom.radius <= 1, id .. ": radius outside [0, 1]")
	end
end)

test("the paths rank outside the halo's rings", function()
	local ringMax = 0
	for _, name in HaloShow.RINGS do
		ringMax = math.max(ringMax, DOMAINS[name].radius)
	end
	local Dm = EclipseRoom.Domain
	for _, id in { Dm.LedWall, Dm.LedFace, Dm.Glass, Dm.Leak, Dm.Vip } do
		assert(DOMAINS[id].radius >= ringMax, id .. ": inside a ring, so the rings' rotation senses would change")
	end
end)

-- a recorded part or model: its attributes, its plan span along the wall (a) and its middle height (z)
type Rec = { attrs: { [string]: number }, a: number, z: number }
local function record(a: number, z: number): any
	local rec = { attrs = {}, a = a, z = z }
	function rec.SetAttribute(self: Rec, name: string, value: number)
		self.attrs[name] = value
	end
	return rec
end

-- Club.ledWall run with Build/init.luau's arguments for a wall, its panels recorded through the Fitout shim (no light)
local function builtWall(a0: number, a1: number, c: number, z0: number, z1: number, pitch: number): (Rec, { Rec })
	local panels: { Rec } = {}
	Fitout.offFace = function(_m: any, name: string, _axis: string, b0: number, b1: number, ...): any
		local args = { ... }
		local part = record((b0 + b1) / 2, (args[5] + args[6]) / 2)
		if name == "Panel" then
			table.insert(panels, part)
		end
		return part
	end
	local m = record(0, 0)
	Club.ledWall(m, "y", a0, a1, c, -1, z0, z1, pitch, nil, D.LED_BACK_T)
	Fitout.offFace = nil
	return m, panels
end

-- the wall's Cols and Rows are the fixture's, and its panel at Col c is sample c: Col rising south to north
local function checkWall(fx: any, m: Rec, panels: { Rec }, what: string)
	local R = BuildNames.Rig
	eq(m.attrs[R.Cols], fx.cols, what .. " Cols")
	eq(m.attrs[R.Rows], fx.rows, what .. " Rows")
	eq(#panels, fx.cols * fx.rows, what .. " panels")
	local seen: { [number]: boolean } = {}
	local south: { [number]: number } = {}
	for _, p in panels do
		local col, row = p.attrs[R.Col], p.attrs[R.Row]
		local entry = (row - 1) * fx.cols + col
		assert(seen[entry] == nil, what .. ": two panels at bus entry " .. entry)
		seen[entry] = true
		south[col] = p.a
	end
	for col = 2, fx.cols do
		assert(south[col] > south[col - 1], what .. ": Col " .. col .. " isn't north of Col " .. (col - 1))
	end
end

local FIX = EclipseRoom.fixtures(Plan, Kit, RaveBuses.new().LED)

test("the fixtures' LED walls are Club.ledWall's: Cols, Rows, and sample i the panels at Col i", function()
	local Dm, led, LED = EclipseRoom.Domain, FIX.led, RaveBuses.new().LED
	eq(#led.LedWalls, 2, "LED walls")
	local wall, face = led.LedWalls[1], led.LedWalls[2]
	eq(wall.domainId, Dm.LedWall, "wall domain")
	eq(face.domainId, Dm.LedFace, "face domain")
	eq(wall.key, LED.Wall, "wall key")
	eq(face.key, LED.Face, "face key")
	eq(wall.key, ClubRigNames.Rig.LedWall, "wall key is the rig model's name")
	eq(face.key, ClubRigNames.Rig.LedFace, "face key is the rig model's name")
	eq(wall.cols, DOMAINS[Dm.LedWall].sampleCount, "wall columns are the domain's samples")
	eq(face.cols, DOMAINS[Dm.LedFace].sampleCount, "face columns are the domain's samples")
	-- Build/init.luau's LedWall and LedFace calls
	local lw, console = Plan.CLUB_LED_WALL, Plan.DJ_CLUB
	local zP = Plan.Z_LOWER + Plan.DJ_PLINTH
	local zConsole = zP + Plan.COUNTER_Z
	local m, panels = builtWall(lw[2], lw[4], lw[3] - D.MULLION_D / 2, zP, zP + Plan.SPEAKER_H, D.LED_PANEL)
	checkWall(wall, m, panels, "LED wall")
	local fm, fpanels = builtWall(
		console[2] + D.KICK_D,
		console[4] - D.KICK_D,
		console[1],
		zP + D.KICK_H,
		zConsole - D.GLOW_W - D.LED_GAP,
		D.LED_FACE_PANEL
	)
	checkWall(face, fm, fpanels, "LED face")
end)

test("the fixtures' glass is one row of a column per line, sample i line Order i; the leak one entry", function()
	local Dm, LED = EclipseRoom.Domain, RaveBuses.new().LED
	local G, mullionIn = Plan.GLASS_IN, Plan.GLASS_IN + D.MULLION_D / 2
	local runs = Club.glassLineRuns(
		"x",
		Plan.PLATE - G,
		-1,
		Plan.INT_X + Plan.INT_WALL,
		Plan.PLATE - mullionIn,
		G,
		Plan.FIN_STEP,
		0,
		1
	)
	eq(#FIX.led.Glass, 1, "glass fixtures")
	local glass = FIX.led.Glass[1]
	eq(glass.domainId, Dm.Glass, "glass domain")
	eq(glass.key, LED.Glass, "glass key")
	eq(glass.cols, #runs, "glass columns")
	eq(glass.rows, 1, "glass rows")
	for i, r in runs do
		eq(r.order, i, "run " .. i .. "'s Order")
		if i > 1 then
			assert(r.points[1][1] > runs[i - 1].points[1][1], "run " .. i .. " isn't east of run " .. (i - 1))
		end
	end
	eq(#FIX.led.Leak, 1, "leak fixtures")
	local leak = FIX.led.Leak[1]
	eq(leak.domainId, Dm.Leak, "leak domain")
	eq(leak.key, LED.Leak, "leak key")
	eq(leak.cols * leak.rows, 1, "leak entries")
end)

test("the fixtures' inlay is Club.vipDanceFloor's tiles, sample i the i-th tile made (columns then rows)", function()
	local tiles: { { number } } = {}
	local box = Kit.box
	Kit.box = function(_m: any, name: string, x0: number, y0: number, _z0: number, x1: number, y1: number): any
		if name == ClubRigNames.Rig.DanceTile then
			table.insert(tiles, { (x0 + x1) / 2, (y0 + y1) / 2 })
		end
		return record(0, 0)
	end
	local ok, err = pcall(Club.vipDanceFloor, record(0, 0), Plan.CLUB_VIP_DANCE, 0, 1)
	Kit.box = box
	assert(ok, "Club.vipDanceFloor: " .. tostring(err))
	local vip, n = FIX.vip, Plan.VIP_DANCE_TILES
	eq(vip.domainId, EclipseRoom.Domain.Vip, "inlay domain")
	eq(vip.count, #tiles, "tiles")
	eq(vip.count, DOMAINS[EclipseRoom.Domain.Vip].sampleCount, "tiles are the domain's samples")
	local r, s = Plan.CLUB_VIP_DANCE, Plan.VIP_DANCE_TILE
	for k, q in tiles do
		local i, j = (k - 1) // n[2], (k - 1) % n[2]
		near(q[1], r[1] + (i + 0.5) * s, "tile " .. k .. " x (column " .. i .. ")")
		near(q[2], r[2] + (j + 0.5) * s, "tile " .. k .. " y (row " .. j .. ")")
	end
end)

test("the rows are Kit's scenes but BASELINE, the lasers and the flash values Kit's", function()
	local count = 0
	for name in Kit.ClubLife.Show.Rooms do
		local scene = (ShowNames.SceneId :: any)[name]
		assert(ROOM.rows[scene] ~= nil, name .. ": no row")
		count += 1
	end
	local built = 0
	for _ in ROOM.rows do
		built += 1
	end
	eq(built, count, "rows")
	eq(ROOM.rows[ShowNames.SceneId.Baseline], nil, "BASELINE row")
	-- while the laser engine takes ECLIPSE's lasers over (Kit's Booth and Walls sets live), the room has its LaserHost
	-- and no projectors; else today's projectors
	local live = LaserVenueInput.eclipseLive(Kit.ShowVenues.eclipse.Rig, Kit.LaserRigNames)
	eq(ROOM.laserHost ~= nil, live, "a LaserHost only while live")
	eq(#ROOM.lasers.projectors, if live then 0 else #Plan.CLUB_LASERS, "projectors")
	for k, p in ROOM.lasers.projectors do
		eq(p.id, RoomLights.Id.Projector .. k, "projector id")
		eq(p.rayCount, D.LASER_BEAMS, "rays")
	end
	local F = Kit.ClubLife.Show.Flash
	eq(ROOM.flash.maxRate, Kit.Detail.FLASH_CAP_RATE, "flash cap")
	eq(ROOM.flash.clusterWindow, F.ClusterWindow, "cluster window")
	assert(ROOM.flashTolerance <= F.ClusterWindow / 2, "the tolerance reaches past half the cluster window")
	local R, rank = RoomNames.RoomFamily, ROOM.flash.rank
	assert(
		rank[R.Heads] > rank[R.Architecture]
			and rank[R.Architecture] > rank[R.Lasers]
			and rank[R.Lasers] > rank[R.Events],
		"the flash order isn't heads, architecture, lasers, events (answer 20)"
	)
	eq(ROOM.beatsPerBar, Kit.ClubLife.Rave.BarBeats, "beats a bar")
end)

test("the jets blast the CO2 nozzles and the confetti its box; the jets alone flash", function()
	local E = RoomNames.EventFamily
	eq(#ROOM.events.emitters[E.Jets], ClubBlastsConfig.Co2.Nozzles, "jet nozzles")
	eq(ROOM.events.emitters[E.Sparks], nil, "sparks emitters")
	eq(ROOM.events.params[E.Jets].flash, true, "jets flash")
	eq(ROOM.events.params[E.Confetti].flash, false, "confetti flash")
	assert(ROOM.events.params[E.Sparks] ~= nil, "sparks params")
end)

test("the venue's RoomShow compiles on every logged track", function()
	local manifest = EclipseManifest.build(Plan, Kit)
	local cueKit = Kit.ClubLife.Show.Cues
	local cueParams: TrackCues.CueParams = {
		peakMargin = cueKit.PeakMargin,
		peakMax = cueKit.PeakMax,
		burstRise = cueKit.BurstRise,
		burstWindow = cueKit.BurstWindow,
		burstGap = cueKit.BurstGap,
	}
	local said: { string } = {}
	local deps: VenueTrack.Deps = {
		venueId = Kit.ShowVenues.eclipse.Id,
		show = { Heads = true },
		kit = { Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound },
		manifest = manifest,
		hardTracks = {},
		tracks = TrackData,
		baselineSource = function(_id: string, _t: number, _b: number): ShowTypes.BaselineLight
			return { intensity = 0 }
		end,
		room = ROOM,
		trackCues = function(_key: string, analysis: ShowTypes.TrackAnalysis): { TrackCues.Cue }?
			return TrackCues.fromAnalysis(analysis, cueParams)
		end,
		warn = function(message: string)
			table.insert(said, message)
		end,
	}
	local warnOnce = ClubWarn.new("eclipse_room", deps.warn)
	local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false }
	local tracks = 0
	for key, analysis in TrackData do
		local t = VenueTrack.compile(deps, key, analysis.duration, comfort, warnOnce)
		assert(t.room ~= nil, key .. ": no room (" .. table.concat(said, "; ") .. ")")
		tracks += 1
	end
	assert(tracks > 0, "no logged track")
	eq(#said, 0, "warnings (" .. table.concat(said, "; ") .. ")")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("eclipse_room: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
