--!strict
-- Hall.blend, collection P. Absolute station along +U or +V, elevations
-- above the machine floor in metres. Positive face is local +V after yaw.
local Plan = require("./DataCentreLayout")

export type Gate = { code: string, station: number, floor: number, head: number }
export type Run = {
	name: string,
	alongU: boolean,
	line: number,
	lo: number,
	hi: number,
	gates: { Gate },
	positive: string,
	negative: string,
	slideSouth: boolean?,
}
export type Cut = { lo: number, hi: number, bottom: number, top: number }

local walk = Plan.walkwayLevels.top
local axis = 2.21 -- keep the service aisle west of the two short screens
local Layout = {
	Top = 8,
	HalfDepth = 0.15,
	HalfOpening = 2, -- jamb outside
	HalfClear = 1.8,
	HalfPortal = 3.8, -- includes both pocket backs
	HalfHeader = 4.14, -- belt drive projects past the pocket
	Soffit = 3.35, -- transition above rack ends
	Drive = 0.25,
}

local function gate(code: string, station: number, floor: number): Gate
	local clearance = if floor == 0 then 3.45 else 2.35
	return table.freeze({ code = code, station = station, floor = floor, head = floor + clearance })
end

-- On the positive face the sign points through to the negative side, and vice versa.
local nw, ne, sw, se = "01", "02", "03", "04"
local inner, outer = 11.6, 60
local first, transfer, last = 20.25, 26.55, 47.4
local runs: { Run } = {
	{
		name = "East",
		alongU = true,
		line = 0,
		lo = inner,
		hi = outer,
		positive = ne,
		negative = se,
		gates = { gate("E01", first, walk), gate("E02", transfer, 0), gate("E03", last, walk) },
	},
	{
		name = "West",
		alongU = true,
		line = 0,
		lo = -outer,
		hi = -inner,
		positive = nw,
		negative = sw,
		gates = { gate("W03", -last, walk), gate("W02", -transfer, 0), gate("W01", -first, walk) },
	},
	{
		name = "North",
		alongU = false,
		line = axis,
		lo = 21.18,
		hi = 40.6,
		positive = nw,
		negative = ne,
		gates = { gate("N01", 28.6, walk) },
	},
	{
		name = "South",
		slideSouth = true,
		alongU = false,
		line = axis,
		lo = -39.02,
		hi = -30.75,
		positive = sw,
		negative = se,
		gates = { gate("S01", -32.75, walk) },
	},
}
for _, run in runs do
	table.freeze(run.gates)
	table.freeze(run)
end
Layout.runs = table.freeze(runs)

function Layout.uv(run: Run, station: number, offset: number): (number, number)
	if run.alongU then
		return station, run.line + offset
	end
	return run.line - offset, station
end

-- The stair terminates at the north jamb of the south gate. Its one
-- full-width leaf and the drive both retract toward decreasing station.
function Layout.single(run: Run): boolean
	return run.slideSouth == true
end

function Layout.pocket(run: Run, side: number): number
	if not Layout.single(run) then
		return Layout.HalfPortal
	end
	return if side < 0 then Layout.HalfPortal + Layout.HalfClear else Layout.HalfOpening
end

function Layout.header(run: Run, side: number): number
	if not Layout.single(run) then
		return Layout.HalfHeader
	end
	return if side < 0 then Layout.HalfHeader + Layout.HalfClear else Layout.HalfOpening
end

function Layout.destination(run: Run, face: number): string
	return if face > 0 then run.negative else run.positive
end

return table.freeze(Layout)
