--!strict
-- Offline tests for the one laser system (studio/club/client/LaserSystem.luau over BeamCast): the exact property writes,
-- in order, of each way a laser is driven:
--   LaserAims' Rave and room (rewrite, step 0): per beam its colour on a change, Enabled, end, Transparency, Brightness, widths,
--     then the lens's Transparency and colour; no memo on a repeat; a dark beam writes what its aim gives and Enabled,
--     with no ray; the aim is told when the unit is unsafe, and an aim that ignores it stays dark;
--   ClubRigLasers' (endsFirst, no steps, no colour): every end, then each beam's Enabled, Brightness, Transparency on
--     lit and dark beams alike, then the lens; Hold (no dir) places nothing and still writes the rest;
--   LaserFan's (no rewrite, step > 0, no lens): values on a change only, the emission with the colour; a cast that
--     moves less than the step writes nothing; firing false keeps the last length, a changed dir still places at it;
-- and the lens rule, the Shot's reset, paramsOf and the limit, colours, dark, rest, handBack and
-- handBackColours. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_system.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the
-- test's own, on its own small stand-ins for Vector3, CFrame, workspace and the instances, which log every write.
local beamCastSrc: string, laserSystemSrc: string = ...
assert(laserSystemSrc ~= nil, "pass the sources the header lists")

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local V: any = {}
local function vec(x: number, y: number, z: number): any
	return setmetatable({ X = x, Y = y, Z = z }, V)
end
V.__index = function(v: any, k: string): any
	return if k == "Magnitude" then math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) else nil
end
V.__add = function(a: any, b: any): any
	return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V.__sub = function(a: any, b: any): any
	return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V.__mul = function(a: any, s: number): any
	return vec(a.X * s, a.Y * s, a.Z * s)
end
V.__eq = function(a: any, b: any): boolean
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
V.__tostring = function(v: any): string
	return string.format("(%g,%g,%g)", v.X, v.Y, v.Z)
end

-- a frame at p, unturned: enough for the system, BeamCast's own test turns one
local function frame(p: any): any
	return setmetatable({
		VectorToWorldSpace = function(_, v: any): any
			return v
		end,
	}, {
		__mul = function(_, v: any): any
			return p + v
		end,
	})
end

-- the write log, and a stand-in instance that logs each write as "name.Prop=value"
local log: { string } = {}
local function instance(name: string, values: { [string]: any }): any
	return setmetatable({}, {
		__index = values,
		__newindex = function(_, k: string, v: any)
			values[k] = v
			table.insert(log, name .. "." .. k .. "=" .. tostring(v))
		end,
	})
end
local function take(): string
	local s = table.concat(log, " ")
	table.clear(log)
	return s
end
local function same(want: string, what: string)
	local got = take()
	check(got == want, what)
	if got ~= want then
		print("  want: " .. want)
		print("  got:  " .. got)
	end
end

-- the rays cast and the length the stand-in hits at (from the ray's start along its direction); nil: no hit
local rays: { any } = {}
local hitLength: number? = nil
local workspaceStub = {
	Raycast = function(_, from: any, ray: any, params: any): any
		table.insert(rays, { from = from, ray = ray, params = params })
		if hitLength == nil then
			return nil
		end
		return { Position = from + ray * (hitLength / ray.Magnitude) }
	end,
}
local fenv: any = setfenv
local function load(src: string, name: string, modules: { [string]: any }): any
	local chunk: any = assert(loadstring(src, name))
	fenv(
		chunk,
		setmetatable({
			workspace = workspaceStub,
			require = function(path: string): any
				return modules[string.sub(path, 3)]
			end,
		}, { __index = getfenv() })
	)
	return chunk()
end
local BeamCast = load(beamCastSrc, "BeamCast", {})
local LaserSystem = load(laserSystemSrc, "LaserSystem", { BeamCast = BeamCast })

local ORIGIN = vec(0, 0, 0)
local X, Y = vec(1, 0, 0), vec(0, 1, 0)
local PARAMS = {}

-- a unit of n beams at world point p, ends 10 along X: lens L, beams b1.., ends e1..
local function makeUnit(n: number, p: any): any
	local beams = {}
	for k = 1, n do
		table.insert(beams, {
			beam = instance("b" .. k, { Width0 = 2, Width1 = 4, Color = "builtC", Enabled = false }),
			target = instance("e" .. k, { Position = vec(10, 0, 0) }),
		})
	end
	local lens = instance("L", { CFrame = frame(p), Color = "builtLens", Transparency = 0.5 })
	return LaserSystem.unit(lens, ORIGIN, beams)
end
local function colourOf(key: string): any
	return "c:" .. key
end
local function drive(over: { [string]: any }?): any
	local d: any = {
		shot = LaserSystem.shot(),
		minY = -math.huge,
		params = PARAMS,
		step = 0,
		rewrite = true,
		colour = colourOf,
	}
	for k, v in (if over ~= nil then over else {}) :: { [string]: any } do
		d[k] = v
	end
	return d
end

-- ---------------------------------------------------------------- unit
do
	local u = makeUnit(1, ORIGIN)
	local b = u.beams[1]
	check(
		b.w0 == 2 and b.w1 == 4 and b.builtColour == "builtC" and b.builtEnd == vec(10, 0, 0),
		"unit: a beam's built values"
	)
	check(
		b.length == 10 and b.dir == nil and b.colour == nil and b.since == 0,
		"unit: the built length, no dir, no key"
	)
	check(u.builtColour == "builtLens" and u.builtT == 0.5 and u.colour == nil, "unit: the lens's built values")
	same("", "unit writes nothing")
end

-- ---------------------------------------------------------------- LaserAims' Rave and room writes
do
	local u = makeUnit(2, ORIGIN)
	local lens = {
		dim = 0.8,
		key = function(lit: boolean, toned: boolean, anyToned: boolean): string?
			return if if lit then toned else anyToned then "Accent" else "White"
		end,
		colour = function(key: string): any
			return "l:" .. key
		end,
	}
	local d = drive({ lens = lens })
	local function aim(out: any, _i: number, _u: any, k: number, _n: number)
		out.level, out.dir, out.max, out.fire = 0.5, Y, 100, true
		out.t, out.brightness, out.width = "T", 3, 2
		out.key, out.accented = if k == 2 then "Accent" else "White", k == 2
	end
	hitLength = 30
	LaserSystem.drive({ u }, aim, d)
	same(
		"b1.Color=c:White b1.Enabled=true e1.Position=(0,30,0) b1.Transparency=T b1.Brightness=3 b1.Width0=4 b1.Width1=8 "
			.. "b2.Color=c:Accent b2.Enabled=true e2.Position=(0,30,0) b2.Transparency=T b2.Brightness=3 b2.Width0=4 b2.Width1=8 "
			.. "L.Transparency=0.4 L.Color=l:Accent",
		"rave: a lit frame's writes, in order"
	)
	LaserSystem.drive({ u }, aim, d)
	same(
		"b1.Enabled=true e1.Position=(0,30,0) b1.Transparency=T b1.Brightness=3 b1.Width0=4 b1.Width1=8 "
			.. "b2.Enabled=true e2.Position=(0,30,0) b2.Transparency=T b2.Brightness=3 b2.Width0=4 b2.Width1=8 "
			.. "L.Transparency=0.4",
		"rave: the same frame again rewrites all but the colours"
	)
	table.clear(rays)
	local function darkAim(out: any, _i: number, _u: any, k: number, _n: number)
		out.max, out.fire, out.dir = 100, true, Y
		out.accented = k == 2
	end
	LaserSystem.drive({ u }, darkAim, d)
	same(
		"b1.Enabled=false b2.Enabled=false L.Transparency=0.8",
		"rave: dark: Enabled and the lens, nothing the aim didn't give"
	)
	check(#rays == 0, "rave: dark casts no ray")
	-- the lens with none lit: in the accent while any beam takes it, as already written
	check(u.colour == "Accent", "rave: with none lit the lens stays in the accent any beam takes")
end

do -- under minY: the aim is told, and the unit stays dark whatever the aim says
	local u = makeUnit(1, vec(0, 5, 0))
	table.clear(rays)
	local told: boolean? = nil
	local lens = {
		dim = 0.8,
		key = function(lit: boolean): string?
			return if lit then "Lit" else "Off"
		end,
		colour = colourOf,
	}
	local function aim(out: any)
		told = out.safe
		out.level, out.dir, out.max, out.fire, out.key = 1, X, 100, true, "White"
	end
	LaserSystem.drive({ u }, aim, drive({ minY = 6, lens = lens }))
	check(told == false, "under minY: Shot.safe is false")
	same("b1.Color=c:White b1.Enabled=false L.Transparency=0.8 L.Color=c:Off", "under minY: dark, no end")
	check(#rays == 0, "under minY: no ray")
	LaserSystem.drive({ u }, aim, drive({ minY = 5, lens = lens }))
	check(told == true, "at minY: Shot.safe is true")
	take()
end

do -- the lens rule's inputs
	local u = makeUnit(3, ORIGIN)
	local seen: any = {}
	LaserSystem.drive(
		{ u },
		function(out: any, _i: number, _u: any, k: number)
			out.level, out.accented = if k == 1 then 1 else 0, k == 3
		end,
		drive({
			lens = {
				dim = 1,
				key = function(lit: boolean, toned: boolean, anyToned: boolean): string?
					seen = { lit, toned, anyToned }
					return nil
				end,
				colour = colourOf,
			},
		})
	)
	check(
		seen[1] == true and seen[2] == false and seen[3] == true,
		"lens: lit, a dark accented beam isn't toned, is anyToned"
	)
	same(
		"b1.Enabled=true b2.Enabled=false b3.Enabled=false L.Transparency=0",
		"lens: a nil key leaves its colour; no dir, no end"
	)
end

do -- the Shot is reset before every call
	local u = makeUnit(2, ORIGIN)
	local clean = true
	LaserSystem.drive({ u }, function(out: any, i: number, unit: any, k: number, n: number)
		clean = clean
			and out.safe == true
			and out.level == 0
			and out.dir == nil
			and out.max == 0
			and out.fire == false
			and out.t == nil
			and out.brightness == nil
			and out.width == nil
			and out.key == nil
			and out.accented == false
			and i == 1
			and unit == u
			and n == 2
		out.level, out.dir, out.max, out.fire, out.t = 1, X, 5, true, "T"
		out.brightness, out.width, out.key, out.accented = 1, 1, "K", true
		assert(k <= 2, "two beams")
	end, drive())
	check(clean, "the aim gets a clean Shot, its unit's index, the unit and the beam count")
	take()
end

-- ---------------------------------------------------------------- ClubRigLasers' writes
do
	local u = makeUnit(2, ORIGIN)
	local level: number, dir: any, fade: any = 0.75, X, "F1"
	local function aim(out: any)
		out.level, out.dir, out.max, out.fire = level, dir, 100, dir ~= nil
		out.t, out.brightness = fade, 2
	end
	local d = drive({
		endsFirst = true,
		lens = {
			dim = 0.8,
			key = function(): string?
				return nil
			end,
			colour = colourOf,
		},
	})
	hitLength = nil
	table.clear(rays)
	LaserSystem.drive({ u }, aim, d)
	local wantEnds = "e1.Position=(100,0,0) e2.Position=(100,0,0) "
	same(
		wantEnds
			.. "b1.Enabled=true b1.Brightness=2 b1.Transparency=F1 b2.Enabled=true b2.Brightness=2 b2.Transparency=F1 "
			.. "L.Transparency=0.2",
		"club: every end, then each beam's Enabled, Brightness, Transparency, then the lens"
	)
	check(#rays == 2, "club: one ray a beam, for all the aim is asked twice")
	fade = nil
	LaserSystem.drive({ u }, aim, d)
	same(
		wantEnds .. "b1.Enabled=true b1.Brightness=2 b2.Enabled=true b2.Brightness=2 L.Transparency=0.2",
		"club: no fade this frame, no Transparency"
	)
	dir, fade = nil, "F2"
	table.clear(rays)
	LaserSystem.drive({ u }, aim, d)
	same(
		"b1.Enabled=true b1.Brightness=2 b1.Transparency=F2 b2.Enabled=true b2.Brightness=2 b2.Transparency=F2 L.Transparency=0.2",
		"club under Hold: the ends stay, the rest written"
	)
	check(#rays == 0, "club under Hold: no ray")
	level, dir, fade = 0, X, "F3"
	LaserSystem.drive({ u }, aim, d)
	same(
		"b1.Enabled=false b1.Brightness=2 b1.Transparency=F3 b2.Enabled=false b2.Brightness=2 b2.Transparency=F3 L.Transparency=0.8",
		"club dark: no end and no ray, Brightness and the fade still land"
	)
	check(#rays == 0, "club dark: no ray")
end

-- ---------------------------------------------------------------- LaserFan's writes
do
	local u = makeUnit(1, ORIGIN)
	local shot: any = { level = 0.5, dir = X, fire = true, t = "T", brightness = 3, width = 2 }
	local function aim(out: any)
		out.level, out.dir, out.max, out.fire = shot.level, shot.dir, 100, shot.fire
		out.t, out.brightness, out.width = shot.t, shot.brightness, shot.width
		out.key = "White"
	end
	local d = drive({ rewrite = false, step = 1, emission = 0.7 })
	hitLength = 50
	table.clear(rays)
	LaserSystem.drive({ u }, aim, d)
	same(
		"b1.Color=c:White b1.LightEmission=0.7 b1.Enabled=true e1.Position=(50,0,0) b1.Transparency=T b1.Brightness=3 b1.Width0=4 b1.Width1=8",
		"stadium: the first lit frame writes everything, the emission with the colour"
	)
	LaserSystem.drive({ u }, aim, d)
	same("b1.Enabled=true", "stadium: the same frame again writes only Enabled")
	hitLength = 50.5
	LaserSystem.drive({ u }, aim, d)
	same("b1.Enabled=true", "stadium: a cast moving less than the step places nothing")
	check(u.beams[1].length == 50, "stadium: the length stays the placed one")
	hitLength = 52
	LaserSystem.drive({ u }, aim, d)
	same("b1.Enabled=true e1.Position=(52,0,0)", "stadium: a cast moving the step places")
	shot.fire = false
	shot.dir = Y
	table.clear(rays)
	hitLength = 10
	LaserSystem.drive({ u }, aim, d)
	same("b1.Enabled=true e1.Position=(0,52,0)", "stadium: firing false, a changed dir places at the last length")
	check(#rays == 0, "stadium: firing false casts no ray")
	LaserSystem.drive({ u }, aim, d)
	same("b1.Enabled=true", "stadium: firing false, the same dir places nothing")
	shot.level, shot.t = 0.75, "T2"
	LaserSystem.drive({ u }, aim, d)
	same("b1.Enabled=true b1.Transparency=T2", "stadium: a new level writes Transparency")
	shot.brightness = 4
	LaserSystem.drive({ u }, aim, d)
	same("b1.Enabled=true b1.Brightness=4", "stadium: a new brightness writes it")
	shot.width = 3
	LaserSystem.drive({ u }, aim, d)
	same("b1.Enabled=true b1.Width0=6 b1.Width1=12", "stadium: a new width writes the widths")
	shot.level, shot.t, shot.brightness, shot.width = 0, nil, nil, nil
	LaserSystem.drive({ u }, aim, d)
	same("b1.Enabled=false", "stadium: dark with nothing given writes Enabled, no lens")
end

do -- paramsOf and the limit
	local u = makeUnit(1, ORIGIN)
	local own = {}
	table.clear(rays)
	hitLength = nil
	LaserSystem.drive(
		{ u },
		function(out: any)
			out.level, out.dir, out.max, out.fire = 1, X, 100, true
		end,
		drive({
			paramsOf = function(unit: any): any
				assert(unit == u, "the unit asked about")
				return own
			end,
			limit = function(): number
				return 40
			end,
		})
	)
	check(rays[1].params == own, "paramsOf: the unit's own params")
	same("b1.Enabled=true e1.Position=(40,0,0)", "the limit stops the end")
end

-- ---------------------------------------------------------------- colours
do
	local u = makeUnit(2, ORIGIN)
	local function lensOf(key: string): any
		return "l:" .. key
	end
	LaserSystem.colours({ u }, "K", colourOf, lensOf)
	same("b1.Color=c:K b2.Color=c:K L.Color=l:K", "colours: every beam and the lens")
	LaserSystem.colours({ u }, "K", colourOf, lensOf)
	same("", "colours: the same key writes nothing")
	LaserSystem.colours({ u }, "J", colourOf)
	same("b1.Color=c:J b2.Color=c:J", "colours: no lensOf, the lens untouched")
end

-- ---------------------------------------------------------------- dark and rest
do
	local u = makeUnit(2, ORIGIN)
	u.beams[1].beam.Enabled = true
	take()
	LaserSystem.dark({ u })
	same("b1.Enabled=false", "dark: every lit beam off, the ends kept")

	local b = u.beams[1]
	b.level, b.brightness, b.width, b.length, b.dir, b.since, b.colour = 0.5, 2, 2, 99, Y, 7, "K"
	LaserSystem.rest({ u })
	same(
		"b1.Enabled=false e1.Position=(10,0,0) b2.Enabled=false e2.Position=(10,0,0)",
		"rest: every beam off, each end at its built place"
	)
	check(b.level == -1 and b.brightness == -1 and b.width == -1, "rest: the value memos cleared")
	check(b.length == 10 and b.dir == nil and b.since == 0, "rest: the built length, no dir, since 0")
	check(b.colour == "K", "rest: the colour key stays, for handBackColours")
end

-- ---------------------------------------------------------------- hand-back
do
	local u = makeUnit(1, ORIGIN)
	LaserSystem.handBack({ u })
	same("b1.Width0=2 b1.Width1=4", "handBack: the built widths")
	LaserSystem.handBack({ u }, "REST")
	same(
		"b1.Width0=2 b1.Width1=4 b1.Transparency=REST L.Transparency=0.5",
		"handBack with rest: and the lens's built one"
	)

	LaserSystem.handBackColours({ u })
	same("", "handBackColours: nothing written, nothing to give back")
	LaserSystem.colours({ u }, "K", colourOf, colourOf)
	take()
	LaserSystem.handBackColours({ u })
	same("b1.Color=builtC L.Color=builtLens", "handBackColours: the built colours")
	check(u.colour == nil and u.beams[1].colour == nil, "handBackColours: the keys cleared")
	LaserSystem.colours({ u }, "K", colourOf, colourOf)
	same("b1.Color=c:K L.Color=c:K", "after hand-back the same key lands again")
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("laser_system: " .. failed .. " failed")
end
print("DONE ALL PASS")
