--!strict
-- R031 domestic furniture centres and finished tops, upper GUST metres.
-- Bed depth runs inward from the chamfer. Preserve the entire centre strip
-- between the foot and the glass, including the approach to each chair.
local Rooms = require("./ResidenceRooms")
local A, B = Rooms.sleep[1], Rooms.sleep[2]
local LIVING = Rooms.byId.P02
local FOOT, LENGTH = 5.65, 2.2
local BREAKFAST_WIDTH = 2.1
local STUDIO_DESK = 40.6
local SOFA_WIDTH = 4
local SOFA_U = 53.8

local Plan = {
	deskHeight = 0.75,
	counter = 0.9,
	living = table.freeze({
		u = SOFA_U,
		v = 13.8,
		width = SOFA_WIDTH,
		depth = 1.1,
		places = 4,
		windowU = LIVING.u1 - 1.62,
		windowV = 16.4,
		windowWidth = 2.48,
		windowDepth = 0.96,
		windowTableV = 14.75,
		windowTableTop = 0.42,
		windowTableSize = 0.59,
		endSize = 0.66,
		tableU = 54,
		tableV = 11.9,
		tableTop = 0.36,
		lampU = SOFA_U - SOFA_WIDTH / 2 - 0.48,
		endU = SOFA_U + SOFA_WIDTH / 2 + 0.56,
	}),
	breakfast = table.freeze({
		u = 59,
		v = 21.7,
		width = BREAKFAST_WIDTH,
		depth = 1,
		pitch = BREAKFAST_WIDTH / 3,
		matWidth = 0.58,
		matDepth = 0.39,
		settingOffset = 0.27,
		teaU = Rooms.byId.P03.u0 + 0.82,
		teaV = Rooms.byId.P03.v1 - 0.54,
	}),
	bed = table.freeze({
		u = (A[1] + B[1]) / 2,
		v = (A[2] + B[2]) / 2,
		yaw = -45,
		width = 2.1,
		length = LENGTH,
		foot = FOOT,
		head = FOOT + LENGTH,
		top = 0.56,
		wing = 2.8,
		raftD = 6.6,
		raftDrop = 0.11,
		raftWidth = 6.1,
		raftLength = 5.6,
		raftStripWidth = 4.9,
		raftStripDepth = 0.12,
		consoleD = 8.81,
		consoleTop = 0.83,
		chairWidth = 0.91,
		chairDepth = 0.94,
		chairYaw = 35,
		chairT = 3.12,
		chairD = 2.14,
		tableT = 4.14,
		tableSize = 0.58,
	}),
	reading = table.freeze({ u = 61.1, v = 26.48, w = 2.3, d = 0.8, cabinetV = 25.46, cabinetTop = 0.71 }),
	library = table.freeze({ u = 20.4, v = 28.73, w = 2.29, d = 0.92, deskU = 27.18 }),
	vanityTop = 0.83,
	foldU = 31.36,
	foldV = Rooms.byId.P15.v0 + 0.7,
	studio = table.freeze({
		deskV = STUDIO_DESK,
		sofaU = 8.85,
		sofaV = 36.05,
		sofaWidth = 2.4,
		sofaDepth = 0.95,
		chairYaw = 48,
		meetingV = Rooms.byId.P13.v1 - 0.3,
		chairOffset = 1.19,
		chairSize = 0.88,
		tableSize = 0.72,
	}),
}

-- Direct children of the saved room furnishing models. Only these pieces
-- come out. A missing or additional matching piece stops the whole pass.
local REPLACED: { [string]: { [string]: number } } = table.freeze({
	P02 = table.freeze({ Surface = 1, Sofa = 2, Lantern = 1 }),
	P05 = table.freeze({ Quilt = 1, Throw = 1, Pillow = 2 }),
})

function Plan.replacements(id: string, names: { string }): { number }
	local expected = REPLACED[id]
	local indices: { number } = {}
	if expected ~= nil then
		local remaining = table.clone(expected)
		for i, name in names do
			if remaining[name] ~= nil then
				remaining[name] -= 1
				table.insert(indices, i)
			end
		end
		for name, count in remaining do
			assert(count == 0, `ResidencePrivate {id}: expected {expected[name]} {name}`)
		end
	end
	return indices
end

return table.freeze(Plan)
