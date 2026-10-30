-- Stair constructor: the monolithic board-formed U-stair in the void (west flight with a
-- sloped soffit you can walk under, landing, east flight solid to the floor), its glass
-- guards, the void's balustrade on the main floor and the light shaft between the flights.
-- All of it is structure, locked (Kit.structural), the light shaft's core with its lights.
-- Mirror of studio/build/Build/Stair.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Facade = require(script.Parent.Facade)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Stair = {}

-- A part spanning plan x0..x1 whose vertical cross-section is the band between two
-- parallel sloped lines over plan y: bottom line from (ya, zaBot) to (yb, zbBot), vertical
-- height h above it. The part is a box turned about plan x, so its ends are square to the
-- slope.
local function sloped(m, name, x0, x1, ya, zaBot, yb, zbBot, h, finish, opts)
	local run, rise = yb - ya, zbBot - zaBot
	local len = math.sqrt(run * run + rise * rise)
	local cosA = math.abs(run) / len
	local thick = h * cosA
	local cy, cz = (ya + yb) / 2, (zaBot + zbBot) / 2 + h / 2
	local p = Kit.boxAt(m, name, (x0 + x1) / 2, cy, cz, math.abs(x1 - x0), len, thick, 0, finish, opts)
	-- plan y runs along world -Z: the slope rises toward world -Z when zb > za for yb > ya
	local pitch = math.atan2(rise, run)
	p.CFrame = CFrame.new(Kit.world((x0 + x1) / 2, cy, cz)) * CFrame.Angles(pitch, 0, 0)
	return p
end

function Stair.stair(folder, name)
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
		Kit.box(m, "WestStep" .. k, w0, ya, top - (k == n and slab or riser), w1, yb, top, c)
	end
	local yLow = ly + tread
	sloped(m, "WestWaist", w0, w1, yLow, zL - slab, vy1, zM - riser - slab, slab, c)
	-- east flight: from the landing down to the lower floor, solid to the deck
	for k = 0, n - 1 do
		local top = zL - k * riser
		local ya = ly + k * tread
		Kit.box(m, "EastStep" .. k, e0, ya, zDeck, e1, ya + tread, top, c)
	end
	-- guards: glass on every open edge, outside the 12-wide flights. Sloped guards run from
	-- the west flight's soffit line (a riser and the waist below the nosings) up to
	-- BALUSTRADE_H above the nosings.
	local g = D.GLASS_T
	local foot = riser + slab
	local hGuard = foot + Plan.BALUSTRADE_H
	local guards = Instance.new("Model")
	guards.Name = "Guards"
	-- west flight nosings: zM at the slab edge down to zL + riser at yLow
	local westBot = function(y)
		return zM + (y - vy1) * riser / tread - foot
	end
	-- the west outer guard ends where its top meets the main floor; above that the slab edge
	-- and the void balustrade guard the flight
	local yWestEnd = vy1 - Plan.BALUSTRADE_H * tread / riser
	sloped(guards, "WestFlightOuter", w0 - g, w0, Plan.LANDING_N, westBot(Plan.LANDING_N), yWestEnd,
		westBot(yWestEnd), hGuard, P.Glass)
	sloped(guards, "WestFlightInner", w1, w1 + g, Plan.LANDING_N, westBot(Plan.LANDING_N), vy1, westBot(vy1), hGuard,
		P.Glass)
	-- east flight nosings: zL at yLow down to riser at the void edge (the guard's foot is
	-- inside the solid flight)
	local eastBot = function(y)
		return zL - (y - yLow) * riser / tread - foot
	end
	sloped(guards, "EastFlightInner", e0 - g, e0, Plan.LANDING_N, eastBot(Plan.LANDING_N), vy1, eastBot(vy1), hGuard,
		P.Glass)
	sloped(guards, "EastFlightOuter", e1, e1 + g, Plan.LANDING_N, eastBot(Plan.LANDING_N), vy1, eastBot(vy1), hGuard,
		P.Glass)
	-- landing edges: south (people walk under it to the bar), west, east, and across the
	-- slots between the shaft and each flight
	local zGuardTop = zL + Plan.BALUSTRADE_H
	Kit.box(guards, "LandingSouth", vx0 - g, vy0 - g, zL - slab, vx1 + g, vy0, zGuardTop, P.Glass)
	Kit.box(guards, "LandingWest", vx0 - g, vy0, zL - slab, vx0, Plan.LANDING_N, zGuardTop, P.Glass)
	Kit.box(guards, "LandingEast", vx1, vy0, zL - slab, vx1 + g, Plan.LANDING_N, zGuardTop, P.Glass)
	local sx0, sx1 = Plan.SHAFT[1], Plan.SHAFT[3]
	Kit.box(guards, "SlotWest", w1 + g, Plan.LANDING_N, zL, sx0, Plan.LANDING_N + g, zGuardTop, P.Glass)
	Kit.box(guards, "SlotEast", sx1, Plan.LANDING_N, zL, e0 - g, Plan.LANDING_N + g, zGuardTop, P.Glass)
	guards.Parent = m
	-- the void's balustrade on the main floor, on the slab outside the void, open at the
	-- top of the west flight
	local sd = D.SHOE_D / 2
	local zTop = zM + Plan.BALUSTRADE_H
	local rail = Instance.new("Model")
	rail.Name = "VoidBalustrade"
	Facade.balustrade(rail, "North", w1, vy1 + sd, vx1 + 2 * sd, vy1 + sd, zM, zTop)
	Facade.balustrade(rail, "East", vx1 + sd, vy0 - 2 * sd, vx1 + sd, vy1, zM, zTop)
	Facade.balustrade(rail, "South", vx0 - 2 * sd, vy0 - sd, vx1 + 2 * sd, vy0 - sd, zM, zTop)
	Facade.balustrade(rail, "West", vx0 - sd, vy0, vx0 - sd, vy1 + 2 * sd, zM, zTop)
	rail.Parent = m
	-- light shaft: a glass skin around a recessed glow core, lower floor to soffit, the core
	-- lighting out from each of its four sides
	local shaft = Instance.new("Model")
	shaft.Name = "LightShaft"
	local s = Plan.SHAFT
	local i = D.SHAFT_INSET
	Kit.box(shaft, "Skin", s[1], s[2], zDeck, s[3], s[4], Plan.Z_SOFFIT, F.ShaftSkin)
	local core = Kit.box(shaft, "Core", s[1] + i, s[2] + i, zDeck, s[3] - i, s[4] - i, Plan.Z_SOFFIT, F.ShaftCore,
		{ decor = true, CastShadow = false })
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		Kit.light(core, "Shaft", face)
	end
	shaft.Parent = m
	return Kit.structural(flush(folder))
end

return Stair
