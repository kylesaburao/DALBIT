--!strict
-- Atmospheric rounds in GUST upper-grid metres. Each end has a separate
-- sight line. The house wardrobe is read only, including shared shoe pairs.
local Looks = require("./HouseLookData")

local Visits = require("./DataCentreVisits")
local Rounds = {}
export type Stop = { u: number, v: number, h: number, aimU: number, aimV: number }
export type Station = { front: Stop, across: Stop?, command: Stop? }
export type Round = {
	pool: Visits.Pool,
	stations: { number },
	station: (number, number) -> Station,
	look: typeof(Looks.CUSTOMERS[1]),
	stops: { Stop },
	gesture: number,
	pause: number,
}
type Layout = typeof(require(game:GetService("ServerStorage").DalbitBuild.Build.DataCentreLayout))
type Displays = typeof(require(game:GetService("ServerStorage").DalbitBuild.Build.DataCentreKitOperations))

local EAST_RUN = 26 -- first short row just south of the east stair apron
Rounds.EAST_RUN = EAST_RUN
local CABINET_OFFSET = 2.5 -- cabinets two and seven relative to the row centre, in pitches
local SCREEN_DISTANCE = 1.24 -- metres back from the display, between sill and settees
local SCREEN_STEP = 1.2 -- stay between the two seating groups
local COOLING_STEP = 1.2 -- stand off the glass and keep to its southern panels
local PANELS = table.freeze({ 0, 0.25, 0.75, 1 })
local CABINETS = table.freeze({ 0, 0.2, 0.4, 0.6, 0.8, 1 })
local TABLET = "Tablet"

local function customer(name: string)
	for _, look in Looks.CUSTOMERS do
		if look.name == name then
			return look
		end
	end
	error("DataCentreStaff: missing wardrobe source " .. name)
end

local function outfit(role: string, base: string, hair: string, boots: boolean, tablet: boolean)
	local look = table.clone(customer(base))
	look.name = role
	look.hair = customer(hair).hair
	if boots then
		look.shoes = Looks.STAFF.Kitchen[1].shoes
	end
	if tablet then
		look.garments = { TABLET }
	end
	return look
end

-- A walk skips the last two stations. Reserve the centre for the
-- supervisor's sight line through the gap between dispatch monitors.
function Rounds.nextStation(
	round: Round,
	card: Visits.Card,
	current: number,
	previous: number?,
	draw: (number) -> number
): number
	if card[1].command then
		return 0.5
	end
	local choices: { number } = {}
	for _, at in round.stations do
		if at ~= current and at ~= previous then
			table.insert(choices, at)
		end
	end
	return choices[draw(#choices)]
end

function Rounds.make(plan: Layout, displays: Displays, pitch: number, anim: { [string]: number }): { Round }
	local origin = plan.gallery_origin
	local wall = displays.WallX + displays.WallDepth / 2 + displays.WallRelief
	local face = wall + displays.CaseDepth + displays.DisplayDepth / 2
	local function screen(side: number): Stop
		return {
			u = face + SCREEN_DISTANCE,
			v = origin[2] + side * SCREEN_STEP,
			h = origin[3],
			aimU = face,
			aimV = origin[2] + side * (displays.CaseOffset - displays.CaseSpan / 4),
		}
	end

	local function displaysAt(at: number, side: number): Station
		local sign = if at == 0.5 then side elseif at < 0.5 then -1 else 1
		local front, across = screen(sign), screen(-sign)
		front.v = origin[2] + (2 * at - 1) * SCREEN_STEP
		front.aimV += side * displays.CaseSpan / 12
		across.v = front.v
		local command = nil
		if at == 0.5 then
			command = table.clone(front)
			command.aimU, command.aimV = origin[1], origin[2]
		end
		return { front = front, across = across, command = command }
	end

	local row = plan.rows[EAST_RUN]
	local function cabinet(side: number): Stop
		local u = (row[1] + row[3]) / 2 + side * CABINET_OFFSET * pitch
		return { u = u, v = plan.targets.stair_east[2], h = 0, aimU = u, aimV = row[4] }
	end

	local cooling = plan.plant.Cooling
	local function panel(step: number): Stop
		local v = cooling[1][2] + step * COOLING_STEP
		return { u = cooling[3][1] + COOLING_STEP, v = v, h = 0, aimU = cooling[3][1], aimV = v }
	end

	-- Seconds at each station before adding a random reading interval.
	return {
		{
			look = outfit("OperationsSupervisor", "Priya", "Yuna", false, true),
			pool = Visits.Operations,
			stations = PANELS,
			station = displaysAt,
			stops = { screen(-1), screen(1) },
			gesture = anim.Tablet,
			pause = 9,
		},
		{
			look = outfit("RackTechnician", "Joonho", "Seungmin", true, false),
			pool = Visits.Racks,
			stations = CABINETS,
			station = function(at: number, side: number): Station
				local front = cabinet(1 - 2 * at)
				front.aimU += side * pitch / 3
				return { front = front }
			end,
			stops = { cabinet(1), cabinet(-1) },
			gesture = anim.LiftLoad,
			pause = 6,
		},
		{
			look = outfit("FacilitiesInspector", "Seojun", "Donghyun", true, true),
			pool = Visits.Facilities,
			stations = PANELS,
			station = function(at: number, side: number): Station
				local front = panel(1 + 2 * at)
				front.aimV += side * COOLING_STEP / 3
				return { front = front }
			end,
			stops = { panel(1), panel(3) },
			gesture = anim.Tablet,
			pause = 7,
		},
	}
end

return table.freeze(Rounds)
