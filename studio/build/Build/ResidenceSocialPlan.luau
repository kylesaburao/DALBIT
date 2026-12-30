--!strict
-- R031 formal rooms. The table, chairs and place settings use the same
-- local axes as the paired ceiling lanterns. All dimensions in metres.
local R = require("./ResidenceRooms").byId
local dining = table.freeze({ u = R.S02.u0 + 8.3, v = R.S02.v1 - 10.2, yaw = 45, length = 5.4, width = 1.55 })
local salon = table.freeze({ u = R.S01.u0 + 6.9, v = R.S01.v0 + 9.2, sofa = 4.9, offset = 2.28 })
local bar = table.freeze({ u = R.S03.u0 + 2.16, v = R.S03.v0 + 6.2, length = 4.2, top = 1.08 })
local lounge = table.freeze({ u = (R.S03.u0 + R.S03.u1) / 2, v = R.S03.v1 - 3.13, yaw = 12 })
local cinema = table.freeze({
	u = (R.S04.u0 + R.S04.u1) / 2,
	face = R.S04.v1 - 1,
	size = 1.15,
	offset = -0.58,
	pitch = 1.56,
	rows = table.freeze({ 3.8, 6.71 }),
})
local guest = table.freeze({ u = R.Q01.u0 + 3.7, v = R.Q01.v0 + 9 })
local studio = table.freeze({ u = R.Q02.u1 - 5.45, v = R.Q02.v1 - 5.91 })
local island = table.freeze({ u = R.S05.u1 - 5.5, v = R.S05.v0 + 3.5 })

export type Place = {
	x: number,
	y: number,
	yaw: number,
	w: number,
	d: number,
	head: boolean,
	matX: number,
	matY: number,
}

-- Leave a clear kneehole to the table edge and return the end settings
-- inside the rail to clear the brass chargers on the long sides.
local places: { Place } = {}
local function place(x: number, y: number, yaw: number, w: number, d: number, head: boolean)
	local nx, ny = -math.sin(math.rad(yaw)), math.cos(math.rad(yaw))
	local inset = 0.29
	local reach = d / 2 + 0.19
	table.insert(
		places,
		table.freeze({
			x = x - nx * reach,
			y = y - ny * reach,
			yaw = yaw,
			w = w,
			d = d,
			head = head,
			matX = x + nx * inset,
			matY = y + ny * inset,
		})
	)
end
for _, side in { -1, 1 } do
	for index = -2, 2 do
		place(
			index * (dining.length - 1.8) / 4,
			side * dining.width / 2,
			if side > 0 then 180 else 0,
			0.68,
			0.68,
			false
		)
	end
	place(side * dining.length / 2, 0, side * 90, 0.72, 0.72, true)
end
-- Direct children in the saved fit-out. The loose Surface parts also
-- include ceiling lights, so match each course by its measured plan size.
export type Child = { name: string, w: number, d: number }
type Match = { name: string, count: number, w: number?, d: number? }
local function course(w: number, d: number, count: number?): Match
	return table.freeze({ name = "Surface", count = count or 1, w = w, d = d })
end
local function furnishings(name: string, count: number): Match
	return table.freeze({ name = name, count = count })
end
local SOFAS = furnishings("Sofa", 2)
local TABLE = furnishings("Table", 1)
local BED = "GuestBed"
local allocations: { [string]: { Match } } = table.freeze({
	S01 = table.freeze({ SOFAS, TABLE, course(8.4, 7), course(8.16, 6.76) }),
	S02 = table.freeze({
		TABLE,
		furnishings("Chair", 12),
		course(7.6, 4.9),
		course(7.36, 4.66),
		furnishings("Suspension", 2),
		course(3.6, 0.24),
		course(3.52, 0.17),
	}),
	S03 = table.freeze({ SOFAS, course(4.95, 4.4), course(4.71, 4.16) }),
	S04 = table.freeze({ course(4.78, 6.48), course(4.54, 6.24), course(0.89, 0.15, 6) }),
	Q01 = table.freeze({ furnishings("Sofa", 1) }),
	[BED] = table.freeze({ course(3.85, 2.68), course(3.61, 2.44) }),
})

local function replacements(id: string, children: { Child }, tolerance: number): { number }
	local matches: { number } = {}
	if allocations[id] == nil then
		return matches
	end
	for _, expected in allocations[id] do
		local count = 0
		for i, child in children do
			if
				child.name == expected.name
				and (expected.w == nil or math.abs(child.w - expected.w) <= tolerance)
				and (expected.d == nil or math.abs(child.d - expected.d) <= tolerance)
			then
				table.insert(matches, i)
				count += 1
			end
		end
		assert(
			count == expected.count,
			`ResidenceSocial {id}: expected {expected.count} {expected.name} {expected.w} x {expected.d}, found {count}`
		)
	end
	return matches
end

return table.freeze({
	replacements = replacements,
	bedName = BED,
	salon = salon,
	dining = dining,
	collection = table.freeze({
		name = "Tide",
		pitch = 4.14,
		stone = 0.09,
		depth = 0.032,
		width = 2.9,
		base = 0.8,
		top = 2.86,
	}),
	places = table.freeze(places),
	bar = bar,
	lounge = lounge,
	cinema = cinema,
	guest = guest,
	guestSofa = table.freeze({ u = R.Q01.u0 + 2.6, v = R.Q01.v0 + 1.43, width = 3.55, depth = 0.93, places = 3 }),
	studio = studio,
	island = island,
	matWidth = 0.64,
	matDepth = 0.43,
})
