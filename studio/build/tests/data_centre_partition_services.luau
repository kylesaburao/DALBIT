--!strict
-- luau studio/build/tests/data_centre_partition_services.luau
-- Check the wall cuts against the actual network, independently of the group builder.
local Layout = require("../Build/DataCentrePartitionLayout")
local Services = require("../Build/DataCentrePartitionServiceLayout")
local Network = require("../Build/DataCentreNetworkLayout")
local Crossings = require("../Build/DataCentrePartitionCrossings")
local graph = Network.build()
local runs = table.clone(Layout.runs)
table.move(Crossings.runs, 1, #Crossings.runs, #runs + 1, runs)
local penetrated: { [Network.Span]: boolean } = {}
local groups, covered = 0, 0
for _, run in runs do
	local cuts = Services.cuts(run)
	local cassettes = Services.cassettes(run)
	assert(#cuts == #cassettes, run.name)
	local found: { [Services.Lane]: boolean } = {}
	for _, s in graph.spans do
		local p, q = s.a, s.b
		local x, a, b = p.u, p.v, q.v
		if not run.alongU then
			x, a, b = p.v, p.u, q.u
		end
		if (a - run.line) * (b - run.line) >= 0 or x < run.lo or x > run.hi or p.h > Layout.Top then
			continue
		end
		local matched = false
		for _, group in cassettes do
			for _, lane in group.lanes do
				if x == lane.station and p.h == lane.height and lane.id == s.id then
					assert(not found[lane] and not matched and s.main, "Duplicate penetration")
					assert(not penetrated[s], "Service registered across two adjoining wall sections")
					penetrated[s] = true
					found[lane], matched = true, true
					covered += 1
				end
			end
		end
		assert(matched, "Missing service " .. s.id .. " at " .. run.name)
	end
	for i, group in cassettes do
		local cut = cuts[i]
		assert(cut.lo >= run.lo and cut.hi <= run.hi and cut.top <= Layout.Top, run.name)
		for _, gate in run.gates do
			if cut.hi > gate.station - Layout.header(run, -1) and cut.lo < gate.station + Layout.header(run, 1) then
				assert(cut.top < gate.floor or cut.bottom > gate.head + Layout.Drive, "Portal overlap " .. gate.code)
			end
		end
		for _, lane in group.lanes do
			assert(found[lane], "Unused sleeve " .. lane.id)
			assert(
				lane.station - Services.Stock.PlateWidth / 2 > cut.lo
					and lane.station + Services.Stock.PlateWidth / 2 < cut.hi,
				"Gland outside frame"
			)
			assert(
				lane.height - Services.Stock.PlateHeight / 2 > cut.bottom
					and lane.height + Services.Stock.PlateHeight / 2 < cut.top,
				"Gland outside frame"
			)
		end
		groups += 1
	end
end
print("PASS", groups, "cassettes", covered, "sleeved mains")
