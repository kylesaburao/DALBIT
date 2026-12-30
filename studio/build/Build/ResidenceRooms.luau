--!strict
-- R031 plan_geometry.json, upper GUST metres. A01–05 belong to ResidenceLayout.
-- B suffixes subdivide A07 and H06. Four nested allocations have no independent
-- walls in the master and use the detail sheets for their interior limits.
export type Polygon = { { number } }
export type Room = {
	id: string,
	group: string,
	poly: Polygon,
	u0: number,
	v0: number,
	u1: number,
	v1: number,
	subspace: boolean,
	ceiling: number,
}
export type Opening = { u: number, v: number, axis: "h" | "v", width: number }

local byId: { [string]: Room } = {}
local list: { Room } = {}
local openings: { Opening } = {}
local PRIVATE, GUEST, SOCIAL, SERVICE, WELLNESS = "private", "guest", "social", "service", "wellness"
local STANDARD, TALL = 3.6, 4.5 -- clear heights under the serviced and living-room ceilings
local SUPPORT, BATH, STUDY = 3, 3.2, 3.4
local GLASS_U, GLASS_V = 63.675, 47.925
local END_U, END_V = 50.195, 34.445
local function outline(u: number, v: number, endU: number, endV: number): Polygon
	local points = {
		{ -endU, -v },
		{ endU, -v },
		{ u, -endV },
		{ u, endV },
		{ endU, v },
		{ -endU, v },
		{ -u, endV },
		{ -u, -endV },
	}
	for _, p in points do
		table.freeze(p)
	end
	return table.freeze(points)
end
local glass = outline(GLASS_U, GLASS_V, END_U, END_V)
-- Surveyed inside faces of GUST tier three, used for finished returns.
local INNER_U, INNER_V, DIAGONAL = 63.6, 47.85, 97.995
local function rect(u0: number, v0: number, u1: number, v1: number): Polygon
	return { { u0, v0 }, { u1, v0 }, { u1, v1 }, { u0, v1 } }
end
local function room(id: string, group: string, poly: Polygon, ceiling: number?, subspace: boolean?)
	local u0, v0, u1, v1 = math.huge, math.huge, -math.huge, -math.huge
	for _, p in poly do
		u0, v0 = math.min(u0, p[1]), math.min(v0, p[2])
		u1, v1 = math.max(u1, p[1]), math.max(v1, p[2])
		if not table.isfrozen(p) then
			table.freeze(p)
		end
	end
	local entry: Room = {
		id = id,
		group = group,
		poly = table.freeze(poly),
		u0 = u0,
		v0 = v0,
		u1 = u1,
		v1 = v1,
		ceiling = ceiling or STANDARD,
		subspace = subspace == true,
	}
	byId[id] = table.freeze(entry)
	table.insert(list, entry)
end

-- The private and formal corners mirror across the principal U axis.
local primary = { { 47.5, 29.153846153846153 }, { 52, 25 }, { GLASS_U, 25 }, glass[4], glass[5], { 47.5, GLASS_V } }
local dining: Polygon = {}
for i = #primary, 1, -1 do
	local p = primary[i]
	table.insert(dining, { p[1], -p[2] })
end
local sleep = {
	{ 60.18769119345812, 37.93230880654188 },
	{ 53.68230880654188, 44.43769119345812 },
	{ 47.5, 38.25538238691624 },
	{ 47.5, 34.63938674518403 },
	{ 52.19738456605013, 29.942002179133894 },
}

room("P01", PRIVATE, rect(28.8, 3, 36.5, 10.5))
room("P15", SERVICE, rect(28.8, 10.5, 36.5, 19.5))
room("P11", PRIVATE, rect(18, 23.6, 29, 31), STUDY)
room("P12", PRIVATE, rect(29, 23.6, 36.5, 31))
room("P08", PRIVATE, rect(18, 38.8, 27, 44.4), BATH)
room("P09", PRIVATE, rect(18, 33.2, 27, 38.8), BATH)
room("P10", PRIVATE, rect(29.2, 33.2, 36.5, 44.4), BATH)
room("P13", PRIVATE, rect(-11.2, 28.5, -3, 44.4), STUDY)
room("P14", PRIVATE, rect(3, 28.5, 11.2, 44.4), STUDY)
room("P02", PRIVATE, rect(47.5, 7, GLASS_U, 19), TALL)
room("P04", PRIVATE, rect(47.5, 19, 55.3, 25), TALL)
room("P03", PRIVATE, rect(55.3, 19, GLASS_U, 25), TALL)
room("P05", PRIVATE, primary)
-- Fit the reading setting against the straight return and the foyer between
-- the diagonal entry and the chamber, retaining the clipped column court.
room("P06", PRIVATE, rect(59, 26, GLASS_U, 31), STANDARD, true)
room("P07", PRIVATE, { primary[1], primary[2], sleep[5], sleep[4] }, STANDARD, true)
room("Q01", GUEST, rect(-60, 17, -47.5, 30))
room("Q04", GUEST, { { -47.5, 30 }, { -47.5, 44.4 }, { -48, 44.4 }, { -60, 32.4 }, { -60, 30 } })
room("Q02", GUEST, { { -36.5, 28.5 }, { -18, 28.5 }, { -18, 44.4 }, { -28.5, 44.4 }, { -28.5, 34 }, { -36.5, 34 } })
room("Q03", GUEST, rect(-36.5, 9, -28.8, 23.6))
room("Q05", GUEST, rect(-60, 3, -47.5, 17))
room("A07", SOCIAL, rect(28.8, -7, 36.5, -3))
room("A07B", SOCIAL, rect(36.5, -7, 39.5, -3))
room("A06", "circulation", rect(50, -7, GLASS_U, 7), TALL)
room("S01", SOCIAL, rect(47.5, -25, GLASS_U, -7), TALL)
room("S02", SOCIAL, dining, TALL)
room("S03", SOCIAL, rect(28.8, -21.6, 36.5, -7), 3.3)
room("S04", SOCIAL, rect(-36.5, -13, -28.8, -3))
room("S05", SERVICE, rect(19.5, -28, 36.5, -21.6))
room("S06", SERVICE, rect(28.8, -39, 36.5, -31))
room("S07", SERVICE, rect(19.5, -39, 28.8, -31))
room("W01", WELLNESS, { { -52.4, -40 }, { -31.5, -40 }, { -31.5, -24 }, { -60, -24 }, { -60, -32.4 } }, 5.4)
room("W02", WELLNESS, rect(-60, -24, -47.5, -3), 4.2)
room(
	"W03",
	WELLNESS,
	{ { -39.5, -24 }, { -31.5, -24 }, { -31.5, -21.6 }, { -28.8, -21.6 }, { -28.8, -16 }, { -39.5, -16 } }
)
room("W04", WELLNESS, rect(-33.2, -21.6, -28.8, -19.2), STANDARD, true)
room("W05", WELLNESS, rect(-39.2, -23.7, -36, -20.5), STANDARD, true)
room("W06", WELLNESS, rect(-28.8, -28, -18, -21.6))
room("H01", SERVICE, rect(-11.2, -28, -3, -23.6), SUPPORT)
room("H02", SERVICE, rect(3, -39, 11.2, -31), SUPPORT)
room("H03", SERVICE, rect(19.5, -44.4, 28.8, -39), SUPPORT)
room("H04", SERVICE, rect(3, -44.4, 11.2, -39), SUPPORT)
room("H05", SERVICE, rect(28.8, -44.4, 36.5, -39), SUPPORT)
room("H06", SERVICE, rect(-36.5, -16, -28.8, -13), SUPPORT)
room("H06B", SERVICE, rect(-28.8, -35, -18, -31), SUPPORT)
room(
	"H07",
	SERVICE,
	{ { -36.5, -44.4 }, { -18, -44.4 }, { -18, -35 }, { -31.5, -35 }, { -31.5, -40 }, { -36.5, -40 } },
	SUPPORT
)
room("H08", SERVICE, rect(-28.8, -31, 36.5, -28), TALL)
room("H09", SERVICE, rect(-36.5, 34, -28.5, 44.4), SUPPORT)
room("H10", SERVICE, rect(-11.2, -44.4, -3, -34), SUPPORT)

-- Master symbols plus the study connection and both bath doors. The shell
-- resolves wall crossings and applies the minimum width to these centres.
local function door(u: number, v: number, axis: "h" | "v", width: number)
	table.insert(openings, table.freeze({ u = u, v = v, axis = axis, width = width }))
end
door(47.5, 8.4, "v", 1.8)
door(47.5, 23.1, "v", 1.6)
door(47.5, 31.9, "v", 1.6)
door(32.65, 3, "h", 1.5)
door(36.5, 6.8, "v", 1.6)
door(27, 36, "v", 1.2)
door(27, 41.5, "v", 1.2)
door(36.5, 28, "v", 1.6)
door(18, 26, "v", 1.6)
door(3, 32, "v", 1.4)
door(-3, 32, "v", 1.4)
door(-47.5, 23, "v", 1.4)
door(-28.8, 16, "v", 1.5)
door(-22.5, 28.5, "h", 1.5)
door(47.5, -18, "v", 2)
door(47.5, -29.5, "v", 1.5)
door(36.5, -18, "v", 1.8)
door(36.5, -24.8, "v", 1.5)
door(32, -28, "h", 1.5)
door(32, -31, "h", 1.5)
door(23, -31, "h", 1.5)
door(-28.8, -8, "v", 1.4)
door(-39.5, -19.85, "v", 1.2)
door(-34.4, -24, "h", 1.4)
door(-47.5, -9, "v", 1.6)
door(-7.1, -34, "h", 1.5)
door(-36.5, 40, "v", 1.5)
door(-30.15, -35, "h", 1.4)
door(3, -35, "v", 1.4)
door(3, -41.5, "v", 1.4)
door(19.5, -41.5, "v", 1.4)
door(36.5, -41.5, "v", 1.4)
door(38, -3, "h", 1.6)
door(36.5, -5, "v", 1.35)
door(-5.5, -28, "h", 1.5)
door(0, 23.6, "h", 2.4)
door(29.2, 42.1, "v", 1.35)
door(36.5, 42.1, "v", 1.35)

return table.freeze({
	list = table.freeze(list),
	byId = table.freeze(byId),
	openings = table.freeze(openings),
	sleep = table.freeze(sleep),
	glass = glass,
	innerGlass = outline(INNER_U, INNER_V, DIAGONAL - INNER_V, DIAGONAL - INNER_U),
	wall = 0.18,
	doorHead = 2.7,
	doorMin = 1.8,
	galleryCeiling = TALL,
})
