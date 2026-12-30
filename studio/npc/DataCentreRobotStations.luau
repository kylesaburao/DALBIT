--!strict
-- Machine-floor inspection roster. Row and cabinet are one-based drawing
-- addresses. The service face is +V and the arm follows the optical tags.
local Rounds = require("./DataCentreStaffRounds")
local Stations = {}

type Layout = typeof(require(game:GetService("ServerStorage").DalbitBuild.Build.DataCentreLayout))
type Racks = typeof(require(game:GetService("ServerStorage").DalbitBuild.Build.DataCentreKitRacks))
export type Station = {
	row: number,
	cabinet: number,
	hall: number,
	u: number,
	v: number,
	middle: number,
	shoulderX: number,
}

local STANDOFF = 0.75 -- metres off the finished aisle line
local NW, NE, SW, SE = 1, 2, 3, 4 -- hall numbers on the partition signs
local ROW = table.freeze({
	EastStair = Rounds.EAST_RUN,
	WestStair = 25,
	WestPower = 81,
	EastPower = 84,
	EastConsole = 36,
	WestConsole = 35,
	WestPromenade = 68,
	EastCore = 66,
	EastCrossAisle = 37,
	Cooling = 34,
	NorthWestPier = 94,
	NorthEastPier = 96,
})

function Stations.make(plan: Layout, racks: Racks): { Station }
	local function at(index: number, cabinet: number, hall: number): Station
		local row, count = plan.rows[index], plan.counts[index]
		assert(cabinet >= 1 and cabinet <= count, `No cabinet {cabinet} on {racks.id(index)}`)
		local run = racks.run(row, count)
		return {
			row = index,
			cabinet = cabinet,
			hall = hall,
			u = run.start + (cabinet - 0.5) * racks.Pitch,
			v = row[4] + STANDOFF,
			middle = run.middle,
			shoulderX = racks.TagU,
		}
	end

	-- Interleave halls for the stagger. Use the lit cabinet in each
	-- opening onto a wider aisle, with B10 beside the technician.
	return {
		at(ROW.EastStair, 1, SE),
		at(ROW.WestStair, 5, SW),
		at(ROW.WestPower, 3, NW),
		at(ROW.EastPower, 5, NE),
		at(ROW.EastConsole, 9, SE),
		at(ROW.WestConsole, 13, SW),
		at(ROW.WestPromenade, 12, NW),
		at(ROW.EastCore, 6, NE),
		at(ROW.EastCrossAisle, 9, SE),
		at(ROW.Cooling, 11, SW),
		at(ROW.NorthWestPier, 13, NW),
		at(ROW.NorthEastPier, 17, NE),
	}
end

return table.freeze(Stations)
