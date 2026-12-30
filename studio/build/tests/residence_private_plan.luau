--!strict
-- luau studio/build/tests/residence_private_plan.luau
local Plan = require("../Build/ResidencePrivatePlan")
local Rooms = require("../Build/ResidenceRooms")

local a = Plan.living
assert(a.width == 4 and a.places >= 3, "principal sofa per brief 92")
assert(a.lampU < a.u - a.width / 2 and a.endU - a.endSize / 2 > a.u + a.width / 2, "living end pieces")
assert(a.windowTableV + a.windowTableSize / 2 < a.windowV - a.windowWidth / 2, "window table fouls sofa")
local breakfast = Plan.breakfast
assert(breakfast.pitch + breakfast.matWidth / 2 <= breakfast.width / 2, "breakfast ends")
assert(breakfast.settingOffset + breakfast.matDepth / 2 <= breakfast.depth / 2, "breakfast edges")
assert(breakfast.pitch > breakfast.matWidth and breakfast.settingOffset > breakfast.matDepth / 2, "settings overlap")

local b = Plan.bed
local first, last = Rooms.sleep[1], Rooms.sleep[2]
local glassWidth = math.sqrt((first[1] - last[1]) ^ 2 + (first[2] - last[2]) ^ 2)
local function reach(w: number, d: number, yaw: number): number
	local angle = math.rad(yaw)
	return (w * math.cos(angle) + d * math.sin(angle)) / 2
end
local chair = reach(b.chairWidth, b.chairDepth, b.chairYaw)
assert(b.chairT - chair > b.width / 2, "chair across bed sightline")
assert(b.tableT - b.tableSize / 2 > b.chairT + chair, "lamp tables collide with chairs")
assert(b.tableT + b.tableSize / 2 < glassWidth / 2, "tables beyond chamber edges")
assert(b.head - b.length == b.foot and b.foot == 5.65, "chamfer foot distance")
local s = Plan.studio
local chairReach = reach(s.chairSize, s.chairSize, s.chairYaw)
assert(s.chairOffset - chairReach > s.tableSize / 2, "meeting table fouls chairs")
assert(s.meetingV + chairReach < Rooms.innerGlass[5][2], "studio chairs through window")

-- The saved sofas are identical in name. Preserve unrelated children,
-- reject both a duplicate and an omission before archiving anything.
local living = { "Chair", "Sofa", "Surface", "Table", "Lantern", "Sofa", "Chair" }
assert(table.concat(Plan.replacements("P02", living), ",") == "2,3,5,6", "living replacement selection")
assert(#Plan.replacements("P11", living) == 0, "library sofa must stay")
assert(not pcall(Plan.replacements, "P05", { "Quilt", "Pillow", "Throw" }), "missing pillow")
table.insert(living, "Sofa")
assert(not pcall(Plan.replacements, "P02", living), "extra sofa")
print("PASS residence private furniture clearances, supports and replacement selection")
