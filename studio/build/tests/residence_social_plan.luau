--!strict
-- luau studio/build/tests/residence_social_plan.luau
-- R031 social fit, in the table frame, plus saved-room change selection.
local Plan = require("../Build/ResidenceSocialPlan")
local d = Plan.dining
assert(d.length == 5.4 and d.width == 1.55 and d.yaw == 45, "dining schedule")
assert(Plan.salon.sofa == 4.9, "salon upholstery")
assert(#Plan.places == 12, "dining capacity")
local heads = 0
for i, p in Plan.places do
	local width = if p.head then Plan.matDepth else Plan.matWidth
	local depth = if p.head then Plan.matWidth else Plan.matDepth
	assert(
		math.abs(p.matX) + width / 2 <= d.length / 2 and math.abs(p.matY) + depth / 2 <= d.width / 2,
		"unsupported mat"
	)
	assert(-p.x * math.sin(math.rad(p.yaw)) + p.y * math.cos(math.rad(p.yaw)) < 0, "seat orientation")
	if p.head then
		heads += 1
		assert(math.abs(p.x) - p.d / 2 > d.length / 2, "head chair under slab")
	else
		assert(math.abs(p.y) - p.d / 2 > d.width / 2, "side chair under slab")
	end
	for j = 1, i - 1 do
		local q = Plan.places[j]
		local w = if q.head then Plan.matDepth else Plan.matWidth
		local h = if q.head then Plan.matWidth else Plan.matDepth
		assert(
			math.abs(p.matX - q.matX) > (width + w) / 2 or math.abs(p.matY - q.matY) > (depth + h) / 2,
			"settings touch"
		)
		assert(math.abs(p.x - q.x) > (p.w + q.w) / 2 or math.abs(p.y - q.y) > (p.d + q.d) / 2, "chair overlap")
	end
end
assert(heads == 2, "head seats")

local function size(w: number, depth: number): Plan.Child
	return { name = "Surface", w = w, d = depth }
end
local function item(name: string): Plan.Child
	return { name = name, w = 0, d = 0 }
end
local dining = {
	size(2.8, 0.24),
	item("Celadon"),
	item("Cabinet"),
	item("Lantern"),
	size(7.6, 4.9),
	size(7.36, 4.66),
	size(3.6, 0.24),
	size(3.52, 0.17),
	item("Table"),
	item("Suspension"),
	item("Suspension"),
}
for _ = 1, 12 do
	table.insert(dining, item("Chair"))
end
local selected = Plan.replacements("S02", dining, 0)
assert(#selected == #dining - 4, "incomplete dining removal")
for _, index in selected do
	assert(index > 4, "unrelated dining fixture")
end
table.insert(dining, size(3.6, 0.24))
assert(not pcall(Plan.replacements, "S02", dining, 0), "ambiguous pendant")
table.remove(dining)
table.remove(dining)
assert(not pcall(Plan.replacements, "S02", dining, 0), "missing chair")
local bed = { size(3.85, 2.68), size(3.61, 2.44), size(0.51, 0.85), item("Headboard") }
assert(#Plan.replacements(Plan.bedName, bed, 0) == 2, "bed rug")
assert(#Plan.replacements("Q02", { item("Chair"), item("Table") }, 0) == 0, "studio is additive")
print("PASS residence social plan", #Plan.places, "dining settings, upgrade selection")
