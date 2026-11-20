-- Run by tests/generate.rs beside a generated FoodMeshes.luau and the FoodMeshRules it requires: prints what complete()
-- hands out and what the rules make of the table, one `name value` per line.
local FoodMeshes = require("./FoodMeshes")
local Rules = require("./FoodMeshRules")

print("glass " .. tostring(FoodMeshes.complete("glass") ~= nil))
print("missing " .. tostring(FoodMeshes.complete("missing") ~= nil))
local item = FoodMeshes.Items["glass"]
local finishKey = "chopsticks_x"
local finish = FoodMeshes.finishComplete(finishKey)
print("finishes frozen " .. tostring(table.isfrozen(FoodMeshes.Finishes)))
if finish == nil then
	print("finish false 0 nil")
else
	local names = {}
	for _, m in finish.meshes do
		table.insert(names, m.name)
	end
	local last = finish.meshes[#finish.meshes]
	print(
		string.format(
			"finish true %s %s %s %s %s",
			finish.part,
			tostring(finish.studs),
			finish.axis,
			table.concat(names, ","),
			tostring(last.cf.pos.x)
		)
	)
end
print("frozen " .. tostring(table.isfrozen(FoodMeshes.Items)))

-- the item an entry is, by the generated selectors
local index = Rules.index(FoodMeshes.Items)
local function itemFor(attrs: { [string]: any }): string
	return tostring((Rules.itemFor(index, "SojuGlass", attrs)))
end
print("itemFor " .. itemFor({ FoodItem = "Soju" }) .. " " .. itemFor({}) .. " " .. itemFor({ FoodItem = "Other" }))

-- the stage its attributes select
local ctx: Rules.Context = {
	names = { level = "Level", dishLeft = "DishLeft", fill = "Fill", pieces = "Pieces", bitesLeft = "EntryBitesLeft" },
	levels = { "full", "half", "little", "empty" },
	stew = { Spoonfuls = 8, LossEvery = 60, WaterAdds = 2 },
	now = 0,
}
local function stageAt(fill: number?): string
	return tostring((Rules.stageFor(item, { Fill = fill }, ctx)))
end
print("stageFor " .. stageAt(nil) .. " " .. stageAt(1) .. " " .. stageAt(0.5) .. " " .. stageAt(0))
print("order " .. table.concat(item.order, ","))

-- each stage's liquid is its own upload with its own box and place: the runtime's FullH is the box's X
for _, name in item.order do
	for _, m in item.stages[name].meshes do
		if m.role == Rules.ROLE.Liquid then
			local p = Rules.placement(m)
			print(
				string.format(
					"liquid %s %s %s fullH %s y %s rgb %s",
					name,
					m.name,
					p.name,
					tostring(p.fullH),
					tostring(m.cf.pos.y),
					tostring(m.look and m.look.rgb[2])
				)
			)
		elseif m.role == Rules.ROLE.Rider then
			print(string.format("rider %s %s y %s", name, m.name, tostring(m.cf.pos.y)))
		end
	end
end

-- the parts a meshed model holds, each with the stages it shows at, and the vessel flag
local parts = {}
for _, part in Rules.parts(item) do
	table.insert(
		parts,
		part.mesh.name .. "=" .. Rules.joinStages(part.stages) .. (if part.mesh.vessel then "(vessel)" else "")
	)
end
print("parts " .. table.concat(parts, ","))
local rot = item.stages.fill2.meshes[2].cf.rot
print("rot " .. #rot .. " " .. table.concat(rot, ","))
