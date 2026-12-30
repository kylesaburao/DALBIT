--!strict
-- Atmospheric rounds in GUST upper-grid metres. Each end has a separate
-- sight line. The house wardrobe is read only, including shared shoe pairs.
local Looks = require("./HouseLookData")

local Rounds = {}
export type Stop = { u: number, v: number, h: number, aimU: number, aimV: number }
export type Round = {
	look: typeof(Looks.CUSTOMERS[1]),
	stops: { Stop },
	gesture: number,
	pause: number,
}
type Layout = typeof(require(game:GetService("ServerStorage").DalbitBuild.Build.DataCentreLayout))
type Displays = typeof(require(game:GetService("ServerStorage").DalbitBuild.Build.DataCentreKitOperations))

local EAST_RUN = 26 -- first short row just south of the east stair apron
local CABINET_OFFSET = 2.5 -- cabinets two and seven relative to the row centre, in pitches
local SCREEN_DISTANCE = 1.24 -- metres back from the display, between sill and settees
local SCREEN_STEP = 1.2 -- stay between the two seating groups
local COOLING_STEP = 1.2 -- stand off the glass and keep to its southern panels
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
			stops = { screen(-1), screen(1) },
			gesture = anim.Tablet,
			pause = 9,
		},
		{
			look = outfit("RackTechnician", "Joonho", "Seungmin", true, false),
			stops = { cabinet(1), cabinet(-1) },
			gesture = anim.LiftLoad,
			pause = 6,
		},
		{
			look = outfit("FacilitiesInspector", "Seojun", "Donghyun", true, true),
			stops = { panel(1), panel(3) },
			gesture = anim.Tablet,
			pause = 7,
		},
	}
end

return table.freeze(Rounds)
