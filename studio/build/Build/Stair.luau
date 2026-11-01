--!strict
-- Stair constructor: the monolithic board-formed U-stair in the void (west flight with a
-- sloped soffit you can walk under, landing, east flight solid to the floor), its glass
-- guards, the void's balustrade on the main floor and the light shaft between the flights.
-- All of it is structure, locked (Kit.structural), the light shaft's core with its lights.
-- Mirror of studio/build/Build/Stair.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Facade = require(script.Parent.Facade)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Stair = {}

type Finish = Facade.Finish
type Point = Facade.Point
type RunSpec = Facade.RunSpec

-- A part spanning plan x0..x1 whose vertical cross-section is the band between two
-- parallel sloped lines over plan y: bottom line from (ya, zaBot) to (yb, zbBot), vertical
-- height h above it. The part is a box turned about plan x, so its ends are square to the
-- slope.
local function sloped(
	m: Instance,
	name: string,
	x0: number,
	x1: number,
	ya: number,
	zaBot: number,
	yb: number,
	zbBot: number,
	h: number,
	finish: Finish
)
	local run, rise = yb - ya, zbBot - zaBot
	local len = math.sqrt(run * run + rise * rise)
	local cosA = math.abs(run) / len
	local thick = h * cosA
	local cy, cz = (ya + yb) / 2, (zaBot + zbBot) / 2 + h / 2
	local p = Kit.boxAt(m, name, (x0 + x1) / 2, cy, cz, math.abs(x1 - x0), len, thick, 0, finish)
	-- plan y runs along world -Z: the slope rises toward world -Z when zb > za for yb > ya
	local pitch = math.atan2(rise, run)
	p.CFrame = CFrame.new(Kit.world((x0 + x1) / 2, cy, cz)) * CFrame.Angles(pitch, 0, 0)
	return p
end

-- The void's balustrade on the main floor (plan points {x, y} on its centre line, for
-- Facade.balustradeRuns): on the slab outside the void, its shoe's inner face on the void's edge,
-- from the top of the west flight's inner guard round the north, east and south edges and up the
-- west edge to the north run's outer face line, open over the top of the west flight.
function Stair.voidRailPoints(): { Point }
	local vx0, vy0, vx1, vy1 = Plan.VOID[1], Plan.VOID[2], Plan.VOID[3], Plan.VOID[4]
	local sd = D.SHOE_D / 2
	return {
		{ Plan.FLIGHT_W[1][2], vy1 + sd },
		{ vx1 + sd, vy1 + sd },
		{ vx1 + sd, vy0 - sd },
		{ vx0 - sd, vy0 - sd },
		{ vx0 - sd, vy1 + 2 * sd },
	}
end

-- The stair's glass guards as Kit.run specs { name, points, section, finish, opts } (pure: Plan and
-- Kit only), on every open edge outside the 12-wide flights:
--   the flights' sloped guards, each a run in its own glass plane (points {x, y, z} on its centre
--     line, section across the slope): from the flight's soffit line (a riser and the waist below
--     the nosings) up to BALUSTRADE_H above the nosings, with plumb ends (the vertical line through
--     each end point), so they meet the vertical landing guards and the void balustrade face to face;
--   the landing's south, west and east edges, one plan run whose south member runs through both
--     corners, as tall as a sloped guard (a riser and the slab below the landing up to BALUSTRADE_H
--     above it): it meets the outer sloped guards where the nosing lines reach the landing
--     (Plan.GUARD_JOINT_W, GUARD_JOINT_E), so the two bands share their top and bottom at the joint;
--   the east inner guard's start, a level piece of the landing's band from the slot guard to
--     GUARD_JOINT_E (tops level with the slot guard's);
--   the slots between the shaft and each flight, across at LANDING_N. The west inner guard's top
--     at LANDING_N stands above the west slot guard's (its flight's nosing there is above the
--     landing): the T there keeps that step.
function Stair.guardRuns(): { RunSpec }
	local vy0, vx1, vy1 = Plan.VOID[2], Plan.VOID[3], Plan.VOID[4]
	local w0, w1 = Plan.FLIGHT_W[1][1], Plan.FLIGHT_W[1][2]
	local e0, e1 = Plan.FLIGHT_W[2][1], Plan.FLIGHT_W[2][2]
	local tread, riser, slab = Plan.STAIR_TREAD, Plan.STAIR_RISER, Plan.LANDING_SLAB
	local zL, zM = Plan.Z_LANDING, Plan.Z_MAIN
	local yN = Plan.LANDING_N
	local yLow = Plan.LANDING_Y + tread -- the east flight's lowest nosing
	local g = D.GLASS_T
	local foot = riser + slab
	local hGuard = foot + Plan.BALUSTRADE_H
	local cosA = tread / math.sqrt(tread * tread + riser * riser)
	local plumb = { abut = 0, across = Kit.Joint.UP }
	local function slopedGuard(name: string, x: number, bot: (number) -> number, ya: number, yb: number): RunSpec
		local function pt(y: number): Point
			return { x, y, bot(y) + hGuard / 2 }
		end
		return {
			name = name,
			points = { pt(ya), pt(yb) },
			section = { across = hGuard * cosA, depth = g, normal = { 1, 0, 0 } },
			finish = P.Glass,
			opts = { start = plumb, finish = plumb },
		}
	end
	-- west flight nosings: zM at the slab edge down to zL + riser at yLow
	local function westBot(y: number): number
		return zM + (y - vy1) * riser / tread - foot
	end
	-- east flight nosings: zL at yLow down to riser at the void edge (the guard's foot is inside
	-- the solid flight)
	local function eastBot(y: number): number
		return zL - (y - yLow) * riser / tread - foot
	end
	-- the west outer guard ends where its top meets the main floor; above that the slab edge and
	-- the void balustrade guard the flight. The west inner guard ends at the slab edge, where its
	-- top meets the main floor's BALUSTRADE_H; a level piece of its band carries it on to the void
	-- balustrade's north glass (whose west end runs past it to its outer face), tops flush.
	local yWestEnd = vy1 - Plan.BALUSTRADE_H * tread / riser
	local yNorthGlass = Stair.voidRailPoints()[1][2] - g / 2
	local zGuardTop = zL + Plan.BALUSTRADE_H
	local slot: Facade.Section = { across = g, z0 = zL, z1 = zGuardTop }
	local landing: Facade.Section = { across = g, z0 = zL - foot, z1 = zGuardTop }
	local yW, yE = Plan.GUARD_JOINT_W, Plan.GUARD_JOINT_E
	-- the west outer plane (the outer flight guard and the landing guard's west member) stands COPLANAR_SET west of
	-- the void's edge: the main slab's and the HWA ceiling's edge faces stand on that edge beside the flight's top
	local xW = w0 - g / 2 - D.COPLANAR_SET
	return {
		slopedGuard("WestFlightOuter", xW, westBot, yW, yWestEnd),
		slopedGuard("WestFlightInner", w1 + g / 2, westBot, yN, vy1),
		{
			name = "WestFlightInnerEnd",
			points = { { w1 + g / 2, vy1 }, { w1 + g / 2, yNorthGlass } },
			section = { across = g, z0 = westBot(vy1), z1 = westBot(vy1) + hGuard },
			finish = P.Glass,
			opts = {},
		},
		{
			name = "EastFlightInnerLanding",
			points = { { e0 - g / 2, yN }, { e0 - g / 2, yE } },
			section = landing,
			finish = P.Glass,
			opts = {},
		},
		slopedGuard("EastFlightInner", e0 - g / 2, eastBot, yE, vy1),
		slopedGuard("EastFlightOuter", e1 + g / 2, eastBot, yE, vy1),
		{
			name = "Landing",
			points = { { xW, yW }, { xW, vy0 - g / 2 }, { vx1 + g / 2, vy0 - g / 2 }, { vx1 + g / 2, yE } },
			section = landing,
			finish = P.Glass,
			opts = { through = { [2] = "out", [3] = "in" } },
		},
		{
			name = "SlotWest",
			points = { { w1 + g, yN + g / 2 }, { Plan.SHAFT[1], yN + g / 2 } },
			section = slot,
			finish = P.Glass,
			opts = {},
		},
		{
			name = "SlotEast",
			points = { { Plan.SHAFT[3], yN + g / 2 }, { e0 - g, yN + g / 2 } },
			section = slot,
			finish = P.Glass,
			opts = {},
		},
	}
end

function Stair.stair(folder: Instance, name: string)
	local m, flush = Kit.chunk(name)
	local vx0, vy0, vx1, vy1 = Plan.VOID[1], Plan.VOID[2], Plan.VOID[3], Plan.VOID[4]
	local w0, w1 = Plan.FLIGHT_W[1][1], Plan.FLIGHT_W[1][2]
	local e0, e1 = Plan.FLIGHT_W[2][1], Plan.FLIGHT_W[2][2]
	local tread, riser, slab = Plan.STAIR_TREAD, Plan.STAIR_RISER, Plan.LANDING_SLAB
	local zL, zM = Plan.Z_LANDING, Plan.Z_MAIN
	local ly = Plan.LANDING_Y
	local n = (zM - zL) // riser
	local zDeck = Plan.Z_LOWER - D.FINISH_T
	local c = F.StairConcrete
	-- landing: across the void, and on between the flights to the shaft face
	Kit.box(m, "Landing", vx0, vy0, zL - slab, vx1, ly, zL, c)
	Kit.box(m, "LandingToShaft", w1, ly, zL - slab, e0, Plan.LANDING_N, zL, c)
	-- west flight: steps from the slab edge down to the landing (the lowest flush with it)
	-- on a sloped waist; its soffit continues the landing's underside upward
	for k = 1, n do
		local top = zM - k * riser
		local ya, yb = vy1 - k * tread, vy1 - (k - 1) * tread
		Kit.box(m, "WestStep" .. k, w0, ya, top - (if k == n then slab else riser), w1, yb, top, c)
	end
	local yLow = ly + tread
	-- the waist COPLANAR_SET in from the steps' sides, so its sides and theirs aren't one plane
	sloped(m, "WestWaist", w0 + D.COPLANAR_SET, w1 - D.COPLANAR_SET, yLow, zL - slab, vy1, zM - riser - slab, slab, c)
	-- east flight: from the landing down to the lower floor, solid to the deck
	for k = 0, n - 1 do
		local top = zL - k * riser
		local ya = ly + k * tread
		Kit.box(m, "EastStep" .. k, e0, ya, zDeck, e1, ya + tread, top, c)
	end
	-- guards (Stair.guardRuns) and the void's balustrade (Stair.voidRailPoints)
	local guards = Instance.new("Model")
	guards.Name = "Guards"
	Facade.buildRuns(guards, Stair.guardRuns())
	guards.Parent = m
	Facade.balustradeRun(m, "VoidBalustrade", Stair.voidRailPoints(), zM, zM + Plan.BALUSTRADE_H)
	-- light shaft: a glass skin around a recessed glow core, lower floor to soffit, the core
	-- lighting out from each of its four sides
	local shaft = Instance.new("Model")
	shaft.Name = "LightShaft"
	local s = Plan.SHAFT
	local i = D.SHAFT_INSET
	Kit.box(shaft, "Skin", s[1], s[2], zDeck, s[3], s[4], Plan.Z_SOFFIT, F.ShaftSkin)
	local core = Kit.box(
		shaft,
		"Core",
		s[1] + i,
		s[2] + i,
		zDeck,
		s[3] - i,
		s[4] - i,
		Plan.Z_SOFFIT,
		F.ShaftCore,
		{ decor = true, CastShadow = false }
	)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		Kit.light(core, "Shaft", face)
	end
	shaft.Parent = m
	return Kit.structural(flush(folder))
end

return Stair
