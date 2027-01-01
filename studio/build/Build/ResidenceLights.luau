--!strict
-- Warm local background illumination. The room owners place the individual
-- reading lamps, task lights and picture lights independently of this layer.
local N = require("./ResidenceNative")
local Plan = require("./ResidenceLightPlan")
local Kit, P, M = N.Kit, N.P, N.MetresPerStud
local LINE = Kit.Detail.BRASS_LINE_D * M
local EDGE = Kit.Detail.BRASS_LINE * M
local TRIM = table.freeze({ decor = true })
local PRESET = "Soffit"

local function fit(parent: Instance, s: Plan.Station)
	local function disc(name: string, bottom: number, top: number, radius: number, finish: N.Finish)
		return N.cylinder(parent, name, s.u, s.v, bottom, top, radius, finish, TRIM)
	end
	local h, r = s.h, s.radius
	local crown = h + 2 * LINE
	if s.top - h > r then
		local shoulder = crown + r
		disc("Rose", s.top - EDGE, s.top, r / 2, P.Fin)
		disc("Stem", shoulder + LINE, s.top - EDGE, LINE, P.Brass)
		disc("Cap", shoulder, shoulder + LINE, r, P.Fin)
		disc("Hanji", crown, shoulder, r - LINE, P.Fabric)
	else
		disc("Bezel", crown, s.top, r - LINE, P.Fin)
	end
	disc("Rim", h + LINE, crown, r, P.Brass)
	local lens = disc("Opal", h, h + LINE, r - LINE, P.Glow)
	-- Local X points up on Kit cylinders. Leave the glass below all
	-- trim and retain shadowing so the fill stops at the room shell.
	local light = Kit.light(lens, PRESET, Enum.NormalId.Left)
	light.Range = s.reach / M
	light.Angle = Plan.angle
end

local HALL = table.freeze({ Arrival = true, Balcony = true, GrandHall = true })
local function groupLights(parent: Instance, group: Plan.Group)
	local model, flush = Kit.chunk(group.name)
	for _, station in group.stations do
		fit(model, station)
	end
	flush(parent)
end

local function hall(parent: Instance)
	for _, group in Plan.make(N.Plan, LINE, EDGE) do
		if HALL[group.name] then
			groupLights(parent, group)
		end
	end
end
local function build(parent: Instance)
	for _, group in Plan.make(N.Plan, LINE, EDGE) do
		groupLights(parent, group)
	end
end
return table.freeze({ build = build, hall = hall, retained = HALL })
