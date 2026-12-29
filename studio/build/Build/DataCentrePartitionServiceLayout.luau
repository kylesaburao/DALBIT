--!strict
-- Services.blend transfer cassettes, metres. Each group of five straight
-- mains shares one wall cut. Both the outer plate and the individual glands
-- follow the routed centres, including the wider transverse equipment.
local Layout = require("./DataCentrePartitionLayout")
local Network = require("./DataCentreNetworkLayout")
local Crossings = require("./DataCentrePartitionCrossings")
local S = Network.Service
local ORDER = table.freeze({ S.Supply, S.A, S.Fibre, S.B, S.Return })
local STOCK = table.freeze({
	PlateWidth = 0.18,
	PlateHeight = 0.16,
	Margin = 0.15,
	Height = 0.51,
	Projection = 0.08, -- stop the bolted shoulder short of the transverse saddle
})
export type Lane = { id: string, station: number, height: number }
export type Cassette = { station: number, height: number, lanes: { Lane }, cut: Layout.Cut }

local function crossings(run: Layout.Run): { Lane }
	local lanes: { Lane } = {}
	for _, span in Network.build().spans do
		local a, b = span.a, span.b
		local near = if run.alongU then a.v else a.u
		local far = if run.alongU then b.v else b.u
		local x = if run.alongU then a.u else a.v
		if x < run.lo or x > run.hi or a.h > Layout.Top or a.h < 0 then
			continue
		end
		if math.min(near, far) >= run.line or math.max(near, far) <= run.line then
			continue
		end
		local reach = Layout.HalfDepth + STOCK.Projection
		assert(span.main and a.h == b.h, "Partition requires a branch gland: " .. run.name)
		assert(
			math.min(near, far) + reach < run.line and math.max(near, far) - reach > run.line,
			"Fitting inside sleeve"
		)
		table.insert(lanes, { id = span.id, station = x, height = a.h })
	end
	table.sort(lanes, function(a, b)
		return a.station < b.station
	end)
	return lanes
end

local function cassettes(run: Layout.Run): { Cassette }
	local result: { Cassette } = {}
	local lines = crossings(run)
	assert(#lines % #ORDER == 0, "Incomplete service group at " .. run.name)
	for i = 1, #lines, #ORDER do
		local height = lines[i].height
		local lanes: { Lane } = {}
		for j, id in ORDER do
			local line = lines[i + j - 1]
			assert(line.id == id and line.height == height, "Misaligned service group at " .. run.name)
			table.insert(lanes, line)
		end
		local side = STOCK.Margin + STOCK.PlateWidth / 2
		local lo = lanes[1].station - side
		local hi = lanes[#lanes].station + side
		assert(lo >= run.lo and hi <= run.hi, "Service frame exceeds " .. run.name)
		local cut = { lo = lo, hi = hi, bottom = height - STOCK.Height / 2, top = height + STOCK.Height / 2 }
		table.insert(result, { cut = cut, station = (lo + hi) / 2, height = height, lanes = lanes })
	end
	return result
end

local function cuts(run: Layout.Run): { Layout.Cut }
	local result: { Layout.Cut } = {}
	for _, group in cassettes(run) do
		table.insert(result, group.cut)
	end
	return result
end

-- These continuations receive hardware only where the graph crosses.
return table.freeze({ cuts = cuts, cassettes = cassettes, Stock = STOCK, extensions = Crossings.runs })
